# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name AudioManager
extends Node

# 原生 Godot 4 零延迟多通道 48kHz WAV 音效（基于官方许可的 EXOK Celeste 64 Content/Audio 原声解包）+ 官方雪山配乐循环
var muted: bool = false
var bgm_enabled: bool = true

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _bgm_player: AudioStreamPlayer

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

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"BGM" if AudioServer.get_bus_index(&"BGM") >= 0 else &"Master"
	_bgm_player.volume_db = -4.0
	add_child(_bgm_player)

	var bgm_path := "res://assets/audio/bgm_snow.wav"
	if ResourceLoader.exists(bgm_path):
		var stream = load(bgm_path)
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream.duplicate()
			var bytes_per_frame: int = (4 if wav.stereo else 2)
			if wav.format == AudioStreamWAV.FORMAT_8_BITS:
				bytes_per_frame = (2 if wav.stereo else 1)
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / bytes_per_frame)
			_bgm_player.stream = wav
		else:
			_bgm_player.stream = stream

func ensure_bgm() -> void:
	if muted or not bgm_enabled:
		if _bgm_player and _bgm_player.playing:
			_bgm_player.stop()
		return
	if _bgm_player and _bgm_player.stream and not _bgm_player.playing:
		_bgm_player.play()

func set_muted(m: bool) -> void:
	muted = m
	var master_idx := AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	ensure_bgm()

func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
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
