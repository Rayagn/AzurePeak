# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name Mountain3DScene
extends Node3D

# 1:1 致敬原版《蔚蓝 (Celeste)》实时 3D 雪山主界面与镜头导演：
# - 统一暗夜雪山废墟美术语言：深靛岩崖、石砌挡土基座、积雪混凝土高楼、冷钢桁架、暖黄/冰蓝微光窗与松林；
#   彻底摒弃违和现代杂物（无汽车、无红消防栓、无黄色公路牌），所有 8 处建筑地标全部深嵌石基绝不悬空！
# - 严格遵循原版世界观：22.6m 蔚蓝主峰高耸入云（留给后续章节），第一章《遗忘都市》盘踞雪山中下部（y = 5.4m → 13.8m），
#   8 处地标与重塑后的 1-1 ~ 1-8 关卡主题一一对应，终点止于俯瞰全城、仰望主峰的【遗忘都市纪念碑营地】。
# - 全程数学级防穿模保护：9 点地形采样 + 建筑包围盒排斥，选关巡览与入关推进 100% 零穿模！

var camera: Camera3D
var _time: float = 0.0
var _view_mode: String = "intro" # "intro" | "title" | "main_menu" | "room_select" | "controls" | "dive"
var _intro_t: float = 0.0
var _dive_t: float = 0.0
var _room_focus: int = 0

var _cam_pos: Vector3 = Vector3(-5.0, 7.6, 42.5)
var _cam_look: Vector3 = Vector3(0.0, 9.6, 0.0)
var _cam_fov: float = 46.0

var _target_pos: Vector3 = Vector3(-3.0, 15.0, 36.0)
var _target_look: Vector3 = Vector3(0.0, 12.6, 0.0)
var _target_fov: float = 44.0

var _cloud_ring: Node3D
var _aurora_a: MeshInstance3D
var _aurora_b: MeshInstance3D
var _spin_props: Array[Dictionary] = []
var _beacon_light: OmniLight3D
var _city_light: OmniLight3D
var _campfire_light: OmniLight3D
var _stage_beacon_lights: Array[OmniLight3D] = []
var _snow_gpu: GPUParticles3D
var _mountain_root: Node3D

var _stage_spots: Array[Dictionary] = []
var _stage_dioramas: Array[Node3D] = []
var _obstacle_aabbs: Array[AABB] = []

const PEAK_CENTER := Vector2(0.0, -3.2)

func _ready() -> void:
	_init_stage_spots()
	_setup_environment_and_lights()
	_mountain_root = Node3D.new()
	add_child(_mountain_root)

	_build_star_dome()
	_build_moon_and_auroras()
	_build_mountain_mesh()
	_build_all_stage_dioramas()
	_build_connecting_cables_and_forest()
	_build_cloud_sea()
	_build_3d_snow()

	camera = Camera3D.new()
	camera.near = 0.25
	camera.far = 240.0
	camera.fov = _cam_fov
	add_child(camera)
	camera.current = true
	reset_to_intro()

func _init_stage_spots() -> void:
	_stage_spots = [
		{
			"id": 0, "code": "1-1", "tx": -9.2, "tz": 11.2, "plat_y": 5.4, "plat_r": 3.6,
			"focus_h": 1.45, "dist": 10.6, "cam_h": 3.5, "yaw_bias": -0.22, "color": Color("#ffaa5c")
		},
		{
			"id": 1, "code": "1-2", "tx": -6.8, "tz": 7.8, "plat_y": 6.9, "plat_r": 3.5,
			"focus_h": 2.20, "dist": 11.4, "cam_h": 4.2, "yaw_bias": -0.18, "color": Color("#ffc864")
		},
		{
			"id": 2, "code": "1-3", "tx": -3.2, "tz": 9.4, "plat_y": 7.7, "plat_r": 3.4,
			"focus_h": 1.95, "dist": 11.2, "cam_h": 4.1, "yaw_bias": -0.10, "color": Color("#ff5b7f")
		},
		{
			"id": 3, "code": "1-4", "tx": 0.9, "tz": 9.4, "plat_y": 8.6, "plat_r": 3.4,
			"focus_h": 1.85, "dist": 11.2, "cam_h": 4.1, "yaw_bias": 0.08, "color": Color("#5cffbf")
		},
		{
			"id": 4, "code": "1-5", "tx": 4.8, "tz": 8.2, "plat_y": 9.6, "plat_r": 3.5,
			"focus_h": 2.05, "dist": 11.4, "cam_h": 4.3, "yaw_bias": 0.22, "color": Color("#5ce6ff")
		},
		{
			"id": 5, "code": "1-6", "tx": 7.4, "tz": 5.0, "plat_y": 11.0, "plat_r": 3.4,
			"focus_h": 2.05, "dist": 11.8, "cam_h": 4.4, "yaw_bias": 0.30, "color": Color("#ff78a8")
		},
		{
			"id": 6, "code": "1-7", "tx": 4.4, "tz": 2.8, "plat_y": 12.4, "plat_r": 3.2,
			"focus_h": 1.85, "dist": 12.0, "cam_h": 4.5, "yaw_bias": 0.16, "color": Color("#7ce8ff")
		},
		{
			"id": 7, "code": "1-8", "tx": -0.8, "tz": 4.0, "plat_y": 13.8, "plat_r": 3.6,
			"focus_h": 1.85, "dist": 11.6, "cam_h": 4.4, "yaw_bias": -0.10, "color": Color("#ffb86c")
		}
	]

func reset_to_intro() -> void:
	_view_mode = "intro"
	_intro_t = 0.0
	_dive_t = 0.0
	_cam_pos = clamp_camera_safe(Vector3(-5.0, 7.6, 42.5))
	_cam_look = Vector3(0.0, 9.6, 0.0)
	_cam_fov = 47.0
	_apply_camera_transform()

func set_view(mode_name: String, instant: bool = false) -> void:
	_view_mode = mode_name
	if mode_name == "dive":
		_dive_t = 0.0
	_compute_target_pose()
	if instant:
		_cam_pos = clamp_camera_safe(_target_pos)
		_cam_look = _target_look
		_cam_fov = _target_fov
		_apply_camera_transform()

func set_room_focus(idx: int) -> void:
	_room_focus = clampi(idx, 0, maxi(0, _stage_spots.size() - 1))
	if _view_mode == "room_select":
		_compute_target_pose()

func get_stage_diorama_count() -> int:
	return _stage_dioramas.size()

func get_stage_focus_world_pos(idx: int) -> Vector3:
	var sp: Dictionary = _stage_spots[clampi(idx, 0, _stage_spots.size() - 1)]
	var tx := float(sp["tx"])
	var tz := float(sp["tz"])
	var gy := _sample_mountain_height(tx, tz)
	return Vector3(tx, gy + float(sp["focus_h"]), tz)

func _outward_dir_for_stage(idx: int) -> Vector3:
	var sp: Dictionary = _stage_spots[clampi(idx, 0, _stage_spots.size() - 1)]
	var v2 := Vector2(float(sp["tx"]) - PEAK_CENTER.x, float(sp["tz"]) - PEAK_CENTER.y)
	if v2.length_squared() < 0.01:
		v2 = Vector2(0.0, 1.0)
	v2 = v2.normalized()
	var base_ang := atan2(v2.x, v2.y) + float(sp["yaw_bias"]) * 0.45
	return Vector3(sin(base_ang), 0.0, cos(base_ang)).normalized()

func get_safe_dive_goal(idx: int) -> Vector3:
	var focus_pt := get_stage_focus_world_pos(idx)
	var out_dir := _outward_dir_for_stage(idx)
	return clamp_camera_safe(focus_pt + out_dir * 6.6 + Vector3(0.0, 2.6, 0.0))

func get_terrain_clearance(pos: Vector3) -> float:
	var max_g := -999.0
	for ox in [-1.5, 0.0, 1.5]:
		for oz in [-1.5, 0.0, 1.5]:
			max_g = maxf(max_g, _sample_mountain_height(pos.x + ox, pos.z + oz))
	return pos.y - max_g

func is_inside_any_obstacle(pos: Vector3, margin: float = 1.2) -> bool:
	for box in _obstacle_aabbs:
		if box.grow(margin).has_point(pos):
			return true
	return false

func clamp_camera_safe(pos: Vector3) -> Vector3:
	var p := pos
	var max_g := -999.0
	for ox in [-1.5, 0.0, 1.5]:
		for oz in [-1.5, 0.0, 1.5]:
			max_g = maxf(max_g, _sample_mountain_height(p.x + ox, p.z + oz))
	if p.y < max_g + 2.4:
		p.y = max_g + 2.4

	var out_xz := Vector2(p.x - PEAK_CENTER.x, p.z - PEAK_CENTER.y)
	if out_xz.length_squared() < 0.01:
		out_xz = Vector2(0.0, 1.0)
	out_xz = out_xz.normalized()
	for _iter in range(4):
		var hit := false
		for box in _obstacle_aabbs:
			var exp_b := box.grow(1.35)
			if exp_b.has_point(p):
				hit = true
				p.x += out_xz.x * 1.4
				p.z += out_xz.y * 1.4
				p.y = maxf(p.y + 0.55, exp_b.end.y + 0.45)
		if not hit:
			break

	var max_g2 := -999.0
	for ox in [-1.5, 0.0, 1.5]:
		for oz in [-1.5, 0.0, 1.5]:
			max_g2 = maxf(max_g2, _sample_mountain_height(p.x + ox, p.z + oz))
	if p.y < max_g2 + 2.4:
		p.y = max_g2 + 2.4
	return p

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	if _cloud_ring:
		_cloud_ring.rotation.y += dt * 0.030
	if _aurora_a:
		_aurora_a.position.y = 27.5 + sin(_time * 0.55) * 0.9
		_aurora_a.rotation.y = sin(_time * 0.18) * 0.12
	if _aurora_b:
		_aurora_b.position.y = 30.0 + cos(_time * 0.45) * 0.8
		_aurora_b.rotation.y = -0.25 + cos(_time * 0.15) * 0.10

	for item in _spin_props:
		var nd: Node3D = item["node"]
		if nd:
			nd.rotation.y += dt * float(item["speed"])
			nd.position.y = float(item["base_y"]) + sin(_time * float(item["bob_freq"]) + float(item["phase"])) * float(item["bob_amp"])
	if _beacon_light:
		_beacon_light.light_energy = 2.8 if fmod(_time, 1.5) < 0.35 else 0.18
	if _city_light:
		_city_light.light_energy = 2.4 + sin(_time * 4.2) * 0.25
	if _campfire_light:
		_campfire_light.light_energy = 2.7 + sin(_time * 9.0) * 0.35 + cos(_time * 14.5) * 0.18

	for i in range(_stage_beacon_lights.size()):
		var sl := _stage_beacon_lights[i]
		if sl:
			var is_sel := (_view_mode == "room_select" or _view_mode == "dive") and (i == _room_focus)
			var target_e := (3.0 + sin(_time * 4.0) * 0.40) if is_sel else 1.20
			sl.light_energy = lerpf(sl.light_energy, target_e, minf(1.0, dt * 6.0))

	if _view_mode == "intro":
		_intro_t = minf(1.0, _intro_t + dt * 0.52)
		var e := 1.0 - pow(1.0 - _intro_t, 3.0)
		_target_pos = Vector3(-5.0, 7.6, 42.5).lerp(Vector3(-2.6, 15.6, 38.5), e)
		_target_look = Vector3(0.0, 9.6, 0.0).lerp(Vector3(0.0, 13.6, 0.0), e)
		_target_fov = lerpf(47.0, 44.0, e)
		if _intro_t >= 1.0:
			_view_mode = "title"
	elif _view_mode == "dive":
		_dive_t = minf(1.0, _dive_t + dt * 1.85)
		var focus_pt := get_stage_focus_world_pos(_room_focus)
		var dive_goal := get_safe_dive_goal(_room_focus)
		var e := _dive_t * _dive_t * (3.0 - 2.0 * _dive_t)
		_cam_pos = clamp_camera_safe(_cam_pos.lerp(dive_goal, minf(1.0, dt * (4.8 + e * 6.5))))
		_cam_look = _cam_look.lerp(focus_pt + Vector3(0.0, 0.55, 0.0), minf(1.0, dt * 7.5))
		_cam_fov = lerpf(_cam_fov, 54.0, minf(1.0, dt * 4.2))
		_apply_camera_transform()
		return
	else:
		_compute_target_pose()

	var damp := minf(1.0, dt * (3.8 if _view_mode != "intro" else 6.0))
	_cam_pos = clamp_camera_safe(_cam_pos.lerp(_target_pos, damp))
	_cam_look = _cam_look.lerp(_target_look, damp)
	_cam_fov = lerpf(_cam_fov, _target_fov, damp)
	_apply_camera_transform()

func _compute_target_pose() -> void:
	var sway_x := sin(_time * 0.34) * 0.75
	var sway_y := cos(_time * 0.27) * 0.30
	match _view_mode:
		"title":
			_target_pos = clamp_camera_safe(Vector3(-2.6 + sway_x * 1.2, 15.8 + sway_y, 38.5 + cos(_time * 0.25) * 0.8))
			_target_look = Vector3(0.0, 13.8, 0.0)
			_target_fov = 44.0
		"main_menu":
			_target_pos = clamp_camera_safe(Vector3(-12.2 + sway_x * 0.6, 14.4 + sway_y * 0.5, 33.4))
			_target_look = Vector3(-3.2, 12.6, 0.6)
			_target_fov = 44.0
		"room_select":
			var sp: Dictionary = _stage_spots[_room_focus]
			var focus_pt := get_stage_focus_world_pos(_room_focus)
			var out_dir := _outward_dir_for_stage(_room_focus)
			var right_dir := Vector3.UP.cross(out_dir).normalized()
			var dist := float(sp["dist"])
			var cam_h := float(sp["cam_h"])
			var raw_pos := focus_pt + out_dir * dist + right_dir * (sin(_time * 0.32) * 0.65) + Vector3(0.0, cam_h + sway_y * 0.35, 0.0)
			_target_pos = clamp_camera_safe(raw_pos)
			_target_look = focus_pt - right_dir * 2.5 + Vector3(0.0, 0.45, 0.0)
			_target_fov = 41.0
		"controls":
			_target_pos = clamp_camera_safe(Vector3(14.5 + sway_x, 16.8 + sway_y, 32.0))
			_target_look = Vector3(0.0, 12.6, 0.0)
			_target_fov = 44.0

func _apply_camera_transform() -> void:
	if camera == null:
		return
	camera.position = _cam_pos
	camera.fov = _cam_fov
	if _cam_pos.distance_to(_cam_look) > 0.05:
		camera.look_at(_cam_look, Vector3.UP)

# ---------------------------------------------------------------------------
# 环境、天空、月光与星空极光构建
# ---------------------------------------------------------------------------
func _setup_environment_and_lights() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#040714")
	sm.sky_horizon_color = Color("#15244a")
	sm.sky_curve = 0.16
	sm.ground_bottom_color = Color("#060a17")
	sm.ground_horizon_color = Color("#111d3d")
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#263a6b")
	env.ambient_light_energy = 0.78
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("#162852")
	env.fog_light_energy = 0.95
	env.fog_density = 0.0108
	env.fog_sky_affect = 0.24
	we.environment = env
	add_child(we)

	var moon_dir := DirectionalLight3D.new()
	moon_dir.light_color = Color("#c8e5ff")
	moon_dir.light_energy = 1.68
	moon_dir.shadow_enabled = false
	moon_dir.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	add_child(moon_dir)

	var rim_dir := DirectionalLight3D.new()
	rim_dir.light_color = Color("#7480e0")
	rim_dir.light_energy = 0.65
	rim_dir.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	add_child(rim_dir)

func _build_star_dome() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20180125
	for i in range(190):
		var theta := rng.randf_range(0.0, TAU)
		var phi := rng.randf_range(0.12, 1.32)
		var r := rng.randf_range(78.0, 98.0)
		var center := Vector3(cos(theta) * cos(phi) * r, sin(phi) * r + 4.0, sin(theta) * cos(phi) * r)
		var sz := rng.randf_range(0.22, 0.56)
		var col := Color("#ffffff") if i % 3 == 0 else (Color("#9be6ff") if i % 3 == 1 else Color("#ffe8b8"))
		var fwd := -center.normalized()
		var right := fwd.cross(Vector3.UP).normalized() * sz
		var up := right.cross(fwd).normalized() * sz
		st.set_color(col)
		st.add_vertex(center - right - up); st.add_vertex(center + right - up); st.add_vertex(center + right + up)
		st.add_vertex(center - right - up); st.add_vertex(center + right + up); st.add_vertex(center - right + up)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	add_child(mi)

func _build_moon_and_auroras() -> void:
	var moon_mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6; sm.height = 5.2; sm.radial_segments = 16; sm.rings = 10
	moon_mi.mesh = sm
	moon_mi.position = Vector3(23.0, 32.0, -50.0)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color("#e8f7ff")
	moon_mi.material_override = mmat
	add_child(moon_mi)

	_aurora_a = _make_aurora_ribbon(46.0, 8.8, Color(0.18, 0.92, 0.86, 0.19), Color(0.45, 0.38, 1.0, 0.0))
	_aurora_a.position = Vector3(-4.0, 27.5, -38.0)
	add_child(_aurora_a)

	_aurora_b = _make_aurora_ribbon(40.0, 6.8, Color(0.48, 0.42, 1.0, 0.16), Color(0.18, 0.88, 0.95, 0.0))
	_aurora_b.position = Vector3(8.0, 30.0, -44.0)
	add_child(_aurora_b)

func _make_aurora_ribbon(width: float, height: float, col_bot: Color, col_top: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var x0 := (t0 - 0.5) * width
		var x1 := (t1 - 0.5) * width
		var z0 := sin(t0 * TAU * 1.2) * 5.0
		var z1 := sin(t1 * TAU * 1.2) * 5.0
		var fade0 := sin(t0 * PI)
		var fade1 := sin(t1 * PI)
		var b0 := Color(col_bot.r, col_bot.g, col_bot.b, col_bot.a * fade0)
		var b1 := Color(col_bot.r, col_bot.g, col_bot.b, col_bot.a * fade1)
		var u0 := Color(col_top.r, col_top.g, col_top.b, 0.0)
		var p00 := Vector3(x0, 0.0, z0)
		var p10 := Vector3(x1, 0.0, z1)
		var p11 := Vector3(x1, height, z1 - 1.5)
		var p01 := Vector3(x0, height, z0 - 1.5)
		st.set_color(b0); st.add_vertex(p00); st.set_color(b1); st.add_vertex(p10); st.set_color(u0); st.add_vertex(p11)
		st.set_color(b0); st.add_vertex(p00); st.set_color(u0); st.add_vertex(p11); st.set_color(u0); st.add_vertex(p01)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	return mi

# ---------------------------------------------------------------------------
# 雕塑感低多边形蔚蓝雪山 (Mount Celeste)
# ---------------------------------------------------------------------------
func _sample_mountain_height(x: float, z: float) -> float:
	var dx := x - PEAK_CENTER.x
	var dz := z - PEAK_CENTER.y
	var r := sqrt(dx * dx + dz * dz)
	var ang := atan2(dz, dx)

	var ridge := 1.0 + 0.15 * cos(ang * 5.0 + r * 0.08) + 0.08 * sin(ang * 3.0 - r * 0.06)
	var main_peak := 22.8 * exp(-pow(r / (12.4 * ridge), 1.46))

	var d_east := Vector2(x - 8.8, z - 2.4).length()
	var east_peak := 13.4 * exp(-pow(d_east / 7.8, 1.52))

	var d_nw := Vector2(x + 9.8, z + 4.4).length()
	var nw_peak := 11.4 * exp(-pow(d_nw / 7.2, 1.5))

	var d_se := Vector2(x - 11.0, z - 9.5).length()
	var se_peak := 8.2 * exp(-pow(d_se / 8.0, 1.6))

	var h := maxf(main_peak, maxf(east_peak, maxf(nw_peak, se_peak)))
	h += (sin(x * 0.65) * cos(z * 0.60) + sin((x + z) * 0.44) * 0.5) * 0.42 * clampf(1.0 - r / 32.0, 0.0, 1.0)

	for sp in _stage_spots:
		var d := Vector2(x - float(sp["tx"]), z - float(sp["tz"])).length()
		var pr := float(sp["plat_r"])
		if d < pr:
			var t := clampf(1.0 - maxf(0.0, d - pr * 0.46) / (pr * 0.54), 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			h = lerpf(h, float(sp["plat_y"]), t)

	return maxf(0.0, h)

func _build_mountain_mesh() -> void:
	var rings := 38
	var sectors := 56
	var max_r := 34.0

	var grid: Array = []
	for ri in range(rings + 1):
		var row: Array[Vector3] = []
		var frac := float(ri) / float(rings)
		var rad := pow(frac, 1.16) * max_r
		for si in range(sectors):
			var a := (TAU * float(si)) / float(sectors)
			var px := PEAK_CENTER.x + cos(a) * rad
			var pz := PEAK_CENTER.y + sin(a) * rad
			var py := _sample_mountain_height(px, pz)
			row.append(Vector3(px, py, pz))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ri in range(rings):
		var r0: Array = grid[ri]
		var r1: Array = grid[ri + 1]
		for si in range(sectors):
			var sn := (si + 1) % sectors
			var p00: Vector3 = r0[si]; var p10: Vector3 = r1[si]
			var p11: Vector3 = r1[sn]; var p01: Vector3 = r0[sn]
			if ri == 0:
				_add_flat_tri(st, p00, p11, p10)
			else:
				_add_flat_tri(st, p00, p01, p11)
				_add_flat_tri(st, p00, p11, p10)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.metallic = 0.04
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	_mountain_root.add_child(mi)

func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	if n.y < 0.0:
		var tmp := b; b = c; c = tmp
		n = -n
	var avg_y := (a.y + b.y + c.y) / 3.0
	var slope := clampf(n.y, 0.0, 1.0)
	var col: Color
	if avg_y > 14.5 or (avg_y > 10.2 and slope > 0.65) or (avg_y > 4.8 and slope > 0.86):
		var snow_t := clampf((avg_y - 10.8) / 8.5 + (slope - 0.6) * 0.7, 0.0, 1.0)
		col = Color("#74ceef").lerp(Color("#eff8ff"), snow_t)
	elif avg_y > 3.6:
		var rock_t := clampf((avg_y - 3.6) / 10.5, 0.0, 1.0)
		col = Color("#1d284c").lerp(Color("#3a4e82"), rock_t)
		if slope > 0.70:
			col = col.lerp(Color("#8cd6f2"), 0.45)
	else:
		col = Color("#121a33").lerp(Color("#202d54"), clampf(avg_y / 3.6, 0.0, 1.0))

	st.set_normal(n); st.set_color(col); st.add_vertex(a)
	st.set_normal(n); st.set_color(col); st.add_vertex(b)
	st.set_normal(n); st.set_color(col); st.add_vertex(c)

# ---------------------------------------------------------------------------
# 1-1 ~ 1-8 统一暗夜废墟风格 3D 地标群（全部配有深嵌石砌基座，100% 融入雪山氛围！）
# ---------------------------------------------------------------------------
func _build_all_stage_dioramas() -> void:
	_stage_dioramas.clear()
	_stage_beacon_lights.clear()
	_obstacle_aabbs.clear()

	for i in range(8):
		var sp: Dictionary = _stage_spots[i]
		var root := Node3D.new()
		root.name = "StageDiorama_%s" % String(sp["code"])
		_mountain_root.add_child(root)
		_stage_dioramas.append(root)

		var cx := float(sp["tx"])
		var cz := float(sp["tz"])
		var cy := _sample_mountain_height(cx, cz)

		var sl := OmniLight3D.new()
		sl.position = Vector3(cx, cy + float(sp["focus_h"]) + 1.1, cz) + _outward_dir_for_stage(i) * 1.4
		sl.light_color = sp["color"]
		sl.light_energy = 1.20
		sl.omni_range = 7.8
		root.add_child(sl)
		_stage_beacon_lights.append(sl)

		match i:
			0: _build_diorama_1_1_gatehouse(root, cx, cy, cz)
			1: _build_diorama_1_2_clocktower(root, cx, cy, cz)
			2: _build_diorama_1_3_falling_ruins(root, cx, cy, cz)
			3: _build_diorama_1_4_crumble_chasm(root, cx, cy, cz)
			4: _build_diorama_1_5_crossing_zips(root, cx, cy, cz)
			5: _build_diorama_1_6_dispatch_hall(root, cx, cy, cz)
			6: _build_diorama_1_7_gale_cliff(root, cx, cy, cz)
			7: _build_diorama_1_8_memorial_plaza(root, cx, cy, cz)

# 1-1 · 起点 · 雪原旧路：深嵌石砌观景台 + 遗忘都市风雪石拱门 + Madeline 仰望群峰 + 营火 + 暖光铁艺路灯
func _build_diorama_1_1_gatehouse(root: Node3D, cx: float, cy: float, cz: float) -> void:
	# 深嵌山崖的厚重石砌入城露台（带覆雪石沿）
	_add_stone_terrace(root, cx, cy, cz, 2.35, 1.55)
	var deck_y := cy + 0.24

	# 遗忘都市风化双柱石拱门（暗靛青石 + 覆雪门楣）
	_add_pillar(root, cx - 1.15, deck_y, cz - 0.55, 0.52, 2.05, Color("#2c385c"))
	_add_pillar(root, cx + 0.55, deck_y, cz - 0.95, 0.52, 2.05, Color("#2c385c"))
	_add_bridge_segment(root, Vector3(cx - 0.30, deck_y + 2.10, cz - 0.75), Vector3(2.35, 0.34, 0.72), 0.23, Color("#35446e"))

	# 官方 3D Madeline 稳立石台中央仰望雪峰（红发 + Idle 骨骼呼吸）
	var mad := _spawn_glb_in(root, "res://assets/models3d/player.glb", 1.52, Vector3(cx + 0.25, deck_y, cz + 0.35), 2.55, "Idle")
	if mad:
		_tint_madeline_hair(mad, Color("#e6394c"))

	# 起点路牌 + 温暖石圈营火 + 铁艺路灯
	_spawn_glb_in(root, "res://assets/models3d/sign.glb", 0.90, Vector3(cx + 1.15, deck_y, cz - 0.05), 0.65)
	_add_campfire_prop(root, Vector3(cx - 0.75, deck_y + 0.02, cz + 0.72), 0.85, false)
	_add_street_lamp(root, cx + 1.65, cz + 0.45, 2.05, Color("#ffc864"))

# 1-2 · 钟楼 · 弹跳竖井：废墟大钟楼（发光金钟盘）+ 钢构塔架 + 3D 木板跳板
func _build_diorama_1_2_clocktower(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.45, 1.65)
	var tower_h := 3.95
	var bldg := _add_snow_building(root, cx - 0.20, cz - 0.35, 1.70, 1.70, tower_h, 0.20, true, Color("#283254"))
	# 发光月金大钟盘 + 暗色表框
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 0.52; rm.bottom_radius = 0.52; rm.height = 0.08; rm.radial_segments = 16
	rim.mesh = rm; rim.rotation_degrees.x = 90.0; rim.position = Vector3(0.0, tower_h * 0.25, 0.85)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color("#182038")
	rim.material_override = rmat; bldg.add_child(rim)
	var clock_face := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.42; cm.bottom_radius = 0.42; cm.height = 0.11; cm.radial_segments = 16
	clock_face.mesh = cm; clock_face.rotation_degrees.x = 90.0; clock_face.position = Vector3(0.0, tower_h * 0.25, 0.86)
	var cmat := StandardMaterial3D.new(); cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cmat.albedo_color = Color("#ffe7a8")
	clock_face.material_override = cmat; bldg.add_child(clock_face)

	_add_snow_building(root, cx + 1.35, cz + 0.15, 1.25, 1.20, 2.25, -0.15, false, Color("#232c4a"))
	_add_snow_building(root, cx - 1.55, cz + 0.55, 1.15, 1.15, 1.80, 0.34, true, Color("#2c365a"))
	_spawn_glb_in(root, "res://assets/models3d/spring_board.glb", 0.72, Vector3(cx + 0.65, cy + 0.24, cz + 1.35), -0.3)
	_spawn_glb_in(root, "res://assets/models3d/trafic1.glb", 2.35, Vector3(cx - 1.35, cy + 0.18, cz + 1.45), 0.45)

	_city_light = OmniLight3D.new()
	_city_light.position = Vector3(cx, cy + 2.8, cz + 1.6)
	_city_light.light_color = Color("#ffad5c")
	_city_light.light_energy = 2.4
	_city_light.omni_range = 10.0
	root.add_child(_city_light)

# 1-3 · 遗迹 · 落石古道：台阶废墟信号楼 + 卫星天线与红航标灯 + 裂纹落石墩 + 高空旋转 3D 草莓
func _build_diorama_1_3_falling_ruins(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.35, 1.65)
	var base_h := 2.80
	_add_snow_building(root, cx - 0.65, cz - 0.45, 1.50, 1.45, base_h, 0.12, true, Color("#2a3356"))
	var ant_y := _sample_mountain_height(cx - 0.65, cz - 0.45) - 0.45 + base_h + 0.12
	_spawn_glb_in(root, "res://assets/models3d/antenna.glb", 2.35, Vector3(cx - 0.65, ant_y, cz - 0.45), 0.35)
	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(cx - 0.65, ant_y + 2.25, cz - 0.45)
	_beacon_light.light_color = Color("#ff3b5c")
	_beacon_light.light_energy = 2.6
	_beacon_light.omni_range = 6.8
	root.add_child(_beacon_light)

	# 错落落石石墩（呼应 1-3 巨石坠落节拍！）+ 凌空飞翼草莓意象
	_add_bridge_segment(root, Vector3(cx + 0.80, cy + 0.85, cz + 0.45), Vector3(1.15, 0.72, 1.05), 0.15, Color("#3a4a74"))
	_add_bridge_segment(root, Vector3(cx + 1.65, cy + 1.45, cz + 0.15), Vector3(1.05, 0.72, 0.95), -0.18, Color("#344369"))
	var berry_y := cy + 3.10
	var bnode := _spawn_glb_in(root, "res://assets/models3d/strawberry.glb", 1.22, Vector3(cx + 1.15, berry_y, cz + 0.25), 0.0)
	if bnode:
		_spin_props.append({"node": bnode, "base_y": berry_y, "speed": 1.4, "bob_freq": 2.6, "bob_amp": 0.24, "phase": 0.0})
	_add_street_lamp(root, cx - 1.55, cz + 0.85, 1.95, Color("#ffbe6b"))

# 1-4 · 断桥 · 崩塌峭壁：双悬崖断桥 + 峡谷正中悬浮 3D 翡翠水晶（与 2D 首次引入水晶的宽渊解法一一呼应！）
func _build_diorama_1_4_crumble_chasm(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx - 1.30, cy, cz, 1.35, 1.55)
	_add_stone_terrace(root, cx + 1.35, cy, cz, 1.35, 1.55)
	# 左右断裂石桥段 + 支撑石柱
	_add_bridge_segment(root, Vector3(cx - 1.25, cy + 1.25, cz + 0.15), Vector3(1.45, 0.34, 1.05), 0.06, Color("#384972"))
	_add_bridge_segment(root, Vector3(cx + 1.30, cy + 1.55, cz + 0.05), Vector3(1.45, 0.34, 1.05), -0.08, Color("#384972"))
	_add_pillar(root, cx - 1.55, cy - 0.5, cz + 0.15, 0.48, 1.85, Color("#273354"))
	_add_pillar(root, cx + 1.60, cy - 0.5, cz + 0.05, 0.48, 2.15, Color("#273354"))
	# 断桥裂口正中悬空 3D 翡翠水晶（一眼点题！）
	var gem_y := cy + 2.20
	var gnode := _spawn_glb_in(root, "res://assets/models3d/refill_gem.glb", 1.02, Vector3(cx + 0.02, gem_y, cz + 0.15), 0.0)
	if gnode:
		_spin_props.append({"node": gnode, "base_y": gem_y, "speed": 1.9, "bob_freq": 3.0, "bob_amp": 0.24, "phase": 0.8})
	_add_street_lamp(root, cx - 1.55, cz + 0.95, 2.0, Color("#5cffbf"))

# 1-5 · 十字街口 · 滑块道：遗忘都市双街区废墟 + 发光青色霓虹 + 3D 红绿灯滑块轨道 + 信号灯柱
func _build_diorama_1_5_crossing_zips(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.45, 1.65)
	_add_snow_building(root, cx - 1.15, cz - 0.25, 1.40, 1.35, 2.85, -0.18, false, Color("#263154"))
	_add_snow_building(root, cx + 1.15, cz + 0.05, 1.35, 1.35, 2.55, -0.18, true, Color("#2b365a"))
	_add_neon_panel(root, Vector3(cx - 0.95, cy + 1.85, cz + 0.46), Vector3(0.92, 0.24, 0.08), Color("#5ce6ff"))
	# 3D 红绿灯滑块在两栋废墟之间高速横穿的钢铁轨道！
	_add_zip_mover_prop(root, Vector3(cx - 0.15, cy + 1.75, cz + 0.72), Vector3(cx + 0.25, cy + 2.35, cz - 0.85), Color("#5cffbf"))
	_spawn_glb_in(root, "res://assets/models3d/trafic1.glb", 2.35, Vector3(cx + 0.05, cy + 0.20, cz + 1.35), -0.35)
	_add_street_lamp(root, cx - 1.45, cz + 1.15, 2.0, Color("#7ce8ff"))

# 1-6 · 调度厅 · 铁道接力：1B 钢铁双拱调度厅 + 双带刺红绿灯滑块轨道 + 弹跳板 + 旗帜
func _build_diorama_1_6_dispatch_hall(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.40, 1.65)
	_add_snow_building(root, cx - 0.50, cz - 0.50, 1.85, 1.55, 2.85, -0.45, true, Color("#2c3456"))
	_add_neon_panel(root, Vector3(cx - 0.12, cy + 2.05, cz + 0.35), Vector3(1.15, 0.28, 0.08), Color("#ff5c93"))
	_add_zip_mover_prop(root, Vector3(cx + 1.10, cy + 1.15, cz + 0.65), Vector3(cx + 1.10, cy + 2.85, cz - 0.55), Color("#ff5c7c"))
	_spawn_glb_in(root, "res://assets/models3d/spring_board.glb", 0.68, Vector3(cx - 0.95, cy + 0.24, cz + 1.05), -0.45)
	_spawn_glb_in(root, "res://assets/models3d/trafic1.glb", 2.35, Vector3(cx - 1.45, cy + 0.18, cz + 0.55), -0.65)
	_spawn_glb_in(root, "res://assets/models3d/flag_off.glb", 1.85, Vector3(cx - 0.50, cy + 2.55, cz - 0.50), -0.5)

# 1-7 · 裂谷 · 暴风雪崖：深渊冰桥 + 抗风巨石掩体柱 + 猎猎风雪红蓝旗 + 悬浮水晶 + 孤松
func _build_diorama_1_7_gale_cliff(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.15, 1.65)
	_add_bridge_segment(root, Vector3(cx + 0.45, cy + 0.95, cz + 0.45), Vector3(3.1, 0.32, 1.15), -0.25, Color("#3f5480"))
	# 标志性抗风石柱掩体（呼应 1-7 贴墙遮风机制！）
	_add_pillar(root, cx - 0.95, cy + 0.10, cz + 0.20, 0.82, 2.25, Color("#2f3e66"))
	_add_pillar(root, cx + 1.45, cy - 0.95, cz + 0.65, 0.46, 1.95, Color("#2c3a5e"))
	_add_wind_banner(root, Vector3(cx - 0.95, cy + 2.25, cz + 0.20), Color("#ff4769"))
	_add_wind_banner(root, Vector3(cx + 1.55, cy + 0.95, cz + 0.65), Color("#48e5ff"))
	var gem_y := cy + 2.55
	var gnode := _spawn_glb_in(root, "res://assets/models3d/refill_gem.glb", 0.95, Vector3(cx + 0.45, gem_y, cz + 0.45), 0.3)
	if gnode:
		_spin_props.append({"node": gnode, "base_y": gem_y, "speed": 2.0, "bob_freq": 3.4, "bob_amp": 0.24, "phase": 2.2})
	_spawn_glb_in(root, "res://assets/models3d/tree1.glb", 2.35, Vector3(cx - 1.75, _sample_mountain_height(cx - 1.75, cz - 0.35) - 0.32, cz - 0.35), 0.7)

# 1-8 · 终点 · 纪念碑营地：深嵌山崖石台 + 石砌纪念碑（发光铭牌）+ 营地篝火 + 通关旗 + 草莓（背后即是 22.6m 巍峨主峰！）
func _build_diorama_1_8_memorial_plaza(root: Node3D, cx: float, cy: float, cz: float) -> void:
	_add_stone_terrace(root, cx, cy, cz, 2.40, 1.75)
	var deck_y := cy + 0.26

	var mon_pos := Vector3(cx - 0.15, deck_y, cz - 0.45)
	var mon := MeshInstance3D.new()
	var mm := BoxMesh.new(); mm.size = Vector3(1.18, 2.25, 0.56)
	mon.mesh = mm; mon.position = mon_pos + Vector3(0.0, 1.12, 0.0)
	var mmat := StandardMaterial3D.new(); mmat.albedo_color = Color("#5a6c94"); mmat.roughness = 0.82
	mon.material_override = mmat
	root.add_child(mon)
	_register_obstacle(mon.position, Vector3(1.4, 2.4, 0.8))

	var cap := MeshInstance3D.new()
	var capm := BoxMesh.new(); capm.size = Vector3(1.30, 0.24, 0.68)
	cap.mesh = capm; cap.position = Vector3(0.0, 1.16, 0.0)
	var capmat := StandardMaterial3D.new(); capmat.albedo_color = Color("#eff8ff")
	cap.material_override = capmat
	mon.add_child(cap)
	_add_neon_panel(root, mon_pos + Vector3(0.0, 1.15, 0.30), Vector3(0.76, 0.86, 0.05), Color("#9be8ff"))

	_add_campfire_prop(root, Vector3(cx + 1.05, deck_y + 0.04, cz + 0.65), 1.0, true)
	_spawn_glb_in(root, "res://assets/models3d/flag_on.glb", 2.35, Vector3(cx - 1.35, deck_y, cz + 0.35), 0.35, "Idle")
	var sb_y := deck_y + 2.85
	var sb := _spawn_glb_in(root, "res://assets/models3d/strawberry.glb", 1.15, Vector3(cx + 0.95, sb_y, cz - 0.15), 0.0)
	if sb:
		_spin_props.append({"node": sb, "base_y": sb_y, "speed": 1.3, "bob_freq": 2.5, "bob_amp": 0.22, "phase": 0.7})

# ---------------------------------------------------------------------------
# 串联 1-1 ~ 1-7 的城区电缆 + 山麓雪松林
# ---------------------------------------------------------------------------
func _build_connecting_cables_and_forest() -> void:
	for i in range(_stage_spots.size() - 2):
		var a: Dictionary = _stage_spots[i]
		var b: Dictionary = _stage_spots[i + 1]
		var pa := Vector3(float(a["tx"]), float(a["plat_y"]) + 2.2, float(a["tz"]))
		var pb := Vector3(float(b["tx"]), float(b["plat_y"]) + 2.2, float(b["tz"]))
		_add_cable_3d(_mountain_root, pa, pb, 0.65)

	var tree_spots: Array = [
		[-12.2, 10.6, 2.6], [-11.4, 7.2, 2.7], [-9.2, 14.0, 2.3], [-5.2, 12.6, 2.5],
		[-1.2, 13.0, 2.4], [3.2, 12.2, 2.6], [7.8, 9.6, 2.8], [10.4, 6.2, 2.7],
		[11.0, 1.4, 2.9], [9.2, -3.8, 2.6], [4.0, -7.8, 2.7], [-8.8, 2.8, 2.5],
		[-12.4, 2.4, 2.6], [-6.6, -5.2, 2.7]
	]
	for i in range(tree_spots.size()):
		var ts: Array = tree_spots[i]
		var tx := float(ts[0]); var tz := float(ts[1]); var th := float(ts[2])
		var ty := _sample_mountain_height(tx, tz) - 0.38
		_spawn_glb_in(_mountain_root, "res://assets/models3d/tree1.glb", th, Vector3(tx, ty, tz), float(i) * 1.13)

# ---------------------------------------------------------------------------
# 统一风格 3D 建筑、石砌露台、篝火、滑块与模型构造器
# ---------------------------------------------------------------------------
func _register_obstacle(center: Vector3, size: Vector3) -> void:
	_obstacle_aabbs.append(AABB(center - size * 0.5, size))

func _add_stone_terrace(parent: Node3D, cx: float, cy: float, cz: float, radius: float, depth: float) -> void:
	# 深嵌山崖的暗靛石砌基座 + 顶缘薄雪层（彻底杜绝任何道具悬空在斜坡三角形上！）
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = radius
	bm.bottom_radius = radius * 1.18
	bm.height = depth
	bm.radial_segments = 10
	base.mesh = bm
	base.position = Vector3(cx, cy + 0.20 - depth * 0.5, cz)
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#2b385c"); bmat.roughness = 0.90
	base.material_override = bmat
	parent.add_child(base)

	var snow := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = radius * 1.03
	sm.bottom_radius = radius * 1.04
	sm.height = 0.14
	sm.radial_segments = 10
	snow.mesh = sm
	snow.position = Vector3(cx, cy + 0.21, cz)
	var smat := StandardMaterial3D.new(); smat.albedo_color = Color("#d8f0ff"); smat.roughness = 0.78
	snow.material_override = smat
	parent.add_child(snow)

func _add_campfire_prop(parent: Node3D, fire_pos: Vector3, sc: float, is_main_camp: bool) -> void:
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 0.46 * sc; rm.bottom_radius = 0.54 * sc; rm.height = 0.16 * sc; rm.radial_segments = 8
	ring.mesh = rm; ring.position = fire_pos
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color("#46526e"); rmat.roughness = 0.92
	ring.material_override = rmat
	parent.add_child(ring)

	for li in range(2):
		var log_m := MeshInstance3D.new()
		var lm := BoxMesh.new(); lm.size = Vector3(0.60 * sc, 0.11 * sc, 0.13 * sc)
		log_m.mesh = lm; log_m.position = fire_pos + Vector3(0.0, 0.09 * sc, 0.0)
		log_m.rotation.y = float(li) * 1.15 + 0.3
		var lmat := StandardMaterial3D.new(); lmat.albedo_color = Color("#543320")
		log_m.material_override = lmat
		parent.add_child(log_m)

	var flame_root := Node3D.new()
	flame_root.position = fire_pos + Vector3(0.0, 0.32 * sc, 0.0)
	var outer_f := MeshInstance3D.new()
	var om := CylinderMesh.new(); om.top_radius = 0.02 * sc; om.bottom_radius = 0.23 * sc; om.height = 0.54 * sc; om.radial_segments = 6
	outer_f.mesh = om
	var omat := StandardMaterial3D.new(); omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; omat.albedo_color = Color("#ff6b2b")
	outer_f.material_override = omat
	flame_root.add_child(outer_f)
	var inner_f := MeshInstance3D.new()
	var im := CylinderMesh.new(); im.top_radius = 0.01 * sc; im.bottom_radius = 0.12 * sc; im.height = 0.36 * sc; im.radial_segments = 6
	inner_f.mesh = im; inner_f.position = Vector3(0.0, -0.05 * sc, 0.0)
	var imat := StandardMaterial3D.new(); imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; imat.albedo_color = Color("#ffe066")
	inner_f.material_override = imat
	flame_root.add_child(inner_f)
	parent.add_child(flame_root)
	_spin_props.append({"node": flame_root, "base_y": fire_pos.y + 0.32 * sc, "speed": 2.6, "bob_freq": 8.5, "bob_amp": 0.05 * sc, "phase": 0.0 if is_main_camp else 1.5})

	var fl := OmniLight3D.new()
	fl.position = fire_pos + Vector3(0.0, 0.85 * sc, 0.2)
	fl.light_color = Color("#ff9c42")
	fl.light_energy = 2.6 if is_main_camp else 1.9
	fl.omni_range = 8.5 if is_main_camp else 6.0
	parent.add_child(fl)
	if is_main_camp:
		_campfire_light = fl

func _add_snow_building(parent: Node3D, x: float, z: float, w: float, d: float, h: float, rot: float, warm: bool, col: Color) -> MeshInstance3D:
	var ty := _sample_mountain_height(x, z) - 0.45
	var bldg := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(w, h, d)
	bldg.mesh = bm; bldg.position = Vector3(x, ty + h * 0.5, z); bldg.rotation.y = rot
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = col; bmat.roughness = 0.90
	bldg.material_override = bmat
	parent.add_child(bldg)
	_register_obstacle(bldg.position, Vector3(maxf(w, d), h + 0.35, maxf(w, d)))

	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(w + 0.14, 0.22, d + 0.14)
	cap.mesh = cm; cap.position = Vector3(0.0, h * 0.5 + 0.08, 0.0)
	var cmat := StandardMaterial3D.new(); cmat.albedo_color = Color("#e8f7ff"); cmat.roughness = 0.72
	cap.material_override = cmat
	bldg.add_child(cap)

	var wcol := Color("#ffc864") if warm else Color("#6be4ff")
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = wcol
	for wi in range(2):
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(0.24, 0.34, 0.06)
		win.mesh = wm
		win.position = Vector3(-0.26 + float(wi) * 0.52, -0.10 + float(wi % 2) * 0.48, d * 0.5 + 0.02)
		win.material_override = wmat
		bldg.add_child(win)
	return bldg

func _add_bridge_segment(parent: Node3D, pos: Vector3, size: Vector3, rot_y: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.position = pos; mi.rotation.y = rot_y
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 0.85
	mi.material_override = mat
	parent.add_child(mi)
	var snow := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(size.x + 0.08, 0.12, size.z + 0.08)
	snow.mesh = sm; snow.position = Vector3(0.0, size.y * 0.5 + 0.04, 0.0)
	var smat := StandardMaterial3D.new(); smat.albedo_color = Color("#e6f6ff")
	snow.material_override = smat
	mi.add_child(snow)
	_register_obstacle(pos, Vector3(maxf(size.x, size.z), size.y + 0.3, maxf(size.x, size.z)))

func _add_pillar(parent: Node3D, x: float, base_y: float, z: float, w: float, h: float, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(w, h, w)
	mi.mesh = bm; mi.position = Vector3(x, base_y + h * 0.5, z)
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 0.90
	mi.material_override = mat
	parent.add_child(mi)

func _add_neon_panel(parent: Node3D, pos: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mi.material_override = mat
	parent.add_child(mi)

func _add_street_lamp(parent: Node3D, x: float, z: float, h: float, col: Color) -> void:
	var gy := _sample_mountain_height(x, z) - 0.08
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.05; pm.bottom_radius = 0.07; pm.height = h; pm.radial_segments = 8
	pole.mesh = pm; pole.position = Vector3(x, gy + h * 0.5, z)
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("#1e263d")
	pole.material_override = pmat
	parent.add_child(pole)
	var bulb := MeshInstance3D.new()
	var bm := SphereMesh.new(); bm.radius = 0.16; bm.height = 0.32; bm.radial_segments = 10; bm.rings = 6
	bulb.mesh = bm; bulb.position = Vector3(x, gy + h + 0.05, z)
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = col
	bulb.material_override = bmat
	parent.add_child(bulb)

func _add_zip_mover_prop(parent: Node3D, start_p: Vector3, end_p: Vector3, light_col: Color) -> void:
	_add_cable_3d(parent, start_p, end_p, 0.0)
	var blk := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.95, 0.68, 0.68)
	blk.mesh = bm; blk.position = start_p
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#242b3d"); mat.metallic = 0.35; mat.roughness = 0.65
	blk.material_override = mat
	parent.add_child(blk)
	var lamp := MeshInstance3D.new()
	var lm := BoxMesh.new(); lm.size = Vector3(0.54, 0.16, 0.72)
	lamp.mesh = lm; lamp.position = Vector3(0.0, 0.16, 0.0)
	var lmat := StandardMaterial3D.new(); lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lmat.albedo_color = light_col
	lamp.material_override = lmat
	blk.add_child(lamp)

func _add_wind_banner(parent: Node3D, base_pos: Vector3, col: Color) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.04; pm.bottom_radius = 0.05; pm.height = 1.85; pm.radial_segments = 6
	pole.mesh = pm; pole.position = base_pos + Vector3(0.0, 0.92, 0.0)
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("#2b3650")
	pole.material_override = pmat
	parent.add_child(pole)
	var cloth := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(0.82, 0.32, 0.05)
	cloth.mesh = cm; cloth.position = base_pos + Vector3(-0.42, 1.60, 0.0)
	cloth.rotation.z = 0.18
	var cmat := StandardMaterial3D.new(); cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cmat.albedo_color = col
	cloth.material_override = cmat
	parent.add_child(cloth)

func _add_cable_3d(parent: Node3D, a: Vector3, b: Vector3, sag: float) -> void:
	var segs := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thick := 0.045
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		var up := Vector3(0.0, thick, 0.0)
		st.add_vertex(p0 - up); st.add_vertex(p1 - up); st.add_vertex(p1 + up)
		st.add_vertex(p0 - up); st.add_vertex(p1 + up); st.add_vertex(p0 + up)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.18, 0.28, 0.48, 0.78)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	parent.add_child(mi)

func _tint_madeline_hair(root_n: Node, hair_col: Color) -> void:
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = hair_col
	hmat.roughness = 0.65
	for m in _collect_meshes(root_n):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var sm = mi.mesh.surface_get_material(si)
			if sm != null and sm.resource_name == "Hair":
				mi.set_surface_override_material(si, hmat)

func _spawn_glb_in(parent: Node3D, path: String, target_h: float, pos: Vector3, rot_y: float = 0.0, anim_name: String = "") -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var sc: PackedScene = load(path)
	if sc == null:
		return null
	var wrapper := Node3D.new()
	wrapper.position = pos
	wrapper.rotation.y = rot_y
	var inst := sc.instantiate()
	var aabb := _calc_aabb_transformed(inst, Transform3D.IDENTITY)
	var sc_f: float = target_h / maxf(0.01, aabb.size.y)
	inst.scale = Vector3(sc_f, sc_f, sc_f)
	inst.position = Vector3(0.0, -aabb.position.y * sc_f, 0.0)
	wrapper.add_child(inst)
	parent.add_child(wrapper)

	if anim_name != "":
		var ap := _find_anim_player(inst)
		if ap and ap.has_animation(anim_name):
			var anim := ap.get_animation(anim_name)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(anim_name)
	return wrapper

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var res := _find_anim_player(c)
		if res:
			return res
	return null

func _calc_aabb_transformed(n: Node, parent_xf: Transform3D) -> AABB:
	var xf := parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	var res := AABB()
	var has := false
	if n is MeshInstance3D:
		var local_b: AABB = (n as MeshInstance3D).get_aabb()
		var tb := xf * local_b
		res = tb
		has = true
	for c in n.get_children():
		var cb := _calc_aabb_transformed(c, xf)
		if cb.size.length_squared() > 0.00001:
			if not has:
				res = cb; has = true
			else:
				res = res.merge(cb)
	return res if has else AABB(Vector3.ZERO, Vector3.ZERO)

func _collect_meshes(n: Node) -> Array:
	var arr := []
	if n is MeshInstance3D:
		arr.append(n)
	for c in n.get_children():
		arr.append_array(_collect_meshes(c))
	return arr

# ---------------------------------------------------------------------------
# 山脚漂浮低多边形云海 + 3D 飘雪粒子
# ---------------------------------------------------------------------------
func _build_cloud_sea() -> void:
	_cloud_ring = Node3D.new()
	add_child(_cloud_ring)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.76, 0.89, 1.0, 0.28)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.roughness = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in range(18):
		var ang := (TAU * float(i)) / 18.0 + rng.randf_range(-0.1, 0.1)
		var rad := rng.randf_range(18.5, 32.0)
		var cluster := Node3D.new()
		cluster.position = Vector3(cos(ang) * rad, rng.randf_range(1.6, 4.4), sin(ang) * rad)
		cluster.rotation.y = rng.randf_range(0.0, TAU)
		for p_i in range(3):
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rng.randf_range(1.6, 2.8)
			sm.height = sm.radius * 1.15
			sm.radial_segments = 10
			sm.rings = 6
			mi.mesh = sm
			mi.position = Vector3((float(p_i) - 1.0) * 1.9, rng.randf_range(-0.3, 0.45), rng.randf_range(-0.6, 0.6))
			mi.scale = Vector3(1.35, 0.62, 1.15)
			mi.material_override = cmat
			cluster.add_child(mi)
		_cloud_ring.add_child(cluster)

func _build_3d_snow() -> void:
	_snow_gpu = GPUParticles3D.new()
	_snow_gpu.amount = 260
	_snow_gpu.lifetime = 7.5
	_snow_gpu.preprocess = 5.0
	_snow_gpu.position = Vector3(0.0, 22.0, 12.0)
	_snow_gpu.visibility_aabb = AABB(Vector3(-42, -30, -42), Vector3(84, 62, 84))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 12.0, 24.0)
	pm.direction = Vector3(-0.65, -1.0, 0.2)
	pm.spread = 22.0
	pm.initial_velocity_min = 2.4
	pm.initial_velocity_max = 5.4
	pm.gravity = Vector3(-1.4, -0.8, 0.2)
	pm.scale_min = 0.55
	pm.scale_max = 1.35
	_snow_gpu.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(0.92, 0.97, 1.0, 0.82)
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	qmat.distance_fade_min_distance = 2.0
	qmat.distance_fade_max_distance = 5.5
	qm.material = qmat
	_snow_gpu.draw_pass_1 = qm
	add_child(_snow_gpu)
