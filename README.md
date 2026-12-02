# 云璃音乐 (CloudGlassMusic)

一款采用 **Apple Music 交互风格 + iOS 26 液态玻璃（Liquid Glass）视觉语言**、音乐源对接 **网易云音乐** 的原生 SwiftUI iPhone 应用。

## 核心特性

1. **原生 Liquid Glass 液态玻璃系统**
   - 在 **iOS 26+** 自动启用 SwiftUI 原生 `.glassEffect(_:in:)`、`GlassEffectContainer`、`.tabBarMinimizeBehavior(.onScrollDown)` 与 `.tabViewBottomAccessory`（底部自适应液态玻璃悬浮迷你播放器）。
   - 在 **iOS 18–25** 自动降级为定制光学折射液态玻璃材质（高光菲涅尔描边 + 柔光折射层 + 悬浮胶囊）。
2. **Apple Music 风格完整体验**
   - **主页 / 新发现 / 资料库 / 搜索** 四大标签页。
   - **全屏播放页**：动态 `MeshGradient` 流体背景、弹性缩放封面、实时同步高亮缩放歌词（支持双语翻译切换与点击跳转进度）、待播清单、音质切换（标准 / 极高 / 无损 FLAC / Hi-Res）、原生 AirPlay 投送、后台播放与锁屏控制。
3. **网易云音乐登录方案**
   - 内置 **扫码 + 一键存图并拉起网易云音乐 App（`orpheus://`）**、**Cookie 粘贴登录** 与 **免登录游客模式**。

---

## 零成本装到自己 iPhone（无需 Xcode、无需上架 App Store）

### 第一步：云端免费编译 `.ipa`
1. 在 GitHub 新建一个仓库（私有或公开均可，推荐 `CloudGlassMusic`）。
2. 在本目录打开终端，把代码推到你的 GitHub 仓库：
   ```bash
   cd "/Users/calm/Desktop/音乐播放器/CloudGlassMusic"
   git init -b main
   git add .
   git commit -m "Initial commit: CloudGlassMusic"
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
3. 打开 GitHub 仓库顶部的 **Actions** 页面，等待 **Build iOS IPA**（约 2–3 分钟）跑完变成绿色对勾。
4. 点进该次构建，在页面底部的 **Artifacts** 区域下载 `CloudGlassMusic-iOS-IPA`，解压得到 `CloudGlassMusic.ipa`。

### 第二步：用个人免费 Apple ID 自签安装并信任描述文件
任选以下一种免费工具：
- **Sideloadly（最简单，Mac / Windows 通用）**：
  1. 数据线连上 iPhone，打开 Sideloadly，把 `CloudGlassMusic.ipa` 拖进去。
  2. 输入你的免费 Apple ID 点击 **Start**，几秒钟后图标就会出现在 iPhone 桌面。
- **SideStore（适合长期用，手机端自动续签）**：
  1. 首次通过电脑装好 SideStore，以后把 `CloudGlassMusic.ipa` 导入 SideStore 即可直接在手机内一键续签，不用再连电脑。

安装完成后，在 iPhone 打开：
**设置 → 通用 → VPN 与设备管理 → 点击你的 Apple ID 开发者描述文件 → 信任**，随后即可直接打开「云璃音乐」。

> 提示：免费 Apple ID 自签有效期为 7 天，到期前用 SideStore / Sideloadly 续签一次即可，歌曲与登录数据不会丢失。

### 第三步：连接网易云 API 服务
在本地 Mac 或个人服务器部署开源的 `NeteaseCloudMusicApiEnhanced` 或 `ncm-api-rs`（默认端口 `3000`），打开 App 右上角「设置」填入局域网或公网 HTTPS 地址并点击「保存并测试连接」。
