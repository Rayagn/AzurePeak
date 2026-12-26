# Celeste 64 官方素材包（本地副本）

- 来源：<https://github.com/ExOK/Celeste64>
- 下载分支 / 提交：`main` @ `6edfe1ebd2a21a6134d7675a28e357891025407e`（2026-09-07）
- 下载日期：2026-12-18
- 本地位置：`assets/celeste64/Content/`
- 原仓库说明与授权：`assets/celeste64/README-Celeste64.md`

## 授权与声明

Celeste IP 及 `Content/` 目录内全部内容归 **Maddy Makes Games, Inc.** 所有。
根据官方仓库 README：

> We're fine with non-commercial Mods / Levels / Fan Games using assets from the `Content` folder as long as it's clear it is not made by the Celeste team or endorsed by us.

即：允许非商业的 Mod / 关卡 / 同人游戏使用 `Content/` 中的素材，但必须明确说明
**并非 Celeste 团队制作，也未获得其认可或背书**。

本项目为个人、非商业同人作品，与 Celeste 团队及 Maddy Makes Games 无关，未获其认可或背书。
若公开分享，请保持非商业性质并保留以上声明。原仓库 `Source/` 为 MIT 许可，本次本地副本未包含 `Source/`。

## 已下载内容

共 292 个文件，约 58 MB（`Content/` 原样保留）：

| 目录 | 文件数 | 约占用 | 说明 |
| --- | ---: | ---: | --- |
| `Models/` | 87 | 40.3 MB | `.glb` 3D 模型与 `.blend` 源文件 |
| `Audio/` | 5 | 10.0 MB | FMOD `.bank` 音频库 |
| `Textures/` | 54 | 3.0 MB | 2D 贴图、明信片、天空盒 |
| `Faces/` | 64 | 2.2 MB | 256×256 角色表情 |
| `Maps/` | 12 | 1.5 MB | TrenchBroom 地图 |
| `Fonts/` | 2 | 0.8 MB | 字体 |
| `Sprites/` | 32 | 0.1 MB | UI 精灵、粒子、控制提示 |
| `Shaders/` | 29 | 0.1 MB | 着色器源码与编译产物 |
| `Text/` | 3 | 0.1 MB | 英语 / 德语 / 韩语文本 |

## 与本项目 2D 引擎的配合

当前项目是 2D Canvas 引擎，不能直接加载 `.glb`、FMOD `.bank` 或 Celeste 64 的 `.map`。
可直接作为 2D 图片使用的素材示例：

- 通关明信片：`Content/Textures/Postcards/ForsakenCity.png`（960×720）
- 角色表情：`Content/Faces/madeline/*.png`（256×256）
- UI 图标：`Content/Sprites/icon_strawberry.png`、`icon_skull.png` 等
- 背景 / 天空盒贴图：`Content/Textures/Skyboxes/city.png`（1280×960）

需要自动替换现有画面时，可将对应 PNG 复制到 `assets/custom/` 的插槽文件名，或扩展加载器。
