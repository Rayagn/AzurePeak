# AZURE PEAK · 蔚蓝山巅

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-8A2BE2.svg)](./LICENSE)
[![Engine: Godot 4.8](https://img.shields.io/badge/Engine-Godot%204.8-478CBF.svg)](https://godotengine.org/)
[![Release](https://img.shields.io/github/v/release/Rayagn/AzurePeak?label=Release&color=2cb6ff)](https://github.com/Rayagn/AzurePeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/Rayagn/AzurePeak/release.yml?label=CI%20%26%2039%20Tests)](https://github.com/Rayagn/AzurePeak/actions)

一款基于 **Godot 4.8** 开发的《蔚蓝 (Celeste)》第一章《遗忘都市》风格非商业同人精准平台跳跃游戏：拥有 **开机 Logo 渐显与雪山风雪音景**、**实时 3D 旋转雪山标题与纯键盘/手柄沉浸式全菜单**、**18 间二维立体连通关卡与帧锁定 180 BPM 蓝粉节拍磁带殿堂**、**`320×180` 无损整数像素渲染管线**、**1:1 对标原版的物理与进阶身法**、**4 套自定义 GPU 着色器**、**54 条 48kHz 官方原声与 4 阶动态音乐演进**，以及**支持自动更新与零残留卸载的 Windows 标准客户端**。

> **免责声明**：本项目为个人非商业同人学习与娱乐作品，与 *Celeste* 官方开发团队（Maddy Makes Games / Extremely OK Games）无关，未获其官方认可或背书。

---

## 下载与安装 / Download

> **[⬇️ 前往最新版发布页 (Latest Release)](https://github.com/Rayagn/AzurePeak/releases/latest)** · **[📦 所有历史版本 (All Releases)](https://github.com/Rayagn/AzurePeak/releases)** · **[📝 更新日志 (CHANGELOG)](./CHANGELOG.md)**

### 当前最新版本：`v1.2.0`（Windows x64）

| 版本形态 | 下载链接 | 说明 |
| :--- | :--- | :--- |
| **标准安装版（推荐）** | [AzurePeak-Setup-v1.2.0.exe](https://github.com/Rayagn/AzurePeak/releases/download/v1.2.0/AzurePeak-Setup-v1.2.0.exe) | 自由选择安装路径，支持游戏内手动一键检查更新（自动沿用原路径并保留存档）及 Windows「设置 → 应用」一键零残留卸载 |
| **绿色便携版** | [AzurePeak-v1.2.0-win64.zip](https://github.com/Rayagn/AzurePeak/releases/download/v1.2.0/AzurePeak-v1.2.0-win64.zip) | 解压后双击 `AzurePeak.exe` 即玩（保持 `.exe` 与 `.pck` 同目录），同样支持游戏内 SHA-256 校验与失败自动回滚热更新 |
| **校验清单** | [SHA256SUMS.txt](https://github.com/Rayagn/AzurePeak/releases/download/v1.2.0/SHA256SUMS.txt) | 安装包与绿色包的官方 SHA-256 完整性哈希 |

- **存档与更新**：玩家存档独立保存在 `%APPDATA%\AzurePeak\`，版本升级绝不丢档；需要更新时进入「选项设置 → 检查在线更新」即可自动下载并完成 SHA-256 验签与原地更新（零后台弹窗打扰）。
- **纯净卸载**：卸载器严格只删除本软件自身文件、快捷方式、卸载注册表项与 `%TEMP%\AzurePeakUpdate` 缓存，绝不误删安装目录内的其他个人文件；卸载末尾可一键勾选同步清除 `%APPDATA%\AzurePeak\` 实现零残留卸载。
- **SmartScreen 提示**：作为免费非商业个人软件未购买商业代码签名证书，首次启动如遇 Windows 提示，点击「更多信息 → 仍要运行」即可。

---

## 实机预览 / Screenshots

| 实时 3D 雪山主菜单与镜头运镜 | 第一章重制红绿灯滑块 (`ZipMover`) |
| :---: | :---: |
| ![3D Mount Celeste Title](./docs/screenshots/title_3d_mountain.png) | ![ZipMover Room](./docs/screenshots/gameplay_zipmover.png) |
| **第一章巨石坠落块 (`FallingBlock`) 与飞翼草莓** | **遗忘之巅双滑块接力登顶** |
| ![FallingBlock Room](./docs/screenshots/gameplay_fallingblocks.png) | ![Summit Finale](./docs/screenshots/gameplay_summit.png) |

---

## 核心特性 / Features

- **开机 Logo、实时 3D 蔚蓝雪山与纯键盘/手柄沉浸式菜单**：像素雪山徽标渐显 + 官方风雪环境音与标题专属配乐；启动直入无边框全屏并自动隐藏鼠标光标；全 7 层菜单 100% 键盘/手柄贯通（选关实时驱动 3D 雪山镜头攀升），内置原版风格「选项设置」与切屏零 GPU 占用系统保护。
- **1:1 对标原版 `Player.cs` 精准物理与进阶身法**：整数像素 + 余数步进碰撞；满跳高 `30px`、满速横跳 `68px`、单冲 `39px`、跳板无按键 `AutoJump` 满高 `68px`；6 帧土狼时间与跳跃缓冲、4px 角落校正、3 帧精准顿帧、**WaveDash (325 px/s)**、**Wallbounce**、**LiftBoost** 与 **WindMove**（下蹲抗风 + 3px 迎风墙遮风）。
- **纯第一章《遗忘都市》18 房立体连通大地图**：覆盖 4 大子区域与 8 座 3D 山麓地标（含 4 条上下支线回环、`18` 颗草莓 + `1` 盘 B 面收藏磁带），囊括红绿灯滑块 (`ZipMover`)、巨石坠落块 (`FallingBlock`)、木板跳板 (`Spring`)、裂纹暗墙与会话级持久暗室 (`DashBlock` / `SecretCover`)、竖直崩塌墙 (`CrumbleBlock`)、禁冲刺飞翼草莓以及 **180 BPM 蓝粉交替节拍砖块 (`CassetteBlock`)** 地下磁带殿堂。
- **无损像素管线与 48kHz 原声动态音景**：`320×180` 原生像素 `SubViewport` 整数放大（1280×720 4× / 2K 8×）+ `PointLight2D` 动态光源 + `GPUParticles2D` 双层雪花 + 4 个自定义 GPU 着色器 + 54 条 48kHz 原声 WAV、45 秒风雪环境音、主曲 4 阶声场与 125 BPM 锁拍打击分层，以及原版级帧锁定 180 BPM D 小调磁带房步进合成器。

---

## 基础操作 / Controls

支持键盘与 Xbox / PlayStation 手柄（含原生手柄震动）：

| 按键 / 手柄 | 功能 |
| :--- | :--- |
| `← ↑ ↓ →` / `W A S D` / 左摇杆 | 移动与 8 向瞄准 |
| `C` / `J` / `Space` / 手柄 `A` | 跳跃 / 蹬墙跳 / 确认对话 |
| `X` / `K` / `Shift` / 手柄 `X/B` | 8 向冲刺 |
| `Z` / `L` / `Ctrl` / 手柄 `LB/RB` | 抓墙攀爬（暂停菜单可切换按住/按键模式） |
| `E` / `F` / `Enter` / 手柄 `Y` | 读路牌（独立交互键，不与跳跃/上键冲突） |
| `R` / 手柄 `Back` | 极速重试当前房间 |
| `F1` / `F11` (`Alt+Enter`) / `Esc` | 手感实验室与碰撞箱 / 全屏 / 暂停 |

---

## 从源码运行与测试 / Build from Source

需要 **Godot 4.8**（Standard 版本即可）：

```bash
git clone https://github.com/Rayagn/AzurePeak.git
cd AzurePeak

# 使用 Godot 4.8 打开 project.godot 按 F5 运行，或直接无头执行 39 项自动化回归测试：
godot --headless --path . --script res://tests/verify_all.gd
```

---

## 协议与第三方声明 / License & Credits

- **原创代码、着色器、关卡与脚本**：采用 **[MIT + No Capture License (MITNC-1.1)](./LICENSE)**（`SPDX-License-Identifier: LicenseRef-MITNC-1.1`，Source-Available 非 OSI 开源协议）。
- **第三方素材**：`assets/celeste64/`、`assets/models3d/` 及 `assets/audio/` 衍生音频源自官方公开的 `EXOK/Celeste64` 仓库 `Content/` 目录，版权归 **Maddy Makes Games, Inc.** 及原作者所有，仅限非商业同人用途，**不适用 MITNC-1.1**；完整版权与致谢详见 [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)。
- **游戏引擎**：[Godot Engine 4.8](https://godotengine.org/)（MIT License）。
