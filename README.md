<p align="center">
  <img src="Design/AppIcon-master.png" width="136" height="136" alt="QuickShelf 图标">
</p>

<h1 align="center">QuickShelf</h1>

<p align="center">
  <strong>把复制过的内容随时取回，在 Finder 里右键创建空白文件。</strong>
</p>

<p align="center">
  <a href="https://github.com/learnMoresss/QuickShelf/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/learnMoresss/QuickShelf?display_name=tag&style=flat-square&color=1677ff"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-111111?style=flat-square&logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/License-MIT-34c759?style=flat-square"></a>
</p>

QuickShelf 是一款简洁、原生的 macOS 菜单栏工具。按下 `⌥V` 即可打开持久化剪贴板历史；在 Finder 文件夹或空白区域右击，可以直接创建常用格式的空白文件。

数据只保存在本机，不需要账号，也不会上传剪贴板内容。

## 功能亮点

### 剪贴板历史

- 全局快捷键 `⌥V`，在活动显示器底部快速打开。
- 支持纯文本、富文本、图片和 Finder 文件引用。
- 点击或按回车后，恢复原应用和输入框并自动粘贴。
- 支持搜索、固定、删除、方向键、`Esc`、数字 `1–9` 快选。
- `⇧Enter` 以纯文本形式粘贴。
- 点击面板外任意区域自动关闭。
- 相同内容自动去重，再次复制时移动到顶部。
- 历史重启后保留，默认上限为 500 条或 250 MB。

### Finder 新建文件

在 Finder 文件夹空白处右击，或右击单个文件夹，选择“新建文件”：

`无扩展名` · `TXT` · `Markdown` · `JSON` · `YAML` · `XML` · `HTML` · `CSS` · `JavaScript` · `TypeScript` · `Python` · `Swift` · `Shell` · `CSV` · `.env` · `.gitignore`

- 创建位置就是当前文件夹，无需再选择保存路径。
- 文件名冲突时自动生成“未命名 2.txt”等安全名称。
- 点文件使用 `.env`、`.env.2` 的命名方式。
- 可在设置中启用、禁用、排序和添加自定义扩展名。

### 原生、克制、尊重隐私

- Swift 6、SwiftUI 与 AppKit 原生实现。
- 菜单栏常驻，不占用 Dock。
- 自动忽略密码管理器，以及带 `concealed`、`transient` 标记的剪贴板内容。
- 图片使用内容哈希存储，数据库仅保存元数据和路径。
- 无遥测、无账号、无云同步。

## 安装

1. 从 [GitHub Releases](https://github.com/learnMoresss/QuickShelf/releases/latest) 下载最新的 `QuickShelf-*.dmg`。
2. 打开 DMG，将 QuickShelf 拖入“应用程序”。
3. 按照下方“首次打开”说明允许 macOS 打开 QuickShelf。
4. 按应用内的首次启动页面完成权限设置。

### 首次打开：macOS 提示“Apple 无法验证”

> [!IMPORTANT]
> QuickShelf 当前发布的是本地签名、**未经 Apple 公证**的社区构建。Apple 公证需要加入付费的 Apple Developer Program，项目目前无法提供公证版本。因此，从 GitHub 下载后首次启动时，macOS 会显示“Apple 无法验证 QuickShelf 是否包含恶意软件”的提示。这不代表应用已经损坏，但请务必只从本仓库的 [Releases](https://github.com/learnMoresss/QuickShelf/releases/latest) 页面下载。

请按以下步骤允许打开：

1. 在“应用程序”文件夹中双击 QuickShelf，出现拦截提示后点“完成”。
2. 打开“系统设置 → 隐私与安全性”。
3. 向下滚动到“安全性”，找到关于 QuickShelf 被阻止的提示，点击“仍要打开”。
4. 使用密码或 Touch ID 确认，再次点击“打开”。以后启动同一版本通常不会再次询问。

也可以先在 Finder 的“应用程序”文件夹中按住 `Control` 点击 QuickShelf，选择“打开”。如果仍被拦截，请使用上面的“隐私与安全性”方法。更多说明参见 [Apple 官方帮助](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。

## 权限说明

QuickShelf 只请求实现功能所必需的权限：

| 权限 | 用途 | 不授权时 |
| --- | --- | --- |
| 辅助功能 | 选择历史记录后发送一次 `⌘V` | 内容仍会复制到系统剪贴板，可手动粘贴 |
| Finder 扩展 | 在 Finder 右键菜单中提供“新建文件” | 剪贴板功能不受影响 |
| 登录时打开 | 登录系统后自动启动菜单栏工具 | 可选，不影响手动启动 |

Finder 扩展入口：

`系统设置 → 通用 → 登录项与扩展 → 扩展 → Finder → QuickShelf`

QuickShelf 不需要“App 后台活动”权限。

## 数据位置

剪贴板数据库和图片内容保存在：

```text
~/Library/Application Support/QuickShelf/
```

卸载应用不会自动删除历史数据。需要彻底清除时，可先在 QuickShelf 设置中清空历史，再删除上述目录。

## 开发

### 环境要求

- macOS 13 或更高版本
- Xcode 26 或兼容 Swift 6 的新版 Xcode
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

```bash
brew install xcodegen
git clone https://github.com/learnMoresss/QuickShelf.git
cd QuickShelf
xcodegen generate
open QuickShelf.xcodeproj
```

### 测试与打包

```bash
./Scripts/test.sh
./Scripts/archive.sh
```

`archive.sh` 会生成本地签名的通用二进制 DMG。发布 Developer ID、公证版本时，需要自行配置 Apple Developer 身份和公证凭据；仓库不会保存任何证书或密钥。

## 技术架构

| 模块 | 作用 |
| --- | --- |
| QuickShelf App | 菜单栏、历史面板、权限引导、设置与剪贴板采集 |
| Finder Sync Extension | Finder 右键菜单与空白文件创建 |
| GRDB / SQLite | 历史持久化、迁移、查询、去重与容量清理 |
| Application Support Blobs | 图片等二进制内容的内容寻址存储 |

核心依赖：

- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) — 全局快捷键
- [GRDB.swift](https://github.com/groue/GRDB.swift) — SQLite 数据层
- [Defaults](https://github.com/sindresorhus/Defaults) — 类型安全设置
- [LaunchAtLogin](https://github.com/sindresorhus/LaunchAtLogin-Modern) — 登录启动
- [Sparkle](https://github.com/sparkle-project/Sparkle) — 更新框架

## 开源参考

剪贴板轮询、格式恢复和自动粘贴方案参考了 [Maccy](https://github.com/p0deje/Maccy) 与 [Clipy](https://github.com/Clipy/Clipy)；Finder 扩展设计参考了 [NewFile](https://github.com/mariusgm/newfile)。感谢这些优秀的 MIT 开源项目。

## 参与贡献

欢迎提交 Issue 和 Pull Request。提交代码前请运行：

```bash
./Scripts/test.sh
```

## 许可证

QuickShelf 基于 [MIT License](LICENSE) 开源。

Copyright © 2026 束永龙
