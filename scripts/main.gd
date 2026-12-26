# SPDX-License-Identifier: LicenseRef-MITNC-1.1
extends Node

# AZURE PEAK (Godot 4.8) 主控场景：
# 320x180 像素 SubViewport (PointLight2D 动态光影 + GPUParticles2D 雪花)
# -> 4x 整数放大至 1280x720 -> GPU 冲刺水波纹扭曲 Shader -> 高清 8 光环/冲击波层 -> 雪雾氛围 Shader -> 官方 AngledWipe GPU 转场 -> Renogare 原生 UI！
const C = preload("res://scripts/constants.gd")
const AudioMgr = preload("res://scripts/audio_manager.gd")
const PixelArtLib = preload("res://scripts/pixel_art.gd")
const LevelDataCls = preload("res://scripts/level_data.gd")
const GE = preload("res://scripts/entities.gd")
const PlayerCls = preload("res://scripts/player.gd")
const WorldViewCls = preload("res://scripts/world_view.gd")
const HDOverlayCls = preload("res://scripts/hd_overlay.gd")
const UIManagerCls = preload("res://scripts/ui_manager.gd")
const Mountain3DCls = preload("res://scripts/mountain_3d.gd")
const UpdateCheckerCls = preload("res://scripts/update_checker.gd")

const SAVE_PATH: String = "user://azure_peak_save.json"
const CASSETTE_STEP_FRAMES: int = 10      # 原版 2018《蔚蓝》180 BPM 精确 8 分音符刻度 = 10 物理帧 (0.1667s)，零浮点漂移！
const CASSETTE_STEPS_PER_PHASE: int = 8   # 每 8 步 = 80 帧 (1.3333s) 精准交替蓝/粉拍（第 5/6/7 步调内倒数，第 0 步同帧落锁！）
const LANDMARK_ENTRY_ROOMS: Array[String] = ["1-1R", "1-2A", "1-3A", "1-4A", "1-5A", "1-6", "1-7", "1-8A"]
const LANDMARK_TITLES: Array[String] = [
	"1-1 · 起点 · 寒风栈道",
	"1-2 · 钟楼 · 弹跳竖井",
	"1-3 · 遗迹 · 落石古道",
	"1-4 · 断桥 · 崩塌晶渊",
	"1-5 · 十字街口 · 滑块枢",
	"1-6 · 调度厅 · 三层中枢",
	"1-7 · 裂谷 · 暴风雪岭",
	"1-8 · 终局 · 纪念碑营地"
]

var phys: Dictionary = C.DEFAULT_PHYS.duplicate(true)
var audio: AudioManager
var art: PixelArtLibrary
var world_view: WorldView
var hd_overlay: HDOverlay
var ui: UIManager
var mountain_3d: Node3D
var updater: Node

var _svc: SubViewportContainer
var _sv_2d: SubViewport
var _svc_3d: SubViewportContainer
var _sv_3d: SubViewport
var _launching_from_3d: bool = false
var window_focused: bool = true
var bg_throttled: bool = false
var fullscreen_enabled: bool = true
var screen_shake_scale: float = 1.0
var _ripple_rect: ColorRect
var _ripple_mat: ShaderMaterial
var _atmos_rect: ColorRect
var _atmos_mat: ShaderMaterial
var _spotlight_rect: ColorRect
var _spotlight_mat: ShaderMaterial
var _wipe_rect: ColorRect
var _wipe_mat: ShaderMaterial

var mode: String = "title" # "title" | "playing" | "paused" | "victory"
var rooms_data: Array = []
var room_id_to_index: Dictionary = {}
var total_berries: int = 0
var room_index: int = 0
var current_room_id: String = ""
var room: Dictionary = {}
var world = null
var entities: Array = []
var player: PlayerController

# 大地图尺寸、房间内激活存档点、房间确定性计时器与三层防反复横跳门户缓冲
var room_px_w: int = C.SCREEN_W
var room_px_h: int = C.SCREEN_H
var active_spawn: Vector2i = Vector2i(2, 16)
var active_spawn_facing: int = 1
var room_time: float = 0.0
var cassette_has_blocks: bool = false
var cassette_frame_counter: int = 0
var cassette_active_idx: int = 0
var cassette_step_in_phase: int = 0
var cassette_sub_beat: int = 0
var cassette_last_total_step: int = -1
var cassette_phase_frac: float = 0.0
var cassette_swap_flash: float = 0.0
var portal_grace_timer: float = 0.0
var portal_arrival_edge: String = ""
var portal_entry_x: float = 0.0
var portal_entry_y: float = 0.0
var _lock_toast_cooldown: float = 0.0
var camera_x: float = 0.0
var camera_y: float = float(C.VIEW_OFFSET_Y)
var cam_look_x: float = 0.0
var cam_look_y: float = -6.0

# 仅在从头开始游玩时触发一次的原版剧情运镜（SpotlightWipe 黑屏聚焦人物 + Level.ZoomTo 镜头缩放推进！）
# 死亡 / 复活 / 存档点重生 / R 重试绝不重复触发！
var is_fresh_story_run: bool = false
var seen_cutscenes: Dictionary = {}
var cutscene_active: bool = false
var cutscene_id: String = ""
var cutscene_t: float = 0.0
var cutscene_dur: float = 0.0
var cutscene_keyframes: Array = []
var cutscene_bar_alpha: float = 0.0
var cutscene_sfx_events: Array = []
var cutscene_on_finish: Callable = Callable()
var camera_zoom: float = 1.0
var zoom_focus_uv: Vector2 = Vector2(0.5, 0.5)
var spotlight_active: bool = false
var spotlight_radius: float = 1.5
var spotlight_focus_uv: Vector2 = Vector2(0.5, 0.5)
var _pending_intro_cutscene: bool = false

var freeze_timer: float = 0.0
var shake_mag: float = 0.0
var shake_timer: float = 0.0
var shake_offset_x: float = 0.0
var shake_offset_y: float = 0.0

# GPU 冲刺/死亡水波纹扭曲状态
var ripple_timer: float = 0.0
var ripple_dur: float = 0.28
var ripple_peak_str: float = 0.024
var ripple_center_uv: Vector2 = Vector2(0.5, 0.5)

# 官方 AngledWipe 转场状态
var transition_state: String = "none" # "none" | "closing" | "opening"
var transition_alpha: float = 0.0
var pending_transition_action: Callable = Callable()

# 粒子、残影、冲击波、死亡8光环、飘分
var particles: Array = []
var afterimages: Array = []
var shockwaves: Array = []
var death_orbs: Array = []
var floating_texts: Array = []

# 多页官方动态立绘打字机对话
var dialog_open: bool = false
var dialog_queue: Array = []
var dialog_index: int = 0
var dialog_full_text: String = ""
var dialog_char_float: float = 0.0
var dialog_portrait_key: String = "signpost"
var dialog_anim_timer: float = 0.0
var dialog_blip_timer: float = 0.0

# 游玩统计、会话级持久化状态（死亡/重生/R重试/跨房均保留，仅回菜单重进清空）与永久存档
var run_time: float = 0.0
var run_deaths: int = 0
var session_berries: Dictionary = {}
var session_cassettes: Dictionary = {}
var session_broken_blocks: Dictionary = {}
var session_revealed_secrets: Dictionary = {}
var session_visited_rooms: Dictionary = {}
var session_room_checkpoints: Dictionary = {}
var session_shown_area_maps: Dictionary = {}
var last_entry_spawn_key: String = "default"
# 面向第二章钥匙/跨房锁门的零侵入数据契约（第一章不放钥匙，架构一步到位）
var session_flags: Dictionary = {}
var session_keys: Array[String] = []
var session_consumed_keys: Dictionary = {}
var save_data: Dictionary = {"save_version": C.SAVE_FORMAT_VERSION, "berries": [], "cassettes": [], "visited_rooms": [], "best_time": null, "total_deaths": 0, "last_room": 0, "grab_toggle": false}

# 手感实验室与输入状态（带 SOCD 后按优先 & 帧内短按锁存！）
var show_hitboxes: bool = false
var show_tech_toast: bool = true
var tech_banner_timer: float = 0.0
var elapsed_time: float = 0.0
var _accum: float = 0.0

var grab_toggle_mode: bool = false
var grab_toggled_on: bool = false
var jump_buffer_timer: float = 0.0
var dash_buffer_timer: float = 0.0
var _prev_actions: Dictionary = {}
var _pending_presses: Dictionary = {}
var _last_horiz: int = 0
var _last_vert: int = 0
var just_pressed_up: bool = false
var just_pressed_interact: bool = false

# 自动化测试注入按键覆盖（null 表示读取真实键盘+手柄）
var test_keys_override = null

func _ready() -> void:
	rooms_data = LevelDataCls.get_rooms()
	room_id_to_index.clear()
	total_berries = 0
	for i in range(rooms_data.size()):
		var r: Dictionary = rooms_data[i]
		var rid := String(r.get("room_id", "room_%d" % i))
		room_id_to_index[rid] = i
		for e in r["entities"]:
			if e["type"] == "berry":
				total_berries += 1

	_load_save()
	grab_toggle_mode = bool(save_data.get("grab_toggle", false))
	fullscreen_enabled = bool(save_data.get("fullscreen", true))
	screen_shake_scale = float(save_data.get("screen_shake", 1.0))
	show_tech_toast = bool(save_data.get("show_tech_toast", true))
	phys["rumble_enabled"] = bool(save_data.get("rumble_enabled", true))

	audio = AudioMgr.new()
	add_child(audio)
	audio.bgm_enabled = bool(save_data.get("bgm_enabled", true))

	art = PixelArtLib.new()
	player = PlayerCls.new(24, 136)

	_build_render_pipeline()

	ui = UIManagerCls.new()
	add_child(ui)
	ui.setup(self, art)
	hd_overlay.font_renogare = ui.font_main

	if DisplayServer.get_name() != "headless":
		# 1. 强制使用 DWM 友好的无边框全屏（严禁独占全屏，彻底杜绝切微信/桌面卡死 DWM！）
		# 2. 开启 VSync + 120 FPS 上限防止抢占 GPU 队列；自动隐藏鼠标光标实现纯键盘/手柄沉浸感
		Engine.max_fps = 120
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		set_fullscreen(fullscreen_enabled, false)
		sync_mouse_visibility()

	updater = UpdateCheckerCls.new()
	add_child(updater)
	updater.check_finished.connect(_on_update_check_finished)
	updater.download_progress.connect(_on_update_download_progress)
	updater.download_status.connect(_on_update_download_status)
	updater.download_ready.connect(_on_update_download_ready)
	updater.download_failed.connect(_on_update_download_failed)

	load_room(0, false)
	_update_title_stats()
	if ui:
		ui.refresh_options_labels()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			on_window_focus_changed(false)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			on_window_focus_changed(true)
		NOTIFICATION_WM_CLOSE_REQUEST:
			quit_game()

func on_window_focus_changed(focused: bool) -> void:
	window_focused = focused
	if not focused:
		if bg_throttled:
			return
		bg_throttled = true
		# 切出窗口（如切微信/浏览器/最小化）：立刻释放全部 GPU/CPU 占用，确保系统零卡顿！
		OS.low_processor_usage_mode = true
		Engine.max_fps = 12
		if _sv_2d:
			_sv_2d.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _sv_3d:
			_sv_3d.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for jid in Input.get_connected_joypads():
			Input.stop_joy_vibration(jid)
		_pending_presses.clear()
		_prev_actions.clear()
		grab_toggled_on = false
		jump_buffer_timer = 0.0
		dash_buffer_timer = 0.0
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if mode == "playing" and not cutscene_active:
			pause_game()
		if audio:
			audio.set_window_focused(false)
	else:
		if not bg_throttled:
			sync_mouse_visibility()
			return
		bg_throttled = false
		OS.low_processor_usage_mode = false
		Engine.max_fps = 120
		_accum = 0.0
		if _sv_2d:
			_sv_2d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _sv_3d:
			_sv_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode == "title" else SubViewport.UPDATE_DISABLED
		if audio:
			audio.set_window_focused(true)
		sync_mouse_visibility()

func sync_mouse_visibility() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var need_cursor: bool = (not window_focused) or (ui != null and ui.lab_panel != null and ui.lab_panel.visible)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if need_cursor else Input.MOUSE_MODE_HIDDEN)

func _build_render_pipeline() -> void:
	# 1. 320x180 原生像素 SubViewport -> 精确 4x 硬边缘放大到 1280x720 (2K 精确 8x!)
	_svc = SubViewportContainer.new()
	_svc.position = Vector2.ZERO
	_svc.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_svc.stretch = true
	_svc.stretch_shrink = C.RENDER_SCALE
	_svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_svc)

	_sv_2d = SubViewport.new()
	_sv_2d.size = Vector2i(C.VIEW_W, C.VIEW_H)
	_sv_2d.transparent_bg = false
	_sv_2d.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_sv_2d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svc.add_child(_sv_2d)

	world_view = WorldViewCls.new()
	_sv_2d.add_child(world_view)
	world_view.setup(self, art)

	# 2. GPU 冲刺屏幕空间水波纹扭曲 Shader（读屏幕纹理折射变形！）
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bbc)

	_ripple_rect = ColorRect.new()
	_ripple_rect.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_ripple_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ripple_mat = ShaderMaterial.new()
	_ripple_mat.shader = load("res://shaders/dash_ripple.gdshader")
	_ripple_rect.material = _ripple_mat
	add_child(_ripple_rect)

	# 3. 1280x720 高清特效层（冲击波、原版旋转空心 8 光环死亡/重生特效、Renogare 飘分、判定框）
	hd_overlay = HDOverlayCls.new()
	add_child(hd_overlay)
	hd_overlay.setup(self, art, null)

	# 4. 寒风雪雾与暗角 GPU 氛围 Shader
	_atmos_rect = ColorRect.new()
	_atmos_rect.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_atmos_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atmos_mat = ShaderMaterial.new()
	_atmos_mat.shader = load("res://shaders/snow_atmosphere.gdshader")
	_atmos_rect.material = _atmos_mat
	add_child(_atmos_rect)

	# 4.2 实时 3D 蔚蓝雪山标题主界面层（仅在标题界面启用，进入 2D 游玩时完全休眠 0 GPU 开销！）
	_svc_3d = SubViewportContainer.new()
	_svc_3d.position = Vector2.ZERO
	_svc_3d.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_svc_3d.stretch = true
	_svc_3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_svc_3d)

	_sv_3d = SubViewport.new()
	_sv_3d.size = Vector2i(C.CANVAS_W, C.CANVAS_H)
	_sv_3d.own_world_3d = true
	_sv_3d.transparent_bg = false
	_sv_3d.msaa_3d = Viewport.MSAA_2X
	_sv_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_svc_3d.add_child(_sv_3d)

	mountain_3d = Mountain3DCls.new()
	_sv_3d.add_child(mountain_3d)

	# 4.5 原版 Celeste SpotlightWipe 黑屏圆形聚光灯聚焦着色器（仅在关键开场/通关运镜启用！）
	_spotlight_rect = ColorRect.new()
	_spotlight_rect.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_spotlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spotlight_mat = ShaderMaterial.new()
	_spotlight_mat.shader = load("res://shaders/spotlight_wipe.gdshader")
	_spotlight_rect.material = _spotlight_mat
	add_child(_spotlight_rect)

	# 5. 官方 EXOK AngledWipe GPU 斜切锯齿黑幕转场 Shader
	_wipe_rect = ColorRect.new()
	_wipe_rect.size = Vector2(C.CANVAS_W, C.CANVAS_H)
	_wipe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_mat = ShaderMaterial.new()
	_wipe_mat.shader = load("res://shaders/angled_wipe.gdshader")
	_wipe_rect.material = _wipe_mat
	add_child(_wipe_rect)

func _input(event: InputEvent) -> void:
	# 全局热键：F11 / Alt+Enter 无边框全屏切换（任何界面随时可用）
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.alt_pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER)):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
	# 标题 / 暂停 / 通关 / 任何弹窗处于打开状态时，由纯键盘+手柄沉浸式菜单控制器独占处理导航
	if ui and ui.is_menu_active():
		if ui.handle_menu_input(event):
			get_viewport().set_input_as_handled()
			return
		# 菜单打开时屏蔽多余游戏按键泄漏
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_LEFT or kc == KEY_A: _last_horiz = -1; _pending_presses["left"] = true
		elif kc == KEY_RIGHT or kc == KEY_D: _last_horiz = 1; _pending_presses["right"] = true
		elif kc == KEY_UP or kc == KEY_W: _last_vert = -1; _pending_presses["up"] = true
		elif kc == KEY_DOWN or kc == KEY_S: _last_vert = 1; _pending_presses["down"] = true
		elif kc == KEY_C or kc == KEY_J or kc == KEY_SPACE: _pending_presses["jump"] = true
		elif kc == KEY_X or kc == KEY_K or kc == KEY_SHIFT: _pending_presses["dash"] = true
		elif kc == KEY_Z or kc == KEY_L or kc == KEY_CTRL: _pending_presses["grab"] = true
		elif kc == KEY_R: _pending_presses["retry"] = true
		elif kc == KEY_E or kc == KEY_F: _pending_presses["interact"] = true
		elif kc == KEY_ESCAPE or kc == KEY_P: _pending_presses["pause"] = true
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_pending_presses["confirm"] = true; _pending_presses["interact"] = true
		elif kc == KEY_F1: _pending_presses["lab"] = true
		elif kc == KEY_M: _pending_presses["mute"] = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A: _pending_presses["jump"] = true
			JOY_BUTTON_X, JOY_BUTTON_B: _pending_presses["dash"] = true
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: _pending_presses["grab"] = true
			JOY_BUTTON_START: _pending_presses["pause"] = true
			JOY_BUTTON_BACK: _pending_presses["retry"] = true
			JOY_BUTTON_Y: _pending_presses["interact"] = true
			JOY_BUTTON_DPAD_UP: _pending_presses["up"] = true
			JOY_BUTTON_DPAD_DOWN: _pending_presses["down"] = true

func _poll_input(dt: float) -> Dictionary:
	var held := {}
	if test_keys_override != null:
		var ks: Array = test_keys_override
		held["left"] = ks.has("left")
		held["right"] = ks.has("right")
		held["up"] = ks.has("up")
		held["down"] = ks.has("down")
		held["jump"] = ks.has("jump")
		held["dash"] = ks.has("dash")
		held["grab"] = ks.has("grab")
		held["retry"] = ks.has("retry")
		held["pause"] = ks.has("pause")
		held["confirm"] = ks.has("confirm")
		held["interact"] = ks.has("interact") or ks.has("confirm")
		held["lab"] = ks.has("lab")
		held["mute"] = ks.has("mute")
	else:
		var joy_id := 0
		var has_joy := Input.get_connected_joypads().size() > 0
		var ax := Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_X) if has_joy else 0.0
		var ay := Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_Y) if has_joy else 0.0
		var lt := Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_LEFT) if has_joy else 0.0
		var rt := Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_RIGHT) if has_joy else 0.0
		held["left"] = Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_LEFT) or ax < -0.35))
		held["right"] = Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_RIGHT) or ax > 0.35))
		held["up"] = Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_UP) or ay < -0.35))
		held["down"] = Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_DOWN) or ay > 0.35))
		held["jump"] = Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_SPACE) or (has_joy and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_A))
		held["dash"] = Input.is_key_pressed(KEY_X) or Input.is_key_pressed(KEY_K) or Input.is_key_pressed(KEY_SHIFT) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_X) or Input.is_joy_button_pressed(joy_id, JOY_BUTTON_B)))
		held["grab"] = Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_L) or Input.is_key_pressed(KEY_CTRL) or (has_joy and (Input.is_joy_button_pressed(joy_id, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(joy_id, JOY_BUTTON_RIGHT_SHOULDER) or lt > 0.35 or rt > 0.35))
		held["retry"] = Input.is_key_pressed(KEY_R) or (has_joy and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_BACK))
		held["pause"] = Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_P) or (has_joy and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_START))
		held["confirm"] = Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
		held["interact"] = Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_F) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or (has_joy and Input.is_joy_button_pressed(joy_id, JOY_BUTTON_Y))
		held["lab"] = Input.is_key_pressed(KEY_F1)
		held["mute"] = Input.is_key_pressed(KEY_M)

	var jp := {}
	for k in held.keys():
		var prev := bool(_prev_actions.get(k, false))
		var cur := bool(held[k])
		jp[k] = (cur and not prev) or bool(_pending_presses.get(k, false))
		_prev_actions[k] = cur
	_pending_presses.clear()

	just_pressed_up = bool(jp["up"])
	just_pressed_interact = bool(jp["interact"])

	if grab_toggle_mode and jp["grab"]:
		grab_toggled_on = not grab_toggled_on

	if jp["jump"]:
		jump_buffer_timer = float(phys["jump_buffer_time"])
	elif jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - dt)

	if jp["dash"]:
		dash_buffer_timer = float(phys["dash_buffer_time"])
	elif dash_buffer_timer > 0.0:
		dash_buffer_timer = maxf(0.0, dash_buffer_timer - dt)

	var mx := 0
	if held["left"] and held["right"]:
		mx = _last_horiz
	elif held["left"]:
		mx = -1
	elif held["right"]:
		mx = 1

	var my := 0
	if held["up"] and held["down"]:
		my = _last_vert
	elif held["up"]:
		my = -1
	elif held["down"]:
		my = 1

	return {
		"move_x": mx, "move_y": my,
		"aim_x": mx, "aim_y": my,
		"jump_held": held["jump"],
		"grab_held": grab_toggled_on if grab_toggle_mode else held["grab"],
		"jump_buffer": jump_buffer_timer,
		"dash_buffer": dash_buffer_timer,
		"jp": jp
	}

func consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0

func consume_dash_buffer() -> void:
	dash_buffer_timer = 0.0

func _process(delta: float) -> void:
	if DisplayServer.get_name() != "headless":
		var is_min := (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED)
		if is_min and not bg_throttled:
			on_window_focus_changed(false)
		elif not is_min and window_focused and bg_throttled:
			on_window_focus_changed(true)
	if bg_throttled:
		return
	var raw_dt := minf(delta, 0.05)
	var ts := float(phys["time_scale"])
	# 60Hz 帧步调防微卡顿平滑：当接近 16.67ms (15.0~18.4ms) 且 1x 速度时精准对齐单步，消除 0-2-0-2 抽帧抖动！
	if absf(ts - 1.0) < 0.001 and absf(raw_dt - C.FIXED_DT) <= 0.0018 and _accum < 0.003:
		_accum = 0.0
		step_fixed(C.FIXED_DT)
	else:
		_accum += raw_dt * ts
		var sub := 0
		while _accum >= C.FIXED_DT - 0.0002 and sub < 4:
			step_fixed(C.FIXED_DT)
			_accum = maxf(0.0, _accum - C.FIXED_DT)
			sub += 1

	_update_shaders_and_redraw()

func _update_shaders_and_redraw() -> void:
	# 0. 原版 Celeste Level.ZoomTo 像素级镜头缩放（同步缩放像素视口与高清层！）
	if _svc:
		var piv := Vector2(zoom_focus_uv.x * float(C.CANVAS_W), zoom_focus_uv.y * float(C.CANVAS_H))
		_svc.pivot_offset = piv
		_svc.scale = Vector2(camera_zoom, camera_zoom)
	if hd_overlay:
		if absf(camera_zoom - 1.0) > 0.001:
			var piv := Vector2(zoom_focus_uv.x * float(C.CANVAS_W), zoom_focus_uv.y * float(C.CANVAS_H))
			hd_overlay.position = piv * (1.0 - camera_zoom)
			hd_overlay.scale = Vector2(camera_zoom, camera_zoom)
		else:
			hd_overlay.position = Vector2.ZERO
			hd_overlay.scale = Vector2.ONE

	# 1. 更新 GPU 冲刺/死亡水波纹扭曲 Shader
	if ripple_timer > 0.0:
		var prog := 1.0 - (ripple_timer / maxf(0.01, ripple_dur))
		var rad := lerpf(0.015, 0.34, 1.0 - pow(1.0 - prog, 2.2))
		var str_v := (1.0 - prog) * ripple_peak_str
		_ripple_mat.set_shader_parameter("center", ripple_center_uv)
		_ripple_mat.set_shader_parameter("radius", rad)
		_ripple_mat.set_shader_parameter("strength", str_v)
	else:
		_ripple_mat.set_shader_parameter("strength", 0.0)

	# 1.5 更新原版 Celeste SpotlightWipe 黑屏圆形聚光灯聚焦 Shader
	if _spotlight_mat:
		if spotlight_active:
			_spotlight_mat.set_shader_parameter("active", 1.0)
			_spotlight_mat.set_shader_parameter("focus_uv", spotlight_focus_uv)
			_spotlight_mat.set_shader_parameter("radius", spotlight_radius)
			_spotlight_mat.set_shader_parameter("aspect", float(C.CANVAS_W) / float(C.CANVAS_H))
		else:
			_spotlight_mat.set_shader_parameter("active", 0.0)
			_spotlight_mat.set_shader_parameter("radius", 1.5)

	# 2. 更新 GPU 官方 AngledWipe 斜切黑幕 Shader
	if transition_state == "closing":
		_wipe_mat.set_shader_parameter("wipe_in", 0.0)
		_wipe_mat.set_shader_parameter("progress", transition_alpha)
	elif transition_state == "opening":
		_wipe_mat.set_shader_parameter("wipe_in", 1.0)
		_wipe_mat.set_shader_parameter("progress", 1.0 - transition_alpha)
	else:
		_wipe_mat.set_shader_parameter("wipe_in", 0.0)
		_wipe_mat.set_shader_parameter("progress", 0.0)

	# 3. 同步真实 Godot PointLight2D 动态点光源 + 动态阵风雪花同步 + 刷新世界、运镜黑边与高清层
	if bool(room.get("wind_gust", false)) and player != null:
		var live_wx := player.active_wind_x * 1.45
		world_view.sync_live_wind(live_wx)
		if _atmos_mat:
			_atmos_mat.set_shader_parameter("wind_speed", live_wx * 0.0045)
	world_view.sync_dynamic_lights(elapsed_time)
	world_view.queue_redraw()
	hd_overlay.refresh()
	if ui:
		ui.update_cinema_bars(cutscene_bar_alpha, spotlight_active)

func get_cam_x() -> float:
	return roundf(camera_x)

func get_cam_y() -> float:
	return roundf(camera_y)

func _update_camera(dt: float, snap: bool = false) -> void:
	var min_x := 0.0
	var max_x := maxf(0.0, float(room_px_w - C.VIEW_W))
	var min_y := float(C.VIEW_OFFSET_Y) if room_px_h <= C.SCREEN_H else 0.0
	var max_y := float(C.VIEW_OFFSET_Y) if room_px_h <= C.SCREEN_H else maxf(0.0, float(room_px_h - C.VIEW_H))

	var target_look_x := (float(player.facing) * 26.0) if max_x > 1.0 else 0.0
	var target_look_y := -6.0
	if max_y > min_y + 1.0:
		if player.looking_up:
			target_look_y = -34.0
		elif player.ducking and player.on_ground:
			target_look_y = 28.0

	if snap:
		cam_look_x = target_look_x
		cam_look_y = -6.0
	else:
		cam_look_x = C.approach(cam_look_x, target_look_x, 90.0 * dt)
		cam_look_y = C.approach(cam_look_y, target_look_y, 120.0 * dt)

	var focus_x: float = (player.death_origin_x if player.state == "dead" else (float(player.x) + player.w * 0.5))
	var focus_y: float = (player.death_origin_y if player.state == "dead" else (float(player.y) + player.h * 0.5))

	var tx := clampf(focus_x + cam_look_x - float(C.VIEW_W) * 0.5, min_x, max_x)
	var ty := clampf(focus_y + cam_look_y - float(C.VIEW_H) * 0.5, min_y, max_y)

	if snap:
		camera_x = tx
		camera_y = ty
	else:
		camera_x = lerpf(camera_x, tx, 1.0 - exp(-8.5 * dt))
		camera_y = lerpf(camera_y, ty, 1.0 - exp(-7.5 * dt))
		# 高速 WaveDash/弹簧防甩出安全框限制
		if max_x > 1.0:
			camera_x = clampf(camera_x, focus_x - float(C.VIEW_W - 44), focus_x - 44.0)
			camera_x = clampf(camera_x, min_x, max_x)
		if max_y > min_y + 1.0:
			camera_y = clampf(camera_y, focus_y - float(C.VIEW_H - 34), focus_y - 34.0)
			camera_y = clampf(camera_y, min_y, max_y)

func step_fixed(dt: float) -> void:
	elapsed_time += dt
	var inp := _poll_input(dt)
	var jp: Dictionary = inp["jp"]

	if jp["mute"]:
		toggle_mute()
	if jp["lab"] and mode == "playing":
		ui.toggle_lab()

	if ripple_timer > 0.0:
		ripple_timer = maxf(0.0, ripple_timer - dt)

	if mode != "playing":
		_update_particles(dt)
		return

	if cutscene_active:
		_update_cutscene(dt, jp)
		_update_particles(dt)
		return
	elif cutscene_bar_alpha > 0.0:
		cutscene_bar_alpha = maxf(0.0, cutscene_bar_alpha - dt * 5.0)

	if jp["pause"]:
		if dialog_open:
			close_dialog()
		else:
			pause_game()
		return

	if dialog_open:
		_update_dialog(dt)
		if jp["jump"] or jp["dash"] or jp["confirm"] or jp["interact"]:
			advance_dialog()
		_update_particles(dt)
		return

	if jp["retry"] and player.state != "dead" and player.state != "respawn":
		retry_current_room()
		return

	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - dt)
		var fac := shake_mag if shake_timer > 0.0 else 0.0
		shake_offset_x = randf_range(-1.0, 1.0) * fac
		shake_offset_y = randf_range(-1.0, 1.0) * fac
	else:
		shake_offset_x = 0.0
		shake_offset_y = 0.0

	if tech_banner_timer > 0.0:
		tech_banner_timer -= dt
		if tech_banner_timer <= 0.0:
			ui.hide_tech()

	if _lock_toast_cooldown > 0.0:
		_lock_toast_cooldown = maxf(0.0, _lock_toast_cooldown - dt)

	if ui:
		var moved_inp: bool = (int(inp["move_x"]) != 0 or int(inp["move_y"]) != 0 or bool(jp["jump"]) or bool(jp["dash"]))
		ui.tick_chapter_map(dt, moved_inp)

	if transition_state == "closing":
		transition_alpha += dt * 4.2
		if transition_alpha >= 1.0:
			transition_alpha = 1.0
			if pending_transition_action.is_valid():
				pending_transition_action.call()
				pending_transition_action = Callable()
			transition_state = "opening"
		_update_particles(dt)
		return
	elif transition_state == "opening":
		transition_alpha -= dt * 4.2
		if transition_alpha <= 0.0:
			transition_alpha = 0.0
			transition_state = "none"

	run_time += dt

	# 精准 3 帧顿帧（加 1e-4 容差防止浮点多冻 1 帧！）
	if freeze_timer > 0.0001:
		freeze_timer = maxf(0.0, freeze_timer - dt)
		if freeze_timer <= 0.0001:
			freeze_timer = 0.0
		_update_particles(dt * 0.25)
		return

	# 仅在有效物理帧且转场黑幕完全揭开后递增房间确定性时钟（确保阵风与节拍砖块相位在 --check 与 --playthrough 100% 一致！）
	if transition_state == "none":
		room_time += dt
		if cassette_has_blocks:
			_update_cassette_rhythm(dt)
	if portal_grace_timer > 0.0:
		portal_grace_timer = maxf(0.0, portal_grace_timer - dt)
		if Vector2(float(player.x) - portal_entry_x, float(player.y) - portal_entry_y).length() >= 12.0 or portal_grace_timer <= 0.0:
			portal_grace_timer = 0.0
			portal_arrival_edge = ""

	# 1. 先更新 Solid 平台（ZipMover / CrumbleBlock），保证骑乘推挤与 LiftBoost 精准！
	for e in entities:
		if e is GE.SolidEntity and e.has_method("update"):
			e.update(dt, self)

	# 2. 更新主角
	player.update(dt, inp, self)

	if player.state == "dead" and player.dead_timer <= 0.0 and transition_state == "none":
		transition_state = "closing"
		transition_alpha = 0.0

	# 3. 声明式多出口连通大地图门户路由 + 三层防反复横跳 + 底部出口优先于虚空坠死
	if player.state != "dead" and player.state != "respawn":
		_check_room_portals(inp)

	# 4. 更新非 Solid 实体
	for e in entities:
		if not (e is GE.SolidEntity) and e.has_method("update"):
			e.update(dt, self)

	# 5. 检查关键剧情点一次性运镜 + 更新平滑镜头跟踪、粒子与 HUD
	_check_story_cutscenes()
	_update_camera(dt, false)
	_update_particles(dt)
	ui.update_hud(get_total_berries(), total_berries, run_deaths, _format_time(run_time), String(room["name"]))
	ui.update_telemetry(player)

# ---------------------------------------------------------------------------
# 关键节点一次性原版剧情运镜（SpotlightWipe 黑屏聚光灯只聚焦人物 + Level.ZoomTo 镜头缩放）
# 仅在从头开始游玩时触发一次；死亡 / 复活 / 存档点重生 / R 重试绝不重复触发！
# ---------------------------------------------------------------------------
func _get_player_screen_uv() -> Vector2:
	var px: float = float(player.x) + player.w * 0.5
	var py: float = float(player.y) + player.h * 0.5
	return Vector2(
		clampf((px - get_cam_x()) / float(C.VIEW_W), 0.06, 0.94),
		clampf((py - get_cam_y()) / float(C.VIEW_H), 0.08, 0.92)
	)

func _start_camera_cutscene(cid: String, keyframes: Array, sfx_events: Array = [], on_finish: Callable = Callable(), use_bars: bool = true) -> void:
	if cid != "" and seen_cutscenes.has(cid):
		return
	if keyframes.size() < 2:
		return
	if cid != "":
		seen_cutscenes[cid] = true
	cutscene_active = true
	cutscene_id = cid
	cutscene_t = 0.0
	cutscene_keyframes = keyframes
	cutscene_dur = float(keyframes[keyframes.size() - 1]["t"])
	cutscene_sfx_events = []
	for ev in sfx_events:
		cutscene_sfx_events.append({"t": float(ev["t"]), "sfx": String(ev["sfx"]), "played": false})
	cutscene_on_finish = on_finish
	if not use_bars:
		cutscene_bar_alpha = 0.0
	jump_buffer_timer = 0.0
	dash_buffer_timer = 0.0
	_apply_cutscene_pose(0.0)

func _end_camera_cutscene() -> void:
	var cb := cutscene_on_finish
	cutscene_active = false
	cutscene_id = ""
	cutscene_keyframes.clear()
	cutscene_sfx_events.clear()
	cutscene_on_finish = Callable()
	camera_zoom = 1.0
	zoom_focus_uv = Vector2(0.5, 0.5)
	spotlight_active = false
	spotlight_radius = 1.5
	jump_buffer_timer = 0.0
	dash_buffer_timer = 0.0
	if cb.is_valid():
		cb.call()

func _apply_cutscene_pose(t_cur: float) -> void:
	var min_x := 0.0
	var max_x := maxf(0.0, float(room_px_w - C.VIEW_W))
	var min_y := float(C.VIEW_OFFSET_Y) if room_px_h <= C.SCREEN_H else 0.0
	var max_y := float(C.VIEW_OFFSET_Y) if room_px_h <= C.SCREEN_H else maxf(0.0, float(room_px_h - C.VIEW_H))

	for i in range(cutscene_keyframes.size() - 1):
		var k0: Dictionary = cutscene_keyframes[i]
		var k1: Dictionary = cutscene_keyframes[i + 1]
		var t0 := float(k0["t"])
		var t1 := float(k1["t"])
		if t_cur >= t0 and t_cur <= t1:
			var u := clampf((t_cur - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
			var s := 0.5 - 0.5 * cos(u * PI)
			camera_x = clampf(lerpf(float(k0["x"]), float(k1["x"]), s), min_x, max_x)
			camera_y = clampf(lerpf(float(k0["y"]), float(k1["y"]), s), min_y, max_y)
			camera_zoom = lerpf(float(k0.get("zoom", 1.0)), float(k1.get("zoom", 1.0)), s)
			var f0: Vector2 = k0.get("focus", Vector2(0.5, 0.5))
			var f1: Vector2 = k1.get("focus", f0)
			zoom_focus_uv = f0.lerp(f1, s)
			var sr0 := float(k0.get("spot", 1.5))
			var sr1 := float(k1.get("spot", 1.5))
			spotlight_radius = lerpf(sr0, sr1, s)
			spotlight_active = (sr0 < 1.45 or sr1 < 1.45)
			spotlight_focus_uv = zoom_focus_uv
			var b0 := float(k0.get("bars", 0.0))
			var b1 := float(k1.get("bars", 0.0))
			cutscene_bar_alpha = lerpf(b0, b1, s)
			break

func _update_cutscene(dt: float, jp: Dictionary) -> void:
	cutscene_t += dt
	# 触发定时原版 SpotlightWipe 音效
	for ev in cutscene_sfx_events:
		if not bool(ev["played"]) and cutscene_t >= float(ev["t"]):
			ev["played"] = true
			audio.play_sfx(String(ev["sfx"]), 0.01)

	# 允许玩家按 Enter / Esc / E / 空格 随时跳过运镜
	if cutscene_t >= 0.25 and (jp["confirm"] or jp["pause"] or jp["interact"] or jp["jump"]):
		_end_camera_cutscene()
		return

	if cutscene_t >= cutscene_dur:
		_end_camera_cutscene()
		return

	_apply_cutscene_pose(cutscene_t)

func _check_story_cutscenes() -> void:
	if not is_fresh_story_run or cutscene_active or transition_state != "none":
		return
	if player.state != "normal":
		return

	# 1. 原版最具代表性开场：从标题进入第 1 关瞬间直接黑屏圆形 SpotlightWipe 只聚焦 Madeline + 1.68x 特写 -> 停顿 -> 聚光灯猛然张开！
	if (current_room_id == "1-1R" or room_index == 0) and _pending_intro_cutscene and not seen_cutscenes.has("intro_spotlight"):
		_pending_intro_cutscene = false
		var bx := camera_x
		var by := camera_y
		var puv := _get_player_screen_uv()
		_start_camera_cutscene("intro_spotlight", [
			{"t": 0.00, "x": bx, "y": by, "zoom": 1.68, "focus": puv, "spot": 0.00, "bars": 0.0},
			{"t": 0.30, "x": bx, "y": by, "zoom": 1.68, "focus": puv, "spot": 0.115, "bars": 0.0},
			{"t": 0.94, "x": bx, "y": by, "zoom": 1.62, "focus": puv, "spot": 0.115, "bars": 0.0},
			{"t": 1.50, "x": bx, "y": by, "zoom": 1.00, "focus": puv, "spot": 1.48, "bars": 0.0}
		], [
			{"t": 0.00, "sfx": "spotlight_intro_in"},
			{"t": 0.94, "sfx": "spotlight_intro_finish"}
		], func():
			audio.set_bgm_stage("intro")
			if ui:
				var a_id := int(room.get("area", 1))
				session_shown_area_maps[a_id] = true
				ui.show_chapter_map(a_id, String(room.get("section_name", "")))
		, false)
		return

	# 2. 中段十字街口 Crossing 立体全景运镜（1.5s 简洁扫视露天信号井与滑块回程轨，暗示上下分叉，仅首次到达触发一次！）
	if current_room_id == "1-5A" and not seen_cutscenes.has("crossing_vista"):
		if player.on_ground and player.x >= 4 * C.TILE_SIZE:
			var bx := camera_x
			var by := camera_y
			var puv := _get_player_screen_uv()
			var sky_uv := Vector2(0.45, 0.22)
			audio.set_bgm_muffled(true)
			_start_camera_cutscene("crossing_vista", [
				{"t": 0.00, "x": bx,       "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0},
				{"t": 0.35, "x": bx,       "y": by,  "zoom": 1.24, "focus": puv,    "spot": 1.5, "bars": 0.85},
				{"t": 0.92, "x": bx + 48.0,"y": 0.0, "zoom": 1.06, "focus": sky_uv, "spot": 1.5, "bars": 0.85},
				{"t": 1.15, "x": bx + 48.0,"y": 0.0, "zoom": 1.06, "focus": sky_uv, "spot": 1.5, "bars": 0.85},
				{"t": 1.55, "x": bx,       "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0}
			], [], func():
				audio.set_bgm_muffled(false)
			)
			return

	# 3. 终点暮色纪念碑营地双视角推镜（从高空鹰脊悬崖俯瞰全景 OR 主线地面推向金色纪念碑！）
	if current_room_id == "1-8B" and not seen_cutscenes.has("summit_reveal"):
		var from_cliff: bool = (last_entry_spawn_key == "from_eagle_ridge")
		if player.on_ground and (from_cliff or player.x >= 8 * C.TILE_SIZE):
			var bx := camera_x
			var by := camera_y
			var end_x := maxf(0.0, float(room_px_w - C.VIEW_W))
			var puv := _get_player_screen_uv()
			var mon_uv := Vector2(0.76, 0.45)
			if from_cliff:
				_start_camera_cutscene("summit_reveal", [
					{"t": 0.00, "x": bx,    "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0},
					{"t": 0.38, "x": bx,    "y": by,  "zoom": 1.22, "focus": puv,    "spot": 1.5, "bars": 1.0},
					{"t": 1.25, "x": end_x, "y": by,  "zoom": 1.26, "focus": mon_uv, "spot": 1.5, "bars": 1.0},
					{"t": 1.65, "x": end_x, "y": by,  "zoom": 1.26, "focus": mon_uv, "spot": 1.5, "bars": 1.0},
					{"t": 2.20, "x": bx,    "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0}
				])
			else:
				_start_camera_cutscene("summit_reveal", [
					{"t": 0.00, "x": bx,    "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0},
					{"t": 0.42, "x": bx,    "y": by,  "zoom": 1.48, "focus": puv,    "spot": 1.5, "bars": 1.0},
					{"t": 1.18, "x": end_x, "y": 0.0, "zoom": 1.32, "focus": mon_uv, "spot": 1.5, "bars": 1.0},
					{"t": 1.58, "x": end_x, "y": 0.0, "zoom": 1.32, "focus": mon_uv, "spot": 1.5, "bars": 1.0},
					{"t": 2.15, "x": bx,    "y": by,  "zoom": 1.00, "focus": puv,    "spot": 1.5, "bars": 0.0}
				])
			return

# ---------------------------------------------------------------------------
# 会话级持久化 API、Room Graph 门户与房间加载
# ---------------------------------------------------------------------------
func reset_session_state(clear_berries: bool = true) -> void:
	if clear_berries:
		session_berries.clear()
		session_cassettes.clear()
	session_broken_blocks.clear()
	session_revealed_secrets.clear()
	session_visited_rooms.clear()
	session_room_checkpoints.clear()
	session_shown_area_maps.clear()
	session_flags.clear()
	session_keys.clear()
	session_consumed_keys.clear()

func has_session_flag(flag: String) -> bool:
	return flag == "" or bool(session_flags.get(flag, false))

func set_session_flag(flag: String, value = true) -> void:
	if flag == "":
		return
	session_flags[flag] = value
	for e in entities:
		if e.has_method("on_session_flag_changed"):
			e.on_session_flag_changed(flag, value, self)

func get_room_index_by_id(rid: String) -> int:
	if room_id_to_index.has(rid):
		return int(room_id_to_index[rid])
	return -1

func get_room_def(rid: String) -> Dictionary:
	var idx := get_room_index_by_id(rid)
	if idx >= 0 and idx < rooms_data.size():
		return rooms_data[idx]
	return {}

func get_landmark_entry_room_id(lm_idx: int) -> String:
	var clamped := clampi(lm_idx, 0, LANDMARK_ENTRY_ROOMS.size() - 1)
	var rid := LANDMARK_ENTRY_ROOMS[clamped]
	if room_id_to_index.has(rid):
		return rid
	return String(rooms_data[clampi(lm_idx, 0, rooms_data.size() - 1)].get("room_id", "room_0"))

func _opposite_edge(edge: String) -> String:
	match edge:
		"left": return "right"
		"right": return "left"
		"top": return "bottom"
		"bottom": return "top"
	return ""

func _can_unlock_or_pass_exit(ex: Dictionary) -> bool:
	var req := String(ex.get("require_flag", ""))
	if req == "" or has_session_flag(req):
		var u_flag := String(ex.get("unlock_flag", ""))
		if u_flag != "":
			set_session_flag(u_flag, true)
		return true
	var need_key := String(ex.get("consume_key", ""))
	if need_key != "" and session_keys.has(need_key):
		session_keys.erase(need_key)
		session_consumed_keys[need_key] = true
		set_session_flag(req, true)
		var u_flag := String(ex.get("unlock_flag", ""))
		if u_flag != "":
			set_session_flag(u_flag, true)
		audio.play_sfx("gate_open", 0.01)
		trigger_tech_banner("DOOR UNLOCKED!")
		return true
	if _lock_toast_cooldown <= 0.0:
		_lock_toast_cooldown = 0.8
		audio.play_sfx("ui_toggle_off", 0.01)
		floating_texts.append({"x": float(player.x), "y": float(player.y - 10), "text": "LOCKED", "color": Color("#ff8a9e"), "size": 16, "life": 0.75, "max_life": 0.75})
	return false

func _find_matching_exit(edge: String, tile_coord: int) -> Dictionary:
	if portal_grace_timer > 0.0 and portal_arrival_edge == edge:
		return {}
	var exits_arr = room.get("exits", [])
	if not (exits_arr is Array):
		return {}
	for ex in exits_arr:
		if String(ex.get("edge", "")) != edge:
			continue
		var min_t := int(ex.get("min_t", -999))
		var max_t := int(ex.get("max_t", 9999))
		if tile_coord >= min_t and tile_coord <= max_t:
			return ex
	return {}

func _check_room_portals(inp: Dictionary) -> void:
	var exits_arr = room.get("exits", [])
	var has_graph: bool = (exits_arr is Array and not (exits_arr as Array).is_empty())
	var ptx := clampi(int((float(player.x) + float(player.w) * 0.5) / float(C.TILE_SIZE)), 0, maxi(0, world.cols - 1))
	var pty := clampi(int((float(player.y) + float(player.h) * 0.5) / float(C.TILE_SIZE)), 0, maxi(0, world.rows - 1))

	if has_graph:
		# 1. 左边界门户（外向意图过滤）
		if player.x < 0:
			var wants_left: bool = int(inp["move_x"]) < 0 or player.vx < -8.0 or player.x < -2
			var ex := _find_matching_exit("left", pty) if wants_left else {}
			if not ex.is_empty() and _can_unlock_or_pass_exit(ex):
				_begin_portal_transition(ex)
				return
			player.x = 0
			player.vx = maxf(0.0, player.vx)
		# 2. 右边界门户
		if player.x + player.w > room_px_w:
			var wants_right: bool = int(inp["move_x"]) > 0 or player.vx > 8.0 or player.x + player.w > room_px_w + 2
			var ex := _find_matching_exit("right", pty) if wants_right else {}
			if not ex.is_empty() and _can_unlock_or_pass_exit(ex):
				_begin_portal_transition(ex)
				return
			player.x = room_px_w - player.w
			player.vx = minf(0.0, player.vx)
		# 3. 顶部边界门户
		if player.y <= 2:
			var wants_up: bool = player.vy < -5.0 or (player.state == "climb" and int(inp["move_y"]) < 0) or player.y <= 0
			var ex := _find_matching_exit("top", ptx) if wants_up else {}
			if not ex.is_empty() and _can_unlock_or_pass_exit(ex):
				_begin_portal_transition(ex)
				return
			if player.y < 0:
				player.y = 0
				player.vy = maxf(0.0, player.vy)
		# 4. 底部边界门户（必须严格优先于虚空坠死判定！）
		if player.y + player.h >= room_px_h + 2 and player.vy >= 0.0:
			var ex := _find_matching_exit("bottom", ptx)
			if not ex.is_empty() and _can_unlock_or_pass_exit(ex):
				_begin_portal_transition(ex)
				return
		if player.y > room_px_h + 6:
			player.die(self)
		return

	# 兼容旧版线性边界退化路径
	if player.x < 0:
		var wants_back: bool = int(inp["move_x"]) < 0 or player.vx < -10.0
		if room_index > 0 and wants_back and player.x + player.w < 2:
			_begin_room_transition(room_index - 1)
		else:
			player.x = 0
			player.vx = maxf(0.0, player.vx)
	if player.x + player.w > room_px_w:
		if room_index < rooms_data.size() - 1:
			_begin_room_transition(room_index + 1)
		else:
			player.x = room_px_w - player.w
			player.vx = minf(0.0, player.vx)
	if player.y <= 2:
		if bool(room.get("top_exit", false)) and room_index < rooms_data.size() - 1:
			_begin_room_transition(room_index + 1)
		elif player.y < 0:
			player.y = 0
			player.vy = maxf(0.0, player.vy)
	if player.y > room_px_h + 6:
		player.die(self)

func _update_cassette_rhythm(dt: float) -> void:
	if cassette_swap_flash > 0.0:
		cassette_swap_flash = maxf(0.0, cassette_swap_flash - dt * 4.5)
	var total_step: int = int(cassette_frame_counter / CASSETTE_STEP_FRAMES)
	var step_rem: int = cassette_frame_counter % CASSETTE_STEP_FRAMES
	cassette_frame_counter += 1

	var new_active: int = int(total_step / CASSETTE_STEPS_PER_PHASE) % 2
	var new_step8: int = total_step % CASSETTE_STEPS_PER_PHASE
	cassette_phase_frac = (float(new_step8) + float(step_rem) / float(CASSETTE_STEP_FRAMES)) / float(CASSETTE_STEPS_PER_PHASE)

	if total_step != cassette_last_total_step:
		var prev_step := cassette_last_total_step
		cassette_last_total_step = total_step
		cassette_active_idx = new_active
		cassette_step_in_phase = new_step8
		cassette_sub_beat = int(new_step8 / 2)
		for e in entities:
			if e is GE.CassetteBlock:
				if prev_step < 0:
					e.sync_immediate(new_active, new_step8, self)
				else:
					e.on_beat_step(new_active, new_step8, self)
		if new_step8 == 0:
			cassette_swap_flash = 1.0
		if audio != null:
			audio.play_cassette_step(total_step)

func load_room(idx: int, play_respawn_fx: bool) -> void:
	var ci := clampi(idx, 0, rooms_data.size() - 1)
	var rid := String(rooms_data[ci].get("room_id", "room_%d" % ci))
	load_room_by_id(rid, "default", 0, play_respawn_fx, 0.0, "", 0.0)

func load_room_by_id(target_room_id: String, spawn_key: String = "default", override_facing: int = 0, play_respawn_fx: bool = false, entry_vy: float = 0.0, src_edge: String = "", entry_vx: float = 0.0) -> void:
	var prev_bgm_stage: String = String(room.get("bgm_stage", ""))
	var idx := get_room_index_by_id(target_room_id)
	if idx < 0:
		idx = clampi(room_index, 0, rooms_data.size() - 1)
	room_index = idx
	last_entry_spawn_key = spawn_key
	var built := LevelDataCls.build_room(rooms_data[room_index])
	room = built["def"]
	current_room_id = String(room.get("room_id", "room_%d" % room_index))
	world = built["world"]
	entities = built["entities"]
	room_px_w = world.cols * C.TILE_SIZE
	room_px_h = world.rows * C.TILE_SIZE
	room_time = 0.0

	cassette_has_blocks = false
	for e in entities:
		if e is GE.CassetteBlock:
			cassette_has_blocks = true
			break
	cassette_frame_counter = 0
	cassette_active_idx = 0
	cassette_step_in_phase = 0
	cassette_sub_beat = 0
	cassette_last_total_step = -1
	cassette_phase_frac = 0.0
	cassette_swap_flash = 0.0

	# 回填本次游玩会话级持久化状态（已碎暗墙、已揭暗室遮罩 alpha=0、已收集草莓、跨房开关等）
	for e in entities:
		if e.has_method("apply_session_state"):
			e.apply_session_state(self)

	session_visited_rooms[current_room_id] = true
	var v_arr: Array = save_data.get("visited_rooms", [])
	if not v_arr.has(current_room_id):
		v_arr.append(current_room_id)
		save_data["visited_rooms"] = v_arr

	world_view.bake_room_tiles(world, String(room["theme"]), current_room_id)
	world_view.update_room_weather(String(room["theme"]), float(room["wind_x"]))
	if mode == "playing" and audio:
		var wx_abs := absf(float(room["wind_x"]))
		var bgm_st := String(room.get("bgm_stage", "city"))
		if bgm_st == "cassette" and prev_bgm_stage != "cassette" and prev_bgm_stage != "":
			audio.play_sfx("cassette_enter", 0.01)
		elif prev_bgm_stage == "cassette" and bgm_st != "cassette":
			audio.play_sfx("cassette_exit", 0.01)
		var amb_db: float = AudioManager.AMB_CALM_DB if (bgm_st == "epilogue" or bgm_st == "cassette") else (AudioManager.AMB_STORM_DB if bgm_st == "storm" else (AudioManager.AMB_WINDY_DB if (wx_abs >= 25.0 or bool(room.get("wind_gust", false))) else (AudioManager.AMB_MENU_DB if wx_abs > 5.0 else AudioManager.AMB_CALM_DB)))
		audio.fade_ambience_to(amb_db, 0.9, 0.0)
		if not _pending_intro_cutscene:
			audio.set_bgm_stage(bgm_st)
	if _atmos_mat:
		_atmos_mat.set_shader_parameter("wind_speed", float(room["wind_x"]) * 0.004)
		if room["theme"] == "summit":
			_atmos_mat.set_shader_parameter("mist_color", Color(0.95, 0.72, 0.85, 0.09))
		else:
			_atmos_mat.set_shader_parameter("mist_color", Color(0.58, 0.78, 0.98, 0.09))

	clear_transient_fx()
	_end_camera_cutscene()
	cutscene_bar_alpha = 0.0
	freeze_timer = 0.0

	var spawns_dict: Dictionary = room.get("spawns", {})
	var sp_entry = spawns_dict.get(spawn_key, spawns_dict.get("default", null))
	if sp_entry is Dictionary:
		active_spawn = Vector2i(int(sp_entry["tx"]), int(sp_entry["ty"]))
		active_spawn_facing = override_facing if override_facing != 0 else int(sp_entry.get("facing", 1))
	else:
		active_spawn = room["spawn"]
		active_spawn_facing = override_facing if override_facing != 0 else 1

	var sx := active_spawn.x * C.TILE_SIZE
	var sy := active_spawn.y * C.TILE_SIZE + (C.TILE_SIZE - 11)
	player.reset_at(sx, sy, active_spawn_facing, phys)
	# 原版 Celeste 同款 Top-Exit Auto-Pop：从底部顶口切入无实底敞口竖井时自动上跃 +4.75 格，绝不悬空跌回下层房！
	var feet_supported: bool = not world.collide_ground(player.x, player.y, player.w, player.h).is_empty()
	if src_edge == "top" and not feet_supported:
		var pop_vy: float = entry_vy if entry_vy < -1.0 else -155.0
		player.vy = pop_vy
		player.var_jump_speed = pop_vy
		player.var_jump_timer = 0.16
		player.auto_jump = true
		player.on_ground = false
		if absf(entry_vx) > 0.1:
			player.vx = entry_vx
	elif absf(entry_vy) > 0.1 and not feet_supported:
		player.vy = entry_vy
		player.on_ground = false
		if absf(entry_vx) > 0.1:
			player.vx = entry_vx
	_update_camera(0.0, true)

	if src_edge != "":
		portal_arrival_edge = _opposite_edge(src_edge)
		portal_grace_timer = 0.22
		portal_entry_x = float(player.x)
		portal_entry_y = float(player.y)
	else:
		portal_arrival_edge = ""
		portal_grace_timer = 0.0

	var lm_id := int(room.get("landmark_id", room_index))
	if lm_id > int(save_data.get("last_room", 0)):
		save_data["last_room"] = lm_id
		_persist_save()

	if play_respawn_fx:
		player.start_respawn_intro(self)

	# 4 大经典子区域首次踏入安全枢纽入口台时自动浮现 2.2s 非阻塞章节进度地图（零空平地走廊也能清晰感知旅程进度！）
	var area_id := int(room.get("area", 1))
	var should_show_map: bool = bool(room.get("is_area_entry", false)) and not session_shown_area_maps.has(area_id)
	if mode == "playing" and ui and should_show_map and not _pending_intro_cutscene:
		session_shown_area_maps[area_id] = true
		ui.show_chapter_map(area_id, String(room.get("section_name", "")))

	var hud_label := String(room.get("section_name", ""))
	var display_name := String(room["name"]) if hud_label == "" else ("%s · %s" % [current_room_id, hud_label])
	ui.update_hud(get_total_berries(), total_berries, run_deaths, _format_time(run_time), display_name)

func activate_checkpoint(cp) -> void:
	active_spawn = Vector2i(cp.tx, cp.ty - 1)
	active_spawn_facing = 1
	session_room_checkpoints[current_room_id] = {"tx": active_spawn.x, "ty": active_spawn.y, "facing": active_spawn_facing}
	for e in entities:
		if e is GE.TouchSwitch and e.activated:
			e.locked_by_checkpoint = true
		elif e is GE.SwitchGate and e.state == "open":
			e.locked_by_checkpoint = true
	audio.play_sfx("checkpoint", 0.02)
	rumble(0.28, 0.14, 0.12)
	emit_crystal_burst(cp.x, cp.y - 12.0)
	emit_shockwave(cp.x, cp.y - 12.0, Color("#8ef6ff"), 22.0, 0.24)
	floating_texts.append({"x": cp.x, "y": cp.y - 22.0, "text": "CHECKPOINT", "color": Color("#8ef6ff"), "size": 22, "life": 1.15, "max_life": 1.15})

func retry_current_room() -> void:
	if transition_state != "none":
		return
	close_dialog()
	room_time = 0.0
	var deterministic_reset: bool = (DisplayServer.get_name() == "headless" or test_keys_override != null)
	if deterministic_reset:
		cassette_frame_counter = 0
		cassette_active_idx = 0
		cassette_step_in_phase = 0
		cassette_sub_beat = 0
		cassette_last_total_step = -1
		cassette_phase_frac = 0.0
	for e in entities:
		if e.has_method("reset"): e.reset()
		if e.has_method("reset_for_retry"): e.reset_for_retry()
	clear_transient_fx()
	var sp: Vector2i = active_spawn
	var sx := sp.x * C.TILE_SIZE
	var sy := sp.y * C.TILE_SIZE + (C.TILE_SIZE - 11)
	player.reset_at(sx, sy, active_spawn_facing, phys)
	if cassette_has_blocks and not deterministic_reset:
		for e in entities:
			if e is GE.CassetteBlock:
				e.sync_immediate(cassette_active_idx, cassette_step_in_phase, self)
	_update_camera(0.0, true)
	player.start_respawn_intro(self)

func _bank_following_berries() -> void:
	for e in entities:
		if e is GE.Strawberry and e.state == "following":
			e.state = "collected"
			collect_berry(e.id, e.x, e.y)

func _begin_room_transition(next_idx: int) -> void:
	if transition_state != "none":
		return
	_bank_following_berries()
	transition_state = "closing"
	transition_alpha = 0.0
	pending_transition_action = func():
		load_room(next_idx, false)

func _begin_portal_transition(ex: Dictionary) -> void:
	if transition_state != "none":
		return
	_bank_following_berries()
	var target_rid := String(ex.get("to_room", ""))
	var target_spawn := String(ex.get("to_spawn", "default"))
	var target_facing := int(ex.get("to_facing", 0))
	var entry_vy := float(ex.get("entry_vy", 0.0))
	var entry_vx := float(ex.get("entry_vx", 0.0))
	var src_edge := String(ex.get("edge", ""))
	transition_state = "closing"
	transition_alpha = 0.0
	pending_transition_action = func():
		load_room_by_id(target_rid, target_spawn, target_facing, false, entry_vy, src_edge, entry_vx)

func on_player_dash() -> void:
	for e in entities:
		if e.has_method("on_player_dash"):
			e.on_player_dash(self)

func on_touch_switch_activated(sw) -> void:
	var total_sw := 0
	var active_sw := 0
	for e in entities:
		if e is GE.TouchSwitch:
			total_sw += 1
			if e.activated:
				active_sw += 1
	emit_crystal_burst(sw.cx, sw.cy, Color("#5cffbf"))
	emit_shockwave(sw.cx, sw.cy, Color("#ffe066"), 18.0, 0.20)
	rumble(0.25, 0.12, 0.10)
	if active_sw >= total_sw and total_sw > 0:
		audio.play_sfx("switch_last", 0.01)
		trigger_tech_banner("SWITCH GATE OPENED! (机关石门开启)")
		for e in entities:
			if e is GE.SwitchGate:
				e.trigger_open(self)
	else:
		audio.play_sfx("checkpoint", 0.01 + float(active_sw) * 0.04)
		floating_texts.append({"x": sw.cx, "y": sw.cy - 10.0, "text": "%d/%d" % [active_sw, total_sw], "color": Color("#ffe680"), "size": 20, "life": 0.85, "max_life": 0.85})

func on_player_death(_x: float, _y: float) -> void:
	run_deaths += 1
	save_data["total_deaths"] = int(save_data.get("total_deaths", 0)) + 1
	_persist_save()
	ui.update_hud(get_total_berries(), total_berries, run_deaths, _format_time(run_time), String(room["name"]))
	audio.play_sfx("death")
	shake(4.2, 0.24)
	freeze(0.06)
	rumble(0.75, 0.55, 0.24)
	pending_transition_action = func():
		room_time = 0.0
		var deterministic_reset: bool = (DisplayServer.get_name() == "headless" or test_keys_override != null)
		if deterministic_reset:
			cassette_frame_counter = 0
			cassette_active_idx = 0
			cassette_step_in_phase = 0
			cassette_sub_beat = 0
			cassette_last_total_step = -1
			cassette_phase_frac = 0.0
		for e in entities:
			if e.has_method("reset"): e.reset()
			if e.has_method("reset_for_retry"): e.reset_for_retry()
		var sp: Vector2i = active_spawn
		var sx := sp.x * C.TILE_SIZE
		var sy := sp.y * C.TILE_SIZE + (C.TILE_SIZE - 11)
		player.reset_at(sx, sy, active_spawn_facing, phys)
		if cassette_has_blocks and not deterministic_reset:
			for e in entities:
				if e is GE.CassetteBlock:
					e.sync_immediate(cassette_active_idx, cassette_step_in_phase, self)
		_update_camera(0.0, true)
		player.start_respawn_intro(self)

func collect_berry(bid: String, bx: float, by: float) -> void:
	session_berries[bid] = true
	var arr: Array = save_data.get("berries", [])
	if not arr.has(bid):
		arr.append(bid)
		save_data["berries"] = arr
		_persist_save()
	audio.play_sfx("berry_collect")
	rumble(0.25, 0.15, 0.12)
	emit_crystal_burst(bx, by)
	floating_texts.append({"x": bx, "y": by - 4.0, "text": "1000", "color": Color("#ffe680"), "life": 0.9, "max_life": 0.9})
	ui.update_hud(get_total_berries(), total_berries, run_deaths, _format_time(run_time), String(room["name"]))

func is_berry_saved(bid: String) -> bool:
	return (save_data.get("berries", []) as Array).has(bid)

func collect_cassette(cid: String, cx: float, cy: float) -> void:
	session_cassettes[cid] = true
	var arr: Array = save_data.get("cassettes", [])
	if not arr.has(cid):
		arr.append(cid)
		save_data["cassettes"] = arr
		_persist_save()
	# 空中收录磁带顺手回满冲刺与体力，配合原版清澈发现和弦 (secret) 庆祝！
	player.refill_dash(phys)
	player.refill_stamina(phys)
	freeze(0.085)
	shake(3.0, 0.18)
	rumble(0.48, 0.32, 0.18)
	audio.duck_cassette_synth(-8.0, 0.75, 0.6)
	audio.play_sfx("secret", 0.01)
	emit_crystal_burst(cx, cy, Color("#2cb6ff"))
	emit_crystal_burst(cx, cy, Color("#ff4fd8"))
	emit_shockwave(cx, cy, Color("#ff4fd8"), 30.0, 0.36)
	floating_texts.append({"x": cx, "y": cy - 10.0, "text": "B-SIDE TAPE ♪", "color": Color("#ff8cf0"), "size": 22, "life": 1.8, "max_life": 1.8})
	trigger_tech_banner("♪ 已收录 B 面磁带 · 第一章《遗忘都市》")

func is_cassette_saved(cid: String) -> bool:
	return (save_data.get("cassettes", []) as Array).has(cid)

func has_cassette(cid: String) -> bool:
	return session_cassettes.has(cid) or is_cassette_saved(cid)

func get_total_cassettes() -> int:
	var m := {}
	for c in save_data.get("cassettes", []): m[c] = true
	for c in session_cassettes.keys(): m[c] = true
	return m.size()

func get_total_berries() -> int:
	var m := {}
	for b in save_data.get("berries", []): m[b] = true
	for b in session_berries.keys(): m[b] = true
	return m.size()

func trigger_victory(instant: bool = false) -> void:
	if mode == "victory":
		return
	for e in entities:
		if e is GE.Strawberry and e.state == "following":
			e.state = "collected"
			collect_berry(e.id, e.x, e.y)
	audio.fade_bgm_to(AudioManager.BGM_DUCK_DB, 0.5)
	audio.play_stinger("victory")
	emit_crystal_burst(player.x + 4.0, float(player.y))
	var best = save_data.get("best_time", null)
	if best == null or run_time < float(best):
		save_data["best_time"] = run_time
		_persist_save()
	var show_card := func():
		mode = "victory"
		ui.show_victory("%d / %d" % [get_total_berries(), total_berries], _format_time(run_time), str(run_deaths))
		_update_title_stats()
	if instant or cutscene_active:
		show_card.call()
		return
	# 原版通关最具代表性运镜：黑屏圆形 SpotlightWipe 收束聚焦至 Madeline 停顿 -> 收黑展开明信片！
	var bx := camera_x
	var by := camera_y
	var puv := _get_player_screen_uv()
	_start_camera_cutscene("", [
		{"t": 0.00, "x": bx, "y": by, "zoom": 1.00, "focus": puv, "spot": 1.48,  "bars": 0.0},
		{"t": 0.34, "x": bx, "y": by, "zoom": 1.65, "focus": puv, "spot": 0.115, "bars": 0.0},
		{"t": 0.98, "x": bx, "y": by, "zoom": 1.68, "focus": puv, "spot": 0.115, "bars": 0.0},
		{"t": 1.28, "x": bx, "y": by, "zoom": 1.72, "focus": puv, "spot": 0.00,  "bars": 0.0}
	], [
		{"t": 0.00, "sfx": "spotlight_outro_in"},
		{"t": 0.98, "sfx": "spotlight_outro_finish"}
	], show_card, false)
	cutscene_id = "summit_victory"

# ---------------------------------------------------------------------------
# 反馈工具：顿帧、震屏、手柄震动、GPU 冲刺水波纹、粒子与对话
# ---------------------------------------------------------------------------
func freeze(dur: float) -> void:
	freeze_timer = maxf(freeze_timer, dur)

func shake(mag: float, dur: float) -> void:
	if screen_shake_scale <= 0.01:
		return
	var scaled_mag := mag * screen_shake_scale
	if scaled_mag >= shake_mag or shake_timer <= 0.0:
		shake_mag = scaled_mag
		shake_timer = maxf(shake_timer, dur)

func rumble(weak: float, strong: float, dur: float) -> void:
	if not bool(phys.get("rumble_enabled", true)):
		return
	for jid in Input.get_connected_joypads():
		Input.start_joy_vibration(jid, weak, strong, dur)

func trigger_dash_ripple(wx: float, wy: float, peak_str: float = 0.024, dur: float = 0.28) -> void:
	ripple_center_uv = Vector2(
		clampf((wx - get_cam_x()) / float(C.VIEW_W), 0.04, 0.96),
		clampf((wy - get_cam_y()) / float(C.VIEW_H), 0.04, 0.96)
	)
	ripple_peak_str = peak_str
	ripple_dur = dur
	ripple_timer = dur

func trigger_tech_banner(label_txt: String) -> void:
	if not show_tech_toast:
		return
	ui.show_tech(label_txt)
	tech_banner_timer = 1.25

func clear_transient_fx() -> void:
	particles.clear()
	afterimages.clear()
	shockwaves.clear()
	death_orbs.clear()
	floating_texts.clear()

func emit_dust(px: float, py: float, count: int, kind: String) -> void:
	var spread := 95.0 if kind == "super" else (54.0 if kind == "land" else 35.0)
	for i in range(count):
		var life := randf_range(0.24, 0.46)
		particles.append({
			"x": px + randf_range(-3.0, 3.0), "y": py - 1.0,
			"vx": randf_range(-0.5, 0.5) * spread,
			"vy": -(10.0 + randf() * (45.0 if kind == "super" else 22.0)),
			"gravity": 48.0, "drag": 2.6,
			"life": life, "max_life": life,
			"size": 6.0 if kind == "super" else (5.0 if kind == "land" else 4.0),
			"color": Color("#b8f4ff") if kind == "super" else Color("#e2f2ff"),
			"kind": "dust"
		})

func emit_wall_jump(px: float, py: float, dir: int) -> void:
	for i in range(7):
		var life := randf_range(0.22, 0.40)
		particles.append({
			"x": px, "y": py + randf_range(-4.0, 4.0),
			"vx": dir * randf_range(15.0, 60.0), "vy": randf_range(-27.0, 18.0),
			"gravity": 38.0, "drag": 2.0, "life": life, "max_life": life,
			"size": 4.5, "color": Color("#e6f5ff"), "kind": "dust" if i % 2 == 0 else "dot"
		})

func emit_wall_slide(px: float, py: float) -> void:
	particles.append({
		"x": px, "y": py + randf_range(-2.0, 2.0), "vx": randf_range(-7.0, 7.0), "vy": randf_range(-22.0, -8.0),
		"gravity": 25.0, "drag": 0.0, "life": 0.22, "max_life": 0.22,
		"size": 3.5, "color": Color("#c9e6ff"), "kind": "dust"
	})

func emit_sweat(px: float, py: float) -> void:
	particles.append({
		"x": px + randf_range(-3.0, 3.0), "y": py, "vx": randf_range(-12.0, 12.0), "vy": randf_range(-43.0, -28.0),
		"gravity": 160.0, "drag": 0.0, "life": 0.3, "max_life": 0.3,
		"size": 1.5, "color": Color("#7ef0ff"), "kind": "dot"
	})

func emit_dash_burst(px: float, py: float, dx: float, dy: float, has_pink: bool) -> void:
	var c1 := Color("#ffb8e6") if has_pink else Color("#52dcff")
	for i in range(14):
		var ang := atan2(-dy, -dx) + randf_range(-0.7, 0.7)
		var spd := randf_range(25.0, 110.0)
		var life := randf_range(0.22, 0.42)
		particles.append({
			"x": px + randf_range(-2.0, 2.0), "y": py + randf_range(-2.0, 2.0),
			"vx": cos(ang) * spd, "vy": sin(ang) * spd, "gravity": 0.0, "drag": 3.5,
			"life": life, "max_life": life, "size": 2.0 if randf() < 0.4 else 1.3,
			"color": Color.WHITE if i % 3 == 0 else c1, "kind": "star" if i % 5 == 0 else "dot"
		})

func emit_dash_trail(px: float, py: float, has_pink: bool) -> void:
	particles.append({
		"x": px + randf_range(-2.5, 2.5), "y": py + randf_range(-3.0, 3.0),
		"vx": randf_range(-9.0, 9.0), "vy": randf_range(-9.0, 9.0),
		"gravity": 0.0, "drag": 0.0, "life": 0.22, "max_life": 0.22,
		"size": 1.5, "color": Color("#ff9ad6") if has_pink else Color("#6be7ff"), "kind": "dot"
	})

func emit_crystal_burst(px: float, py: float, base_col: Color = Color("#2be39c")) -> void:
	var hi_col: Color = base_col.lightened(0.55)
	for i in range(14):
		var a := (TAU * i) / 14.0 + randf() * 0.2
		var spd := randf_range(30.0, 85.0)
		var life := randf_range(0.32, 0.48)
		particles.append({
			"x": px, "y": py, "vx": cos(a) * spd, "vy": sin(a) * spd,
			"gravity": 0.0, "drag": 3.0, "life": life, "max_life": life,
			"size": 5.0 if i % 3 == 0 else 1.6,
			"color": hi_col if i % 2 == 0 else base_col,
			"kind": "star" if i % 3 == 0 else "dot"
		})

func emit_dream_trail(px: float, py: float) -> void:
	var cols: Array[Color] = [Color("#ff73b9"), Color("#5ce1ff"), Color("#ffe066"), Color("#6ef59a"), Color.WHITE]
	for i in range(2):
		var life := randf_range(0.24, 0.40)
		particles.append({
			"x": px + randf_range(-3.0, 3.0), "y": py + randf_range(-3.0, 3.0),
			"vx": randf_range(-16.0, 16.0), "vy": randf_range(-16.0, 16.0),
			"gravity": 0.0, "drag": 2.5, "life": life, "max_life": life,
			"size": 2.0 if i == 0 else 1.2,
			"color": cols[randi() % cols.size()],
			"kind": "dot"
		})

func emit_dream_burst(px: float, py: float) -> void:
	var cols: Array[Color] = [Color("#ff73b9"), Color("#5ce1ff"), Color("#ffe066"), Color("#6ef59a"), Color.WHITE]
	for i in range(14):
		var a := (TAU * i) / 14.0 + randf() * 0.2
		var spd := randf_range(28.0, 92.0)
		var life := randf_range(0.26, 0.46)
		particles.append({
			"x": px, "y": py, "vx": cos(a) * spd, "vy": sin(a) * spd,
			"gravity": 0.0, "drag": 3.2, "life": life, "max_life": life,
			"size": 4.5 if i % 3 == 0 else 1.6,
			"color": cols[i % cols.size()],
			"kind": "star" if i % 3 == 0 else "dot"
		})

func emit_rock_debris(px: float, py: float, w: float, h: float, count: int) -> void:
	for i in range(count):
		var life := randf_range(0.35, 0.60)
		particles.append({
			"x": px + randf() * w, "y": py + randf() * h,
			"vx": randf_range(-32.5, 32.5), "vy": randf_range(-60.0, -15.0),
			"gravity": 240.0, "drag": 0.0, "life": life, "max_life": life,
			"size": 2.0 if randf() < 0.5 else 1.5,
			"color": Color("#9c7865") if i % 2 == 0 else Color("#4a352f"), "kind": "debris"
		})

func emit_stone_debris(px: float, py: float, w: float, h: float, count: int) -> void:
	for i in range(count):
		var life := randf_range(0.38, 0.68)
		var col := Color("#545d85") if i % 3 == 0 else (Color("#2f3352") if i % 3 == 1 else Color("#141224"))
		particles.append({
			"x": px + randf() * w, "y": py + randf() * h,
			"vx": randf_range(-65.0, 65.0), "vy": randf_range(-85.0, -18.0),
			"gravity": 260.0, "drag": 0.0, "life": life, "max_life": life,
			"size": 3.0 if i % 4 == 0 else 2.0,
			"color": col, "kind": "debris"
		})

func emit_sparkle(px: float, py: float, col: Color) -> void:
	var life := randf_range(0.35, 0.55)
	particles.append({
		"x": px + randf_range(-5.0, 5.0), "y": py + randf_range(-5.0, 5.0),
		"vx": randf_range(-6.0, 6.0), "vy": randf_range(-24.0, -10.0),
		"gravity": 0.0, "drag": 0.0, "life": life, "max_life": life,
		"size": 4.5, "color": col, "kind": "star"
	})

func emit_campfire_spark(px: float, py: float) -> void:
	var life := randf_range(0.45, 0.80)
	particles.append({
		"x": px + randf_range(-3.0, 3.0), "y": py - 2.0,
		"vx": randf_range(-13.0, 3.0), "vy": randf_range(-42.0, -18.0),
		"gravity": 0.0, "drag": 0.0, "life": life, "max_life": life,
		"size": 1.8 if randf() < 0.4 else 1.2,
		"color": Color("#ff9d3b") if randf() < 0.5 else Color("#ffe066"), "kind": "dot"
	})

func emit_shockwave(px: float, py: float, col: Color, max_r: float = 18.0, dur: float = 0.18) -> void:
	shockwaves.append({"x": px, "y": py, "r": 2.0, "max_r": max_r, "life": dur, "max_life": dur, "color": col})

func emit_afterimage(p) -> void:
	var hc: Array = []
	for pt in p.hair: hc.append(pt)
	afterimages.append({
		"x": float(p.x), "y": float(p.y), "w": p.w, "h": p.h,
		"hair": hc, "color": Color("#ff69b4") if p.dashes > 0 else Color("#30c5ff"),
		"life": 0.22, "max_life": 0.22
	})

func emit_death_orbs(px: float, py: float, orb_mode: String, col: Color, p_dur: float = -1.0) -> void:
	death_orbs.clear()
	var dur: float = p_dur if p_dur > 0.0 else (0.48 if orb_mode == "explode" else 0.52)
	var rot := 1.25 if orb_mode == "explode" else -1.25
	for i in range(8):
		var ang := (TAU * i) / 8.0
		death_orbs.append({
			"cx": px, "cy": py, "ang": ang, "rot_speed": rot,
			"color": col, "mode": orb_mode, "t": 0.0, "dur": dur,
			"max_dist": 24.0
		})

func _update_particles(dt: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		pt["life"] = float(pt["life"]) - dt
		if float(pt["life"]) <= 0.0:
			particles.remove_at(i); continue
		pt["vy"] = float(pt["vy"]) + float(pt["gravity"]) * dt
		if float(pt["drag"]) > 0.0:
			var f := maxf(0.0, 1.0 - float(pt["drag"]) * dt)
			pt["vx"] = float(pt["vx"]) * f
			pt["vy"] = float(pt["vy"]) * f
		pt["x"] = float(pt["x"]) + float(pt["vx"]) * dt
		pt["y"] = float(pt["y"]) + float(pt["vy"]) * dt

	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i]["life"] = float(afterimages[i]["life"]) - dt
		if float(afterimages[i]["life"]) <= 0.0: afterimages.remove_at(i)

	for i in range(shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = shockwaves[i]
		sw["life"] = float(sw["life"]) - dt
		if float(sw["life"]) <= 0.0:
			shockwaves.remove_at(i); continue
		var pr := 1.0 - float(sw["life"]) / float(sw["max_life"])
		sw["r"] = 2.0 + (float(sw["max_r"]) - 2.0) * (1.0 - pow(1.0 - pr, 2.0))

	for i in range(death_orbs.size() - 1, -1, -1):
		death_orbs[i]["t"] = float(death_orbs[i]["t"]) + dt
		if float(death_orbs[i]["t"]) >= float(death_orbs[i]["dur"]):
			death_orbs.remove_at(i)

	for i in range(floating_texts.size() - 1, -1, -1):
		floating_texts[i]["life"] = float(floating_texts[i]["life"]) - dt
		floating_texts[i]["y"] = float(floating_texts[i]["y"]) - 16.0 * dt
		if float(floating_texts[i]["life"]) <= 0.0: floating_texts.remove_at(i)

# ---------------------------------------------------------------------------
# 多页动态立绘对话框
# ---------------------------------------------------------------------------
func open_dialog_sequence(entries: Array) -> void:
	if entries.is_empty():
		return
	dialog_queue = entries
	dialog_index = 0
	dialog_open = true
	audio.set_bgm_muffled(true)
	_show_dialog_page()
	audio.play_sfx("climb_hop")

func _show_dialog_page() -> void:
	var e: Dictionary = dialog_queue[dialog_index]
	dialog_full_text = String(e.get("text", ""))
	dialog_char_float = 0.0
	dialog_portrait_key = String(e.get("portrait", "signpost"))
	dialog_anim_timer = 0.0
	dialog_blip_timer = 0.0
	var hint := "按 C / 空格 / 回车 下一句 ▸" if (dialog_index + 1 < dialog_queue.size()) else "按 C / 空格 / 回车 关闭"
	ui.update_dialog_visual(String(e.get("speaker", "路牌")), "", hint, dialog_portrait_key, true, 0.0)

func _update_dialog(dt: float) -> void:
	dialog_anim_timer += dt
	var done := dialog_char_float >= float(dialog_full_text.length())
	if not done:
		var prev_c := floori(dialog_char_float)
		dialog_char_float = minf(float(dialog_full_text.length()), dialog_char_float + dt * 44.0)
		var cur_c := floori(dialog_char_float)
		if cur_c != prev_c:
			dialog_blip_timer -= dt
			if dialog_blip_timer <= 0.0 and cur_c % 2 == 0:
				dialog_blip_timer = 0.055
				audio.play_dialog_blip(dialog_portrait_key)
	var e: Dictionary = dialog_queue[dialog_index]
	var hint := "按 C / 空格 / 回车 下一句 ▸" if (dialog_index + 1 < dialog_queue.size()) else "按 C / 空格 / 回车 关闭"
	ui.update_dialog_visual(String(e.get("speaker", "路牌")), dialog_full_text.substr(0, floori(dialog_char_float)), hint, dialog_portrait_key, not done, dialog_anim_timer)

func advance_dialog() -> void:
	if not dialog_open:
		return
	if dialog_char_float < float(dialog_full_text.length()):
		dialog_char_float = float(dialog_full_text.length())
		var e: Dictionary = dialog_queue[dialog_index]
		var hint := "按 C / 空格 / 回车 下一句 ▸" if (dialog_index + 1 < dialog_queue.size()) else "按 C / 空格 / 回车 关闭"
		ui.update_dialog_visual(String(e.get("speaker", "路牌")), dialog_full_text, hint, dialog_portrait_key, false, dialog_anim_timer)
	elif dialog_index + 1 < dialog_queue.size():
		dialog_index += 1
		_show_dialog_page()
		audio.play_sfx("climb_hop")
	else:
		close_dialog()
	jump_buffer_timer = 0.0
	dash_buffer_timer = 0.0

func close_dialog() -> void:
	if not dialog_open:
		return
	dialog_open = false
	dialog_queue.clear()
	audio.set_bgm_muffled(false)
	ui.hide_dialog()

# ---------------------------------------------------------------------------
# UI 动作与存档
# ---------------------------------------------------------------------------
func set_title_3d_active(active: bool) -> void:
	if _svc_3d:
		_svc_3d.visible = active
	if _sv_3d:
		_sv_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func launch_from_title(lm_idx: int, reset_stats: bool) -> void:
	if _launching_from_3d:
		return
	_launching_from_3d = true
	var safe_lm := clampi(lm_idx, 0, LANDMARK_ENTRY_ROOMS.size() - 1)
	var target_rid := get_landmark_entry_room_id(safe_lm)
	# 干脆确认音 + 柔和收尾标题曲与和弦，同时呼啸风雪略增强呼应 3D 穿云俯冲！
	audio.play_sfx("ui_select", 0.0, -1.0)
	audio.stop_stinger(0.32)
	audio.fade_ambience_to(AudioManager.AMB_DIVE_DB, 0.45, 0.0)
	if safe_lm == 0 and reset_stats:
		# 即将进入黑屏聚光灯开场动画：先平滑静音标题曲，等聚光灯彻底展开后再淡入第一章雪山主旋律
		audio.stop_bgm(0.45)
	else:
		audio.play_bgm_track("snow", AudioManager.BGM_NORMAL_DB, 1.1, 0.0)
	if ui:
		ui.play_dive_out()
	if mountain_3d:
		mountain_3d.set_room_focus(safe_lm)
		mountain_3d.set_view("dive")
	var tw := create_tween()
	tw.tween_interval(0.46)
	tw.tween_callback(func():
		transition_state = "closing"
		transition_alpha = 0.0
	)
	tw.tween_property(self, "transition_alpha", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_launching_from_3d = false
		start_chapter_by_id(target_rid, reset_stats)
		if safe_lm == 0 and reset_stats:
			transition_state = "none"
			transition_alpha = 0.0
		else:
			transition_state = "opening"
			transition_alpha = 1.0
	)

func start_landmark(lm_idx: int, reset_stats: bool) -> void:
	start_chapter_by_id(get_landmark_entry_room_id(lm_idx), reset_stats)

func start_chapter(idx: int, reset_stats: bool) -> void:
	var ci := clampi(idx, 0, rooms_data.size() - 1)
	var rid := String(rooms_data[ci].get("room_id", "room_%d" % ci))
	start_chapter_by_id(rid, reset_stats)

func start_chapter_by_id(rid: String, reset_stats: bool) -> void:
	_launching_from_3d = false
	set_title_3d_active(false)
	ui.title_overlay.visible = false
	ui.room_overlay.visible = false
	ui.pause_overlay.visible = false
	ui.victory_overlay.visible = false
	ui.hud_root.visible = true
	var idx := get_room_index_by_id(rid)
	if idx < 0:
		idx = 0
	# 从标题或暂停菜单重新进入关卡：清空本次会话的已破暗墙、已揭暗室遮罩与跨房开关！
	reset_session_state(reset_stats)
	if reset_stats:
		run_time = 0.0
		run_deaths = 0
		if idx == 0:
			is_fresh_story_run = true
			seen_cutscenes.clear()
			_pending_intro_cutscene = true
		else:
			is_fresh_story_run = false
			_pending_intro_cutscene = false
	else:
		is_fresh_story_run = false
		_pending_intro_cutscene = false
	mode = "playing"
	close_dialog()
	var fresh_intro := (reset_stats and idx == 0)
	if fresh_intro:
		# 黑屏聚光灯开场期间保留柔和雪风、静音 BGM，运镜结束自动平滑淡入第一章雪山主旋律
		audio.stop_stinger(0.15)
		audio.stop_bgm(0.20)
		audio.fade_ambience_to(AudioManager.AMB_MENU_DB, 0.5, 0.0)
	else:
		audio.stop_stinger(0.20)
		audio.play_bgm_track("snow", AudioManager.BGM_NORMAL_DB, 0.9, 0.0)
	load_room_by_id(rid, "default", 0, not fresh_intro, 0.0, "")
	if fresh_intro:
		# 直接稳站雪地并立刻进入黑屏聚光灯开场（绝不先闪一下亮屏再变黑！）
		player.y = (active_spawn.y + 1) * C.TILE_SIZE - player.h
		player.on_ground = true
		_update_camera(0.0, true)
		_check_story_cutscenes()

func pause_game() -> void:
	mode = "paused"
	audio.play_sfx("ui_pause", 0.01)
	audio.set_bgm_muffled(true)
	if audio.is_bgm_playing():
		audio.fade_bgm_to(AudioManager.BGM_PAUSE_DB, 0.28)
	ui.show_pause()

func resume_game() -> void:
	mode = "playing"
	audio.play_sfx("ui_unpause", 0.01)
	audio.set_bgm_muffled(false)
	audio.set_bgm_stage(String(room.get("bgm_stage", "city")))
	ui.hide_pause()

func toggle_pause() -> void:
	if mode == "playing": pause_game()
	elif mode == "paused": resume_game()

func back_to_title() -> void:
	mode = "title"
	_launching_from_3d = false
	if cutscene_active:
		cutscene_active = false
		cutscene_id = ""
		cutscene_on_finish = Callable()
		spotlight_active = false
		camera_zoom = 1.0
	close_dialog()
	ui.pause_overlay.visible = false
	ui.room_overlay.visible = false
	ui.options_overlay.visible = false
	ui.controls_overlay.visible = false
	ui.victory_overlay.visible = false
	ui.hud_root.visible = false
	ui.lab_panel.visible = false
	ui.hide_chapter_map()
	reset_session_state(true)
	sync_mouse_visibility()
	set_title_3d_active(true)
	if mountain_3d:
		mountain_3d.set_view("main_menu")
	audio.stop_stinger(0.25)
	audio.set_bgm_muffled(false, true)
	audio.fade_ambience_to(AudioManager.AMB_MENU_DB, 0.9, 0.0)
	audio.set_bgm_stage("title")
	ui.enter_title_main_menu(true)
	load_room(0, false)
	_update_title_stats()

func quit_game() -> void:
	for jid in Input.get_connected_joypads():
		Input.stop_joy_vibration(jid)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	OS.low_processor_usage_mode = false
	if audio:
		audio.stop_stinger(0.0)
		audio.stop_bgm(0.0)
		audio.stop_ambience(0.0)
	_persist_save()
	get_tree().quit()

func toggle_mute() -> void:
	audio.set_muted(not audio.muted)
	if ui:
		ui.refresh_options_labels()

func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	fullscreen_enabled = enabled
	if DisplayServer.get_name() != "headless":
		# 永远只使用无边框全屏 (WINDOW_MODE_FULLSCREEN) 或标准窗口，严禁独占全屏，切微信 0ms 无黑屏！
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
			if not enabled:
				DisplayServer.window_set_size(Vector2i(C.CANVAS_W, C.CANVAS_H))
	if persist:
		save_data["fullscreen"] = fullscreen_enabled
		_persist_save()
	if ui:
		ui.refresh_options_labels()

func toggle_fullscreen() -> void:
	set_fullscreen(not fullscreen_enabled, true)

func set_bgm_option(enabled: bool) -> void:
	audio.set_bgm_enabled(enabled)
	save_data["bgm_enabled"] = enabled
	_persist_save()
	if ui:
		ui.refresh_options_labels()

func cycle_screen_shake(dir: int = 1) -> void:
	var levels: Array[float] = [1.0, 0.5, 0.0]
	var cur_i := 0
	for i in range(levels.size()):
		if absf(screen_shake_scale - levels[i]) < 0.05:
			cur_i = i
			break
	cur_i = (cur_i + dir + levels.size()) % levels.size()
	screen_shake_scale = levels[cur_i]
	save_data["screen_shake"] = screen_shake_scale
	_persist_save()
	if ui:
		ui.refresh_options_labels()

func set_rumble_option(enabled: bool) -> void:
	phys["rumble_enabled"] = enabled
	if not enabled:
		for jid in Input.get_connected_joypads():
			Input.stop_joy_vibration(jid)
	save_data["rumble_enabled"] = enabled
	_persist_save()
	if ui:
		ui.refresh_options_labels()

func set_tech_toast_option(enabled: bool) -> void:
	show_tech_toast = enabled
	if not enabled and ui:
		ui.hide_tech()
	save_data["show_tech_toast"] = enabled
	_persist_save()
	if ui:
		ui.refresh_options_labels()

func toggle_grab_mode() -> void:
	grab_toggle_mode = not grab_toggle_mode
	grab_toggled_on = false
	save_data["grab_toggle"] = grab_toggle_mode
	_persist_save()
	if ui:
		ui.refresh_options_labels()

func reset_physics_defaults() -> void:
	phys = C.DEFAULT_PHYS.duplicate(true)
	player.dashes = mini(player.dashes, 1)

func _update_title_stats() -> void:
	var bc: int = (save_data.get("berries", []) as Array).size()
	var bt = save_data.get("best_time", null)
	var td: int = int(save_data.get("total_deaths", 0))
	if bc == 0 and bt == null and td == 0:
		ui.update_title_stats("第一章《遗忘都市》1-1 ~ 1-8 · %d 颗草莓等你收集" % total_berries)
		return
	var best_s := ("第一章最佳 " + _format_time(float(bt))) if bt != null else "尚未通关"
	ui.update_title_stats("已收集草莓 %d/%d · %s · 累计重试 %d 次" % [bc, total_berries, best_s, td])

# ---------------------------------------------------------------------------
# 官方 platformer-levels 模拟玩家测量钩子（零侵入，供 tests/measure_difficulty.gd 调用）
# ---------------------------------------------------------------------------
func level_hook_rooms() -> Array:
	var out: Array = []
	for i in range(rooms_data.size()):
		var r: Dictionary = rooms_data[i]
		var has_col := false
		for e in r.get("entities", []):
			if e["type"] == "berry" or e["type"] == "cassette":
				has_col = true
				break
		out.append({
			"id": String(r.get("room_id", "room_%d" % i)),
			"index": i,
			"name": String(r.get("name", "")),
			"area": int(r.get("area", 1)),
			"landmark_id": int(r.get("landmark_id", 0)),
			"kind": String(r.get("kind", "main")),
			"beat": String(r.get("beat", "develop")),
			"has_collectible": has_col
		})
	return out

func level_hook_goto(room_id_or_idx, reset_session: bool = true) -> void:
	if reset_session:
		reset_session_state(true)
	mode = "playing"
	is_fresh_story_run = false
	_pending_intro_cutscene = false
	cutscene_on_finish = Callable()
	_end_camera_cutscene()
	close_dialog()
	transition_state = "none"
	transition_alpha = 0.0
	pending_transition_action = Callable()
	freeze_timer = 0.0
	jump_buffer_timer = 0.0
	dash_buffer_timer = 0.0
	_prev_actions.clear()
	_pending_presses.clear()
	test_keys_override = []
	if room_id_or_idx is String:
		load_room_by_id(room_id_or_idx, "default", 0, false, 0.0, "")
	else:
		load_room(int(room_id_or_idx), false)
	player.state = "normal"

func _room_berry_collected_or_following(target_room_id: String = "") -> bool:
	var rid := target_room_id if target_room_id != "" else current_room_id
	if room_id_to_index.has(rid):
		var rdata: Dictionary = rooms_data[int(room_id_to_index[rid])]
		for ed in rdata.get("entities", []):
			var et := String(ed.get("type", ""))
			if et == "berry":
				var bid := String(ed.get("id", ""))
				if session_berries.has(bid):
					return true
				for e in entities:
					if e is GE.Strawberry and e.id == bid and (e.state == "following" or e.state == "collected"):
						return true
			elif et == "cassette":
				var cid := String(ed.get("id", ""))
				if session_cassettes.has(cid):
					return true
				for e in entities:
					if e is GE.Cassette and e.id == cid and e.collected:
						return true
		return false
	for e in entities:
		if e is GE.Strawberry and (e.state == "following" or e.state == "collected" or session_berries.has(e.id)):
			return true
	return false

func level_hook_state(saved_deaths: int = -1, start_room_id: String = "") -> Dictionary:
	var dead_now: bool = (player.state == "dead") or (saved_deaths >= 0 and run_deaths > saved_deaths)
	var exited: bool = (not dead_now) and ((transition_state == "closing") or (start_room_id != "" and current_room_id != start_room_id))
	var victory_now: bool = (mode == "victory") or (cutscene_active and cutscene_id == "summit_victory")
	var done_now: bool = victory_now or exited
	var check_rid := start_room_id if start_room_id != "" else current_room_id
	var is_opt := false
	if room_id_to_index.has(check_rid):
		is_opt = (String(rooms_data[int(room_id_to_index[check_rid])].get("kind", "main")) == "optional")
	var has_col := _room_berry_collected_or_following(check_rid)
	if is_opt and exited:
		done_now = has_col
	return {
		"x": float(player.x) + float(player.w) * 0.5,
		"y": float(player.y) + float(player.h) * 0.5,
		"vx": player.vx,
		"vy": player.vy,
		"onGround": player.on_ground and player.vy >= 0.0,
		"dead": dead_now,
		"done": done_now,
		"room": room_index,
		"room_id": current_room_id,
		"finished": (mode == "victory"),
		"holding_collectible": has_col
	}

func _format_time(sec: float) -> String:
	var mins := floori(sec / 60.0)
	var rem := fmod(sec, 60.0)
	var whole := floori(rem)
	var cs := floori((rem - float(whole)) * 100.0)
	return "%02d:%02d.%02d" % [mins, whole, cs]

func check_for_updates() -> void:
	if updater == null:
		return
	if ui:
		ui.set_update_status("checking", "正在检查 GitHub 新版本...", {})
	updater.check_github_release(C.GITHUB_REPO)

func start_update_download(info: Dictionary) -> void:
	if updater == null:
		return
	updater.start_download_update(info)

func cancel_update_download() -> void:
	if updater:
		updater.cancel_download()

func _on_update_check_finished(info: Dictionary) -> void:
	if ui == null:
		return
	var st := String(info.get("status", "error"))
	if st == "update_available":
		ui.set_update_status("available", "发现新版本 %s · 按确认查看更新" % String(info.get("latest_version", "")), info)
		ui.open_update_modal(info)
	else:
		ui.set_update_status(st, String(info.get("message", "")), info)

func _on_update_download_progress(downloaded: int, total: int) -> void:
	if ui:
		ui.update_download_progress(downloaded, total)

func _on_update_download_status(_stage: String, message: String) -> void:
	if ui:
		ui.set_update_modal_status(message, false)

func _on_update_download_ready(file_path: String, is_installer: bool) -> void:
	_persist_save()
	var ok: bool = updater.apply_downloaded_update(file_path, is_installer)
	if ok:
		if ui:
			ui.set_update_modal_status("已启动原地更新，游戏将自动关闭并重启至新版本...", false)
		var tw := create_tween()
		tw.tween_interval(0.35)
		tw.tween_callback(func(): get_tree().quit())
	else:
		if ui:
			ui.set_update_modal_status("无法启动更新程序，请选择「浏览器打开」手动下载。", true)

func _on_update_download_failed(reason: String) -> void:
	if ui:
		ui.set_update_modal_status(reason, true)

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		save_data = _migrate_save_data(parsed)

func _migrate_save_data(raw: Dictionary) -> Dictionary:
	# 面向后续版本迭代的向前兼容存档迁移：保留所有已收集草莓、最佳速通、死亡统计与玩家显示/手感设置
	var migrated := {
		"save_version": C.SAVE_FORMAT_VERSION,
		"berries": raw.get("berries", []),
		"cassettes": raw.get("cassettes", []),
		"visited_rooms": raw.get("visited_rooms", []),
		"best_time": raw.get("best_time", null),
		"total_deaths": int(raw.get("total_deaths", 0)),
		"last_room": int(raw.get("last_room", 0)),
		"grab_toggle": bool(raw.get("grab_toggle", false)),
		"fullscreen": bool(raw.get("fullscreen", true)),
		"bgm_enabled": bool(raw.get("bgm_enabled", true)),
		"screen_shake": float(raw.get("screen_shake", 1.0)),
		"rumble_enabled": bool(raw.get("rumble_enabled", true)),
		"show_tech_toast": bool(raw.get("show_tech_toast", true))
	}
	return migrated

func _persist_save() -> void:
	save_data["save_version"] = C.SAVE_FORMAT_VERSION
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save_data))
