# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name UIManager
extends CanvasLayer

# 1280x720 高清原生 Godot 4 UI：官方 Renogare 字体 + 官方 HUD 图标 + 官方动态立绘对话框 + 官方明信片 + F1 手感实验室
const C = preload("res://scripts/constants.gd")

var game = null
var art = null
var font_main: Font = null

var hud_root: Control
var lbl_berries: Label
var lbl_deaths: Label
var lbl_timer: Label
var lbl_room_name: Label
var btn_audio: Button

var tech_banner: PanelContainer
var tech_label: Label

var cinema_top: ColorRect
var cinema_bot: ColorRect
var cinema_skip_lbl: Label

var dialog_panel: PanelContainer
var dialog_portrait: TextureRect
var dialog_speaker: Label
var dialog_text: Label
var dialog_hint: Label

var title_overlay: ColorRect
var title_stage: String = "prompt" # "prompt" | "main_menu"
var _boot_veil: ColorRect
var _title_prompt_box: VBoxContainer
var _title_press_lbl: Label
var _title_menu_panel: PanelContainer
var _title_menu_btns: Array[Button] = []
var _title_pulse_t: float = 0.0
var lbl_title_stats: Label
var _btn_update: Button
var _lbl_update_status: Label
var _latest_release_info: Dictionary = {}
var update_overlay: ColorRect
var _update_card: PanelContainer
var _upd_title_lbl: Label
var _upd_mode_lbl: Label
var _upd_notes_lbl: Label
var _upd_progress: ProgressBar
var _upd_status_lbl: Label
var _upd_btn_install: Button
var _upd_btn_browser: Button
var _upd_btn_close: Button
var room_overlay: ColorRect
var _room_card: PanelContainer
var room_grid: GridContainer
var controls_overlay: ColorRect
var _controls_card: PanelContainer
var pause_overlay: ColorRect
var _pause_card: PanelContainer
var btn_grab_mode: Button
var victory_overlay: ColorRect
var _victory_card: PanelContainer
var lbl_v_berries: Label
var lbl_v_time: Label
var lbl_v_deaths: Label

var lab_panel: PanelContainer
var lbl_telemetry: Label
var chk_hitboxes: CheckBox
var chk_tech: CheckBox
var chk_bgm: CheckBox
var chk_2dash: CheckBox
var chk_inf_stam: CheckBox
var chk_rumble: CheckBox
var sld_coyote: HSlider
var lbl_coyote: Label
var sld_freeze: HSlider
var lbl_freeze: Label
var sld_grav: HSlider
var lbl_grav: Label
var sld_time: HSlider
var lbl_time: Label

var _portraits: Dictionary = {}

func setup(p_game, p_art) -> void:
	game = p_game
	art = p_art
	layer = 10
	_init_fonts()
	_preload_portraits()
	_build_hud()
	_build_cinema_bars()
	_build_tech_banner()
	_build_dialog_box()
	_build_title_screen()
	_build_room_select()
	_build_controls_modal()
	_build_pause_menu()
	_build_victory_postcard()
	_build_update_modal()
	_build_feel_lab()

func _init_fonts() -> void:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "SimHei", "Segoe UI"])
	var fpath := "res://assets/celeste64/Content/Fonts/Renogare.otf"
	var ff: FontFile = null
	if ResourceLoader.exists(fpath):
		var loaded = load(fpath)
		if loaded is FontFile:
			ff = loaded.duplicate()
	if ff == null:
		var abs_p := ProjectSettings.globalize_path(fpath)
		if FileAccess.file_exists(abs_p):
			ff = FontFile.new()
			ff.load_dynamic_font(abs_p)
	if ff != null:
		ff.fallbacks = [sys]
		font_main = ff
	else:
		font_main = sys

func _preload_portraits() -> void:
	var defs := {
		"signpost": {"idle": ["signpost00.png"], "talk": ["signpost00.png"]},
		"madeline_default": {"idle": ["madeline/DefaultIdle00.png", "madeline/DefaultIdle01.png"], "talk": ["madeline/DefaultTalk00.png", "madeline/DefaultTalk01.png"]},
		"madeline_happy": {"idle": ["madeline/HappyIdle00.png"], "talk": ["madeline/HappyTalk00.png", "madeline/HappyTalk01.png"]},
		"madeline_angry": {"idle": ["madeline/AngryIdle00.png", "madeline/AngryIdle01.png"], "talk": ["madeline/AngryTalk00.png", "madeline/AngryTalk01.png"]},
		"madeline_upset": {"idle": ["madeline/UpsetIdle00.png", "madeline/UpsetIdle01.png"], "talk": ["madeline/UpsetTalk00.png", "madeline/UpsetTalk01.png"]}
	}
	for k in defs.keys():
		var idle_t: Array = []
		var talk_t: Array = []
		for f in defs[k]["idle"]:
			var t = art.load_portrait_texture(f)
			if t: idle_t.append(t)
		for f in defs[k]["talk"]:
			var t = art.load_portrait_texture(f)
			if t: talk_t.append(t)
		_portraits[k] = {"idle": idle_t, "talk": talk_t}

func _make_box(bg: Color, border: Color, bw: int = 1, rad: int = 5, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _style_label(lbl: Label, sz: int = 15, col: Color = Color("#edf5ff")) -> void:
	lbl.add_theme_font_override("font", font_main)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)

func _make_button(text: String, primary: bool = false, danger: bool = false, sz: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font_main)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color("#ffb0b8") if danger else Color("#edf5ff"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var bg := Color("#d93259") if primary else Color(0.095, 0.145, 0.26, 0.94)
	var bgh := Color("#f5476e") if primary else Color(0.16, 0.25, 0.43, 0.98)
	var bd := Color("#ff8aa4") if primary else (Color(1.0, 0.42, 0.42, 0.65) if danger else Color(0.53, 0.83, 1.0, 0.36))
	b.add_theme_stylebox_override("normal", _make_box(bg, bd, 1, 5, 14, 8))
	b.add_theme_stylebox_override("hover", _make_box(bgh, Color("#48e5ff") if not primary else Color("#ffc2d1"), 1, 5, 14, 8))
	b.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), bd, 1, 5, 14, 8))
	return b

func _make_hud_pill(icon_key: String, init_text: String) -> Dictionary:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_box(Color(0.043, 0.063, 0.118, 0.82), Color(0.53, 0.83, 1.0, 0.26), 1, 4, 10, 4))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	var tex: Texture2D = art.get_c64(icon_key)
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(20, 20)
		h.add_child(tr)
	var lbl := Label.new()
	lbl.text = init_text
	_style_label(lbl, 15, Color("#edf5ff"))
	h.add_child(lbl)
	return {"panel": p, "label": lbl}

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_root.custom_minimum_size = Vector2(1280, 48)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.visible = false
	add_child(hud_root)

	var left := HBoxContainer.new()
	left.position = Vector2(14, 10)
	left.add_theme_constant_override("separation", 8)
	hud_root.add_child(left)

	var b_pill := _make_hud_pill("icon_berry", "0 / 8")
	lbl_berries = b_pill["label"]
	left.add_child(b_pill["panel"])

	var d_pill := _make_hud_pill("icon_skull", "0")
	lbl_deaths = d_pill["label"]
	left.add_child(d_pill["panel"])

	var t_pill := _make_hud_pill("icon_watch", "00:00.00")
	lbl_timer = t_pill["label"]
	left.add_child(t_pill["panel"])

	var center_p := PanelContainer.new()
	center_p.add_theme_stylebox_override("panel", _make_box(Color(0.043, 0.063, 0.118, 0.78), Color(0.53, 0.83, 1.0, 0.22), 1, 4, 14, 4))
	center_p.position = Vector2(540, 10)
	center_p.custom_minimum_size = Vector2(200, 0)
	hud_root.add_child(center_p)
	lbl_room_name = Label.new()
	lbl_room_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_room_name.text = "01 · 寒风废墟"
	_style_label(lbl_room_name, 14, Color("#edf5ff"))
	center_p.add_child(lbl_room_name)

	var right := HBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_top = 10
	right.offset_right = -14
	right.add_theme_constant_override("separation", 6)
	hud_root.add_child(right)

	var btn_fs := _make_button("全屏", false, false, 13)
	btn_fs.tooltip_text = "切换全屏 (F11)"
	btn_fs.pressed.connect(func(): game.toggle_fullscreen())
	right.add_child(btn_fs)

	btn_audio = _make_button("声音", false, false, 13)
	btn_audio.tooltip_text = "静音开关 (M)"
	btn_audio.pressed.connect(func(): game.toggle_mute())
	right.add_child(btn_audio)

	var btn_lab := _make_button("F1", false, false, 13)
	btn_lab.tooltip_text = "手感实验室 & 判定箱 (F1)"
	btn_lab.pressed.connect(func(): toggle_lab())
	right.add_child(btn_lab)

	var btn_pause := _make_button("菜单", false, false, 13)
	btn_pause.tooltip_text = "暂停菜单 (Esc)"
	btn_pause.pressed.connect(func(): game.toggle_pause())
	right.add_child(btn_pause)

func _build_cinema_bars() -> void:
	cinema_top = ColorRect.new()
	cinema_top.color = Color("#06050b")
	cinema_top.position = Vector2(0, -44)
	cinema_top.size = Vector2(C.CANVAS_W, 44)
	cinema_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinema_top.visible = false
	add_child(cinema_top)

	cinema_bot = ColorRect.new()
	cinema_bot.color = Color("#06050b")
	cinema_bot.position = Vector2(0, C.CANVAS_H)
	cinema_bot.size = Vector2(C.CANVAS_W, 44)
	cinema_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinema_bot.visible = false
	add_child(cinema_bot)

	cinema_skip_lbl = Label.new()
	cinema_skip_lbl.text = "Enter / Esc 跳过运镜"
	cinema_skip_lbl.position = Vector2(C.CANVAS_W - 196, 12)
	_style_label(cinema_skip_lbl, 13, Color(0.75, 0.86, 0.98, 0.82))
	cinema_bot.add_child(cinema_skip_lbl)

func update_cinema_bars(alpha: float, hide_hud_for_spotlight: bool = false) -> void:
	if cinema_top == null:
		return
	var a := clampf(alpha, 0.0, 1.0)
	var show_b := a > 0.01
	cinema_top.visible = show_b
	cinema_bot.visible = show_b
	if show_b:
		var h := 44.0
		cinema_top.position.y = lerpf(-h, 0.0, a)
		cinema_bot.position.y = lerpf(float(C.CANVAS_H), float(C.CANVAS_H) - h, a)
	if hud_root and game.mode == "playing":
		hud_root.modulate.a = 0.0 if hide_hud_for_spotlight else (1.0 - a)

func _build_tech_banner() -> void:
	tech_banner = PanelContainer.new()
	tech_banner.add_theme_stylebox_override("panel", _make_box(Color(0.04, 0.07, 0.14, 0.90), Color("#48e5ff"), 1, 14, 18, 5))
	tech_banner.position = Vector2(480, 668)
	tech_banner.custom_minimum_size = Vector2(320, 0)
	tech_banner.visible = false
	tech_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tech_banner)
	tech_label = Label.new()
	tech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tech_label, 15, Color("#48e5ff"))
	tech_banner.add_child(tech_label)

func _build_dialog_box() -> void:
	dialog_panel = PanelContainer.new()
	dialog_panel.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.138, 0.96), Color("#88d4ff"), 2, 8, 16, 12))
	dialog_panel.position = Vector2(260, 588)
	dialog_panel.custom_minimum_size = Vector2(760, 108)
	dialog_panel.visible = false
	dialog_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dialog_panel.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			game.advance_dialog()
	)
	add_child(dialog_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	dialog_panel.add_child(hb)

	var p_frame := PanelContainer.new()
	p_frame.add_theme_stylebox_override("panel", _make_box(Color("#1a2342"), Color("#88d4ff"), 2, 42, 4, 4))
	p_frame.custom_minimum_size = Vector2(84, 84)
	hb.add_child(p_frame)

	dialog_portrait = TextureRect.new()
	dialog_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialog_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dialog_portrait.custom_minimum_size = Vector2(76, 76)
	p_frame.add_child(dialog_portrait)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	dialog_speaker = Label.new()
	_style_label(dialog_speaker, 15, Color("#ffd166"))
	vb.add_child(dialog_speaker)

	dialog_text = Label.new()
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(dialog_text, 16, Color("#edf5ff"))
	vb.add_child(dialog_text)

	dialog_hint = Label.new()
	dialog_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(dialog_hint, 12, Color("#93acc9"))
	vb.add_child(dialog_hint)

func _make_modal_overlay(alpha: float = 0.62) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0.022, 0.035, 0.075, alpha)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	return bg

func _process(delta: float) -> void:
	_title_pulse_t += minf(delta, 0.05)
	if title_overlay and title_overlay.visible and title_stage == "prompt" and _title_press_lbl:
		_title_press_lbl.modulate.a = 0.55 + 0.45 * sin(_title_pulse_t * 3.2)

func _add_hover_anim(btn: Button, shift_px: float = 8.0) -> void:
	btn.mouse_entered.connect(func():
		if game and game.audio:
			game.audio.play_sfx("ui_select", 0.02, -6.0)
		var tw := create_tween()
		tw.tween_property(btn, "position:x", shift_px, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func():
		var tw := create_tween()
		tw.tween_property(btn, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)

func _build_title_screen() -> void:
	# 透明全屏容器，完整透出背后的实时 3D 蔚蓝雪山与旋转月光！
	title_overlay = _make_modal_overlay(0.0)
	title_overlay.mouse_filter = Control.MOUSE_FILTER_PASS

	# 1. 开场提示层（1:1 致敬原版《蔚蓝》无边框天空主标题 + 呼吸光感“按任意键开始”）
	_title_prompt_box = VBoxContainer.new()
	_title_prompt_box.position = Vector2(240, 44)
	_title_prompt_box.custom_minimum_size = Vector2(800, 620)
	_title_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_prompt_box.add_theme_constant_override("separation", 6)
	title_overlay.add_child(_title_prompt_box)

	var app_ver := String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var p_eye := Label.new()
	p_eye.text = "CHAPTER 1 · FORSAKEN CITY · v%s" % app_ver
	p_eye.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(p_eye, 13, Color("#6be8ff"))
	_title_prompt_box.add_child(p_eye)

	var p_logo := Label.new()
	p_logo.text = "AZURE PEAK"
	p_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(p_logo, 64, Color.WHITE)
	_title_prompt_box.add_child(p_logo)

	var p_sub := Label.new()
	p_sub.text = "蔚蓝山巅 · 第一章《遗忘都市》"
	p_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(p_sub, 18, Color("#c2dcf5"))
	_title_prompt_box.add_child(p_sub)

	var p_spacer := Control.new()
	p_spacer.custom_minimum_size = Vector2(0, 412)
	p_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_prompt_box.add_child(p_spacer)

	var pill_center := CenterContainer.new()
	pill_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_prompt_box.add_child(pill_center)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _make_box(Color(0.035, 0.055, 0.12, 0.72), Color(0.45, 0.82, 1.0, 0.38), 1, 20, 26, 8))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_center.add_child(pill)

	_title_press_lbl = Label.new()
	_title_press_lbl.text = "按 任意键 或 点击屏幕 开始攀登"
	_title_press_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_press_lbl, 16, Color("#edf8ff"))
	pill.add_child(_title_press_lbl)

	# 2. 侧滑玻璃感主菜单（按下任意键后，3D 雪山丝滑旋转至右侧，左侧流畅滑入菜单！）
	_title_menu_panel = PanelContainer.new()
	_title_menu_panel.add_theme_stylebox_override("panel", _make_box(Color(0.042, 0.064, 0.132, 0.78), Color(0.48, 0.84, 1.0, 0.36), 2, 12, 28, 24))
	_title_menu_panel.position = Vector2(-460, 86)
	_title_menu_panel.custom_minimum_size = Vector2(416, 548)
	_title_menu_panel.visible = false
	title_overlay.add_child(_title_menu_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_title_menu_panel.add_child(vb)

	var eye := Label.new()
	eye.text = "CHAPTER 1 · FORSAKEN CITY · v%s" % app_ver
	_style_label(eye, 12, Color("#48e5ff"))
	vb.add_child(eye)

	var logo := Label.new()
	logo.text = "AZURE PEAK"
	_style_label(logo, 42, Color.WHITE)
	vb.add_child(logo)

	var sub := Label.new()
	sub.text = "蔚蓝山巅 · 第一章《遗忘都市》"
	_style_label(sub, 15, Color("#a3c0e0"))
	vb.add_child(sub)

	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 10); vb.add_child(sp)

	_title_menu_btns.clear()
	var b_start := _make_button("▶  攀登雪山 (开始 / 继续)", true, false, 16)
	b_start.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_start.pressed.connect(func(): game.launch_from_title(0, true))
	_add_hover_anim(b_start, 10.0)
	vb.add_child(b_start)
	_title_menu_btns.append(b_start)

	var b_rooms := _make_button("◈  选择房间 (3D 山体预览)", false, false, 15)
	b_rooms.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_rooms.pressed.connect(func(): open_room_select())
	_add_hover_anim(b_rooms, 10.0)
	vb.add_child(b_rooms)
	_title_menu_btns.append(b_rooms)

	var b_help := _make_button("❖  操作与进阶身法", false, false, 15)
	b_help.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_help.pressed.connect(func(): open_controls())
	_add_hover_anim(b_help, 10.0)
	vb.add_child(b_help)
	_title_menu_btns.append(b_help)

	var b_quit := _make_button("✕  退出游戏", false, true, 14)
	b_quit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b_quit.pressed.connect(func(): _fade_and_quit())
	_add_hover_anim(b_quit, 10.0)
	vb.add_child(b_quit)
	_title_menu_btns.append(b_quit)

	var sp2 := Control.new(); sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp2)

	lbl_title_stats = Label.new()
	lbl_title_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl_title_stats, 13, Color("#ffd166"))
	vb.add_child(lbl_title_stats)

	var ver_row := HBoxContainer.new()
	ver_row.add_theme_constant_override("separation", 8)
	vb.add_child(ver_row)
	_lbl_update_status = Label.new()
	_lbl_update_status.text = "版本 v%s" % app_ver
	_lbl_update_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_lbl_update_status, 11, Color("#7cd8ff"))
	ver_row.add_child(_lbl_update_status)
	_btn_update = _make_button("检查更新", false, false, 11)
	_btn_update.custom_minimum_size = Vector2(84, 24)
	_btn_update.pressed.connect(func():
		if String(_latest_release_info.get("status", "")) == "update_available":
			open_update_modal(_latest_release_info)
		else:
			game.check_for_updates()
	)
	ver_row.add_child(_btn_update)

	var foot := Label.new()
	foot.text = "WASD/方向键 移动 · C/空格 跳跃 · X/Shift 冲刺 · Z/Ctrl 攀爬 · E/回车 读路牌 · F11 全屏"
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(foot, 11, Color("#9bb6d6"))
	vb.add_child(foot)

	var disc := Label.new()
	disc.text = "原创代码遵循 MITNC-1.1 协议 · 非官方同人作品，与 Celeste 官方团队无关，附带 Celeste 64 素材版权归 Maddy Makes Games, Inc. 所有，仅限非商业用途。"
	disc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(disc, 10, Color(0.62, 0.72, 0.85, 0.78))
	vb.add_child(disc)

	# 3. 与自定义深色启动画面无缝衔接的开场黑幕淡出（彻底消除生硬跳切！）
	_boot_veil = ColorRect.new()
	_boot_veil.color = Color("#070a15")
	_boot_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_overlay.add_child(_boot_veil)

	_play_boot_intro_reveal()

func _play_boot_intro_reveal() -> void:
	title_stage = "prompt"
	title_overlay.visible = true
	_title_prompt_box.visible = true
	_title_prompt_box.modulate.a = 0.0
	_title_prompt_box.position.y = 70.0
	_title_menu_panel.visible = false
	_boot_veil.visible = true
	_boot_veil.modulate.a = 1.0

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_boot_veil, "modulate:a", 0.0, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_prompt_box, "modulate:a", 1.0, 0.90).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_prompt_box, "position:y", 44.0, 0.95).set_delay(0.35).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): _boot_veil.visible = false)

func enter_title_main_menu(from_gameplay: bool = false) -> void:
	title_stage = "main_menu"
	title_overlay.visible = true
	_boot_veil.visible = false
	if game and game.audio and not from_gameplay:
		game.audio.play_sfx("ui_start", 0.01)
		game.audio.ensure_bgm()
	if game and game.mountain_3d:
		game.mountain_3d.set_view("main_menu")

	if _title_prompt_box.visible:
		var tw_out := create_tween().set_parallel(true)
		tw_out.tween_property(_title_prompt_box, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_out.tween_property(_title_prompt_box, "position:y", 52.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_out.chain().tween_callback(func(): _title_prompt_box.visible = false)

	_title_menu_panel.visible = true
	_title_menu_panel.position = Vector2(-440, 86)
	_title_menu_panel.modulate.a = 0.0
	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(_title_menu_panel, "position:x", 54.0, 0.46).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_title_menu_panel, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 错峰逐项淡入，丝滑质感拉满！
	for i in range(_title_menu_btns.size()):
		var b: Button = _title_menu_btns[i]
		b.modulate.a = 0.0
		var bt := create_tween()
		bt.tween_property(b, "modulate:a", 1.0, 0.26).set_delay(0.08 + float(i) * 0.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func play_dive_out() -> void:
	var tw := create_tween().set_parallel(true)
	if _title_menu_panel.visible:
		tw.tween_property(_title_menu_panel, "position:x", -460.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(_title_menu_panel, "modulate:a", 0.0, 0.26)
	if room_overlay.visible and _room_card:
		tw.tween_property(_room_card, "position:x", -560.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(room_overlay, "modulate:a", 0.0, 0.26)

func _fade_and_quit() -> void:
	_boot_veil.visible = true
	_boot_veil.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_boot_veil, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): game.quit_game())

func _build_room_select() -> void:
	room_overlay = _make_modal_overlay(0.0)
	room_overlay.visible = false

	_room_card = PanelContainer.new()
	_room_card.add_theme_stylebox_override("panel", _make_box(Color(0.042, 0.064, 0.132, 0.86), Color(0.53, 0.83, 1.0, 0.42), 2, 12, 24, 20))
	_room_card.position = Vector2(54, 118)
	_room_card.custom_minimum_size = Vector2(516, 480)
	room_overlay.add_child(_room_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_room_card.add_child(vb)

	var title := Label.new(); title.text = "第一章《遗忘都市》· 选关练习"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 20, Color.WHITE); vb.add_child(title)

	var tip := Label.new(); tip.text = "悬停房间时右侧 3D 雪山镜头将同步沿山体攀升预览高度"; tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tip, 12, Color("#7cd8ff")); vb.add_child(tip)

	room_grid = GridContainer.new()
	room_grid.columns = 2
	room_grid.add_theme_constant_override("h_separation", 8)
	room_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(room_grid)

	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp)

	var b_close := _make_button("← 返回", false, false, 14)
	b_close.pressed.connect(func(): close_room_select())
	vb.add_child(b_close)

func open_room_select() -> void:
	for ch in room_grid.get_children():
		ch.queue_free()
	var is_title: bool = (game.mode == "title")
	room_overlay.color = Color(0.02, 0.03, 0.07, 0.0 if is_title else 0.58)
	var target_x: float = 54.0 if is_title else 382.0

	if is_title and _title_menu_panel.visible:
		var t_hide := create_tween().set_parallel(true)
		t_hide.tween_property(_title_menu_panel, "position:x", -460.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t_hide.tween_property(_title_menu_panel, "modulate:a", 0.0, 0.24)
		t_hide.chain().tween_callback(func(): _title_menu_panel.visible = false)
	if is_title and game.mountain_3d:
		game.mountain_3d.set_room_focus(0)
		game.mountain_3d.set_view("room_select")

	for idx in range(game.rooms_data.size()):
		var r: Dictionary = game.rooms_data[idx]
		var b_def = null
		for e in r["entities"]:
			if e["type"] == "berry":
				b_def = e
				break
		var got := false
		if b_def != null:
			got = game.is_berry_saved(b_def["id"]) or game.session_berries.has(b_def["id"])
		var suffix := (" [★]" if got else " [○]")
		var b := _make_button(String(r["name"]) + suffix, idx == game.room_index and not is_title, false, 13)
		b.custom_minimum_size = Vector2(228, 40)
		var captured_idx := idx
		b.mouse_entered.connect(func():
			if game and game.audio:
				game.audio.play_sfx("ui_select", 0.02, -7.0)
			if game and game.mode == "title" and game.mountain_3d:
				game.mountain_3d.set_room_focus(captured_idx)
		)
		b.pressed.connect(func():
			if game.mode == "title":
				game.launch_from_title(captured_idx, true)
			else:
				room_overlay.visible = false
				game.start_chapter(captured_idx, false)
		)
		room_grid.add_child(b)

	room_overlay.visible = true
	room_overlay.modulate.a = 0.0
	_room_card.position = Vector2(target_x - 48.0, 118.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(room_overlay, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_room_card, "position:x", target_x, 0.36).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

func close_room_select() -> void:
	var is_title: bool = (game.mode == "title")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(room_overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_room_card, "position:x", _room_card.position.x - 42.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		room_overlay.visible = false
		if is_title:
			enter_title_main_menu(true)
		elif game.mode == "paused":
			show_pause()
	)

func _build_controls_modal() -> void:
	controls_overlay = _make_modal_overlay(0.55)
	controls_overlay.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	controls_overlay.add_child(center)

	_controls_card = PanelContainer.new()
	_controls_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.138, 0.94), Color(0.53, 0.83, 1.0, 0.45), 2, 12, 28, 22))
	_controls_card.custom_minimum_size = Vector2(720, 0)
	center.add_child(_controls_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_controls_card.add_child(vb)

	var title := Label.new(); title.text = "操作与原版进阶身法"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 22, Color.WHITE); vb.add_child(title)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = """【基础操作（支持手柄与手柄震动）】
• 方向键 / WASD：移动与 8 向瞄准     • C / J / 空格：跳跃与蹬墙跳
• X / K / Shift：8 向冲刺（带 GPU 水波纹扭曲）  • Z / L / Ctrl：抓墙攀爬
• E / F / 回车（手柄 Y）：查看路牌（独立交互键，绝不与跳跃/上键冲突！）
• R：极速重试当前房间   • F1：手感实验室 & 判定框   • F11 / Alt+Enter：全屏切换   • Esc：暂停

【纯第一章《遗忘都市》机制与进阶身法】
• 土狼时间 (6帧) & 跳跃缓冲 (6帧) & 4px 头顶/冲刺角落校正；跳板完全还原 AutoJump 满高度弹跳
• 超级跳 (Super) & 凌波微步 (WaveDash)：低空斜下冲刺触地起跳，爆发 325 px/s 且保留冲刺！
• 蹭墙跳 (Wallbounce) & 中性蹬墙跳 (Neutral)：垂直上冲擦过墙边 5px 内按跳超高弹起！
• 红绿灯滑块 (ZipMover) & 动量甩尾 (LiftBoost)：抓住无刺侧壁或站在滑块顶面，趁高速冲刺瞬间起跳甩飞！
• 巨石坠落块 (FallingBlock) & 裂纹暗墙 & 竖直崩塌墙：踩踏/抓取触发坠落借力或铺桥；冲刺撞碎暗墙密室；强风中按 ↓ 下蹲或贴迎风墙 3px 内完全抗风！"""
	_style_label(body, 14, Color("#dceaff"))
	vb.add_child(body)

	var b_ok := _make_button("明白了", true, false, 15)
	b_ok.pressed.connect(func(): close_controls())
	vb.add_child(b_ok)

func open_controls() -> void:
	if game.mode == "title" and game.mountain_3d:
		game.mountain_3d.set_view("controls")
	controls_overlay.visible = true
	controls_overlay.modulate.a = 0.0
	_controls_card.scale = Vector2(0.94, 0.94)
	_controls_card.pivot_offset = Vector2(360, 180)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(controls_overlay, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_controls_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_controls() -> void:
	if game.mode == "title" and game.mountain_3d:
		game.mountain_3d.set_view("main_menu")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(controls_overlay, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_controls_card, "scale", Vector2(0.95, 0.95), 0.18)
	tw.chain().tween_callback(func(): controls_overlay.visible = false)

func _build_pause_menu() -> void:
	pause_overlay = _make_modal_overlay(0.58)
	pause_overlay.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(center)

	_pause_card = PanelContainer.new()
	_pause_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.138, 0.94), Color(0.53, 0.83, 1.0, 0.45), 2, 12, 28, 22))
	_pause_card.custom_minimum_size = Vector2(360, 0)
	center.add_child(_pause_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_pause_card.add_child(vb)

	var title := Label.new(); title.text = "已暂停"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 22, Color.WHITE); vb.add_child(title)

	var b1 := _make_button("继续攀登", true); b1.pressed.connect(func(): game.resume_game()); vb.add_child(b1)
	var b2 := _make_button("重试当前房间 (R)"); b2.pressed.connect(func(): game.resume_game(); game.retry_current_room()); vb.add_child(b2)
	var b3 := _make_button("切换房间"); b3.pressed.connect(func(): pause_overlay.visible = false; open_room_select()); vb.add_child(b3)
	var b4 := _make_button("操作与身法说明"); b4.pressed.connect(func(): open_controls()); vb.add_child(b4)
	btn_grab_mode = _make_button("攀爬模式：按住抓取")
	btn_grab_mode.pressed.connect(func(): game.toggle_grab_mode())
	vb.add_child(btn_grab_mode)
	var b5 := _make_button("重新开始整章", false, true); b5.pressed.connect(func(): pause_overlay.visible = false; game.start_chapter(0, true)); vb.add_child(b5)
	var b6 := _make_button("返回主标题"); b6.pressed.connect(func(): game.back_to_title()); vb.add_child(b6)
	var b7 := _make_button("退出游戏", false, true); b7.pressed.connect(func(): _fade_and_quit()); vb.add_child(b7)

func show_pause() -> void:
	pause_overlay.visible = true
	pause_overlay.modulate.a = 0.0
	_pause_card.scale = Vector2(0.92, 0.92)
	_pause_card.pivot_offset = Vector2(180, 180)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pause_overlay, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pause_card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_pause() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pause_overlay, "modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_pause_card, "scale", Vector2(0.94, 0.94), 0.15)
	tw.chain().tween_callback(func(): pause_overlay.visible = false)

func _build_victory_postcard() -> void:
	victory_overlay = _make_modal_overlay(0.65)
	victory_overlay.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	victory_overlay.add_child(center)

	_victory_card = PanelContainer.new()
	_victory_card.add_theme_stylebox_override("panel", _make_box(Color(0.065, 0.095, 0.19, 0.96), Color("#ffd166"), 2, 12, 26, 22))
	_victory_card.custom_minimum_size = Vector2(540, 0)
	center.add_child(_victory_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_victory_card.add_child(vb)

	var pc_tex: Texture2D = art.get_c64("postcard_city")
	if pc_tex:
		var tr := TextureRect.new()
		tr.texture = pc_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(488, 280)
		vb.add_child(tr)

	var h2 := Label.new(); h2.text = "登顶成功！"; h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h2, 28, Color.WHITE); vb.add_child(h2)

	var q := Label.new(); q.text = "“深呼吸。你能做到的。”"; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(q, 14, Color("#93acc9")); vb.add_child(q)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 22)
	vb.add_child(stats)
	lbl_v_berries = Label.new(); _style_label(lbl_v_berries, 17, Color("#ffd166")); stats.add_child(lbl_v_berries)
	lbl_v_time = Label.new(); _style_label(lbl_v_time, 17, Color("#48e5ff")); stats.add_child(lbl_v_time)
	lbl_v_deaths = Label.new(); _style_label(lbl_v_deaths, 17, Color("#ff6e82")); stats.add_child(lbl_v_deaths)

	var acts := HBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 10)
	vb.add_child(acts)
	var b1 := _make_button("再次攀登", true); b1.pressed.connect(func(): victory_overlay.visible = false; game.start_chapter(0, true)); acts.add_child(b1)
	var b2 := _make_button("补全草莓"); b2.pressed.connect(func(): victory_overlay.visible = false; open_room_select()); acts.add_child(b2)
	var b3 := _make_button("返回主标题"); b3.pressed.connect(func(): victory_overlay.visible = false; game.back_to_title()); acts.add_child(b3)

func _build_update_modal() -> void:
	update_overlay = _make_modal_overlay(0.62)
	update_overlay.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	update_overlay.add_child(center)

	_update_card = PanelContainer.new()
	_update_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.142, 0.96), Color("#5cffbf"), 2, 12, 26, 22))
	_update_card.custom_minimum_size = Vector2(580, 0)
	center.add_child(_update_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_update_card.add_child(vb)

	_upd_title_lbl = Label.new()
	_upd_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_upd_title_lbl, 21, Color.WHITE)
	vb.add_child(_upd_title_lbl)

	_upd_mode_lbl = Label.new()
	_upd_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upd_mode_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_upd_mode_lbl, 12, Color("#7cd8ff"))
	vb.add_child(_upd_mode_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 150)
	vb.add_child(scroll)
	_upd_notes_lbl = Label.new()
	_upd_notes_lbl.custom_minimum_size = Vector2(500, 0)
	_upd_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_upd_notes_lbl, 13, Color("#dceaff"))
	scroll.add_child(_upd_notes_lbl)

	_upd_progress = ProgressBar.new()
	_upd_progress.min_value = 0.0
	_upd_progress.max_value = 100.0
	_upd_progress.value = 0.0
	_upd_progress.custom_minimum_size = Vector2(0, 20)
	_upd_progress.visible = false
	vb.add_child(_upd_progress)

	_upd_status_lbl = Label.new()
	_upd_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upd_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_upd_status_lbl, 12, Color("#5cffbf"))
	vb.add_child(_upd_status_lbl)

	var acts := HBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 10)
	vb.add_child(acts)

	_upd_btn_install = _make_button("立即下载并原地更新", true, false, 14)
	_upd_btn_install.pressed.connect(func():
		_upd_btn_install.disabled = true
		_upd_progress.visible = true
		_upd_progress.value = 0.0
		game.start_update_download(_latest_release_info)
	)
	acts.add_child(_upd_btn_install)

	_upd_btn_browser = _make_button("浏览器打开", false, false, 14)
	_upd_btn_browser.pressed.connect(func():
		var u := String(_latest_release_info.get("html_url", ""))
		if u != "":
			OS.shell_open(u)
	)
	acts.add_child(_upd_btn_browser)

	_upd_btn_close = _make_button("稍后再说", false, false, 14)
	_upd_btn_close.pressed.connect(func():
		game.cancel_update_download()
		close_update_modal()
	)
	acts.add_child(_upd_btn_close)

func open_update_modal(info: Dictionary) -> void:
	_latest_release_info = info.duplicate(true)
	var cur := String(info.get("current_version", "1.0.0"))
	var lat := String(info.get("latest_version", ""))
	var is_inst := bool(info.get("is_installer", false))
	var sz_mb := float(int(info.get("download_size", 0))) / 1048576.0
	_upd_title_lbl.text = "发现新版本：v%s  →  %s" % [cur, lat]
	var mode_txt := ("安装版原地静默覆盖更新（自动沿用原安装路径，完整保留存档）" if is_inst else "绿色版原地热替换更新（保留原目录与存档，失败自动回滚）")
	if sz_mb > 0.1:
		mode_txt += "\n更新包：%s (%.1f MB) · 自动 SHA-256 安全校验" % [String(info.get("download_name", "")), sz_mb]
	_upd_mode_lbl.text = mode_txt
	_upd_notes_lbl.text = String(info.get("notes", ""))
	_upd_progress.visible = false
	_upd_progress.value = 0.0
	_upd_status_lbl.text = "你的存档位于 %APPDATA%\\AzurePeak，更新绝不会丢失草莓与速通进度。"
	_upd_status_lbl.add_theme_color_override("font_color", Color("#93acc9"))
	_upd_btn_install.disabled = (String(info.get("download_url", "")) == "")
	update_overlay.visible = true
	update_overlay.modulate.a = 0.0
	_update_card.scale = Vector2(0.94, 0.94)
	_update_card.pivot_offset = Vector2(290, 190)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(update_overlay, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_update_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_update_modal(instant: bool = false) -> void:
	if instant:
		update_overlay.visible = false
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(update_overlay, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_update_card, "scale", Vector2(0.95, 0.95), 0.18)
	tw.chain().tween_callback(func(): update_overlay.visible = false)

func update_download_progress(downloaded: int, total: int) -> void:
	_upd_progress.visible = true
	var dl_mb := float(downloaded) / 1048576.0
	if total > 0:
		var tot_mb := float(total) / 1048576.0
		_upd_progress.value = clampf((float(downloaded) / float(total)) * 100.0, 0.0, 100.0)
		_upd_status_lbl.text = "正在下载更新包：%.1f MB / %.1f MB (%.0f%%)" % [dl_mb, tot_mb, _upd_progress.value]
	else:
		_upd_status_lbl.text = "正在下载更新包：%.1f MB ..." % dl_mb

func set_update_modal_status(msg: String, is_err: bool) -> void:
	if _upd_status_lbl:
		_upd_status_lbl.text = msg
		_upd_status_lbl.add_theme_color_override("font_color", Color("#ff8a9e") if is_err else Color("#5cffbf"))
	if is_err and _upd_btn_install:
		_upd_btn_install.disabled = false

func _build_feel_lab() -> void:
	lab_panel = PanelContainer.new()
	lab_panel.add_theme_stylebox_override("panel", _make_box(Color(0.04, 0.06, 0.115, 0.94), Color(0.28, 0.90, 1.0, 0.48), 1, 6, 12, 10))
	lab_panel.position = Vector2(996, 52)
	lab_panel.custom_minimum_size = Vector2(270, 0)
	lab_panel.visible = false
	add_child(lab_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	lab_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	var hl := Label.new(); hl.text = "手感实验室 (F1)"; hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(hl, 14, Color("#48e5ff")); hdr.add_child(hl)
	var bcl := _make_button("✕", false, false, 12); bcl.pressed.connect(func(): lab_panel.visible = false); hdr.add_child(bcl)
	vb.add_child(hdr)

	lbl_telemetry = Label.new(); _style_label(lbl_telemetry, 12, Color("#dceaff")); vb.add_child(lbl_telemetry)

	chk_hitboxes = _add_chk(vb, "显示碰撞箱 & 伤害箱", false, func(v): game.show_hitboxes = v)
	chk_tech = _add_chk(vb, "显示进阶身法提示", true, func(v): game.show_tech_toast = v)
	chk_bgm = _add_chk(vb, "背景雪山氛围音乐", true, func(v): game.audio.set_bgm_enabled(v))
	chk_rumble = _add_chk(vb, "原生手柄震动反馈", true, func(v): game.phys["rumble_enabled"] = v)
	chk_2dash = _add_chk(vb, "趣味模式：双段冲刺", false, func(v):
		game.phys["max_dashes"] = 2 if v else 1
		game.player.refill_dash(game.phys)
	)
	chk_inf_stam = _add_chk(vb, "辅助模式：无限体力", false, func(v):
		game.phys["infinite_stamina"] = v
		if v: game.player.refill_stamina(game.phys)
	)

	var s1 := _add_slider(vb, "土狼时间: 6 帧", 0.0, 15.0, 1.0, 6.0, func(v):
		game.phys["jump_grace_time"] = v / 60.0
		lbl_coyote.text = "土狼时间: %d 帧" % int(v)
	)
	lbl_coyote = s1["label"]; sld_coyote = s1["slider"]

	var s2 := _add_slider(vb, "冲刺顿帧: 3 帧", 0.0, 8.0, 1.0, 3.0, func(v):
		game.phys["dash_freeze_time"] = v / 60.0
		lbl_freeze.text = "冲刺顿帧: %d 帧" % int(v)
	)
	lbl_freeze = s2["label"]; sld_freeze = s2["slider"]

	var s3 := _add_slider(vb, "重力缩放: 1.00x", 0.7, 1.3, 0.05, 1.0, func(v):
		game.phys["gravity_scale"] = v
		lbl_grav.text = "重力缩放: %.2fx" % v
	)
	lbl_grav = s3["label"]; sld_grav = s3["slider"]

	var s4 := _add_slider(vb, "游戏速度: 1.00x", 0.5, 1.2, 0.1, 1.0, func(v):
		game.phys["time_scale"] = v
		lbl_time.text = "游戏速度: %.2fx" % v
	)
	lbl_time = s4["label"]; sld_time = s4["slider"]

	var b_rst := _make_button("恢复原版默认参数", false, false, 12)
	b_rst.pressed.connect(func():
		game.reset_physics_defaults()
		chk_2dash.button_pressed = false
		chk_inf_stam.button_pressed = false
		chk_rumble.button_pressed = true
		sld_coyote.value = 6.0
		sld_freeze.value = 3.0
		sld_grav.value = 1.0
		sld_time.value = 1.0
	)
	vb.add_child(b_rst)

func _add_chk(parent: VBoxContainer, text: String, init_val: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = init_val
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_override("font", font_main)
	c.add_theme_font_size_override("font_size", 12)
	c.add_theme_color_override("font_color", Color("#edf5ff"))
	c.toggled.connect(cb)
	parent.add_child(c)
	return c

func _add_slider(parent: VBoxContainer, text: String, mn: float, mx: float, step: float, val: float, cb: Callable) -> Dictionary:
	var l := Label.new(); l.text = text; _style_label(l, 12, Color("#93acc9")); parent.add_child(l)
	var s := HSlider.new(); s.min_value = mn; s.max_value = mx; s.step = step; s.value = val; s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	parent.add_child(s)
	return {"label": l, "slider": s}

func toggle_lab() -> void:
	lab_panel.visible = not lab_panel.visible

func show_tech(label_txt: String) -> void:
	tech_label.text = label_txt
	tech_banner.visible = true

func hide_tech() -> void:
	tech_banner.visible = false

func update_dialog_visual(speaker: String, shown_text: String, hint_text: String, portrait_key: String, is_talking: bool, anim_t: float) -> void:
	dialog_panel.visible = true
	dialog_speaker.text = speaker
	dialog_text.text = shown_text
	dialog_hint.text = hint_text
	var pset: Dictionary = _portraits.get(portrait_key, _portraits.get("signpost", {}))
	var frames: Array = pset.get("talk" if is_talking else "idle", [])
	if not frames.is_empty():
		var spd := 10.0 if is_talking else 3.0
		var idx := int(floor(anim_t * spd)) % frames.size()
		dialog_portrait.texture = frames[idx]

func hide_dialog() -> void:
	dialog_panel.visible = false

func update_hud(berries: int, total_berries: int, deaths: int, timer_str: String, room_name: String) -> void:
	lbl_berries.text = "%d / %d" % [berries, total_berries]
	lbl_deaths.text = str(deaths)
	lbl_timer.text = timer_str
	lbl_room_name.text = room_name

func update_telemetry(p) -> void:
	if not lab_panel.visible:
		return
	lbl_telemetry.text = "位置: %d, %d   速度: %d, %d\n状态: %s·%s   体力: %d" % [
		p.x, p.y, roundi(p.vx), roundi(p.vy), p.state, ("地" if p.on_ground else "空"), roundi(p.stamina)
	]

func update_title_stats(text: String) -> void:
	lbl_title_stats.text = text

func set_update_status(status: String, msg: String, info: Dictionary = {}) -> void:
	if not info.is_empty():
		_latest_release_info = info.duplicate(true)
	if _lbl_update_status:
		_lbl_update_status.text = msg
		if status == "available":
			_lbl_update_status.add_theme_color_override("font_color", Color("#5cffbf"))
		elif status == "error":
			_lbl_update_status.add_theme_color_override("font_color", Color("#ff8a9e"))
		else:
			_lbl_update_status.add_theme_color_override("font_color", Color("#7cd8ff"))
	if _btn_update:
		_btn_update.text = "立即更新" if status == "available" else "检查更新"

func show_victory(berries_str: String, time_str: String, deaths_str: String) -> void:
	lbl_v_berries.text = "草莓 " + berries_str
	lbl_v_time.text = "用时 " + time_str
	lbl_v_deaths.text = "重试 " + deaths_str
	victory_overlay.visible = true
	victory_overlay.modulate.a = 0.0
	if _victory_card:
		_victory_card.scale = Vector2(0.92, 0.92)
		_victory_card.pivot_offset = Vector2(270, 220)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(victory_overlay, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _victory_card:
		tw.tween_property(_victory_card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
