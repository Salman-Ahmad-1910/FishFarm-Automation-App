/// The pure rules of the timed alarm switches (no Flutter, so easy to test).
library;

const String pressureSensorId = 'pressure_sensor_01';

bool isTemperatureSensor(String id) => id.startsWith('temperature_sensor_');

/// The longest time a timed switch can stay off.
Duration maxOffFor(String id) => id == pressureSensorId
    ? const Duration(minutes: 15)
    : const Duration(hours: 2);

/// Whether a sensor's own switch counts as on.
///
/// Pressure can never stay off without a valid end time. A temperature switch
/// without an end time was switched off with the page switch and stays off.
/// A passed or impossible end time (phone clock changed) means ON.
bool switchIsOn(String id, bool stored, int? offUntil, int now) {
  if (stored) return true;
  if (offUntil == null) return id == pressureSensorId;
  final left = offUntil - now;
  return left <= 0 || left > maxOffFor(id).inMilliseconds;
}

/// The temperature problem a status stands for: 'HIGH', 'LOW' or ''.
String problemOf(String status) => status == 'HIGH_TEMPERATURE'
    ? 'HIGH'
    : status == 'LOW_TEMPERATURE'
    ? 'LOW'
    : '';

/// For a temperature switch that is off on a timer. [seen] is the problem known
/// so far. Turns the switch on when the temperature is back inside the limits
/// after a problem, or has newly dropped below the lower limit.
({bool turnOn, String seen}) temperatureRule(String seen, String status) {
  if (status == 'NORMAL') return (turnOn: seen.isNotEmpty, seen: seen);
  final problem = problemOf(status);
  if (problem.isEmpty) return (turnOn: false, seen: seen); // offline etc.
  return (turnOn: problem == 'LOW' && seen != 'LOW', seen: problem);
}
