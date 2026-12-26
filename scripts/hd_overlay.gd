# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name HDOverlay
extends Node2D

# 1280x720 高清合成层：冲刺/存档点官方 ring.png 冲击波、Renogare 飘字与 F1 判定框！
# 注：原版 Celeste DeathEffect 8 像素圆球已 1:1 移至 320x180 像素世界层 (world_view.gd) 渲染，彻底告别高清模糊光晕！
const C = preload("res://scripts/constants.gd")
const RS: float = float(C.RENDER_SCALE)

var game = null
var art = null
var font_renogare: Font = null

func setup(p_game, p_art, p_font: Font) -> void:
	game = p_game
	art = p_art
	font_renogare = p_font

func refresh() -> void:
	queue_redraw()

func _get_world_offset() -> Vector2:
	var cam_x: float = game.get_cam_x()
	var cam_y: float = game.get_cam_y()
	var ox: float = (roundf(game.shake_offset_x) - cam_x) * RS
	var oy: float = (roundf(game.shake_offset_y) - cam_y) * RS
	return Vector2(ox, oy)

func _draw() -> void:
	if game == null:
		return
	var offset := _get_world_offset()
	draw_set_transform(offset, 0.0, Vector2.ONE)

	# 1. 冲刺 / 存档点冲击波圆环（叠加官方 ring.png）
	var ring_tex: Texture2D = art.get_c64("ring") if art else null
	for sw in game.shockwaves:
		var alpha := clampf(float(sw["life"]) / float(sw["max_life"]), 0.0, 1.0)
		var pos := Vector2(float(sw["x"]) * RS, float(sw["y"]) * RS)
		var rad := float(sw["r"]) * RS
		var col: Color = sw["color"]
		col.a = alpha * 0.82
		if ring_tex:
			draw_texture_rect(ring_tex, Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0), false, col)
		draw_arc(pos, rad, 0.0, TAU, 36, col, 3.0, true)

	# 2. 草莓 1000 / CHECKPOINT 飘字（使用官方 Renogare 字体！）
	var use_font: Font = font_renogare if font_renogare else ThemeDB.fallback_font
	for ft in game.floating_texts:
		var alpha := clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
		var col: Color = ft["color"]
		col.a = alpha
		var txt := String(ft["text"])
		var box_w: float = maxf(64.0, float(txt.length()) * 18.0)
		var fpos := Vector2(roundf(float(ft["x"]) * RS) - box_w * 0.5, roundf(float(ft["y"]) * RS))
		var fsize: int = int(ft.get("size", 26))
		draw_string_outline(use_font, fpos, txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, fsize, 6, Color(0.047, 0.035, 0.078, alpha))
		draw_string(use_font, fpos, txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, fsize, col)

	# 3. 手感实验室调试碰撞箱 & 体力槽 (F1)
	if game.show_hitboxes:
		var p = game.player
		draw_rect(Rect2(p.x * RS + 1, p.y * RS + 1, p.w * RS - 2, p.h * RS - 2), Color("#39ff88"), false, 2.0)
		var hb: Rect2i = p.get_hurtbox()
		draw_rect(Rect2(hb.position.x * RS + 1, hb.position.y * RS + 1, hb.size.x * RS - 2, hb.size.y * RS - 2), Color("#ff3b5c"), false, 2.0)
		var pctr := Vector2((p.x + p.w * 0.5) * RS, (p.y + p.h * 0.5) * RS)
		draw_line(pctr, pctr + Vector2(p.vx * 0.12 * RS, p.vy * 0.12 * RS), Color("#ffd166"), 2.5)

		var sr := clampf(p.stamina / float(game.phys["climb_max_stamina"]), 0.0, 1.0)
		draw_rect(Rect2((p.x - 4) * RS, (p.y - 7) * RS, 16 * RS, 10), Color(0, 0, 0, 0.72))
		var scol := Color("#ff4769") if p.stamina < float(game.phys["climb_tired_threshold"]) else Color("#48e5ff")
		draw_rect(Rect2((p.x - 3) * RS, (p.y - 6) * RS, roundf(14.0 * RS * sr), 6), scol)

		for e in game.entities:
			if e.has_method("get_debug_rect"):
				var dr: Dictionary = e.get_debug_rect()
				if not dr.is_empty():
					var r: Rect2 = dr["rect"]
					draw_rect(Rect2(r.position.x * RS + 1, r.position.y * RS + 1, r.size.x * RS - 2, r.size.y * RS - 2), dr["color"], false, 2.0)
