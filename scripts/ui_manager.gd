# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name UIManager
extends CanvasLayer

# 1280x720 高清原生 Godot 4 沉浸式 UI：
# 纯键盘 / 手柄操控（默认隐藏鼠标光标，1:1 参考原版《蔚蓝》菜单与选项设置）
# + 官方 Renogare 字体 + 3D 雪山选关实时联动 + 动态立绘对话框 + 通关明信片 + F1 开发者手感实验室
const C = preload("res://scripts/constants.gd")

var game = null
var art = null
var font_main: Font = null

var hud_root: Control
var lbl_berries: Label
var lbl_deaths: Label
var lbl_timer: Label
var lbl_room_name: Label

var tech_banner: PanelContainer
var tech_label: Label

# 非阻塞章节进度地图浮层（structure.md §5 & §7：入分段休息点自动展示，2.2s 最短可读防秒消！）
var chapter_map_panel: PanelContainer
var _cmap_title_lbl: Label
var _cmap_nodes_box: HBoxContainer
var _cmap_visible_t: float = 0.0
var _cmap_active: bool = false
var _victory_map_box: HBoxContainer

var cinema_top: ColorRect
var cinema_bot: ColorRect
var cinema_skip_lbl: Label

var dialog_panel: PanelContainer
var dialog_portrait: TextureRect
var dialog_speaker: Label
var dialog_text: Label
var dialog_hint: Label

var title_overlay: ColorRect
var title_stage: String = "logo" # "logo" | "prompt" | "main_menu"
var _boot_veil: ColorRect
var _boot_logo_box: CenterContainer
var _boot_logo_card: VBoxContainer
var _boot_seq_tween: Tween = null
var _title_prompt_box: VBoxContainer
var _title_press_lbl: Label
var _title_menu_panel: PanelContainer
var _title_menu_btns: Array[Button] = []
var _title_menu_raw_labels: Array[String] = []
var _title_idx: int = 0
var _title_pulse_t: float = 0.0
var lbl_title_stats: Label
var _lbl_update_status: Label
var _latest_release_info: Dictionary = {}

var room_overlay: ColorRect
var _room_card: PanelContainer
var room_grid: GridContainer
var _room_btns: Array[Button] = []
var _room_raw_labels: Array[String] = []
var _room_back_btn: Button
var _room_brief_lbl: Label
var _room_idx: int = 0

var options_overlay: ColorRect
var _options_card: PanelContainer
var _options_btns: Array[Button] = []
var _options_idx: int = 0
var _options_return_to: String = "title" # "title" | "pause"

var controls_overlay: ColorRect
var _controls_card: PanelContainer
var _controls_ok_btn: Button

var pause_overlay: ColorRect
var _pause_card: PanelContainer
var _pause_btns: Array[Button] = []
var _pause_raw_labels: Array[String] = []
var _pause_idx: int = 0

var victory_overlay: ColorRect
var _victory_card: PanelContainer
var _victory_btns: Array[Button] = []
var _victory_raw_labels: Array[String] = []
var _victory_idx: int = 0
var lbl_v_berries: Label
var lbl_v_cassette: Label
var lbl_v_time: Label
var lbl_v_deaths: Label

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
var _upd_btns: Array[Button] = []
var _upd_raw_labels: Array[String] = []
var _upd_idx: int = 0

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

# 手柄摇杆菜单导航防抖/连发计时器
var _joy_nav_dir: String = ""
var _joy_nav_timer: float = 0.0

func setup(p_game, p_art) -> void:
	game = p_game
	art = p_art
	layer = 10
	_init_fonts()
	_preload_portraits()
	_build_hud()
	_build_chapter_map()
	_build_cinema_bars()
	_build_tech_banner()
	_build_dialog_box()
	_build_title_screen()
	_build_room_select()
	_build_options_modal()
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
		"madeline_angry": {"idle": ["madeline/AngryIdle00.png"], "talk": ["madeline/AngryTalk00.png", "madeline/AngryTalk01.png"]},
		"madeline_upset": {"idle": ["madeline/UpsetIdle00.png"], "talk": ["madeline/UpsetTalk00.png", "madeline/UpsetTalk01.png"]}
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

func _make_menu_item(text: String, primary: bool = false, danger: bool = false, sz: int = 15, allow_mouse: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP if allow_mouse else Control.MOUSE_FILTER_IGNORE
	b.set_meta("primary", primary)
	b.set_meta("danger", danger)
	b.add_theme_font_override("font", font_main)
	b.add_theme_font_size_override("font_size", sz)
	_apply_menu_item_visual(b, false, text, false)
	return b

func _apply_menu_item_visual(b: Button, selected: bool, base_text: String, animate_slide: bool = true, slide_px: float = 10.0) -> void:
	var primary: bool = bool(b.get_meta("primary", false))
	var danger: bool = bool(b.get_meta("danger", false))
	b.text = ("▸  " + base_text) if selected else ("    " + base_text)

	if selected:
		var bg := Color("#e63960") if primary else (Color(0.36, 0.12, 0.19, 0.96) if danger else Color(0.14, 0.27, 0.48, 0.98))
		var bd := Color("#ffd1df") if primary else (Color("#ff7b93") if danger else Color("#5ce8ff"))
		var box := _make_box(bg, bd, 2, 6, 14, 8)
		b.add_theme_stylebox_override("normal", box)
		b.add_theme_stylebox_override("hover", box)
		b.add_theme_stylebox_override("pressed", box)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_disabled_color", Color(0.65, 0.72, 0.82, 0.65))
	else:
		var bg := Color(0.36, 0.10, 0.18, 0.78) if primary else Color(0.068, 0.105, 0.195, 0.82)
		var bd := Color(1.0, 0.45, 0.58, 0.42) if primary else (Color(1.0, 0.42, 0.42, 0.35) if danger else Color(0.48, 0.78, 1.0, 0.22))
		var box := _make_box(bg, bd, 1, 6, 14, 8)
		b.add_theme_stylebox_override("normal", box)
		b.add_theme_stylebox_override("hover", box)
		b.add_theme_stylebox_override("pressed", box)
		b.add_theme_color_override("font_color", Color("#f2a4ae") if danger else Color("#c6daf2"))
		b.add_theme_color_override("font_hover_color", Color("#f2a4ae") if danger else Color("#c6daf2"))
		b.add_theme_color_override("font_disabled_color", Color(0.50, 0.58, 0.68, 0.55))

	if animate_slide and slide_px > 0.0:
		var target_x: float = slide_px if selected else 0.0
		var tw := create_tween()
		tw.tween_property(b, "position:x", target_x, 0.13).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)

func _make_footer_hint(text: String, min_w: float = 320.0) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(min_w, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(l, 11, Color("#88b4dc"))
	return l

func _make_hud_pill(icon_key: String, init_text: String) -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_box(Color(0.043, 0.063, 0.118, 0.82), Color(0.53, 0.83, 1.0, 0.26), 1, 4, 10, 4))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	var tex: Texture2D = art.get_c64(icon_key)
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(20, 20)
		h.add_child(tr)
	var lbl := Label.new()
	lbl.text = init_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(lbl, 15, Color("#edf5ff"))
	h.add_child(lbl)
	return {"panel": p, "label": lbl}

func _build_hud() -> void:
	# 1:1 沉浸式纯净游戏 HUD：去除所有鼠标工具栏按钮，专注草莓/死亡/计时与房间名！
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_root.custom_minimum_size = Vector2(1280, 48)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.visible = false
	add_child(hud_root)

	var left := HBoxContainer.new()
	left.position = Vector2(14, 10)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	center_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_p.add_theme_stylebox_override("panel", _make_box(Color(0.043, 0.063, 0.118, 0.78), Color(0.53, 0.83, 1.0, 0.22), 1, 4, 14, 4))
	center_p.position = Vector2(540, 10)
	center_p.custom_minimum_size = Vector2(200, 0)
	hud_root.add_child(center_p)
	lbl_room_name = Label.new()
	lbl_room_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_room_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_room_name.text = "01 · 寒风废墟"
	_style_label(lbl_room_name, 14, Color("#edf5ff"))
	center_p.add_child(lbl_room_name)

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
	cinema_skip_lbl.text = "C / 回车 / Esc 跳过运镜"
	cinema_skip_lbl.position = Vector2(C.CANVAS_W - 216, 12)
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
	dialog_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialog_panel)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 16)
	dialog_panel.add_child(hb)

	var p_frame := PanelContainer.new()
	p_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_frame.add_theme_stylebox_override("panel", _make_box(Color("#1a2342"), Color("#88d4ff"), 2, 42, 4, 4))
	p_frame.custom_minimum_size = Vector2(84, 84)
	hb.add_child(p_frame)

	dialog_portrait = TextureRect.new()
	dialog_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialog_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dialog_portrait.custom_minimum_size = Vector2(76, 76)
	p_frame.add_child(dialog_portrait)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	dialog_speaker = Label.new()
	_style_label(dialog_speaker, 15, Color("#ffd166"))
	vb.add_child(dialog_speaker)

	dialog_text = Label.new()
	dialog_text.custom_minimum_size = Vector2(610, 0)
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
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	return bg

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_title_pulse_t += dt
	if title_overlay and title_overlay.visible and title_stage == "prompt" and _title_press_lbl:
		_title_press_lbl.modulate.a = 0.55 + 0.45 * sin(_title_pulse_t * 3.2)

	# 手柄左摇杆菜单连续导航（零延迟手感 + 顺滑连发）
	if game and not game.bg_throttled and is_menu_active():
		_poll_joy_menu_stick(dt)
	else:
		_joy_nav_dir = ""
		_joy_nav_timer = 0.0

func _poll_joy_menu_stick(dt: float) -> void:
	if Input.get_connected_joypads().is_empty():
		_joy_nav_dir = ""
		return
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var dir := ""
	if absf(ay) >= absf(ax):
		if ay < -0.58: dir = "up"
		elif ay > 0.58: dir = "down"
	else:
		if ax < -0.58: dir = "left"
		elif ax > 0.58: dir = "right"
	if dir == "":
		_joy_nav_dir = ""
		_joy_nav_timer = 0.0
		return
	if dir != _joy_nav_dir:
		_joy_nav_dir = dir
		_joy_nav_timer = 0.32
		menu_navigate(dir)
	else:
		_joy_nav_timer -= dt
		if _joy_nav_timer <= 0.0:
			_joy_nav_timer = 0.13
			menu_navigate(dir)

# ===========================================================================
# 统一纯键盘 / 手柄菜单导航引擎（覆盖所有 7 层界面，彻底告别鼠标！）
# ===========================================================================
func is_menu_active() -> bool:
	if game == null:
		return false
	if update_overlay and update_overlay.visible: return true
	if controls_overlay and controls_overlay.visible: return true
	if options_overlay and options_overlay.visible: return true
	if room_overlay and room_overlay.visible: return true
	if victory_overlay and victory_overlay.visible: return true
	if pause_overlay and pause_overlay.visible: return true
	if game.mode == "title": return true
	if game.mode == "paused" or game.mode == "victory": return true
	return false

func _play_nav_tick(is_up: bool = false) -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_roll_up" if is_up else "ui_roll_down", 0.015, 0.0)

func _play_toggle_tick(enabled: bool) -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_toggle_on" if enabled else "ui_toggle_off", 0.01, 0.0)

func _play_confirm_tick() -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_select", 0.0, -1.0)

func _play_back_tick() -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_unpause", 0.01, -4.0)

func handle_menu_input(event: InputEvent) -> bool:
	if game == null or game._launching_from_3d:
		return false
	# 0. 开机 Logo 动画阶段：按任意键或手柄键可提前丝滑跳过到 3D 雪山标题画面
	if game.mode == "title" and title_stage == "logo" and not update_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var kc: int = event.keycode
			if kc in [KEY_ALT, KEY_CTRL, KEY_SHIFT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_PRINT]:
				return false
			_reveal_title_prompt(true)
			return true
		elif event is InputEventJoypadButton and event.pressed:
			_reveal_title_prompt(true)
			return true
		return false
	# 1. 开场“按任意键开始”界面：接受任意键盘按键或手柄按键（屏蔽纯修饰键与鼠标）
	if game.mode == "title" and title_stage == "prompt" and not update_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var kc: int = event.keycode
			if kc in [KEY_ALT, KEY_CTRL, KEY_SHIFT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_PRINT]:
				return false
			enter_title_main_menu(false)
			return true
		elif event is InputEventJoypadButton and event.pressed:
			enter_title_main_menu(false)
			return true
		return false

	# 2. 键盘方向 / 确认 / 返回映射
	if event is InputEventKey and event.pressed:
		var kc: int = event.keycode
		if kc == KEY_UP or kc == KEY_W:
			return menu_navigate("up")
		elif kc == KEY_DOWN or kc == KEY_S:
			return menu_navigate("down")
		elif kc == KEY_LEFT or kc == KEY_A:
			return menu_navigate("left")
		elif kc == KEY_RIGHT or kc == KEY_D:
			return menu_navigate("right")
		elif not event.echo:
			if kc == KEY_C or kc == KEY_J or kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER:
				return menu_navigate("confirm")
			elif kc == KEY_X or kc == KEY_K or kc == KEY_ESCAPE or kc == KEY_BACKSPACE:
				return menu_navigate("back")
			elif kc == KEY_M:
				game.toggle_mute()
				return true
		return false

	# 3. 手柄十字键 / A确认 / B返回 / Start恢复
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: return menu_navigate("up")
			JOY_BUTTON_DPAD_DOWN: return menu_navigate("down")
			JOY_BUTTON_DPAD_LEFT: return menu_navigate("left")
			JOY_BUTTON_DPAD_RIGHT: return menu_navigate("right")
			JOY_BUTTON_A: return menu_navigate("confirm")
			JOY_BUTTON_B, JOY_BUTTON_START: return menu_navigate("back")
	return false

func menu_navigate(action: String) -> bool:
	# 按弹窗层级从顶到底路由，绝不穿透！
	if update_overlay and update_overlay.visible:
		return _nav_update_modal(action)
	if controls_overlay and controls_overlay.visible:
		if action == "confirm" or action == "back":
			_play_back_tick()
			close_controls()
			return true
		return true
	if options_overlay and options_overlay.visible:
		return _nav_options(action)
	if room_overlay and room_overlay.visible:
		return _nav_room_select(action)
	if victory_overlay and victory_overlay.visible:
		return _nav_victory(action)
	if pause_overlay and pause_overlay.visible:
		return _nav_pause(action)
	if game and game.mode == "title" and title_stage == "main_menu":
		return _nav_title_main(action)
	return false

func _nav_title_main(action: String) -> bool:
	var n := _title_menu_btns.size()
	if n == 0:
		return false
	if action == "up":
		_title_idx = (_title_idx - 1 + n) % n
		_play_nav_tick(true)
		_refresh_title_selection(true)
		return true
	elif action == "down":
		_title_idx = (_title_idx + 1) % n
		_play_nav_tick(false)
		_refresh_title_selection(true)
		return true
	elif action == "confirm":
		_activate_title_item(_title_idx)
		return true
	return false

func _activate_title_item(idx: int) -> void:
	match idx:
		0:
			game.launch_from_title(0, true)
		1:
			_play_confirm_tick()
			open_room_select()
		2:
			_play_confirm_tick()
			open_options("title")
		3:
			_play_confirm_tick()
			open_controls()
		4:
			_play_back_tick()
			_fade_and_quit()

func _refresh_title_selection(animate: bool = true) -> void:
	for i in range(_title_menu_btns.size()):
		_apply_menu_item_visual(_title_menu_btns[i], i == _title_idx, _title_menu_raw_labels[i], animate, 10.0)

func _nav_room_select(action: String) -> bool:
	var room_cnt := _room_btns.size()
	var back_idx := room_cnt
	if action == "back":
		_play_back_tick()
		close_room_select()
		return true
	elif action == "confirm":
		if _room_idx == back_idx:
			_play_back_tick()
			close_room_select()
		else:
			if game.mode == "title":
				game.launch_from_title(_room_idx, true)
			else:
				room_overlay.visible = false
				game.start_landmark(_room_idx, false)
		return true
	elif action == "up" or action == "left":
		_room_idx = (_room_idx - 1 + room_cnt + 1) % (room_cnt + 1)
		_on_room_idx_changed()
		return true
	elif action == "down" or action == "right":
		_room_idx = (_room_idx + 1) % (room_cnt + 1)
		_on_room_idx_changed()
		return true
	return false

func _on_room_idx_changed() -> void:
	_play_nav_tick()
	_refresh_room_selection()
	if _room_idx < _room_btns.size() and game and game.mode == "title" and game.mountain_3d:
		game.mountain_3d.set_room_focus(_room_idx)

func _refresh_room_selection() -> void:
	for i in range(_room_btns.size()):
		_apply_menu_item_visual(_room_btns[i], i == _room_idx, _room_raw_labels[i], false, 0.0)
	if _room_back_btn:
		_apply_menu_item_visual(_room_back_btn, _room_idx == _room_btns.size(), "返回", false, 0.0)
	if _room_brief_lbl:
		const STAGE_BRIEFS := [
			"3D 地标：遗忘都市石拱门 · 寒风栈道  |  雪坡篝火启程 + 高台爬檐练习 + 吊刺闸门与天窗暗窖",
			"3D 地标：废墟大钟楼 · 三岔弹跳竖井  |  双层门厅隔梁望莓 + 爬中柱反跳西翼 1-2W 回环登三楼",
			"3D 地标：遗迹拱院 · 落石古道  |  侧抓坠石抽塞开顶 + 零冲刺飞翼塔 1-3U + 落石古道",
			"3D 地标：悬崖断桥 · 崩塌晶渊  |  竖直崩塌壁专场 + 绿水晶四扣断桥 + 下冲破开桥墩密室",
			"3D 地标：十字街口 · 立体换乘枢  |  爬信号塔顶翻檐 & 坐滑块慢回程车直穿顶窗进高架 1-5U",
			"3D 地标：1B 调度厅 · 三层中枢  |  高架空降汇流 + 5px 下蹲钻底刺入地下磁带暗渠 1-6U (♪)",
			"3D 地标：暴风雪断崖 · 双线风岭  |  3px 背风影爬 11 格巨石碑 + 顺风 12 格反跳 + 暴风裂谷",
			"3D 地标：纪念碑营地 · 终局与释放  |  主峡谷交响 / 高空鹰脊线双门入暮色营地高崖观景"
		]
		if _room_idx >= 0 and _room_idx < STAGE_BRIEFS.size():
			_room_brief_lbl.text = STAGE_BRIEFS[_room_idx]
		else:
			_room_brief_lbl.text = "返回主菜单继续探索整座蔚蓝雪峰"

func _nav_options(action: String) -> bool:
	var n := _options_btns.size()
	if n == 0:
		return false
	if action == "back":
		_play_back_tick()
		close_options()
		return true
	elif action == "up":
		_options_idx = (_options_idx - 1 + n) % n
		_play_nav_tick(true)
		refresh_options_labels()
		return true
	elif action == "down":
		_options_idx = (_options_idx + 1) % n
		_play_nav_tick(false)
		refresh_options_labels()
		return true
	elif action == "left" or action == "right" or action == "confirm":
		var dir := -1 if action == "left" else 1
		_activate_option_row(_options_idx, dir, action == "confirm")
		return true
	return false

func _activate_option_row(idx: int, dir: int, is_confirm: bool) -> void:
	match idx:
		0:
			game.toggle_fullscreen()
			_play_toggle_tick(game.fullscreen_enabled)
		1:
			game.set_bgm_option(not game.audio.bgm_enabled)
			_play_toggle_tick(game.audio.bgm_enabled)
		2:
			game.toggle_mute()
			_play_toggle_tick(not game.audio.muted)
		3:
			game.toggle_grab_mode()
			_play_toggle_tick(game.grab_toggle_mode)
		4:
			game.cycle_screen_shake(dir)
			_play_toggle_tick(game.screen_shake_scale > 0.05)
		5:
			game.set_rumble_option(not bool(game.phys.get("rumble_enabled", true)))
			_play_toggle_tick(bool(game.phys.get("rumble_enabled", true)))
		6:
			game.set_tech_toast_option(not game.show_tech_toast)
			_play_toggle_tick(game.show_tech_toast)
		7:
			if is_confirm:
				_play_confirm_tick()
				if String(_latest_release_info.get("status", "")) == "update_available":
					open_update_modal(_latest_release_info)
				else:
					game.check_for_updates()
		8:
			if is_confirm:
				_play_back_tick()
				close_options()

func _nav_pause(action: String) -> bool:
	var n := _pause_btns.size()
	if n == 0:
		return false
	if action == "back":
		game.resume_game()
		return true
	elif action == "up":
		_pause_idx = (_pause_idx - 1 + n) % n
		_play_nav_tick(true)
		_refresh_pause_selection(true)
		return true
	elif action == "down":
		_pause_idx = (_pause_idx + 1) % n
		_play_nav_tick(false)
		_refresh_pause_selection(true)
		return true
	elif action == "confirm":
		_activate_pause_item(_pause_idx)
		return true
	return false

func _activate_pause_item(idx: int) -> void:
	match idx:
		0:
			game.resume_game()
		1:
			game.resume_game()
			game.retry_current_room()
		2:
			_play_confirm_tick()
			pause_overlay.visible = false
			open_room_select()
		3:
			_play_confirm_tick()
			pause_overlay.visible = false
			open_options("pause")
		4:
			_play_confirm_tick()
			open_controls()
		5:
			_play_confirm_tick()
			pause_overlay.visible = false
			game.start_chapter(0, true)
		6:
			_play_back_tick()
			game.back_to_title()
		7:
			_play_back_tick()
			_fade_and_quit()

func _refresh_pause_selection(animate: bool = true) -> void:
	for i in range(_pause_btns.size()):
		_apply_menu_item_visual(_pause_btns[i], i == _pause_idx, _pause_raw_labels[i], animate, 8.0)

func _nav_victory(action: String) -> bool:
	var n := _victory_btns.size()
	if n == 0:
		return false
	if action == "left" or action == "up":
		_victory_idx = (_victory_idx - 1 + n) % n
		_play_nav_tick()
		_refresh_victory_selection()
		return true
	elif action == "right" or action == "down":
		_victory_idx = (_victory_idx + 1) % n
		_play_nav_tick()
		_refresh_victory_selection()
		return true
	elif action == "confirm":
		_play_confirm_tick()
		victory_overlay.visible = false
		match _victory_idx:
			0: game.start_chapter(0, true)
			1: open_room_select()
			2: game.back_to_title()
		return true
	elif action == "back":
		_play_back_tick()
		victory_overlay.visible = false
		game.back_to_title()
		return true
	return false

func _refresh_victory_selection() -> void:
	for i in range(_victory_btns.size()):
		_apply_menu_item_visual(_victory_btns[i], i == _victory_idx, _victory_raw_labels[i], false, 0.0)

func _nav_update_modal(action: String) -> bool:
	var n := _upd_btns.size()
	if n == 0:
		return false
	if action == "back":
		_play_back_tick()
		game.cancel_update_download()
		close_update_modal()
		return true
	elif action == "left" or action == "up":
		_upd_idx = (_upd_idx - 1 + n) % n
		_play_nav_tick()
		_refresh_update_selection()
		return true
	elif action == "right" or action == "down":
		_upd_idx = (_upd_idx + 1) % n
		_play_nav_tick()
		_refresh_update_selection()
		return true
	elif action == "confirm":
		match _upd_idx:
			0:
				if not _upd_btn_install.disabled:
					_play_confirm_tick()
					_upd_btn_install.disabled = true
					_upd_progress.visible = true
					_upd_progress.value = 0.0
					game.start_update_download(_latest_release_info)
			1:
				var u := String(_latest_release_info.get("html_url", ""))
				if u != "":
					_play_confirm_tick()
					OS.shell_open(u)
			2:
				_play_back_tick()
				game.cancel_update_download()
				close_update_modal()
		return true
	return false

func _refresh_update_selection() -> void:
	for i in range(_upd_btns.size()):
		_apply_menu_item_visual(_upd_btns[i], i == _upd_idx, _upd_raw_labels[i], false, 0.0)

# ===========================================================================
# 标题画面与原版风格主菜单
# ===========================================================================
func _build_title_screen() -> void:
	title_overlay = _make_modal_overlay(0.0)

	# 1. 开场提示层（1:1 原版《蔚蓝》无边框天空主标题 + 纯键盘/手柄提示）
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
	_title_press_lbl.text = "按 C / 空格 / 回车 / 手柄 A 开始攀登"
	_title_press_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_press_lbl, 16, Color("#edf8ff"))
	pill.add_child(_title_press_lbl)

	# 2. 侧滑玻璃感主菜单（纯键盘/手柄导航，彻底脱离鼠标！固定宽度与精确折行宽度，绝不撑出 720p 画面底边！）
	_title_menu_panel = PanelContainer.new()
	_title_menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_menu_panel.add_theme_stylebox_override("panel", _make_box(Color(0.042, 0.064, 0.132, 0.80), Color(0.48, 0.84, 1.0, 0.38), 2, 12, 26, 20))
	_title_menu_panel.position = Vector2(-460, 62)
	_title_menu_panel.custom_minimum_size = Vector2(424, 588)
	_title_menu_panel.size = Vector2(424, 588)
	_title_menu_panel.visible = false
	title_overlay.add_child(_title_menu_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 9)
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

	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 8); vb.add_child(sp)

	_title_menu_btns.clear()
	_title_menu_raw_labels = [
		"攀登雪山（第一章）",
		"选择关卡（1-1 ~ 1-8 · 3D 巡览）",
		"选项设置（显示 / 音频 / 手感）",
		"操作与进阶身法",
		"退出游戏"
	]
	var specs := [
		{"primary": true, "danger": false, "sz": 16},
		{"primary": false, "danger": false, "sz": 15},
		{"primary": false, "danger": false, "sz": 15},
		{"primary": false, "danger": false, "sz": 15},
		{"primary": false, "danger": true, "sz": 14}
	]
	for i in range(_title_menu_raw_labels.size()):
		var b := _make_menu_item(_title_menu_raw_labels[i], specs[i]["primary"], specs[i]["danger"], specs[i]["sz"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(b)
		_title_menu_btns.append(b)

	var sp2 := Control.new(); sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp2)

	lbl_title_stats = Label.new()
	lbl_title_stats.custom_minimum_size = Vector2(368, 0)
	lbl_title_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl_title_stats, 13, Color("#ffd166"))
	vb.add_child(lbl_title_stats)

	_lbl_update_status = Label.new()
	_lbl_update_status.custom_minimum_size = Vector2(368, 0)
	_lbl_update_status.text = "版本 v%s · 可在「选项设置」中检查更新" % app_ver
	_lbl_update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_lbl_update_status, 11, Color("#7cd8ff"))
	vb.add_child(_lbl_update_status)

	var nav_hint := Label.new()
	nav_hint.custom_minimum_size = Vector2(368, 0)
	nav_hint.text = "↑↓ / WS 选择   ·   C / 空格 / 回车 确认   ·   F11 切换窗口"
	nav_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(nav_hint, 11, Color("#9bb6d6"))
	vb.add_child(nav_hint)

	var disc := Label.new()
	disc.custom_minimum_size = Vector2(368, 0)
	disc.text = "原创代码遵循 MITNC-1.1 协议 · 非官方同人作品，与 Celeste 官方团队无关，附带 Celeste 64 素材版权归 Maddy Makes Games, Inc. 所有，仅限非商业用途。"
	disc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(disc, 10, Color(0.62, 0.72, 0.85, 0.78))
	vb.add_child(disc)

	_refresh_title_selection(false)

	# 3. 1:1 电影感开机 Logo 渐显过场（像素雪山徽标 + 官方 ui_gameboot 钟鸣 + 远处风雪渐起 -> 无缝拉开 3D 蔚蓝雪山！）
	_boot_veil = ColorRect.new()
	_boot_veil.color = Color("#070a15")
	_boot_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_overlay.add_child(_boot_veil)

	_boot_logo_box = CenterContainer.new()
	_boot_logo_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_logo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_overlay.add_child(_boot_logo_box)

	_boot_logo_card = VBoxContainer.new()
	_boot_logo_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_boot_logo_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_logo_card.add_theme_constant_override("separation", 14)
	_boot_logo_box.add_child(_boot_logo_card)

	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_logo_card.add_child(icon_center)
	var logo_tex_path := "res://assets/branding/app_icon.png"
	if ResourceLoader.exists(logo_tex_path):
		var logo_tr := TextureRect.new()
		logo_tr.texture = load(logo_tex_path)
		logo_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_tr.custom_minimum_size = Vector2(128, 128)
		logo_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_center.add_child(logo_tr)

	var b_title := Label.new()
	b_title.text = "AZURE PEAK"
	b_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(b_title, 44, Color.WHITE)
	_boot_logo_card.add_child(b_title)

	var b_sub := Label.new()
	b_sub.text = "蔚 蓝 山 巅  ·  A CELESTE FAN TRIBUTE"
	b_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(b_sub, 14, Color("#7cd8ff"))
	_boot_logo_card.add_child(b_sub)

	_play_boot_intro_reveal()

func _play_boot_intro_reveal() -> void:
	title_stage = "logo"
	title_overlay.visible = true
	_title_prompt_box.visible = false
	_title_menu_panel.visible = false
	_boot_veil.visible = true
	_boot_veil.modulate.a = 1.0
	_boot_logo_box.visible = true
	_boot_logo_card.modulate.a = 0.0
	_boot_logo_card.scale = Vector2(0.93, 0.93)
	_boot_logo_card.pivot_offset = Vector2(220, 110)

	# 1. 开机瞬间：官方原版 ui_gameboot 钟鸣响起，0.65s 后雪山风雪声从远方山谷缓缓涌入！
	if game and game.audio:
		game.audio.stop_bgm(0.0)
		game.audio.play_stinger("ui_gameboot")
		game.audio.fade_ambience_to(AudioManager.AMB_BOOT_DB, 2.2, 0.65)

	if _boot_seq_tween != null and _boot_seq_tween.is_valid():
		_boot_seq_tween.kill()
	_boot_seq_tween = create_tween()
	_boot_seq_tween.tween_property(_boot_logo_card, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_boot_seq_tween.parallel().tween_property(_boot_logo_card, "scale", Vector2.ONE, 1.80).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_boot_seq_tween.tween_interval(1.05)
	_boot_seq_tween.tween_property(_boot_logo_card, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_boot_seq_tween.tween_callback(func(): _reveal_title_prompt(false))

func _reveal_title_prompt(skipped_logo: bool) -> void:
	if _boot_seq_tween != null and _boot_seq_tween.is_valid():
		_boot_seq_tween.kill()
		_boot_seq_tween = null
	title_stage = "prompt"
	_boot_logo_box.visible = false
	_title_prompt_box.visible = true
	_title_prompt_box.modulate.a = 0.0
	_title_prompt_box.position.y = 66.0

	# 2. 揭示 3D 雪山：风雪呼啸声抬升至开阔雪峰感，随后优雅淡入官方标题曲 Celeste_Fragments_-_Title_Screen！
	if game and game.audio:
		if skipped_logo:
			game.audio.stop_stinger(0.35)
		game.audio.fade_ambience_to(AudioManager.AMB_TITLE_DB, 1.5, 0.0)
		game.audio.play_bgm_track("title", AudioManager.BGM_TITLE_DB, 3.0, 0.45 if skipped_logo else 1.25)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_boot_veil, "modulate:a", 0.0, 0.95 if not skipped_logo else 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_prompt_box, "modulate:a", 1.0, 0.85).set_delay(0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_prompt_box, "position:y", 44.0, 0.90).set_delay(0.20).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): _boot_veil.visible = false)

func enter_title_main_menu(from_gameplay: bool = false) -> void:
	if _boot_seq_tween != null and _boot_seq_tween.is_valid():
		_boot_seq_tween.kill()
		_boot_seq_tween = null
	title_stage = "main_menu"
	title_overlay.visible = true
	_boot_veil.visible = false
	_boot_logo_box.visible = false
	if game and game.audio and not from_gameplay:
		# 主菜单滑入：风雪略退居幕后，响起 1 遍清澈开场和弦；
		# 若官方标题曲已在播则柔和压低让和弦呼吸后再渐回；若尚未起播则等和弦自然衰减 2.0s 后再丝滑淡入！
		game.audio.fade_ambience_to(AudioManager.AMB_MENU_DB, 1.0, 0.0)
		game.audio.play_stinger("ui_start")
		if game.audio.is_bgm_playing() and game.audio.get_active_bgm_key() == "title":
			game.audio.duck_bgm_briefly(-15.5, 1.35, AudioManager.BGM_TITLE_DB, 1.6)
		else:
			game.audio.play_bgm_track("title", AudioManager.BGM_TITLE_DB, 2.2, 2.0)
	if game and game.mountain_3d:
		game.mountain_3d.set_view("main_menu")

	if _title_prompt_box.visible:
		var tw_out := create_tween().set_parallel(true)
		tw_out.tween_property(_title_prompt_box, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_out.tween_property(_title_prompt_box, "position:y", 52.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_out.chain().tween_callback(func(): _title_prompt_box.visible = false)

	_title_menu_panel.visible = true
	_title_menu_panel.position = Vector2(-440, 62)
	_title_menu_panel.modulate.a = 0.0
	_refresh_title_selection(false)
	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(_title_menu_panel, "position:x", 54.0, 0.46).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_title_menu_panel, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in range(_title_menu_btns.size()):
		var b: Button = _title_menu_btns[i]
		b.modulate.a = 0.0
		var bt := create_tween()
		bt.tween_property(b, "modulate:a", 1.0, 0.26).set_delay(0.08 + float(i) * 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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

# ===========================================================================
# 选关界面（方向键切房同步驱动右侧 3D 雪山镜头攀升预览！）
# ===========================================================================
func _build_room_select() -> void:
	room_overlay = _make_modal_overlay(0.0)
	room_overlay.visible = false

	_room_card = PanelContainer.new()
	_room_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_card.add_theme_stylebox_override("panel", _make_box(Color(0.042, 0.064, 0.132, 0.88), Color(0.53, 0.83, 1.0, 0.44), 2, 12, 22, 16))
	_room_card.position = Vector2(46, 56)
	_room_card.custom_minimum_size = Vector2(404, 600)
	room_overlay.add_child(_room_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 7)
	_room_card.add_child(vb)

	var title := Label.new(); title.text = "第一章《遗忘都市》· 章节选关"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 19, Color.WHITE); vb.add_child(title)

	var tip := Label.new(); tip.text = "↑↓ / ←→ 顺序切换 1-1 ~ 1-8，右侧 3D 雪山同步攀升"; tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(tip, 11, Color("#7cd8ff")); vb.add_child(tip)

	room_grid = GridContainer.new()
	room_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_grid.columns = 1
	room_grid.add_theme_constant_override("h_separation", 0)
	room_grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(room_grid)

	var brief_box := PanelContainer.new()
	brief_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief_box.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.10, 0.20, 0.72), Color(0.45, 0.82, 1.0, 0.26), 1, 8, 10, 7))
	vb.add_child(brief_box)
	_room_brief_lbl = Label.new()
	_room_brief_lbl.custom_minimum_size = Vector2(340, 0)
	_room_brief_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_brief_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_room_brief_lbl, 11, Color("#d4ecff"))
	brief_box.add_child(_room_brief_lbl)

	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sp)

	_room_back_btn = _make_menu_item("返回", false, false, 13)
	_room_back_btn.custom_minimum_size = Vector2(356, 34)
	vb.add_child(_room_back_btn)
	vb.add_child(_make_footer_hint("↑↓ / ←→ 顺序选关   ·   C / 回车 出发   ·   X / Esc 返回", 356.0))

func open_room_select() -> void:
	for ch in room_grid.get_children():
		ch.queue_free()
	_room_btns.clear()
	_room_raw_labels.clear()

	var is_title: bool = (game.mode == "title")
	room_overlay.color = Color(0.02, 0.03, 0.07, 0.0 if is_title else 0.58)
	var target_x: float = 46.0 if is_title else 438.0
	var cur_lm := int(game.room.get("landmark_id", 0)) if not game.room.is_empty() else 0
	_room_idx = 0 if is_title else clampi(cur_lm, 0, game.LANDMARK_TITLES.size() - 1)

	if is_title and _title_menu_panel.visible:
		var t_hide := create_tween().set_parallel(true)
		t_hide.tween_property(_title_menu_panel, "position:x", -460.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t_hide.tween_property(_title_menu_panel, "modulate:a", 0.0, 0.24)
		t_hide.chain().tween_callback(func(): _title_menu_panel.visible = false)
	if is_title and game.mountain_3d:
		game.mountain_3d.set_room_focus(_room_idx)
		game.mountain_3d.set_view("room_select")

	var saved_visited: Array = game.save_data.get("visited_rooms", [])
	for lm_i in range(game.LANDMARK_TITLES.size()):
		var berry_ids: Dictionary = {}
		var cassette_ids: Dictionary = {}
		var opt_visited := false
		for r in game.rooms_data:
			var r_lm := int(r.get("landmark_id", int(r.get("id", 0))))
			if r_lm != lm_i:
				continue
			if String(r.get("kind", "main")) == "optional":
				var rid := String(r.get("room_id", ""))
				if game.session_visited_rooms.has(rid) or saved_visited.has(rid):
					opt_visited = true
			for e in r.get("entities", []):
				if e["type"] == "berry":
					berry_ids[String(e["id"])] = true
				elif e["type"] == "cassette":
					cassette_ids[String(e["id"])] = true
		var got_cnt := 0
		var tot_cnt := berry_ids.size()
		for bid in berry_ids.keys():
			if game.is_berry_saved(bid) or game.session_berries.has(bid):
				got_cnt += 1
		var stars := ""
		for s_i in range(tot_cnt):
			stars += "★" if s_i < got_cnt else "☆"
		var suffix := ("  [" + stars + "]") if tot_cnt > 0 else ""
		if not cassette_ids.is_empty():
			var got_cas := false
			for cid in cassette_ids.keys():
				if game.has_cassette(cid):
					got_cas = true
			suffix += " [♪]" if got_cas else " [♩]"
		if opt_visited:
			suffix += " ◈"
		var label_txt: String = game.LANDMARK_TITLES[lm_i] + suffix
		var b := _make_menu_item(label_txt, lm_i == cur_lm and not is_title, false, 13)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(356, 36)
		room_grid.add_child(b)
		_room_btns.append(b)
		_room_raw_labels.append(label_txt)

	_refresh_room_selection()
	room_overlay.visible = true
	room_overlay.modulate.a = 0.0
	_room_card.position = Vector2(target_x - 48.0, 56.0)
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

# ===========================================================================
# 原版《蔚蓝》风格「选项设置」面板（全键盘 / 手柄 ←→ 调节）
# ===========================================================================
func _build_options_modal() -> void:
	options_overlay = _make_modal_overlay(0.58)
	options_overlay.visible = false
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	options_overlay.add_child(center)

	_options_card = PanelContainer.new()
	_options_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_options_card.add_theme_stylebox_override("panel", _make_box(Color(0.042, 0.064, 0.136, 0.95), Color(0.53, 0.83, 1.0, 0.46), 2, 12, 28, 20))
	_options_card.custom_minimum_size = Vector2(560, 0)
	center.add_child(_options_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 7)
	_options_card.add_child(vb)

	var title := Label.new(); title.text = "选项设置 · OPTIONS"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 22, Color.WHITE); vb.add_child(title)

	_options_btns.clear()
	for i in range(9):
		var b := _make_menu_item("", i == 8, false, 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if i < 8 else HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(b)
		_options_btns.append(b)

	vb.add_child(_make_footer_hint("↑↓ 选择   ·   ←→ / C 切换设置   ·   X / Esc 返回"))

func refresh_options_labels() -> void:
	if _options_btns.size() < 9 or game == null:
		return
	var app_ver := String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var shake_txt := "100%"
	if game.screen_shake_scale <= 0.05:
		shake_txt = "关闭"
	elif game.screen_shake_scale < 0.75:
		shake_txt = "50%"
	var upd_val := "v%s · 按确认检查" % app_ver
	if String(_latest_release_info.get("status", "")) == "update_available":
		upd_val = "发现新版本 %s · 按确认更新" % String(_latest_release_info.get("latest_version", ""))
	elif _lbl_update_status and _lbl_update_status.text != "" and not _lbl_update_status.text.contains("选项设置"):
		upd_val = _lbl_update_status.text

	var labels: Array[String] = [
		"显示模式：      ◀ %s ▶" % ("无边框全屏" if game.fullscreen_enabled else "窗口模式 (1280×720)"),
		"背景雪山音乐：  ◀ %s ▶" % ("开启" if game.audio.bgm_enabled else "关闭"),
		"总音频输出：    ◀ %s ▶" % ("静音" if game.audio.muted else "正常"),
		"抓墙攀爬模式：  ◀ %s ▶" % ("按键切换" if game.grab_toggle_mode else "按住抓取"),
		"屏幕震动强度：  ◀ %s ▶" % shake_txt,
		"原生手柄震动：  ◀ %s ▶" % ("开启" if bool(game.phys.get("rumble_enabled", true)) else "关闭"),
		"进阶身法提示：  ◀ %s ▶" % ("开启" if game.show_tech_toast else "关闭"),
		"检查在线更新：  %s" % upd_val,
		"返回"
	]
	for i in range(9):
		_apply_menu_item_visual(_options_btns[i], i == _options_idx, labels[i], false, 0.0)

	# 同步 F1 调试实验室复选框状态（若开启）
	if chk_bgm: chk_bgm.button_pressed = game.audio.bgm_enabled
	if chk_rumble: chk_rumble.button_pressed = bool(game.phys.get("rumble_enabled", true))
	if chk_tech: chk_tech.button_pressed = game.show_tech_toast

func open_options(return_to: String = "title") -> void:
	_options_return_to = return_to
	_options_idx = 0
	if return_to == "title" and game.mountain_3d:
		game.mountain_3d.set_view("controls")
	refresh_options_labels()
	options_overlay.visible = true
	options_overlay.modulate.a = 0.0
	_options_card.scale = Vector2(0.94, 0.94)
	_options_card.pivot_offset = Vector2(280, 220)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(options_overlay, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_options_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_options(instant: bool = false) -> void:
	if instant:
		options_overlay.visible = false
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(options_overlay, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_options_card, "scale", Vector2(0.95, 0.95), 0.16)
	tw.chain().tween_callback(func():
		options_overlay.visible = false
		if _options_return_to == "title" and game.mode == "title":
			if game.mountain_3d:
				game.mountain_3d.set_view("main_menu")
		elif _options_return_to == "pause" and game.mode == "paused":
			show_pause()
	)

# ===========================================================================
# 操作与进阶身法说明
# ===========================================================================
func _build_controls_modal() -> void:
	controls_overlay = _make_modal_overlay(0.55)
	controls_overlay.visible = false
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	controls_overlay.add_child(center)

	_controls_card = PanelContainer.new()
	_controls_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.138, 0.94), Color(0.53, 0.83, 1.0, 0.45), 2, 12, 28, 22))
	_controls_card.custom_minimum_size = Vector2(720, 0)
	center.add_child(_controls_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	_controls_card.add_child(vb)

	var title := Label.new(); title.text = "操作与原版进阶身法"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 22, Color.WHITE); vb.add_child(title)

	var body := Label.new()
	body.custom_minimum_size = Vector2(660, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = """【纯键盘 / 手柄操作（支持原生手柄震动）】
• 方向键 / WASD / 左摇杆：移动与 8 向瞄准     • C / J / 空格 / 手柄 A：跳跃、蹬墙跳与确认
• X / K / Shift / 手柄 X/B：8 向冲刺与取消返回  • Z / L / Ctrl / 手柄 LB/RB：抓墙攀爬
• E / F / 回车 / 手柄 Y：查看路牌（独立交互键，绝不与跳跃/上键冲突！）
• R / Back：极速重试   • Esc / Start：暂停菜单   • F11 / Alt+Enter：无边框全屏切换   • F1：手感实验室

【纯第一章《遗忘都市》机制与进阶身法】
• 土狼时间 (6帧) & 跳跃缓冲 (6帧) & 4px 头顶/冲刺角落校正；跳板完全还原 AutoJump 满高度弹跳
• 超级跳 (Super) & 凌波微步 (WaveDash)：低空斜下冲刺触地起跳，爆发 325 px/s 且保留冲刺！
• 蹭墙跳 (Wallbounce) & 中性蹬墙跳 (Neutral)：垂直上冲擦过墙边 5px 内按跳超高弹起！
• 红绿灯滑块 (ZipMover) & 动量甩尾 (LiftBoost)：抓住无刺侧壁或站在滑块顶面，趁高速冲刺瞬间起跳甩飞！
• 巨石坠落块 (FallingBlock) & 裂纹暗墙 & 竖直崩塌墙：踩踏/抓取触发坠落借力或铺桥；冲刺撞碎暗墙密室；强风中按 ↓ 下蹲或贴迎风墙 3px 内完全抗风！"""
	_style_label(body, 14, Color("#dceaff"))
	vb.add_child(body)

	_controls_ok_btn = _make_menu_item("明白了", true, false, 15)
	_apply_menu_item_visual(_controls_ok_btn, true, "明白了（按 C / 回车 / Esc 返回）", false, 0.0)
	vb.add_child(_controls_ok_btn)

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

# ===========================================================================
# 暂停菜单
# ===========================================================================
func _build_pause_menu() -> void:
	pause_overlay = _make_modal_overlay(0.58)
	pause_overlay.visible = false
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(center)

	_pause_card = PanelContainer.new()
	_pause_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.138, 0.94), Color(0.53, 0.83, 1.0, 0.45), 2, 12, 28, 20))
	_pause_card.custom_minimum_size = Vector2(380, 0)
	center.add_child(_pause_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 7)
	_pause_card.add_child(vb)

	var title := Label.new(); title.text = "已暂停 · PAUSED"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 22, Color.WHITE); vb.add_child(title)

	_pause_btns.clear()
	_pause_raw_labels = [
		"继续攀登",
		"重试当前关卡 (R)",
		"选择关卡 (1-1 ~ 1-8)",
		"选项设置",
		"操作与身法说明",
		"重新开始整章",
		"返回主标题",
		"退出游戏"
	]
	var pspecs := [
		{"primary": true, "danger": false},
		{"primary": false, "danger": false},
		{"primary": false, "danger": false},
		{"primary": false, "danger": false},
		{"primary": false, "danger": false},
		{"primary": false, "danger": true},
		{"primary": false, "danger": false},
		{"primary": false, "danger": true}
	]
	for i in range(_pause_raw_labels.size()):
		var b := _make_menu_item(_pause_raw_labels[i], pspecs[i]["primary"], pspecs[i]["danger"], 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(b)
		_pause_btns.append(b)

	vb.add_child(_make_footer_hint("↑↓ 选择   ·   C / 回车 确认   ·   X / Esc 继续"))
	_refresh_pause_selection(false)

func show_pause() -> void:
	_pause_idx = 0
	_refresh_pause_selection(false)
	pause_overlay.visible = true
	pause_overlay.modulate.a = 0.0
	_pause_card.scale = Vector2(0.92, 0.92)
	_pause_card.pivot_offset = Vector2(190, 200)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pause_overlay, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pause_card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func hide_pause() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pause_overlay, "modulate:a", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_pause_card, "scale", Vector2(0.94, 0.94), 0.15)
	tw.chain().tween_callback(func(): pause_overlay.visible = false)

# ===========================================================================
# 登顶明信片
# ===========================================================================
func _build_victory_postcard() -> void:
	victory_overlay = _make_modal_overlay(0.65)
	victory_overlay.visible = false
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	victory_overlay.add_child(center)

	_victory_card = PanelContainer.new()
	_victory_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_card.add_theme_stylebox_override("panel", _make_box(Color(0.065, 0.095, 0.19, 0.96), Color("#ffd166"), 2, 12, 26, 22))
	_victory_card.custom_minimum_size = Vector2(540, 0)
	center.add_child(_victory_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	_victory_card.add_child(vb)

	var pc_tex: Texture2D = art.get_c64("postcard_city")
	if pc_tex:
		var tr := TextureRect.new()
		tr.texture = pc_tex
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(488, 280)
		vb.add_child(tr)

	var h2 := Label.new(); h2.text = "第一章《遗忘都市》通关！"; h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(h2, 26, Color.WHITE); vb.add_child(h2)

	var q := Label.new(); q.text = "“深呼吸。你能做到的。” · 遗忘都市纪念碑营地"; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(q, 14, Color("#93acc9")); vb.add_child(q)

	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 22)
	vb.add_child(stats)
	lbl_v_berries = Label.new(); _style_label(lbl_v_berries, 17, Color("#ffd166")); stats.add_child(lbl_v_berries)
	lbl_v_cassette = Label.new(); _style_label(lbl_v_cassette, 17, Color("#ff8cf0")); stats.add_child(lbl_v_cassette)
	lbl_v_time = Label.new(); _style_label(lbl_v_time, 17, Color("#48e5ff")); stats.add_child(lbl_v_time)
	lbl_v_deaths = Label.new(); _style_label(lbl_v_deaths, 17, Color("#ff6e82")); stats.add_child(lbl_v_deaths)

	_victory_map_box = HBoxContainer.new()
	_victory_map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_map_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_victory_map_box.add_theme_constant_override("separation", 6)
	vb.add_child(_victory_map_box)

	var acts := HBoxContainer.new()
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 10)
	vb.add_child(acts)

	_victory_btns.clear()
	_victory_raw_labels = ["再次攀登", "补全草莓", "返回主标题"]
	for i in range(3):
		var b := _make_menu_item(_victory_raw_labels[i], i == 0, false, 14)
		acts.add_child(b)
		_victory_btns.append(b)
	vb.add_child(_make_footer_hint("←→ 选择   ·   C / 回车 确认"))
	_refresh_victory_selection()

# ===========================================================================
# 自动更新弹窗
# ===========================================================================
func _build_update_modal() -> void:
	update_overlay = _make_modal_overlay(0.62)
	update_overlay.visible = false
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	update_overlay.add_child(center)

	_update_card = PanelContainer.new()
	_update_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_card.add_theme_stylebox_override("panel", _make_box(Color(0.045, 0.068, 0.142, 0.96), Color("#5cffbf"), 2, 12, 26, 22))
	_update_card.custom_minimum_size = Vector2(580, 0)
	center.add_child(_update_card)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	_update_card.add_child(vb)

	_upd_title_lbl = Label.new()
	_upd_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_upd_title_lbl, 21, Color.WHITE)
	vb.add_child(_upd_title_lbl)

	_upd_mode_lbl = Label.new()
	_upd_mode_lbl.custom_minimum_size = Vector2(520, 0)
	_upd_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upd_mode_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_upd_mode_lbl, 12, Color("#7cd8ff"))
	vb.add_child(_upd_mode_lbl)

	var scroll := ScrollContainer.new()
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_upd_status_lbl.custom_minimum_size = Vector2(520, 0)
	_upd_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upd_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_upd_status_lbl, 12, Color("#5cffbf"))
	vb.add_child(_upd_status_lbl)

	var acts := HBoxContainer.new()
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_theme_constant_override("separation", 10)
	vb.add_child(acts)

	_upd_raw_labels = ["立即下载并原地更新", "浏览器打开", "稍后再说"]
	_upd_btn_install = _make_menu_item(_upd_raw_labels[0], true, false, 14)
	_upd_btn_browser = _make_menu_item(_upd_raw_labels[1], false, false, 14)
	_upd_btn_close = _make_menu_item(_upd_raw_labels[2], false, false, 14)
	_upd_btns = [_upd_btn_install, _upd_btn_browser, _upd_btn_close]
	for b in _upd_btns:
		acts.add_child(b)
	vb.add_child(_make_footer_hint("←→ 选择   ·   C / 回车 确认   ·   X / Esc 关闭"))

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
	_upd_idx = 0 if not _upd_btn_install.disabled else 1
	_refresh_update_selection()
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

# ===========================================================================
# 开发者调试手感实验室 (F1，打开时临时显示鼠标，关闭立即隐藏)
# ===========================================================================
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
	var hl := Label.new(); hl.text = "手感实验室 (F1 开关)"; hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(hl, 14, Color("#48e5ff")); hdr.add_child(hl)
	var bcl := _make_menu_item("✕", false, false, 12, true)
	bcl.text = "✕"
	bcl.pressed.connect(func(): toggle_lab())
	hdr.add_child(bcl)
	vb.add_child(hdr)

	lbl_telemetry = Label.new(); _style_label(lbl_telemetry, 12, Color("#dceaff")); vb.add_child(lbl_telemetry)

	chk_hitboxes = _add_chk(vb, "显示碰撞箱 & 伤害箱", false, func(v): game.show_hitboxes = v)
	chk_tech = _add_chk(vb, "显示进阶身法提示", true, func(v): game.set_tech_toast_option(v))
	chk_bgm = _add_chk(vb, "背景雪山氛围音乐", true, func(v): game.set_bgm_option(v))
	chk_rumble = _add_chk(vb, "原生手柄震动反馈", true, func(v): game.set_rumble_option(v))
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

	var b_rst := _make_menu_item("恢复原版默认参数", false, false, 12, true)
	b_rst.text = "恢复原版默认参数"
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
	if game:
		game.sync_mouse_visibility()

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
	refresh_options_labels()

func show_victory(berries_str: String, time_str: String, deaths_str: String) -> void:
	if game and game.audio:
		game.audio.play_sfx("ui_postcard_flip", 0.01, 0.0)
	hide_chapter_map()
	_populate_map_nodes(_victory_map_box, 99, true)
	lbl_v_berries.text = "草莓 " + berries_str
	var has_ch1_tape: bool = game != null and game.has_cassette("cassette_ch1")
	lbl_v_cassette.text = "磁带 ♪" if has_ch1_tape else "磁带 —"
	lbl_v_cassette.add_theme_color_override("font_color", Color("#ff8cf0") if has_ch1_tape else Color("#6e82a8"))
	lbl_v_time.text = "用时 " + time_str
	lbl_v_deaths.text = "重试 " + deaths_str
	_victory_idx = 0
	_refresh_victory_selection()
	victory_overlay.visible = true
	victory_overlay.modulate.a = 0.0
	if _victory_card:
		_victory_card.scale = Vector2(0.92, 0.92)
		_victory_card.pivot_offset = Vector2(270, 220)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(victory_overlay, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _victory_card:
		tw.tween_property(_victory_card, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ===========================================================================
# 非阻塞章节进度地图浮层（structure.md §5 & §7：入休息点展示、2.2s 防秒消、绝不冻结输入！）
# ===========================================================================
func _build_chapter_map() -> void:
	chapter_map_panel = PanelContainer.new()
	chapter_map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_map_panel.add_theme_stylebox_override("panel", _make_box(Color(0.035, 0.055, 0.12, 0.86), Color(0.53, 0.83, 1.0, 0.42), 1, 10, 18, 8))
	chapter_map_panel.position = Vector2(210, 52)
	chapter_map_panel.custom_minimum_size = Vector2(860, 64)
	chapter_map_panel.visible = false
	add_child(chapter_map_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	chapter_map_panel.add_child(vb)

	_cmap_title_lbl = Label.new()
	_cmap_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_cmap_title_lbl, 12, Color("#8ef6ff"))
	vb.add_child(_cmap_title_lbl)

	_cmap_nodes_box = HBoxContainer.new()
	_cmap_nodes_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmap_nodes_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cmap_nodes_box.add_theme_constant_override("separation", 8)
	vb.add_child(_cmap_nodes_box)

func _populate_map_nodes(box: HBoxContainer, current_area: int, all_lit: bool) -> void:
	if box == null or game == null:
		return
	for ch in box.get_children():
		ch.queue_free()

	# 数据驱动按 area (1..7) 自动聚合分段名、草莓总数/已收集数及是否存在可选支室
	var area_order: Array[int] = []
	var area_info: Dictionary = {}
	var saved_visited: Array = game.save_data.get("visited_rooms", [])
	for r in game.rooms_data:
		var a := int(r.get("area", 1))
		if not area_info.has(a):
			area_order.append(a)
			area_info[a] = {
				"name": String(r.get("section_name", "区域 %d" % a)),
				"berries": {},
				"has_opt": false,
				"opt_visited": false
			}
		var info: Dictionary = area_info[a]
		if String(r.get("kind", "main")) == "optional":
			info["has_opt"] = true
			var rid := String(r.get("room_id", ""))
			if game.session_visited_rooms.has(rid) or saved_visited.has(rid):
				info["opt_visited"] = true
		for e in r.get("entities", []):
			if e["type"] == "berry":
				(info["berries"] as Dictionary)[String(e["id"])] = true
			elif e["type"] == "cassette":
				info["has_cassette"] = true
				if game.has_cassette(String(e["id"])):
					info["got_cassette"] = true
	area_order.sort()

	for i in range(area_order.size()):
		var a := area_order[i]
		var info: Dictionary = area_info[a]
		var bdict: Dictionary = info["berries"]
		var tot := bdict.size()
		var got := 0
		for bid in bdict.keys():
			if game.is_berry_saved(bid) or game.session_berries.has(bid):
				got += 1
		var is_done := all_lit or (a < current_area)
		var is_cur := (not all_lit) and (a == current_area)

		var col := Color("#ffd166") if is_done else (Color("#5cffbf") if is_cur else Color("#6e82a8"))
		var marker := "●" if is_done else ("◉" if is_cur else "○")
		var opt_tag := ""
		if bool(info["has_opt"]):
			opt_tag = " ◈" if bool(info["opt_visited"]) else " ◇"
		var b_str := (" ★%d/%d" % [got, tot]) if tot > 0 else ""
		if bool(info.get("has_cassette", false)):
			b_str += " ♪" if bool(info.get("got_cassette", false)) else " ♩"

		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_constant_override("separation", 1)
		var l1 := Label.new()
		l1.text = "%s %s%s" % [marker, String(info["name"]), opt_tag]
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(l1, 11 if not all_lit else 10, col)
		cell.add_child(l1)
		if b_str != "":
			var l2 := Label.new()
			l2.text = b_str.strip_edges()
			l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(l2, 10, Color("#ffe38f") if got >= tot else Color("#93acc9"))
			cell.add_child(l2)
		box.add_child(cell)

		if i < area_order.size() - 1:
			var sep := Label.new()
			sep.text = "─"
			_style_label(sep, 11, Color("#ffd166") if is_done else Color("#3c4b6e"))
			box.add_child(sep)

func show_chapter_map(area_idx: int, section_name: String) -> void:
	if chapter_map_panel == null:
		return
	_cmap_title_lbl.text = "第一章《遗忘都市》 · %s" % (section_name if section_name != "" else ("分段 %d" % area_idx))
	_populate_map_nodes(_cmap_nodes_box, area_idx, false)
	_cmap_visible_t = 0.0
	_cmap_active = true
	chapter_map_panel.visible = true
	chapter_map_panel.modulate.a = 1.0

func tick_chapter_map(dt: float, player_moved: bool) -> void:
	if not _cmap_active or chapter_map_panel == null:
		return
	_cmap_visible_t += dt
	# structure.md §7 防秒消铁律：即便玩家按住方向键推门进入，也至少保持清晰可读 2.2 秒！
	if _cmap_visible_t < 2.2:
		chapter_map_panel.modulate.a = 1.0
		return
	var fade_start := 2.2 if player_moved else 3.4
	if _cmap_visible_t >= fade_start:
		var a := clampf(1.0 - (_cmap_visible_t - fade_start) / 0.45, 0.0, 1.0)
		chapter_map_panel.modulate.a = a
		if a <= 0.01:
			hide_chapter_map()

func hide_chapter_map() -> void:
	_cmap_active = false
	_cmap_visible_t = 0.0
	if chapter_map_panel:
		chapter_map_panel.visible = false
