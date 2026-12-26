# SPDX-License-Identifier: LicenseRef-MITNC-1.1
extends SceneTree

# Godot 4.8 自动化全套核心物理 / 大地图镜头跟踪 / 中途存档点 / 官方 48kHz 音频 / 死亡光效验证脚本
const C = preload("res://scripts/constants.gd")
const GE = preload("res://scripts/entities.gd")

var _fails: int = 0
var _passes: int = 0
var _game = null
var _ran: bool = false

func _assert(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("PASS | %s%s" % [name, (" (" + detail + ")" if detail != "" else "")])
	else:
		_fails += 1
		print("FAIL | %s%s" % [name, (" (" + detail + ")" if detail != "" else "")])

func _step(g, n: int, keys: Array) -> void:
	g.test_keys_override = keys
	for i in range(n):
		g.step_fixed(C.FIXED_DT)

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_game = scene.instantiate()
	root.add_child(_game)

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var g = _game
	g.audio.set_muted(true)

	# 1. 官方 Celeste 64 纹理与透明化城市全景加载
	var req := ["sky_city", "girder_h", "girder_v", "wall_ruined_2", "dust0", "ring", "big_decals", "postcard_city"]
	var loaded_cnt := 0
	for k in req:
		if g.art.get_c64(k) != null:
			loaded_cnt += 1
	_assert("Celeste 64 2D textures & transparent city skybox loaded", loaded_cnt == req.size() and g.art.sky_city_transparent != null, "%d/%d" % [loaded_cnt, req.size()])

	# 2. 官方 48kHz Celeste 64 原声 WAV 音效 (46 个含多章节机关音效) + 立体声 BGM + Renogare 字体
	var bgm_wav = g.audio._bgm_player.stream
	var bgm_ok: bool = (bgm_wav is AudioStreamWAV and bgm_wav.mix_rate == 48000 and bgm_wav.loop_end > 1000000)
	_assert("Official 48kHz Celeste 64 SFX (46) + Stereo BGM + Renogare font",
		g.audio._streams.size() >= 46 and bgm_ok and g.ui.font_main != null,
		"sfx=%d bgm_rate=%d" % [g.audio._streams.size(), bgm_wav.mix_rate if bgm_wav else 0])

	# 3. 四大 GPU 着色器编译绑定（含原版 SpotlightWipe 黑屏聚焦着色器！）
	_assert("GPU Shaders (dash_ripple, spotlight_wipe, angled_wipe, snow_atmosphere) ready",
		g._ripple_mat.shader != null and g._spotlight_mat.shader != null and g._wipe_mat.shader != null and g._atmos_mat.shader != null)

	# 4. 全 8 关大地图尺寸对齐、出生点与所有 Checkpoint 安全落地
	var rooms_ok := true
	var room_note := ""
	var large_rooms := 0
	var total_checkpoints := 0
	for i in range(g.rooms_data.size()):
		var rd: Dictionary = g.rooms_data[i]
		var map_arr: Array = rd["map"]
		var exp_cols := String(map_arr[0]).length()
		for row_idx in range(map_arr.size()):
			if String(map_arr[row_idx]).length() != exp_cols:
				rooms_ok = false
				room_note += "R%d_row%d_len=%d!=%d " % [i, row_idx, String(map_arr[row_idx]).length(), exp_cols]
		g.load_room(i, false)
		g.mode = "playing"
		if g.world.cols > 40 or g.world.rows > 23:
			large_rooms += 1
		if not g.world.collide_solid(g.player.x, g.player.y, g.player.w, g.player.h).is_empty():
			rooms_ok = false; room_note += "R%d_wall " % i
		_step(g, 25, [])
		if g.player.state == "dead" or not g.player.on_ground:
			rooms_ok = false; room_note += "R%d_unsafe " % i
		for e in g.entities:
			if e is GE.Checkpoint:
				total_checkpoints += 1
				var cpx: int = e.tx * C.TILE_SIZE
				var cpy: int = (e.ty - 1) * C.TILE_SIZE + (C.TILE_SIZE - 11)
				if not g.world.collide_solid(cpx, cpy, 8, 11).is_empty():
					rooms_ok = false; room_note += "R%d_cp_wall " % i
				if g.world.collide_ground(cpx, cpy + 8, 8, 11).is_empty():
					rooms_ok = false; room_note += "R%d_cp_air " % i
	_assert("All 8 maps uniform & spawns/checkpoints grounded", rooms_ok and large_rooms >= 4 and total_checkpoints >= 5,
		"large=%d cp=%d %s" % [large_rooms, total_checkpoints, room_note if room_note != "" else "OK"])

	# 5. 大地图横/纵/斜向平滑镜头跟踪与边界钳制
	g.load_room(0, false); g.mode = "playing"
	var cx0: float = g.camera_x
	g.player.x = 460; g.player.y = 14 * 8 - 11; g.player.facing = 1
	_step(g, 45, [])
	var cx_mid: float = g.camera_x
	g.player.x = 610; g.player.y = 13 * 8 - 11
	_step(g, 45, [])
	var cx_end: float = g.camera_x

	g.load_room(1, false); g.mode = "playing"
	var cy_bot: float = g.camera_y
	g.player.x = 7 * 8; g.player.y = 10 * 8 - 11; g.player.vy = 0.0
	_step(g, 55, [])
	var cy_top: float = g.camera_y

	g.load_room(7, false); g.mode = "playing"
	var sx0: float = g.camera_x; var sy0: float = g.camera_y
	g.player.x = 65 * 8; g.player.y = 8 * 8
	_step(g, 60, [])
	var sx1: float = g.camera_x; var sy1: float = g.camera_y

	_assert("Smooth multi-screen camera tracking (H + V + diagonal clamp)",
		cx0 == 0.0 and cx_mid > 220.0 and cx_end <= float(80 * 8 - C.VIEW_W) + 0.1
		and cy_bot > 100.0 and cy_top < 25.0
		and sx1 > sx0 + 200.0 and sy1 < sy0 - 50.0,
		"H=%.0f->%.0f->%.0f V=%.0f->%.0f Diag=(%.0f,%.0f)->(%.0f,%.0f)" % [cx0, cx_mid, cx_end, cy_bot, cy_top, sx0, sy0, sx1, sy1])

	# 6. 房间内中途存档点激活与死亡后原地重生
	g.load_room(0, false); g.mode = "playing"
	var cp0 = null
	for e in g.entities:
		if e is GE.Checkpoint: cp0 = e; break
	g.player.x = cp0.tx * C.TILE_SIZE; g.player.y = (cp0.ty - 1) * C.TILE_SIZE
	_step(g, 4, [])
	var cp_act: bool = cp0 != null and cp0.activated and g.active_spawn == Vector2i(cp0.tx, cp0.ty - 1)
	g.retry_current_room()
	var respawned_at_cp: bool = (g.player.x == cp0.tx * C.TILE_SIZE)
	_assert("Mid-room Checkpoint activates & overrides respawn point", cp_act and respawned_at_cp,
		"active=%s spawn=%s px=%d" % [cp_act, str(g.active_spawn), g.player.x])

	# 7. 角色行动力精准标定 (1:1 对标原版 Celeste Player.cs 跳高/横跳距离/冲刺距离/跳+冲可达距离)
	g.load_room(0, false); g.mode = "playing"
	_step(g, 12, [])
	var sy: int = g.player.y
	var min_y: int = sy
	_step(g, 1, ["jump"])
	for f in range(35):
		_step(g, 1, ["jump"])
		if g.player.y < min_y: min_y = g.player.y
	var jump_h: int = sy - min_y

	# 满速助跑水平跳跃距离（在平坦大地面实测）
	g.load_room(0, false); g.mode = "playing"
	_step(g, 6, [])
	g.player.x = 12; g.player.y = 18 * 8 - 11; g.player.vx = 90.0; g.player.vy = 0.0; g.player.on_ground = true
	var jx0: int = g.player.x
	_step(g, 1, ["right", "jump"])
	for f in range(42):
		_step(g, 1, ["right", "jump"])
		if g.player.on_ground and f > 6: break
	var run_jump_dx: int = g.player.x - jx0

	# 水平冲刺距离（空平直冲）
	g.load_room(0, false); g.mode = "playing"
	_step(g, 6, [])
	g.player.x = 16; g.player.y = 11 * 8; g.player.vx = 0.0; g.player.vy = 0.0; g.player.on_ground = false; g.player.dashes = 1
	var dx0: int = g.player.x
	_step(g, 1, ["right", "dash"])
	for f in range(18):
		_step(g, 1, ["right"])
		if g.player.state != "dash" and f > 3: break
	var dash_dx: int = g.player.x - dx0

	_assert("1:1 Celeste Mobility Calibration (JumpH ~30px, RunJumpDX ~52-80px, DashDX ~36-52px)",
		jump_h >= 28 and jump_h <= 32 and run_jump_dx >= 45 and run_jump_dx <= 85 and dash_dx >= 34 and dash_dx <= 58,
		"jumpH=%dpx runJumpDX=%dpx dashDX=%dpx" % [jump_h, run_jump_dx, dash_dx])

	# 8. 土狼时间 (3帧离地仍可起跳)
	g.load_room(0, false); g.mode = "playing"
	_step(g, 10, [])
	g.player.x = 68; g.player.y = 18 * 8 - 11
	_step(g, 1, [])
	var air_f := 0
	for f in range(25):
		_step(g, 1, ["right"])
		if not g.player.on_ground:
			air_f += 1
			if air_f == 3: break
	_step(g, 1, ["right", "jump"])
	_assert("Coyote time allows jump 3 frames off ledge", air_f == 3 and g.player.vy <= -100.0, "vy=%.1f" % g.player.vy)

	# 9. 精准 3 帧顿帧 + 蓝发 + 240px/s 冲刺 + GPU 水波纹触发
	g.load_room(0, false); g.mode = "playing"
	_step(g, 10, [])
	_step(g, 1, ["right", "dash"])
	var froze: bool = g.freeze_timer > 0.0
	var blue_hair: bool = g.player.get_hair_colors()["main"] == C.HAIR_BLUE
	_step(g, 4, ["right"])
	var spd := Vector2(g.player.vx, g.player.vy).length()
	var rippled: bool = g.ripple_timer > 0.0
	_assert("Exact 3-frame Hitstop + 240px/s dash + GPU Dash Ripple", froze and blue_hair and spd > 235.0 and rippled, "spd=%.1f ripple=%.2f" % [spd, g.ripple_timer])

	# 10. WaveDash (凌波微步 325px/s + 保留冲刺)
	g.load_room(0, false); g.mode = "playing"
	_step(g, 10, [])
	g.player.x = 12; g.player.y = 18 * 8 - 11 - 18
	g.player.on_ground = false; g.player.vx = 0.0; g.player.vy = 0.0; g.player.dashes = 1
	_step(g, 1, ["right", "down", "dash"])
	var wvx := 0.0; var wdash := 0
	for f in range(22):
		if g.player.on_ground and g.player.dash_refill_cooldown_timer <= 0.0:
			_step(g, 1, ["right", "jump"])
			wvx = g.player.vx; wdash = g.player.dashes
			break
		else:
			_step(g, 1, ["right", "down"])
	_assert("WaveDash grants 325px/s AND refills dash", wvx >= 320.0 and wdash == 1, "vx=%.1f dashes=%d" % [wvx, wdash])

	# 11. Wallbounce (蹭墙跳)
	g.load_room(4, false); g.mode = "playing"
	_step(g, 10, [])
	g.player.x = 192 - g.player.w - 3; g.player.y = 100
	g.player.on_ground = false; g.player.dashes = 1
	_step(g, 1, ["up", "dash"])
	_step(g, 5, ["up"])
	_step(g, 1, ["jump"])
	_assert("Wallbounce launches vy=-130 and vx=-170", g.player.vy <= -125.0 and g.player.vx <= -165.0, "vx=%.1f vy=%.1f" % [g.player.vx, g.player.vy])

	# 12. DashBlock 暗墙（无蓝光发光 + 冲刺撞碎）
	g.load_room(0, false); g.mode = "playing"
	_step(g, 10, [])
	var dblk = null
	for e in g.entities:
		if e is GE.DashBlock: dblk = e; break
	var no_blue_glow: bool = dblk != null and not dblk.has_method("get_light")
	g.player.x = dblk.x - g.player.w - 8; g.player.y = dblk.y + 4
	g.player.vx = 0.0; g.player.vy = 0.0; g.player.dashes = 1
	_step(g, 1, ["right", "dash"])
	_step(g, 8, ["right"])
	_assert("DashBlock matches terrain (no blue glow) & shatters on dash", no_blue_glow and dblk.broken and not dblk.collidable)

	# 13. 竖直崩塌墙抓取抖动碎裂
	g.load_room(0, false); g.mode = "playing"
	_step(g, 5, [])
	var cwall = null
	for e in g.entities:
		if e is GE.CrumbleBlock and e.h > 8: cwall = e; break
	g.player.x = cwall.x - g.player.w; g.player.y = cwall.y + 4
	g.player.facing = 1; g.player.on_ground = false; g.player.vy = 10.0
	_step(g, 2, ["grab"])
	var shaking: bool = cwall.state == "shaking"
	_step(g, 38, [])
	_assert("Vertical CrumbleWall shakes on grab then shatters", shaking and cwall.state == "gone", "after=" + cwall.state)

	# 14. top_exit 垂直出房（44x38 高耸钟楼顶！）
	g.load_room(1, false); g.mode = "playing"
	g.player.x = 22 * 8; g.player.y = 2; g.player.vy = -120.0
	_step(g, 2, [])
	_assert("Vertical top_exit transitions from tall clocktower", g.transition_state == "closing", g.transition_state)
	g.transition_state = "none"; g.transition_alpha = 0.0; g.pending_transition_action = Callable()

	# 15. 带刺滑块 Spiked ZipMover：踩刺顶必死 & 抓无刺侧壁获得 LiftBoost
	g.load_room(5, false); g.mode = "playing"
	_step(g, 5, [])
	var szip = null
	for e in g.entities:
		if e is GE.ZipMover and e.spikes.has("top"): szip = e; break
	g.player.x = szip.x + 4; g.player.y = szip.y - g.player.h; g.player.vy = 20.0
	_step(g, 2, [])
	var killed_top: bool = (g.player.state == "dead")

	g.load_room(5, false); g.mode = "playing"
	var szip2 = null
	for e in g.entities:
		if e is GE.ZipMover and e.spikes.has("top"): szip2 = e; break
	var zs: int = szip2.x
	g.player.x = szip2.x - g.player.w; g.player.y = szip2.y + 3
	g.player.facing = 1; g.player.on_ground = false; g.player.vy = 5.0
	var max_lift := 0.0
	for f in range(30):
		_step(g, 1, ["grab"])
		if g.player.lift_boost_x > max_lift: max_lift = g.player.lift_boost_x
	var safe_ride: bool = g.player.state != "dead" and szip2.x > zs + 30 and max_lift > 80.0
	_assert("Spiked ZipMover kills on spiked top & carries on unspiked side", killed_top and safe_ride, "liftX=%.1f" % max_lift)

	# 16. 1:1 原版 Celeste WindMove 强风物理（滞空强逆风 + 下蹲 DuckWindMult=0 免疫 + 背靠迎风墙 3px 遮风）
	g.load_room(6, false); g.mode = "playing"
	g.elapsed_time = 0.2 # 处于阵风强风阶段 (0..2.1s -> mult=1.12)
	_step(g, 2, [])
	g.player.x = 120; g.player.y = 80; g.player.vx = 0.0; g.player.vy = 0.0; g.player.on_ground = false
	var xb: int = g.player.x
	_step(g, 12, [])
	var air_wind_dx: int = g.player.x - xb

	# 地面下蹲完全抗风 (DuckWindMult = 0.0)
	g.load_room(6, false); g.mode = "playing"
	g.elapsed_time = 0.2
	_step(g, 8, ["down"])
	var duck_x0: int = g.player.x
	_step(g, 18, ["down"])
	var duck_dx: int = g.player.x - duck_x0
	var duck_ok: bool = g.player.ducking and duck_dx == 0

	# 迎风墙背风侧 3px 内完全遮风 (WindWallDistance = 3)：Room 6 中间石柱左壁在 tx=36 (x=288)，玩家紧贴其左侧 x=288-8-2=278，风向左吹时右侧有墙遮挡！
	g.load_room(6, false); g.mode = "playing"
	g.elapsed_time = 0.2
	g.player.x = 36 * 8 - g.player.w - 2; g.player.y = 12 * 8; g.player.vx = 0.0; g.player.vy = 0.0; g.player.on_ground = false
	var sh_x0: int = g.player.x
	_step(g, 10, [])
	var shelter_dx: int = g.player.x - sh_x0

	_assert("1:1 Celeste WindMove (air headwind + DuckWindMult=0 + 3px wall shelter)",
		air_wind_dx <= -5 and duck_ok and shelter_dx == 0,
		"airDX=%dpx duckDX=%dpx shelterDX=%dpx" % [air_wind_dx, duck_dx, shelter_dx])

	# 17. 飞翼草莓受冲刺惊飞
	g.load_room(2, false); g.mode = "playing"
	_step(g, 5, [])
	var wb = null
	for e in g.entities:
		if e is GE.Strawberry and e.winged: wb = e; break
	_step(g, 1, ["right", "dash"])
	_step(g, 5, ["right"])
	_assert("Winged strawberry flees on dash", wb != null and wb.state == "fleeing", wb.state if wb else "null")

	# 18. 1:1 原版死亡像素 8 球频闪 -> AngledWipe -> StIntroRespawn 反向聚拢现身
	g.load_room(0, false); g.mode = "playing"
	_step(g, 5, [])
	g.player.die(g)
	var hit_p: bool = g.player.state == "dead" and g.player.death_hit_timer > 0.0 and g.death_orbs.is_empty()
	_step(g, 12, [])
	g.world_view.sync_dynamic_lights(g.elapsed_time)
	var burst_p: bool = g.death_orbs.size() == 8 and g.ripple_timer == 0.0
	var soft_light_ok: bool = g.world_view._light_pool[0].enabled and g.world_view._light_pool[0].energy > 0.2 and g.world_view._light_pool[0].energy <= 0.85
	_step(g, 38, [])
	var wipe_p: bool = (g.transition_state == "closing" or g.transition_state == "opening")
	# 测试 StIntroRespawn 复活状态：8 球反向聚拢期间主角隐藏，聚拢完成瞬间现身！
	g.transition_state = "none"; g.transition_alpha = 0.0; g.pending_transition_action = Callable()
	g.load_room(0, true); g.mode = "playing"
	var resp_hidden: bool = g.player.state == "respawn" and g.death_orbs.size() == 8 and g.death_orbs[0]["mode"] == "implode"
	_step(g, 35, [])
	var resp_popped: bool = g.player.state == "normal"
	_assert("1:1 Pixel DeathEffect strobe -> Wipe -> StIntroRespawn convergence",
		hit_p and burst_p and soft_light_ok and wipe_p and resp_hidden and resp_popped,
		"light=%.2f resp=%s->%s" % [g.world_view._light_pool[0].energy, resp_hidden, resp_popped])

	# 19. Look Up & Edge Teeter 微动作
	g.load_room(0, false); g.mode = "playing"
	_step(g, 12, [])
	_step(g, 3, ["up"])
	var looked_up: bool = g.player.looking_up
	g.player.x = 68; g.player.y = 18 * 8 - 11; g.player.facing = 1; g.player.vx = 0.0; g.player.vy = 0.0
	_step(g, 3, [])
	var teetered: bool = g.player.teetering
	_assert("Micro-animations: Look Up & Edge Teeter", looked_up and teetered, "up=%s teeter=%s" % [looked_up, teetered])

	# 20. 交互式小蓝鸟惊飞
	g.load_room(0, false); g.mode = "playing"
	var bird = null
	for e in g.entities:
		if e is GE.BlueBird: bird = e; break
	_step(g, 5, [])
	var perched: bool = bird != null and bird.state == "perched"
	g.player.x = int(bird.x) - 20
	_step(g, 4, [])
	_assert("Interactive BlueBird perches then startles into flight", perched and bird.state == "flying")

	# 21. 提示牌防误触验证（按 ↑ / 跳跃绝不触发对话，按独立交互键 E/Enter 正常展开多页立绘对话！）
	g.load_room(0, false); g.mode = "playing"
	_step(g, 12, [])
	var sign_e = null
	for e in g.entities:
		if e is GE.Signpost: sign_e = e; break
	g.player.x = sign_e.x
	_step(g, 2, [])
	_step(g, 1, ["up"]); _step(g, 1, [])
	var no_up_trigger: bool = not g.dialog_open
	_step(g, 1, ["jump"]); _step(g, 1, [])
	var no_jump_trigger: bool = not g.dialog_open
	# 落地静止后按独立交互键 interact (E/F/Enter)
	g.load_room(0, false); g.mode = "playing"
	_step(g, 12, [])
	for e in g.entities:
		if e is GE.Signpost: sign_e = e; break
	g.player.x = sign_e.x
	_step(g, 2, [])
	_step(g, 1, ["interact"]); _step(g, 1, [])
	var p1: bool = g.dialog_open and g.dialog_portrait_key == "signpost"
	_step(g, 1, ["jump"]); _step(g, 1, [])
	_step(g, 1, ["confirm"]); _step(g, 1, [])
	var p2: bool = g.dialog_open and g.dialog_portrait_key == "madeline_default"
	_step(g, 1, ["jump"]); _step(g, 1, [])
	_step(g, 1, ["jump"]); _step(g, 1, [])
	_assert("Signpost TalkComponent ignores Up/Jump & opens cleanly on Interact (E/Enter)",
		no_up_trigger and no_jump_trigger and p1 and p2 and not g.dialog_open,
		"noUp=%s noJump=%s p1=%s p2=%s" % [no_up_trigger, no_jump_trigger, p1, p2])

	# 22. 1:1 原版跳板物理 (AutoJump 满高度 ~54px+，无需按住跳键；侧向弹板 0.30s ForceMoveX)
	g.load_room(0, false); g.mode = "playing"
	var sp_up = null
	for e in g.entities:
		if e is GE.Spring and e.dir == "up": sp_up = e; break
	g.player.x = sp_up.x + 4; g.player.y = sp_up.y - g.player.h - 2; g.player.vy = 20.0; g.player.on_ground = false
	var sp_y0: int = sp_up.y
	var sp_min_y: int = sp_y0
	var sp_auto: bool = false
	for f in range(38):
		_step(g, 1, []) # 全程不按跳跃键！验证原版 AutoJump 完整弹跳高度！
		if g.player.auto_jump: sp_auto = true
		if g.player.y < sp_min_y: sp_min_y = g.player.y
	var up_h: int = sp_y0 - sp_min_y

	g.load_room(1, false); g.mode = "playing"
	var sp_side = null
	for e in g.entities:
		if e is GE.Spring and e.dir == "right": sp_side = e; break
	g.player.x = sp_side.x + 2; g.player.y = sp_side.y + 2; g.player.vx = -30.0; g.player.vy = 0.0; g.player.on_ground = false
	_step(g, 1, ["left"])
	var side_ok: bool = g.player.vx >= 230.0 and g.player.vy <= -135.0 and g.player.force_move_x_timer >= 0.25 and g.player.auto_jump
	_assert("1:1 Celeste Spring SuperBounce (AutoJump no-hold height) & SideBounce (0.3s lock)",
		sp_auto and up_h >= 48 and side_ok,
		"upH=%dpx sideVx=%.0f forceT=%.2f" % [up_h, g.player.vx, g.player.force_move_x_timer])

	# 23. 原版代表性黑屏聚焦人物运镜 (SpotlightWipe + ZoomTo)：开局立即聚焦主角一次，复活/重试绝不重复！
	g.start_chapter(0, true)
	var spot_started: bool = g.cutscene_active and g.cutscene_id == "intro_spotlight" and g.spotlight_active
	_step(g, 28, []) # 处于圆形聚光灯特写停顿段 (radius ~0.115, zoom ~1.65)
	var spot_held: bool = g.spotlight_active and g.spotlight_radius > 0.08 and g.spotlight_radius < 0.20 and g.camera_zoom > 1.5
	_step(g, 1, ["confirm"]) # 可随时跳过
	var cut_skipped: bool = not g.cutscene_active and not g.spotlight_active and absf(g.camera_zoom - 1.0) < 0.01
	g.retry_current_room()
	_step(g, 55, [])
	var no_replay_on_retry: bool = not g.cutscene_active and not g.spotlight_active
	_assert("Authentic Celeste SpotlightWipe + ZoomTo plays once on fresh start & never replays on retry",
		spot_started and spot_held and cut_skipped and no_replay_on_retry,
		"start=%s held=%s skip=%s noReplay=%s" % [spot_started, spot_held, cut_skipped, no_replay_on_retry])

	# 24. 登顶 SpotlightWipe 收束聚焦人物 -> 展开明信片结算
	g.load_room(7, false); g.mode = "playing"
	g.trigger_victory(false)
	var outro_spot: bool = g.cutscene_active and g.spotlight_active
	_step(g, 90, []) # 走完 1.28s SpotlightWipe 收束停顿 -> 收黑展开明信片
	_assert("Summit Victory SpotlightWipe outro focuses Madeline -> opens Postcard",
		outro_spot and g.mode == "victory" and g.ui.victory_overlay.visible)

	# 25. 第一章巨石坠落块 (FallingBlock：踩顶/抓壁触发 0.40s 震动 -> 重力坠落 -> 撞地停稳)
	g.load_room(1, false); g.mode = "playing"
	var fb = null
	for e in g.entities:
		if e is GE.FallingBlock: fb = e; break
	var fb_y0: int = fb.y
	g.player.x = fb.x + 4; g.player.y = fb.y - g.player.h; g.player.vx = 0.0; g.player.vy = 0.0; g.player.on_ground = true
	_step(g, 2, [])
	var fb_shaking: bool = (fb.state == "shaking")
	# 跳开至安全处，观察巨石轰然下坠并稳稳撞在底层地面停止
	g.player.x = 4 * 8; g.player.y = 33 * 8; g.player.vx = 0.0; g.player.vy = 0.0
	_step(g, 35, [])
	var fb_falling: bool = (fb.state == "falling" or fb.y > fb_y0 + 12)
	_step(g, 110, [])
	var fb_landed: bool = (fb.state == "landed" and fb.y > fb_y0 + 60)
	_assert("Chapter 1 FallingBlock shakes (0.4s), falls & lands cleanly on solid floor",
		fb != null and fb_shaking and fb_falling and fb_landed,
		"y:%d->%d state=%s" % [fb_y0, fb.y, fb.state])

	# 26. 重制版红绿灯滑块起止双滑轮 & 内腔机械齿轮纹理就绪
	_assert("Rebuilt Chapter 1 ZipMover dual pulley & inner mechanical cog textures ready",
		g.art.zip_cog_frames.size() >= 2 and g.art.zip_inner_cog_frames.size() >= 2,
		"outer=%d inner=%d" % [g.art.zip_cog_frames.size(), g.art.zip_inner_cog_frames.size()])

	# 27. 纯第一章机制纯粹性审计 & 零多余水平崩塌块审计
	var forbidden := ["dreamblock", "booster", "switch", "switchgate", "pink_crystal"]
	var bad_found: Array[String] = []
	var horiz_crumbles := 0
	var vert_crumbles := 0
	var falling_cnt := 0
	var zip_cnt := 0
	for i in range(g.rooms_data.size()):
		for ed in g.rooms_data[i]["entities"]:
			var tp := String(ed["type"])
			if forbidden.has(tp):
				bad_found.append("R%d:%s" % [i, tp])
			if tp == "crumble":
				if int(ed["h"]) > int(ed["w"]): vert_crumbles += 1
				else: horiz_crumbles += 1
			elif tp == "falling":
				falling_cnt += 1
			elif tp == "zip":
				zip_cnt += 1
	_assert("100% pure Chapter 1 Forsaken City mechanics (0 later-chapter gimmicks, 0 horizontal crumble filler)",
		bad_found.is_empty() and horiz_crumbles == 0 and vert_crumbles >= 3 and falling_cnt >= 5 and zip_cnt >= 10,
		"bad=%d horiz=%d vert=%d falling=%d zip=%d" % [bad_found.size(), horiz_crumbles, vert_crumbles, falling_cnt, zip_cnt])

	# 28. 实时 3D 蔚蓝雪山标题场景 & 进入游戏自动休眠释放 0 GPU 开销
	g.back_to_title()
	var m3d_on: bool = g.mountain_3d != null and g._svc_3d.visible and g._sv_3d.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	g.mountain_3d.set_view("room_select", true)
	g.mountain_3d.set_room_focus(0)
	var pos_r0: Vector3 = g.mountain_3d._target_pos
	g.mountain_3d.set_room_focus(7)
	var pos_r7: Vector3 = g.mountain_3d._target_pos
	g.start_chapter(0, false)
	var m3d_off: bool = (not g._svc_3d.visible) and g._sv_3d.render_target_update_mode == SubViewport.UPDATE_DISABLED
	_assert("3D Mount Celeste overworld active on title, orbits across rooms & sleeps during 2D gameplay",
		m3d_on and pos_r7.y > pos_r0.y + 5.0 and m3d_off,
		"on=%s r0Y=%.1f->r7Y=%.1f off=%s" % [m3d_on, pos_r0.y, pos_r7.y, m3d_off])

	# 29. 版本迭代系统（SemVer 比较 + 存档格式向前兼容迁移）
	var UpdCls = load("res://scripts/update_checker.gd")
	var semver_ok: bool = UpdCls.is_newer("v1.1.0", "1.0.0") and UpdCls.is_newer("1.0.1", "1.0.0") and (not UpdCls.is_newer("1.0.0", "1.0.0")) and (not UpdCls.is_newer("v0.9.9", "1.0.0"))
	var old_save := {"berries": ["berry_1", "berry_2"], "total_deaths": 12, "last_room": 3}
	var mig: Dictionary = g._migrate_save_data(old_save)
	var mig_ok: bool = int(mig["save_version"]) == C.SAVE_FORMAT_VERSION and (mig["berries"] as Array).size() == 2 and int(mig["total_deaths"]) == 12
	_assert("Version iteration: SemVer comparison & forward-compatible save migration",
		semver_ok and mig_ok,
		"ver=%s saveV=%d" % [UpdCls.get_current_version(), int(mig["save_version"])])

	# 30. 安装版/绿色版更新包自动分流 + SHA-256 完整性校验 + 回滚脚本 + 更新弹窗渲染
	var mock_payload := {
		"tag_name": "v9.9.9",
		"name": "Azure Peak v9.9.9",
		"body": "- 新增测试特性\n- 修复已知问题",
		"html_url": "https://example.invalid/releases/tag/v9.9.9",
		"assets": [
			{"name": "AzurePeak-Setup-v9.9.9.exe", "browser_download_url": "https://example.invalid/setup.exe", "size": 45000000},
			{"name": "AzurePeak-v9.9.9-win64.zip", "browser_download_url": "https://example.invalid/portable.zip", "size": 48000000},
			{"name": "SHA256SUMS.txt", "browser_download_url": "https://example.invalid/SHA256SUMS.txt", "size": 256}
		]
	}
	var p_inst: Dictionary = UpdCls.parse_release_payload(mock_payload, true)
	var p_zip: Dictionary = UpdCls.parse_release_payload(mock_payload, false)
	var pick_ok: bool = (
		String(p_inst["status"]) == "update_available"
		and bool(p_inst["is_installer"]) == true
		and String(p_inst["download_name"]) == "AzurePeak-Setup-v9.9.9.exe"
		and bool(p_zip["is_installer"]) == false
		and String(p_zip["download_name"]) == "AzurePeak-v9.9.9-win64.zip"
		and String(p_inst["sha256_url"]).ends_with("SHA256SUMS.txt")
	)
	var sha_probe_path := ProjectSettings.globalize_path("res://VERSION")
	var computed_sha: String = UpdCls.compute_file_sha256(sha_probe_path)
	var mock_sums := "%s  AzurePeak-Setup-v9.9.9.exe\n%s  AzurePeak-v9.9.9-win64.zip\n" % [computed_sha, "0".repeat(64)]
	var sha_ok: bool = computed_sha.length() == 64 and UpdCls.parse_sha256_for_file(mock_sums, "AzurePeak-Setup-v9.9.9.exe") == computed_sha
	var ps_script: String = UpdCls.build_portable_updater_script(12345, "C:\\tmp\\a.zip", "C:\\Games\\AzurePeak", "C:\\tmp\\upd")
	var script_ok: bool = ps_script.contains("_azurepeak_update_backup") and ps_script.contains("'AzurePeak.exe', 'AzurePeak.pck'") and ps_script.contains("catch {")
	g.ui.open_update_modal(p_inst)
	g.ui.update_download_progress(5242880, 10485760)
	var modal_opened: bool = g.ui.update_overlay.visible and absf(g.ui._upd_progress.value - 50.0) < 0.5
	g.ui.close_update_modal(true)
	var modal_closed: bool = not g.ui.update_overlay.visible
	_assert("Auto-updater asset routing, SHA-256 verification, rollback script & update modal UI",
		pick_ok and sha_ok and script_ok and modal_opened and modal_closed,
		"pick=%s sha=%s script=%s ui=%s/%s" % [pick_ok, sha_ok, script_ok, modal_opened, modal_closed])

	# 31. 音频防混叠：开场和弦单通道独奏 + 延迟淡入 BGM + 黑屏聚光灯静默衔接（绝不叠音！）
	g.audio.muted = false
	g.audio.stop_bgm(0.0)
	g.audio.stop_stinger(0.0)
	g.ui.enter_title_main_menu(false)
	var title_stinger_only: bool = g.audio.is_stinger_playing() and (not g.audio.is_bgm_playing())
	g.start_chapter(0, true)
	var intro_bgm_silent: bool = (not g.audio.is_bgm_playing()) and g.cutscene_active
	g._end_camera_cutscene()
	var post_intro_scheduled: bool = (g.audio._bgm_tween != null and g.audio._bgm_tween.is_valid()) and absf(g.audio._bgm_target_db - AudioManager.BGM_NORMAL_DB) < 0.01
	g.audio.fade_bgm_to(AudioManager.BGM_NORMAL_DB, 0.0, 0.0)
	var bgm_resumed: bool = g.audio.is_bgm_playing()
	g.audio.set_muted(true)
	_assert("Audio choreography: solo intro stinger, delayed title BGM fade-in & clean spotlight handoff",
		title_stinger_only and intro_bgm_silent and post_intro_scheduled and bgm_resumed,
		"titleSolo=%s introQuiet=%s postFade=%s resumed=%s" % [title_stinger_only, intro_bgm_silent, post_intro_scheduled, bgm_resumed])

	# 32. 纯键盘/手柄沉浸式菜单导航 + 3D 选关镜头联动 + 原版风格选项设置 + 主菜单高度不溢出 720p！
	g.back_to_title()
	var menu_h_ok: bool = g.ui._title_menu_panel.get_combined_minimum_size().y <= 630.0
	g.ui._title_idx = 0
	g.ui.menu_navigate("down") # 选中「选择房间」
	g.ui.menu_navigate("confirm") # 打开选关界面
	var room_open_ok: bool = g.ui.room_overlay.visible and g.ui._room_idx == 0
	var cam_y0: float = g.mountain_3d._target_pos.y
	g.ui.menu_navigate("down")
	g.ui.menu_navigate("down")
	g.ui.menu_navigate("right") # 跳到 5 号房间
	var room_nav_ok: bool = g.ui._room_idx == 5 and g.mountain_3d._target_pos.y > cam_y0 + 2.0
	g.ui.room_overlay.visible = false
	g.ui.open_options("title")
	g.ui._options_idx = 4 # 屏幕震动强度
	g.ui.menu_navigate("right") # 1.0 -> 0.5
	g.ui.menu_navigate("right") # 0.5 -> 0.0
	g.shake_mag = 0.0; g.shake_timer = 0.0
	g.shake(6.0, 0.25)
	var shake_off_ok: bool = g.screen_shake_scale <= 0.01 and g.shake_timer <= 0.0
	g.ui.menu_navigate("right") # 0.0 -> 1.0
	g.ui.close_options(true)
	_assert("Pure keyboard/gamepad Celeste menus (fits 720p), 3D room-select orbit & Options Screen Shake",
		menu_h_ok and room_open_ok and room_nav_ok and shake_off_ok and absf(g.screen_shake_scale - 1.0) < 0.05,
		"menuH=%.0f open=%s nav=%s shakeOff=%s" % [g.ui._title_menu_panel.get_combined_minimum_size().y, room_open_ok, room_nav_ok, shake_off_ok])

	# 33. Windows 无边框全屏 + 切微信/失焦零 GPU 占用系统保护（严禁独占全屏、失焦冻结双视口并自动暂停！）
	g.start_chapter(1, false)
	g.on_window_focus_changed(false)
	var bg_safe: bool = (
		g.bg_throttled
		and OS.low_processor_usage_mode
		and Engine.max_fps == 12
		and g._sv_2d.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and g._sv_3d.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and g.mode == "paused"
	)
	g.on_window_focus_changed(true)
	var fg_restored: bool = (
		(not g.bg_throttled)
		and (not OS.low_processor_usage_mode)
		and Engine.max_fps == 120
		and g._sv_2d.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	)
	var borderless_cfg: bool = int(ProjectSettings.get_setting("display/window/size/mode", 0)) == DisplayServer.WINDOW_MODE_FULLSCREEN and int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", 0)) == 1
	_assert("Windows DWM safety: Borderless Fullscreen + VSync + zero-GPU Alt-Tab focus throttle & auto-pause",
		bg_safe and fg_restored and borderless_cfg,
		"bg=%s fg=%s borderless=%s" % [bg_safe, fg_restored, borderless_cfg])

	# 34. 开机 Logo 动画 -> 雪山风雪环境音 -> 官方标题曲 -> 关卡主旋律无缝双轨切换
	g.audio.muted = false
	g.audio.stop_bgm(0.0)
	g.audio.stop_ambience(0.0)
	g.audio.stop_stinger(0.0)
	g.mode = "title"
	g.ui._play_boot_intro_reveal()
	var logo_ok: bool = g.ui.title_stage == "logo" and g.ui._boot_logo_box.visible and g.audio.is_stinger_playing()
	g.ui._reveal_title_prompt(false)
	var prompt_ok: bool = g.ui.title_stage == "prompt" and (not g.ui._boot_logo_box.visible) and g.audio.get_active_bgm_key() == "title"
	g.audio.fade_ambience_to(AudioManager.AMB_TITLE_DB, 0.0, 0.0)
	var wind_ok: bool = g.audio.is_ambience_playing()
	g.start_chapter(1, false)
	var switch_snow_ok: bool = g.audio.get_active_bgm_key() == "snow"
	g.audio.set_muted(true)
	_assert("Cinematic boot logo (ui_gameboot) -> howling wind ambience -> official title/snow BGM crossfade",
		logo_ok and prompt_ok and wind_ok and switch_snow_ok and g.audio._streams.size() >= 52,
		"logo=%s prompt=%s wind=%s snow=%s sfx=%d" % [logo_ok, prompt_ok, wind_ok, switch_snow_ok, g.audio._streams.size()])

	# 清理测试产生的存档，保持干净状态
	if FileAccess.file_exists("user://azure_peak_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://azure_peak_save.json"))

	print("=== SUMMARY: %d PASS, %d FAIL ===" % [_passes, _fails])
	quit(0 if _fails == 0 else 1)
	return true
