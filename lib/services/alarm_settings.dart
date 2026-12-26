import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which alarms are switched on. Saved on the phone, so push alarms that
/// arrive while the app is closed obey the same switches.
///
///  * one MASTER switch (all alarms of all sensors)
///  * one switch per page (all Pressure sensors / all Temperature sensors)
///  * one switch per sensor
///
/// The PRESSURE sensor cannot be left switched off: it is switched off only
/// for a chosen time, then switches itself on again. The end time is saved on
/// the phone, so it also works after the app is closed and opened again, and
/// for push alarms that arrive while the app is closed.
class AlarmSettings extends ChangeNotifier {
  AlarmSettings._();
  static final AlarmSettings instance = AlarmSettings._();

  static const String _masterKey = 'alarm_master_on';
  static String _sensorKey(String id) => 'alarm_sensor_on_$id';

  /// The sensor whose switch is timed.
  static const String timedSensorId = 'pressure_sensor_01';

  /// The longest time the timed switch can stay off.
  static const Duration maxOff = Duration(hours: 2);

  static const String _offUntilKey = 'alarm_off_until_$timedSensorId';

  int? _offUntil; // milliseconds since epoch
  Timer? _expiry;

  bool _master = true;
  final Map<String, bool> _sensors = {};
  bool _loaded = false;

  bool get loaded => _loaded;
  bool get master => _master;

  /// True when this sensor's own switch is on (ignores the master switch).
  bool sensorSwitch(String id) => id == timedSensorId
      ? _timedOn(_sensors[id] ?? true, _offUntil)
      : (_sensors[id] ?? true);

  /// Off only while a valid end time is still ahead. A missing, passed or
  /// impossible end time (phone clock changed) means ON.
  static bool _timedOn(bool stored, int? offUntil) {
    if (stored || offUntil == null) return true;
    final left = offUntil - DateTime.now().millisecondsSinceEpoch;
    return left <= 0 || left > maxOff.inMilliseconds;
  }

  /// Time left until the pressure switch turns on again; null when it is on.
  Duration? get timedOffLeft {
    final until = _offUntil;
    if (until == null || sensorSwitch(timedSensorId)) return null;
    return Duration(
      milliseconds: until - DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Switches the pressure alarm off for [time] only.
  Future<void> switchTimedOff(Duration time) async {
    final limited = time > maxOff ? maxOff : time;
    final until = DateTime.now().add(limited).millisecondsSinceEpoch;
    _offUntil = until;
    _sensors[timedSensorId] = false;
    _schedule();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    // End time first: "off" without an end time counts as ON.
    await prefs.setInt(_offUntilKey, until);
    await prefs.setBool(_sensorKey(timedSensorId), false);
  }

  /// Switches the pressure alarm back on if its time is over. Safe to call
  /// at any moment (timer, app resumed, countdown).
  void checkExpiry() {
    if (_offUntil == null || !sensorSwitch(timedSensorId)) return;
    setSensor(timedSensorId, true);
  }

  void _schedule() {
    _expiry?.cancel();
    final left = timedOffLeft;
    if (left != null) _expiry = Timer(left, checkExpiry);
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
    for (final key in prefs.getKeys()) {
      if (key.startsWith('alarm_sensor_on_')) {
        _sensors[key.substring('alarm_sensor_on_'.length)] =
            prefs.getBool(key) ?? true;
      }
    }
    _offUntil = prefs.getInt(_offUntilKey);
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
    // The timed sensor is switched off only through switchTimedOff.
    if (id == timedSensorId && !on) return;
    _sensors[id] = on;
    if (id == timedSensorId) {
      _offUntil = null;
      _expiry?.cancel();
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sensorKey(id), on);
    if (id == timedSensorId) await prefs.remove(_offUntilKey);
  }

  Future<void> setMany(Iterable<String> ids, bool on) async {
    final list = ids.toList();
    for (final id in list) {
      _sensors[id] = on;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    for (final id in list) {
      await prefs.setBool(_sensorKey(id), on);
    }
  }

  /// For the background isolate: reads the switches straight from disk and
  /// answers "may this sensor ring?".
  static Future<bool Function(String id)> readActiveCheck() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final master = prefs.getBool(_masterKey) ?? true;
    final offUntil = prefs.getInt(_offUntilKey);
    return (String id) {
      final stored = prefs.getBool(_sensorKey(id)) ?? true;
      final on = id == timedSensorId ? _timedOn(stored, offUntil) : stored;
      return master && on;
    };
  }
}
