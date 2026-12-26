import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fish.dart';
import '../screens/sales_screen.dart';
import '../services/fish_api_service.dart';
import 'common_ui.dart';

/// Money in Pakistani rupees, e.g. "Rs 12,500".
String formatPkr(int amount) =>
    'Rs ${NumberFormat.decimalPattern('en_US').format(amount)}';

enum _Range { daily, weekly, monthly, yearly }

// The app's own dark slate and blue (see AppColors).
const Color _accentLight = Color(0xFF9DB2F0);
const Color _panel = Color(0xFF203A55);
const Color _deep = Color(0xFF101D28);

/// The sales card of the home page (sales, target and total).
class SalesCard extends StatefulWidget {
  const SalesCard({super.key});

  @override
  State<SalesCard> createState() => SalesCardState();
}

class SalesCardState extends State<SalesCard> {
  final FishApiService _api = FishApiService();
  SalesSummary? _summary;
  bool _failed = false;
  _Range _range = _Range.daily;
  final Map<_Range, int> _targets = {};
  Timer? _timer;

  static String _targetKey(_Range r) => 'sales_target_${r.name}';

  @override
  void initState() {
    super.initState();
    _loadTargets();
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final summary = await _api.fetchSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _loadTargets() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final r in _Range.values) {
        _targets[r] = prefs.getInt(_targetKey(r)) ?? 0;
      }
    });
  }

  Future<void> _editTarget() async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _TargetDialog(
        name: _name(_range),
        current: _targets[_range] ?? 0,
      ),
    );
    if (target == null) return;
    final range = _range;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_targetKey(range), target);
    if (mounted) setState(() => _targets[range] = target);
  }

  static String _name(_Range r) => switch (r) {
        _Range.daily => 'Daily',
        _Range.weekly => 'Weekly',
        _Range.monthly => 'Monthly',
        _Range.yearly => 'Yearly',
      };

  static String _label(_Range r) => switch (r) {
        _Range.daily => "TODAY'S SALES",
        _Range.weekly => 'LAST 7 DAYS',
        _Range.monthly => 'LAST 30 DAYS',
        _Range.yearly => 'LAST 365 DAYS',
      };

  static String _motivation(double percent) {
    if (percent >= 100) return 'Target Hit 🏆';
    if (percent >= 60) return 'Strong Day 🔥';
    if (percent >= 30) return 'Steady Pace ⚡';
    return 'Fresh Start 🌱';
  }

  static Color _tier(double percent) {
    if (percent >= 100) return const Color(0xFFFBBF24);
    if (percent >= 60) return AppColors.green;
    if (percent >= 30) return AppColors.blue;
    return _accentLight;
  }

  @override
  Widget build(BuildContext context) {
    final data = _summary?.ranges[_range.name] ?? const SalesRange();
    final target = _targets[_range] ?? 0;
    final percent = target > 0 ? data.salesPkr * 100 / target : 0.0;
    final progress = (percent / 100).clamp(0.0, 1.0).toDouble();
    final remaining = math.max(0, target - data.salesPkr);
    final growth = data.previousPkr > 0
        ? (data.salesPkr - data.previousPkr) * 100 / data.previousPkr
        : null;
    final color = _tier(percent);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_panel, AppColors.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.blue.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: _deep.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: _deep.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.blue.withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    children: [
                      for (final r in _Range.values) Expanded(child: _pill(r)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _badge(
                Text(
                  _motivation(percent),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.label,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _label(_range),
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _accentLight,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _summary == null ? 'Rs --' : formatPkr(data.salesPkr),
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _growth(growth),
                    const SizedBox(height: 6),
                    Text(
                      '● ${data.count} transactions',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.label,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: _editTarget,
                borderRadius: BorderRadius.circular(96),
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CustomPaint(
                          painter: _RingPainter(progress, color),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${percent.round()}%',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            _name(_range).toUpperCase(),
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              color: _accentLight,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.blue.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.track_changes_rounded, size: 14, color: AppColors.green),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  target > 0
                      ? '${_name(_range)} Target: ${formatPkr(target)}'
                      : 'No ${_name(_range).toLowerCase()} target set',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
              Text(
                target > 0
                    ? '${formatPkr(remaining)} remaining'
                    : 'Tap ring to set',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _accentLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              color: color,
              backgroundColor: _deep.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _summary == null
                ? (_failed ? 'Sales not available - pull to retry' : 'Loading...')
                : 'Total sales: ${formatPkr(_summary!.totalPkr)}'
                    '${_failed ? '  (not updated)' : ''}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SalesScreen(),
                      ),
                    ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Sales Overview  ↗',
                style: TextStyle(fontSize: 12, color: AppColors.label),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.pill.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.blue.withValues(alpha: 0.4)),
        ),
        child: child,
      );

  Widget _growth(double? growth) {
    final label = growth == null
        ? 'Live'
        : '${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(1)}% vs previous';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.blue.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _accentLight,
        ),
      ),
    );
  }

  Widget _pill(_Range r) {
    final selected = _range == r;
    return GestureDetector(
      onTap: () => setState(() => _range = r),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _name(r),
            style: TextStyle(
              fontSize: 10,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? _deep : AppColors.label,
            ),
          ),
        ),
      ),
    );
  }
}

class _TargetDialog extends StatefulWidget {
  final String name;
  final int current;

  const _TargetDialog({required this.name, required this.current});

  @override
  State<_TargetDialog> createState() => _TargetDialogState();
}

class _TargetDialogState extends State<_TargetDialog> {
  late final TextEditingController _value = TextEditingController(
    text: widget.current > 0 ? '${widget.current}' : '',
  );

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.name} sales target'),
      content: TextField(
        controller: _value,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          prefixText: 'Rs ',
          helperText: '0 removes the target',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(_value.text.trim());
            if (v != null && v >= 0) Navigator.pop(context, v);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const width = 7.0;
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - width) / 2;
    if (radius <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.15);
    canvas.drawCircle(center, radius, paint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}
