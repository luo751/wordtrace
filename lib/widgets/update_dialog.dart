import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../services/update_service.dart';
import 'liquid_glass.dart';

Future<void> showUpdateDialog(
  BuildContext context, {
  required String currentVersion,
  required AppReleaseInfo release,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(
      currentVersion: currentVersion,
      release: release,
    ),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({
    required this.currentVersion,
    required this.release,
  });

  final String currentVersion;
  final AppReleaseInfo release;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double _progress = 0;
  String _statusText = '';
  String? _errorText;
  String? _downloadedPath;

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _startDownloadAndInstall() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _errorText = null;
      _progress = 0;
      _statusText = '正在准备下载…';
    });

    try {
      final path = await UpdateService.downloadApk(
        release: widget.release,
        onProgress: (p, recv, total, label) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _statusText = total > 0
                ? '$label · ${_formatMb(recv)} / ${_formatMb(total)} MB (${(p * 100).round()}%)'
                : '$label · ${_formatMb(recv)} MB';
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedPath = path;
        _downloading = false;
        _statusText = '下载完成，正在拉起安装器…';
      });
      await _triggerInstall(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = '下载失败，请检查网络后重试（$e）';
      });
    }
  }

  Future<void> _triggerInstall(String path) async {
    final res = await UpdateService.installApk(path);
    if (!mounted) return;
    if (res == 'permission_required') {
      setState(() {
        _statusText = '请先在系统设置中开启“允许安装未知应用”，返回后点击下方安装按钮。';
      });
    } else if (res != 'ok') {
      setState(() {
        _errorText = '拉起安装器失败：$res';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subColor = isDark ? AppColors.darkSubText : AppColors.lightSubText;
    final sizeMb = widget.release.apkSize > 0
        ? '${_formatMb(widget.release.apkSize)} MB'
        : '';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: LiquidGlassSurface(
        borderRadius: 28,
        enableBlur: true,
        blur: 18,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: AppColors.primary.withOpacity(isDark ? 0.24 : 0.14),
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    color: isDark ? AppColors.primaryLight : AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '发现新版本 ${widget.release.tagName}',
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '当前 v${widget.currentVersion}${sizeMb.isNotEmpty ? " · 安装包 $sizeMb" : ""}',
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: isDark
                        ? Colors.white.withOpacity(0.05)
                        : AppColors.primary.withOpacity(0.05),
                  ),
                  child: Text(
                    widget.release.notes.isNotEmpty
                        ? widget.release.notes
                        : '优化体验与修复问题，支持直接覆盖安装保留全部数据。',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: subColor,
                    ),
                  ),
                ),
              ),
            ),
            if (_downloading || _statusText.isNotEmpty) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _downloading && _progress == 0 ? null : _progress,
                  minHeight: 7,
                  backgroundColor: isDark
                      ? Colors.white.withOpacity(0.12)
                      : AppColors.primary.withOpacity(0.14),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isDark ? AppColors.primaryLight : AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _statusText,
                style: TextStyle(fontSize: 11.5, color: subColor),
              ),
            ],
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(fontSize: 12, color: AppColors.forget),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (!_downloading)
                  Expanded(
                    child: LiquidGlassButton(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      onTap: () => Navigator.pop(context),
                      child: Center(
                        child: Text(
                          '稍后再说',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: subColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!_downloading) const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: LiquidGlassButton(
                    filled: true,
                    tintColor: AppColors.primary,
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    onTap: _downloading
                        ? null
                        : (_downloadedPath != null
                            ? () => _triggerInstall(_downloadedPath!)
                            : _startDownloadAndInstall),
                    child: Center(
                      child: Text(
                        _downloading
                            ? '正在下载…'
                            : (_downloadedPath != null
                                ? '立即安装更新'
                                : (_errorText != null ? '重试下载' : '立即更新')),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
