import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class AppReleaseInfo {
  const AppReleaseInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.notes,
    required this.apkUrl,
    required this.apkName,
    required this.apkSize,
  });

  final String tagName;
  final String version;
  final String title;
  final String notes;
  final String apkUrl;
  final String apkName;
  final int apkSize;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    this.latest,
    this.errorMessage,
  });

  final String currentVersion;
  final AppReleaseInfo? latest;
  final String? errorMessage;

  bool get hasUpdate =>
      latest != null &&
      UpdateService.isNewerVersion(latest!.version, currentVersion);
}

class UpdateService {
  UpdateService._();

  static const MethodChannel _channel =
      MethodChannel('cn.ciji.word_checkin/updater');

  static const String _repoOwner = 'luo751';
  static const String _repoName = 'wordtrace';

  /// Multi-route download prefixes for resilient domestic & global access.
  static const List<String> _downloadPrefixes = [
    '', // Direct GitHub release URL
    'https://ghfast.top/',
    'https://gh-proxy.com/',
  ];

  static Future<String> getCurrentVersion() async {
    try {
      final v = await _channel.invokeMethod<String>('getAppVersion');
      return _normalizeVersion(v ?? '2.6.0');
    } catch (_) {
      return '2.6.0';
    }
  }

  static Future<String?> getCacheDir() async {
    try {
      return await _channel.invokeMethod<String>('getCacheDir');
    } catch (_) {
      return null;
    }
  }

  static Future<String> installApk(String filePath) async {
    try {
      final res = await _channel.invokeMethod<String>('installApk', {
        'path': filePath,
      });
      return res ?? 'unknown';
    } catch (e) {
      return 'error:$e';
    }
  }

  static String _normalizeVersion(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    return cleaned.split('+').first.split('-').first;
  }

  /// Compare semantic versions (e.g. "2.7.0" > "2.6.0").
  static bool isNewerVersion(String latest, String current) {
    final lParts = _normalizeVersion(latest)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final cParts = _normalizeVersion(current)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final len = lParts.length > cParts.length ? lParts.length : cParts.length;
    for (int i = 0; i < len; i++) {
      final lv = i < lParts.length ? lParts[i] : 0;
      final cv = i < cParts.length ? cParts[i] : 0;
      if (lv > cv) return true;
      if (lv < cv) return false;
    }
    return false;
  }

  /// Query GitHub Releases latest endpoint with short timeout.
  static Future<UpdateCheckResult> checkForUpdate() async {
    final current = await getCurrentVersion();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 9)
      ..userAgent = 'WordTrace-Android/$current';

    try {
      final uri = Uri.parse(
        'https://api.github.com/repos/$_repoOwner/$_repoName/releases/latest',
      );
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      final resp = await req.close().timeout(const Duration(seconds: 12));

      if (resp.statusCode == 404) {
        return UpdateCheckResult(
          currentVersion: current,
          errorMessage: '未找到公开的 Release（请确认仓库已设为 Public）',
        );
      }
      if (resp.statusCode != 200) {
        return UpdateCheckResult(
          currentVersion: current,
          errorMessage: '检查更新失败（HTTP ${resp.statusCode}）',
        );
      }

      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final tagName = (data['tag_name'] as String?) ?? '';
      final version = _normalizeVersion(tagName);
      final title = (data['name'] as String?) ?? tagName;
      final notes = (data['body'] as String?) ?? '';

      final assets = (data['assets'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      Map<String, dynamic>? apkAsset;
      for (final a in assets) {
        final name = ((a['name'] as String?) ?? '').toLowerCase();
        if (name.endsWith('.apk') && name.contains('arm64')) {
          apkAsset = a;
          break;
        }
      }
      apkAsset ??= assets.cast<Map<String, dynamic>?>().firstWhere(
            (a) => ((a?['name'] as String?) ?? '').toLowerCase().endsWith('.apk'),
            orElse: () => null,
          );

      if (apkAsset == null) {
        return UpdateCheckResult(
          currentVersion: current,
          errorMessage: '最新版本尚未上传 APK 文件',
        );
      }

      return UpdateCheckResult(
        currentVersion: current,
        latest: AppReleaseInfo(
          tagName: tagName,
          version: version,
          title: title,
          notes: notes.trim(),
          apkUrl: (apkAsset['browser_download_url'] as String?) ?? '',
          apkName: (apkAsset['name'] as String?) ?? 'wordtrace-update.apk',
          apkSize: (apkAsset['size'] as int?) ?? 0,
        ),
      );
    } catch (_) {
      return UpdateCheckResult(
        currentVersion: current,
        errorMessage: '连接 GitHub 超时，请检查网络后重试',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Download APK trying direct GitHub first, then domestic acceleration mirrors.
  static Future<String> downloadApk({
    required AppReleaseInfo release,
    required void Function(double progress, int receivedBytes, int totalBytes, String routeLabel)
        onProgress,
  }) async {
    final cacheDir = await getCacheDir();
    if (cacheDir == null) {
      throw Exception('无法获取缓存目录');
    }
    final outPath = '$cacheDir/${release.apkName}';
    final outFile = File(outPath);

    Object? lastError;
    for (int i = 0; i < _downloadPrefixes.length; i++) {
      final prefix = _downloadPrefixes[i];
      final url = prefix.isEmpty ? release.apkUrl : '$prefix${release.apkUrl}';
      final label = prefix.isEmpty ? 'GitHub 直连' : '国内加速线路 $i';

      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 12)
        ..userAgent = 'WordTrace-Android/Updater';
      IOSink? sink;
      try {
        onProgress(0, 0, release.apkSize, '正在连接 $label…');
        final req = await client.getUrl(Uri.parse(url));
        final resp = await req.close().timeout(const Duration(seconds: 18));
        if (resp.statusCode != 200) {
          throw HttpException('HTTP ${resp.statusCode}');
        }

        final total = resp.contentLength > 0 ? resp.contentLength : release.apkSize;
        if (await outFile.exists()) {
          await outFile.delete();
        }
        sink = outFile.openWrite();
        int received = 0;
        int lastEmit = 0;

        await for (final chunk in resp.timeout(const Duration(seconds: 25))) {
          sink.add(chunk);
          received += chunk.length;
          if (received - lastEmit >= 128 * 1024 || received >= total) {
            lastEmit = received;
            final p = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
            onProgress(p, received, total, label);
          }
        }
        await sink.flush();
        await sink.close();
        sink = null;

        if (await outFile.length() < 1024 * 1024) {
          throw Exception('下载的文件不完整');
        }
        onProgress(1.0, received, total > 0 ? total : received, '$label 下载完成');
        return outPath;
      } catch (e) {
        lastError = e;
        try {
          await sink?.close();
        } catch (_) {}
      } finally {
        client.close(force: true);
      }
    }

    throw Exception('所有下载线路均失败：$lastError');
  }
}
