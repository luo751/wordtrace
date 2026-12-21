# 词迹 · WordTrace

> **~3 MB 极致轻量化 · 纯原生 Android Kotlin · 120Hz 液态玻璃 3D 词球背单词与学习打卡应用**

[![Release](https://img.shields.io/github/v/release/luo751/wordtrace?color=2563EB&label=Latest%20Release)](https://github.com/luo751/wordtrace/releases)
[![Build APK](https://github.com/luo751/wordtrace/actions/workflows/build-apk.yml/badge.svg)](https://github.com/luo751/wordtrace/actions/workflows/build-apk.yml)
[![Platform](https://img.shields.io/badge/Android-7.0%2B%20(Native%20Kotlin)-10B981)](https://github.com/luo751/wordtrace/releases)

---

## 核心特性

### 1. 纯原生 Kotlin 极速小钢炮（v3.3.0 全新重构）
- **~3 MB 极致安装包**：彻底剥离跨平台渲染引擎，采用纯原生 Android Kotlin + 硬件加速 Canvas + 内置 SQLite，体积直降 **80%+**（18 MB → ~3 MB），内含 14,000 条离线单词。
- **零掉帧 120Hz / LTPO 可变刷新率适配**：静态缓存极光网格背景 + 光学液态玻璃容器（无实时逐帧毛玻璃性能黑洞），原生瞬开、低内存、极致省电。
- **100% 无损覆盖升级**：完全兼容旧版 `word_checkin_v2.db` 数据库与配置，直接覆盖安装即可无缝继承历史已背词数、连续打卡天数与收藏夹。

### 2. 交互式 3D 水晶词球 & 极简双 Tab 美学
- **3D 词迹星球（无限 360° 自由旋转）**：基于 3×3 增量正交旋转矩阵驱动的二十面体水晶核心 + 10 个球面环绕真实单词，支持全方向无限旋转、点击朗读释义、双击换词，静止 3 秒自动休眠至 **0% CPU/GPU 耗电**。
- **一镜到底居中落位动效**：启动时 3D 水晶从屏幕正中旋转放大，零水平偏移落位至主页中心。
- **极简双 Tab 悬浮胶囊（背词 / 我的）**：将打卡日历、生词收藏、艾宾浩斯复习、偏好设置与检查更新统一收口至「我的」个人中心，界面清爽克制。

### 3. 科学背词与精炼核心词库（离线 14,000 词）
- **四套精炼离线 GZIP 词库**（总计仅 1.17 MB）：
  - **四级高频**：大学英语四级核心精炼（3,500 词）
  - **六级高频**：大学英语六级高阶精炼（3,500 词）
  - **考研核心**：考研英语大纲核心精炼（3,800 词）
  - **高中核心**：高中高考核心精炼（3,200 词）
- **双学习模式自由切换**：支持 **四选一测验模式**（默认，自动生成干扰项）与 **经典记忆卡片模式**，内置 `★★★ 核心必考 / ★★ 高频重点 / ★ 基础常考` 重要度标签与美式 TTS 发音 + IPA 国际音标。
- **三种出词策略**：支持「核心优先 / 全库乱序 / A-Z 顺序」一键切换，配合艾宾浩斯记忆曲线（`1 → 2 → 4 → 7 → 15 → 30 天`）自动安排复习。

### 4. 应用内 jsDelivr CDN 秒级自动更新
- 通过 `testingcf / cdn / fastly` jsDelivr 三路 CDN + GitHub 四路并发竞速读取 `latest.json`，国内免代理毫秒级检查新版本。
- 下载 APK 前并发测速 GitHub 直连与 5 条国内加速镜像线路，自动择优下载并拉起系统安装器；启动时自动清理旧 `.apk` 缓存防膨胀。

### 5. 隐藏彩蛋：赛博黑曜石黑客控制台
- 在首页点击右上角 **🔍 查词**，输入 `/hack`、`sudo root` 或 `#0x1337` 即可进入全中文 **黑客控制后台**：
  - 内置带绿色打卡标记的交互日历，点选任意日期即可一键设为已打卡 / 取消打卡；
  - 支持直接调整 **连续打卡天数、累计打卡天数、当前词书已背词数**，所有数据由联动引擎自动保持严丝合缝、绝不自相矛盾。

---

## 下载与安装

前往 [GitHub Releases](https://github.com/luo751/wordtrace/releases) 下载最新版的 `wordtrace-v*-arm64.apk` 直接安装即可（支持覆盖安装保留数据）。

---

## 云端自动编译（GitHub Actions）

本仓库已配置纯原生 Gradle 云端构建流（[.github/workflows/build-apk.yml](.github/workflows/build-apk.yml)）：
- 推送 `v*` 标签（如 `git tag v3.3.0 && git push origin v3.3.0`）自动在云端编译 R8 混淆瘦身 Release APK 并发布至 GitHub Releases；
- 纯原生 Kotlin 无需 Flutter SDK 与 NDK，单次云端编译仅需 **~1.5 – 2.5 分钟**。

---

## 版本历史

完整更新记录请查看 [CHANGELOG.md](CHANGELOG.md)。
