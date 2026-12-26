# AZURE PEAK · 蔚蓝山巅

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-8A2BE2.svg)](./LICENSE)
[![Engine: Godot 4.8](https://img.shields.io/badge/Engine-Godot%204.8-478CBF.svg)](https://godotengine.org/)
[![Release](https://img.shields.io/github/v/release/Rayagn/AzurePeak?label=Release&color=2cb6ff)](https://github.com/Rayagn/AzurePeak/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/Rayagn/AzurePeak/release.yml?label=CI%20%26%2030%20Tests)](https://github.com/Rayagn/AzurePeak/actions)

> **非官方非商业同人作品声明 / Non-Commercial Fan Project Disclaimer**  
> 本项目为个人非商业同人学习与娱乐作品，与 *Celeste* 官方开发团队（Maddy Makes Games / Extremely OK Games）无关，未获其官方认可或背书。  
> 本仓库原创代码、着色器、关卡布局与构建/安装脚本采用 **[MIT + No Capture License (MITNC-1.1)](./LICENSE)**（`SPDX-License-Identifier: LicenseRef-MITNC-1.1`，Source-Available 非 OSI 开源协议，禁止受排除 AI 实验室抓取与不对称使用）；`assets/celeste64/`、`assets/models3d/` 及衍生音频素材版权归 **Maddy Makes Games, Inc.** 及原作者所有，依官方 `EXOK/Celeste64` 许可条款仅限非商业同人用途（详见 [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)）。

一款基于 **Godot 4.8** 开发的《蔚蓝 (Celeste)》第一章《遗忘都市》风格精准平台跳跃游戏：拥有 **实时 3D 旋转雪山标题界面**、**`320×180` 无损整数像素渲染管线**、**1:1 标定的原版物理与进阶身法**、**4 套自定义 GPU 着色器**、**46 条 48kHz 原声音效**、**标准 Windows 安装/无残留卸载与游戏内一键自动更新体系**，以及 **30 项自动化回归测试**。

---

## 实机预览 / Screenshots

| 实时 3D 雪山主菜单与镜头运镜 | 第一章重制红绿灯滑块 (`ZipMover`) |
| :---: | :---: |
| ![3D Mount Celeste Title](./docs/screenshots/title_3d_mountain.png) | ![ZipMover Room](./docs/screenshots/gameplay_zipmover.png) |
| **第一章巨石坠落块 (`FallingBlock`) 与飞翼草莓** | **遗忘之巅双滑块接力登顶** |
| ![FallingBlock Room](./docs/screenshots/gameplay_fallingblocks.png) | ![Summit Finale](./docs/screenshots/gameplay_summit.png) |

---

## 核心特性 / Features

- **实时 3D 蔚蓝雪山标题与丝滑菜单动效**（`scripts/mountain_3d.gd` + `scripts/ui_manager.gd`）：
  - 程序化低多边形折面雪峰 + 遗忘都市悬崖废墟 + 官方 `Celeste 64` 3D 模型（带骨骼待机动画的红发 Madeline、峰顶飘动旗帜、旋转 3D 草莓、卫星天线与雪松林）。
  - 5 段 `Camera3D` 电影级平滑运镜（开场云海拉升 → 主菜单偏心构图 → 选关沿山体攀升预览 → 俯冲入山无缝切入关卡），进 2D 游玩后 3D 视口自动休眠零性能开销。
- **1:1 对标原版 `Player.cs` 精准手感和物理**：
  - 整数像素 + 余数步进碰撞；满跳高 `30px`、满速横跳 `68px`、单冲 `39px`、跳板无按键 `AutoJump` 满高 `68px`。
  - 6 帧土狼时间与跳跃缓冲、4px 头顶/冲刺角落校正、精准 3 帧顿帧、**WaveDash (325 px/s)**、**Wallbounce**、**LiftBoost**、以及 1:1 **`WindMove`**（地面下蹲 `DuckWindMult=0` 完全抗风 + 迎风墙 3px 遮风）。
- **纯第一章《遗忘都市》8 关体量**：
  - 重制双端铸铁滑轮红绿灯滑块 (`ZipMover`)、巨石坠落块 (`FallingBlock`)、木板跳板 (`Spring`)、无缝裂纹暗墙 (`DashBlock`)、竖直崩塌墙 (`CrumbleBlock`)、禁冲刺飞翼草莓与中途存档点。
- **GPU 渲染管线 & 音频**：
  - `320×180` 像素 `SubViewport` 整数放大（1280×720 4× / 2K 8×）+ `PointLight2D` 实时 2D 点光源 + `GPUParticles2D` 双层雪花 + 4 个自定义 GPU 着色器（`dash_ripple`、`spotlight_wipe`、`angled_wipe`、`snow_atmosphere`）。
  - 46 条 48kHz 原声 WAV 音效 + 立体声雪山配乐循环。

---

## 快速下载、安装与无残留卸载 / Download, Auto-Update & Clean Uninstall

前往右侧 **Releases** 下载任一发行形态（附带统一 `SHA256SUMS.txt` 哈希清单）：

- **标准安装版（推荐）— `AzurePeak-Setup-vX.Y.Z.exe`**：
  - 安装时可自由选择任意路径（默认免 UAC 单用户安装，无需管理员弹窗）。
  - **路径记忆原地更新**：后续版本在游戏内点击「检查更新 → 立即下载并原地更新」（或直接运行新版安装包），会自动沿用您上次选定的安装目录原地平滑覆盖，**完整保留 `%APPDATA%\AzurePeak\` 下的草莓与速通存档**，并自动重启新版。
  - **一键彻底无残留卸载**：支持通过 Windows「设置 → 应用」或「开始菜单 → 卸载 Azure Peak」一键卸载。卸载器**严格只删除本软件自身登记的程序文件、快捷方式、卸载注册表项与专属 `%TEMP%\AzurePeakUpdate` 缓存**；若安装目录已空则自动清理目录，若目录中混有您的其他个人文件则**100% 安全保留绝不误删**；卸载末尾提供一键确认框，选择「是」即可连同 `%APPDATA%\AzurePeak\` 存档与着色器缓存一口气彻底清干净，实现真正的**零残留且不影响任何其他软件**。
- **绿色便携版 — `AzurePeak-vX.Y.Z-win64.zip`**：
  - 解压后双击 `AzurePeak.exe` 即可运行（请保持 `AzurePeak.exe` 与 `AzurePeak.pck` 同目录）。
  - 同样支持游戏内一键下载、强制 `SHA-256` 校验与带失败自动回滚的原地热替换升级。
- **源码调试（开发者）**：使用 **Godot 4.8** 打开根目录下的 `project.godot`，按 `F5` 即可运行；或运行无头自动化验证：
  ```bash
  godot --headless --path . --script res://tests/verify_all.gd
  ```

---

## 基础操作 / Controls

| 按键 / 手柄 | 功能 |
| :--- | :--- |
| `← ↑ ↓ →` / `W A S D` / 左摇杆 | 移动与 8 向瞄准 |
| `C` / `J` / `Space` / 手柄 `A` | 跳跃 / 蹬墙跳 / 确认对话 |
| `X` / `K` / `Shift` / 手柄 `X/B` | 8 向冲刺 |
| `Z` / `L` / `Ctrl` / 手柄 `LB/RB` | 抓墙攀爬（暂停菜单可切按键模式） |
| `E` / `F` / `Enter` / 手柄 `Y` | 读路牌（独立交互键，不冲突跳跃/上键） |
| `R` / 手柄 `Back` | 极速重试当前房间 |
| `F1` / `F11` (`Alt+Enter`) / `Esc` | 手感实验室与判定框 / 全屏 / 暂停 |

---

## 版本迭代与发版流程 / Version Iteration & Release Workflow

本项目遵循 [Semantic Versioning](https://semver.org/)（见 [VERSION](./VERSION) 与 [CHANGELOG.md](./CHANGELOG.md)）：

1. **在线更新已预绑定**：[scripts/constants.gd](./scripts/constants.gd) 中 `GITHUB_REPO` 已配置为 `"Rayagn/AzurePeak"`，发布 GitHub Release 后玩家在游戏内点击「检查更新」即可自动获取新版。
2. **本地一键升版本 + 自动跑测 + 打包**：
   - 双击 [版本迭代发版.bat](./版本迭代发版.bat)，或在 PowerShell 执行：
     ```powershell
     .\release_version.ps1 -Bump patch -Notes "修复关卡细节与手感微调" -CommitAndTag
     # 或新功能升级 minor (1.0.0 -> 1.1.0) / 大版本升级 major (1.0.0 -> 2.0.0)
     ```
   - 脚本会自动同步更新 `VERSION`、`project.godot`、`export_presets.cfg`、`CHANGELOG.md`，执行全部 30 项回归测试，生成本机已签名版 (`../AzurePeak_Release/`) 与纯净上传成品（`../AzurePeak_Release/dist/AzurePeak-Setup-vX.Y.Z.exe` 安装包、`AzurePeak-vX.Y.Z-win64.zip` 绿色包及联合 `SHA256SUMS.txt`），并自动创建 Git 提交与版本标签 `vX.Y.Z`。
3. **推送标签自动触发 GitHub Actions 云端发版**：
   ```bash
   git push origin main --tags
   ```
   GitHub Actions（[.github/workflows/release.yml](./.github/workflows/release.yml)）会自动运行 30 项测试、同时编译 Windows 标准安装/卸载程序与绿色便携包并发布至 **GitHub Releases**，已安装旧版本的玩家点击游戏内「检查更新」即可弹出更新日志卡片并一键校验下载、原地覆盖升级。
