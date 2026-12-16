import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Checks the latest GitHub release and downloads the new APK inside the app.
class UpdateService {
  UpdateService._();

  static const String _owner = 'Salman-Ahmad-1910';
  static const String _repo = 'FishFarm-Automation-App';
  static const Duration _headerTimeout = Duration(seconds: 30);
  static const Duration _streamIdleTimeout = Duration(seconds: 30);

  static bool _downloading = false;

  /// [silent] = true is used at app start: it only speaks up when a new
  /// version exists. The Update button uses silent = false and always answers.
  static Future<void> check(BuildContext context, {bool silent = false}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    void say(String text) {
      if (!silent) messenger?.showSnackBar(SnackBar(content: Text(text)));
    }

    void tellUser(String text) {
      messenger?.showSnackBar(SnackBar(content: Text(text)));
    }

    if (_downloading) {
      tellUser('An update is already downloading.');
      return;
    }

    try {
      final info = await PackageInfo.fromPlatform();
      final response = await http
          .get(
            Uri.parse(
              'https://api.github.com/repos/$_owner/$_repo/releases/latest',
            ),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 404) {
        say('No update has been published yet.');
        return;
      }
      if (response.statusCode != 200) {
        say('Could not check for updates (error ${response.statusCode}).');
        return;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] ?? '').toString();
      final assets = (data['assets'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList();
      String? apkUrl;
      for (final a in assets) {
        final name = (a['name'] ?? '').toString();
        if (name.endsWith('.apk')) {
          apkUrl = (a['browser_download_url'] ?? '').toString();
          break;
        }
      }

      if (apkUrl == null || apkUrl.isEmpty) {
        say('The latest release has no APK file yet.');
        return;
      }
      if (!_isNewer(tag, info.version)) {
        say('You already have the latest version (${info.version}).');
        return;
      }
      if (!context.mounted) return;

      final go = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Update available'),
          content: Text(
            'New version $tag is ready. You have ${info.version}.\n\n'
            'The download progress will stay in this app. When it finishes, '
            'Android will ask you to confirm the installation.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Update'),
            ),
          ],
        ),
      );

      if (go == true) {
        if (!context.mounted) return;
        _downloading = true;
        try {
          await _downloadAndInstall(
            context,
            apkUrl,
            tag.isEmpty ? 'update' : tag,
            tellUser,
          );
        } finally {
          _downloading = false;
        }
      }
    } catch (e) {
      say('Could not check for updates. Check your internet connection.');
    }
  }

  static Future<void> _downloadAndInstall(
    BuildContext context,
    String url,
    String tag,
    void Function(String) tellUser,
  ) async {
    if (!context.mounted) return;

    final progress = ValueNotifier<_Progress>(const _Progress(0, 0));
    var dialogOpen = true;

    void closeProgress() {
      if (dialogOpen && context.mounted) {
        dialogOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope<void>(
          canPop: false,
          child: AlertDialog(
            title: Text('Downloading $tag'),
            content: ValueListenableBuilder<_Progress>(
              valueListenable: progress,
              builder: (_, state, _) {
                final fraction = state.fraction;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fraction == null)
                      const LinearProgressIndicator()
                    else
                      LinearProgressIndicator(
                        value: fraction.clamp(0.0, 1.0).toDouble(),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      state.label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Keep the app open until the download finishes. Android '
                      'will then open the install confirmation.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    try {
      final file = await _download(url, tag, (received, total) {
        progress.value = _Progress(received, total);
      });

      closeProgress();
      progress.dispose();

      final result = await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        tellUser(
          'Download finished, but Android could not open the installer: '
          '${result.message}',
        );
      }
    } catch (e) {
      closeProgress();
      progress.dispose();
      tellUser(_friendlyError(e));
    }
  }

  static Future<File> _download(
    String url,
    String tag,
    void Function(int received, int total) onProgress,
  ) async {
    final directory = await getApplicationDocumentsDirectory();
    await directory.create(recursive: true);
    final safeTag = tag
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
        .replaceAll('..', '_');
    final file = File('${directory.path}/fishfarm-$safeTag.apk');
    if (await file.exists()) await file.delete();

    final client = http.Client();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(url))
        ..headers.addAll({'Accept': 'application/octet-stream'});
      final response = await client.send(request).timeout(_headerTimeout);

      if (response.statusCode != 200) {
        await response.stream.drain<void>();
        throw HttpException(
          'Update download failed (HTTP ${response.statusCode})',
          uri: request.url,
        );
      }

      final total = response.contentLength ?? -1;
      var received = 0;
      sink = file.openWrite(mode: FileMode.write);

      await for (final chunk in response.stream.timeout(_streamIdleTimeout)) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (await file.length() == 0) {
        throw const HttpException('The downloaded update file is empty.');
      }
      return file;
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      client.close();
    }
  }

  static String _friendlyError(Object error) {
    if (error is TimeoutException) {
      return 'The update download timed out. Check your internet connection.';
    }
    if (error is SocketException) {
      return 'Could not connect to the update server: ${error.message}';
    }
    if (error is HttpException) {
      return error.message;
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  /// True when [tag] ("v1.0.2") is a higher version than [current] ("1.0.1").
  static bool _isNewer(String tag, String current) {
    List<int> parse(String v) => v
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p) ?? 0)
        .toList();

    final a = parse(tag);
    final b = parse(current);
    final length = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}

class _Progress {
  final int received;
  final int total;

  const _Progress(this.received, this.total);

  double? get fraction {
    if (total <= 0 || received < 0 || received > total) return null;
    return received / total;
  }

  String get label {
    final done = _formatBytes(received);
    final fraction = this.fraction;
    if (fraction == null) {
      final size = total > 0 ? ' of ${_formatBytes(total)}' : '';
      return 'Downloaded $done$size';
    }
    return '${(fraction * 100).toStringAsFixed(0)}%  -  '
        '$done of ${_formatBytes(total)}';
  }

  static String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }
}
