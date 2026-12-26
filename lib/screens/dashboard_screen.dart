import 'dart:async';

import 'package:flutter/material.dart';

import '../models/pressure_reading.dart';
import '../models/sensor_limit.dart';
import '../services/alarm_notifier.dart';
import '../services/app_diagnostics.dart';
import '../services/alarm_settings.dart';
import '../services/limits_api_service.dart';
import '../services/pressure_api_service.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common_ui.dart';
import '../widgets/sales_card.dart';
import '../widgets/sensor_card.dart';
import '../services/farm_time.dart';

/// The only pressure sensor in use.
const String _pressureSensorId = 'pressure_sensor_01';

/// A sensor that never sent any data is simply not connected, so it does not
/// alarm. A sensor that reported before and then went silent does.
bool _isAlarm(PressureReading r) {
  final s = r.alarmStatus;
  if (s == 'HIGH_PRESSURE' || s == 'LOW_PRESSURE') return true;
  return s == 'SENSOR_OFFLINE' && r.lastSeen != null;
}

/// Home page: the pressure gauge and the sales card.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final PressureApiService _service = PressureApiService();
  final LimitsApiService _limitsService = LimitsApiService();

  Map<String, SensorLimit> _limits = {};
  PressureReading? _reading;
  bool _serverConnected = false;
  bool _initialLoading = true;
  bool _isRefreshing = false;
  DateTime? _lastServerUpdate;
  bool _isStale = false;

  Timer? _refreshTimer;
  final GlobalKey<SalesCardState> _salesKey = GlobalKey<SalesCardState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AlarmSettings.instance.addListener(_syncAlarm);
    _fetchData();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _fetchData(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AlarmSettings.instance.removeListener(_syncAlarm);
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      AlarmSettings.instance.checkExpiry();
      _salesKey.currentState?.refresh();
      _fetchData();
      _refreshTimer ??= Timer.periodic(
        const Duration(seconds: 20),
        (_) => _fetchData(),
      );
    }
  }

  /// Rings for sensors that are in alarm AND have their alarm switched on
  /// (master switch and sensor switch). Stops when none are left.
  void _syncAlarm() {
    final r = _reading;
    final alarming = <String>[
      if (r != null &&
          _isAlarm(r) &&
          AlarmSettings.instance.sensorActive(r.sensorId))
        r.displayName,
    ];
    AlarmNotifier.sync('pressure', alarming);
  }

  Future<void> _fetchData() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (mounted) setState(() {});

    try {
      final current = await _service.fetchCurrent();

      List<SensorLimit>? limits;
      try {
        limits = await _limitsService.fetchLimits();
      } catch (_) {
        limits = null;
      }

      if (!mounted) return;
      final reading = current.data.firstWhere(
        (r) => r.sensorId == _pressureSensorId,
        orElse: () => PressureReading.unavailable(_pressureSensorId),
      );

      final offline = <String>[];
      String? lastSeen;
      if (!reading.isOnline) {
        offline.add(reading.displayName);
        final seen = reading.lastSeen;
        lastSeen = seen == null
            ? '${reading.displayName}: no reading has ever been received.'
            : '${reading.displayName}: last reading '
                  '${FarmTime.dateTime(seen)}';
      }
      AppDiagnostics.resolvePrefix('dashboard|error|');
      if (offline.isEmpty) {
        AppDiagnostics.resolvePrefix('dashboard|esp|');
      } else {
        AppDiagnostics.log(
          'Dashboard/ESP',
          AppDiagnostics.espOffline(offline, lastSeen: lastSeen),
          key: 'dashboard|esp|${offline.join(',')}',
        );
      }

      _reading = reading;
      _syncAlarm();

      setState(() {
        if (limits != null) {
          _limits = {for (final l in limits) l.sensorId: l};
        }
        _serverConnected = true;
        _lastServerUpdate = DateTime.now();
        _isStale = false;
        _initialLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final info = AppDiagnostics.describe(e);
      AppDiagnostics.log(
        'Dashboard',
        info,
        key: 'dashboard|error|${info.area}|${info.summary}',
      );
      setState(() {
        _serverConnected = false;
        _initialLoading = false;
        _isStale = _reading != null;
      });
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _refreshAll() async {
    _salesKey.currentState?.refresh();
    await _fetchData();
  }

  @override
  Widget build(BuildContext context) {
    final reading = _reading;

    return Scaffold(
      backgroundColor: AppColors.bg,
      drawer: AppDrawer(onClosed: () => _salesKey.currentState?.refresh()),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          color: AppColors.blue,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ResponsiveBody(
              maxWidth: 700,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Builder(
                        builder: (context) => IconButton(
                          tooltip: 'Menu',
                          onPressed: () => Scaffold.of(context).openDrawer(),
                          icon: const Icon(Icons.menu_rounded),
                        ),
                      ),
                      Expanded(
                        child: AppHeader(
                          icon: Icons.water_rounded,
                          subtitle: 'Home',
                          serverConnected: _serverConnected,
                          isRefreshing: _isRefreshing,
                          onRefresh: _refreshAll,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_initialLoading || reading == null)
                    const SkeletonBlock(height: 300)
                  else
                    SensorCard(
                      reading: reading,
                      limit: _limits[reading.sensorId],
                      stale: _isStale,
                    ),
                  const SizedBox(height: 12),
                  SalesCard(key: _salesKey),
                  const SizedBox(height: 12),
                  LastUpdateFooter(
                    lastServerUpdate: _lastServerUpdate,
                    isStale: _isStale,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
