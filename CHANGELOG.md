# Changelog

All notable changes to **Azure Peak (蔚蓝山巅)** are documented in this file.
This project follows [Semantic Versioning](https://semver.org/) (`MAJOR.MINOR.PATCH`).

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
