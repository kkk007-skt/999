# 999 跨端原生手机应用 (Flutter - Android & iOS)

## 云端一键打包安卓 APK（无需本地安装任何环境）
1. 在 GitHub（https://github.com）新建一个仓库。
2. 解压本压缩包，将**所有文件（包含 `.github` 文件夹）**上传到仓库根目录并提交到 `main` 分支。
3. 打开仓库顶部的 **Actions** 页面，等待 **Build Android APK** 运行完成（约 3–5 分钟）。
4. 点击完成的任务，在底部 **Artifacts** 区域下载 `app-999-android-apk`，解压出 `app-release.apk` 传到安卓手机即可直接安装。

> 如果没有自动触发，可在 **Actions → Build Android APK** 页面点击 **Run workflow** 手动触发。

## 功能说明
- 支持 Android 与 iOS 原生安装运行
- 登录/注册界面调用系统**真实通讯录权限**与**真实通知权限**（`permission_handler`）
- 必须授权两项权限并勾选《安全许可协议》后才可登录
- 账号限制为 **2-8 位英文字母或数字**
- 登录后界面显示 **`999`** 及底部 **「退出」** 按钮
- 内置管理后台，登录账号 **`123`**、密码 **`321`**，记录所有账号名称、平台与操作日志

## iOS (.ipa) 打包说明
在 macOS + Xcode 环境下执行：
```bash
flutter create . --platforms=ios
flutter pub get
flutter build ipa --release
```
通过 Xcode / TestFlight / 开发者证书签名后安装到 iPhone。
