# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name WorldView
extends Node2D

# 320x180 原生像素世界渲染器 + 真实 Godot 4 PointLight2D 动态光照 + GPUParticles2D 双层暴风雪！
# 严格遵循背景墙 -> 背景钢柱/壁画/电线 -> 前景实心地形 -> 地表道具 -> 机关 -> 主角/长发 -> 粒子 的零穿帮层级！
const C = preload("res://scripts/constants.gd")
const GE = preload("res://scripts/entities.gd")

const BG_PROP_KINDS: Array[String] = ["girder", "cable", "mural", "arch_window", "neon_sign", "pine"]
const RUN_BANG_Y: Array[int] = [-13, -14, -13, -12, -13, -14, -13, -12]

var game = null
var art = null

var _stars: Array = []
var _canvas_mod: CanvasModulate
var _light_pool: Array[PointLight2D] = []
var _snow_far: GPUParticles2D
var _snow_near: GPUParticles2D
var _bg_tile_tex: ImageTexture
var _fg_tile_tex: ImageTexture
var _room_tile_cache: Dictionary = {}
var _last_snow_wind: float = 9999.0

func setup(p_game, p_art) -> void:
	game = p_game
	art = p_art
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_stars.clear()
	for i in range(45):
		_stars.append({
			"x": (i * 73 + 17) % C.VIEW_W,
			"y": (i * 29 + 5) % 86,
			"phase": float(i) * 0.7,
			"bright": (i % 3 == 0)
		})

	# 1. 真实 Godot 4 2D 环境色（柔和微冷夜色，凸显点光源发光层次！）
	_canvas_mod = CanvasModulate.new()
	_canvas_mod.color = Color(0.86, 0.89, 0.97, 1.0)
	add_child(_canvas_mod)

	# 2. 动态 PointLight2D 光源池（篝火、路灯、存档点、死亡爆闪、信息亭、霓虹灯、翡翠水晶、红绿灯滑块、草莓、主角）
	for i in range(36):
		var pl := PointLight2D.new()
		pl.texture = art.light_texture
		pl.blend_mode = Light2D.BLEND_MODE_ADD
		pl.enabled = false
		add_child(pl)
		_light_pool.append(pl)

	# 3. 真实 Godot 4 GPUParticles2D 双层雪花系统（远景微雪 + 近景斜风雪！）
	_snow_far = _create_snow_particles(36, 1.0, 0.42, 16.0)
	_snow_near = _create_snow_particles(42, 1.5, 0.78, 30.0)
	_snow_far.z_index = 2
	_snow_near.z_index = 20
	add_child(_snow_far)
	add_child(_snow_near)

func _create_snow_particles(amount: int, sz: float, alpha: float, fall_spd: float) -> GPUParticles2D:
	var gp := GPUParticles2D.new()
	gp.amount = amount
	gp.lifetime = 8.0
	gp.preprocess = 6.0
	gp.position = Vector2(C.VIEW_W * 0.5 + 30.0, -6.0)
	gp.visibility_rect = Rect2(-220, -20, 440, 220)
	gp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var img := Image.create(int(ceil(sz)), int(ceil(sz)), false, Image.FORMAT_RGBA8)
	img.fill(Color(0.92, 0.97, 1.0, alpha))
	gp.texture = ImageTexture.create_from_image(img)

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(210.0, 4.0, 0.0)
	mat.direction = Vector3(-0.4, 1.0, 0.0)
	mat.spread = 18.0
	mat.initial_velocity_min = fall_spd * 0.75
	mat.initial_velocity_max = fall_spd * 1.25
	mat.gravity = Vector3(-18.0, 6.0, 0.0)
	gp.process_material = mat
	return gp

func update_room_weather(theme: String, wind_x: float) -> void:
	if _canvas_mod:
		if theme == "summit":
			_canvas_mod.color = Color(0.96, 0.93, 0.98, 1.0)
		elif theme == "ruins":
			_canvas_mod.color = Color(0.83, 0.85, 0.95, 1.0)
		else:
			_canvas_mod.color = Color(0.87, 0.90, 0.98, 1.0)

	_last_snow_wind = wind_x
	for gp in [_snow_far, _snow_near]:
		if gp and gp.process_material is ParticleProcessMaterial:
			var pm: ParticleProcessMaterial = gp.process_material
			pm.gravity = Vector3(wind_x * 0.9, 6.0, 0.0)

func sync_live_wind(wind_x: float) -> void:
	if absf(wind_x - _last_snow_wind) < 1.5:
		return
	_last_snow_wind = wind_x
	for gp in [_snow_far, _snow_near]:
		if gp and gp.process_material is ParticleProcessMaterial:
			var pm: ParticleProcessMaterial = gp.process_material
			pm.gravity = Vector3(wind_x * 1.15, 6.0, 0.0)

# 静态离线烘焙任意大尺寸房间背景建筑墙层与前景实心层 — 全原生 C++ fill_rect/blit_rect + 按房缓存（零切房卡顿！）
func bake_room_tiles(world, room_theme: String, room_key = -1) -> void:
	var has_key: bool = (room_key is String and room_key != "") or (room_key is int and room_key >= 0)
	if has_key and _room_tile_cache.has(room_key):
		var cached: Dictionary = _room_tile_cache[room_key]
		_bg_tile_tex = cached["bg"]
		_fg_tile_tex = cached["fg"]
		return

	var ts := C.TILE_SIZE
	var img_w := maxi(C.VIEW_W, world.cols * ts)
	var img_h := maxi(C.VIEW_H, world.rows * ts)
	var bg_img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
	var fg_img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)

	var bg_w2: Image = art.tinted_bg_w2
	var fg_w1: Image = art.tinted_fg_w1
	var fg_w2: Image = art.tinted_fg_w2
	var fg_g: Image = art.tinted_fg_girder
	var wood_img: Image = art.raw_wood_img

	# 1. 背景建筑墙 (bg_grid) — 原生 C++ blit_rect
	for ty in range(world.rows):
		for tx in range(world.cols):
			if world.bg_grid[ty][tx] <= 0 or world.tile_grid[ty][tx] > 0:
				continue
			var px := tx * ts
			var py := ty * ts
			if bg_w2:
				bg_img.blit_rect(bg_w2, Rect2i((tx * ts) % bg_w2.get_width(), (ty * ts) % bg_w2.get_height(), ts, ts), Vector2i(px, py))
			else:
				bg_img.fill_rect(Rect2i(px, py, ts, ts), Color("#141529"))
			if not world.is_bg_at(tx, ty - 1) and not world.is_tile_solid_at(tx, ty - 1):
				bg_img.fill_rect(Rect2i(px, py, ts, 1), Color("#4e6791"))

	# 2. 单向木桥 (jump_thru_grid)
	for ty in range(world.rows):
		for tx in range(world.cols):
			if world.jump_thru_grid[ty][tx] <= 0:
				continue
			var px := tx * ts
			var py := ty * ts
			var has_l: bool = tx > 0 and world.jump_thru_grid[ty][tx - 1] > 0
			var has_r: bool = tx + 1 < world.cols and world.jump_thru_grid[ty][tx + 1] > 0
			fg_img.fill_rect(Rect2i(px, py + 4, ts, 1), Color("#0c0914"))
			if wood_img:
				fg_img.blit_rect(wood_img, Rect2i((tx * ts) % wood_img.get_width(), 4, ts, 3), Vector2i(px, py + 1))
			else:
				fg_img.fill_rect(Rect2i(px, py + 1, ts, 3), Color("#5c382e"))
			fg_img.fill_rect(Rect2i(px + 3, py + 1, 1, 3), Color("#2e1b18"))
			fg_img.fill_rect(Rect2i(px, py + 1, ts, 1), Color("#5fcde4"))
			var sx := px + (0 if has_l else 1)
			var sw := ts - (0 if has_l else 1) - (0 if has_r else 1)
			fg_img.fill_rect(Rect2i(sx, py, sw, 1), Color.WHITE)
			if not has_l: fg_img.fill_rect(Rect2i(px, py + 4, 2, 2), Color("#2d3754"))
			if not has_r: fg_img.fill_rect(Rect2i(px + ts - 2, py + 4, 2, 2), Color("#2d3754"))

	# 3. 前景实心砖岩与钢梁块 (tile_grid) — 原生 C++ blit_rect / fill_rect
	var is_summit := (room_theme == "summit")
	for ty in range(world.rows):
		for tx in range(world.cols):
			var val: int = world.tile_grid[ty][tx]
			if val <= 0:
				continue
			var px := tx * ts
			var py := ty * ts
			var up: bool = world.is_tile_solid_at(tx, ty - 1)
			var down: bool = world.is_tile_solid_at(tx, ty + 1)
			var left: bool = world.is_tile_solid_at(tx - 1, ty)
			var right: bool = world.is_tile_solid_at(tx + 1, ty)
			var ul: bool = world.is_tile_solid_at(tx - 1, ty - 1)
			var ur: bool = world.is_tile_solid_at(tx + 1, ty - 1)
			var dl: bool = world.is_tile_solid_at(tx - 1, ty + 1)
			var dr: bool = world.is_tile_solid_at(tx + 1, ty + 1)
			var deep := up and down and left and right and ul and ur and dl and dr
			var hsh: int = ((tx * 73856093) ^ (ty * 19349663)) & 31

			# 工业钢梁块 (M): 按自身块顶/左对齐采样 girder_16.png 纯净桁架区 (sy=0..16)
			if val == 3:
				var m_top := ty
				while m_top > 0 and world.get_tile(tx, m_top - 1) == 3: m_top -= 1
				var m_left := tx
				while m_left > 0 and world.get_tile(m_left - 1, ty) == 3: m_left -= 1
				var lx := ((tx - m_left) * ts) % 64
				var ly := ((ty - m_top) * ts) % 16
				if fg_g:
					fg_img.blit_rect(fg_g, Rect2i(lx, ly, ts, ts), Vector2i(px, py))
				else:
					fg_img.fill_rect(Rect2i(px, py, ts, ts), Color("#1b2136"))
				if world.get_tile(tx, ty - 1) != 3:
					fg_img.fill_rect(Rect2i(px, py, ts, 2), Color("#8b9bb4"))
					fg_img.fill_rect(Rect2i(px + 2, py + 1, 1, 1), Color("#4c5978"))
					fg_img.fill_rect(Rect2i(px + 6, py + 1, 1, 1), Color("#4c5978"))
				if world.get_tile(tx, ty + 1) != 3:
					fg_img.fill_rect(Rect2i(px, py + ts - 2, ts, 1), Color("#6f7e99"))
					fg_img.fill_rect(Rect2i(px, py + ts - 1, ts, 1), Color("#0c0914"))
				if world.get_tile(tx - 1, ty) != 3:
					fg_img.fill_rect(Rect2i(px, py, 1, ts), Color("#0c0914"))
					fg_img.fill_rect(Rect2i(px + 1, py, 1, ts), Color("#8b9bb4"))
				if world.get_tile(tx + 1, ty) != 3:
					fg_img.fill_rect(Rect2i(px + ts - 2, py, 1, ts), Color("#5a6988"))
					fg_img.fill_rect(Rect2i(px + ts - 1, py, 1, ts), Color("#0c0914"))
				if not up:
					fg_img.fill_rect(Rect2i(px, py + 1, ts, 1), Color("#5fcde4"))
					fg_img.fill_rect(Rect2i(px, py, ts, 1), Color.WHITE)
				continue

			var is_ruin := (not is_summit) and (val == 2 or room_theme == "ruins")
			var inner_core := Color("#170d21") if is_summit else Color("#0f0e1c")
			var base := Color("#382245") if is_summit else (Color("#2b2d47") if is_ruin else Color("#26304a"))
			var mid := Color("#5a3869") if is_summit else (Color("#45486e") if is_ruin else Color("#3d4d73"))
			var hi := Color("#875b96") if is_summit else (Color("#6a729e") if is_ruin else Color("#657ca8"))
			var snow_shadow := Color("#c799e0") if is_summit else Color("#5fcde4")

			fg_img.fill_rect(Rect2i(px, py, ts, ts), inner_core if deep else base)

			if deep:
				if hsh < 4:
					fg_img.fill_rect(Rect2i(px + (hsh % 3), py + 2, 4, 3), base)
			elif is_ruin and (fg_w1 != null or fg_w2 != null):
				var src_tex: Image = fg_w2 if (val == 2 and fg_w2 != null) else (fg_w1 if fg_w1 != null else fg_w2)
				var mod_w := 96 if src_tex.get_width() >= 96 else 64
				fg_img.blit_rect(src_tex, Rect2i((tx * ts) % mod_w, (ty * ts) % mod_w, ts, ts), Vector2i(px, py))
			elif is_ruin:
				fg_img.fill_rect(Rect2i(px + 1, py + 1, ts - 2, 2), mid)
				fg_img.fill_rect(Rect2i(px + 1, py + 5, ts - 2, 2), mid)
				fg_img.fill_rect(Rect2i(px, py + 4, ts, 1), inner_core)
			else:
				if hsh < 14: fg_img.fill_rect(Rect2i(px + 1, py + 2, 4, 3), mid)
				if hsh > 18: fg_img.fill_rect(Rect2i(px + 3, py + 4, 3, 2), inner_core)
				if hsh % 5 == 0: fg_img.fill_rect(Rect2i(px + 2, py + 2, 2, 1), hi)

			if not left:
				fg_img.fill_rect(Rect2i(px, py, 1, ts), Color("#0a0812"))
				fg_img.fill_rect(Rect2i(px + 1, py, 1, ts), hi)
			if not right:
				fg_img.fill_rect(Rect2i(px + ts - 1, py, 1, ts), Color("#0a0812"))
			if not down:
				fg_img.fill_rect(Rect2i(px, py + ts - 1, ts, 1), Color("#0a0812"))
				if ty >= 2 and hsh % 7 == 0 and ty + 1 < world.rows and world.tile_grid[ty + 1][tx] == 0:
					fg_img.fill_rect(Rect2i(px + 3, py + ts, 2, 2), snow_shadow)
					fg_img.fill_rect(Rect2i(px + 3, py + ts, 1, 3), Color.WHITE)
			if not up:
				fg_img.fill_rect(Rect2i(px, py + 2, ts, 1), snow_shadow)
				fg_img.fill_rect(Rect2i(px, py, ts, 2), Color.WHITE)
				if hsh % 2 == 0:
					fg_img.fill_rect(Rect2i(px + 1, py + 2, 3, 1), Color.WHITE)
					fg_img.fill_rect(Rect2i(px + 2, py + 3, 2, 1), snow_shadow)
				else:
					fg_img.fill_rect(Rect2i(px + 4, py + 2, 3, 1), Color.WHITE)

			if up and left and not ul: fg_img.set_pixel(px, py, Color.WHITE)
			if up and right and not ur: fg_img.set_pixel(px + ts - 1, py, Color.WHITE)
			if not up and not left: fg_img.set_pixel(px, py, Color(0, 0, 0, 0))
			if not up and not right: fg_img.set_pixel(px + ts - 1, py, Color(0, 0, 0, 0))

	_bg_tile_tex = ImageTexture.create_from_image(bg_img)
	_fg_tile_tex = ImageTexture.create_from_image(fg_img)
	if has_key:
		_room_tile_cache[room_key] = {"bg": _bg_tile_tex, "fg": _fg_tile_tex}

func _fill_rect_img(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	var x1 := mini(img.get_width(), x0 + w)
	var y1 := mini(img.get_height(), y0 + h)
	for y in range(maxi(0, y0), y1):
		for x in range(maxi(0, x0), x1):
			img.set_pixel(x, y, col)

func _blit_raw(dst: Image, src: Image, rect: Rect2i, dx: int, dy: int) -> void:
	for sy in range(rect.size.y):
		var ty := dy + sy
		if ty < 0 or ty >= dst.get_height(): continue
		for sx in range(rect.size.x):
			var tx := dx + sx
			if tx < 0 or tx >= dst.get_width(): continue
			var c := src.get_pixel((rect.position.x + sx) % src.get_width(), (rect.position.y + sy) % src.get_height())
			if c.a > 0.01:
				dst.set_pixel(tx, ty, c)

func _blit_tinted(dst: Image, src: Image, rect: Rect2i, dx: int, dy: int, veil: Color) -> void:
	for sy in range(rect.size.y):
		var ty := dy + sy
		if ty < 0 or ty >= dst.get_height(): continue
		for sx in range(rect.size.x):
			var tx := dx + sx
			if tx < 0 or tx >= dst.get_width(): continue
			var c := src.get_pixel((rect.position.x + sx) % src.get_width(), (rect.position.y + sy) % src.get_height())
			var blended := c.lerp(Color(veil.r, veil.g, veil.b, 1.0), veil.a)
			dst.set_pixel(tx, ty, blended)

func sync_dynamic_lights(time: float) -> void:
	if game == null:
		return
	var lights: Array = []
	var cam_x: float = game.get_cam_x()
	var cam_y: float = game.get_cam_y()
	var sx := roundf(game.shake_offset_x) - cam_x
	var sy := roundf(game.shake_offset_y) - cam_y

	# 0. 原版 Celeste DeathEffect 柔和 VertexLight 动态点光源（克制自然，不发白糊屏！）
	if not game.death_orbs.is_empty():
		var first: Dictionary = game.death_orbs[0]
		var prog := clampf(float(first["t"]) / float(first["dur"]), 0.0, 1.0)
		var is_exp: bool = (first["mode"] == "explode")
		var ease_val: float = prog if is_exp else (1.0 - prog)
		var is_white: bool = (int(floor(ease_val * 10.0)) % 2 == 0)
		var orb_col: Color = Color.WHITE if is_white else _to_celeste_death_color(first["color"])
		var intensity: float = clampf(1.0 - ease_val * 0.85, 0.15, 1.0)
		lights.append({
			"x": float(first["cx"]),
			"y": float(first["cy"]),
			"radius": lerpf(36.0, 56.0, intensity),
			"color": orb_col,
			"energy": 0.72 * intensity
		})

	# 主角光晕（复活汇聚期间隐身不发光，直至落地现身！）
	var p = game.player
	if p.state != "dead" and p.state != "respawn":
		lights.append({
			"x": p.x + p.w * 0.5,
			"y": p.y + p.h * 0.5,
			"radius": 34.0,
			"color": Color("#ff6e82") if p.dashes > 0 else Color("#48e5ff"),
			"energy": 0.42
		})

	# 场景道具光晕
	var ts := float(C.TILE_SIZE)
	for prop in game.room.get("props", []):
		var k: String = prop["kind"]
		if k == "lamp":
			lights.append({"x": prop["tx"] * ts + 8.0, "y": prop["ty"] * ts - 15.0, "radius": 44.0 + sin(time * 5.0 + prop["tx"]) * 2.0, "color": Color("#ffe091"), "energy": 0.72})
		elif k == "info_booth":
			lights.append({"x": prop["tx"] * ts + 12.0, "y": prop["ty"] * ts - 16.0, "radius": 34.0, "color": Color("#5fa5ff"), "energy": 0.65})
		elif k == "neon_sign":
			var nc: Color = prop.get("color", Color("#ff5c93"))
			if game.cassette_has_blocks:
				var is_blue_sign: bool = nc.b > nc.r
				var on_beat: bool = (is_blue_sign and game.cassette_active_idx == 0) or ((not is_blue_sign) and game.cassette_active_idx == 1)
				var beat_e: float = (0.95 + game.cassette_swap_flash * 0.35) if on_beat else 0.20
				lights.append({"x": prop["tx"] * ts + 10.0, "y": prop["ty"] * ts + 4.0, "radius": 44.0 if on_beat else 22.0, "color": nc, "energy": beat_e})
			elif sin(time * 13.0 + prop["tx"]) * sin(time * 3.7) > -0.55:
				lights.append({"x": prop["tx"] * ts + 10.0, "y": prop["ty"] * ts + 4.0, "radius": 32.0, "color": nc, "energy": 0.72})
		elif k == "traffic_pole":
			if sin(time * 2.4 + prop["tx"]) > 0.15:
				lights.append({"x": prop["tx"] * ts + 4.0, "y": prop["ty"] * ts - 18.0, "radius": 22.0, "color": Color("#ffc846"), "energy": 0.62})

	# 实体光晕（未揭开的隐藏密室内的光源严格屏蔽，绝不提前穿帮泄光！）
	for e in game.entities:
		if e.has_method("get_light"):
			var ld: Dictionary = e.get_light(time) if (e is GE.Campfire or e is GE.SummitMonument or e is GE.Checkpoint or e is GE.TouchSwitch) else e.get_light()
			if not ld.is_empty():
				var hidden_light := false
				for sc in game.entities:
					if sc is GE.SecretCover and (not sc.revealed) and sc.contains_point(float(ld["x"]), float(ld["y"])):
						hidden_light = true
						break
				if not hidden_light:
					lights.append(ld)

	# 仅分配当前视口内可见的动态光源（支持大地图任意数量灯火！）
	var visible_lights: Array = []
	for d in lights:
		var scr_x := float(d["x"]) + sx
		var scr_y := float(d["y"]) + sy
		var r := float(d["radius"])
		if scr_x + r >= -24.0 and scr_x - r <= float(C.VIEW_W) + 24.0 and scr_y + r >= -24.0 and scr_y - r <= float(C.VIEW_H) + 24.0:
			visible_lights.append(d)

	for i in range(_light_pool.size()):
		var pl := _light_pool[i]
		if i < visible_lights.size():
			var d: Dictionary = visible_lights[i]
			pl.enabled = true
			pl.position = Vector2(float(d["x"]) + sx, float(d["y"]) + sy)
			pl.color = d["color"]
			pl.energy = float(d["energy"])
			var sc := (float(d["radius"]) * 2.0) / 128.0
			pl.texture_scale = sc
		else:
			pl.enabled = false

func _draw() -> void:
	if game == null or game.room.is_empty():
		return
	var time: float = game.elapsed_time
	var theme: String = game.room.get("theme", "snow")
	var wind_x: float = float(game.room.get("wind_x", -18.0))
	var ox := roundf(game.shake_offset_x)
	var oy := roundf(game.shake_offset_y)
	var cam_x: float = game.get_cam_x()
	var cam_y: float = game.get_cam_y()

	draw_set_transform(Vector2(ox, oy), 0.0, Vector2.ONE)
	_draw_background(time, game.room_index, theme, wind_x, cam_x, cam_y)

	draw_set_transform(Vector2(ox - cam_x, oy - cam_y), 0.0, Vector2.ONE)

	# 1. 背景建筑墙层
	if _bg_tile_tex:
		draw_texture(_bg_tile_tex, Vector2.ZERO)

	# 2. 背景结构道具（钢柱、电线、壁画、拱窗、霓虹灯、松树 — 严格位于前景实体地形之后！）
	for prop in game.room.get("props", []):
		if BG_PROP_KINDS.has(prop["kind"]):
			_draw_prop(prop, time)

	# 3. 前景实心 8x8 烘焙地形层
	if _fg_tile_tex:
		draw_texture(_fg_tile_tex, Vector2.ZERO)

	# 4. 前景地表道具（埋雪汽车、蓝色 (i) 信息亭、路障、路灯、红绿灯柱、护栏、天线、雪堆、旗帜）
	for prop in game.room.get("props", []):
		if not BG_PROP_KINDS.has(prop["kind"]):
			_draw_prop(prop, time)

	# 5. 出口指引箭头
	_draw_exit_hint(time)

	# 6. 实体底层轨道 / 背景结构 -> 实体主体
	var is_summit := (theme == "summit")
	for e in game.entities:
		_draw_entity_under(e, time)
	for e in game.entities:
		_draw_entity(e, time, is_summit)

	# 7. 冲刺残影
	for a in game.afterimages:
		var alpha: float = (float(a["life"]) / float(a["max_life"])) * 0.48
		var col: Color = a["color"]
		col.a = alpha
		var ahair: Array = a["hair"]
		for hi in range(ahair.size()):
			var r := 2.4 if hi == 0 else (2.0 if hi < 3 else 1.3)
			_draw_pixel_circle(ahair[hi].x, ahair[hi].y, r, col)
		draw_rect(Rect2(roundf(a["x"]), roundf(a["y"]), a["w"], a["h"]), col)

	# 8. 主角 Madeline + 6 节波浪像素长发（复活汇聚期间严格隐藏，与原版 StIntroRespawn 完全一致！）
	if game.player.state != "respawn" and (game.player.state != "dead" or game.player.death_hit_timer > 0.0):
		_draw_player(game.player, time)

	# 8.2 原版 Celeste 隐藏密室前景石墙遮罩（未探索时完整伪装为实心岩墙，撞破暗墙或踏入瞬间丝滑淡出！）
	_draw_secret_covers()

	# 8.5 原版 1:1 像素级 Celeste DeathEffect（320x180 锐利像素圆球 + 白/发色交替高频频闪！）
	_draw_death_orbs()

	# 9. 像素粒子（融合官方 dust_0..4 & particle-star）
	_draw_pixel_particles()

	# 10. 风雪拖尾线 + 磁带房全屏节拍霓虹脉冲边框
	draw_set_transform(Vector2(ox, oy), 0.0, Vector2.ONE)
	_draw_wind_streaks(time, wind_x, theme)
	if game.cassette_has_blocks:
		var pulse_c := Color("#36b4ff") if int(game.cassette_active_idx) == 0 else Color("#ff47a8")
		var edge_a: float = 0.08 + float(game.cassette_swap_flash) * 0.24
		draw_rect(Rect2(0, 0, C.VIEW_W, 2), Color(pulse_c.r, pulse_c.g, pulse_c.b, edge_a))
		draw_rect(Rect2(0, C.VIEW_H - 2, C.VIEW_W, 2), Color(pulse_c.r, pulse_c.g, pulse_c.b, edge_a))
		draw_rect(Rect2(0, 0, 2, C.VIEW_H), Color(pulse_c.r, pulse_c.g, pulse_c.b, edge_a * 0.7))
		draw_rect(Rect2(C.VIEW_W - 2, 0, 2, C.VIEW_H), Color(pulse_c.r, pulse_c.g, pulse_c.b, edge_a * 0.7))

func _draw_background(time: float, room_idx: int, theme: String, wind_x: float, cam_x: float, cam_y: float) -> void:
	var W := float(C.VIEW_W)
	var H := float(C.VIEW_H)

	if theme == "summit":
		var bands := [
			[0, 28, Color("#1d224a")], [28, 26, Color("#2e3063")],
			[54, 26, Color("#4d3b75")], [80, 28, Color("#7d4d87")],
			[108, 30, Color("#b56c98")], [138, 42, Color("#e89eb3")]
		]
		for b in bands:
			draw_rect(Rect2(0, b[0], W, b[1]), b[2])
		var s1 := int(floor(time * 3.0 + cam_x * 0.14))
		var cy_off := clampf(roundf(-cam_y * 0.08), -12.0, 12.0)
		for i in range(6):
			var cx := float(posmod(i * 68 - s1, C.VIEW_W + 80) - 40)
			var cy := float(14 + (i % 3) * 14) + cy_off
			draw_rect(Rect2(cx, cy, 46, 5), Color("#2d456b"))
			draw_rect(Rect2(cx + 8, cy - 3, 28, 3), Color("#2d456b"))
			draw_rect(Rect2(cx + 12, cy + 5, 22, 2), Color("#2d456b"))
		var s2 := int(floor(time * 5.0 + cam_x * 0.24))
		var sea_y := clampf(roundf((float(game.room_px_h - C.VIEW_H) - cam_y) * 0.10), 0.0, 18.0)
		for x in range(-20, C.VIEW_W + 40, 26):
			var px := float(x - posmod(s2, 26))
			var ph := float(26 + roundi(sin((x + s2) * 0.08) * 10.0)) - sea_y * 0.5
			draw_rect(Rect2(px, H - ph, 28, ph + 8.0), Color("#f5b3c4"))
			draw_rect(Rect2(px + 4, H - ph - 4, 20, 4), Color("#f5b3c4"))
			draw_rect(Rect2(px + 8, H - ph - 7, 12, 3), Color("#f5b3c4"))
		for x in range(-10, C.VIEW_W + 30, 34):
			var px := float(x - posmod(s2, 34))
			var ph := float(14 + roundi(cos((x + s2) * 0.09) * 6.0)) - sea_y * 0.3
			draw_rect(Rect2(px, H - ph, 24, ph + 8.0), Color("#ffd4e0"))
			draw_rect(Rect2(px + 5, H - ph - 3, 14, 3), Color("#ffd4e0"))
		return

	# 深邃雪夜星空与极光（随镜头轻微视差漂移）
	var sky_bands := [
		[0, 36, Color("#080b1c") if theme == "ruins" else Color("#090e21")],
		[36, 40, Color("#0d1229") if theme == "ruins" else Color("#0f1733")],
		[76, 48, Color("#111833") if theme == "ruins" else Color("#142042")],
		[124, 56, Color("#151e3d") if theme == "ruins" else Color("#19284f")]
	]
	for b in sky_bands:
		draw_rect(Rect2(0, b[0], W, b[1]), b[2])

	for x in range(0, C.VIEW_W, 4):
		var ay := roundf(15.0 + sin((x + cam_x * 0.12) * 0.028 + time * 0.55 + room_idx) * 5.0)
		draw_rect(Rect2(x, ay, 4, 8), Color(0.28, 0.90, 1.0, 0.12))
	for x in range(0, C.VIEW_W, 6):
		var ay := roundf(27.0 + cos((x + cam_x * 0.10) * 0.022 + time * 0.42) * 5.0)
		draw_rect(Rect2(x, ay, 6, 7), Color(0.58, 0.41, 1.0, 0.09))

	for st in _stars:
		if 0.35 + 0.65 * sin(time * 2.2 + st["phase"]) > 0.45:
			var stx := posmod(int(st["x"]) - roundi(cam_x * 0.04), C.VIEW_W)
			var sty := posmod(int(st["y"]) - roundi(cam_y * 0.03), 92)
			draw_rect(Rect2(stx, sty, 1, 1), Color("#e6f5ff") if st["bright"] else Color("#8eb3d9"))

	# 像素弯月（预烘焙 13x13 单次贴图绘制，零每帧嵌套循环开销！）
	var mx := 112 - roundi(cam_x * 0.05)
	var my := 20 - roundi(cam_y * 0.03)
	if art.moon_texture:
		draw_texture(art.moon_texture, Vector2(mx - 6, my - 6))

	# 官方预处理透明夜空版 Skyboxes/city.png 全景（随大地图镜头视差滚动，纵深感拉满！）
	if art.sky_city_transparent:
		var pan_w := 1280
		var start_x := int(floor(fposmod(540.0 + room_idx * 118.0 + cam_x * 0.24 + time * 0.45, float(pan_w))))
		var city_y := clampf(roundf((float(maxi(0, game.room_px_h - C.VIEW_H)) * 0.5 - cam_y) * 0.06), -12.0, 12.0)
		if start_x + C.VIEW_W <= pan_w:
			draw_texture_rect_region(art.sky_city_transparent, Rect2(0, city_y, W, H), Rect2(start_x, 0, W, H))
		else:
			var fw := float(pan_w - start_x)
			var rw := W - fw
			draw_texture_rect_region(art.sky_city_transparent, Rect2(0, city_y, fw, H), Rect2(start_x, 0, fw, H))
			draw_texture_rect_region(art.sky_city_transparent, Rect2(fw, city_y, rw, H), Rect2(0, 0, rw, H))
		draw_rect(Rect2(0, 0, W, H), Color(0.043, 0.055, 0.133, 0.36 if theme == "ruins" else 0.24))

	var fog := int(floor(time * wind_x * 0.25 - cam_x * 0.35))
	for i in range(3):
		var fy := H - 20.0 - i * 14.0
		var fx := float(posmod(fog + i * 112, C.VIEW_W))
		draw_rect(Rect2(fx - 70, fy, 120, 8), Color(0.69, 0.84, 0.98, 0.08))
		draw_rect(Rect2(fx - 70 + W, fy, 120, 8), Color(0.69, 0.84, 0.98, 0.08))

func _draw_pixel_circle(cx: float, cy: float, r: float, col: Color) -> void:
	var gx := roundi(cx)
	var gy := roundi(cy)
	var ri := roundi(r)
	if ri <= 0:
		return
	if ri == 1:
		draw_rect(Rect2(gx - 1, gy, 3, 1), col)
		draw_rect(Rect2(gx, gy - 1, 1, 3), col)
		return
	if ri == 2:
		draw_rect(Rect2(gx - 1, gy - 2, 3, 5), col)
		draw_rect(Rect2(gx - 2, gy - 1, 5, 3), col)
		return
	if ri == 3:
		draw_rect(Rect2(gx - 1, gy - 3, 3, 7), col)
		draw_rect(Rect2(gx - 2, gy - 2, 5, 5), col)
		draw_rect(Rect2(gx - 3, gy - 1, 7, 3), col)
		return
	# 标准平顶像素圆（杜绝上下左右 1px 凸起尖刺，1:1 匹配 Celeste particles/blob 像素圆轮廓！）
	var r2 := float(ri * ri) - 0.35
	for dy in range(-ri, ri + 1):
		var rem := r2 - float(dy * dy)
		if rem < 0.0:
			continue
		var span := floori(sqrt(rem))
		draw_rect(Rect2(gx - span, gy + dy, span * 2 + 1, 1), col)

func _draw_prop(prop: Dictionary, time: float) -> void:
	var ts := C.TILE_SIZE
	var x: int = int(prop["tx"]) * ts
	var y: int = int(prop["ty"]) * ts
	match prop["kind"]:
		"info_booth":
			draw_rect(Rect2(x - 1, y - 10, 26, 18), Color("#0c0a16"))
			draw_rect(Rect2(x, y - 9, 24, 17), Color("#25314d"))
			draw_rect(Rect2(x + 1, y - 8, 22, 2), Color("#384b73"))
			draw_rect(Rect2(x + 3, y - 5, 13, 9), Color("#140e1a"))
			draw_rect(Rect2(x + 4, y - 4, 11, 7), Color("#753f24"))
			draw_rect(Rect2(x + 4, y - 4, 11, 2), Color("#bf6f36"))
			draw_rect(Rect2(x + 2, y - 6, 15, 2), Color("#ffad54"))
			draw_rect(Rect2(x - 2, y - 10, 28, 2), Color("#5fcde4"))
			draw_rect(Rect2(x - 2, y - 12, 28, 2), Color.WHITE)
			draw_rect(Rect2(x + 18, y - 10, 4, 1), Color.WHITE)
			_draw_pixel_circle(x + 12, y - 17, 6.0, Color("#0c0a16"))
			_draw_pixel_circle(x + 12, y - 17, 5.0, Color("#3560d4"))
			_draw_pixel_circle(x + 11, y - 18, 3.0, Color("#5fa0ff"))
			draw_rect(Rect2(x + 11, y - 20, 2, 1), Color.WHITE)
			draw_rect(Rect2(x + 11, y - 18, 2, 4), Color.WHITE)
		"abandoned_car":
			draw_rect(Rect2(x + 2, y - 5, 28, 12), Color("#0c0914"))
			draw_rect(Rect2(x + 7, y - 10, 16, 6), Color("#0c0914"))
			draw_rect(Rect2(x + 8, y - 9, 14, 5), Color("#2a6b82"))
			draw_rect(Rect2(x + 8, y - 9, 14, 2), Color("#479db5"))
			draw_rect(Rect2(x + 9, y - 8, 5, 3), Color("#182438"))
			draw_rect(Rect2(x + 16, y - 8, 5, 3), Color("#182438"))
			draw_rect(Rect2(x + 10, y - 8, 2, 1), Color("#8ad4f5"))
			draw_rect(Rect2(x + 17, y - 8, 2, 1), Color("#8ad4f5"))
			draw_rect(Rect2(x + 3, y - 4, 26, 9), Color("#2d758c"))
			draw_rect(Rect2(x + 3, y - 4, 26, 2), Color("#52acc4"))
			draw_rect(Rect2(x + 3, y + 2, 26, 3), Color("#1d4459"))
			draw_rect(Rect2(x + 28, y - 2, 2, 2), Color("#ffe699"))
			draw_rect(Rect2(x + 2, y - 2, 2, 2), Color("#b52b42"))
			draw_rect(Rect2(x + 6, y + 3, 6, 5), Color("#0c0914"))
			draw_rect(Rect2(x + 20, y + 3, 6, 5), Color("#0c0914"))
			draw_rect(Rect2(x + 8, y + 5, 2, 2), Color("#55637d"))
			draw_rect(Rect2(x + 22, y + 5, 2, 2), Color("#55637d"))
			draw_rect(Rect2(x + 7, y - 9, 16, 1), Color("#5fcde4"))
			draw_rect(Rect2(x + 23, y - 4, 7, 1), Color("#5fcde4"))
			draw_rect(Rect2(x + 1, y + 6, 30, 2), Color("#5fcde4"))
			draw_rect(Rect2(x + 7, y - 11, 15, 2), Color.WHITE)
			draw_rect(Rect2(x + 23, y - 6, 6, 2), Color.WHITE)
			draw_rect(Rect2(x + 1, y + 5, 11, 2), Color.WHITE)
			draw_rect(Rect2(x + 22, y + 5, 9, 2), Color.WHITE)
		"neon_sign":
			var base_nc: Color = prop.get("color", Color("#ff5c93"))
			var flick: bool
			if game.cassette_has_blocks:
				var is_blue_sign: bool = base_nc.b > base_nc.r
				flick = (is_blue_sign and game.cassette_active_idx == 0) or ((not is_blue_sign) and game.cassette_active_idx == 1)
			else:
				flick = sin(time * 13.0 + prop["tx"]) * sin(time * 3.7) > -0.55
			draw_rect(Rect2(x - 1, y - 1, 22, 11), Color("#0c0914"))
			draw_rect(Rect2(x, y, 20, 9), Color("#1b1d33"))
			draw_rect(Rect2(x, y, 20, 1), Color("#3c4566"))
			draw_rect(Rect2(x, y + 8, 20, 1), Color("#3c4566"))
			if bool(prop.get("snow", true)):
				draw_rect(Rect2(x, y - 1, 16, 1), Color("#5fcde4"))
				draw_rect(Rect2(x, y - 2, 15, 1), Color.WHITE)
			var dim_col := Color(base_nc.r * 0.25, base_nc.g * 0.25, base_nc.b * 0.30, 1.0)
			var col: Color = (base_nc.lerp(Color.WHITE, game.cassette_swap_flash * 0.45) if game.cassette_has_blocks else base_nc) if flick else dim_col
			draw_rect(Rect2(x + 2, y + 2, 3, 1), col)
			draw_rect(Rect2(x + 2, y + 2, 1, 5), col)
			draw_rect(Rect2(x + 2, y + 6, 3, 1), col)
			draw_rect(Rect2(x + 7, y + 2, 1, 5), col)
			draw_rect(Rect2(x + 10, y + 2, 3, 1), col)
			draw_rect(Rect2(x + 11, y + 2, 1, 5), col)
			draw_rect(Rect2(x + 15, y + 2, 1, 3), col)
			draw_rect(Rect2(x + 17, y + 2, 1, 3), col)
			draw_rect(Rect2(x + 16, y + 5, 1, 2), col)
			if flick:
				draw_rect(Rect2(x + 2, y + 2, 1, 1), Color("#ffd9e8"))
				draw_rect(Rect2(x + 7, y + 2, 1, 1), Color("#ffd9e8"))
				draw_rect(Rect2(x + 11, y + 2, 1, 1), Color("#ffd9e8"))
		"road_barrier":
			draw_rect(Rect2(x, y + 1, 16, 7), Color("#0c0914"))
			draw_rect(Rect2(x + 2, y + 5, 2, 3), Color("#3d465e"))
			draw_rect(Rect2(x + 12, y + 5, 2, 3), Color("#3d465e"))
			draw_rect(Rect2(x + 1, y + 2, 14, 3), Color("#f2c14e"))
			draw_rect(Rect2(x + 3, y + 2, 2, 3), Color("#1b1d2e"))
			draw_rect(Rect2(x + 7, y + 2, 2, 3), Color("#1b1d2e"))
			draw_rect(Rect2(x + 11, y + 2, 2, 3), Color("#1b1d2e"))
			draw_rect(Rect2(x + 1, y + 1, 12, 1), Color.WHITE)
		"mural":
			var decals: Texture2D = art.get_c64("big_decals")
			if decals:
				var alpha: float = float(prop.get("alpha", 0.50))
				var mod := Color(1, 1, 1, alpha)
				if prop.get("variant") == "climb":
					draw_texture_rect_region(decals, Rect2(x, y, prop.get("w", 46), prop.get("h", 18)), Rect2(4, 348, 344, 134), mod)
				else:
					draw_texture_rect_region(decals, Rect2(x, y, prop.get("w", 24), prop.get("h", 38)), Rect2(96, 4, 206, 336), mod)
		"lamp":
			draw_rect(Rect2(x + 2, y - 16, 4, 24), Color("#0c0a16"))
			draw_rect(Rect2(x + 3, y - 16, 2, 23), Color("#405073"))
			draw_rect(Rect2(x + 1, y + 6, 6, 2), Color("#1b2236"))
			draw_rect(Rect2(x + 3, y - 18, 7, 2), Color("#405073"))
			draw_rect(Rect2(x + 3, y - 19, 7, 1), Color.WHITE)
			draw_rect(Rect2(x + 7, y - 16, 3, 3), Color("#ffe58f"))
			draw_rect(Rect2(x + 8, y - 15, 1, 1), Color.WHITE)
		"traffic_pole":
			draw_rect(Rect2(x + 3, y - 18, 2, 26), Color("#0c0a16"))
			draw_rect(Rect2(x + 3, y - 18, 1, 25), Color("#3d4c6e"))
			draw_rect(Rect2(x + 1, y - 24, 6, 11), Color("#0c0a16"))
			draw_rect(Rect2(x + 2, y - 23, 4, 9), Color("#29334d"))
			draw_rect(Rect2(x + 1, y - 25, 6, 1), Color.WHITE)
			var blink := sin(time * 2.4 + prop["tx"]) > 0.15
			draw_rect(Rect2(x + 3, y - 22, 2, 2), Color("#4a1b27"))
			draw_rect(Rect2(x + 3, y - 19, 2, 2), Color("#ffcb47") if blink else Color("#4a3d1f"))
			draw_rect(Rect2(x + 3, y - 16, 2, 2), Color("#1a3d31"))
		"pine":
			draw_rect(Rect2(x + 5, y + 3, 2, 5), Color("#291b1c"))
			for t in [[-12, 4], [-8, 8], [-3, 12]]:
				var lx := x + 6 - int(t[1] / 2)
				draw_rect(Rect2(lx, y + t[0] + 2, t[1], 4), Color("#112233"))
				draw_rect(Rect2(lx + 1, y + t[0] + 1, t[1] - 2, 3), Color("#1f4259"))
				draw_rect(Rect2(lx + 1, y + t[0] + 1, t[1] - 2, 1), Color("#5fcde4"))
				draw_rect(Rect2(lx + 1, y + t[0], t[1] - 2, 1), Color.WHITE)
		"girder":
			var h: int = int(prop.get("h", 4)) * ts
			var gv: Texture2D = art.get_c64("girder_v")
			if gv:
				for dy in range(0, h, 16):
					var sh := mini(16, h - dy)
					draw_texture_rect_region(gv, Rect2(x, y + dy, 8, sh), Rect2(48, dy % 64, 16, sh), Color(1, 1, 1, 0.88))
			else:
				draw_rect(Rect2(x, y, 2, h), Color("#121729"))
				draw_rect(Rect2(x + 6, y, 2, h), Color("#121729"))
				draw_rect(Rect2(x + 1, y, 1, h), Color("#38486b"))
				draw_rect(Rect2(x + 6, y, 1, h), Color("#38486b"))
		"antenna":
			draw_rect(Rect2(x + 3, y - 10, 2, 18), Color("#1f2840"))
			draw_rect(Rect2(x, y - 8, 8, 1), Color("#4e638f"))
			draw_rect(Rect2(x + 1, y - 5, 6, 1), Color("#4e638f"))
			if int(floor(time * 2.0 + prop["tx"])) % 2 == 0:
				draw_rect(Rect2(x + 3, y - 11, 2, 1), Color("#ff4769"))
		"fence":
			var w: int = int(prop.get("w", 3)) * ts
			draw_rect(Rect2(x, y + 3, w, 1), Color("#1b2338"))
			draw_rect(Rect2(x, y + 6, w, 1), Color("#1b2338"))
			draw_rect(Rect2(x, y + 2, w, 1), Color("#43547a"))
			for dx in range(0, w, 4):
				draw_rect(Rect2(x + dx, y + 2, 1, 6), Color("#2c3959"))
			draw_rect(Rect2(x + 1, y + 1, maxi(2, w - 4), 1), Color.WHITE)
		"arch_window":
			var glow := Color(1.0, 0.81, 0.46, 0.25) if prop.get("warm", false) else Color(0.51, 0.78, 1.0, 0.16)
			draw_rect(Rect2(x, y, 10, 14), Color("#0c0a16"))
			draw_rect(Rect2(x + 1, y + 1, 8, 12), glow)
			draw_rect(Rect2(x + 4, y + 1, 2, 12), Color("#1b2238"))
			draw_rect(Rect2(x + 1, y + 6, 8, 2), Color("#1b2238"))
			draw_rect(Rect2(x - 1, y + 13, 12, 1), Color.WHITE)
		"cable":
			var x1 := float(prop["tx"]) * ts + 4.0
			var y1 := float(prop["ty"]) * ts + 2.0
			var x2 := float(prop["tx2"]) * ts + 4.0
			var y2 := float(prop["ty2"]) * ts + 2.0
			var sag := float(prop.get("sag", 10.0)) + sin(time * 2.2 + prop["tx"]) * 1.2
			var mx := (x1 + x2) * 0.5
			var my := (y1 + y2) * 0.5 + sag
			var pts := PackedVector2Array()
			var segs := 14
			pts.resize(segs + 1)
			for i in range(segs + 1):
				var t := float(i) / float(segs)
				var it := 1.0 - t
				pts[i] = Vector2(roundf(it * it * x1 + 2.0 * it * t * mx + t * t * x2), roundf(it * it * y1 + 2.0 * it * t * my + t * t * y2))
			draw_polyline(pts, Color("#121626"), 1.0, false)
		"snow_mound":
			draw_rect(Rect2(x, y + 6, 8, 2), Color("#5fcde4"))
			draw_rect(Rect2(x + 1, y + 5, 6, 2), Color.WHITE)
			draw_rect(Rect2(x + 2, y + 4, 3, 1), Color.WHITE)
		"banner":
			var wave := roundi(sin(time * 8.0 + prop["tx"]))
			draw_rect(Rect2(x + 3, y - 6, 1, 14), Color("#33405e"))
			var bc: Color = prop.get("color", Color("#e63960"))
			draw_rect(Rect2(x + 4, y - 6, 5, 3), bc)
			draw_rect(Rect2(x + 8, y - 5 + wave, 3, 2), bc)

func _draw_secret_covers() -> void:
	var ts := C.TILE_SIZE
	var world = game.world
	var is_summit: bool = (game.room.get("theme", "snow") == "summit")
	var core_base := Color("#170d21") if is_summit else Color("#0f0e1c")
	var fleck_base := Color("#382245") if is_summit else Color("#2b2d47")
	for e in game.entities:
		if not (e is GE.SecretCover) or e.alpha <= 0.01:
			continue
		var a: float = e.alpha
		var core_col := Color(core_base.r, core_base.g, core_base.b, a)
		var fleck_col := Color(fleck_base.r, fleck_base.g, fleck_base.b, a)
		var rx := float(e.x)
		var ry := float(e.y)
		var rw := float(e.w)
		var rh := float(e.h)
		# 与周围实心岩墙深核 (=) 100% 同色无缝融合（彻底遮蔽内部草莓、窗户、雪面与陷阱，直到撞碎暗墙或踏入才丝滑揭幕！）
		draw_rect(Rect2(rx, ry, rw, rh), core_col)
		# 逐边检查相邻实心墙体：向内壁接缝自然延展 3~4px 盖住内部轮廓线与积雪，让未探索密室浑然一体如整块巨岩！
		if world:
			for dx in range(e.tw):
				var gx: int = e.tx + dx
				var px := rx + float(dx * ts)
				# 顶部接实心岩顶：上延 3px 盖住顶壁底边黑线/冰柱（不触及顶壁上表面积雪）
				if e.ty > 0 and world.is_tile_solid_at(gx, e.ty - 1):
					draw_rect(Rect2(px, ry - 3.0, float(ts), 3.0), core_col)
				# 底部接实心岩地：下延 4px 盖住密室内部地面积雪（不触及下壁底边轮廓）
				var bot_y: int = e.ty + e.th
				if bot_y < world.rows and world.is_tile_solid_at(gx, bot_y):
					draw_rect(Rect2(px, ry + rh, float(ts), 4.0), core_col)
			for dy in range(e.th):
				var gy: int = e.ty + dy
				var py := ry + float(dy * ts)
				if e.tx > 0 and world.is_tile_solid_at(e.tx - 1, gy):
					draw_rect(Rect2(rx - 3.0, py, 3.0, float(ts)), core_col)
				var r_x: int = e.tx + e.tw
				if r_x < world.cols and world.is_tile_solid_at(r_x, gy):
					draw_rect(Rect2(rx + rw, py, 3.0, float(ts)), core_col)
		# 与实心岩墙深核完全一致的稀疏石块纹理点缀
		for dy in range(e.th):
			var py := ry + float(dy * ts)
			for dx in range(e.tw):
				var px := rx + float(dx * ts)
				var hsh: int = (((e.tx + dx) * 73856093) ^ ((e.ty + dy) * 19349663)) & 31
				if hsh < 4:
					draw_rect(Rect2(px + float(hsh % 3), py + 2.0, 4.0, 3.0), fleck_col)

func _draw_single_exit_arrow(tx_i: int, ty_i: int, dir: String, time: float) -> void:
	var x := tx_i * C.TILE_SIZE + 4
	var y := ty_i * C.TILE_SIZE + 4
	# 若指引箭头位于未揭开的隐藏暗室遮罩内，自动隐藏绝不剧透！
	for sc in game.entities:
		if sc is GE.SecretCover and (not sc.revealed) and sc.contains_point(float(x), float(y)):
			return
	var pulse := 0.65 + 0.35 * sin(time * 4.8)
	var bob := roundi(sin(time * 5.0) * 1.5)
	var dark := Color(0.047, 0.035, 0.078, pulse)
	var bright := Color(0.62, 0.94, 1.0, pulse)
	if dir == "up":
		draw_rect(Rect2(x - 1, y - 4 + bob, 4, 2), dark)
		draw_rect(Rect2(x - 3, y - 2 + bob, 8, 3), dark)
		draw_rect(Rect2(x - 1, y + bob, 4, 4), dark)
		draw_rect(Rect2(x, y - 3 + bob, 2, 1), bright)
		draw_rect(Rect2(x - 1, y - 2 + bob, 4, 1), bright)
		draw_rect(Rect2(x - 2, y - 1 + bob, 6, 1), bright)
		draw_rect(Rect2(x, y + bob, 2, 3), bright)
	elif dir == "down":
		draw_rect(Rect2(x - 1, y - 4 + bob, 4, 4), dark)
		draw_rect(Rect2(x - 3, y - 1 + bob, 8, 3), dark)
		draw_rect(Rect2(x - 1, y + 2 + bob, 4, 2), dark)
		draw_rect(Rect2(x, y - 3 + bob, 2, 3), bright)
		draw_rect(Rect2(x - 2, y + bob, 6, 1), bright)
		draw_rect(Rect2(x - 1, y + 1 + bob, 4, 1), bright)
		draw_rect(Rect2(x, y + 2 + bob, 2, 1), bright)
	elif dir == "left":
		draw_rect(Rect2(x - 4 - bob, y - 1, 2, 4), dark)
		draw_rect(Rect2(x - 3 - bob, y - 3, 4, 8), dark)
		draw_rect(Rect2(x - 1 - bob, y - 1, 5, 4), dark)
		draw_rect(Rect2(x - 3 - bob, y, 1, 2), bright)
		draw_rect(Rect2(x - 2 - bob, y - 1, 1, 4), bright)
		draw_rect(Rect2(x - 1 - bob, y - 2, 1, 6), bright)
		draw_rect(Rect2(x - bob, y, 3, 2), bright)
	else:
		draw_rect(Rect2(x - 4 + bob, y - 1, 5, 4), dark)
		draw_rect(Rect2(x - 1 + bob, y - 3, 4, 8), dark)
		draw_rect(Rect2(x + 2 + bob, y - 1, 2, 4), dark)
		draw_rect(Rect2(x + 2 + bob, y, 1, 2), bright)
		draw_rect(Rect2(x + 1 + bob, y - 1, 1, 4), bright)
		draw_rect(Rect2(x + bob, y - 2, 1, 6), bright)
		draw_rect(Rect2(x - 3 + bob, y, 3, 2), bright)

func _draw_exit_hint(time: float) -> void:
	var drew_any := false
	var exits_arr = game.room.get("exits", [])
	if exits_arr is Array and not exits_arr.is_empty():
		for ex in exits_arr:
			if bool(ex.get("show_hint", false)):
				_draw_single_exit_arrow(int(ex.get("hint_tx", 0)), int(ex.get("hint_ty", 0)), String(ex.get("hint_dir", ex.get("edge", "right"))), time)
				drew_any = true
	if not drew_any:
		var h = game.room.get("exit_hint", null)
		if h != null:
			_draw_single_exit_arrow(int(h["tx"]), int(h["ty"]), String(h["dir"]), time)

func _draw_spike_strip(lx: float, ly: float, length_tiles: float, dir: String, is_summit: bool) -> void:
	var x := roundi(lx)
	var y := roundi(ly)
	var count := maxi(1, roundi(length_tiles * 2.0))
	var out_col := Color("#1f1238") if is_summit else Color("#0c0914")
	var mid_col := Color("#685ed4") if is_summit else Color("#5b6f94")
	var hi_col := Color("#a3e4ff") if is_summit else Color("#cfe5fc")
	var tip_col := Color.WHITE

	for i in range(count):
		var tall := (i % 2 == 0)
		if dir == "up":
			var sx := x + i * 4
			var by := y + 5
			draw_rect(Rect2(sx, by - 2, 4, 2), out_col)
			draw_rect(Rect2(sx + 1, by - 2, 2, 2), mid_col)
			draw_rect(Rect2(sx + 1, by - 2, 1, 1), hi_col)
			if tall:
				draw_rect(Rect2(sx, by - 3, 4, 1), out_col)
				draw_rect(Rect2(sx + 1, by - 4, 1, 2), hi_col)
				draw_rect(Rect2(sx + 2, by - 4, 1, 2), mid_col)
				draw_rect(Rect2(sx + 2, by - 5, 1, 1), hi_col)
				draw_rect(Rect2(sx + 1, by - 6, 1, 2), tip_col)
			else:
				draw_rect(Rect2(sx + 1, by - 3, 1, 1), hi_col)
				draw_rect(Rect2(sx + 2, by - 3, 1, 1), mid_col)
				draw_rect(Rect2(sx + 2, by - 4, 1, 1), tip_col)
		elif dir == "down":
			var sx := x + i * 4
			draw_rect(Rect2(sx, y, 4, 2), out_col)
			draw_rect(Rect2(sx + 1, y, 2, 2), mid_col)
			draw_rect(Rect2(sx + 1, y + 1, 1, 1), hi_col)
			if tall:
				draw_rect(Rect2(sx, y + 2, 4, 1), out_col)
				draw_rect(Rect2(sx + 1, y + 2, 1, 2), hi_col)
				draw_rect(Rect2(sx + 2, y + 2, 1, 2), mid_col)
				draw_rect(Rect2(sx + 2, y + 4, 1, 1), hi_col)
				draw_rect(Rect2(sx + 1, y + 4, 1, 2), tip_col)
			else:
				draw_rect(Rect2(sx + 1, y + 2, 1, 1), hi_col)
				draw_rect(Rect2(sx + 2, y + 2, 1, 1), mid_col)
				draw_rect(Rect2(sx + 2, y + 3, 1, 1), tip_col)
		elif dir == "left":
			var sy := y + i * 4
			var bx := x + 5
			draw_rect(Rect2(bx - 2, sy, 2, 4), out_col)
			draw_rect(Rect2(bx - 2, sy + 1, 2, 2), mid_col)
			draw_rect(Rect2(bx - 2, sy + 1, 1, 1), hi_col)
			if tall:
				draw_rect(Rect2(bx - 3, sy, 1, 4), out_col)
				draw_rect(Rect2(bx - 4, sy + 1, 2, 1), hi_col)
				draw_rect(Rect2(bx - 4, sy + 2, 2, 1), mid_col)
				draw_rect(Rect2(bx - 5, sy + 2, 1, 1), hi_col)
				draw_rect(Rect2(bx - 6, sy + 1, 2, 1), tip_col)
			else:
				draw_rect(Rect2(bx - 3, sy + 1, 1, 1), hi_col)
				draw_rect(Rect2(bx - 3, sy + 2, 1, 1), mid_col)
				draw_rect(Rect2(bx - 4, sy + 2, 1, 1), tip_col)
		else:
			var sy := y + i * 4
			draw_rect(Rect2(x, sy, 2, 4), out_col)
			draw_rect(Rect2(x, sy + 1, 2, 2), mid_col)
			draw_rect(Rect2(x + 1, sy + 1, 1, 1), hi_col)
			if tall:
				draw_rect(Rect2(x + 2, sy, 1, 4), out_col)
				draw_rect(Rect2(x + 2, sy + 1, 2, 1), hi_col)
				draw_rect(Rect2(x + 2, sy + 2, 2, 1), mid_col)
				draw_rect(Rect2(x + 4, sy + 2, 1, 1), hi_col)
				draw_rect(Rect2(x + 4, sy + 1, 2, 1), tip_col)
			else:
				draw_rect(Rect2(x + 2, sy + 1, 1, 1), hi_col)
				draw_rect(Rect2(x + 2, sy + 2, 1, 1), mid_col)
				draw_rect(Rect2(x + 3, sy + 2, 1, 1), tip_col)

func _draw_entity_under(e, time: float) -> void:
	if e is GE.ZipMover:
		# 1:1 原版第一章《遗忘都市》红绿灯滑块轨道：起止双端铸铁滑轮 + 物理同步双股铁锈链绳！
		var sx := roundi(e.start_x + e.w * 0.5)
		var sy := roundi(e.start_y + e.h * 0.5)
		var tx := roundi(e.target_x + e.w * 0.5)
		var ty := roundi(e.target_y + e.h * 0.5)
		var dist := maxf(1.0, Vector2(tx - sx, ty - sy).length())
		var ux := (tx - sx) / dist
		var uy := (ty - sy) / dist
		var nx := -uy * 3.2
		var ny := ux * 3.2
		# 链绳滚动严格与滑块移动像素 1:1 咬合，绝不脱节！
		var travel_px := floori(e.percent * dist)
		var steps := ceili(dist)
		for side in [-1.0, 1.0]:
			for i in range(steps + 1):
				var px := roundi(sx + nx * side + ux * float(i))
				var py := roundi(sy + ny * side + uy * float(i))
				# 1px 暗底描边让铁锈链条在深蓝夜空中轮廓极其清晰
				draw_rect(Rect2(px, py + 1, 1, 1), Color("#0b0812"))
				var link_i := posmod(i - travel_px * (1 if side > 0.0 else -1), 4)
				var col: Color
				if link_i == 0:
					col = Color("#9e6559")
				elif link_i == 1 or link_i == 2:
					col = Color("#663931")
				else:
					col = Color("#24141c")
				draw_rect(Rect2(px, py, 1, 1), col)
		# 起止两端都绘制咬合旋转的 11x11 像素铸铁齿轮，滑块滑出后起点端绝不悬空断线！
		var cog_idx: int = posmod(int(floor(float(e.percent) * dist * 0.25)), art.zip_cog_frames.size())
		var cog_tex: ImageTexture = art.zip_cog_frames[cog_idx]
		draw_texture(cog_tex, Vector2(sx - 5, sy - 5))
		draw_texture(cog_tex, Vector2(tx - 5, ty - 5))
	elif e is GE.CassetteBlock:
		# 虚化 / 阻塞状态的蓝粉节拍砖块在底层绘制半透明虚线框，第 5/6/7 拍渐亮蓄力清晰预告下一拍落脚点！
		if not e.collidable:
			var dx: int = e.x
			var dy: int = e.y + roundi(e.pulse_y)
			var w: int = e.w
			var h: int = e.h
			var is_blue: bool = (e.color_index == 0)
			var step8: int = game.cassette_step_in_phase
			var pre_lvl: float = 0.0 if (e.active or step8 < 5) else (0.35 if step8 == 5 else (0.65 if step8 == 6 else 1.0))
			var base_c := Color("#3da6ff") if is_blue else Color("#ff4aa6")
			var fill_a: float = 0.28 if e.blocked else (0.10 + pre_lvl * 0.20)
			var rim_a: float = 0.92 if e.blocked else (0.46 + pre_lvl * 0.48)
			draw_rect(Rect2(dx + 1, dy + 1, w - 2, h - 2), Color(base_c.r, base_c.g, base_c.b, fill_a))
			var rim_c := base_c.lerp(Color.WHITE, pre_lvl * 0.35)
			rim_c.a = rim_a
			# 四周 2px 间断像素虚线框 + 四角铆钉标识
			for px in range(dx, dx + w, 4):
				var seg := mini(2, dx + w - px)
				draw_rect(Rect2(px, dy, seg, 1), rim_c)
				draw_rect(Rect2(px, dy + h - 1, seg, 1), rim_c)
			for py in range(dy, dy + h, 4):
				var seg := mini(2, dy + h - py)
				draw_rect(Rect2(dx, py, 1, seg), rim_c)
				draw_rect(Rect2(dx + w - 1, py, 1, seg), rim_c)
			for cpt in [[dx + 2, dy + 2], [dx + w - 3, dy + 2], [dx + 2, dy + h - 3], [dx + w - 3, dy + h - 3]]:
				draw_rect(Rect2(cpt[0], cpt[1], 1, 1), Color(1.0, 1.0, 1.0, rim_a * 0.85))
	elif e is GE.Signpost:
		var x: int = e.x
		var y: int = e.y
		draw_rect(Rect2(x + 2, y + 5, 4, 7), Color("#0c0914"))
		draw_rect(Rect2(x + 3, y + 5, 2, 7), Color("#593629"))
		draw_rect(Rect2(x - 1, y, 10, 7), Color("#0c0914"))
		draw_rect(Rect2(x, y + 1, 8, 5), Color("#82523d"))
		draw_rect(Rect2(x, y, 8, 1), Color.WHITE)
		draw_rect(Rect2(x + 1, y + 3, 6, 1), Color("#d4aa8c"))
		draw_rect(Rect2(x + 1, y + 5, 4, 1), Color("#d4aa8c"))
		if e.player_near and not game.dialog_open and not game.cutscene_active:
			# 原版 Celeste TalkComponent 悬浮对话气泡（清晰标识独立交互键 [E]，绝不再提示易误触的 ↑ 键！）
			var bob := roundi(sin(time * 6.5) * 1.3)
			var bx := x - 2
			var by := y - 13 + bob
			# 气泡黑描边与小尖角
			draw_rect(Rect2(bx, by + 1, 12, 8), Color("#0c0914"))
			draw_rect(Rect2(bx + 1, by, 10, 10), Color("#0c0914"))
			draw_rect(Rect2(bx + 5, by + 10, 2, 2), Color("#0c0914"))
			# 纯白圆角对话气泡主体
			draw_rect(Rect2(bx + 1, by + 1, 10, 8), Color("#f5fbff"))
			draw_rect(Rect2(bx + 2, by + 8, 8, 1), Color("#cce5f7"))
			draw_rect(Rect2(bx + 5, by + 9, 2, 1), Color("#f5fbff"))
			# 气泡内清晰像素字母 "E" (深青黑)
			var ec := Color("#16233d")
			draw_rect(Rect2(bx + 4, by + 2, 1, 5), ec)
			draw_rect(Rect2(bx + 4, by + 2, 4, 1), ec)
			draw_rect(Rect2(bx + 4, by + 4, 3, 1), ec)
			draw_rect(Rect2(bx + 4, by + 6, 4, 1), ec)
	elif e is GE.Campfire:
		var x := roundi(e.x)
		var y := roundi(e.y)
		var fl := int(floor(time * 12.0)) % 3
		draw_rect(Rect2(x - 6, y - 3, 12, 3), Color("#0c0914"))
		draw_rect(Rect2(x - 5, y - 3, 10, 2), Color("#6b402e"))
		draw_rect(Rect2(x - 4, y - 3, 3, 1), Color("#9e664b"))
		draw_rect(Rect2(x + 1, y - 2, 3, 1), Color("#9e664b"))
		draw_rect(Rect2(x - 4, y - 6 - (1 if fl == 0 else 0), 8, 4), Color("#ff5924"))
		draw_rect(Rect2(x - 3, y - 9 - (1 if fl == 1 else 0), 6, 4), Color("#ff5924"))
		draw_rect(Rect2(x - 1, y - 11 + (1 if fl == 2 else 0), 2, 3), Color("#ff5924"))
		draw_rect(Rect2(x - 3, y - 5, 6, 3), Color("#ffda47"))
		draw_rect(Rect2(x - 2, y - 8 + (1 if fl == 2 else 0), 4, 3), Color("#ffda47"))
		draw_rect(Rect2(x - 1, y - 5, 2, 2), Color("#fff9d6"))
	elif e is GE.SummitMonument:
		var x: int = e.x
		var y: int = e.y
		var glow := 0.65 + 0.35 * sin(time * 4.0)
		draw_rect(Rect2(x - 2, y + 21, 22, 5), Color("#0c0914"))
		draw_rect(Rect2(x + 1, y + 3, 16, 19), Color("#0c0914"))
		draw_rect(Rect2(x + 3, y - 1, 12, 5), Color("#0c0914"))
		draw_rect(Rect2(x - 1, y + 22, 20, 3), Color("#2d3959"))
		draw_rect(Rect2(x + 2, y + 4, 14, 17), Color("#485880"))
		draw_rect(Rect2(x + 4, y, 10, 4), Color("#485880"))
		draw_rect(Rect2(x + 2, y + 4, 2, 17), Color("#6c82b5"))
		draw_rect(Rect2(x + 4, y + 1, 10, 1), Color("#5fcde4"))
		draw_rect(Rect2(x + 4, y, 10, 1), Color.WHITE)
		draw_rect(Rect2(x + 2, y + 4, 14, 1), Color.WHITE)
		draw_rect(Rect2(x + 6, y + 9, 6, 4), Color(1.0, 0.88, 0.45, glow))
		draw_rect(Rect2(x + 8, y + 10, 2, 2), Color.WHITE)
		var wave := roundi(sin(time * 9.0))
		draw_rect(Rect2(x + 8, y - 12, 1, 12), Color("#d4e6ff"))
		draw_rect(Rect2(x + 9, y - 13, 8, 6), Color("#0c0914"))
		draw_rect(Rect2(x + 9, y - 12, 6, 4), Color("#ff3859"))
		draw_rect(Rect2(x + 14, y - 11 + wave, 3, 3), Color("#ff3859"))
	elif e is GE.Checkpoint:
		var cx := roundi(e.x)
		var cy := roundi(e.y)
		# 石墩基座 + 雪顶
		draw_rect(Rect2(cx - 5, cy - 4, 10, 4), Color("#0c0914"))
		draw_rect(Rect2(cx - 4, cy - 3, 8, 3), Color("#424d6e"))
		draw_rect(Rect2(cx - 4, cy - 4, 8, 1), Color("#5fcde4"))
		draw_rect(Rect2(cx - 3, cy - 5, 6, 1), Color.WHITE)
		# 铁艺路标杆
		draw_rect(Rect2(cx - 1, cy - 18, 3, 14), Color("#0c0914"))
		draw_rect(Rect2(cx, cy - 18, 1, 14), Color("#7387b0"))
		# 顶部水晶灯笼
		draw_rect(Rect2(cx - 3, cy - 22, 7, 6), Color("#0c0914"))
		var lamp_col: Color
		if e.activated:
			lamp_col = Color.WHITE if e.flash_timer > 0.1 else Color("#7cf4ff")
		else:
			lamp_col = Color("#34446b")
		draw_rect(Rect2(cx - 2, cy - 21, 5, 4), lamp_col)
		if e.activated:
			draw_rect(Rect2(cx - 1, cy - 20, 3, 2), Color.WHITE)
			# 激活后展翅飘扬的红色雪山旗帜！
			var wave := roundi(sin(time * 9.5 + e.tx))
			draw_rect(Rect2(cx + 2, cy - 16, 8, 5), Color("#0c0914"))
			draw_rect(Rect2(cx + 2, cy - 15, 5, 3), Color("#ff3859"))
			draw_rect(Rect2(cx + 7, cy - 14 + wave, 3, 2), Color("#ff6b86"))
		else:
			draw_rect(Rect2(cx, cy - 20, 1, 1), Color("#7e96cc"))
			# 未激活时垂落的暗色小旗
			draw_rect(Rect2(cx + 1, cy - 15, 2, 4), Color("#26304a"))

func _draw_entity(e, time: float, is_summit: bool) -> void:
	var ts := C.TILE_SIZE
	if e is GE.Spike:
		_draw_spike_strip(e.x, e.y, e.length, e.dir, is_summit)
	elif e is GE.DashCrystal:
		var bob := roundi(sin(e.phase) * 1.4)
		var x := roundi(e.cx)
		var y := roundi(e.cy + bob)
		if e.respawn_timer > 0.0:
			var dc := Color(1.0, 0.72, 0.96, 0.52) if e.two_dash else Color(0.73, 1.0, 0.88, 0.52)
			for pt in [[0,-4],[-2,-2],[2,-2],[-3,0],[3,0],[-2,2],[2,2],[0,4]]:
				draw_rect(Rect2(x + pt[0], y + pt[1], 1, 1), dc)
			return
		var out_c := Color("#240c24") if e.two_dash else Color("#0c1f1d")
		var edge := Color.WHITE if e.flash_timer > 0.0 else (Color("#ffd6fa") if e.two_dash else Color("#d2ffeb"))
		var core := Color.WHITE if e.flash_timer > 0.0 else (Color("#ff6be6") if e.two_dash else Color("#4df59e"))
		var shade := Color("#b3229e") if e.two_dash else Color("#18a36c")
		draw_rect(Rect2(x, y - 6, 1, 13), out_c)
		draw_rect(Rect2(x - 1, y - 5, 3, 11), out_c)
		draw_rect(Rect2(x - 2, y - 4, 5, 9), out_c)
		draw_rect(Rect2(x - 3, y - 3, 7, 7), out_c)
		draw_rect(Rect2(x - 4, y - 1, 9, 3), out_c)
		draw_rect(Rect2(x, y - 5, 1, 11), edge)
		draw_rect(Rect2(x - 1, y - 4, 3, 9), edge)
		draw_rect(Rect2(x - 2, y - 3, 5, 7), edge)
		draw_rect(Rect2(x - 3, y - 1, 7, 3), edge)
		draw_rect(Rect2(x, y - 4, 1, 9), core)
		draw_rect(Rect2(x - 1, y - 3, 3, 7), core)
		draw_rect(Rect2(x - 2, y - 1, 5, 3), core)
		draw_rect(Rect2(x, y + 1, 2, 2), shade)
		draw_rect(Rect2(x + 1, y, 2, 2), shade)
		draw_rect(Rect2(x - 1, y - 3, 1, 2), Color.WHITE)
		draw_rect(Rect2(x, y - 4, 1, 1), Color.WHITE)
		# 双冲刺粉水晶额外绘制两侧标志性“双翼棱尖”！
		if e.two_dash:
			draw_rect(Rect2(x - 5, y - 1, 1, 3), out_c)
			draw_rect(Rect2(x + 5, y - 1, 1, 3), out_c)
			draw_rect(Rect2(x - 4, y, 1, 1), Color("#ffd6fa"))
			draw_rect(Rect2(x + 4, y, 1, 1), Color("#ffd6fa"))
	elif e is GE.Spring:
		# 1:1 原版 2018《蔚蓝》木板 + 银灰折叠钢弹簧跳板（绝非红蹦床！）
		var ext := 0
		if e.bounce_timer > 0.0:
			var p_norm := 1.0 - clampf(e.bounce_timer / 0.34, 0.0, 1.0)
			var frames: Array[int] = [6, 5, 2, 4, 1, 0]
			ext = frames[mini(5, floori(p_norm * 6.0))]
		if e.dir == "up":
			var bx: int = e.x
			var by: int = e.y + e.h # 底部贴地 y
			var pad_y: int = by - 5 - ext
			# 铁灰色底板
			draw_rect(Rect2(bx + 2, by - 2, 12, 2), Color("#0c0914"))
			draw_rect(Rect2(bx + 3, by - 1, 10, 1), Color("#5a6988"))
			# 银灰 Z 字形金属弹簧线圈
			var coil_top := pad_y + 3
			var coil_bot := by - 2
			var coil_h := coil_bot - coil_top
			if coil_h > 0:
				draw_rect(Rect2(bx + 4, coil_top, 8, coil_h), Color("#0c0914"))
				for cy in range(coil_top, coil_bot):
					var zig := (cy - coil_top) % 2
					draw_rect(Rect2(bx + 5 + zig, cy, 5, 1), Color("#b8c8e0") if zig == 0 else Color("#6e80a1"))
			# 16x3 原版实木弹跳板（圆角黑描边 + 暖木顶高光 + 铆钉）
			draw_rect(Rect2(bx, pad_y + 1, 16, 2), Color("#0c0914"))
			draw_rect(Rect2(bx + 1, pad_y, 14, 4), Color("#0c0914"))
			draw_rect(Rect2(bx + 1, pad_y + 1, 14, 2), Color("#8c4f32"))
			draw_rect(Rect2(bx + 2, pad_y + 1, 12, 1), Color("#cf8a55"))
			draw_rect(Rect2(bx + 2, pad_y + 2, 12, 1), Color("#592e22"))
			draw_rect(Rect2(bx + 3, pad_y + 1, 1, 1), Color("#2d2433"))
			draw_rect(Rect2(bx + 12, pad_y + 1, 1, 1), Color("#2d2433"))
		elif e.dir == "right":
			var bx: int = e.x
			var by: int = e.y
			var pad_x: int = bx + 2 + ext
			draw_rect(Rect2(bx, by + 2, 2, 12), Color("#0c0914"))
			draw_rect(Rect2(bx, by + 3, 1, 10), Color("#5a6988"))
			var coil_w := pad_x - (bx + 2)
			if coil_w > 0:
				draw_rect(Rect2(bx + 2, by + 4, coil_w, 8), Color("#0c0914"))
				for cx in range(bx + 2, pad_x):
					var zig := (cx - (bx + 2)) % 2
					draw_rect(Rect2(cx, by + 5 + zig, 1, 5), Color("#b8c8e0") if zig == 0 else Color("#6e80a1"))
			draw_rect(Rect2(pad_x, by + 1, 4, 14), Color("#0c0914"))
			draw_rect(Rect2(pad_x + 1, by, 2, 16), Color("#0c0914"))
			draw_rect(Rect2(pad_x + 1, by + 1, 2, 14), Color("#8c4f32"))
			draw_rect(Rect2(pad_x + 2, by + 2, 1, 12), Color("#cf8a55"))
			draw_rect(Rect2(pad_x + 1, by + 2, 1, 12), Color("#592e22"))
			draw_rect(Rect2(pad_x + 2, by + 3, 1, 1), Color("#2d2433"))
			draw_rect(Rect2(pad_x + 2, by + 12, 1, 1), Color("#2d2433"))
		else:
			var bx: int = e.x + e.w
			var by: int = e.y
			var pad_x: int = bx - 6 - ext
			draw_rect(Rect2(bx - 2, by + 2, 2, 12), Color("#0c0914"))
			draw_rect(Rect2(bx - 1, by + 3, 1, 10), Color("#5a6988"))
			var coil_l := pad_x + 4
			var coil_w := (bx - 2) - coil_l
			if coil_w > 0:
				draw_rect(Rect2(coil_l, by + 4, coil_w, 8), Color("#0c0914"))
				for cx in range(coil_l, bx - 2):
					var zig := (cx - coil_l) % 2
					draw_rect(Rect2(cx, by + 5 + zig, 1, 5), Color("#b8c8e0") if zig == 0 else Color("#6e80a1"))
			draw_rect(Rect2(pad_x, by + 1, 4, 14), Color("#0c0914"))
			draw_rect(Rect2(pad_x + 1, by, 2, 16), Color("#0c0914"))
			draw_rect(Rect2(pad_x + 1, by + 1, 2, 14), Color("#8c4f32"))
			draw_rect(Rect2(pad_x + 1, by + 2, 1, 12), Color("#cf8a55"))
			draw_rect(Rect2(pad_x + 2, by + 2, 1, 12), Color("#592e22"))
			draw_rect(Rect2(pad_x + 1, by + 3, 1, 1), Color("#2d2433"))
			draw_rect(Rect2(pad_x + 1, by + 12, 1, 1), Color("#2d2433"))
	elif e is GE.CrumbleBlock:
		var dx := roundi(e.x + e.shake_x)
		var dy := roundi(e.y + e.shake_y)
		if e.state == "gone":
			var col := Color(1.0, 0.91, 0.74, 0.72) if e.timer < 0.45 else Color(0.71, 0.75, 0.82, 0.35)
			for px in range(dx, dx + e.w, 2):
				draw_rect(Rect2(px, dy, 1, 1), col)
				draw_rect(Rect2(px, dy + e.h - 1, 1, 1), col)
			for py in range(dy, dy + e.h, 2):
				draw_rect(Rect2(dx, py, 1, 1), col)
				draw_rect(Rect2(dx + e.w - 1, py, 1, 1), col)
			return
		var cols := maxi(1, roundi(float(e.w) / ts))
		var rows := maxi(1, roundi(float(e.h) / ts))
		var crack_col := Color("#fff3c4") if (e.state == "shaking" and int(floor(e.timer * 24.0)) % 2 == 0) else Color("#181017")
		for r in range(rows):
			for c in range(cols):
				var bx := dx + c * ts
				var by := dy + r * ts
				var v := (r * 3 + c * 5) % 4
				draw_rect(Rect2(bx, by, ts, ts), Color("#0c0914"))
				draw_rect(Rect2(bx + 1, by + 1, ts - 2, ts - 2), Color("#473333"))
				draw_rect(Rect2(bx + 1, by + 1, ts - 3, ts - 3), Color("#73564e"))
				draw_rect(Rect2(bx + 1, by + 1, ts - 3, 1), Color("#a8897a"))
				draw_rect(Rect2(bx + 1, by + 1, 1, ts - 4), Color("#a8897a"))
				draw_rect(Rect2(bx + 2 + (v % 2), by + 2, 1, 1), Color("#c4a898"))
				draw_rect(Rect2(bx + 5 - (v % 2), by + 5, 1, 1), Color("#332226"))
				if v == 0:
					draw_rect(Rect2(bx + 3, by + 1, 1, 2), crack_col)
					draw_rect(Rect2(bx + 4, by + 3, 1, 2), crack_col)
					draw_rect(Rect2(bx + 5, by + 5, 2, 1), crack_col)
				elif v == 1:
					draw_rect(Rect2(bx + 5, by + 1, 1, 2), crack_col)
					draw_rect(Rect2(bx + 4, by + 3, 1, 1), crack_col)
					draw_rect(Rect2(bx + 2, by + 4, 2, 1), crack_col)
					draw_rect(Rect2(bx + 2, by + 5, 1, 2), crack_col)
				elif v == 2:
					draw_rect(Rect2(bx + 1, by + 3, 2, 1), crack_col)
					draw_rect(Rect2(bx + 3, by + 4, 2, 1), crack_col)
					draw_rect(Rect2(bx + 4, by + 5, 1, 2), crack_col)
				else:
					draw_rect(Rect2(bx + 4, by + 1, 1, 3), crack_col)
					draw_rect(Rect2(bx + 5, by + 4, 1, 1), crack_col)
					draw_rect(Rect2(bx + 3, by + 4, 1, 2), crack_col)
				if rows > 1 and r > 0:
					draw_rect(Rect2(bx, by, 2, 1), Color("#0c0914"))
					draw_rect(Rect2(bx + ts - 2, by, 2, 1), Color("#0c0914"))
		draw_rect(Rect2(dx + 1, dy + 2, e.w - 2, 1), Color("#5fcde4"))
		draw_rect(Rect2(dx + 1, dy, e.w - 2, 2), Color.WHITE)
		for px in range(dx + 2, dx + e.w - 2, 4):
			draw_rect(Rect2(px, dy + 2, 2, 1), Color.WHITE)
	elif e is GE.DashBlock:
		if e.broken:
			return
		# 1:1 原版 2018《蔚蓝》隐藏砖块：与周围废墟砖岩无缝融为一体，绝不发蓝光，仅靠石材表面的细微暗色裂纹提示可冲碎！
		var dx: int = e.x; var dy: int = e.y; var w: int = e.w; var h: int = e.h
		var cols := maxi(1, roundi(float(w) / ts))
		var rows := maxi(1, roundi(float(h) / ts))
		var base_tx := int(dx / ts)
		var base_ty := int(dy / ts)
		var tex_w2: Texture2D = art.get_c64("wall_ruined_2")
		for r in range(rows):
			for c in range(cols):
				var tx := base_tx + c
				var ty := base_ty + r
				var bx := dx + c * ts
				var by := dy + r * ts
				if tex_w2:
					draw_texture_rect_region(tex_w2, Rect2(bx, by, ts, ts), Rect2((tx * ts) % 64, (ty * ts) % 64, ts, ts))
					draw_rect(Rect2(bx, by, ts, ts), Color(0.055, 0.059, 0.125, 0.30))
				else:
					draw_rect(Rect2(bx, by, ts, ts), Color("#2b2d47"))
				# 仅在临空的外边界绘制原版砖岩黑描边/高光/积雪，内部与实心墙体自然衔接！
				var exp_l: bool = (c == 0) and not game.world.is_tile_solid_at(tx - 1, ty)
				var exp_r: bool = (c == cols - 1) and not game.world.is_tile_solid_at(tx + 1, ty)
				var exp_u: bool = (r == 0) and not game.world.is_tile_solid_at(tx, ty - 1)
				var exp_d: bool = (r == rows - 1) and not game.world.is_tile_solid_at(tx, ty + 1)
				if exp_l:
					var left_secret := false
					for sc in game.entities:
						if sc is GE.SecretCover and sc.alpha > 0.5 and sc.contains_point(float(bx - 4), float(by + 4)):
							left_secret = true; break
					if not left_secret:
						draw_rect(Rect2(bx, by, 1, ts), Color("#0a0812"))
						draw_rect(Rect2(bx + 1, by, 1, ts), Color("#6a729e"))
				if exp_r:
					var right_secret := false
					for sc in game.entities:
						if sc is GE.SecretCover and sc.alpha > 0.5 and sc.contains_point(float(bx + ts + 4), float(by + 4)):
							right_secret = true; break
					if not right_secret:
						draw_rect(Rect2(bx + ts - 1, by, 1, ts), Color("#0a0812"))
				if exp_d:
					draw_rect(Rect2(bx, by + ts - 1, ts, 1), Color("#0a0812"))
				elif r == rows - 1 and game.world.is_tile_solid_at(tx, ty + 1):
					# 掩盖下方实心墙顶因静态空洞自动画出的 4px 白色积雪与冰棱，让未打破的暗砖与下墙浑然一体！
					if tex_w2:
						draw_texture_rect_region(tex_w2, Rect2(bx, by + ts, ts, 4), Rect2((tx * ts) % 64, ((ty + 1) * ts) % 64, ts, 4))
						draw_rect(Rect2(bx, by + ts, ts, 4), Color(0.055, 0.059, 0.125, 0.30))
					else:
						draw_rect(Rect2(bx, by + ts, ts, 4), Color("#2b2d47"))
				if exp_u:
					var under_secret := false
					for sc in game.entities:
						if sc is GE.SecretCover and sc.contains_point(float(bx + 4), float(by - 4)):
							under_secret = true
							break
					if not under_secret:
						draw_rect(Rect2(bx, by + 2, ts, 1), Color("#5fcde4"))
						draw_rect(Rect2(bx, by, ts, 2), Color.WHITE)
				# 细微自然的深色岩石裂纹 + 1px 浅石碴边缘（不规则分布，避免大块暗墙出现整齐网格重复感！）
				var v := (r * 7 + c * 11 + tx * 3 + ty * 5) % 5
				var crack_dark := Color("#0a0812")
				var crack_chip := Color("#545f85")
				if v == 0:
					draw_rect(Rect2(bx + 2, by + 2, 2, 1), crack_dark)
					draw_rect(Rect2(bx + 3, by + 3, 1, 2), crack_dark)
					draw_rect(Rect2(bx + 4, by + 5, 2, 1), crack_dark)
					draw_rect(Rect2(bx + 4, by + 3, 1, 1), crack_chip)
				elif v == 1:
					draw_rect(Rect2(bx + 5, by + 1, 1, 2), crack_dark)
					draw_rect(Rect2(bx + 3, by + 3, 2, 1), crack_dark)
					draw_rect(Rect2(bx + 2, by + 4, 1, 2), crack_dark)
					draw_rect(Rect2(bx + 4, by + 4, 1, 1), crack_chip)
				elif v == 2:
					draw_rect(Rect2(bx + 1, by + 4, 2, 1), crack_dark)
					draw_rect(Rect2(bx + 3, by + 3, 2, 1), crack_dark)
					draw_rect(Rect2(bx + 5, by + 4, 1, 2), crack_dark)
					draw_rect(Rect2(bx + 3, by + 2, 1, 1), crack_chip)
	elif e is GE.FallingBlock:
		if not e.collidable:
			return
		# 1:1 原版第一章《遗忘都市》巨石坠落块：厚重废墟石砖 + 横向震裂纹理 + 顶部积雪
		var dx := roundi(e.x + e.shake_x)
		var dy := roundi(e.y + e.shake_y)
		var w: int = e.w; var h: int = e.h
		var cols := maxi(1, roundi(float(w) / ts))
		var rows := maxi(1, roundi(float(h) / ts))
		var tex_w2: Texture2D = art.get_c64("wall_ruined_2")
		var shake_flash: bool = (e.state == "shaking" and int(floor(float(e.timer) * 24.0)) % 2 == 0)
		for r in range(rows):
			for c in range(cols):
				var bx := dx + c * ts
				var by := dy + r * ts
				if tex_w2:
					draw_texture_rect_region(tex_w2, Rect2(bx, by, ts, ts), Rect2(((e.start_x + c * ts) % 64), ((e.start_y + r * ts) % 64), ts, ts))
					draw_rect(Rect2(bx, by, ts, ts), Color(0.08, 0.06, 0.14, 0.34))
				else:
					draw_rect(Rect2(bx, by, ts, ts), Color("#323552"))
		# 厚实暗边轮廓与亮蓝灰石沿
		draw_rect(Rect2(dx, dy, w, 1), Color("#0a0812"))
		draw_rect(Rect2(dx, dy + h - 1, w, 1), Color("#0a0812"))
		draw_rect(Rect2(dx, dy, 1, h), Color("#0a0812"))
		draw_rect(Rect2(dx + w - 1, dy, 1, h), Color("#0a0812"))
		draw_rect(Rect2(dx + 1, dy + 2, 1, h - 3), Color("#6e7ba6"))
		draw_rect(Rect2(dx + w - 2, dy + 2, 1, h - 3), Color("#1b1d33"))
		draw_rect(Rect2(dx + 1, dy + h - 2, w - 2, 1), Color("#1b1d33"))
		# 标志性不规则自然岩石断层裂纹（辨识巨石可坠落！）
		var cr_c := Color("#fff0c2") if shake_flash else Color("#0b0812")
		var cr_hi := Color("#8a9bc4")
		for r in range(rows):
			var cy := dy + r * ts + 4
			var seg1 := maxi(3, int((w - 6) * 0.42))
			var seg2 := maxi(3, (w - 6) - seg1)
			var step_y := 1 if (r % 2 == 0) else -1
			draw_rect(Rect2(dx + 3, cy, seg1, 1), cr_c)
			draw_rect(Rect2(dx + 3 + seg1 - 1, cy + step_y, seg2 + 1, 1), cr_c)
			draw_rect(Rect2(dx + 4, cy + 1, maxi(2, seg1 - 2), 1), cr_hi)
			draw_rect(Rect2(dx + 3 + seg1 + 1, cy + step_y + 1, maxi(2, seg2 - 2), 1), cr_hi)
		# 顶部积雪帽（与其他第一章岩块视觉无缝统一！）
		draw_rect(Rect2(dx + 1, dy + 2, w - 2, 1), Color("#5fcde4"))
		draw_rect(Rect2(dx + 1, dy, w - 2, 2), Color.WHITE)
		for px in range(dx + 2, dx + w - 2, 5):
			draw_rect(Rect2(px, dy + 2, 2, 1), Color.WHITE)
	elif e is GE.ZipMover:
		# 1:1 重制原版第一章《遗忘都市》工业红绿灯滑块：厚重 9-Slice 铆钉钢壳 + 腔室旋转机械齿轮 + 装甲红绿灯灯罩！
		var dx := roundi(e.x + e.shake_x)
		var dy := roundi(e.y + e.shake_y)
		var w: int = e.w; var h: int = e.h
		var has_top_spike: bool = e.spikes.has("top")
		# 1. 外黑描边 + 2px 立体倒角重工业钢框（左上受光亮钢，右下背光暗钢）
		draw_rect(Rect2(dx, dy, w, h), Color("#090710"))
		draw_rect(Rect2(dx + 1, dy + 1, w - 2, h - 2), Color("#3c4661"))
		draw_rect(Rect2(dx + 1, dy + 1, w - 2, 1), Color("#8094b8"))
		draw_rect(Rect2(dx + 1, dy + 1, 1, h - 2), Color("#6e80a3"))
		draw_rect(Rect2(dx + 1, dy + h - 2, w - 2, 1), Color("#252a40"))
		draw_rect(Rect2(dx + w - 2, dy + 1, 1, h - 2), Color("#2a304a"))
		draw_rect(Rect2(dx + 2, dy + 2, w - 4, h - 4), Color("#4c5a78"))
		draw_rect(Rect2(dx + 2, dy + h - 3, w - 4, 1), Color("#2f3752"))
		draw_rect(Rect2(dx + w - 3, dy + 2, 1, h - 4), Color("#333c59"))
		# 2. 内部深邃机械腔室 + 顶部暗影 + 钢铁加强筋
		draw_rect(Rect2(dx + 3, dy + 3, w - 6, h - 6), Color("#11101d"))
		draw_rect(Rect2(dx + 3, dy + 3, w - 6, 1), Color("#07060d"))
		draw_rect(Rect2(dx + 3, dy + 3, 1, h - 6), Color("#07060d"))
		if w >= 20:
			draw_rect(Rect2(dx + 5, dy + 4, 1, h - 8), Color("#1c2036"))
			draw_rect(Rect2(dx + w - 6, dy + 4, 1, h - 8), Color("#1c2036"))
		# 3. 腔室居中旋转机械齿轮 (9x9 暖铜铁齿轮，随滑行精确咬合转动！)
		var ic_idx: int = posmod(int(floor(float(e.percent) * 18.0)), art.zip_inner_cog_frames.size())
		var ic_x := dx + int((w - 9) / 2)
		var ic_y := dy + int((h - 9) / 2) + 1
		draw_texture(art.zip_inner_cog_frames[ic_idx], Vector2(ic_x, ic_y))
		# 4. 四角 4x4 铆钉加固铁护角 + 模块拼接缝
		for corner in [[0, 0], [w - 5, 0], [0, h - 5], [w - 5, h - 5]]:
			var cx: int = dx + int(corner[0])
			var cy: int = dy + int(corner[1])
			var is_l := (int(corner[0]) == 0)
			var is_t := (int(corner[1]) == 0)
			draw_rect(Rect2(cx + 1, cy + 1, 3, 3), Color("#546485") if is_t else Color("#3b4561"))
			draw_rect(Rect2(cx + (1 if is_l else 3), cy + (1 if is_t else 3), 1, 1), Color("#a8bde0") if (is_l or is_t) else Color("#24293d"))
			draw_rect(Rect2(cx + 2, cy + 2, 1, 1), Color("#121424"))
		# 每 8px 钢框接缝刻痕
		for seg_x in range(dx + 8, dx + w - 4, 8):
			draw_rect(Rect2(seg_x, dy + h - 3, 1, 2), Color("#1e2236"))
			draw_rect(Rect2(seg_x + 1, dy + h - 3, 1, 1), Color("#6f82a3"))
		# 5. 顶部装甲红绿灯灯罩（多阶发光层次 + 高光玻璃条；顶面带刺时自动下移 1px 绝不与刺底打架！）
		var is_g: bool = e.state == "going" or e.state == "windup"
		var is_y: bool = e.state == "wait" or e.state == "returning"
		var lx := dx + int(w / 2) - 6
		var ly := dy + (1 if has_top_spike else 0)
		draw_rect(Rect2(lx, ly, 12, 5), Color("#090710"))
		draw_rect(Rect2(lx + 1, ly, 10, 1), Color("#7e92b5"))
		var led_main := Color("#3bff91") if is_g else (Color("#ffd93d") if is_y else Color("#ff2e55"))
		var led_deep := Color("#139e52") if is_g else (Color("#bd7511") if is_y else Color("#a81332"))
		var led_hi := Color("#e0ffed") if is_g else (Color("#fff9d4") if is_y else Color("#ffc4d0"))
		draw_rect(Rect2(lx + 1, ly + 1, 10, 3), led_deep)
		draw_rect(Rect2(lx + 2, ly + 1, 8, 2), led_main)
		draw_rect(Rect2(lx + 2, ly + 1, 4, 1), led_hi)
		# 灯罩下方 1px 微弱溢色反光
		draw_rect(Rect2(lx + 2, ly + 5, 8, 1), Color(led_main.r, led_main.g, led_main.b, 0.25))
		# 6. 附着尖刺（紧贴黑边零错位！）
		for side in e.spikes:
			var rx: float = float(e.x) + float(e.shake_x)
			var ry: float = float(e.y) + float(e.shake_y)
			if side == "top": _draw_spike_strip(rx, ry - 5.0, float(w) / ts, "up", is_summit)
			elif side == "bottom": _draw_spike_strip(rx, ry + float(h), float(w) / ts, "down", is_summit)
			elif side == "left": _draw_spike_strip(rx - 5.0, ry, float(h) / ts, "left", is_summit)
			elif side == "right": _draw_spike_strip(rx + float(w), ry, float(h) / ts, "right", is_summit)
	elif e is GE.CassetteBlock:
		if not e.collidable:
			return
		# 1:1 原版《蔚蓝》实体化蓝粉节拍砖块：电光蓝/霓虹粉 3D 凸台 + 内部芯片电路纹 + 四角铆钉 + 临换拍闪烁提示！
		var dx: int = e.x
		var dy: int = e.y + roundi(e.pulse_y)
		var w: int = e.w
		var h: int = e.h
		var is_blue: bool = (e.color_index == 0)
		var warn_hi: bool = e.warn_blink and (int(floor(time * 24.0)) % 2 == 0)
		var flash_hi: bool = e.flash_timer > 0.0
		var main_c := Color("#2f8ef0") if is_blue else Color("#e62e84")
		var hi_c := Color("#96ebff") if is_blue else Color("#ffa6d8")
		var deep_c := Color("#163e85") if is_blue else Color("#7d1249")
		var inner_c := Color("#1e62bd") if is_blue else Color("#b81c67")
		if flash_hi:
			main_c = main_c.lerp(Color.WHITE, 0.55)
			hi_c = Color.WHITE
		elif warn_hi:
			main_c = main_c.lerp(Color.WHITE, 0.30)
			hi_c = Color.WHITE
		# 2px 标志性原版立体底沿阴影（仿佛嵌在背景中的磁带砖凸台）
		draw_rect(Rect2(dx, dy + h, w, 2), Color("#090712"))
		draw_rect(Rect2(dx + 1, dy + h, w - 2, 1), deep_c)
		# 外黑描边 + 主体色块 + 立体受光倒角
		draw_rect(Rect2(dx, dy, w, h), Color("#090712"))
		draw_rect(Rect2(dx + 1, dy + 1, w - 2, h - 2), main_c)
		draw_rect(Rect2(dx + 1, dy + 1, w - 2, 1), hi_c)
		draw_rect(Rect2(dx + 1, dy + 1, 1, h - 2), hi_c.lerp(main_c, 0.35))
		draw_rect(Rect2(dx + 1, dy + h - 2, w - 2, 1), deep_c)
		draw_rect(Rect2(dx + w - 2, dy + 1, 1, h - 2), deep_c)
		# 内部磁带方块凹槽与节奏指示条
		if w >= 12 and h >= 10:
			draw_rect(Rect2(dx + 3, dy + 3, w - 6, h - 6), inner_c)
			draw_rect(Rect2(dx + 3, dy + 3, w - 6, 1), deep_c)
			draw_rect(Rect2(dx + 4, dy + h - 4, w - 8, 1), Color(hi_c.r, hi_c.g, hi_c.b, 0.45))
			# 居中 4 格节拍心跳小灯条（随当前节拍顺次点亮，静音也能直观卡点！）
			var pip_w := 2
			var pip_gap := 1
			var total_pw := 4 * pip_w + 3 * pip_gap
			if w >= total_pw + 8:
				var px0 := dx + int((w - total_pw) / 2)
				var py0 := dy + int(h / 2) - 1
				for pi in range(4):
					var lit: bool = (pi <= game.cassette_sub_beat)
					var pc := Color.WHITE if (lit and (pi == game.cassette_sub_beat)) else (hi_c if lit else Color(deep_c.r, deep_c.g, deep_c.b, 0.8))
					draw_rect(Rect2(px0 + pi * (pip_w + pip_gap), py0, pip_w, 2), pc)
		# 四角亮白铆钉
		for cpt in [[dx + 2, dy + 2], [dx + w - 3, dy + 2], [dx + 2, dy + h - 3], [dx + w - 3, dy + h - 3]]:
			draw_rect(Rect2(cpt[0], cpt[1], 1, 1), Color.WHITE if flash_hi else hi_c)
	elif e is GE.Cassette:
		if e.collected:
			return
		var x := roundi(e.x); var y := roundi(e.y)
		var ghost: bool = game.is_cassette_saved(e.id)
		var alpha: float = 0.55 if ghost else 1.0
		var pulse := 0.5 + 0.5 * sin(e.phase * 1.6)
		var aura_col := Color("#2cb6ff").lerp(Color("#ff4fd8"), pulse)
		# 霓虹双色呼吸光环
		draw_rect(Rect2(x - 8, y - 6, 16, 12), Color(aura_col.r, aura_col.g, aura_col.b, 0.22 * alpha))
		# 14x10 原版风蓝粉磁带外壳
		draw_rect(Rect2(x - 7, y - 5, 14, 10), Color(0.047, 0.035, 0.078, alpha))
		draw_rect(Rect2(x - 6, y - 4, 12, 4), Color(0.173, 0.714, 1.0, alpha))   # 天青上壳
		draw_rect(Rect2(x - 6, y - 4, 12, 1), Color(0.68, 0.94, 1.0, alpha))    # 顶部高光
		draw_rect(Rect2(x - 6, y, 12, 4), Color(1.0, 0.310, 0.847, alpha))      # 粉紫下壳
		draw_rect(Rect2(x - 5, y - 3, 10, 2), Color(0.95, 0.97, 1.0, alpha))    # 白色标签贴纸
		# 磁带中窗与双旋转白色带轮
		draw_rect(Rect2(x - 4, y - 1, 8, 3), Color(0.08, 0.06, 0.14, alpha))
		var spin := int(floor(time * 8.0)) % 2
		draw_rect(Rect2(x - 3, y, 2, 2), Color(1.0, 1.0, 1.0, alpha))
		draw_rect(Rect2(x + 1, y, 2, 2), Color(1.0, 1.0, 1.0, alpha))
		draw_rect(Rect2(x - 3 + spin, y, 1, 1), Color(0.173, 0.714, 1.0, alpha))
		draw_rect(Rect2(x + 1 + (1 - spin), y, 1, 1), Color(1.0, 0.310, 0.847, alpha))
		# 底部梯形读写口
		draw_rect(Rect2(x - 4, y + 3, 8, 1), Color(0.16, 0.12, 0.24, alpha))
	elif e is GE.Strawberry:
		if e.state == "collected" or (e.state == "fleeing" and e.y < game.get_cam_y() - 24.0):
			return
		var x := roundi(e.x); var y := roundi(e.y)
		var ghost: bool = game.is_berry_saved(e.id)
		if e.winged and (e.state == "idle" or e.state == "fleeing"):
			var spd := 24.0 if e.state == "fleeing" else 9.0
			var wf := int(floor(time * spd)) % 4
			var wdy: int = [-2, -1, 1, 0][wf]
			draw_rect(Rect2(x - 9, y - 2 + wdy, 6, 5), Color("#0c0914"))
			draw_rect(Rect2(x - 8, y - 1 + wdy, 4, 2), Color.WHITE)
			draw_rect(Rect2(x - 7, y + 1 + wdy, 3, 1), Color.WHITE)
			draw_rect(Rect2(x + 3, y - 2 + wdy, 6, 5), Color("#0c0914"))
			draw_rect(Rect2(x + 4, y - 1 + wdy, 4, 2), Color.WHITE)
			draw_rect(Rect2(x + 4, y + 1 + wdy, 3, 1), Color.WHITE)
		draw_rect(Rect2(x - 3, y - 4, 7, 9), Color("#0c0914"))
		draw_rect(Rect2(x - 4, y - 2, 9, 5), Color("#0c0914"))
		draw_rect(Rect2(x - 2, y + 4, 5, 2), Color("#0c0914"))
		draw_rect(Rect2(x - 1, y - 5, 3, 2), Color("#0c0914"))
		var body := Color("#3594e3") if ghost else Color("#f22443")
		draw_rect(Rect2(x - 3, y - 2, 7, 4), body)
		draw_rect(Rect2(x - 2, y + 2, 5, 2), body)
		draw_rect(Rect2(x - 1, y + 4, 3, 1), body)
		var dark := Color("#1d5499") if ghost else Color("#ab1130")
		draw_rect(Rect2(x + 2, y - 1, 2, 3), dark)
		draw_rect(Rect2(x + 1, y + 2, 2, 2), dark)
		draw_rect(Rect2(x - 2, y - 1, 2, 2), Color("#b8f0ff") if ghost else Color("#ff9eb0"))
		for spt in [[-2,-1],[1,0],[-1,2],[1,2]]:
			draw_rect(Rect2(x + spt[0], y + spt[1], 1, 1), Color.WHITE)
		draw_rect(Rect2(x - 2, y - 4, 5, 2), Color("#4ce0e0") if ghost else Color("#43d96b"))
		draw_rect(Rect2(x, y - 5, 1, 2), Color("#b5ffff") if ghost else Color("#a8ffb8"))
	elif e is GE.BlueBird:
		if e.state == "gone":
			return
		var bx := roundf(e.x)
		var by := roundf(e.y + float(e.hop_offset))
		var sf := float(e.facing)
		if e.state == "flying":
			var wf := int(floor(e.wing_timer * 22.0)) % 3
			draw_rect(Rect2(bx - 4, by - 3, 8, 5), Color("#0c0914"))
			if wf == 0: draw_rect(Rect2(bx - 3, by - 6, 4, 4), Color("#0c0914"))
			elif wf == 2: draw_rect(Rect2(bx - 3, by + 1, 4, 4), Color("#0c0914"))
			draw_rect(Rect2(bx - 3, by - 2, 6, 3), Color("#2fa8ff"))
			draw_rect(Rect2(bx - 2, by - 2, 4, 1), Color("#99ecff"))
			if wf == 0: draw_rect(Rect2(bx - 2, by - 5, 2, 3), Color("#6fd1ff"))
			elif wf == 2: draw_rect(Rect2(bx - 2, by + 1, 2, 3), Color("#1b6fc2"))
			draw_rect(Rect2(bx + (3 if sf > 0 else -5), by - 1, 2, 1), Color("#ffcf4d"))
		else:
			var py := 1 if e.peck else 0
			draw_rect(Rect2(bx - 3, by - 3 + py, 7, 5), Color("#0c0914"))
			draw_rect(Rect2(bx - 2, by - 2 + py, 5, 3), Color("#2fa8ff"))
			draw_rect(Rect2(bx - 1, by - 2 + py, 3, 1), Color("#99ecff"))
			draw_rect(Rect2(bx + (3 if sf > 0 else -4), by - 1 + py, 2, 1), Color("#ffcf4d"))
			draw_rect(Rect2(bx + (1 if sf > 0 else -1), by - 2 + py, 1, 1), Color("#0c0914"))
			draw_rect(Rect2(bx - 1, by + 1, 1, 1), Color("#ffcf4d"))
			draw_rect(Rect2(bx + 1, by + 1, 1, 1), Color("#ffcf4d"))
	elif e is GE.DreamBlock:
		# 1:1 原版第 2 章《旧址》太空果冻 DreamBlock：纯黑星空内腔 + 闪烁彩色星点 + 1px 锐利白边！
		var dx: int = e.x; var dy: int = e.y; var w: int = e.w; var h: int = e.h
		var wob := roundi(sin(time * 38.0) * 1.2) if e.wobble_timer > 0.0 else 0
		draw_rect(Rect2(dx, dy, w, h), Color("#06040d"))
		var cam_x: float = game.get_cam_x()
		var cam_y: float = game.get_cam_y()
		for st in e.stars:
			var layer_i: int = int(st["layer"])
			var mult := 0.15 if layer_i == 0 else (0.28 if layer_i == 1 else 0.42)
			var sx := dx + 2 + posmod(roundi(float(st["x"]) - cam_x * mult), maxi(1, w - 4))
			var sy := dy + 2 + posmod(roundi(float(st["y"]) - cam_y * mult), maxi(1, h - 4))
			var col: Color = st["color"]
			var tw := sin(time * 3.5 + float(st["phase"]))
			if layer_i == 2 and tw > 0.25:
				draw_rect(Rect2(sx - 1, sy, 3, 1), col)
				draw_rect(Rect2(sx, sy - 1, 1, 3), col)
				draw_rect(Rect2(sx, sy, 1, 1), Color.WHITE)
			elif tw > -0.4:
				draw_rect(Rect2(sx, sy, 1, 1), col)
		# 锐利 1px 白边框（受冲刺穿行时轻微波动）
		draw_rect(Rect2(dx, dy + wob, w, 1), Color.WHITE)
		draw_rect(Rect2(dx, dy + h - 1 - wob, w, 1), Color.WHITE)
		draw_rect(Rect2(dx + wob, dy, 1, h), Color.WHITE)
		draw_rect(Rect2(dx + w - 1 - wob, dy, 1, h), Color.WHITE)
	elif e is GE.Booster:
		var bx := roundi(e.cx)
		var by := roundi(e.cy + sin(e.phase) * 1.2)
		if e.respawn_timer > 0.0:
			var dc := Color(1.0, 0.45, 0.55, 0.5) if e.is_red else Color(0.45, 1.0, 0.72, 0.5)
			for i in range(8):
				var a := (TAU * i) / 8.0
				draw_rect(Rect2(bx + roundi(cos(a) * 6.0), by + roundi(sin(a) * 6.0), 1, 1), dc)
			return
		var out_c := Color("#1c0711") if e.is_red else Color("#071c16")
		var main_c := Color("#e62e4d") if e.is_red else Color("#24bf7e")
		var hi_c := Color("#ff99ad") if e.is_red else Color("#a6ffd6")
		var core_c := Color("#540d21") if e.is_red else Color("#0d4736")
		_draw_pixel_circle(bx, by, 7.0, out_c)
		_draw_pixel_circle(bx, by, 6.0, main_c)
		_draw_pixel_circle(bx, by, 4.0, core_c)
		draw_rect(Rect2(bx - 3, by - 4, 3, 1), hi_c)
		draw_rect(Rect2(bx - 4, by - 3, 1, 2), hi_c)
		# 旋转四向能量小箭头（绿球/红球辨识度拉满！）
		var spin := time * (4.5 if e.is_red else 2.8)
		for i in range(4):
			var a := spin + float(i) * (PI * 0.5)
			draw_rect(Rect2(bx + roundi(cos(a) * 8.0), by + roundi(sin(a) * 8.0), 1, 1), hi_c)
	elif e is GE.TouchSwitch:
		var sx := roundi(e.cx)
		var sy := roundi(e.cy + sin(e.phase * 0.6) * 1.0)
		var ring_c := Color("#5cffbf") if e.activated else Color("#ffd15c")
		var core_c := Color.WHITE if e.flash_timer > 0.0 else (Color("#a8ffe0") if e.activated else Color("#ff8a47"))
		# 外圈机械石环
		_draw_pixel_circle(sx, sy, 6.0, Color("#0c0914"))
		_draw_pixel_circle(sx, sy, 5.0, Color("#3a4563"))
		_draw_pixel_circle(sx, sy, 4.0, Color("#121526"))
		# 旋转菱形晶体核心
		draw_rect(Rect2(sx, sy - 3, 1, 7), ring_c)
		draw_rect(Rect2(sx - 1, sy - 2, 3, 5), ring_c)
		draw_rect(Rect2(sx - 2, sy - 1, 5, 3), ring_c)
		draw_rect(Rect2(sx - 3, sy, 7, 1), ring_c)
		draw_rect(Rect2(sx - 1, sy - 1, 3, 3), core_c)
		draw_rect(Rect2(sx, sy, 1, 1), Color.WHITE)
	elif e is GE.SwitchGate:
		var gx := roundi(e.x + e.shake_x)
		var gy := roundi(e.y + e.shake_y)
		var gw: int = e.w; var gh: int = e.h
		draw_rect(Rect2(gx, gy, gw, gh), Color("#0c0914"))
		draw_rect(Rect2(gx + 1, gy + 1, gw - 2, gh - 2), Color("#4c597a"))
		draw_rect(Rect2(gx + 2, gy + 2, gw - 4, gh - 4), Color("#252a40"))
		draw_rect(Rect2(gx + 3, gy + 3, gw - 6, gh - 6), Color("#171929"))
		# 四角铆钉 + 中心联动符文锁
		for pt in [[2,2],[gw-3,2],[2,gh-3],[gw-3,gh-3]]:
			draw_rect(Rect2(gx + pt[0], gy + pt[1], 1, 1), Color("#8fa4cc"))
		var icx := gx + int(gw / 2); var icy := gy + int(gh / 2)
		var rcol := Color("#5cffbf") if e.state != "idle" else Color("#ff8f5c")
		draw_rect(Rect2(icx - 2, icy - 2, 5, 5), Color("#0c0914"))
		draw_rect(Rect2(icx - 1, icy - 1, 3, 3), rcol)
		draw_rect(Rect2(icx, icy, 1, 1), Color.WHITE)

func _draw_player(p, time: float) -> void:
	var hair_col: Dictionary = p.get_hair_colors()
	var tired_flash: bool = (not bool(game.phys["infinite_stamina"]) and p.stamina < float(game.phys["climb_tired_threshold"]) and int(floor(time * 16.0)) % 2 == 0)
	var jx := float(roundi(randf_range(-1.5, 1.5))) if (p.state == "dead" and p.death_hit_timer > 0.0) else 0.0
	var jy := float(roundi(randf_range(-1.5, 1.5))) if (p.state == "dead" and p.death_hit_timer > 0.0) else 0.0

	# 1. 6 节黑边原版动态长发
	var pulse := 0.35 if p.flash_timer > 0.0 else 0.0
	var radii: Array[float] = [2.65 + pulse, 2.35 + pulse * 0.8, 2.0, 1.65, 1.3, 0.9]
	var h_main: Color = Color("#ff4a5a") if tired_flash else hair_col["main"]
	var h_hi: Color = Color("#ffc7cc") if tired_flash else hair_col["light"]
	for i in range(p.hair.size() - 1, -1, -1):
		_draw_pixel_circle(p.hair[i].x + jx, p.hair[i].y + jy, radii[i] + 0.95, Color("#0c0914"))
	for i in range(p.hair.size() - 1, -1, -1):
		_draw_pixel_circle(p.hair[i].x + jx, p.hair[i].y + jy, radii[i], h_main)
		if i <= 2:
			draw_rect(Rect2(roundi(p.hair[i].x + jx - 1.0), roundi(p.hair[i].y + jy - maxf(1.0, radii[i] - 1.0)), 2, 1), h_hi)

	# 2. 原版实机像素 Madeline 动作帧 + 挤压拉伸
	var running: bool = p.on_ground and absf(p.vx) > 15.0 and not p.ducking
	var is_dead_hit: bool = (p.state == "dead")
	var frame: ImageTexture = art.player_frames["idle0"]
	var bang_y := -12
	var bang_x := -3
	if is_dead_hit:
		frame = art.player_frames["dead_hit"]; bang_y = -13; bang_x = -4
	elif p.ducking:
		frame = art.player_frames["duck"]; bang_y = -9
	elif p.state == "dash":
		frame = art.player_frames["dash"]; bang_y = -12; bang_x = -2
	elif p.state == "climb":
		var cf: bool = absf(p.vy) > 5.0 and int(floor(p.anim_timer * 10.0)) % 2 == 1
		frame = art.player_frames["climb1"] if cf else art.player_frames["climb0"]
	elif not p.on_ground and p.wall_slide_dir != 0:
		frame = art.player_frames["wallslide"]; bang_y = -13
	elif not p.on_ground:
		frame = art.player_frames["jump"] if p.vy < 0.0 else art.player_frames["fall"]; bang_y = -13
	elif running:
		var rf := int(floor(p.anim_timer * 16.0)) % 8
		frame = art.run_frames[rf]; bang_y = RUN_BANG_Y[rf]; bang_x = -2
	elif p.teetering:
		var tf := int(floor(p.anim_timer * 7.0)) % 2
		frame = art.player_frames["teeter0"] if tf == 0 else art.player_frames["teeter1"]
		bang_y = -13 if tf == 0 else -12; bang_x = -2 if tf == 0 else -3
	elif p.looking_up:
		frame = art.player_frames["lookup"]; bang_y = -13; bang_x = -4
	elif p.land_timer > 0.0:
		frame = art.player_frames["land"]; bang_y = -11
	else:
		var bc := fmod(p.anim_timer, 4.4)
		var b := sin(p.anim_timer * 3.6) > 0.35
		frame = art.player_frames["idle_blink"] if bc > 4.28 else (art.player_frames["idle1"] if b else art.player_frames["idle0"])
		bang_y = -11 if b else -12

	var foot := Vector2(roundf(float(p.x) + p.w * 0.5 + jx), roundf(float(p.y + p.h) + jy))
	var prev_xform := Transform2D(0.0, Vector2(roundf(game.shake_offset_x) - game.get_cam_x(), roundf(game.shake_offset_y) - game.get_cam_y()))
	draw_set_transform(prev_xform.origin + foot, 0.0, Vector2(float(p.facing) * p.scale_x, p.scale_y))
	draw_texture(frame, Vector2(-6, -14))

	var b_main: Color = Color.WHITE if (is_dead_hit and int(floor(time * 40.0)) % 2 == 0) else h_main
	draw_rect(Rect2(bang_x - 1, bang_y - 1, 8, 3), Color("#0c0914"))
	draw_rect(Rect2(bang_x - 1, bang_y + 1, 2, 2), Color("#0c0914"))
	draw_rect(Rect2(bang_x, bang_y, 6, 2), b_main)
	draw_rect(Rect2(bang_x, bang_y + 1, 1, 2), b_main)
	draw_rect(Rect2(bang_x + 1, bang_y, 4, 1), h_hi)
	if tired_flash:
		draw_rect(Rect2(-3, -8, 6, 5), Color(1.0, 0.25, 0.33, 0.45))

	draw_set_transform(prev_xform.origin, 0.0, Vector2.ONE)

	# 气泡包裹特效（置于世界坐标系下绘制，精准套在 Madeline 身上！）
	if (p.state == "boost" and p.active_booster != null) or p.state == "red_dash":
		var is_r: bool = (p.state == "red_dash") or p.boost_is_red
		var bc := Color(1.0, 0.32, 0.46, 0.45) if is_r else Color(0.28, 0.95, 0.65, 0.45)
		var rim := Color("#ffccd8") if is_r else Color("#c2ffe0")
		var pcx: float = float(p.x) + float(p.w) * 0.5 + jx
		var pcy: float = float(p.y) + float(p.h) * 0.5 + jy
		_draw_pixel_circle(pcx, pcy, 8.2, bc)
		draw_arc(Vector2(roundf(pcx), roundf(pcy)), 8.2, 0.0, TAU, 16, rim, 1.0)

func _to_celeste_death_color(base_col: Color) -> Color:
	if base_col.b > base_col.r and base_col.b > 0.7:
		return Color("#44b7ff") # 原版 0 冲刺冰蓝发色
	if base_col.r > 0.85 and base_col.b > 0.65 and base_col.g < 0.6:
		return Color("#ff6def") # 原版 2 冲刺亮粉发色
	return Color("#d93848")     # 原版 1 冲刺鲜明蔚蓝赤红发色

func _draw_death_orbs() -> void:
	if game.death_orbs.is_empty():
		return
	# 1:1 复刻原版 2018《蔚蓝》DeathEffect.Draw(position, hairColor, ease)：
	# 严格在 320x180 像素网格内绘制 8 颗锐利实心像素圆球（particles/blob 质感），
	# 随 ease 以 10 拍高频在纯白 (#FFFFFF) 与实心发色之间交替频闪，无黑边、无靶环、无模糊霓虹雾！
	for o in game.death_orbs:
		var prog := clampf(float(o["t"]) / float(o["dur"]), 0.0, 1.0)
		var is_exp: bool = (o["mode"] == "explode")
		# 原版：死亡 ease 0.0 -> 1.0，复活 StIntroRespawn 严格反向 ease 1.0 -> 0.0！
		var ease_val: float = prog if is_exp else (1.0 - prog)
		var is_white: bool = (int(floor(ease_val * 10.0)) % 2 == 0)
		var col: Color = Color.WHITE if is_white else _to_celeste_death_color(o["color"])

		var eased_dist := (1.0 - pow(1.0 - ease_val, 3.0)) * float(o["max_dist"])
		var ang := float(o["ang"]) + ease_val * 1.25
		var px := float(o["cx"]) + cos(ang) * eased_dist
		var py := float(o["cy"]) + sin(ang) * eased_dist

		# 原版颗粒缩放曲线：初瞬 6px 重叠成 8 瓣实心像素花 -> 中段约 4~5px -> 尾段迅速收小至 0
		var radius: float
		if ease_val < 0.72:
			radius = lerpf(6.0, 4.0, ease_val / 0.72)
		else:
			radius = lerpf(4.0, 0.0, (ease_val - 0.72) / 0.28)
		if radius >= 0.6:
			_draw_pixel_circle(px, py, radius, col)

func _draw_pixel_particles() -> void:
	var star_tex: Texture2D = art.get_c64("star")
	for pt in game.particles:
		var alpha := clampf(float(pt["life"]) / float(pt["max_life"]), 0.0, 1.0)
		var age := 1.0 - alpha
		var col: Color = pt["color"]
		col.a = alpha
		if pt["kind"] == "dust":
			var fi := mini(4, floori(age * 5.0))
			var dt_tex: Texture2D = art.get_c64("dust" + str(fi))
			if dt_tex:
				var sz := maxf(3.0, roundf(float(pt["size"])))
				draw_texture_rect(dt_tex, Rect2(roundf(pt["x"] - sz * 0.5), roundf(pt["y"] - sz * 0.5), sz, sz), false, Color(1, 1, 1, alpha))
				continue
		elif pt["kind"] == "star" and star_tex:
			var sz := maxf(3.0, roundf(float(pt["size"]) * (0.5 + 0.5 * alpha)))
			draw_texture_rect(star_tex, Rect2(roundf(pt["x"] - sz * 0.5), roundf(pt["y"] - sz * 0.5), sz, sz), false, col)
			continue
		var s := maxf(1.0, roundf(float(pt["size"]) * (0.45 + 0.55 * alpha)))
		draw_rect(Rect2(roundf(pt["x"] - s * 0.5), roundf(pt["y"] - s * 0.5), s, s), col)

func _draw_wind_streaks(time: float, wind_x: float, theme: String) -> void:
	if absf(wind_x) < 24.0 and theme != "summit":
		return
	var count := 10 if absf(wind_x) > 40.0 else 5
	var col := Color(1.0, 0.94, 0.97, 0.35) if theme == "summit" else Color(0.86, 0.94, 1.0, 0.28)
	var span := float(C.VIEW_W + 44)
	for i in range(count):
		var x := fposmod(time * wind_x * 4.5 + float(i * 79), span) - 22.0
		var y := float((i * 21 + 14) % (C.VIEW_H - 10))
		draw_rect(Rect2(roundf(x), y, float(8 + (i % 3) * 5), 1), col)
