# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name GameEntities
extends RefCounted

# 全部原版机关实体与动态 Solid 平台（严格 1px 整数步进与动量传递 LiftBoost！）
const C = preload("res://scripts/constants.gd")

class SolidEntity extends RefCounted:
	var x: int = 0
	var y: int = 0
	var w: int = 8
	var h: int = 8
	var x_rem: float = 0.0
	var y_rem: float = 0.0
	var collidable: bool = true

	func _init(px: int, py: int, pw: int, ph: int) -> void:
		x = px
		y = py
		w = pw
		h = ph

	func overlaps_rect(rx: int, ry: int, rw: int, rh: int) -> bool:
		return collidable and C.rects_overlap(x, y, w, h, rx, ry, rw, rh)

	func on_player_touch(_side: String, _game) -> void:
		pass

	func on_dash_hit(_game) -> bool:
		return false

	func move_solid(dx: float, dy: float, world, actors: Array, lift_vx: float, lift_vy: float, game) -> void:
		x_rem += dx
		y_rem += dy
		var mx: int = roundi(x_rem)
		var my: int = roundi(y_rem)
		if mx == 0 and my == 0:
			return

		var riding: Array = []
		for a in actors:
			if a.is_riding(self):
				riding.append(a)

		collidable = false

		if mx != 0:
			x_rem -= float(mx)
			x += mx
			for a in actors:
				if C.rects_overlap(x, y, w, h, a.x, a.y, a.w, a.h):
					var push: int = (x + w - a.x) if mx > 0 else (x - (a.x + a.w))
					a.move_x(float(push), world, func(_dir, _hit): a.on_squish(game); return false)
					a.set_lift_boost(lift_vx, lift_vy, game.phys)
				elif riding.has(a):
					a.move_x(float(mx), world, Callable())
					a.set_lift_boost(lift_vx, lift_vy, game.phys)

		if my != 0:
			y_rem -= float(my)
			y += my
			for a in actors:
				if C.rects_overlap(x, y, w, h, a.x, a.y, a.w, a.h):
					var push_y: int = (y + h - a.y) if my > 0 else (y - (a.y + a.h))
					a.move_y(float(push_y), world, func(_dir, _hit): a.on_squish(game); return false, true)
					a.set_lift_boost(lift_vx, lift_vy, game.phys)
				elif riding.has(a):
					a.move_y(float(my), world, Callable(), true)
					a.set_lift_boost(lift_vx, lift_vy, game.phys)

		collidable = true


class Spike extends RefCounted:
	var kind: String = "spike"
	var dir: String = "up"
	var length: int = 1
	var x: int
	var y: int
	var w: int
	var h: int
	var hx: int
	var hy: int
	var hw: int
	var hh: int

	func _init(tx: int, ty: int, length_tiles: int, p_dir: String = "up") -> void:
		dir = p_dir
		length = maxi(1, length_tiles)
		var ts := C.TILE_SIZE
		if dir == "up":
			x = tx * ts; y = ty * ts + 3; w = length * ts; h = 5
			hx = x + 1; hy = y + 2; hw = w - 2; hh = 3
		elif dir == "down":
			x = tx * ts; y = ty * ts; w = length * ts; h = 5
			hx = x + 1; hy = y; hw = w - 2; hh = 3
		elif dir == "left":
			x = tx * ts + 3; y = ty * ts; w = 5; h = length * ts
			hx = x + 2; hy = y + 1; hw = 3; hh = h - 2
		else:
			x = tx * ts; y = ty * ts; w = 5; h = length * ts
			hx = x; hy = y + 1; hw = 3; hh = h - 2

	func update(_dt: float, game) -> void:
		var p = game.player
		if p.state == "dead" or p.state == "respawn" or p.state == "dream_dash":
			return
		var hb: Rect2i = p.get_hurtbox()
		if not C.rects_overlap(hb.position.x, hb.position.y, hb.size.x, hb.size.y, hx, hy, hw, hh):
			return
		if dir == "up" and p.vy < -15.0: return
		if dir == "down" and p.vy > 15.0: return
		if dir == "left" and p.vx < -15.0: return
		if dir == "right" and p.vx > 15.0: return
		p.die(game)

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(hx, hy, hw, hh), "color": Color("#ff3b5c")}


class DashCrystal extends RefCounted:
	var kind: String = "crystal"
	var cx: float
	var cy: float
	var two_dash: bool = false
	var respawn_timer: float = 0.0
	var flash_timer: float = 0.0
	var phase: float = 0.0

	func _init(tx: int, ty: int, p_two_dash: bool = false) -> void:
		cx = tx * C.TILE_SIZE + 4.0
		cy = ty * C.TILE_SIZE + 4.0
		two_dash = p_two_dash
		phase = randf() * TAU

	func reset() -> void:
		respawn_timer = 0.0
		flash_timer = 0.0

	func update(dt: float, game) -> void:
		phase += dt * 4.0
		if flash_timer > 0.0:
			flash_timer = maxf(0.0, flash_timer - dt)
		if respawn_timer > 0.0:
			respawn_timer = maxf(0.0, respawn_timer - dt)
			if respawn_timer <= 0.0:
				flash_timer = 0.16
				game.audio.play_sfx("pink_crystal_return" if two_dash else "crystal_return", 0.04)
			return
		var p = game.player
		if p.state == "dead" or p.state == "respawn":
			return
		if C.rects_overlap(p.x, p.y, p.w, p.h, cx - 6.0, cy - 6.0, 12.0, 12.0):
			var target_d: int = 2 if two_dash else int(game.phys["max_dashes"])
			if p.dashes < target_d or p.stamina < float(game.phys["climb_max_stamina"]) * 0.85:
				if two_dash:
					p.dashes = maxi(p.dashes, 2)
					p.flash_timer = 0.16
				else:
					p.refill_dash(game.phys)
				p.refill_stamina(game.phys)
				respawn_timer = 2.5
				game.freeze(0.045)
				game.shake(1.6 if two_dash else 1.4, 0.08)
				game.rumble(0.26 if two_dash else 0.22, 0.10, 0.08)
				game.audio.play_sfx("pink_crystal" if two_dash else "crystal")
				game.emit_crystal_burst(cx, cy, Color("#ff78eb") if two_dash else Color("#2be39c"))

	func get_light() -> Dictionary:
		if respawn_timer > 0.0:
			return {}
		if two_dash:
			return {"x": cx, "y": cy, "radius": 32.0, "color": Color("#ff78eb"), "energy": 0.80}
		return {"x": cx, "y": cy, "radius": 28.0, "color": Color("#54ffae"), "energy": 0.72}

	func get_debug_rect() -> Dictionary:
		if respawn_timer > 0.0:
			return {}
		return {"rect": Rect2(cx - 6, cy - 6, 12, 12), "color": Color("#ff78eb") if two_dash else Color("#4df59e")}


class Spring extends RefCounted:
	var kind: String = "spring"
	var dir: String = "up"
	var x: int
	var y: int
	var w: int
	var h: int
	var bounce_timer: float = 0.0
	var cooldown: float = 0.0

	func _init(tx: int, ty: int, p_dir: String = "up") -> void:
		dir = p_dir
		var ts := C.TILE_SIZE
		if dir == "up":
			x = tx * ts - 4; y = ty * ts + 2; w = 16; h = 6
		elif dir == "right":
			x = tx * ts; y = ty * ts - 4; w = 6; h = 16
		else:
			x = tx * ts + 2; y = ty * ts - 4; w = 6; h = 16

	func update(dt: float, game) -> void:
		if bounce_timer > 0.0:
			bounce_timer = maxf(0.0, bounce_timer - dt)
		if cooldown > 0.0:
			cooldown = maxf(0.0, cooldown - dt)
		var p = game.player
		if p.state == "dead" or p.state == "respawn" or cooldown > 0.0:
			return
		if C.rects_overlap(p.x, p.y, p.w, p.h, x, y, w, h):
			# 1:1 原版 Spring.cs 触发方向过滤：避免起跳路过弹簧边缘被强行吸走！
			if dir == "up" and p.vy < 0.0:
				return
			if dir == "right" and p.vx > 0.0:
				return
			if dir == "left" and p.vx < 0.0:
				return
			var fx: float = float(x + w) if dir == "right" else float(x)
			var fy: float = float(y + 1)
			p.bounce_from_spring(dir, game, fx, fy)
			bounce_timer = 0.34
			cooldown = 0.14

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(x, y, w, h), "color": Color("#ff5277")}


class CrumbleBlock extends SolidEntity:
	var kind: String = "crumble"
	var state: String = "idle" # "idle" | "shaking" | "gone"
	var timer: float = 0.0
	var shake_x: float = 0.0
	var shake_y: float = 0.0
	var debris_timer: float = 0.0

	func _init(tx: int, ty: int, w_tiles: int = 2, h_tiles: int = 1) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(1, w_tiles) * C.TILE_SIZE, maxi(1, h_tiles) * C.TILE_SIZE)

	func reset() -> void:
		state = "idle"
		timer = 0.0
		collidable = true
		shake_x = 0.0
		shake_y = 0.0

	func on_player_touch(_side: String, game) -> void:
		if state == "idle":
			state = "shaking"
			timer = 0.56
			debris_timer = 0.0
			game.audio.play_sfx("crumble_shake")

	func update(dt: float, game) -> void:
		if state == "shaking":
			timer -= dt
			shake_x = randf_range(-1.1, 1.1)
			shake_y = randf_range(-0.7, 0.7)
			debris_timer -= dt
			if debris_timer <= 0.0:
				debris_timer = 0.1
				game.emit_rock_debris(float(x), float(y) + h * 0.5, float(w), h * 0.5, 2)
			if timer <= 0.0:
				state = "gone"
				collidable = false
				timer = 2.0
				shake_x = 0.0
				shake_y = 0.0
				game.audio.play_sfx("crumble_break")
				game.rumble(0.25, 0.12, 0.10)
				game.emit_rock_debris(float(x), float(y), float(w), float(h), 14)
		elif state == "gone":
			timer -= dt
			if timer <= 0.0:
				var p = game.player
				if not C.rects_overlap(x, y, w, h, p.x, p.y, p.w, p.h):
					state = "idle"
					collidable = true

	func get_debug_rect() -> Dictionary:
		if not collidable:
			return {}
		return {"rect": Rect2(x, y, w, h), "color": Color("#d49a6a")}


class FallingBlock extends SolidEntity:
	# 1:1 原版第一章《遗忘都市》巨石坠落块 (FallingBlock)：踩顶或抓侧壁触发 0.40s 剧烈震动，随后轰然坠落至下方实体地形停止！
	var kind: String = "falling"
	var start_x: int
	var start_y: int
	var state: String = "idle" # "idle" | "shaking" | "falling" | "landed"
	var timer: float = 0.0
	var vy: float = 0.0
	var fall_rem: float = 0.0
	var debris_timer: float = 0.0
	var shake_x: float = 0.0
	var shake_y: float = 0.0

	func _init(tx: int, ty: int, w_tiles: int = 3, h_tiles: int = 2) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(2, w_tiles) * C.TILE_SIZE, maxi(2, h_tiles) * C.TILE_SIZE)
		start_x = x
		start_y = y

	func reset() -> void:
		x = start_x
		y = start_y
		x_rem = 0.0
		y_rem = 0.0
		fall_rem = 0.0
		vy = 0.0
		state = "idle"
		timer = 0.0
		debris_timer = 0.0
		shake_x = 0.0
		shake_y = 0.0
		collidable = true

	func trigger(game) -> void:
		if state != "idle":
			return
		state = "shaking"
		timer = 0.40
		debris_timer = 0.0
		game.audio.play_sfx("crumble_shake", 0.04)
		game.shake(1.3, 0.14)
		game.emit_rock_debris(float(x), float(y + h - 2), float(w), 3.0, 5)

	func on_player_touch(_side: String, game) -> void:
		if state == "idle":
			trigger(game)

	func update(dt: float, game) -> void:
		var p = game.player
		if state == "idle" and p.state != "dead" and p.state != "respawn":
			# 踩在顶面或抓在左右任一侧壁立即触发坠落
			if p.state == "climb" and overlaps_rect(p.x + p.facing, p.y, p.w, p.h):
				trigger(game)
			elif p.on_ground and overlaps_rect(p.x, p.y + 1, p.w, p.h):
				trigger(game)

		if state == "shaking":
			timer -= dt
			shake_x = randf_range(-1.3, 1.3)
			shake_y = randf_range(-0.6, 0.6)
			debris_timer -= dt
			if debris_timer <= 0.0:
				debris_timer = 0.09
				game.emit_rock_debris(float(x), float(y + h - 2), float(w), 3.0, 3)
			if timer <= 0.0:
				state = "falling"
				vy = 0.0
				fall_rem = 0.0
				shake_x = 0.0
				shake_y = 0.0
		elif state == "falling":
			vy = C.approach(vy, 160.0, 500.0 * dt)
			fall_rem += vy * dt
			var step_y := roundi(fall_rem)
			if step_y > 0:
				fall_rem -= float(step_y)
				var hit_floor := false
				for _i in range(step_y):
					if not game.world.collide_solid(x, y + 1, w, h, self).is_empty():
						hit_floor = true
						break
					move_solid(0.0, 1.0, game.world, [p], 0.0, vy, game)
					if y > game.room_px_h + 16:
						state = "landed"
						collidable = false
						vy = 0.0
						return
				if hit_floor:
					state = "landed"
					vy = 0.0
					fall_rem = 0.0
					game.audio.play_sfx("gate_finish", 0.03)
					game.shake(2.8, 0.18)
					game.rumble(0.40, 0.24, 0.14)
					game.emit_dust(x + w * 0.5, float(y + h), 10, "land")
					game.emit_rock_debris(float(x), float(y + h - 4), float(w), 4.0, 10)

	func get_debug_rect() -> Dictionary:
		if not collidable:
			return {}
		return {"rect": Rect2(x, y, w, h), "color": Color("#ffa366") if state != "idle" else Color("#9ca8cc")}


class DashBlock extends SolidEntity:
	var kind: String = "dashblock"
	var broken: bool = false

	func _init(tx: int, ty: int, w_tiles: int = 2, h_tiles: int = 2) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(1, w_tiles) * C.TILE_SIZE, maxi(1, h_tiles) * C.TILE_SIZE)

	func reset() -> void:
		broken = false
		collidable = true

	func on_dash_hit(game) -> bool:
		if broken:
			return false
		broken = true
		collidable = false
		game.freeze(0.055)
		game.shake(3.4, 0.16)
		game.rumble(0.55, 0.35, 0.16)
		game.audio.play_sfx("break_wall")
		game.audio.play_sfx("secret", 0.01)
		game.emit_stone_debris(float(x), float(y), float(w), float(h), 22)
		game.emit_dust(x + w * 0.5, y + h * 0.5, 8, "land")
		return true

	func get_debug_rect() -> Dictionary:
		if broken:
			return {}
		return {"rect": Rect2(x, y, w, h), "color": Color("#6ee0ff")}


class ZipMover extends SolidEntity:
	var kind: String = "zip"
	var start_x: int
	var start_y: int
	var target_x: int
	var target_y: int
	var spikes: Array = []
	var state: String = "idle" # "idle" | "windup" | "going" | "wait" | "returning"
	var timer: float = 0.0
	var percent: float = 0.0
	var shake_x: float = 0.0
	var shake_y: float = 0.0

	func _init(tx: int, ty: int, w_tiles: int, h_tiles: int, ttx: int, tty: int, p_spikes: Array) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(1, w_tiles) * C.TILE_SIZE, maxi(1, h_tiles) * C.TILE_SIZE)
		start_x = x
		start_y = y
		target_x = ttx * C.TILE_SIZE
		target_y = tty * C.TILE_SIZE
		spikes = p_spikes.duplicate()

	func reset() -> void:
		x = start_x
		y = start_y
		x_rem = 0.0
		y_rem = 0.0
		state = "idle"
		timer = 0.0
		percent = 0.0
		shake_x = 0.0
		shake_y = 0.0
		collidable = true

	func on_player_touch(_side: String, game) -> void:
		if state == "idle":
			state = "windup"
			timer = 0.08
			game.audio.play_sfx("zip_start")

	func _check_attached_spikes(game) -> void:
		if spikes.is_empty():
			return
		var p = game.player
		if p.state == "dead" or p.state == "respawn":
			return
		var hb: Rect2i = p.get_hurtbox()
		for side in spikes:
			if side == "top":
				if C.rects_overlap(hb.position.x, hb.position.y, hb.size.x, hb.size.y, x + 1, y - 3, w - 2, 3):
					if p.vy >= -15.0:
						p.die(game)
			elif side == "bottom":
				if C.rects_overlap(hb.position.x, hb.position.y, hb.size.x, hb.size.y, x + 1, y + h, w - 2, 3):
					if p.vy <= 15.0:
						p.die(game)
			elif side == "left":
				if C.rects_overlap(hb.position.x, hb.position.y, hb.size.x, hb.size.y, x - 3, y + 1, 3, h - 2):
					if p.vx >= -15.0:
						p.die(game)
			elif side == "right":
				if C.rects_overlap(hb.position.x, hb.position.y, hb.size.x, hb.size.y, x + w, y + 1, 3, h - 2):
					if p.vx <= 15.0:
						p.die(game)

	func update(dt: float, game) -> void:
		var world = game.world
		var actors: Array = [game.player]

		if state == "windup":
			timer -= dt
			shake_x = randf_range(-1.0, 1.0)
			shake_y = randf_range(-1.0, 1.0)
			if timer <= 0.0:
				state = "going"
				timer = 0.0
				shake_x = 0.0
				shake_y = 0.0
		elif state == "going":
			var dur := 0.42
			var prev_p := percent
			timer += dt
			var t := clampf(timer / dur, 0.0, 1.0)
			percent = 1.0 - cos(t * PI * 0.5)
			var next_x := lerpf(float(start_x), float(target_x), percent)
			var next_y := lerpf(float(start_y), float(target_y), percent)
			var dx := next_x - (float(x) + x_rem)
			var dy := next_y - (float(y) + y_rem)
			var dp := (percent - prev_p) / maxf(dt, 0.001)
			var lvx := float(target_x - start_x) * dp
			var lvy := float(target_y - start_y) * dp
			move_solid(dx, dy, world, actors, lvx, lvy, game)
			if t >= 1.0:
				state = "wait"
				timer = 0.55
				game.audio.play_sfx("zip_impact")
				game.shake(2.2, 0.11)
				game.rumble(0.42, 0.20, 0.12)
				game.emit_dust(x + w * 0.5, y + h * 0.5, 8, "land")
		elif state == "wait":
			timer -= dt
			if timer <= 0.0:
				state = "returning"
				timer = 0.0
				game.audio.play_sfx("zip_return", 0.03)
		elif state == "returning":
			var dur := 1.45
			timer += dt
			var t := clampf(timer / dur, 0.0, 1.0)
			var eased := (2.0 * t * t) if t < 0.5 else (1.0 - pow(-2.0 * t + 2.0, 2.0) * 0.5)
			percent = 1.0 - eased
			var next_x := lerpf(float(start_x), float(target_x), percent)
			var next_y := lerpf(float(start_y), float(target_y), percent)
			var dx := next_x - (float(x) + x_rem)
			var dy := next_y - (float(y) + y_rem)
			move_solid(dx, dy, world, actors, 0.0, 0.0, game)
			if t >= 1.0:
				state = "idle"
				percent = 0.0

		_check_attached_spikes(game)

	func get_light() -> Dictionary:
		var cx := x + w * 0.5
		var cy := float(y) + 3.0
		if state == "going" or state == "windup":
			return {"x": cx, "y": cy, "radius": 28.0, "color": Color("#45ff9a"), "energy": 0.78}
		if state == "wait" or state == "returning":
			return {"x": cx, "y": cy, "radius": 24.0, "color": Color("#ffcf42"), "energy": 0.65}
		return {"x": cx, "y": cy, "radius": 22.0, "color": Color("#ff3859"), "energy": 0.62}

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(x, y, w, h), "color": Color("#4dff9b")}


class Strawberry extends RefCounted:
	var kind: String = "berry"
	var id: String
	var home_x: float
	var home_y: float
	var x: float
	var y: float
	var winged: bool = false
	var state: String = "idle" # "idle" | "following" | "collected" | "fleeing"
	var phase: float = 0.0
	var safe_ground_timer: float = 0.0
	var flee_vy: float = 0.0
	var sparkle_timer: float = 0.0

	func _init(p_id: String, tx: int, ty: int, p_winged: bool = false) -> void:
		id = p_id
		home_x = tx * C.TILE_SIZE + 4.0
		home_y = ty * C.TILE_SIZE + 4.0
		x = home_x
		y = home_y
		winged = p_winged
		phase = randf() * TAU

	func reset_for_retry() -> void:
		if state != "collected":
			state = "idle"
			x = home_x
			y = home_y
			safe_ground_timer = 0.0
			flee_vy = 0.0

	func on_player_dash(game) -> void:
		if winged and state == "idle":
			state = "fleeing"
			flee_vy = -20.0
			game.audio.play_sfx("berry_flee")

	func update(dt: float, game) -> void:
		phase += dt * 4.5
		if state == "collected":
			return
		if state == "fleeing":
			flee_vy -= 260.0 * dt
			y += flee_vy * dt
			x += sin(phase * 3.0) * 28.0 * dt
			return

		var p = game.player
		if p.state == "dead" or p.state == "respawn":
			if state == "following":
				state = "idle"
				safe_ground_timer = 0.0
			x = lerpf(x, home_x, minf(1.0, 10.0 * dt))
			y = lerpf(y, home_y, minf(1.0, 10.0 * dt))
			return

		sparkle_timer -= dt
		if sparkle_timer <= 0.0:
			sparkle_timer = 0.42
			var col := Color("#88e6ff") if game.is_berry_saved(id) else Color("#ffd5df")
			game.emit_sparkle(x, y, col)

		if state == "idle":
			x = lerpf(x, home_x, minf(1.0, 8.0 * dt))
			y = lerpf(y, home_y + sin(phase) * 2.0, minf(1.0, 10.0 * dt))
			if C.rects_overlap(p.x, p.y, p.w, p.h, x - 6.0, y - 6.0, 12.0, 12.0):
				state = "following"
				safe_ground_timer = 0.0
				game.audio.play_sfx("berry_touch")
				game.emit_sparkle(x, y, Color.WHITE)
		elif state == "following":
			var target_x: float = p.x + p.w * 0.5 - p.facing * 12.0
			var target_y: float = p.y - 2.0 + sin(phase * 1.4) * 2.0
			x = lerpf(x, target_x, minf(1.0, 9.0 * dt))
			y = lerpf(y, target_y, minf(1.0, 9.0 * dt))
			var ground_hit: Dictionary = game.world.collide_ground(p.x, p.y, p.w, p.h) if p.on_ground else {}
			var on_unsafe: bool = (not ground_hit.is_empty() and ground_hit.get("type") == "solid" and ground_hit.get("solid") is CrumbleBlock)
			if p.on_ground and not on_unsafe:
				safe_ground_timer += dt
				if safe_ground_timer >= 0.16:
					state = "collected"
					game.collect_berry(id, x, y)
			else:
				safe_ground_timer = 0.0

	func get_light() -> Dictionary:
		if state == "collected" or state == "fleeing":
			return {}
		return {"x": x, "y": y, "radius": 24.0, "color": Color("#ff4162"), "energy": 0.65}


class Signpost extends RefCounted:
	var kind: String = "sign"
	var x: int
	var y: int
	var speaker: String
	var text: String
	var dialog: Array = []
	var player_near: bool = false

	func _init(tx: int, ty: int, p_speaker: String, p_text: String, p_dialog: Array = []) -> void:
		x = tx * C.TILE_SIZE
		y = ty * C.TILE_SIZE - 4
		speaker = p_speaker
		text = p_text
		dialog = p_dialog

	func update(_dt: float, game) -> void:
		var p = game.player
		player_near = (p.state == "normal" and C.rects_overlap(p.x, p.y, p.w, p.h, x - 8, y - 4, 24, 18))
		# 原版 TalkComponent 设计：仅使用独立交互键 (E / F / Enter / 手柄Y)，绝不与上键/跳跃冲突！
		if player_near and game.just_pressed_interact and p.on_ground and absf(p.vx) < 48.0 and not game.dialog_open and not game.cutscene_active:
			if not dialog.is_empty():
				game.open_dialog_sequence(dialog)
			else:
				game.open_dialog_sequence([{"speaker": speaker, "portrait": "signpost", "text": text}])


class Campfire extends RefCounted:
	var kind: String = "campfire"
	var x: float
	var y: float
	var spark_timer: float = 0.0

	func _init(tx: int, ty: int) -> void:
		x = tx * C.TILE_SIZE + 4.0
		y = ty * C.TILE_SIZE + 8.0

	func update(dt: float, game) -> void:
		spark_timer -= dt
		if spark_timer <= 0.0:
			spark_timer = 0.13
			game.emit_campfire_spark(x, y - 4.0)

	func get_light(time: float) -> Dictionary:
		return {
			"x": x,
			"y": y - 5.0,
			"radius": 52.0 + sin(time * 10.0) * 3.5,
			"color": Color("#ff9842"),
			"energy": 0.92 + sin(time * 14.0) * 0.08
		}


class SummitMonument extends RefCounted:
	var kind: String = "summit"
	var x: int
	var y: int
	var w: int = 18
	var h: int = 26
	var triggered: bool = false

	func _init(tx: int, ty: int) -> void:
		x = tx * C.TILE_SIZE
		y = ty * C.TILE_SIZE - 18

	func reset() -> void:
		triggered = false

	func update(_dt: float, game) -> void:
		if triggered or game.player.state == "dead":
			return
		var p = game.player
		if C.rects_overlap(p.x, p.y, p.w, p.h, x - 4, y, w + 8, h):
			triggered = true
			game.trigger_victory()

	func get_light(time: float) -> Dictionary:
		return {
			"x": x + 9.0,
			"y": y + 8.0,
			"radius": 56.0 + sin(time * 3.0) * 4.0,
			"color": Color("#ffd76e"),
			"energy": 0.85
		}


class BlueBird extends RefCounted:
	var kind: String = "bird"
	var home_x: float
	var home_y: float
	var init_facing: int = 1
	var x: float
	var y: float
	var vx: float = 0.0
	var vy: float = 0.0
	var facing: int = 1
	var state: String = "perched" # "perched" | "flying" | "gone"
	var timer: float = 0.0
	var peck: bool = false
	var hop_offset: int = 0
	var wing_timer: float = 0.0

	func _init(tx: int, ty: int, p_facing: int = 1) -> void:
		home_x = tx * C.TILE_SIZE + 4.0
		home_y = ty * C.TILE_SIZE + 6.0
		init_facing = p_facing
		reset()

	func reset() -> void:
		x = home_x
		y = home_y
		vx = 0.0
		vy = 0.0
		facing = init_facing
		state = "perched"
		timer = randf() * 2.5
		peck = false
		hop_offset = 0
		wing_timer = 0.0

	func on_player_dash(game) -> void:
		if state != "perched":
			return
		var p = game.player
		if Vector2(p.x + 4.0 - x, p.y + 5.0 - y).length() < 76.0:
			_startle(p, game)

	func _startle(p, game) -> void:
		state = "flying"
		var away := 1 if x >= float(p.x) else -1
		facing = away
		vx = away * randf_range(56.0, 74.0)
		vy = -randf_range(52.0, 66.0)
		wing_timer = 0.0
		game.audio.play_sfx("bird_flap")
		game.emit_dust(x, y + 1.0, 3, "run")

	func update(dt: float, game) -> void:
		if state == "gone":
			return
		var p = game.player
		if state == "perched":
			timer += dt
			var cyc := fmod(timer, 3.2)
			peck = (cyc > 1.8 and cyc < 2.2)
			hop_offset = -1 if (cyc > 2.7 and cyc < 2.9) else 0
			if p.state != "dead":
				if Vector2(p.x + 4.0 - x, p.y + 5.0 - y).length() < 42.0:
					_startle(p, game)
		elif state == "flying":
			wing_timer += dt
			x += vx * dt
			y += (vy + sin(wing_timer * 18.0) * 14.0) * dt
			vy -= 26.0 * dt
			if x < -24.0 or x > float(game.room_px_w) + 24.0 or y < -28.0:
				state = "gone"


class Checkpoint extends RefCounted:
	var kind: String = "checkpoint"
	var tx: int
	var ty: int
	var x: float
	var y: float
	var activated: bool = false
	var flash_timer: float = 0.0
	var sparkle_timer: float = 0.0

	func _init(p_tx: int, p_ty: int) -> void:
		tx = p_tx
		ty = p_ty
		x = p_tx * C.TILE_SIZE + 4.0
		y = p_ty * C.TILE_SIZE + 8.0

	func update(dt: float, game) -> void:
		if flash_timer > 0.0:
			flash_timer = maxf(0.0, flash_timer - dt)
		if activated:
			sparkle_timer -= dt
			if sparkle_timer <= 0.0:
				sparkle_timer = 0.55
				game.emit_sparkle(x, y - 12.0, Color("#a6f6ff"))
			return
		var p = game.player
		if p.state == "dead" or p.state == "respawn":
			return
		if C.rects_overlap(p.x, p.y, p.w, p.h, x - 14.0, y - 24.0, 28.0, 26.0):
			activated = true
			flash_timer = 0.35
			game.activate_checkpoint(self)

	func get_light(time: float) -> Dictionary:
		if activated:
			var boost := 1.0 + flash_timer * 2.2
			return {
				"x": x,
				"y": y - 12.0,
				"radius": (44.0 + sin(time * 5.0) * 3.0) * boost,
				"color": Color("#7cf4ff"),
				"energy": 0.90 + flash_timer * 1.1
			}
		return {
			"x": x,
			"y": y - 12.0,
			"radius": 22.0 + sin(time * 3.0) * 2.0,
			"color": Color("#6e8cff"),
			"energy": 0.38
		}


class DreamBlock extends SolidEntity:
	var kind: String = "dreamblock"
	var wobble_timer: float = 0.0
	var stars: Array = []

	func _init(tx: int, ty: int, w_tiles: int, h_tiles: int) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(2, w_tiles) * C.TILE_SIZE, maxi(2, h_tiles) * C.TILE_SIZE)
		var star_cols: Array[Color] = [
			Color("#ff73b9"), Color("#5ce1ff"), Color("#ffe066"),
			Color("#6ef59a"), Color("#ffffff"), Color("#c38cff")
		]
		var cnt := maxi(6, int((w * h) / 72))
		for i in range(cnt):
			stars.append({
				"x": float((i * 37 + tx * 13 + 5) % maxi(4, w - 4)) + 2.0,
				"y": float((i * 23 + ty * 17 + 3) % maxi(4, h - 4)) + 2.0,
				"layer": i % 3,
				"color": star_cols[i % star_cols.size()],
				"phase": float(i) * 0.9
			})

	func trigger_wobble() -> void:
		wobble_timer = 0.35

	func update(dt: float, _game) -> void:
		if wobble_timer > 0.0:
			wobble_timer = maxf(0.0, wobble_timer - dt)

	func get_light() -> Dictionary:
		return {"x": x + w * 0.5, "y": y + h * 0.5, "radius": maxf(float(w), float(h)) * 0.72, "color": Color("#8e78ff"), "energy": 0.36}

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(x, y, w, h), "color": Color("#c88cff")}


class Booster extends RefCounted:
	var kind: String = "booster"
	var cx: float
	var cy: float
	var is_red: bool = false
	var respawn_timer: float = 0.0
	var phase: float = 0.0
	var holding: bool = false

	func _init(tx: int, ty: int, p_red: bool = false) -> void:
		cx = tx * C.TILE_SIZE + 4.0
		cy = ty * C.TILE_SIZE + 4.0
		is_red = p_red
		phase = randf() * TAU

	func reset() -> void:
		respawn_timer = 0.0
		holding = false

	func update(dt: float, game) -> void:
		phase += dt * 5.0
		if respawn_timer > 0.0:
			respawn_timer = maxf(0.0, respawn_timer - dt)
			return
		if holding:
			return
		var p = game.player
		if p.state == "dead" or p.state == "respawn" or p.state == "boost":
			return
		if C.rects_overlap(p.x, p.y, p.w, p.h, cx - 7.0, cy - 7.0, 14.0, 14.0):
			holding = true
			p.enter_booster(self, game)

	func get_light() -> Dictionary:
		if respawn_timer > 0.0:
			return {}
		return {
			"x": cx, "y": cy,
			"radius": 30.0,
			"color": Color("#ff4769") if is_red else Color("#3cf5a0"),
			"energy": 0.78 if holding else 0.58
		}

	func get_debug_rect() -> Dictionary:
		if respawn_timer > 0.0:
			return {}
		return {"rect": Rect2(cx - 7, cy - 7, 14, 14), "color": Color("#ff5c78") if is_red else Color("#3cf5a0")}


class TouchSwitch extends RefCounted:
	var kind: String = "switch"
	var cx: float
	var cy: float
	var activated: bool = false
	var locked_by_checkpoint: bool = false
	var flash_timer: float = 0.0
	var phase: float = 0.0

	func _init(tx: int, ty: int) -> void:
		cx = tx * C.TILE_SIZE + 4.0
		cy = ty * C.TILE_SIZE + 4.0
		phase = randf() * TAU

	func reset() -> void:
		if locked_by_checkpoint:
			activated = true
			flash_timer = 0.0
			return
		activated = false
		flash_timer = 0.0

	func update(dt: float, game) -> void:
		phase += dt * (7.0 if activated else 3.2)
		if flash_timer > 0.0:
			flash_timer = maxf(0.0, flash_timer - dt)
		if activated:
			return
		var p = game.player
		if p.state == "dead" or p.state == "respawn":
			return
		if C.rects_overlap(p.x, p.y, p.w, p.h, cx - 7.0, cy - 7.0, 14.0, 14.0):
			activated = true
			flash_timer = 0.35
			game.on_touch_switch_activated(self)

	func get_light(time: float) -> Dictionary:
		return {
			"x": cx, "y": cy,
			"radius": 32.0 + sin(time * 5.0) * 2.5 if activated else 24.0,
			"color": Color("#5cffbf") if activated else Color("#ffd15c"),
			"energy": 0.85 if activated else 0.55
		}

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(cx - 7, cy - 7, 14, 14), "color": Color("#5cffbf") if activated else Color("#ffd15c")}


class SwitchGate extends SolidEntity:
	var kind: String = "switchgate"
	var start_x: int
	var start_y: int
	var target_x: int
	var target_y: int
	var state: String = "idle" # "idle" | "shaking" | "moving" | "open"
	var locked_by_checkpoint: bool = false
	var timer: float = 0.0
	var shake_x: float = 0.0
	var shake_y: float = 0.0

	func _init(tx: int, ty: int, w_tiles: int, h_tiles: int, ttx: int, tty: int) -> void:
		super._init(tx * C.TILE_SIZE, ty * C.TILE_SIZE, maxi(1, w_tiles) * C.TILE_SIZE, maxi(1, h_tiles) * C.TILE_SIZE)
		start_x = x
		start_y = y
		target_x = ttx * C.TILE_SIZE
		target_y = tty * C.TILE_SIZE

	func reset() -> void:
		if locked_by_checkpoint:
			x = target_x
			y = target_y
			x_rem = 0.0
			y_rem = 0.0
			state = "open"
			timer = 0.0
			shake_x = 0.0
			shake_y = 0.0
			collidable = true
			return
		x = start_x
		y = start_y
		x_rem = 0.0
		y_rem = 0.0
		state = "idle"
		timer = 0.0
		shake_x = 0.0
		shake_y = 0.0
		collidable = true

	func trigger_open(game) -> void:
		if state != "idle":
			return
		state = "shaking"
		timer = 0.32
		game.audio.play_sfx("gate_open", 0.01)
		game.shake(2.0, 0.25)

	func update(dt: float, game) -> void:
		if state == "shaking":
			timer -= dt
			shake_x = randf_range(-1.2, 1.2)
			shake_y = randf_range(-1.0, 1.0)
			if timer <= 0.0:
				state = "moving"
				timer = 0.0
				shake_x = 0.0
				shake_y = 0.0
		elif state == "moving":
			var dur := 1.05
			var prev_t := clampf(timer / dur, 0.0, 1.0)
			timer += dt
			var t := clampf(timer / dur, 0.0, 1.0)
			var e0 := 1.0 - pow(1.0 - prev_t, 3.0)
			var e1 := 1.0 - pow(1.0 - t, 3.0)
			var nx := lerpf(float(start_x), float(target_x), e1)
			var ny := lerpf(float(start_y), float(target_y), e1)
			var dx := nx - (float(x) + x_rem)
			var dy := ny - (float(y) + y_rem)
			var dp := (e1 - e0) / maxf(dt, 0.001)
			move_solid(dx, dy, game.world, [game.player], float(target_x - start_x) * dp, float(target_y - start_y) * dp, game)
			if t >= 1.0:
				state = "open"
				game.audio.play_sfx("gate_finish", 0.01)
				game.shake(2.6, 0.14)
				game.emit_dust(x + w * 0.5, y + h * 0.5, 10, "land")

	func get_light() -> Dictionary:
		return {
			"x": x + w * 0.5, "y": y + h * 0.5,
			"radius": 28.0,
			"color": Color("#5cffbf") if state == "open" else Color("#ff8f5c"),
			"energy": 0.65 if state != "idle" else 0.38
		}

	func get_debug_rect() -> Dictionary:
		return {"rect": Rect2(x, y, w, h), "color": Color("#5cffbf") if state == "open" else Color("#ff8f5c")}
