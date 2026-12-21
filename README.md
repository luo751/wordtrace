# 词迹打卡 (`word_checkin`) — Liquid Glass 升级版

基于 Flutter 重建与全面视觉升级的背单词与学习打卡应用，完整保留高中（3,746 词）、四级（4,544 词）、考研（5,047 词）三套词库与 `DejaVuSans-IPA` 音标字体。

## 本次升级亮点
1. **全新液态玻璃（Liquid Glass）视觉体系**：柔和动态极光背景 + `BackdropFilter` 磨砂折射 + 镜面高光描边 + 悬浮液态玻璃胶囊底栏 + 弹簧按压与轻震动反馈。
2. **新版自适应应用图标**：优化安全区构图、清晰书页线条与玻璃光泽橙色打卡徽章，支持 Android 自适应图标（Adaptive Icon）。
3. **顶部视觉减负**：移除沉重的纯色蓝头，首页使用轻量化词书/查词/主题胶囊，二级列表页通透清爽。
4. **背词核心页体验升级**：大拇指热区三态语义回忆按钮（不认识 / 模糊 / 认识）、丝滑展开释义动效、例句自动高亮目标词、内置 Android 原生 TTS 朗读。
5. **浅色 / 护眼深色 / 跟随系统三模式切换**：睡前夜间背词不刺眼。
6. **热力图风格打卡日历**：按当日学习量呈现颜色深浅，支持点击任意日期查看与编辑打卡记录/备注。

---

## 如何打包成 APK（两种方式任选）

### 方式一：GitHub Actions 云端免费自动打包（最省事，电脑不用装 Flutter）
1. 在 GitHub 上新建一个仓库（公开或私有都可以，私有仓库同样免费）。
2. 在本目录打开终端，执行以下命令上传代码：
   ```bash
   git init
   git add .
   git commit -m "init word_checkin liquid glass"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<你的仓库名>.git
   git push -u origin main
   ```
3. 打开 GitHub 仓库顶部的 **Actions** 标签页，等待约 3~5 分钟编译完成。
4. 点击最新一次构建记录，在底部 **Artifacts** 中下载 `word-checkin-liquid-glass-apk`：
   - 现代安卓手机优先安装 `app-arm64-v8a-release.apk`（体积更小）；
   - 或安装通用版 `app-release.apk`。

### 方式二：本机安装 Flutter 后本地打包
如果你后续安装了 Flutter SDK 与 Android Studio：
```bash
# 补齐本机 Gradle Wrapper（保留已配置好的 MainActivity / 图标）
flutter create --platforms=android --org cn.ciji --project-name word_checkin .
flutter pub get
flutter build apk --release
```
生成的 APK 位于 `build/app/outputs/flutter-apk/app-release.apk`。
