# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name PixelArtLibrary
extends RefCounted

# 320x180 原生像素精灵图集 + 官方 Celeste 64 材质加载器 + 2D 径向点光源贴图工厂
const C = preload("res://scripts/constants.gd")
const C64_BASE: String = "res://assets/celeste64/Content/"

const C64_PATHS: Dictionary = {
	"sky_city": "Textures/Skyboxes/city.png",
	"girder_h": "Textures/girder_16.png",
	"girder_v": "Textures/girder_v_16.png",
	"wall_ruined_1": "Textures/wall_ruined_1.png",
	"wall_ruined_2": "Textures/wall_ruined_2.png",
	"wood": "Textures/wood_1.png",
	"wood_fragile": "Textures/wood_fragile.png",
	"big_decals": "Textures/big_decals_1.png",
	"dust0": "Sprites/dust_0.png",
	"dust1": "Sprites/dust_1.png",
	"dust2": "Sprites/dust_2.png",
	"dust3": "Sprites/dust_3.png",
	"dust4": "Sprites/dust_4.png",
	"ring": "Sprites/ring.png",
	"star": "Sprites/particle-star.png",
	"icon_berry": "Sprites/icon_strawberry.png",
	"icon_skull": "Sprites/icon_skull.png",
	"icon_watch": "Sprites/icon_stopwatch.png",
	"postcard_city": "Textures/Postcards/ForsakenCity.png"
}

const MADELINE_PAL: Dictionary = {
	"o": Color("#0c0914"),
	"s": Color("#f7d2b4"),
	"k": Color("#dba382"),
	"e": Color("#241529"),
	"j": Color("#2f52a8"),
	"l": Color("#5b8de8"),
	"d": Color("#1b2e6b"),
	"b": Color("#a85a32"),
	"m": Color("#d9854c"),
	"p": Color("#232747"),
	"w": Color("#d0e3f7"),
	"f": Color("#422c3d")
}

var c64_textures: Dictionary = {}
var player_frames: Dictionary = {}
var run_frames: Array[ImageTexture] = []
var zip_cog_frames: Array[ImageTexture] = []
var zip_inner_cog_frames: Array[ImageTexture] = []
var light_texture: ImageTexture
var soft_circle_tex: ImageTexture
var sky_city_transparent: ImageTexture
var moon_texture: ImageTexture

# 预烘焙着色瓦片源图（供 world_view 使用原生 C++ Image.blit_rect 零卡顿高速切房！）
var tinted_bg_w2: Image = null
var tinted_fg_w1: Image = null
var tinted_fg_w2: Image = null
var tinted_fg_girder: Image = null
var raw_wood_img: Image = null

func _init() -> void:
	_load_c64_assets()
	_bake_madeline_frames()
	_bake_zip_cogs()
	_bake_light_textures()
	_bake_transparent_city_sky()
	_bake_tinted_tile_sources()
	_bake_moon_texture()

func _load_c64_assets() -> void:
	for key in C64_PATHS.keys():
		var full_path: String = C64_BASE + C64_PATHS[key]
		if ResourceLoader.exists(full_path):
			var tex = load(full_path)
			if tex is Texture2D:
				c64_textures[key] = tex
				continue
		# 回退：即使尚未走 Editor import 也可直接读盘解码
		var abs_path := ProjectSettings.globalize_path(full_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img:
				c64_textures[key] = ImageTexture.create_from_image(img)

func get_c64(key: String) -> Texture2D:
	return c64_textures.get(key, null)

func load_portrait_texture(rel_path: String) -> Texture2D:
	var full := C64_BASE + "Faces/" + rel_path
	if ResourceLoader.exists(full):
		var t = load(full)
		if t is Texture2D:
			return t
	var abs_path := ProjectSettings.globalize_path(full)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img:
			return ImageTexture.create_from_image(img)
	return null

# 预处理官方 Skyboxes/city.png 中段全景 (1280x180, sy=384)：把纯黑夜空转为透明，让极光、星空与弯月自然透出！
func _bake_transparent_city_sky() -> void:
	var tex := get_c64("sky_city")
	if tex == null:
		return
	var src := tex.get_image()
	if src == null:
		return
	var crop := src.get_region(Rect2i(0, 384, 1280, 180))
	crop.convert(Image.FORMAT_RGBA8)
	for y in range(crop.get_height()):
		for x in range(crop.get_width()):
			var col := crop.get_pixel(x, y)
			if col.r < 0.02 and col.g < 0.02 and col.b < 0.02:
				crop.set_pixel(x, y, Color(0, 0, 0, 0))
	sky_city_transparent = ImageTexture.create_from_image(crop)

func _make_tinted_copy(tex: Texture2D, veil: Color) -> Image:
	if tex == null:
		return null
	var img: Image = tex.get_image().duplicate()
	img.convert(Image.FORMAT_RGBA8)
	var vc := Color(veil.r, veil.g, veil.b, 1.0)
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, c.lerp(vc, veil.a))
	return img

func _bake_tinted_tile_sources() -> void:
	tinted_bg_w2 = _make_tinted_copy(get_c64("wall_ruined_2"), Color(0.043, 0.047, 0.102, 0.68))
	tinted_fg_w1 = _make_tinted_copy(get_c64("wall_ruined_1"), Color(0.055, 0.059, 0.125, 0.30))
	tinted_fg_w2 = _make_tinted_copy(get_c64("wall_ruined_2"), Color(0.055, 0.059, 0.125, 0.30))
	tinted_fg_girder = _make_tinted_copy(get_c64("girder_h"), Color(0.047, 0.063, 0.133, 0.24))
	var wt := get_c64("wood")
	if wt:
		raw_wood_img = wt.get_image().duplicate()
		raw_wood_img.convert(Image.FORMAT_RGBA8)

func _bake_moon_texture() -> void:
	var mimg := Image.create(13, 13, false, Image.FORMAT_RGBA8)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var d1 := Vector2(dx, dy).length()
			var d2 := Vector2(dx - 3.0, dy + 1.2).length()
			if d1 <= 5.5 and d2 >= 4.6:
				mimg.set_pixel(dx + 6, dy + 6, Color("#f2f9ff") if d1 <= 4.4 else Color("#b4d6f5"))
	moon_texture = ImageTexture.create_from_image(mimg)

func _bake_light_textures() -> void:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a) # 平滑二次衰减，营造柔和电影级雪夜光晕
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	light_texture = ImageTexture.create_from_image(img)

	var cimg := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var d := Vector2(x + 0.5 - 8.0, y + 0.5 - 8.0).length() / 7.5
			cimg.set_pixel(x, y, Color(1, 1, 1, 1.0 if d <= 1.0 else 0.0))
	soft_circle_tex = ImageTexture.create_from_image(cimg)

func _bake_matrix(rows: PackedStringArray) -> ImageTexture:
	var h := rows.size()
	var w := rows[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var r := rows[y]
		for x in range(w):
			var ch := r.substr(x, 1)
			if ch == "." or ch == " ":
				continue
			if MADELINE_PAL.has(ch):
				img.set_pixel(x, y, MADELINE_PAL[ch])
	return ImageTexture.create_from_image(img)

func _bake_madeline_frames() -> void:
	player_frames["idle0"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "....okso....",
		"....osseo...", "....osso....", "...omwllo...", "..obojjjdo..",
		"..obojjjdo..", "...oodddo...", "....opppo...", "....op.po...",
		"....of.fo...", "....oo.oo..."
	]))
	player_frames["idle1"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "............",
		"....okso....", "....osseo...", "...omwsso...", "..obojjllo..",
		"..obojjjdo..", "...oodddo...", "....opppo...", "....op.po...",
		"....of.fo...", "....oo.oo..."
	]))
	player_frames["idle_blink"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "....okso....",
		"....ossko...", "....osso....", "...omwllo...", "..obojjjdo..",
		"..obojjjdo..", "...oodddo...", "....opppo...", "....op.po...",
		"....of.fo...", "....oo.oo..."
	]))
	player_frames["lookup"] = _bake_matrix(PackedStringArray([
		"............", "............", "....okso....", "....osseo...",
		"....okso....", "...omwllo...", "..obojjjlo..", "..obojjjdo..",
		"...oodddo...", "....opppo...", "....op.po...", "....of.fo...",
		"....oo.oo...", "............"
	]))
	player_frames["teeter0"] = _bake_matrix(PackedStringArray([
		"............", "............", ".....okso...", ".....osseo..",
		"..o..osso.o.", ".oloomwlllo.", "..oobojjdo..", "....oodddo..",
		"....opppo...", "....op.po...", "....of..fo..", "....oo..oo..",
		"............", "............"
	]))
	player_frames["teeter1"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "....okso....",
		"....osseo...", "...oomwsso..", "..obojjjllo.", ".ol.ojjjdo.o",
		"..o.oodddoo.", "....opppo...", "...of.ppo...", "...oo..fo...",
		".......oo...", "............"
	]))
	player_frames["land"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "............",
		"....okso....", "....osseo...", "...omwsso...", "..obojjjlo..",
		"..obojjjdo..", "...oodddo...", "...oppppo...", "...of..fo...",
		"...oo..oo...", "............"
	]))
	player_frames["jump"] = _bake_matrix(PackedStringArray([
		"............", "............", "....okso....", "....osseo...",
		"....osso....", "...omwllo...", "..obojjjlo..", "..obojjjdo..",
		"...oodddo...", "...opp.po...", "..ofo..ofo..", "..oo....oo..",
		"............", "............"
	]))
	player_frames["fall"] = _bake_matrix(PackedStringArray([
		"............", "............", "....okso....", "....osseo...",
		"....osso....", "..oomwllo...", ".obbojjjlo..", "..obojjjdo..",
		"...oodddo...", "...op.ppo...", "...of..fo...", "...oo..oo..",
		"............", "............"
	]))
	player_frames["climb0"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "....okso....",
		"....osseo...", "....ossooo..", "...omwljso..", "..obojjdoo..",
		"..obojjdo...", "...ooddo....", "....opppo...", "...ofo.po...",
		"...oo..fo...", ".......oo..."
	]))
	player_frames["climb1"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "....okso....",
		"....osseo...", "....osso....", "...omwlloo..", "..obojjjso..",
		"..obojjdoo..", "...ooddo....", "....opppo...", "....op.ofo..",
		"....of..oo..", "....oo......"
	]))
	player_frames["wallslide"] = _bake_matrix(PackedStringArray([
		"............", "............", "....okso....", "....osseo...",
		"....ossooo..", "...omwllso..", "..obojjdoo..", "..obojjdo...",
		"...ooddo....", "...opppo....", "...of.po....", "...oo.fo....",
		"......oo....", "............"
	]))
	player_frames["dash"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", ".....okso...",
		".....osseo..", "...omwlsso..", "..obojjjlo..", "..oboodddo..",
		"...oppppo...", "..ofo..ofo..", "..oo....oo..", "............",
		"............", "............"
	]))
	player_frames["duck"] = _bake_matrix(PackedStringArray([
		"............", "............", "............", "............",
		"............", "............", "....okso....", "....osseo...",
		"..oomwsso...", "..obojjjlo..", "..oboodddo..", "...oppppo...",
		"...of..fo...", "...oo..oo..."
	]))
	player_frames["dead_hit"] = _bake_matrix(PackedStringArray([
		"............", "............", "...okso.....", "...osswo....",
		"..oomwsso...", ".obojjjlo...", "..oboodddo..", "...op..ppo..",
		"..ofo...ofo.", "..oo.....oo.", "............", "............",
		"............", "............"
	]))

	# 8 帧流畅奔跑循环
	var run_defs: Array = [
		["............", "............", ".....okso...", ".....osseo..", ".....osso...", "...omwlllo..", "..obojjjlo..", "..obojjjdo..", "...oodddo...", "...opp.ppo..", "..ofo...ofo.", "..oo.....oo.", "............", "............"],
		["............", ".....okso...", ".....osseo..", ".....osso...", "...omwllo...", "..obojjjlo..", "..obojjjdo..", "...oodddo...", "...opp.po...", "..ofo..ofo..", "..oo....oo..", "............", "............", "............"],
		["............", "............", ".....okso...", ".....osseo..", ".....osso...", "...omwllo...", "..obojjjdo..", "..obojjjlo..", "...oodddo...", "....opppo...", "...ofopo....", "...oo.ofo...", ".......oo...", "............"],
		["............", "............", "............", ".....okso...", ".....osseo..", "...omwsso...", "..obojjjlo..", "..obojjjdo..", "...oodddo...", "....opppo...", "....op.po...", "....of.fo...", "....oo.oo...", "............"],
		["............", "............", ".....okso...", ".....osseo..", ".....osso...", "...omwlllo..", "..obojjjdo..", "..obojjjlo..", "...oodddo...", "...opp.ppo..", "..ofo...ofo.", "..oo.....oo.", "............", "............"],
		["............", ".....okso...", ".....osseo..", ".....osso...", "...omwllo...", "..obojjjdo..", "..obojjjlo..", "...oodddo...", "...op.ppo...", "..ofo..ofo..", "..oo....oo..", "............", "............", "............"],
		["............", "............", ".....okso...", ".....osseo..", ".....osso...", "...omwllo...", "..obojjjlo..", "..obojjjdo..", "...oodddo...", "....opppo...", "....opofo...", "...ofo.oo...", "...oo.......", "............"],
		["............", "............", "............", ".....okso...", ".....osseo..", "...omwsso...", "..obojjjdo..", "..obojjjlo..", "...oodddo...", "...oppppo...", "...ofo.fo...", "...oo..oo...", "............", "............"]
	]
	run_frames.clear()
	for rdef in run_defs:
		run_frames.append(_bake_matrix(PackedStringArray(rdef)))

func _bake_matrix_pal(rows: PackedStringArray, pal: Dictionary) -> ImageTexture:
	var h := rows.size()
	var w := rows[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var r := rows[y]
		for x in range(w):
			var ch := r.substr(x, 1)
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	return ImageTexture.create_from_image(img)

func _bake_zip_cogs() -> void:
	# 1:1 原版第一章《遗忘都市》红绿灯滑块外轨道生锈铸铁滑轮 (11x11, 2 相位旋转)
	var outer_pal: Dictionary = {
		"o": Color("#0b0812"),
		"h": Color("#b5989b"),
		"m": Color("#7d5d66"),
		"d": Color("#47333d"),
		"s": Color("#6d80a3"),
		"b": Color("#9cb2d9"),
		"c": Color("#14111f")
	}
	zip_cog_frames = [
		_bake_matrix_pal(PackedStringArray([
			"....ooo....",
			"...ohmdo...",
			"..omhmdmo..",
			".ohmooomdo.",
			"omdobbsodmo",
			"omdoscsodmo",
			"omdosssodmo",
			".odmooomdo.",
			"..omdmdmo..",
			"...odmdo...",
			"....ooo...."
		]), outer_pal),
		_bake_matrix_pal(PackedStringArray([
			".oo.ooo.oo.",
			"ohmohmdohdo",
			"omhmhmdmdmo",
			".omooomomo.",
			"omdobbsodmo",
			"omdoscsodmo",
			"omdosssodmo",
			".omooomomo.",
			"omdmdmdmhmo",
			"odmodmdoddo",
			".oo.ooo.oo."
		]), outer_pal)
	]
	# 滑块内部镂空机械腔室旋转齿轮 (9x9 暖铁铜齿轮，贴合原版 innercog.png 质感！)
	var inner_pal: Dictionary = {
		"o": Color("#0a0812"),
		"h": Color("#8f6c72"),
		"m": Color("#5c444d"),
		"d": Color("#33242d"),
		"s": Color("#7889ab"),
		"c": Color("#12101d")
	}
	zip_inner_cog_frames = [
		_bake_matrix_pal(PackedStringArray([
			"...hhh...",
			"..hmmmd..",
			".hmdodmd.",
			"hmohshomd",
			"hmoshsomd",
			"dmohshomd",
			".dmdodmd.",
			"..dmmmd..",
			"...ddd..."
		]), inner_pal),
		_bake_matrix_pal(PackedStringArray([
			".h.hhh.h.",
			"hhmmmmmdd",
			".mmdodmm.",
			"hmohshomd",
			"hmoshsomd",
			"dmohshomd",
			".mmdodmm.",
			"ddmmmmmdd",
			".d.ddd.d."
		]), inner_pal)
	]
