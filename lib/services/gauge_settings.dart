import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The top value of the pressure gauge. Saved on the phone.
class GaugeSettings extends ChangeNotifier {
  GaugeSettings._();
  static final GaugeSettings instance = GaugeSettings._();

  static const String _key = 'gauge_max_kpa';
  static const double defaultMax = 250;
  static const double lowestMax = 10;
  static const double highestMax = 250;

  double _maxKpa = defaultMax;
  double get maxKpa => _maxKpa;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_key);
    if (saved != null && saved >= lowestMax && saved <= highestMax) {
      _maxKpa = saved;
    }
    notifyListeners();
  }

  Future<void> setMax(double value) async {
    final v = value.clamp(lowestMax, highestMax).toDouble();
    _maxKpa = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_key, v);
  }
}
