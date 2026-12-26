import 'dart:async';

import 'package:flutter/material.dart';

import '../services/farm_time.dart';
import 'common_ui.dart';

/// Puts the farm's date and time (GMT+5) above every page of the app.
class FarmClockFrame extends StatelessWidget {
  final Widget child;
  const FarmClockFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Material(
          color: AppColors.card,
          child: SafeArea(bottom: false, child: _Clock()),
        ),
        Expanded(
          // The bar above already covers the phone's status bar.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Center(
        child: Text(
          '${FarmTime.dateTime(DateTime.now())}  (GMT+5)',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.label,
          ),
        ),
      ),
    );
  }
}
