# Changelog

All notable changes to **Azure Peak (蔚蓝山巅)** are documented in this file.
This project follows [Semantic Versioning](https://semver.org/) (`MAJOR.MINOR.PATCH`).

## [1.2.0] - 2026-12-27

### Added
- **第一章《遗忘都市》18 房二维立体连通大地图重构（4 大子区域 × 8 座 3D 地标）**：
  - 全四向声明式门户与上下立体支线回环（`1-2W` 西翼飞檐、`1-3U` 拔塞飞翼水塔、`1-5U` 滑块回程栈桥、`1-6U` 地下节拍磁带殿堂），支持 `Top-Exit Auto-Pop` 与首次跨区 `2.2s` 章节地图浮层。
  - 砍除中后段全部空平地走廊，仅保留首尾 `1-1R` 篝火雪坡与 `1-8B` 暮色纪念碑双入口静谧营地；重构为 **18 颗草莓 + 1 盘 B 面磁带**、全章严控 **8 颗回冲水晶**，14 处核心机关全部通过自动化删去必要性证明。
  - 新增 `1-6` 精确 `5px` 下蹲钻底刺暗门、`1-4B` 封闭桥墩下冲暗室，以及**会话级暗墙/隐藏密室持久化**（本次游玩死亡/重试/跨房往返均保持破开与揭幕，回菜单重进才重新封闭）。
- **三幕式「地下·节拍磁带殿堂 (`1-6U`)」与 B 面磁带彩蛋收集**：
  - 1:1 复刻原版《蔚蓝》**蓝粉交替节拍砖块 (`CassetteBlock`)**：含原版重叠防夹死宽容机制、砖内 4 格心跳节拍灯条、蓝粉同步脉冲霓虹标牌与动态点光源。
  - 自研原版级**帧锁定 180 BPM D 小调步进合成器 BGM**（8 小节完整和弦进行 + 蓝/粉双音色 + 第 5/6/7 拍调内渐强倒数音阶），音画与砖块落锁 100% 零漂移合一，配以官方进出磁带房原声（`cassette_enter`/`cassette_exit`）。
  - 新增可收集 **第一章 B 面磁带（`cassette_ch1`）**，空中收录自动回满冲刺与体力并永久存档，在选关界面（`1-6 [♪]`）、章节地图与终点明信片（`磁带 ♪`）同步点亮。
- **第一章 4 阶动态音乐演进与 3D 山麓实景重构**：
  - 修复 Godot 4.8 QOA 采样循环截断，解锁第一章主曲 `bgm_snow` 完整 **2 分 47 秒** 编曲；打造 4 大区域鲜明可闻的 DSP 声场演进 + **125.0 BPM 锁拍打击律动层**（严守跨章节预留契约，`Inner_Goth` 等曲目保留给后续章节）。
  - 重构 3D 标题雪山为符合世界观的**下山麓《遗忘都市》8 座地标微缩实景**并彻底消除俯冲镜头穿模；选关菜单升级为单列顺序 `1-1 ~ 1-8` 导航。
- **自动化难度曲线评估与 39 项全量回归门禁**：
  - 新增 `tests/measure_difficulty.gd` 与 `tests/routes.json`（全 18 房确定性路线校验、主线连穿与机关必要性删去证明）；`tests/verify_all.gd` 扩充至 **39 项自动化回归测试（39 PASS / 0 FAIL）**。

### Fixed
- 补齐 1:1 `Player.cs` 整数步进载人位移（`move_x_exact`/`move_y_exact`）、顶刺滑块防误翻保护与砖底防滑脱保护，显著提升滑块抓握与高速骑乘稳定性。
- 修复 `1-2B` 弹簧贴附可碎暗墙与未破暗墙下沿积雪穿帮问题，移除 `1-1B` 悬空突兀的背景钢柱，并将 `1-4B` 桥墩改造为必须下冲砸穿裂纹桥面方可进入的真正封闭密室。

## [1.1.1] - 2026-12-27

### Fixed
- **修复 720p/1080p/2K 主菜单玻璃面板纵向溢出裁切**：为 `scripts/ui_manager.gd` 中所有启用 `AUTOWRAP_WORD_SMART` 自动折行的标签补齐精确最小宽度约束，并将标题主菜单玻璃卡片高度锁定在 `588px`（`y=62..650`，远低于 `720px` 底边），彻底解决旧版菜单底部统计栏、版本号与更新提示被挤出屏幕下沿的问题；同时在自动化测试 #32 中新增 `menuH <= 630` 布局回归门禁。
- **接入 Clash Verge 同款静态 `latest.json` 零限流在线更新通道**：GitHub Actions 每次发版同步产出并托管静态 `latest.json` 版本清单；游戏内「选项设置 → 检查在线更新」优先直拉 `releases/latest/download/latest.json`（彻底规避共享/NAT IP 访问 `api.github.com` 触发 `HTTP 403 API rate limit exceeded` 限流报错），仅在极旧版本缺失清单时平滑回退至 API 并给出清晰提示。

## [1.1.0] - 2026-12-27

### Added
- **开机电影级 Logo 渐显过场与风雪音频体系**：
  - 启动新增像素雪山徽标渐显动画（随时可按键跳过），配以官方原版 `ui_gameboot` 钟鸣和弦与 45 秒无缝循环雪山风雪环境音（`amb_wind.wav`），风雪随房间风力动态呼吸。
  - 接入官方标题画面专属配乐 `bgm_title.wav`（`Celeste_Fragments_-_Title_Screen`），与第一章游玩主旋律 `bgm_snow.wav` 实现双轨平滑交叉淡化。
  - 接入官方菜单上下滚动、选项开关与明信片翻页原声，48kHz 官方原声扩充至 **52 条**（全部启用 Godot QOA 压缩）。
- **纯键盘 / 手柄沉浸式原版菜单与「选项设置 · OPTIONS」面板**：
  - 启动直接进入 **无边框全屏** 并自动隐藏鼠标光标，游戏内 HUD 移除鼠标按钮，全 7 层界面（标题、选关、选项、操作说明、暂停、通关明信片、更新弹窗）100% 支持键盘（`↑↓←→ / WASD / C / X / Esc`）与手柄（十字键 / 左摇杆 / A / B）导航。
  - 选关界面用方向键/摇杆切换房间时，右侧实时 3D 雪山镜头同步沿山体攀升预览。
  - 新增原版风格「选项设置」面板：支持无边框全屏/窗口切换、背景音乐开关、总音频静音、抓墙攀爬模式（按住/按键切换）、**屏幕震动强度（100% / 50% / 关闭）**、原生手柄震动、进阶身法提示与手动检查在线更新（全部持久化写入存档，绝不后台私自弹窗打扰）。
- **5 重 Windows 切屏与系统稳定性保护**：
  - 严格采用 DWM 原生无边框全屏（严禁独占全屏）+ 开启 VSync + 前台 120 FPS 封顶；切出微信/桌面或最小化瞬间自动暂停、停震动、恢复系统光标、冻结 2D/3D 双视口渲染并降频至 12 FPS 低功耗模式（GPU 占用瞬降近 0%），切回清零时间累积杜绝补帧卡顿。

### Fixed
- **彻底修复旧版开场四重混音冲突**：新增单通道不重叠乐句轨 `_stinger_player` 与平滑 BGM 淡入淡出/避让（Ducking），消除旧版中 `ui_start.wav`（5.27s）重复叠加、随机走音以及与 BGM 和聚光灯开场音互相打架的问题。
- **回归测试扩充至 34 项**：新增音频防混叠、纯键盘/手柄菜单与 3D 选关联动、切屏零 GPU 保护、开机 Logo 与双曲交叉淡化 4 项自动化测试门禁（**34 PASS / 0 FAIL**）。

## [1.0.0] - 2026-12-26

### Added
- **Pure Chapter 1: Forsaken City (8 Multi-Screen Rooms)**: Complete 1A/1B-inspired progression featuring Traffic-Light ZipMovers (rebuilt 9-slice steel housing, dual pulley cogs, synced chain ropes, rotating inner gear), Chapter 1 FallingBlocks, 1:1 wooden AutoJump Springs, cracked DashBlock secret chambers, vertical CrumbleWalls, Winged Strawberries, and mid-room Checkpoints.
- **1:1 *Celeste* Movement & Physics**: Sub-pixel remainder collision, 30px jump height, 68px running jump, 6-frame coyote time & jump buffer, 4px corner correction, 3-frame hitstop, WaveDash, Wallbounce, LiftBoost, and 1:1 `WindMove` (ground crouch anchor & 3px upwind wall shelter).
- **Real-Time 3D Mount Celeste Title Screen & Silky Menu Transitions**: Sculpted low-poly 3D alpine mountain with Forsaken City cliff ruins, official *Celeste 64* 3D models (animated Madeline, waving Summit Flag, floating Strawberry, snow pines), 3D aurora/snowstorm, 5-state `Camera3D` orbits & dive-into-mountain start transition, plus `Tween`-animated menus.
- **Pixel-Perfect 2D Rendering & Audio**: Native `320×180` pixel SubViewport (4× / 8× integer crispness), 4 custom GPU shaders (`dash_ripple`, `spotlight_wipe`, `angled_wipe`, `snow_atmosphere`), dynamic `PointLight2D` lighting, `GPUParticles2D` snow, and 46 official 48kHz WAV SFX + stereo BGM.
- **Software Packaging, In-Game Auto-Updater & Zero-Residue Uninstaller**:
  - Standalone Windows x64 GUI executable (`AzurePeak.exe` + `AzurePeak.pck`) with custom multi-resolution pixel `.ico`, dark-night boot splash, and local SHA-256 Authenticode code signing.
  - Official Inno Setup Windows Installer (`AzurePeak-Setup-v1.0.0.exe`, fixed `AppId` with `UsePreviousAppDir=yes`) remembering the user's chosen directory across upgrades while preserving `%APPDATA%\AzurePeak\` saves, paired with a surgical zero-residue uninstaller (removes 100% of managed program files, shortcuts, Uninstall registry entry, exclusive `%TEMP%\AzurePeakUpdate` cache, and optional full `%APPDATA%\AzurePeak\` wipe without ever touching unrelated files).
  - Full in-game GitHub Releases auto-updater modal (`UpdateChecker` + `UIManager`) with automatic Installed vs. Portable mode routing, streaming progress bar, mandatory `SHA-256` verification against `SHA256SUMS.txt`, silent in-place installer upgrade (`/RELAUNCH`), and rollback-protected portable zip hot-swap.
  - Automated SemVer version bump pipeline (`release_version.ps1`), 30-test headless verification suite (`tests/verify_all.gd`), and GitHub Actions release workflow (`.github/workflows/release.yml`) publishing Setup EXE, Portable ZIP, and combined `SHA256SUMS.txt`.
  - Original code, shaders, scripts, and docs licensed under **MIT + No Capture License (`MITNC-1.1` / `LicenseRef-MITNC-1.1`)**, with full `LICENSE.txt` and `NOTICE.txt` bundled in every installer and portable distribution package.
