# 词迹打卡 (`word_checkin`)

一款基于 Flutter 打造的 **Liquid Glass（液态玻璃）高刷背单词与学习打卡 App**，内置完整高中（3,746 词）、四级（4,544 词）、考研（5,047 词）三套离线词库与 `DejaVuSans-IPA` 国际音标字体。

---

## 下载安装
直接前往右侧 **[Releases](../../releases)** 页面，下载最新版本对应的 **`word_checkin-vX.Y.Z-arm64.apk`** 到安卓手机安装即可（无需解压）。

## 核心特性
- **Liquid Glass 视觉 + 120Hz 高刷优化**：静态极光纹理缓存 + 光学液态玻璃卡片 + 悬浮毛玻璃胶囊底栏，启动自动解锁 90Hz/120Hz/144Hz 屏幕刷新率。
- **浅色 / 护眼深色 / 跟随系统**：睡前暗光环境背词不刺眼。
- **艾宾浩斯记忆曲线复习**：按 `1 → 2 → 4 → 7 → 15 → 30` 天自动安排复习，忘记词本轮末尾即时巩固。
- **热力图风格打卡日历**：按当日学习量呈现深浅色阶，支持点击任意日期补记或编辑心得。
- **离线 TTS 朗读 & 音标显示**：内置 Android 原生 `TextToSpeech` 通道 + `DejaVuSans-IPA` 字体，例句自动高亮目标单词。
- **隐藏黑客控制台**：在查单词搜索栏输入 `/hack`、`sudo root` 或 `#0x1337` 即可进入本地数据调试终端。

---

## 版本历史
完整变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## 自动化云端编译与发版 (GitHub Actions)
本项目已配置 [.github/workflows/build-apk.yml](.github/workflows/build-apk.yml)：
- **日常开发推送 (`git push`)**：自动编译最新测试版 APK 并上传至 Actions Artifacts。
- **发布正式版本（自动创建 Release 并挂载 APK）**：
  1. 更新 `pubspec.yaml` 中的 `version`（例如 `2.2.0+4`）与 `CHANGELOG.md`。
  2. 提交代码并打上版本标签推送：
     ```powershell
     git add .
     git commit -m "release: v2.2.0"
     git tag v2.2.0
     git push origin main --tags
     ```
  3. 等待 GitHub Actions 运行完成，新版本与对应的 `.apk` 会自动出现在 **Releases** 页面。
