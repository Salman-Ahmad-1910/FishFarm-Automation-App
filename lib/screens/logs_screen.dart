import 'package:flutter/material.dart';

import '../services/app_diagnostics.dart';
import '../widgets/common_ui.dart';

Color _areaColor(String area) {
  switch (area) {
    case 'ESP32 CIRCUIT':
      return AppColors.orange;
    case 'SERVER':
      return AppColors.blue;
    case 'BACKEND':
      return AppColors.red;
    default:
      return AppColors.muted;
  }
}

/// Shows each new diagnostic problem once, with the reason and time.
class LogsScreen extends StatelessWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            ResponsiveBody(
              child: AppCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.article_rounded,
                      color: AppColors.blue,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Diagnostic Logs',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Each new problem is listed once, with reason '
                            'and time.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.label,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Clear logs',
                      onPressed: AppDiagnostics.clear,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: AppDiagnostics.revision,
                builder: (context, revision, child) {
                  final logs = AppDiagnostics.entries;
                  if (logs.isEmpty) {
                    return const Center(
                      child: Text(
                        'No problems logged.',
                        style: TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    );
                  }
                  return ResponsiveBody(
                    child: ListView.builder(
                      itemCount: logs.length,
                      itemBuilder: (context, index) {
                        final entry = logs[index];
                        final diagnostic = entry.diagnostic;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            borderColor: _areaColor(diagnostic.area),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${diagnostic.area}  •  ${entry.screen}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _areaColor(diagnostic.area),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  diagnostic.summary,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                if (diagnostic.detail.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Reason: ${diagnostic.detail}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.label,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  diagnostic.timeLabel,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
