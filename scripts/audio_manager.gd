# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name AudioManager
extends Node

# 原生 Godot 4 零延迟多通道 48kHz WAV 音效（基于官方许可的 EXOK Celeste 64 Content/Audio 原声解包）+ 官方雪山配乐循环
var muted: bool = false
var bgm_enabled: bool = true

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _stinger_player: AudioStreamPlayer
var _stinger_tween: Tween = null
var _bgm_streams: Dictionary = {}
var _active_bgm_key: String = "snow"
var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween = null
var _bgm_target_db: float = -4.0
var _amb_player: AudioStreamPlayer
var _amb_tween: Tween = null
var _amb_target_db: float = -18.0
var _window_focused: bool = true

const BGM_NORMAL_DB: float = -4.0
const BGM_TITLE_DB: float = -6.5
const BGM_PAUSE_DB: float = -11.5
const BGM_DUCK_DB: float = -24.0
const BGM_UNFOCUSED_DB: float = -34.0
const BGM_SILENT_DB: float = -54.0

const AMB_BOOT_DB: float = -13.5
const AMB_TITLE_DB: float = -10.5
const AMB_MENU_DB: float = -16.0
const AMB_DIVE_DB: float = -11.0
const AMB_WINDY_DB: float = -12.0
const AMB_CALM_DB: float = -24.0
const AMB_UNFOCUSED_DB: float = -42.0

const SFX_FILES: Dictionary = {
	"jump": "res://assets/audio/jump.wav",
	"super_jump": "res://assets/audio/super_jump.wav",
	"wall_jump": "res://assets/audio/wall_jump.wav",
	"climb_hop": "res://assets/audio/climb_hop.wav",
	"grab": "res://assets/audio/grab.wav",
	"footstep": "res://assets/audio/footstep.wav",
	"land": "res://assets/audio/land.wav",
	"dash": "res://assets/audio/dash.wav",
	"dash_pink": "res://assets/audio/dash_pink.wav",
	"crystal": "res://assets/audio/crystal.wav",
	"crystal_return": "res://assets/audio/crystal_return.wav",
	"spring": "res://assets/audio/spring.wav",
	"crumble_shake": "res://assets/audio/crumble_shake.wav",
	"crumble_break": "res://assets/audio/crumble_break.wav",
	"break_wall": "res://assets/audio/break_wall.wav",
	"secret": "res://assets/audio/secret.wav",
	"zip_start": "res://assets/audio/zip_start.wav",
	"zip_impact": "res://assets/audio/zip_impact.wav",
	"zip_return": "res://assets/audio/zip_return.wav",
	"berry_touch": "res://assets/audio/berry_touch.wav",
	"berry_collect": "res://assets/audio/berry_collect.wav",
	"berry_flee": "res://assets/audio/berry_flee.wav",
	"death": "res://assets/audio/death.wav",
	"respawn": "res://assets/audio/respawn.wav",
	"checkpoint": "res://assets/audio/checkpoint.wav",
	"victory": "res://assets/audio/victory.wav",
	"bird_flap": "res://assets/audio/bird_flap.wav",
	"blip_madeline": "res://assets/audio/blip_madeline.wav",
	"blip_sign": "res://assets/audio/blip_sign.wav",
	"ui_start": "res://assets/audio/ui_start.wav",
	"ui_select": "res://assets/audio/ui_select.wav",
	"ui_pause": "res://assets/audio/ui_pause.wav",
	"ui_unpause": "res://assets/audio/ui_unpause.wav",
	"ui_gameboot": "res://assets/audio/ui_gameboot.wav",
	"ui_roll_up": "res://assets/audio/ui_roll_up.wav",
	"ui_roll_down": "res://assets/audio/ui_roll_down.wav",
	"ui_toggle_on": "res://assets/audio/ui_toggle_on.wav",
	"ui_toggle_off": "res://assets/audio/ui_toggle_off.wav",
	"ui_postcard_flip": "res://assets/audio/ui_postcard_flip.wav",
	"spotlight_intro_in": "res://assets/audio/spotlight_intro_in.wav",
	"spotlight_intro_finish": "res://assets/audio/spotlight_intro_finish.wav",
	"spotlight_outro_in": "res://assets/audio/spotlight_outro_in.wav",
	"spotlight_outro_finish": "res://assets/audio/spotlight_outro_finish.wav",
	"pink_crystal": "res://assets/audio/pink_crystal.wav",
	"pink_crystal_return": "res://assets/audio/pink_crystal_return.wav",
	"switch_last": "res://assets/audio/switch_last.wav",
	"gate_open": "res://assets/audio/gate_open.wav",
	"gate_finish": "res://assets/audio/gate_finish.wav",
	"booster_in": "res://assets/audio/booster_in.wav",
	"booster_out": "res://assets/audio/booster_out.wav",
	"dream_enter": "res://assets/audio/dream_enter.wav",
	"dream_exit": "res://assets/audio/dream_exit.wav"
}

# 各原声 WAV 响度微调，确保跳跃/脚步柔和清脆、冲刺/死亡饱满有冲击力且不刺耳
const SFX_GAIN_DB: Dictionary = {
	"jump": -1.5,
	"super_jump": -1.0,
	"wall_jump": -1.5,
	"climb_hop": -3.0,
	"grab": -4.0,
	"footstep": -8.5,
	"land": -4.0,
	"dash": -0.5,
	"dash_pink": -0.5,
	"crystal": -2.0,
	"crystal_return": -6.0,
	"spring": -1.5,
	"crumble_shake": -3.0,
	"crumble_break": -2.0,
	"break_wall": -1.5,
	"secret": -1.5,
	"zip_start": -2.5,
	"zip_impact": -1.5,
	"zip_return": -6.0,
	"berry_touch": -2.0,
	"berry_collect": -1.0,
	"berry_flee": -3.0,
	"death": 0.5,
	"respawn": -1.5,
	"checkpoint": -1.5,
	"victory": -1.0,
	"bird_flap": -5.0,
	"blip_madeline": -4.5,
	"blip_sign": -6.0,
	"ui_start": -2.0,
	"ui_select": -4.0,
	"ui_pause": -3.0,
	"ui_unpause": -3.0,
	"ui_gameboot": -2.5,
	"ui_roll_up": -6.0,
	"ui_roll_down": -6.0,
	"ui_toggle_on": -3.5,
	"ui_toggle_off": -3.5,
	"ui_postcard_flip": -2.5,
	"spotlight_intro_in": -1.5,
	"spotlight_intro_finish": -1.0,
	"spotlight_outro_in": -1.5,
	"spotlight_outro_finish": -1.5,
	"pink_crystal": -1.5,
	"pink_crystal_return": -5.5,
	"switch_last": -1.5,
	"gate_open": -2.0,
	"gate_finish": -1.5,
	"booster_in": -1.5,
	"booster_out": -1.0,
	"dream_enter": -3.5,
	"dream_exit": -3.5
}

func _ready() -> void:
	for i in range(18):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(p)
		_sfx_pool.append(p)

	for key in SFX_FILES.keys():
		var path: String = SFX_FILES[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)

	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_stinger_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"BGM" if AudioServer.get_bus_index(&"BGM") >= 0 else &"Master"
	_bgm_player.volume_db = BGM_SILENT_DB
	add_child(_bgm_player)

	_bgm_streams["title"] = _load_looping_wav("res://assets/audio/bgm_title.wav")
	_bgm_streams["snow"] = _load_looping_wav("res://assets/audio/bgm_snow.wav")
	if _bgm_streams.get("snow") != null:
		_bgm_player.stream = _bgm_streams["snow"]

	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"BGM" if AudioServer.get_bus_index(&"BGM") >= 0 else &"Master"
	_amb_player.volume_db = BGM_SILENT_DB
	add_child(_amb_player)
	var amb_s = _load_looping_wav("res://assets/audio/amb_wind.wav")
	if amb_s != null:
		_amb_player.stream = amb_s

func _load_looping_wav(path: String):
	if not ResourceLoader.exists(path):
		return null
	var stream = load(path)
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		var bytes_per_frame: int = (4 if wav.stereo else 2)
		if wav.format == AudioStreamWAV.FORMAT_8_BITS:
			bytes_per_frame = (2 if wav.stereo else 1)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / bytes_per_frame)
		return wav
	return stream

func _kill_bgm_tween() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = null

func _kill_amb_tween() -> void:
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = null

func _kill_stinger_tween() -> void:
	if _stinger_tween != null and _stinger_tween.is_valid():
		_stinger_tween.kill()
	_stinger_tween = null

func ensure_bgm() -> void:
	fade_bgm_to(_bgm_target_db, 0.8, 0.0)

func play_bgm_track(track_key: String, target_db: float = BGM_NORMAL_DB, duration: float = 1.4, delay: float = 0.0) -> void:
	var stream = _bgm_streams.get(track_key, _bgm_streams.get("snow", null))
	if stream == null or _bgm_player == null:
		return
	_bgm_target_db = target_db
	var effective_db: float = minf(target_db, BGM_UNFOCUSED_DB) if not _window_focused else target_db
	_kill_bgm_tween()
	if muted or not bgm_enabled:
		if _bgm_player.playing:
			_bgm_player.stop()
		_active_bgm_key = track_key
		_bgm_player.stream = stream
		return
	if _bgm_player.playing and _active_bgm_key == track_key:
		# 同曲目仅平滑调节音量，零重头跳切！
		if delay <= 0.0 and duration <= 0.01:
			_bgm_player.volume_db = effective_db
			return
		_bgm_tween = create_tween()
		if delay > 0.0:
			_bgm_tween.tween_interval(delay)
		_bgm_tween.tween_property(_bgm_player, "volume_db", effective_db, maxf(0.05, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	# 不同曲目：先温柔淡出旧曲目再无缝切入新曲目
	_active_bgm_key = track_key
	var was_playing: bool = _bgm_player.playing
	if delay <= 0.0 and duration <= 0.01:
		_bgm_player.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = effective_db
		_bgm_player.play()
		return
	_bgm_tween = create_tween()
	if was_playing:
		_bgm_tween.tween_property(_bgm_player, "volume_db", BGM_SILENT_DB, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if delay > 0.0:
		_bgm_tween.tween_interval(delay)
	_bgm_tween.tween_callback(func():
		if not muted and bgm_enabled and _bgm_player:
			_bgm_player.stop()
			_bgm_player.stream = stream
			_bgm_player.volume_db = BGM_SILENT_DB
			_bgm_player.play()
	)
	_bgm_tween.tween_property(_bgm_player, "volume_db", effective_db, maxf(0.05, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func duck_bgm_briefly(duck_db: float, hold_sec: float, restore_db: float, restore_sec: float = 1.6) -> void:
	_bgm_target_db = restore_db
	if muted or not bgm_enabled or _bgm_player == null or not _bgm_player.playing:
		return
	var eff_duck: float = minf(duck_db, BGM_UNFOCUSED_DB) if not _window_focused else duck_db
	var eff_rest: float = minf(restore_db, BGM_UNFOCUSED_DB) if not _window_focused else restore_db
	_kill_bgm_tween()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", eff_duck, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bgm_tween.tween_interval(hold_sec)
	_bgm_tween.tween_property(_bgm_player, "volume_db", eff_rest, restore_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func fade_bgm_to(target_db: float = BGM_NORMAL_DB, duration: float = 0.9, delay: float = 0.0) -> void:
	play_bgm_track(_active_bgm_key, target_db, duration, delay)

func fade_ambience_to(target_db: float = AMB_TITLE_DB, duration: float = 1.2, delay: float = 0.0) -> void:
	_amb_target_db = target_db
	_kill_amb_tween()
	if muted or not bgm_enabled:
		if _amb_player and _amb_player.playing:
			_amb_player.stop()
		return
	if _amb_player == null or _amb_player.stream == null:
		return
	var effective_db: float = minf(target_db, AMB_UNFOCUSED_DB) if not _window_focused else target_db
	var start_fresh: bool = not _amb_player.playing
	if start_fresh:
		_amb_player.volume_db = BGM_SILENT_DB
	if delay <= 0.0 and duration <= 0.01:
		if start_fresh:
			_amb_player.play()
		_amb_player.volume_db = effective_db
		return
	_amb_tween = create_tween()
	if delay > 0.0:
		_amb_tween.tween_interval(delay)
	if start_fresh:
		_amb_tween.tween_callback(func():
			if not muted and bgm_enabled and _amb_player and _amb_player.stream and not _amb_player.playing:
				_amb_player.volume_db = BGM_SILENT_DB
				_amb_player.play()
		)
	_amb_tween.tween_property(_amb_player, "volume_db", effective_db, maxf(0.05, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func stop_ambience(fade_sec: float = 0.35) -> void:
	_kill_amb_tween()
	if _amb_player == null or not _amb_player.playing:
		return
	if fade_sec <= 0.01:
		_amb_player.stop()
		_amb_player.volume_db = BGM_SILENT_DB
		return
	_amb_tween = create_tween()
	_amb_tween.tween_property(_amb_player, "volume_db", BGM_SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_amb_tween.tween_callback(func():
		if _amb_player:
			_amb_player.stop()
	)

func get_active_bgm_key() -> String:
	return _active_bgm_key

func is_ambience_playing() -> bool:
	return _amb_player != null and _amb_player.playing

func set_window_focused(focused: bool) -> void:
	_window_focused = focused
	if not focused:
		stop_stinger(0.12)
		if _bgm_player and _bgm_player.playing and not muted and bgm_enabled:
			_kill_bgm_tween()
			_bgm_player.volume_db = minf(_bgm_player.volume_db, BGM_UNFOCUSED_DB)
		if _amb_player and _amb_player.playing and not muted and bgm_enabled:
			_kill_amb_tween()
			_amb_player.volume_db = minf(_amb_player.volume_db, AMB_UNFOCUSED_DB)
	else:
		if _bgm_player and _bgm_player.playing and not muted and bgm_enabled:
			fade_bgm_to(_bgm_target_db, 0.35, 0.0)
		if _amb_player and _amb_player.playing and not muted and bgm_enabled:
			fade_ambience_to(_amb_target_db, 0.45, 0.0)

func stop_bgm(fade_sec: float = 0.35) -> void:
	_kill_bgm_tween()
	if _bgm_player == null or not _bgm_player.playing:
		return
	if fade_sec <= 0.01:
		_bgm_player.stop()
		_bgm_player.volume_db = BGM_SILENT_DB
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", BGM_SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bgm_tween.tween_callback(func():
		if _bgm_player:
			_bgm_player.stop()
	)

func play_stinger(key: String, volume_db: float = 0.0) -> void:
	if muted or not _streams.has(key) or _stinger_player == null:
		return
	_kill_stinger_tween()
	_stinger_player.stop()
	_stinger_player.stream = _streams[key]
	_stinger_player.volume_db = float(SFX_GAIN_DB.get(key, 0.0)) + volume_db
	_stinger_player.pitch_scale = 1.0
	_stinger_player.play()

func stop_stinger(fade_sec: float = 0.25) -> void:
	_kill_stinger_tween()
	if _stinger_player == null or not _stinger_player.playing:
		return
	if fade_sec <= 0.01:
		_stinger_player.stop()
		return
	_stinger_tween = create_tween()
	_stinger_tween.tween_property(_stinger_player, "volume_db", BGM_SILENT_DB, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_stinger_tween.tween_callback(func():
		if _stinger_player:
			_stinger_player.stop()
	)

func is_bgm_playing() -> bool:
	return _bgm_player != null and _bgm_player.playing

func is_stinger_playing() -> bool:
	return _stinger_player != null and _stinger_player.playing

func set_muted(m: bool) -> void:
	muted = m
	var master_idx := AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	if muted:
		stop_stinger(0.0)
		stop_ambience(0.0)
	else:
		fade_ambience_to(_amb_target_db, 0.5, 0.0)
	ensure_bgm()

func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
	if not enabled:
		stop_ambience(0.25)
	else:
		fade_ambience_to(_amb_target_db, 0.6, 0.0)
	ensure_bgm()

func play_sfx(key: String, pitch_jitter: float = 0.03, volume_db: float = 0.0) -> void:
	if muted or not _streams.has(key) or _sfx_pool.is_empty():
		return
	var p := _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = _streams[key]
	p.volume_db = float(SFX_GAIN_DB.get(key, 0.0)) + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

func play_dialog_blip(portrait_key: String) -> void:
	if portrait_key.begins_with("madeline"):
		play_sfx("blip_madeline", 0.10, -2.0)
	else:
		play_sfx("blip_sign", 0.08, -2.0)
