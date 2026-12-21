import 'dart:async';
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

class _RouteCandidate {
  const _RouteCandidate({required this.label, required this.prefix});

  final String label;
  final String prefix;

  String wrap(String url) => prefix.isEmpty ? url : '$prefix$url';
}

class UpdateService {
  UpdateService._();

  static const MethodChannel _channel =
      MethodChannel('cn.ciji.word_checkin/updater');

  static const String _repoOwner = 'luo751';
  static const String _repoName = 'wordtrace';

  /// Multi-mirror pool probed in parallel before downloading APK.
  static const List<_RouteCandidate> _routes = [
    _RouteCandidate(label: 'GitHub 直连', prefix: ''),
    _RouteCandidate(label: '加速线路 A', prefix: 'https://ghfast.top/'),
    _RouteCandidate(label: '加速线路 B', prefix: 'https://gh-proxy.com/'),
    _RouteCandidate(label: '加速线路 C', prefix: 'https://ghproxy.net/'),
    _RouteCandidate(label: '加速线路 D', prefix: 'https://github.moeyy.xyz/'),
    _RouteCandidate(label: '加速线路 E', prefix: 'https://gh.ddlc.top/'),
  ];

  static Future<String> getCurrentVersion() async {
    try {
      final v = await _channel.invokeMethod<String>('getAppVersion');
      return _normalizeVersion(v ?? '3.1.2');
    } catch (_) {
      return '3.1.2';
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

  /// Compare semantic versions (e.g. "3.2.0" > "3.1.2").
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

  /// Race jsDelivr domestic CDN mirrors (latest.json) + GitHub API in parallel.
  /// Avoids GitHub API rate limits and delivers sub-second checks in China.
  static Future<UpdateCheckResult> checkForUpdate() async {
    final current = await getCurrentVersion();
    final bust = DateTime.now().millisecondsSinceEpoch ~/ 60000;

    final cdnCandidates = [
      'https://testingcf.jsdelivr.net/gh/$_repoOwner/$_repoName@main/latest.json?t=$bust',
      'https://cdn.jsdelivr.net/gh/$_repoOwner/$_repoName@main/latest.json?t=$bust',
      'https://fastly.jsdelivr.net/gh/$_repoOwner/$_repoName@main/latest.json?t=$bust',
    ];
    final ghApiUrl =
        'https://api.github.com/repos/$_repoOwner/$_repoName/releases/latest';

    final completer = Completer<AppReleaseInfo?>();
    final totalTasks = cdnCandidates.length + 1;
    int remaining = totalTasks;

    void onCandidateDone(AppReleaseInfo? info) {
      if (info != null && !completer.isCompleted) {
        completer.complete(info);
        return;
      }
      remaining--;
      if (remaining == 0 && !completer.isCompleted) {
        completer.complete(null);
      }
    }

    for (final url in cdnCandidates) {
      _fetchFromCdnManifest(url, current)
          .then(onCandidateDone)
          .catchError((_) => onCandidateDone(null));
    }
    _fetchFromGitHubApi(ghApiUrl, current)
        .then(onCandidateDone)
        .catchError((_) => onCandidateDone(null));

    final latest = await completer.future.timeout(
      const Duration(seconds: 7),
      onTimeout: () => null,
    );

    if (latest == null) {
      return UpdateCheckResult(
        currentVersion: current,
        errorMessage: '检查更新超时，请检查网络连接后重试',
      );
    }

    return UpdateCheckResult(
      currentVersion: current,
      latest: latest,
    );
  }

  static Future<AppReleaseInfo?> _fetchFromCdnManifest(
    String url,
    String currentVersion,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..userAgent = 'WordTrace-Android/$currentVersion';
    try {
      final req = await client.getUrl(Uri.parse(url));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return null;

      final version = _normalizeVersion((data['version'] as String?) ?? '');
      final apkUrl = (data['apkUrl'] as String?) ?? '';
      if (version.isEmpty || apkUrl.isEmpty) return null;

      return AppReleaseInfo(
        tagName: (data['tag'] as String?) ?? 'v$version',
        version: version,
        title: (data['title'] as String?) ?? '词迹 v$version',
        notes: ((data['notes'] as String?) ?? '').trim(),
        apkUrl: apkUrl,
        apkName: (data['apkName'] as String?) ?? 'wordtrace-v$version-arm64.apk',
        apkSize: (data['apkSize'] as int?) ?? 0,
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<AppReleaseInfo?> _fetchFromGitHubApi(
    String url,
    String currentVersion,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..userAgent = 'WordTrace-Android/$currentVersion';
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('Accept', 'application/vnd.github+json');
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic> || !data.containsKey('tag_name')) {
        return null;
      }

      final tagName = (data['tag_name'] as String?) ?? '';
      final version = _normalizeVersion(tagName);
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
      if (apkAsset == null) return null;

      return AppReleaseInfo(
        tagName: tagName,
        version: version,
        title: (data['name'] as String?) ?? tagName,
        notes: ((data['body'] as String?) ?? '').trim(),
        apkUrl: (apkAsset['browser_download_url'] as String?) ?? '',
        apkName: (apkAsset['name'] as String?) ?? 'wordtrace-update.apk',
        apkSize: (apkAsset['size'] as int?) ?? 0,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Probe all download routes in parallel (Range 0-0) and return the fastest
  /// reachable route first, followed by remaining fallbacks.
  static Future<List<({_RouteCandidate route, int latencyMs})>>
      _probeAndRankRoutes(String apkUrl) async {
    final firstWinner = Completer<({_RouteCandidate route, int latencyMs})?>();
    int remaining = _routes.length;

    for (final route in _routes) {
      _probeSingleRoute(route, apkUrl).then((ms) {
        if (ms != null && !firstWinner.isCompleted) {
          firstWinner.complete((route: route, latencyMs: ms));
        }
        remaining--;
        if (remaining == 0 && !firstWinner.isCompleted) {
          firstWinner.complete(null);
        }
      });
    }

    final winner = await firstWinner.future.timeout(
      const Duration(milliseconds: 3500),
      onTimeout: () => null,
    );

    final ordered = <({_RouteCandidate route, int latencyMs})>[];
    if (winner != null) {
      ordered.add(winner);
    }
    for (final r in _routes) {
      if (winner == null || r.prefix != winner.route.prefix) {
        ordered.add((route: r, latencyMs: -1));
      }
    }
    return ordered;
  }

  static Future<int?> _probeSingleRoute(
    _RouteCandidate route,
    String apkUrl,
  ) async {
    final sw = Stopwatch()..start();
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 3000)
      ..userAgent = 'WordTrace-Android/Probe';
    try {
      final req = await client.getUrl(Uri.parse(route.wrap(apkUrl)));
      req.headers.set('Range', 'bytes=0-0');
      final resp =
          await req.close().timeout(const Duration(milliseconds: 3200));
      sw.stop();
      if (resp.statusCode == 200 || resp.statusCode == 206) {
        return sw.elapsedMilliseconds;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Download APK by first racing all routes to pick the fastest reachable one.
  static Future<String> downloadApk({
    required AppReleaseInfo release,
    required void Function(
      double progress,
      int receivedBytes,
      int totalBytes,
      String routeLabel,
    ) onProgress,
  }) async {
    final cacheDir = await getCacheDir();
    if (cacheDir == null) {
      throw Exception('无法获取缓存目录');
    }
    final outPath = '$cacheDir/${release.apkName}';
    final outFile = File(outPath);

    onProgress(0, 0, release.apkSize, '正在并发测速 6 条线路…');
    final rankedRoutes = await _probeAndRankRoutes(release.apkUrl);

    Object? lastError;
    for (final item in rankedRoutes) {
      final route = item.route;
      final url = route.wrap(release.apkUrl);
      final label = item.latencyMs > 0
          ? '${route.label} (${item.latencyMs}ms)'
          : route.label;

      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10)
        ..userAgent = 'WordTrace-Android/Updater';
      IOSink? sink;
      try {
        onProgress(0, 0, release.apkSize, '已选定 $label，开始下载…');
        final req = await client.getUrl(Uri.parse(url));
        final resp = await req.close().timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) {
          throw HttpException('HTTP ${resp.statusCode}');
        }

        final total =
            resp.contentLength > 0 ? resp.contentLength : release.apkSize;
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
