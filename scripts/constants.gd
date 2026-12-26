# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name CelesteConstants
extends RefCounted

# 核心分辨率与原版 Celeste 320x180 像素网格常数（1280x720 = 4x，2K 2560x1440 = 8x 精确整数倍）
const SCREEN_W: int = 320
const SCREEN_H: int = 184   # 40 x 23 瓦片 (8x8)
const VIEW_W: int = 320
const VIEW_H: int = 180     # 严格 16:9 视口，上下各 2px 嵌入边墙
const VIEW_OFFSET_Y: int = 2
const CANVAS_W: int = 1280
const CANVAS_H: int = 720
const RENDER_SCALE: int = 4
const TILE_SIZE: int = 8
const FIXED_DT: float = 1.0 / 60.0

# 版本与发行配置（已绑定 GitHub Releases，游戏内「检查更新」自动拉取最新安装包/绿色包并 SHA-256 校验）
const SAVE_FORMAT_VERSION: int = 1
const GITHUB_REPO: String = "Rayagn/AzurePeak"

# 默认原版 Player.cs 精确物理参数
const DEFAULT_PHYS: Dictionary = {
	"max_run": 90.0,
	"run_accel": 1000.0,
	"run_reduce": 400.0,
	"air_mult": 0.65,
	"duck_friction": 500.0,
	"gravity": 900.0,
	"half_grav_threshold": 40.0,
	"max_fall": 160.0,
	"fast_max_fall": 240.0,
	"fast_max_accel": 300.0,
	"jump_speed": -105.0,
	"jump_h_boost": 40.0,
	"var_jump_time": 0.20,
	"jump_grace_time": 0.10,
	"jump_buffer_time": 0.10,
	"dash_buffer_time": 0.085,
	"wall_jump_check_dist": 3,
	"wall_jump_h_speed": 130.0,
	"wall_jump_force_time": 0.16,
	"wall_slide_start_max": 20.0,
	"wall_slide_time": 1.2,
	"climb_max_stamina": 110.0,
	"climb_tired_threshold": 20.0,
	"climb_up_cost": 45.45,
	"climb_still_cost": 10.0,
	"climb_jump_cost": 27.5,
	"climb_up_speed": -45.0,
	"climb_down_speed": 80.0,
	"climb_accel": 900.0,
	"climb_grab_y_mult": 0.2,
	"climb_hop_x": 100.0,
	"climb_hop_y": -120.0,
	"climb_hop_force_time": 0.2,
	"climb_no_move_time": 0.1,
	"wall_boost_time": 0.2,
	"dash_speed": 240.0,
	"end_dash_speed": 160.0,
	"end_dash_up_mult": 0.75,
	"dash_time": 0.15,
	"dash_attack_extra": 0.08,
	"dash_cooldown": 0.20,
	"dash_refill_cooldown": 0.10,
	"dash_freeze_time": 0.05,
	"dash_corner_correction": 4,
	"upward_corner_correction": 4,
	"super_jump_h": 260.0,
	"super_jump_speed": -105.0,
	"hyper_jump_h": 325.0,
	"hyper_jump_speed": -90.0,
	"super_wall_jump_h": 170.0,
	"super_wall_jump_speed": -130.0,
	"super_wall_jump_var_time": 0.25,
	"super_wall_jump_force_time": 0.12,
	"super_wall_jump_check_dist": 5,
	"lift_x_cap": 250.0,
	"lift_y_cap": -130.0,
	"lift_boost_grace": 0.18,
	"spring_jump_speed": -185.0,
	"spring_var_jump_time": 0.20,
	"spring_side_x": 240.0,
	"spring_side_y": -140.0,
	"spring_side_force_time": 0.30,
	"gravity_scale": 1.0,
	"time_scale": 1.0,
	"max_dashes": 1,
	"infinite_stamina": false,
	"rumble_enabled": true
}

# 鲜亮原版发色与调色板
const HAIR_RED: Color = Color("#d93838")
const HAIR_RED_LIGHT: Color = Color("#ff6b6b")
const HAIR_BLUE: Color = Color("#2cb6ff")
const HAIR_BLUE_LIGHT: Color = Color("#8cf0ff")
const HAIR_PINK: Color = Color("#ff6ec7")
const HAIR_PINK_LIGHT: Color = Color("#ffc2eb")
const HAIR_WHITE: Color = Color("#ffffff")

static func approach(val: float, target: float, max_move: float) -> float:
	if val > target:
		return maxf(val - max_move, target)
	return minf(val + max_move, target)

static func sign_i(v: float) -> int:
	if v > 0.0:
		return 1
	if v < 0.0:
		return -1
	return 0

static func rects_overlap(ax: float, ay: float, aw: float, ah: float, bx: float, by: float, bw: float, bh: float) -> bool:
	return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
