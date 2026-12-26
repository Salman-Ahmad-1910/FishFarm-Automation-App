import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alarm_rules.dart';

/// Which alarms are switched on. Saved on the phone, so push alarms that
/// arrive while the app is closed obey the same switches.
///
///  * one MASTER switch (all alarms of all sensors)
///  * one switch for all Temperature sensors
///  * one switch per sensor
///
/// A sensor's own switch is switched off only for a chosen time, then turns
/// itself on again (pressure: at most 15 minutes, temperature: 2 hours). A
/// temperature switch also turns on when the temperature problem has ended or
/// the temperature drops below the lower limit. The end time is saved on the
/// phone, so it works after the app is closed and opened again, and for push
/// alarms that arrive while the app is closed.
class AlarmSettings extends ChangeNotifier {
  AlarmSettings._();
  static final AlarmSettings instance = AlarmSettings._();

  static const String _masterKey = 'alarm_master_on';
  static const String _sensorPrefix = 'alarm_sensor_on_';
  static const String _untilPrefix = 'alarm_off_until_';
  static const String _seenPrefix = 'alarm_off_seen_';
  static String _sensorKey(String id) => '$_sensorPrefix$id';

  final Map<String, int> _offUntil = {}; // milliseconds since epoch
  final Map<String, String> _seen = {}; // temperature problem, see rules
  Timer? _expiry;

  bool _master = true;
  final Map<String, bool> _sensors = {};
  bool _loaded = false;

  bool get loaded => _loaded;
  bool get master => _master;

  /// True when this sensor's own switch is on (ignores the master switch).
  bool sensorSwitch(String id) => switchIsOn(
    id,
    _sensors[id] ?? true,
    _offUntil[id],
    DateTime.now().millisecondsSinceEpoch,
  );

  /// Time left until a timed switch turns on again; null when not timed.
  Duration? timedOffLeft(String id) {
    final until = _offUntil[id];
    if (until == null || sensorSwitch(id)) return null;
    return Duration(
      milliseconds: until - DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Switches one sensor's alarm off for [time] only. [status] is the sensor's
  /// alarm status at this moment (used for temperature).
  Future<void> switchTimedOff(
    String id,
    Duration time, {
    String status = '',
  }) async {
    final max = maxOffFor(id);
    final until = DateTime.now()
        .add(time > max ? max : time)
        .millisecondsSinceEpoch;
    final seen = problemOf(status);
    _offUntil[id] = until;
    _seen[id] = seen;
    _sensors[id] = false;
    _schedule();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    // End time first, so a half-finished save never means "off for ever".
    await prefs.setInt('$_untilPrefix$id', until);
    await prefs.setString('$_seenPrefix$id', seen);
    await prefs.setBool(_sensorKey(id), false);
  }

  /// Switches back on every timed switch whose time is over. Safe to call at
  /// any moment (timer, app resumed, countdown).
  void checkExpiry() {
    for (final id in _offUntil.keys.toList()) {
      if (sensorSwitch(id)) setSensor(id, true);
    }
  }

  /// Call with the latest temperature statuses (sensor id to status). Turns
  /// timed-off switches back on when the temperature rule says so.
  Future<void> applyTemperatureStatus(Map<String, String> statuses) async {
    final turnOn = <String>[];
    final changed = <String, String>{};
    for (final id in _offUntil.keys) {
      final status = statuses[id];
      if (!isTemperatureSensor(id) || status == null || sensorSwitch(id)) {
        continue;
      }
      final before = _seen[id] ?? '';
      final result = temperatureRule(before, status);
      if (result.turnOn) {
        turnOn.add(id);
      } else if (result.seen != before) {
        changed[id] = result.seen;
      }
    }
    for (final id in turnOn) {
      await setSensor(id, true);
    }
    if (changed.isEmpty) return;
    _seen.addAll(changed);
    final prefs = await SharedPreferences.getInstance();
    for (final e in changed.entries) {
      await prefs.setString('$_seenPrefix${e.key}', e.value);
    }
  }

  void _schedule() {
    _expiry?.cancel();
    Duration? next;
    for (final id in _offUntil.keys) {
      final left = timedOffLeft(id);
      if (left != null && (next == null || left < next)) next = left;
    }
    if (next != null) {
      _expiry = Timer(next, () {
        checkExpiry();
        _schedule();
      });
    }
  }

  /// True when this sensor may ring (master AND its own switch are on).
  bool sensorActive(String id) => _master && sensorSwitch(id);

  /// True when every sensor in the list has its own switch on.
  bool allOn(Iterable<String> ids) => ids.every(sensorSwitch);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    _master = prefs.getBool(_masterKey) ?? true;
    _sensors.clear();
    _offUntil.clear();
    _seen.clear();
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_sensorPrefix)) {
        _sensors[key.substring(_sensorPrefix.length)] =
            prefs.getBool(key) ?? true;
      } else if (key.startsWith(_untilPrefix)) {
        final until = prefs.getInt(key);
        if (until != null) {
          _offUntil[key.substring(_untilPrefix.length)] = until;
        }
      } else if (key.startsWith(_seenPrefix)) {
        _seen[key.substring(_seenPrefix.length)] = prefs.getString(key) ?? '';
      }
    }
    _loaded = true;
    checkExpiry();
    _schedule();
    notifyListeners();
  }

  Future<void> setMaster(bool on) async {
    _master = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_masterKey, on);
  }

  Future<void> setSensor(String id, bool on) async {
    // Pressure is switched off only through switchTimedOff.
    if (id == pressureSensorId && !on) return;
    await setMany([id], on);
  }

  /// Also ends any timer of these sensors (off here means off until on again).
  Future<void> setMany(Iterable<String> ids, bool on) async {
    final list = [
      for (final id in ids)
        if (on || id != pressureSensorId) id,
    ];
    for (final id in list) {
      _sensors[id] = on;
      _offUntil.remove(id);
      _seen.remove(id);
    }
    _schedule();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    for (final id in list) {
      await prefs.setBool(_sensorKey(id), on);
      await prefs.remove('$_untilPrefix$id');
      await prefs.remove('$_seenPrefix$id');
    }
  }

  /// For the background isolate: reads the switches straight from disk and
  /// answers "may this sensor ring?".
  static Future<bool Function(String id)> readActiveCheck() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final master = prefs.getBool(_masterKey) ?? true;
    return (String id) =>
        master &&
        switchIsOn(
          id,
          prefs.getBool(_sensorKey(id)) ?? true,
          prefs.getInt('$_untilPrefix$id'),
          DateTime.now().millisecondsSinceEpoch,
        );
  }
}
