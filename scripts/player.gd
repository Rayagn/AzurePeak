# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name PlayerController
extends RefCounted

# 原版级 Celeste Madeline 控制器（严格整数像素 + 余数步进 + 进阶身法 + PlayerHair.cs 波浪长发 + 手柄震动！）
const C = preload("res://scripts/constants.gd")

const NORMAL_W: int = 8
const NORMAL_H: int = 11
const DUCK_H: int = 6

var x: int = 24
var y: int = 136
var w: int = NORMAL_W
var h: int = NORMAL_H
var x_rem: float = 0.0
var y_rem: float = 0.0

var vx: float = 0.0
var vy: float = 0.0
var facing: int = 1
var state: String = "normal" # "normal" | "climb" | "dash" | "dream_dash" | "boost" | "red_dash" | "dead" | "respawn"
var ducking: bool = false
var on_ground: bool = false
var was_on_ground: bool = false

var dashes: int = 1
var stamina: float = 110.0

var jump_grace_timer: float = 0.0
var var_jump_timer: float = 0.0
var var_jump_speed: float = 0.0
var auto_jump: bool = false
var wall_slide_timer: float = 1.2
var wall_slide_dir: int = 0
var force_move_x: int = 0
var force_move_x_timer: float = 0.0
var climb_no_move_timer: float = 0.0
var wall_boost_timer: float = 0.0
var wall_boost_dir: int = 0
var max_fall: float = 160.0

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_refill_cooldown_timer: float = 0.0
var dash_attack_timer: float = 0.0
var dash_dir_x: float = 1.0
var dash_dir_y: float = 0.0
var before_dash_speed_x: float = 0.0
var dash_trail_timer: float = 0.0
var pending_dash: bool = false
var dash_refilled_during_dash: bool = false

# 梦境块 (DreamBlock) 与 冲刺气泡球 (Booster / RedDash) 状态
var dream_dash_timer: float = 0.0
var dream_jump_grace: float = 0.0
var dream_exit_dir_x: float = 1.0
var dream_exit_dir_y: float = 0.0
var boost_timer: float = 0.0
var boost_is_red: bool = false
var active_booster = null
var active_wind_x: float = 0.0
var active_wind_y: float = 0.0

var lift_boost_x: float = 0.0
var lift_boost_y: float = 0.0
var lift_boost_timer: float = 0.0

var scale_x: float = 1.0
var scale_y: float = 1.0
var anim_timer: float = 0.0
var land_timer: float = 0.0
var teetering: bool = false
var looking_up: bool = false
var step_sound_timer: float = 0.0
var sweat_timer: float = 0.0
var flash_timer: float = 0.0
var dead_timer: float = 0.0
var death_hit_timer: float = 0.0
var death_burst_done: bool = false
var death_origin_x: float = 0.0
var death_origin_y: float = 0.0
var respawn_timer: float = 0.0
var respawn_dur: float = 0.52

var hair: Array[Vector2] = []

func _init(px: int = 24, py: int = 136) -> void:
	reset_at(px, py, 1, C.DEFAULT_PHYS)

func reset_at(px: int, py: int, p_facing: int, phys: Dictionary) -> void:
	x = px
	y = py
	w = NORMAL_W
	h = NORMAL_H
	x_rem = 0.0
	y_rem = 0.0
	vx = 0.0
	vy = 0.0
	facing = p_facing if p_facing != 0 else 1
	state = "normal"
	ducking = false
	on_ground = false
	was_on_ground = false

	dashes = int(phys["max_dashes"])
	stamina = float(phys["climb_max_stamina"])

	jump_grace_timer = 0.0
	var_jump_timer = 0.0
	var_jump_speed = 0.0
	auto_jump = false
	wall_slide_timer = float(phys["wall_slide_time"])
	wall_slide_dir = 0
	force_move_x = 0
	force_move_x_timer = 0.0
	climb_no_move_timer = 0.0
	wall_boost_timer = 0.0
	wall_boost_dir = 0
	max_fall = float(phys["max_fall"])

	dash_timer = 0.0
	dash_cooldown_timer = 0.0
	dash_refill_cooldown_timer = 0.0
	dash_attack_timer = 0.0
	dash_dir_x = 1.0
	dash_dir_y = 0.0
	before_dash_speed_x = 0.0
	dash_trail_timer = 0.0
	pending_dash = false
	dash_refilled_during_dash = false
	dream_dash_timer = 0.0
	dream_jump_grace = 0.0
	dream_exit_dir_x = 1.0
	dream_exit_dir_y = 0.0
	boost_timer = 0.0
	boost_is_red = false
	active_booster = null
	active_wind_x = 0.0
	active_wind_y = 0.0

	lift_boost_x = 0.0
	lift_boost_y = 0.0
	lift_boost_timer = 0.0

	scale_x = 1.0
	scale_y = 1.0
	anim_timer = 0.0
	land_timer = 0.0
	teetering = false
	looking_up = false
	step_sound_timer = 0.0
	sweat_timer = 0.0
	flash_timer = 0.0
	dead_timer = 0.0
	death_hit_timer = 0.0
	death_burst_done = false
	death_origin_x = float(x)
	death_origin_y = float(y)
	respawn_timer = 0.0

	hair.clear()
	var cx := float(x) + w * 0.5
	var cy := float(y) + 2.0
	for i in range(6):
		hair.append(Vector2(cx - facing * i * 2.0, cy + i * 0.5))

func get_hurtbox() -> Rect2i:
	if ducking:
		return Rect2i(x + 1, y + 1, w - 2, h - 2)
	return Rect2i(x + 1, y + 2, w - 2, h - 3)

func start_respawn_intro(game) -> void:
	state = "respawn"
	respawn_dur = 0.52
	respawn_timer = respawn_dur
	vx = 0.0
	vy = 0.0
	var cx := float(x) + w * 0.5
	var cy := float(y) + h * 0.5
	game.emit_death_orbs(cx, cy, "implode", get_base_hair_color(), respawn_dur)
	game.audio.play_sfx("respawn")

func is_riding(solid) -> bool:
	if state == "dead" or state == "respawn" or state == "dream_dash" or state == "boost":
		return false
	if state == "climb":
		return solid.overlaps_rect(x + facing, y, w, h)
	return solid.overlaps_rect(x, y + 1, w, h) and not solid.overlaps_rect(x, y, w, h)

func set_lift_boost(lvx: float, lvy: float, phys: Dictionary) -> void:
	var cap_x := float(phys["lift_x_cap"])
	var cap_y := float(phys["lift_y_cap"])
	lift_boost_x = clampf(lvx, -cap_x, cap_x)
	lift_boost_y = clampf(lvy, cap_y, 0.0)
	lift_boost_timer = float(phys["lift_boost_grace"])

func move_x(amount: float, world, on_collide: Callable, ignore_dream: bool = false) -> bool:
	x_rem += amount
	var step: int = roundi(x_rem)
	if step == 0:
		return false
	x_rem -= float(step)
	return move_x_exact(step, world, on_collide, ignore_dream)

func move_x_exact(step: int, world, on_collide: Callable, ignore_dream: bool = false) -> bool:
	if step == 0:
		return false
	var s: int = 1 if step > 0 else -1
	while step != 0:
		var hit: Dictionary = world.collide_solid(x + s, y, w, h, null, ignore_dream)
		if hit.is_empty():
			x += s
			step -= s
		else:
			if on_collide.is_valid():
				var resolved: bool = on_collide.call(s, hit)
				if resolved:
					step -= s
					continue
			x_rem = 0.0
			return true
	return false

func move_y(amount: float, world, on_collide: Callable, ignore_jump_thru: bool = false, ignore_dream: bool = false) -> bool:
	y_rem += amount
	var step: int = roundi(y_rem)
	if step == 0:
		return false
	y_rem -= float(step)
	return move_y_exact(step, world, on_collide, ignore_jump_thru, ignore_dream)

func move_y_exact(step: int, world, on_collide: Callable, ignore_jump_thru: bool = false, ignore_dream: bool = false) -> bool:
	if step == 0:
		return false
	var s: int = 1 if step > 0 else -1
	while step != 0:
		var hit: Dictionary = world.collide_solid(x, y + s, w, h, null, ignore_dream)
		if hit.is_empty() and s > 0 and not ignore_jump_thru:
			hit = world.collide_jump_thru(x, y, w, h)
		if hit.is_empty():
			y += s
			step -= s
		else:
			if on_collide.is_valid():
				var resolved: bool = on_collide.call(s, hit)
				if resolved:
					step -= s
					continue
			y_rem = 0.0
			return true
	return false

func on_squish(game) -> void:
	if state != "dead":
		die(game)

func set_ducking(duck: bool, world) -> void:
	if duck == ducking:
		return
	if duck:
		y += (NORMAL_H - DUCK_H)
		h = DUCK_H
		ducking = true
		scale_x = 1.25
		scale_y = 0.72
	else:
		var new_y := y - (NORMAL_H - DUCK_H)
		if world.collide_solid(x, new_y, w, NORMAL_H).is_empty():
			y = new_y
			h = NORMAL_H
			ducking = false
			scale_x = 0.85
			scale_y = 1.15

func refill_dash(phys: Dictionary) -> bool:
	var max_d := int(phys["max_dashes"])
	if dashes < max_d:
		dashes = max_d
		flash_timer = 0.14
		return true
	return false

func refill_stamina(phys: Dictionary) -> void:
	stamina = float(phys["climb_max_stamina"])

func die(game) -> void:
	if state == "dead" or state == "respawn":
		return
	if active_booster != null:
		active_booster.holding = false
		active_booster = null
	state = "dead"
	vx = 0.0
	vy = 0.0
	death_hit_timer = 0.09
	dead_timer = 0.56
	death_burst_done = false
	death_origin_x = float(x) + w * 0.5
	death_origin_y = float(y) + h * 0.5
	x -= facing * 2
	y -= 1
	game.on_player_death(death_origin_x, death_origin_y)

func bounce_from_spring(dir: String, game, from_x: float = -1.0, from_y: float = -1.0) -> void:
	# 1:1 复刻原版 Celeste Player.SuperBounce / SideBounce：
	# 关键在于设置 auto_jump = true，使 var_jump_timer (0.20s) 即使不按住跳跃键也自动完整生效，彻底消除“轻跳/重跳割裂感”！
	var phys: Dictionary = game.phys
	state = "normal"
	pending_dash = false
	set_ducking(false, game.world)
	refill_dash(phys)
	refill_stamina(phys)
	dash_cooldown_timer = 0.0
	dash_attack_timer = 0.0
	jump_grace_timer = 0.0
	wall_slide_timer = float(phys["wall_slide_time"])
	wall_boost_timer = 0.0
	max_fall = float(phys["max_fall"])
	auto_jump = true
	if dir == "up":
		if from_y >= 0.0:
			var target_y := roundi(from_y) - h
			if game.world.collide_solid(x, target_y, w, h).is_empty():
				y = target_y
				y_rem = 0.0
		vx = 0.0
		vy = float(phys["spring_jump_speed"]) # -185.0
		var_jump_timer = float(phys["spring_var_jump_time"])
		var_jump_speed = vy
		force_move_x = 0
		force_move_x_timer = 0.0
		scale_x = 0.50
		scale_y = 1.50
		game.emit_dust(x + w * 0.5, y + h, 5, "jump")
	else:
		var s := 1 if dir == "right" else -1
		if from_x >= 0.0:
			var target_x := roundi(from_x) if s > 0 else (roundi(from_x) - w)
			if game.world.collide_solid(target_x, y, w, h).is_empty():
				x = target_x
				x_rem = 0.0
		facing = s
		var side_spd := float(phys["spring_side_x"]) # 240.0
		if absf(vx) > side_spd and C.sign_i(vx) == s:
			pass # 保留比侧弹更高的既有水平速度（与原版 SideBounce 一致）
		else:
			vx = s * side_spd
		vy = float(phys["spring_side_y"]) # -140.0
		var_jump_timer = float(phys["spring_var_jump_time"])
		var_jump_speed = vy
		force_move_x = s
		force_move_x_timer = float(phys["spring_side_force_time"]) # 原版 SideBounceForceMoveXTime = 0.3f，避免按向墙壁立刻被吸回！
		scale_x = 1.45
		scale_y = 0.60
		game.emit_wall_jump(float(x) if s > 0 else float(x + w), y + h * 0.5, s)
	game.audio.play_sfx("spring", 0.02)
	game.rumble(0.24, 0.12, 0.09)

func enter_booster(booster, game) -> void:
	var phys: Dictionary = game.phys
	active_booster = booster
	boost_is_red = booster.is_red
	boost_timer = 0.25 # 1:1 原版 Player.BoostTime = 0.25f
	state = "boost"
	pending_dash = false
	set_ducking(false, game.world)
	refill_dash(phys)
	refill_stamina(phys)
	dash_cooldown_timer = 0.0
	var_jump_timer = 0.0
	auto_jump = false
	vx = 0.0
	vy = 0.0
	x = roundi(booster.cx - w * 0.5)
	y = roundi(booster.cy - h * 0.5)
	x_rem = 0.0
	y_rem = 0.0
	scale_x = 0.72
	scale_y = 1.28
	game.audio.play_sfx("booster_in", 0.02)
	game.rumble(0.20, 0.10, 0.08)

func enter_dream_dash(dream_blk, game) -> void:
	if state == "dream_dash":
		return
	state = "dream_dash"
	dream_dash_timer = 0.0
	dream_jump_grace = 0.0
	dream_exit_dir_x = dash_dir_x
	dream_exit_dir_y = dash_dir_y
	set_ducking(false, game.world)
	var spd := float(game.phys["dash_speed"]) # 1:1 DreamDashSpeed = 240f
	vx = dash_dir_x * spd
	vy = dash_dir_y * spd
	dash_timer = 0.0
	dash_attack_timer = 0.12
	var_jump_timer = 0.0
	auto_jump = false
	if dream_blk and dream_blk.has_method("trigger_wobble"):
		dream_blk.trigger_wobble()
	game.audio.play_sfx("dream_enter", 0.03)
	game.shake(1.8, 0.09)
	game.rumble(0.32, 0.15, 0.10)

func update(dt: float, inp: Dictionary, game) -> void:
	var world = game.world
	var phys: Dictionary = game.phys

	if state == "respawn":
		respawn_timer = maxf(0.0, respawn_timer - dt)
		if respawn_timer <= 0.0:
			state = "normal"
			scale_x = 1.24
			scale_y = 0.78
			flash_timer = 0.10
		_update_hair(dt, game)
		return

	if state == "dead":
		if death_hit_timer > 0.0:
			death_hit_timer = maxf(0.0, death_hit_timer - dt)
			if death_hit_timer <= 0.0 and not death_burst_done:
				death_burst_done = true
				game.emit_death_orbs(death_origin_x, death_origin_y, "explode", get_base_hair_color(), 0.48)
				game.shake(3.2, 0.14)
		dead_timer -= dt
		return

	scale_x = C.approach(scale_x, 1.0, 3.6 * dt)
	scale_y = C.approach(scale_y, 1.0, 3.6 * dt)
	if flash_timer > 0.0: flash_timer = maxf(0.0, flash_timer - dt)
	if land_timer > 0.0: land_timer = maxf(0.0, land_timer - dt)
	anim_timer += dt

	if pending_dash:
		pending_dash = false
		_execute_dash(inp, game)

	if dash_cooldown_timer > 0.0: dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - dt)
	if dash_refill_cooldown_timer > 0.0: dash_refill_cooldown_timer = maxf(0.0, dash_refill_cooldown_timer - dt)
	if dash_attack_timer > 0.0: dash_attack_timer = maxf(0.0, dash_attack_timer - dt)
	if dream_jump_grace > 0.0: dream_jump_grace = maxf(0.0, dream_jump_grace - dt)
	if force_move_x_timer > 0.0: force_move_x_timer = maxf(0.0, force_move_x_timer - dt)
	if climb_no_move_timer > 0.0: climb_no_move_timer = maxf(0.0, climb_no_move_timer - dt)
	if lift_boost_timer > 0.0:
		lift_boost_timer = maxf(0.0, lift_boost_timer - dt)
		if lift_boost_timer <= 0.0:
			lift_boost_x = 0.0
			lift_boost_y = 0.0

	# 气泡球悬停状态 (StBoost)：无视重力与风，等待 0.25s 或手动按冲刺/跳发射！
	if state == "boost":
		_update_boost(dt, inp, game)
		_update_hair(dt, game)
		return

	# 梦境穿行状态 (StDreamDash)：240 px/s 直线穿过太空果冻，无视重力/尖刺/风，穿出回满冲刺并解锁 DreamJump！
	if state == "dream_dash":
		_update_dream_dash(dt, inp, world, game)
		_update_hair(dt, game)
		return

	# 红气泡持续飞行状态 (StRedDash)：240 px/s 无重力直线飞行，撞墙停下或按跳/冲刺中途脱离！
	if state == "red_dash":
		_update_red_dash(dt, inp, world, game)
		_update_hair(dt, game)
		return

	was_on_ground = on_ground
	var ground_hit: Dictionary = world.collide_ground(x, y, w, h) if vy >= 0.0 else {}
	on_ground = not ground_hit.is_empty()

	if on_ground and ground_hit.get("type") == "solid":
		ground_hit["solid"].on_player_touch("top", game)

	if on_ground:
		jump_grace_timer = float(phys["jump_grace_time"])
		refill_stamina(phys)
		wall_slide_timer = float(phys["wall_slide_time"])
		if dash_refill_cooldown_timer <= 0.0 and state != "dash":
			refill_dash(phys)
		if not was_on_ground:
			scale_x = 1.38
			scale_y = 0.65
			land_timer = 0.085
			game.audio.play_sfx("land")
			game.emit_dust(x + w * 0.5, y + h, 6, "land")
	elif jump_grace_timer > 0.0:
		jump_grace_timer = maxf(0.0, jump_grace_timer - dt)

	if on_ground and state == "dash" and dash_refill_cooldown_timer <= 0.0:
		if refill_dash(phys):
			dash_refilled_during_dash = true

	if wall_boost_timer > 0.0:
		wall_boost_timer -= dt
		if int(inp["move_x"]) == wall_boost_dir:
			vx = float(phys["wall_jump_h_speed"]) * wall_boost_dir
			stamina = minf(float(phys["climb_max_stamina"]), stamina + float(phys["climb_jump_cost"]))
			wall_boost_timer = 0.0

	var eff_move_x: int = force_move_x if force_move_x_timer > 0.0 else int(inp["move_x"])

	if float(inp["dash_buffer"]) > 0.0 and dash_cooldown_timer <= 0.0 and dashes > 0 and state != "dash":
		game.consume_dash_buffer()
		_start_dash_freeze(game)
		_update_hair(dt, game)
		return

	if state == "normal":
		_update_normal(dt, inp, eff_move_x, world, game)
	elif state == "climb":
		_update_climb(dt, inp, world, game)
	elif state == "dash":
		_update_dash(dt, inp, world, game)

	var ignore_jt: bool = (state == "dash" and dash_dir_y > 0.0)
	move_x(vx * dt, world, func(dir, hit): return _on_collide_h(dir, hit, world, game))
	move_y(vy * dt, world, func(dir, hit): return _on_collide_v(dir, hit, world, game), ignore_jt)

	# 1:1 复刻原版 Celeste Player.WindMove(Vector2 move)：
	# 1. 靠在迎风墙背风侧 3px 内 (WindWallDistance=3) 不受水平风吹；
	# 2. 地面下蹲 (DuckWindMult=0) 完全稳住身体不被吹走；
	# 3. 抓墙攀爬 / 冲刺 / 穿梦境 / 气泡内不受水平风影响；支持垂直上升气流！
	_apply_celeste_wind(dt, world, game)

	if not bool(phys["infinite_stamina"]) and stamina < float(phys["climb_tired_threshold"]) and not on_ground:
		sweat_timer -= dt
		if sweat_timer <= 0.0:
			sweat_timer = 0.22
			game.emit_sweat(x + w * 0.5, float(y) + 1.0)

	if on_ground and absf(vx) > 25.0 and state == "normal" and not ducking:
		step_sound_timer -= dt
		if step_sound_timer <= 0.0:
			step_sound_timer = 0.22
			game.audio.play_sfx("footstep", 0.14, -4.0)
			game.emit_dust(x + w * 0.5, y + h, 2, "run")
	else:
		step_sound_timer = 0.06

	teetering = false
	looking_up = false
	if on_ground and state == "normal" and not ducking and absf(vx) < 8.0:
		var front_probe_x: int = (x + w - 1) if facing > 0 else x
		var back_probe_x: int = x if facing > 0 else (x + w - 1)
		var has_front: bool = not world.collide_ground(front_probe_x, y, 2, h).is_empty()
		var has_back: bool = not world.collide_ground(back_probe_x, y, 2, h).is_empty()
		if not has_front and has_back:
			teetering = true
		elif int(inp["move_y"]) < 0:
			looking_up = true

	_update_hair(dt, game)

func _update_normal(dt: float, inp: Dictionary, eff_move_x: int, world, game) -> void:
	var phys: Dictionary = game.phys
	var g_scale := float(phys["gravity_scale"])
	var move_y_in := int(inp["move_y"])

	if eff_move_x != 0 and not ducking:
		facing = eff_move_x

	if ducking:
		if not on_ground or move_y_in <= 0:
			set_ducking(false, world)
	elif on_ground and move_y_in > 0 and vy >= 0.0:
		set_ducking(true, world)

	if bool(inp["grab_held"]) and not ducking and (bool(phys["infinite_stamina"]) or stamina > 0.0):
		if vy >= 0.0 and _check_wall(facing, 1, world):
			state = "climb"
			vx = 0.0
			vy *= float(phys["climb_grab_y_mult"])
			climb_no_move_timer = float(phys["climb_no_move_time"])
			var_jump_timer = 0.0
			var wall_hit: Dictionary = world.collide_solid(x + facing, y, w, h)
			if not wall_hit.is_empty() and wall_hit.get("type") == "solid":
				wall_hit["solid"].on_player_touch("side", game)
			game.audio.play_sfx("grab")
			return

	if ducking and on_ground:
		vx = C.approach(vx, 0.0, float(phys["duck_friction"]) * dt)
	else:
		var mult := 1.0 if on_ground else float(phys["air_mult"])
		var max_r := float(phys["max_run"])
		if absf(vx) > max_r and C.sign_i(vx) == eff_move_x:
			vx = C.approach(vx, max_r * eff_move_x, float(phys["run_reduce"]) * mult * dt)
		else:
			vx = C.approach(vx, max_r * eff_move_x, float(phys["run_accel"]) * mult * dt)

	var max_fall_target := float(phys["max_fall"]) * g_scale
	if move_y_in > 0 and vy >= float(phys["max_fall"]) * g_scale:
		max_fall_target = float(phys["fast_max_fall"]) * g_scale
	max_fall = C.approach(max_fall, max_fall_target, float(phys["fast_max_accel"]) * dt)

	wall_slide_dir = 0
	if not on_ground and vy > 0.0 and eff_move_x != 0 and _check_wall(eff_move_x, 1, world):
		if wall_slide_timer > 0.0:
			wall_slide_dir = eff_move_x
			wall_slide_timer = maxf(0.0, wall_slide_timer - dt)
			var slide_max := lerpf(float(phys["max_fall"]), float(phys["wall_slide_start_max"]), wall_slide_timer / float(phys["wall_slide_time"]))
			max_fall = minf(max_fall, slide_max)
			if randf() < 0.25:
				game.emit_wall_slide(float(x + w) if eff_move_x > 0 else float(x), y + h * 0.5)

	if not on_ground:
		var grav := float(phys["gravity"]) * g_scale
		if absf(vy) < float(phys["half_grav_threshold"]) and (bool(inp["jump_held"]) or auto_jump):
			grav *= 0.5
		vy = C.approach(vy, max_fall, grav * dt)

	if var_jump_timer > 0.0:
		if auto_jump or bool(inp["jump_held"]):
			vy = minf(vy, var_jump_speed)
			var_jump_timer -= dt
		else:
			var_jump_timer = 0.0
	if var_jump_timer <= 0.0:
		auto_jump = false

	if float(inp["jump_buffer"]) > 0.0:
		if dream_jump_grace > 0.0:
			_dream_jump(inp, game)
		elif jump_grace_timer > 0.0:
			if dash_attack_timer > 0.0 and dash_dir_y >= 0.0 and dash_dir_x != 0.0:
				_super_or_hyper_jump(world, game)
			else:
				_normal_jump(inp, game)
		else:
			var wdist := int(phys["wall_jump_check_dist"])
			var can_right := _check_wall(1, wdist, world)
			var can_left := _check_wall(-1, wdist, world)
			if can_right or can_left:
				if dash_attack_timer > 0.0 and dash_dir_x == 0.0 and dash_dir_y < 0.0:
					var wd := 1 if can_right else -1
					_super_wall_jump(-wd, game)
				elif bool(inp["grab_held"]) and (bool(phys["infinite_stamina"]) or stamina > 0.0) and ((facing == 1 and can_right) or (facing == -1 and can_left)):
					_climb_jump(game)
				else:
					var wd := facing if (can_right and can_left) else (1 if can_right else -1)
					_wall_jump(-wd, inp, game)

func _update_climb(dt: float, inp: Dictionary, world, game) -> void:
	var phys: Dictionary = game.phys
	if float(inp["jump_buffer"]) > 0.0:
		if int(inp["move_x"]) == -facing:
			_wall_jump(-facing, inp, game)
		else:
			_climb_jump(game)
		return
	if not bool(inp["grab_held"]):
		state = "normal"
		return
	var wall_hit: Dictionary = world.collide_solid(x + facing, y, w, h)
	if wall_hit.is_empty():
		var vanished_cassette := false
		for s in world.solids:
			if not s.collidable and s.get("kind") == "cassette_block":
				if C.rects_overlap(x + facing, y, w, h, s.x, s.y, s.w, s.h):
					vanished_cassette = true
					break
		if vy < 0.0 and not vanished_cassette:
			vx = facing * float(phys["climb_hop_x"])
			vy = float(phys["climb_hop_y"])
			force_move_x = facing
			force_move_x_timer = float(phys["climb_hop_force_time"])
			scale_x = 0.8
			scale_y = 1.2
			game.audio.play_sfx("climb_hop")
		state = "normal"
		return
	if wall_hit.get("type") == "solid":
		wall_hit["solid"].on_player_touch("side", game)
	if not bool(phys["infinite_stamina"]) and stamina <= 0.0:
		state = "normal"
		return

	var target_vy := 0.0
	var sol_wall = wall_hit.get("solid", null) if wall_hit.get("type") == "solid" else null
	if climb_no_move_timer <= 0.0:
		var my := int(inp["move_y"])
		if my < 0:
			# 1:1 原版 Player.cs 顶刺保护：攀爬带顶刺滑块时不会误触 ClimbHop 翻上尖刺！
			if sol_wall != null and sol_wall.get("kind") == "zip" and (sol_wall.spikes as Array).has("top") and y <= sol_wall.y + 1:
				target_vy = 0.0
				vy = maxf(0.0, vy)
			else:
				target_vy = float(phys["climb_up_speed"])
				if not bool(phys["infinite_stamina"]):
					stamina = maxf(0.0, stamina - float(phys["climb_up_cost"]) * dt)
		elif my > 0:
			target_vy = float(phys["climb_down_speed"])
			if randf() < 0.25:
				game.emit_wall_slide(float(x + w) if facing > 0 else float(x), y + h * 0.6)
		else:
			if not bool(phys["infinite_stamina"]):
				stamina = maxf(0.0, stamina - float(phys["climb_still_cost"]) * dt)
	vx = 0.0
	vy = C.approach(vy, target_vy, float(phys["climb_accel"]) * dt)
	# 1:1 原版防底沿脱手保护：下落抓住砖底边缘时不因残余 vy > 0 滑脱！
	if vy > 0.0 and int(inp["move_y"]) <= 0 and world.collide_solid(x + facing, y + 1, w, h).is_empty():
		vy = 0.0
		y_rem = 0.0

func _start_dash_freeze(game) -> void:
	var phys: Dictionary = game.phys
	var was_pink := (dashes >= 2)
	dashes = maxi(0, dashes - 1)
	dash_cooldown_timer = float(phys["dash_cooldown"])
	dash_refill_cooldown_timer = float(phys["dash_refill_cooldown"])
	before_dash_speed_x = vx
	pending_dash = true
	dash_refilled_during_dash = false
	state = "dash"
	var_jump_timer = 0.0
	auto_jump = false
	force_move_x_timer = 0.0
	wall_boost_timer = 0.0
	game.freeze(float(phys["dash_freeze_time"]))
	game.audio.play_sfx("dash_pink" if was_pink else "dash")

func _execute_dash(inp: Dictionary, game) -> void:
	var phys: Dictionary = game.phys
	var dx := float(inp["aim_x"])
	var dy := float(inp["aim_y"])
	if dx == 0.0 and dy == 0.0:
		dx = float(facing)
		dy = 0.0
	if dx != 0.0:
		facing = C.sign_i(dx)
	var dlen := Vector2(dx, dy).length()
	if dlen <= 0.0001:
		dlen = 1.0
	dash_dir_x = dx / dlen
	dash_dir_y = dy / dlen

	if dy <= 0.0 and ducking:
		set_ducking(false, game.world)

	var speed_x := dash_dir_x * float(phys["dash_speed"])
	if C.sign_i(before_dash_speed_x) == C.sign_i(speed_x) and absf(before_dash_speed_x) > absf(speed_x):
		speed_x = before_dash_speed_x
	vx = speed_x
	vy = dash_dir_y * float(phys["dash_speed"])

	dash_timer = float(phys["dash_time"])
	dash_attack_timer = dash_timer + float(phys["dash_attack_extra"])
	dash_trail_timer = 0.0

	if absf(dx) > 0.0 and dy == 0.0:
		scale_x = 1.45; scale_y = 0.62
	elif dx == 0.0 and absf(dy) > 0.0:
		scale_x = 0.62; scale_y = 1.45
	else:
		scale_x = 1.28; scale_y = 0.78

	var cx := float(x) + w * 0.5
	var cy := float(y) + h * 0.5
	game.shake(2.6, 0.12)
	game.rumble(0.45, 0.25, 0.12)
	# 触发 Godot 4 GPU 屏幕空间冲刺水波纹扭曲 Shader！！
	game.trigger_dash_ripple(cx, cy)
	game.emit_shockwave(cx, cy, C.HAIR_PINK_LIGHT if dashes > 0 else C.HAIR_BLUE_LIGHT, 20.0, 0.18)
	game.emit_dash_burst(cx, cy, dash_dir_x, dash_dir_y, dashes > 0)
	game.emit_afterimage(self)
	game.on_player_dash()

func _update_dash(dt: float, inp: Dictionary, world, game) -> void:
	var phys: Dictionary = game.phys
	dash_timer -= dt
	dash_trail_timer -= dt
	if dash_trail_timer <= 0.0:
		dash_trail_timer = 0.032
		game.emit_afterimage(self)
		game.emit_dash_trail(x + w * 0.5, y + h * 0.5, dashes > 0)

	if float(inp["jump_buffer"]) > 0.0:
		if jump_grace_timer > 0.0 and dash_dir_y >= 0.0 and dash_dir_x != 0.0:
			_super_or_hyper_jump(world, game)
			return
		if dash_dir_x == 0.0 and dash_dir_y < 0.0:
			var dist := int(phys["super_wall_jump_check_dist"])
			var rw := _check_wall(1, dist, world)
			var lw := _check_wall(-1, dist, world)
			if rw or lw:
				_super_wall_jump(-1 if rw else 1, game)
				return

	if dash_timer <= 0.0:
		state = "normal"
		if dash_dir_y <= 0.0:
			vx = dash_dir_x * float(phys["end_dash_speed"])
			vy = dash_dir_y * float(phys["end_dash_speed"])
			if vy < 0.0:
				vy *= float(phys["end_dash_up_mult"])

func _normal_jump(inp: Dictionary, game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	jump_grace_timer = 0.0
	var_jump_timer = float(phys["var_jump_time"])
	auto_jump = false
	wall_slide_timer = float(phys["wall_slide_time"])
	state = "normal"
	vx += int(inp["move_x"]) * float(phys["jump_h_boost"])
	vy = float(phys["jump_speed"])
	if lift_boost_timer > 0.0:
		vx += lift_boost_x
		vy += lift_boost_y
		if Vector2(lift_boost_x, lift_boost_y).length() > 65.0:
			game.trigger_tech_banner("LIFT BOOST!")
	var_jump_speed = vy
	scale_x = 0.64
	scale_y = 1.38
	game.audio.play_sfx("jump")
	game.emit_dust(x + w * 0.5, y + h, 6, "jump")

func _super_or_hyper_jump(world, game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	jump_grace_timer = 0.0
	dash_attack_timer = 0.0
	state = "normal"
	var is_hyper := (dash_dir_y > 0.1 or ducking)
	var dir := C.sign_i(dash_dir_x)
	if dir == 0:
		dir = facing
	facing = dir

	var wavedash := false
	if dash_refill_cooldown_timer <= 0.0:
		var refreshed := refill_dash(phys)
		if (refreshed or dash_refilled_during_dash) and is_hyper:
			wavedash = true
	dash_refilled_during_dash = false

	if is_hyper:
		set_ducking(true, world)
		vx = dir * float(phys["hyper_jump_h"])
		vy = float(phys["hyper_jump_speed"])
		set_ducking(false, world)
		scale_x = 1.48; scale_y = 0.6
		game.trigger_tech_banner("WAVEDASH! (凌波微步)" if wavedash else "HYPER DASH!")
	else:
		vx = dir * float(phys["super_jump_h"])
		vy = float(phys["super_jump_speed"])
		scale_x = 1.35; scale_y = 0.72
		game.trigger_tech_banner("SUPER DASH!")

	if lift_boost_timer > 0.0:
		vx += lift_boost_x
		vy += lift_boost_y
	var_jump_timer = float(phys["var_jump_time"])
	var_jump_speed = vy
	auto_jump = false
	game.audio.play_sfx("super_jump")
	game.rumble(0.35, 0.2, 0.10)
	game.emit_dust(x + w * 0.5, y + h, 10, "super")

func _wall_jump(dir: int, inp: Dictionary, game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	jump_grace_timer = 0.0
	var_jump_timer = float(phys["var_jump_time"])
	auto_jump = false
	state = "normal"
	facing = dir
	vx = float(phys["wall_jump_h_speed"]) * dir
	vy = float(phys["jump_speed"])
	var is_neutral := (int(inp["move_x"]) == 0)
	if not is_neutral:
		force_move_x = dir
		force_move_x_timer = float(phys["wall_jump_force_time"])
	else:
		force_move_x = 0
		force_move_x_timer = 0.0
	if lift_boost_timer > 0.0:
		vx += lift_boost_x
		vy += lift_boost_y
	var_jump_speed = vy
	scale_x = 0.68; scale_y = 1.34
	game.audio.play_sfx("wall_jump")
	game.emit_wall_jump(float(x + w) if dir < 0 else float(x), y + h * 0.5, dir)
	if is_neutral and stamina < float(phys["climb_tired_threshold"]):
		game.trigger_tech_banner("NEUTRAL WALLJUMP!")

func _climb_jump(game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	jump_grace_timer = 0.0
	var_jump_timer = float(phys["var_jump_time"])
	auto_jump = false
	state = "normal"
	if not bool(phys["infinite_stamina"]):
		stamina = maxf(0.0, stamina - float(phys["climb_jump_cost"]))
	vy = float(phys["jump_speed"])
	if lift_boost_timer > 0.0:
		vx += lift_boost_x
		vy += lift_boost_y
	var_jump_speed = vy
	wall_boost_timer = float(phys["wall_boost_time"])
	wall_boost_dir = -facing
	scale_x = 0.68; scale_y = 1.35
	game.audio.play_sfx("jump")
	game.emit_wall_jump(float(x + w) if facing > 0 else float(x), y + h * 0.5, -facing)

func _super_wall_jump(dir: int, game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	jump_grace_timer = 0.0
	dash_attack_timer = 0.0
	state = "normal"
	facing = dir
	vx = float(phys["super_wall_jump_h"]) * dir
	vy = float(phys["super_wall_jump_speed"])
	var_jump_timer = float(phys["super_wall_jump_var_time"])
	var_jump_speed = vy
	auto_jump = false
	force_move_x = dir
	force_move_x_timer = float(phys["super_wall_jump_force_time"])
	scale_x = 0.58; scale_y = 1.5
	game.audio.play_sfx("super_jump")
	game.shake(2.0, 0.09)
	game.rumble(0.40, 0.25, 0.11)
	game.emit_wall_jump(float(x + w) if dir < 0 else float(x), y + h * 0.5, dir)
	game.trigger_tech_banner("WALLBOUNCE! (蹭墙跳)")

func _on_collide_h(dir: int, hit: Dictionary, world, game) -> bool:
	var phys: Dictionary = game.phys
	if (state == "dash" or state == "red_dash" or dash_attack_timer > 0.0) and hit.get("type") == "solid":
		var sol = hit["solid"]
		if sol.get("kind") == "dreamblock":
			x += dir
			enter_dream_dash(sol, game)
			return true
		if sol.on_dash_hit(game):
			return true
	if state == "dash" and dash_dir_y == 0.0:
		var cr := int(phys["dash_corner_correction"])
		for i in range(1, cr + 1):
			if world.collide_solid(x + dir, y - i, w, h).is_empty():
				y -= i
				return true
		for i in range(1, cr + 1):
			if world.collide_solid(x + dir, y + i, w, h).is_empty():
				y += i
				return true
	vx = 0.0
	return false

func _on_collide_v(dir: int, hit: Dictionary, world, game) -> bool:
	var phys: Dictionary = game.phys
	if (state == "dash" or state == "red_dash" or dash_attack_timer > 0.0) and hit.get("type") == "solid":
		var sol = hit["solid"]
		if sol.get("kind") == "dreamblock":
			y += dir
			enter_dream_dash(sol, game)
			return true
		if sol.on_dash_hit(game):
			return true
	if dir < 0:
		var rng := int(phys["dash_corner_correction"]) if state == "dash" else int(phys["upward_corner_correction"])
		if vx <= 0.0:
			for i in range(1, rng + 1):
				if world.collide_solid(x - i, y - 1, w, h).is_empty():
					x -= i
					return true
		if vx >= 0.0:
			for i in range(1, rng + 1):
				if world.collide_solid(x + i, y - 1, w, h).is_empty():
					x += i
					return true
		vy = 0.0
		var_jump_timer = 0.0
		return false

	if dir > 0 and state == "dash" and dash_dir_x == 0.0 and hit.get("type") != "jumpthru":
		var cr := int(phys["dash_corner_correction"])
		for i in range(1, cr + 1):
			if world.collide_solid(x - i, y + 1, w, h).is_empty():
				x -= i
				return true
			if world.collide_solid(x + i, y + 1, w, h).is_empty():
				x += i
				return true
	vy = 0.0
	return false

func _check_wall(dir: int, dist: int, world) -> bool:
	for d in range(1, dist + 1):
		if not world.collide_solid(x + dir * d, y, w, h).is_empty():
			return true
	return false

func _update_hair(dt: float, game) -> void:
	var running := on_ground and absf(vx) > 15.0 and not ducking
	var bob_y := 0.0
	if running:
		var rf := int(floor(anim_timer * 16.0)) % 8
		bob_y = -1.0 if (rf == 1 or rf == 5) else (1.0 if (rf == 3 or rf == 7) else 0.0)
	elif on_ground and not ducking and not teetering and sin(anim_timer * 3.6) > 0.35:
		bob_y = 1.0
	elif teetering:
		bob_y = -1.0 if (int(floor(anim_timer * 7.0)) % 2 == 0) else 0.0

	var look_off_x := -float(facing) if looking_up else 0.0
	hair[0] = Vector2(float(x) + w * 0.5 - facing * 1.4 + look_off_x, float(y) + (2.5 if ducking else 0.2) + bob_y)

	var wind_x := active_wind_x * 1.4 if absf(active_wind_x) > 1.0 else float(game.room.get("wind_x", -12.0))
	var is_dash := (state == "dash" or state == "dream_dash" or state == "red_dash")
	var step_dist := 2.25 if is_dash else 1.85

	for i in range(1, hair.size()):
		var prev := hair[i - 1]
		var curr := hair[i]
		if is_dash:
			var target := prev - Vector2(dash_dir_x, dash_dir_y) * step_dist
			curr = curr.lerp(target, minf(1.0, 28.0 * dt))
		else:
			var wave := sin(anim_timer * (11.5 if running else 4.6) + i * 0.78)
			var flow_x := -facing * (46.0 if running else 20.0) + wind_x * 0.42
			var flow_y := (10.0 + wave * 18.0) if running else (26.0 + wave * 8.0)
			if not on_ground:
				flow_x += -vx * 0.26
				flow_y = 16.0 - vy * 0.18 + wave * 10.0
			elif teetering:
				flow_x += wave * 18.0
				flow_y = 14.0 + absf(wave) * 10.0
			curr.x += flow_x * dt
			curr.y += flow_y * dt

		var diff := curr - prev
		var d := diff.length()
		if d > step_dist:
			curr = prev + diff * (step_dist / d)
		hair[i] = curr

func get_hair_colors() -> Dictionary:
	if flash_timer > 0.0:
		return {"main": C.HAIR_WHITE, "light": C.HAIR_WHITE}
	if dashes >= 2:
		return {"main": C.HAIR_PINK, "light": C.HAIR_PINK_LIGHT}
	if dashes == 1:
		return {"main": C.HAIR_RED, "light": C.HAIR_RED_LIGHT}
	return {"main": C.HAIR_BLUE, "light": C.HAIR_BLUE_LIGHT}

func get_base_hair_color() -> Color:
	if dashes >= 2:
		return C.HAIR_PINK
	if dashes == 1:
		return C.HAIR_RED
	return C.HAIR_BLUE

# ---------------------------------------------------------------------------
# 1:1 原版 Celeste WindMove / StBoost / StRedDash / StDreamDash + DreamJump
# ---------------------------------------------------------------------------
func _apply_celeste_wind(dt: float, world, game) -> void:
	var base_wx: float = float(game.room.get("wind_force", 0.0))
	var base_wy: float = float(game.room.get("wind_force_y", 0.0))
	# 支持第 4 章阵风脉冲模式（入房即遇强风 -> 缓降平息窗口 -> 再起强风，雪花同步指示节奏！）
	var mult: float = 1.0
	if bool(game.room.get("wind_gust", false)):
		var cyc := fmod(game.room_time, 4.4)
		if cyc < 2.1:
			mult = 1.12
		elif cyc < 2.5:
			mult = lerpf(1.12, 0.22, (cyc - 2.1) / 0.4)
		elif cyc < 3.9:
			mult = 0.22
		else:
			mult = lerpf(0.22, 1.12, (cyc - 3.9) / 0.5)
	active_wind_x = base_wx * mult
	active_wind_y = base_wy * mult

	if state == "dash" or state == "dream_dash" or state == "boost" or state == "red_dash" or state == "dead" or state == "respawn" or game.transition_state != "none":
		return

	# 1. 水平风 (Player.cs WindMove):
	if absf(active_wind_x) > 0.01 and state != "climb":
		var wdir := C.sign_i(active_wind_x)
		# WindWallDistance = 3：背靠迎风侧实体墙 3px 内完全遮风，不被吹动！
		var sheltered: bool = not world.collide_solid(x - wdir * 3, y, w, h).is_empty()
		if not sheltered:
			var mx := active_wind_x * dt
			# DuckWindMult = 0.0：地面下蹲完全抵御狂风！
			if ducking and on_ground:
				mx = 0.0
			elif on_ground:
				mx *= 0.65 # 地面抓地阻力略大于滞空
			if absf(mx) > 0.0001:
				move_x(mx, world, Callable())

	# 2. 垂直风/上升气流 (Player.cs WindMove vertical):
	if absf(active_wind_y) > 0.01:
		if vy < 0.0 or not on_ground:
			var my := active_wind_y * dt
			if state == "climb":
				if my > 0.0 and climb_no_move_timer <= 0.0:
					my *= 0.4
				else:
					return
			move_y(my, world, Callable(), false)

func _update_boost(dt: float, inp: Dictionary, game) -> void:
	boost_timer -= dt
	# 气泡内按跳可立刻跳出（原版 Booster Jump，保留完整冲刺！）
	if float(inp["jump_buffer"]) > 0.0:
		if active_booster != null:
			active_booster.holding = false
			active_booster.respawn_timer = 1.0
			active_booster = null
		_normal_jump(inp, game)
		return
	# 0.25s 到期或主动按冲刺立即沿 8 向瞄准发射！
	var early_dash := float(inp["dash_buffer"]) > 0.0 and boost_timer < 0.21
	if boost_timer <= 0.0 or early_dash:
		if early_dash:
			game.consume_dash_buffer()
		_launch_from_booster(inp, game)

func _launch_from_booster(inp: Dictionary, game) -> void:
	var phys: Dictionary = game.phys
	var dx := float(inp["aim_x"])
	var dy := float(inp["aim_y"])
	if dx == 0.0 and dy == 0.0:
		dx = float(facing)
		dy = 0.0
	if dx != 0.0:
		facing = C.sign_i(dx)
	var dlen := maxf(0.0001, Vector2(dx, dy).length())
	dash_dir_x = dx / dlen
	dash_dir_y = dy / dlen
	var spd := float(phys["dash_speed"])
	vx = dash_dir_x * spd
	vy = dash_dir_y * spd
	if active_booster != null:
		active_booster.holding = false
		active_booster.respawn_timer = 1.0
		active_booster = null

	var cx := float(x) + w * 0.5
	var cy := float(y) + h * 0.5
	game.audio.play_sfx("booster_out", 0.02)
	game.shake(2.2, 0.10)
	game.rumble(0.35, 0.18, 0.10)
	game.trigger_dash_ripple(cx, cy, 0.020, 0.24)
	game.emit_shockwave(cx, cy, Color("#ff6b86") if boost_is_red else Color("#5cffb0"), 18.0, 0.16)
	game.emit_dash_burst(cx, cy, dash_dir_x, dash_dir_y, boost_is_red)

	if boost_is_red:
		state = "red_dash"
		dash_attack_timer = 0.25
		dash_trail_timer = 0.0
	else:
		# 绿气泡提供一次免费标准冲刺，保留玩家自身冲刺次数！
		state = "dash"
		dash_timer = float(phys["dash_time"])
		dash_attack_timer = dash_timer + 0.08
		dash_trail_timer = 0.0
		dash_cooldown_timer = 0.14

func _update_red_dash(dt: float, inp: Dictionary, world, game) -> void:
	dash_attack_timer = 0.12
	dash_trail_timer -= dt
	if dash_trail_timer <= 0.0:
		dash_trail_timer = 0.032
		game.emit_afterimage(self)
		game.emit_dash_trail(x + w * 0.5, y + h * 0.5, true)

	# 飞行途中按跳跃可蹬墙跳或直接脱出气泡飞行，按冲刺可直接接自己冲刺！
	if float(inp["jump_buffer"]) > 0.0:
		var wdist := int(game.phys["wall_jump_check_dist"])
		var rw := _check_wall(1, wdist, world)
		var lw := _check_wall(-1, wdist, world)
		if rw or lw:
			_wall_jump(-1 if rw else 1, inp, game)
			return
		game.consume_jump_buffer()
		state = "normal"
		vy = minf(vy, -75.0)
		return
	if float(inp["dash_buffer"]) > 0.0 and dashes > 0:
		game.consume_dash_buffer()
		_start_dash_freeze(game)
		return

	var hit_h := move_x(vx * dt, world, func(dir, hit): return _on_collide_h(dir, hit, world, game))
	if state != "red_dash":
		return
	var hit_v := move_y(vy * dt, world, func(dir, hit): return _on_collide_v(dir, hit, world, game), true)
	if state != "red_dash":
		return
	if hit_h or hit_v:
		state = "normal"
		game.shake(1.8, 0.08)

func _update_dream_dash(dt: float, inp: Dictionary, world, game) -> void:
	dream_dash_timer += dt
	dash_attack_timer = 0.10
	var spd := float(game.phys["dash_speed"])
	vx = dash_dir_x * spd
	vy = dash_dir_y * spd

	dash_trail_timer -= dt
	if dash_trail_timer <= 0.0:
		dash_trail_timer = 0.028
		game.emit_dream_trail(float(x) + w * 0.5, float(y) + h * 0.5)

	# 在梦境块内穿行，忽略 DreamBlock 本身碰撞
	move_x(vx * dt, world, Callable(), true)
	move_y(vy * dt, world, Callable(), true, true)

	# 检测是否已完全穿出所有 DreamBlock
	var still_in = world.find_overlapping_dream_block(x, y, w, h)
	if still_in == null and dream_dash_timer >= 0.025:
		# DreamDashEndWiggle = 5px：边缘轻微擦到墙角自动修正，若彻底穿进实墙则按原版判定阵亡！
		if not world.collide_solid(x, y, w, h).is_empty():
			var fixed := false
			for d in range(1, 6):
				for off in [Vector2i(0, -d), Vector2i(0, d), Vector2i(-d, 0), Vector2i(d, 0)]:
					if world.collide_solid(x + off.x, y + off.y, w, h).is_empty():
						x += off.x; y += off.y
						fixed = true
						break
				if fixed: break
			if not fixed:
				die(game)
				return

		state = "normal"
		refill_dash(game.phys)
		refill_stamina(game.phys)
		dash_cooldown_timer = 0.0
		dream_jump_grace = 0.11 # 6 帧原版 DreamJump 容错窗口！
		dream_exit_dir_x = dash_dir_x
		dream_exit_dir_y = dash_dir_y
		game.audio.play_sfx("dream_exit", 0.03)
		game.emit_dream_burst(float(x) + w * 0.5, float(y) + h * 0.5)

		# 若穿出瞬间已缓存跳跃，直接爆发 DreamJump！
		if float(inp["jump_buffer"]) > 0.0:
			_dream_jump(inp, game)
		else:
			vx = dash_dir_x * float(game.phys["end_dash_speed"])
			vy = dash_dir_y * float(game.phys["end_dash_speed"]) * (0.75 if dash_dir_y < 0.0 else 1.0)

func _dream_jump(inp: Dictionary, game) -> void:
	var phys: Dictionary = game.phys
	game.consume_jump_buffer()
	dream_jump_grace = 0.0
	jump_grace_timer = 0.0
	auto_jump = false
	state = "normal"
	var dx := C.sign_i(dream_exit_dir_x)
	if dx != 0:
		facing = dx
		vx = float(dx) * 268.0
		vy = float(phys["jump_speed"]) # -105
		var_jump_timer = 0.22
		scale_x = 1.42; scale_y = 0.65
	else:
		vx = float(int(inp["move_x"])) * 110.0
		vy = -142.0 # 垂直穿出梦境顶面触发超高 DreamJump！
		var_jump_timer = 0.24
		scale_x = 0.60; scale_y = 1.48
	var_jump_speed = vy
	game.audio.play_sfx("super_jump", 0.02)
	game.rumble(0.32, 0.18, 0.10)
	game.emit_dream_burst(float(x) + w * 0.5, float(y) + h * 0.5)
	game.trigger_tech_banner("DREAM JUMP! (梦境飞跃)")
