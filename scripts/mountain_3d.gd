# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name Mountain3DScene
extends Node3D

# 1:1 致敬原版《蔚蓝 (Celeste)》实时 3D 旋转雪山主界面与镜头导演：
# - 程序化低多边形折面蔚蓝雪峰 (Mount Celeste) + 第一章《遗忘都市》山腰废墟高塔
# - 集成官方 EXOK/Celeste64 3D .glb 模型（带骨骼待机动画的 3D Madeline、3D 雪松、3D 草莓、山顶飘动旗帜、铁塔、红绿灯块、路牌）
# - 实时月光、星空穹顶、3D 流动极光幕、云海漂浮层、3D 暴风雪粒子
# - 5 段电影级 Camera3D 平滑运镜：开场拉升 -> 标题环绕 -> 侧栏菜单偏心构图 -> 选关沿山体攀升预览 -> 俯冲入山开战！

var camera: Camera3D
var _time: float = 0.0
var _view_mode: String = "intro" # "intro" | "title" | "main_menu" | "room_select" | "controls" | "dive"
var _intro_t: float = 0.0
var _dive_t: float = 0.0
var _room_focus: int = 0

var _cam_pos: Vector3 = Vector3(-4.0, 5.0, 38.0)
var _cam_look: Vector3 = Vector3(0.0, 7.0, 0.0)
var _cam_fov: float = 46.0

var _target_pos: Vector3 = Vector3(-3.5, 14.2, 29.5)
var _target_look: Vector3 = Vector3(0.0, 11.8, 0.0)
var _target_fov: float = 44.0

var _cloud_ring: Node3D
var _aurora_a: MeshInstance3D
var _aurora_b: MeshInstance3D
var _berry_node: Node3D
var _berry_base_y: float = 9.0
var _beacon_light: OmniLight3D
var _city_light: OmniLight3D
var _snow_gpu: GPUParticles3D
var _mountain_root: Node3D

func _ready() -> void:
	_setup_environment_and_lights()
	_mountain_root = Node3D.new()
	add_child(_mountain_root)

	_build_star_dome()
	_build_moon_and_auroras()
	_build_mountain_mesh()
	_build_forsaken_city_outpost()
	_build_cloud_sea()
	_build_3d_snow()

	camera = Camera3D.new()
	camera.near = 0.25
	camera.far = 220.0
	camera.fov = _cam_fov
	add_child(camera)
	camera.current = true
	reset_to_intro()

func reset_to_intro() -> void:
	_view_mode = "intro"
	_intro_t = 0.0
	_dive_t = 0.0
	_cam_pos = Vector3(-5.0, 6.2, 42.0)
	_cam_look = Vector3(0.0, 8.5, 0.0)
	_cam_fov = 47.0
	_apply_camera_transform()

func set_view(mode_name: String, instant: bool = false) -> void:
	_view_mode = mode_name
	if mode_name == "dive":
		_dive_t = 0.0
	_compute_target_pose()
	if instant:
		_cam_pos = _target_pos
		_cam_look = _target_look
		_cam_fov = _target_fov
		_apply_camera_transform()

func set_room_focus(idx: int) -> void:
	_room_focus = clampi(idx, 0, 7)
	if _view_mode == "room_select":
		_compute_target_pose()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	# 1. 云海与极光缓慢漂移呼吸
	if _cloud_ring:
		_cloud_ring.rotation.y += dt * 0.032
	if _aurora_a:
		_aurora_a.position.y = 26.5 + sin(_time * 0.55) * 0.9
		_aurora_a.rotation.y = sin(_time * 0.18) * 0.12
	if _aurora_b:
		_aurora_b.position.y = 29.0 + cos(_time * 0.45) * 0.8
		_aurora_b.rotation.y = -0.25 + cos(_time * 0.15) * 0.10

	# 2. 官方 3D 草莓旋转上下浮动 + 铁塔航标灯闪烁 + 城市暖光微呼吸
	if _berry_node:
		_berry_node.rotation.y += dt * 1.35
		_berry_node.position.y = _berry_base_y + sin(_time * 2.6) * 0.28
	if _beacon_light:
		_beacon_light.light_energy = 2.6 if fmod(_time, 1.5) < 0.35 else 0.15
	if _city_light:
		_city_light.light_energy = 2.4 + sin(_time * 4.5) * 0.28

	# 3. 电影级 Camera3D 阻尼平滑运镜
	if _view_mode == "intro":
		_intro_t = minf(1.0, _intro_t + dt * 0.52)
		var e := 1.0 - pow(1.0 - _intro_t, 3.0)
		_target_pos = Vector3(-5.0, 6.2, 42.0).lerp(Vector3(-2.6, 14.2, 35.8), e)
		_target_look = Vector3(0.0, 8.5, 0.0).lerp(Vector3(0.0, 12.6, 0.0), e)
		_target_fov = lerpf(47.0, 44.0, e)
		if _intro_t >= 1.0:
			_view_mode = "title"
	elif _view_mode == "dive":
		_dive_t = minf(1.0, _dive_t + dt * 1.65)
		var rt := float(_room_focus) / 7.0
		var dive_goal := Vector3(lerpf(-6.2, -0.5, rt), lerpf(7.8, 19.8, rt), lerpf(7.2, 1.2, rt))
		var e := _dive_t * _dive_t * _dive_t
		_cam_pos = _cam_pos.lerp(dive_goal, minf(1.0, dt * (5.0 + e * 10.0)))
		_cam_look = _cam_look.lerp(Vector3(lerpf(-5.6, 0.0, rt), lerpf(7.2, 20.4, rt), lerpf(5.8, 0.0, rt)), minf(1.0, dt * 8.0))
		_cam_fov = lerpf(_cam_fov, 64.0, minf(1.0, dt * 4.5))
		_apply_camera_transform()
		return
	else:
		_compute_target_pose()

	var damp := minf(1.0, dt * (3.6 if _view_mode != "intro" else 6.0))
	_cam_pos = _cam_pos.lerp(_target_pos, damp)
	_cam_look = _cam_look.lerp(_target_look, damp)
	_cam_fov = lerpf(_cam_fov, _target_fov, damp)
	_apply_camera_transform()

func _compute_target_pose() -> void:
	var sway_x := sin(_time * 0.34) * 0.85
	var sway_y := cos(_time * 0.27) * 0.35
	match _view_mode:
		"title":
			_target_pos = Vector3(-2.6 + sway_x * 1.4, 15.6 + sway_y, 37.8 + cos(_time * 0.25) * 0.9)
			_target_look = Vector3(0.0, 14.2, 0.0)
			_target_fov = 44.0
		"main_menu":
			# 经典《蔚蓝》主菜单偏心构图：整座雪峰与峰顶旗帜完整矗立在右侧，左侧留出清澈夜空承托菜单！
			_target_pos = Vector3(-12.6 + sway_x * 0.7, 13.8 + sway_y * 0.6, 31.8)
			_target_look = Vector3(-3.6, 12.2, 0.5)
			_target_fov = 44.0
		"room_select":
			# 悬停 8 个房间时，3D 镜头沿山腰《遗忘都市》遗址一路向上攀升眺望峰顶！
			var rt := float(_room_focus) / 7.0
			var orbit_ang := lerpf(0.72, 0.22, rt) + sin(_time * 0.30) * 0.035
			var dist := lerpf(15.2, 18.0, rt)
			var focus_pt := Vector3(lerpf(-5.6, 0.0, rt), lerpf(7.8, 19.6, rt), lerpf(5.8, 0.0, rt))
			_target_pos = focus_pt + Vector3(-sin(orbit_ang) * dist, lerpf(2.8, 2.8, rt) + sway_y * 0.35, cos(orbit_ang) * dist)
			_target_look = focus_pt + Vector3(-1.5, 0.3, 0.0)
			_target_fov = 41.0
		"controls":
			_target_pos = Vector3(12.5 + sway_x, 16.8 + sway_y, 31.0)
			_target_look = Vector3(0.0, 12.2, 0.0)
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
	env.ambient_light_color = Color("#243663")
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("#162852")
	env.fog_light_energy = 0.95
	env.fog_density = 0.0115
	env.fog_sky_affect = 0.25
	we.environment = env
	add_child(we)

	# 主冷月光（斜打折面雪峰，拉出极具《蔚蓝》质感的蓝白高光与靛青暗面！）
	var moon_dir := DirectionalLight3D.new()
	moon_dir.light_color = Color("#c4e2ff")
	moon_dir.light_energy = 1.65
	moon_dir.shadow_enabled = false
	moon_dir.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	add_child(moon_dir)

	# 背侧冷紫轮廓补光
	var rim_dir := DirectionalLight3D.new()
	rim_dir.light_color = Color("#6f78d9")
	rim_dir.light_energy = 0.62
	rim_dir.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	add_child(rim_dir)

func _build_star_dome() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20180125
	for i in range(180):
		var theta := rng.randf_range(0.0, TAU)
		var phi := rng.randf_range(0.12, 1.32)
		var r := rng.randf_range(75.0, 95.0)
		var center := Vector3(cos(theta) * cos(phi) * r, sin(phi) * r + 4.0, sin(theta) * cos(phi) * r)
		var sz := rng.randf_range(0.22, 0.56)
		var col := Color("#ffffff") if i % 3 == 0 else (Color("#9be6ff") if i % 3 == 1 else Color("#ffe8b8"))
		var fwd := -center.normalized()
		var right := fwd.cross(Vector3.UP).normalized() * sz
		var up := right.cross(fwd).normalized() * sz
		st.set_color(col)
		st.add_vertex(center - right - up)
		st.add_vertex(center + right - up)
		st.add_vertex(center + right + up)
		st.add_vertex(center - right - up)
		st.add_vertex(center + right + up)
		st.add_vertex(center - right + up)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	add_child(mi)

func _build_moon_and_auroras() -> void:
	# 发光弯月圆盘 + 柔和光晕
	var moon_mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6; sm.height = 5.2; sm.radial_segments = 16; sm.rings = 10
	moon_mi.mesh = sm
	moon_mi.position = Vector3(22.0, 31.0, -48.0)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color("#e8f7ff")
	moon_mi.material_override = mmat
	add_child(moon_mi)

	# 两道 3D 星空极光幕带
	_aurora_a = _make_aurora_ribbon(44.0, 8.5, Color(0.18, 0.92, 0.86, 0.19), Color(0.45, 0.38, 1.0, 0.0))
	_aurora_a.position = Vector3(-4.0, 26.5, -36.0)
	add_child(_aurora_a)

	_aurora_b = _make_aurora_ribbon(38.0, 6.5, Color(0.48, 0.42, 1.0, 0.16), Color(0.18, 0.88, 0.95, 0.0))
	_aurora_b.position = Vector3(8.0, 29.0, -42.0)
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
		st.set_color(b0); st.add_vertex(p00)
		st.set_color(b1); st.add_vertex(p10)
		st.set_color(u0); st.add_vertex(p11)
		st.set_color(b0); st.add_vertex(p00)
		st.set_color(u0); st.add_vertex(p11)
		st.set_color(u0); st.add_vertex(p01)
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
# 雕塑感折面低多边形蔚蓝雪山 (Mount Celeste)
# ---------------------------------------------------------------------------
func _sample_mountain_height(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var ang := atan2(z, x)
	# 主峰：陡峭晶棱五脊雪峰 (峰值 ~21.6m)
	var ridge := 1.0 + 0.16 * cos(ang * 5.0 + r * 0.08) + 0.08 * sin(ang * 3.0 - r * 0.06)
	var main_peak := 21.8 * exp(-pow(r / (11.6 * ridge), 1.48))

	# 东侧次峰（平衡剪影层次）
	var d_east := Vector2(x - 8.4, z + 3.8).length()
	var east_peak := 12.6 * exp(-pow(d_east / 7.2, 1.55))

	# 西北冰脊
	var d_nw := Vector2(x + 9.2, z + 5.2).length()
	var nw_peak := 10.2 * exp(-pow(d_nw / 6.8, 1.5))

	# 东南远山脚
	var d_se := Vector2(x - 10.5, z - 8.5).length()
	var se_peak := 7.8 * exp(-pow(d_se / 7.8, 1.6))

	var h := maxf(main_peak, maxf(east_peak, maxf(nw_peak, se_peak)))
	# 低多边形岩石微起伏
	h += (sin(x * 0.68) * cos(z * 0.62) + sin((x + z) * 0.45) * 0.5) * 0.45 * clampf(1.0 - r / 30.0, 0.0, 1.0)

	# 在前西侧山肩 (-6.2, 6.8) 雕塑平整的【第一章·遗忘都市】悬崖平台 (y ≈ 6.8)
	var d_city := Vector2(x + 6.2, z - 6.8).length()
	if d_city < 5.6:
		var t_plat := clampf(1.0 - maxf(0.0, d_city - 2.3) / 3.3, 0.0, 1.0)
		t_plat = t_plat * t_plat * (3.0 - 2.0 * t_plat)
		h = lerpf(h, 6.8, t_plat)

	# 在前景观景礁 (-9.6, 10.6) 雕塑一块 Madeline 矗立眺望雪山的岩台 (y ≈ 5.4)
	var d_look := Vector2(x + 9.6, z - 10.6).length()
	if d_look < 3.6:
		var t_lk := clampf(1.0 - maxf(0.0, d_look - 1.3) / 2.3, 0.0, 1.0)
		t_lk = t_lk * t_lk * (3.0 - 2.0 * t_lk)
		h = lerpf(h, 5.4, t_lk)

	return maxf(0.0, h)

func _build_mountain_mesh() -> void:
	var rings := 34
	var sectors := 52
	var max_r := 32.0

	var grid: Array = []
	for ri in range(rings + 1):
		var row: Array[Vector3] = []
		var frac := float(ri) / float(rings)
		var rad := pow(frac, 1.18) * max_r
		for si in range(sectors):
			var a := (TAU * float(si)) / float(sectors)
			var px := cos(a) * rad
			var pz := sin(a) * rad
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
			var p00: Vector3 = r0[si]
			var p10: Vector3 = r1[si]
			var p11: Vector3 = r1[sn]
			var p01: Vector3 = r0[sn]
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
	# Godot 3D 正面采用顺时针 (CW) 绕序，(c - a).cross(b - a) 指向外侧法线！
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
	if avg_y > 13.8 or (avg_y > 9.5 and slope > 0.65) or (avg_y > 4.6 and slope > 0.86):
		# 纯净积雪与冰青色雪缘
		var snow_t := clampf((avg_y - 10.5) / 8.0 + (slope - 0.6) * 0.7, 0.0, 1.0)
		col = Color("#74ceef").lerp(Color("#eff8ff"), snow_t)
	elif avg_y > 3.6:
		# 折面蓝灰雪山岩壁
		var rock_t := clampf((avg_y - 3.6) / 10.2, 0.0, 1.0)
		col = Color("#1e294d").lerp(Color("#394d80"), rock_t)
		if slope > 0.70:
			col = col.lerp(Color("#8cd6f2"), 0.45)
	else:
		# 幽深山麓暗影
		col = Color("#121a33").lerp(Color("#202d54"), clampf(avg_y / 3.6, 0.0, 1.0))

	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(c)

# ---------------------------------------------------------------------------
# 第一章《遗忘都市》山腰遗址 + 官方 EXOK/Celeste64 3D 模型群！
# ---------------------------------------------------------------------------
func _build_forsaken_city_outpost() -> void:
	# 1. 山腰 5 座低多边形废墟混凝土高楼 + 雪顶 + 暖黄/冰蓝微光窗
	var towers: Array = [
		{"x": -6.8, "z": 5.6, "w": 1.65, "d": 1.65, "h": 3.4, "rot": 0.18, "warm": true},
		{"x": -5.0, "z": 5.4, "w": 1.40, "d": 1.35, "h": 2.4, "rot": -0.12, "warm": false},
		{"x": -7.8, "z": 7.2, "w": 1.30, "d": 1.30, "h": 2.1, "rot": 0.35, "warm": true},
		{"x": -4.6, "z": 7.4, "w": 1.15, "d": 1.15, "h": 1.7, "rot": -0.24, "warm": false},
		{"x": -6.0, "z": 4.2, "w": 1.35, "d": 1.35, "h": 2.9, "rot": 0.06, "warm": true}
	]
	for td in towers:
		var tx: float = float(td["x"])
		var tz: float = float(td["z"])
		var ty: float = _sample_mountain_height(tx, tz) - 0.55
		var tw: float = float(td["w"]); var td_z: float = float(td["d"]); var th: float = float(td["h"])

		var bldg := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(tw, th, td_z)
		bldg.mesh = bm
		bldg.position = Vector3(tx, ty + th * 0.5, tz)
		bldg.rotation.y = float(td["rot"])
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("#28304f")
		bmat.roughness = 0.92
		bldg.material_override = bmat
		_mountain_root.add_child(bldg)

		# 楼顶厚积雪层
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(tw + 0.12, 0.22, td_z + 0.12)
		cap.mesh = cm
		cap.position = Vector3(0.0, th * 0.5 + 0.08, 0.0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color("#e8f7ff")
		cmat.roughness = 0.75
		cap.material_override = cmat
		bldg.add_child(cap)

		# 发光小窗（正面 + 侧面）
		var wcol := Color("#ffc864") if bool(td["warm"]) else Color("#6be4ff")
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.albedo_color = wcol
		for wi in range(2):
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new(); wm.size = Vector3(0.24, 0.34, 0.06)
			win.mesh = wm
			win.position = Vector3(-0.28 + float(wi) * 0.54, 0.28 + float(wi % 2) * 0.45, td_z * 0.5 + 0.02)
			win.material_override = wmat
			bldg.add_child(win)

	# 城市遗址柔和暖灯
	_city_light = OmniLight3D.new()
	_city_light.position = Vector3(-6.0, 9.2, 7.6)
	_city_light.light_color = Color("#ffad5c")
	_city_light.light_energy = 2.4
	_city_light.omni_range = 10.5
	_mountain_root.add_child(_city_light)

	# 2. 官方 Celeste 64 3D 卫星天线（精准稳座于最高废墟楼顶积雪面上！）+ 闪烁红航标灯
	var ant_roof_y := _sample_mountain_height(-6.8, 5.6) - 0.55 + 3.4 + 0.14
	_spawn_glb("res://assets/models3d/antenna.glb", 2.4, Vector3(-6.8, ant_roof_y, 5.6), 0.35)
	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(-6.8, ant_roof_y + 2.3, 5.6)
	_beacon_light.light_color = Color("#ff3b5c")
	_beacon_light.light_energy = 2.4
	_beacon_light.omni_range = 6.5
	_mountain_root.add_child(_beacon_light)

	# 3. 官方 Celeste 64 3D 红绿灯柱、路牌、跳板（错落分布，互不遮挡）
	_spawn_glb("res://assets/models3d/trafic1.glb", 2.5, Vector3(-8.2, _sample_mountain_height(-8.2, 8.6) - 0.12, 8.6), 0.52)
	_spawn_glb("res://assets/models3d/sign.glb", 1.0, Vector3(-8.5, _sample_mountain_height(-8.5, 10.1) - 0.05, 10.1), 0.72)
	_spawn_glb("res://assets/models3d/spring_board.glb", 0.65, Vector3(-4.1, _sample_mountain_height(-4.1, 8.5) - 0.08, 8.5), -0.3)

	# 4. 官方 Celeste 64 3D 草莓（凌空旋转闪耀于第一章遗址上空！）
	_berry_base_y = _sample_mountain_height(-4.8, 6.2) + 3.1
	_berry_node = _spawn_glb("res://assets/models3d/strawberry.glb", 1.32, Vector3(-4.8, _berry_base_y, 6.2), 0.0)
	var b_light := OmniLight3D.new()
	b_light.position = Vector3(-4.8, _berry_base_y, 6.2)
	b_light.light_color = Color("#ff4769")
	b_light.light_energy = 1.6
	b_light.omni_range = 6.0
	_mountain_root.add_child(b_light)

	# 5. 官方 Celeste 64 3D 峰顶旗帜（插在 21.8m 雪山之巅，自带 Idle 迎风飘动动画！）
	_spawn_glb("res://assets/models3d/flag_on.glb", 2.6, Vector3(0.0, _sample_mountain_height(0.0, 0.0) - 0.25, 0.0), 0.4, "Idle")

	# 6. 官方 Celeste 64 3D Madeline（矗立前景观景岩台仰望雪山，自带 Idle 骨骼呼吸动画 + 原版蔚蓝赤红长发！）
	var mad_pos := Vector3(-9.5, _sample_mountain_height(-9.5, 10.6) - 0.06, 10.6)
	var mad_node := _spawn_glb("res://assets/models3d/player.glb", 1.55, mad_pos, 2.38, "Idle")
	if mad_node:
		_tint_madeline_hair(mad_node, Color("#e6394c"))
	var mad_rim := OmniLight3D.new()
	mad_rim.position = mad_pos + Vector3(-1.2, 1.9, 1.4)
	mad_rim.light_color = Color("#8ce0ff")
	mad_rim.light_energy = 1.6
	mad_rim.omni_range = 5.5
	_mountain_root.add_child(mad_rim)

	# 7. 官方 Celeste 64 3D 积雪松树林（全部扎实扎根于平缓山腰与山麓雪坡，零悬空！）
	var tree_spots: Array = [
		[-10.8, 9.5, 2.5], [-8.4, 12.2, 2.2], [-11.5, 6.8, 2.8], [-9.4, 5.4, 2.3],
		[-3.2, 9.6, 2.4], [-1.8, 11.4, 2.2], [2.4, 10.6, 2.6], [5.8, 9.2, 2.9],
		[8.6, 6.2, 2.6], [4.2, -6.2, 2.7], [11.2, -1.2, 2.8], [-12.2, 2.2, 2.5]
	]
	for i in range(tree_spots.size()):
		var ts: Array = tree_spots[i]
		var tx: float = float(ts[0]); var tz: float = float(ts[1]); var th: float = float(ts[2])
		var ty: float = _sample_mountain_height(tx, tz) - 0.38
		_spawn_glb("res://assets/models3d/tree1.glb", th, Vector3(tx, ty, tz), float(i) * 1.13)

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

func _spawn_glb(path: String, target_h: float, pos: Vector3, rot_y: float = 0.0, anim_name: String = "") -> Node3D:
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
	_mountain_root.add_child(wrapper)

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
		var rad := rng.randf_range(17.5, 31.0)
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
	_snow_gpu.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))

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
