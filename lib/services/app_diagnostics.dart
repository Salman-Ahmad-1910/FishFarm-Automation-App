import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// One human-readable diagnostic entry shown in the app and written to logcat.
class AppDiagnostic {
  final String area;
  final String summary;
  final String detail;
  final DateTime at;

  const AppDiagnostic({
    required this.area,
    required this.summary,
    required this.detail,
    required this.at,
  });

  String get timeLabel {
    final s = at.toLocal().toString();
    return s.length >= 19 ? s.substring(0, 19) : s;
  }

  String get logLine => '[$area] $summary | $detail | $timeLabel';
}

/// Turns a caught error into a source category the user can understand.
///
/// The categories are deliberately simple:
/// - ESP32 CIRCUIT: backend is reachable but no fresh sensor data arrived.
/// - SERVER: server accepted the connection but did not answer in time.
/// - BACKEND: backend refused the connection or returned an HTTP error.
/// - FLUTTER APP: app/network/JSON problem while reading backend data.
class AppDiagnostics {
  static AppDiagnostic describe(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '');
    final lower = text.toLowerCase();
    final now = DateTime.now();

    if (error is TimeoutException) {
      return AppDiagnostic(
        area: 'SERVER',
        summary: 'Server is not responding (request timed out)',
        detail: text,
        at: now,
      );
    }

    if (error is SocketException) {
      if (lower.contains('connection refused') ||
          lower.contains('failed to connect')) {
        return AppDiagnostic(
          area: 'BACKEND',
          summary: 'Backend refused the connection',
          detail:
              '$text | Check that the backend service is running on port 8081.',
          at: now,
        );
      }
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App cannot reach the server',
        detail: text,
        at: now,
      );
    }

    if (error is HttpException) {
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App could not complete the HTTP request',
        detail: text,
        at: now,
      );
    }

    if (error is FormatException) {
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App could not read the backend response',
        detail: text,
        at: now,
      );
    }

    // API services preserve the original SocketException text in this message.
    if (lower.contains('connection refused') ||
        lower.contains('failed to connect')) {
      return AppDiagnostic(
        area: 'BACKEND',
        summary: 'Backend refused the connection',
        detail:
            '$text | Check that the backend service is running on port 8081.',
        at: now,
      );
    }

    if (lower.contains('server returned 404')) {
      return AppDiagnostic(
        area: 'BACKEND',
        summary: 'Backend route not found (HTTP 404)',
        detail: '$text | An older backend may be deployed.',
        at: now,
      );
    }

    if (lower.contains('server returned 5')) {
      return AppDiagnostic(
        area: 'BACKEND',
        summary: 'Backend returned an error (HTTP 5xx)',
        detail: text,
        at: now,
      );
    }

    if (lower.contains('server returned 4')) {
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App request was rejected (HTTP 4xx)',
        detail: text,
        at: now,
      );
    }

    if (lower.contains('unable to reach the server') ||
        lower.contains('http error')) {
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App cannot get data from the backend',
        detail: text,
        at: now,
      );
    }

    if (lower.contains('invalid json')) {
      return AppDiagnostic(
        area: 'FLUTTER APP',
        summary: 'App could not read the backend response',
        detail: text,
        at: now,
      );
    }

    if (lower.contains('backend reported')) {
      return AppDiagnostic(
        area: 'BACKEND',
        summary: 'Backend reported an unsuccessful response',
        detail: text,
        at: now,
      );
    }

    return AppDiagnostic(
      area: 'FLUTTER APP',
      summary: 'App cannot get data from the backend',
      detail: text,
      at: now,
    );
  }

  /// Used when GET succeeds but one or more sensors have no fresh reading.
  static AppDiagnostic espOffline(List<String> labels, {String? lastSeen}) {
    return AppDiagnostic(
      area: 'ESP32 CIRCUIT',
      summary: 'No recent data from ${labels.join(', ')}',
      detail:
          lastSeen ??
          'Backend is reachable; check ESP32 power, Wi-Fi and POSTs.',
      at: DateTime.now(),
    );
  }

  /// Writes the same text the user sees to logcat for later filtering.
  static void log(String screen, AppDiagnostic diagnostic) {
    debugPrint('DIAG $screen ${diagnostic.logLine}');
  }
}
