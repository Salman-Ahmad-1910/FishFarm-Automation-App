import 'dart:async';

import 'package:flutter/material.dart';

import '../services/alarm_notifier.dart';
import '../services/alarm_settings.dart';
import 'common_ui.dart';

/// Alarm switch on the pressure gauge. Turning it off asks for how long; it
/// turns itself on again after that time.
class TimedAlarmSwitch extends StatefulWidget {
  const TimedAlarmSwitch({super.key});

  @override
  State<TimedAlarmSwitch> createState() => _TimedAlarmSwitchState();
}

class _TimedAlarmSwitchState extends State<TimedAlarmSwitch> {
  static const List<(String, Duration)> _choices = [
    ('5 minutes', Duration(minutes: 5)),
    ('15 minutes', Duration(minutes: 15)),
    ('30 minutes', Duration(minutes: 30)),
    ('1 hour', Duration(hours: 1)),
    ('2 hours', Duration(hours: 2)),
  ];

  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Updates the countdown, and catches the end if the main timer was asleep.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      AlarmSettings.instance.checkExpiry();
      if (mounted && AlarmSettings.instance.timedOffLeft != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _change(bool on) async {
    final settings = AlarmSettings.instance;
    if (on) {
      await settings.setSensor(AlarmSettings.timedSensorId, true);
      return;
    }
    final time = await showDialog<Duration>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Turn pressure alarm off for'),
        children: [
          for (final (label, duration) in _choices)
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              onPressed: () => Navigator.pop(dialogContext, duration),
              child: Text(label),
            ),
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel (keep alarm on)'),
          ),
        ],
      ),
    );
    if (time == null) return;
    await settings.switchTimedOff(time);
    // Also silence a pressure alarm that is ringing right now.
    try {
      await AlarmNotifier.cancel('pressure');
    } catch (_) {
      // The switch is already off; a stuck notification can be swiped away.
    }
  }

  String _clock(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = s ~/ 3600;
    final rest = '${two((s % 3600) ~/ 60)}:${two(s % 60)}';
    return hours > 0 ? '$hours:$rest' : rest;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AlarmSettings.instance,
      builder: (context, _) {
        final s = AlarmSettings.instance;
        final on = s.sensorSwitch(AlarmSettings.timedSensorId);
        final left = s.timedOffLeft;
        final String text;
        final Color color;
        if (!s.master) {
          text = 'ALL ALARMS are off at the top - pressure will not ring';
          color = AppColors.red;
        } else if (!on && left != null) {
          text = 'Alarm off - turns on again in ${_clock(left)}';
          color = AppColors.orange;
        } else {
          text = 'Alarm on';
          color = AppColors.label;
        }
        return Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Switch(
              value: on,
              activeThumbColor: AppColors.green,
              onChanged: _change,
            ),
          ],
        );
      },
    );
  }
}
