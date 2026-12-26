# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name AudioManager
extends Node

# 原生 Godot 4 零延迟多通道 48kHz WAV 音效（基于官方 EXOK Celeste 64 原声解包）+ 第一章单曲 4 阶实时 DSP 动态演进 + 原版级帧锁定 180 BPM 磁带房步进合成器
# 音频曲库跨章节预留契约：
#   - 第一章《遗忘都市》主线专属：bgm_snow（125 BPM 实时 EQ/低通/混响 + 125 BPM 锁拍打击分层）+ bgm_title（主标题 & 1-8B 暮色营地尾奏）+ amb_wind
#   - B 面磁带挑战房专属：原版 Celeste 2018 同款帧锁定 180 BPM D小调步进合成器（每拍与蓝粉砖块零漂移同帧触发！）+ 官方 cassette_enter/exit/get
#   - 严格封存预留给后续章节：Celeste_64_-_Inner_Goth -> 第二章《旧址》暗影/梦境；Celeste_64_-_Cassette_Jam_v1 -> 后续彩蛋/高能章节
var muted: bool = false
var bgm_enabled: bool = true

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _stinger_player: AudioStreamPlayer
var _stinger_tween: Tween = null
var _bgm_streams: Dictionary = {}
var _active_bgm_key: String = "snow"
var _bgm_stage: String = "title"
var _bgm_muffled: bool = false
var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween = null
var _bgm_dsp_tween: Tween = null
var _bgm_target_db: float = -4.0
var _bgm_bus_name: StringName = &"Master"
var _bgm_lpf: AudioEffectLowPassFilter = null
var _bgm_reverb: AudioEffectReverb = null
var _bgm_eq: AudioEffectEQ6 = null
var _bgm_chorus: AudioEffectChorus = null
var _pulse_player: AudioStreamPlayer = null
var _pulse_tween: Tween = null
var _pulse_streams: Dictionary = {}
var _active_pulse_key: String = ""
var _pulse_target_db: float = -54.0
var _cas_pool: Array[AudioStreamPlayer] = []
var _cas_pool_idx: int = 0
var _cas_voices: Dictionary = {}
var _cas_duck_db: float = 0.0
var _cas_duck_tween: Tween = null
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
const AMB_STORM_DB: float = -8.5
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
	"dream_exit": "res://assets/audio/dream_exit.wav",
	"cassette_enter": "res://assets/audio/cassette_enter.wav",
	"cassette_exit": "res://assets/audio/cassette_exit.wav"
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
	"dream_exit": -3.5,
	"cassette_enter": -2.0,
	"cassette_exit": -2.0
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

	_setup_bgm_dsp_bus()

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = _bgm_bus_name
	_bgm_player.volume_db = BGM_SILENT_DB
	add_child(_bgm_player)

	_bgm_streams["title"] = _load_looping_wav("res://assets/audio/bgm_title.wav")
	_bgm_streams["snow"] = _load_looping_wav("res://assets/audio/bgm_snow.wav")
	if _bgm_streams.get("snow") != null:
		_bgm_player.stream = _bgm_streams["snow"]

	# 原版 2018《蔚蓝》磁带房同款 8 通道帧锁定 D 小调复古合成器（与蓝粉节拍砖块 100% 同帧同调零漂移！）
	_init_cassette_synth()

	# 第一章专属 125.0 BPM 纯打击节奏分层（与 bgm_snow 实测 125.0 BPM 精确锁拍，零音高冲突！）
	_pulse_streams["half"] = _synth_ch1_pulse_loop(false)
	_pulse_streams["drive"] = _synth_ch1_pulse_loop(true)
	_pulse_player = AudioStreamPlayer.new()
	_pulse_player.bus = _bgm_bus_name
	_pulse_player.volume_db = BGM_SILENT_DB
	add_child(_pulse_player)

	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = &"Master"
	_amb_player.volume_db = BGM_SILENT_DB
	add_child(_amb_player)
	var amb_s = _load_looping_wav("res://assets/audio/amb_wind.wav")
	if amb_s != null:
		_amb_player.stream = amb_s

func _setup_bgm_dsp_bus() -> void:
	var idx := AudioServer.get_bus_index(&"BGM_DSP")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "BGM_DSP")
		AudioServer.set_bus_send(idx, &"Master")
	while AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.remove_bus_effect(idx, 0)
	_bgm_lpf = AudioEffectLowPassFilter.new()
	_bgm_lpf.cutoff_hz = 20000.0
	_bgm_lpf.resonance = 0.55
	AudioServer.add_bus_effect(idx, _bgm_lpf)
	_bgm_reverb = AudioEffectReverb.new()
	_bgm_reverb.room_size = 0.55
	_bgm_reverb.damping = 0.55
	_bgm_reverb.dry = 1.0
	_bgm_reverb.wet = 0.0
	AudioServer.add_bus_effect(idx, _bgm_reverb)
	_bgm_eq = AudioEffectEQ6.new()
	AudioServer.add_bus_effect(idx, _bgm_eq)
	_bgm_chorus = AudioEffectChorus.new()
	_bgm_chorus.wet = 0.0
	_bgm_chorus.dry = 1.0
	AudioServer.add_bus_effect(idx, _bgm_chorus)
	_bgm_bus_name = &"BGM_DSP"

# 原版 2018《蔚蓝》磁带房 8 小节 (64 步 @ 180 BPM = 10.67s) D 小调步进乐谱：
# 偶数小节 (0/2/4/6) = 蓝拍（清亮晶体脉冲音色），奇数小节 (1/3/5/7) = 粉拍（温暖丝绒合成音色），
# 每小节第 5/6/7 步自带调内渐强倒数节拍 (bop - bop - BOP)，第 0 步底鼓 + 和弦 + 砖块切换绝对同帧落拍！
const CAS_BASS_BARS: Array = [
	[38, -1, 50, -1, 38, -1, 45, 50], # Bar 0 (Blue  Dm9)
	[34, -1, 46, -1, 34, -1, 41, 46], # Bar 1 (Pink  BbMaj7)
	[36, -1, 48, -1, 36, -1, 43, 48], # Bar 2 (Blue  Cadd9)
	[33, -1, 45, -1, 33, -1, 40, 45], # Bar 3 (Pink  Am7)
	[38, -1, 50, -1, 38, -1, 45, 50], # Bar 4 (Blue  Dm9 high)
	[43, -1, 55, -1, 43, -1, 50, 55], # Bar 5 (Pink  Gm7)
	[41, -1, 53, -1, 41, -1, 48, 53], # Bar 6 (Blue  Fmaj7)
	[40, -1, 45, -1, 33, 40, 45, 48]  # Bar 7 (Pink  C/E -> A7)
]
const CAS_LEAD_BARS: Array = [
	[62, 65, 69, 74, 76, -1, 74, 69],
	[70, 69, 65, 62, 74, -1, 70, 69],
	[64, 67, 72, 74, 79, -1, 76, 72],
	[69, 72, 76, 74, 72, -1, 69, 67],
	[74, 77, 81, 79, 76, -1, 74, 72],
	[70, 74, 77, 74, 70, -1, 67, 70],
	[69, 72, 77, 76, 72, -1, 69, 65],
	[67, 69, 72, 76, 79, 76, 74, 72]
]
const CAS_CHORD_BARS: Array = [
	[50, 57, 62, 65], # Dm
	[46, 53, 58, 62], # BbMaj7
	[48, 55, 60, 64], # C
	[45, 52, 57, 60], # Am
	[50, 57, 62, 65], # Dm
	[43, 50, 55, 58], # Gm
	[41, 48, 53, 57], # Fmaj7
	[45, 52, 57, 61]  # A7
]

func _init_cassette_synth() -> void:
	for _i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = _bgm_bus_name
		add_child(p)
		_cas_pool.append(p)
	_cas_voices["lead_blue"] = _synth_bandlimited_voice(440.0, 0.24, "blue_lead") # A4 (midi 69)
	_cas_voices["lead_pink"] = _synth_bandlimited_voice(440.0, 0.26, "pink_lead") # A4 (midi 69)
	_cas_voices["bass"] = _synth_bandlimited_voice(73.416, 0.28, "bass")          # D2 (midi 38)
	_cas_voices["pad"] = _synth_bandlimited_voice(220.0, 0.62, "pad")             # A3 (midi 57)
	_cas_voices["tick"] = _synth_bandlimited_voice(880.0, 0.065, "tick")          # A5 (midi 81)
	_cas_voices["kick"] = _synth_drum_voice("kick")
	_cas_voices["snare"] = _synth_drum_voice("snare")
	_cas_voices["hat"] = _synth_drum_voice("hat")

func _synth_bandlimited_voice(freq: float, dur: float, mode: String) -> AudioStreamWAV:
	var sr := 48000
	var n_frames := roundi(dur * float(sr))
	var pcm := PackedByteArray()
	pcm.resize(n_frames * 4)
	for i in range(n_frames):
		var t := float(i) / float(sr)
		var fl := freq * (0.997 if (mode == "blue_lead" or mode == "pink_lead" or mode == "pad") else 1.0)
		var fr := freq * (1.003 if (mode == "blue_lead" or mode == "pink_lead" or mode == "pad") else 1.0)
		var env := 1.0
		var sl := 0.0
		var sr_v := 0.0
		if mode == "blue_lead":
			# 电光蓝：清亮 25% 占空比有限谐波方波（无混叠、轻柔 3ms 起音 + 悦耳晶体衰减）
			env = minf(1.0, t / 0.004) * exp(-t * 11.5) * maxf(0.0, 1.0 - maxf(0.0, t - dur + 0.015) / 0.015)
			for h in [1, 2, 3, 5, 6]:
				var w_h := (1.0 / float(h)) * (0.85 if h == 2 else 1.0)
				sl += sin(TAU * fl * float(h) * t) * w_h
				sr_v += sin(TAU * fr * float(h) * t) * w_h
			sl *= 0.34; sr_v *= 0.34
		elif mode == "pink_lead":
			# 霓虹粉：温暖复古 50% 脉冲 + 柔滑三角混合（和蓝拍音色形成鲜明听觉呼应！）
			env = minf(1.0, t / 0.006) * exp(-t * 9.5) * maxf(0.0, 1.0 - maxf(0.0, t - dur + 0.015) / 0.015)
			for h in [1, 3, 5]:
				var w_h := (1.0 / float(h * h)) * 1.4 + (0.35 / float(h))
				sl += sin(TAU * fl * float(h) * t) * w_h
				sr_v += sin(TAU * fr * float(h) * t) * w_h
			sl *= 0.36; sr_v *= 0.36
		elif mode == "bass":
			# 厚实温暖三角 + 轻柔 2 次泛音子低音
			env = minf(1.0, t / 0.004) * exp(-t * 8.0) * maxf(0.0, 1.0 - maxf(0.0, t - dur + 0.015) / 0.015)
			var v := sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.24 + sin(TAU * freq * 3.0 * t) * 0.08
			sl = v * 0.44; sr_v = v * 0.44
		elif mode == "pad":
			# 换拍和弦垫音（柔和起音 + 温暖滤波衰减，让每次蓝粉切换伴随饱满和声律动）
			env = minf(1.0, t / 0.016) * exp(-t * 4.4) * maxf(0.0, 1.0 - maxf(0.0, t - dur + 0.025) / 0.025)
			sl = (sin(TAU * fl * t) * 0.65 + sin(TAU * fl * 2.0 * t) * 0.22 + sin(TAU * fl * 3.0 * t) * 0.08) * 0.26
			sr_v = (sin(TAU * fr * t) * 0.65 + sin(TAU * fr * 2.0 * t) * 0.22 + sin(TAU * fr * 3.0 * t) * 0.08) * 0.26
		else: # "tick" — 调内清脆木琴/钟鸣倒数节拍点（1-2-3-SWAP！）
			env = minf(1.0, t / 0.002) * exp(-t * 58.0)
			var v := sin(TAU * freq * t) * 0.68 + sin(TAU * freq * 2.0 * t) * 0.24 + sin(TAU * freq * 3.0 * t) * 0.08
			sl = v * 0.48; sr_v = v * 0.48
		var off := i * 4
		pcm.encode_s16(off, clampi(roundi(sl * env * 32767.0), -32767, 32767))
		pcm.encode_s16(off + 2, clampi(roundi(sr_v * env * 32767.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = sr
	wav.stereo = true
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav

func _synth_drum_voice(kind: String) -> AudioStreamWAV:
	var sr := 48000
	var dur := 0.16 if kind == "kick" else (0.11 if kind == "snare" else 0.042)
	var n_frames := roundi(dur * float(sr))
	var pcm := PackedByteArray()
	pcm.resize(n_frames * 4)
	var seed_s := 5151 if kind == "snare" else 7373
	var hp_prev := 0.0
	for i in range(n_frames):
		var t := float(i) / float(sr)
		var v := 0.0
		if kind == "kick":
			var env := minf(1.0, t / 0.002) * exp(-t * 24.0)
			var ph := TAU * (48.0 * t + 95.0 * (1.0 - exp(-t * 42.0)) / 42.0)
			v = sin(ph) * env * 0.56
		elif kind == "snare":
			seed_s = int((seed_s * 1103515245 + 12345) & 0x7fffffff)
			var wn := (float(seed_s) / 1073741824.0) - 1.0
			var hp := wn - hp_prev * 0.65
			hp_prev = wn
			var n_env := minf(1.0, t / 0.002) * exp(-t * 36.0)
			var b_env := minf(1.0, t / 0.002) * exp(-t * 48.0)
			v = (hp * n_env * 0.24 + sin(TAU * 195.0 * t) * b_env * 0.26)
		else: # "hat"
			seed_s = int((seed_s * 1103515245 + 12345) & 0x7fffffff)
			var wn := (float(seed_s) / 1073741824.0) - 1.0
			var hp := wn - hp_prev * 0.85
			hp_prev = wn
			v = hp * exp(-t * 98.0) * 0.14
		var s16 := clampi(roundi(v * 32767.0), -32767, 32767)
		var off := i * 4
		pcm.encode_s16(off, s16)
		pcm.encode_s16(off + 2, s16)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = sr
	wav.stereo = true
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav

func _play_cas_voice(voice_key: String, pitch: float = 1.0, db: float = -4.0) -> void:
	if muted or not bgm_enabled or _cas_pool.is_empty() or not _cas_voices.has(voice_key):
		return
	var p := _cas_pool[_cas_pool_idx]
	_cas_pool_idx = (_cas_pool_idx + 1) % _cas_pool.size()
	var focus_att: float = -22.0 if not _window_focused else 0.0
	p.stream = _cas_voices[voice_key]
	p.pitch_scale = pitch
	p.volume_db = db + _cas_duck_db + focus_att
	p.play()

func play_cassette_step(total_step: int) -> void:
	# 1:1 帧锁定驱动：每 10 帧 (0.1667s @ 180 BPM) 由 main.gd 与 CassetteBlock 同帧调用！
	if muted or not bgm_enabled or _bgm_stage != "cassette":
		return
	var bar: int = posmod(floori(float(total_step) / 8.0), 8)
	var sub: int = posmod(total_step, 8)
	var is_blue: bool = (bar % 2 == 0)

	# 1. 鼓组（0/4 拍厚实底鼓，2/6 拍清脆军鼓，奇拍细腻高帽）
	if sub == 0:
		_play_cas_voice("kick", 1.0 if is_blue else 0.96, -2.5)
	elif sub == 4:
		_play_cas_voice("kick", 0.94, -5.5)
	if sub == 2 or sub == 6:
		_play_cas_voice("snare", 1.04 if is_blue else 0.96, -5.0)
	if sub == 1 or sub == 3 or sub == 5:
		_play_cas_voice("hat", 1.08 if sub == 5 else 1.0, -9.0)

	# 2. 换拍强拍 (sub == 0)：饱满和弦垫音 + 蓝/粉专属切换钟鸣，听觉与砖块落锁严丝合缝！
	if sub == 0:
		var chord: Array = CAS_CHORD_BARS[bar]
		for ci in range(mini(3, chord.size())):
			var cmidi: int = int(chord[ci])
			_play_cas_voice("pad", pow(2.0, float(cmidi - 57) / 12.0), -11.5)
		var swap_midi: int = 74 if is_blue else 70 # D5 (蓝) / Bb4 (粉) 调内强拍点题音！
		_play_cas_voice("tick", pow(2.0, float(swap_midi - 81) / 12.0), -4.5)

	# 3. 温暖子低音步进
	var b_midi: int = int(CAS_BASS_BARS[bar][sub])
	if b_midi >= 0:
		_play_cas_voice("bass", pow(2.0, float(b_midi - 38) / 12.0), -4.0 if sub == 0 else -6.0)

	# 4. 蓝/粉双音色主旋律琶音（蓝拍晶体脉冲 / 粉拍丝绒合成，听声音即知当前颜色！）
	var l_midi: int = int(CAS_LEAD_BARS[bar][sub])
	if l_midi >= 0:
		var lead_k := "lead_blue" if is_blue else "lead_pink"
		_play_cas_voice(lead_k, pow(2.0, float(l_midi - 69) / 12.0), -5.5 if sub == 0 else -7.5)

	# 5. 换拍前 3 拍调内倒数提示 (sub 5 -> 6 -> 7: bop - bop - BOP -> SWAP!)
	if sub == 5:
		_play_cas_voice("tick", pow(2.0, float(74 - 81) / 12.0), -9.5) # D5 轻拍
	elif sub == 6:
		_play_cas_voice("tick", pow(2.0, float(77 - 81) / 12.0), -6.5) # F5 中拍
	elif sub == 7:
		_play_cas_voice("tick", pow(2.0, float(81 - 81) / 12.0), -3.2) # A5 强起拍 -> 紧接下一拍 SWAP！

func duck_cassette_synth(duck_db: float = -16.0, hold_sec: float = 2.4, restore_sec: float = 0.8) -> void:
	if _cas_duck_tween != null and _cas_duck_tween.is_valid():
		_cas_duck_tween.kill()
	_cas_duck_tween = create_tween()
	_cas_duck_tween.tween_property(self, "_cas_duck_db", duck_db, 0.16).set_trans(Tween.TRANS_SINE)
	_cas_duck_tween.tween_interval(hold_sec)
	_cas_duck_tween.tween_property(self, "_cas_duck_db", 0.0, restore_sec).set_trans(Tween.TRANS_SINE)

func stop_cassette_synth() -> void:
	if _cas_duck_tween != null and _cas_duck_tween.is_valid():
		_cas_duck_tween.kill()
	_cas_duck_tween = null
	_cas_duck_db = 0.0
	for p in _cas_pool:
		if p and p.playing:
			p.stop()

func _synth_ch1_pulse_loop(driving: bool) -> AudioStreamWAV:
	# 合成 48kHz 1.920s (exact 4 beats @ 125.0 BPM = 0.480s/beat) 温和无音高打击脉冲循环：climax(8分轻敲) / storm(16分推进)
	var sr := 48000
	var bar_sec := 1.92
	var beat_sec := 0.48
	var n_frames := roundi(bar_sec * float(sr)) # 92160 frames exact
	var pcm := PackedByteArray()
	pcm.resize(n_frames * 4) # stereo 16-bit
	var seed_s := 1337 if not driving else 4242
	for i in range(n_frames):
		var t := float(i) / float(sr)
		var sample := 0.0
		# 1. 温暖低频脉冲底鼓（climax: 1/3拍；storm: 4拍连推）
		var kick_period := beat_sec if driving else (beat_sec * 2.0)
		var tk := fmod(t, kick_period)
		if tk < 0.14:
			var k_env := exp(-tk * 26.0) * minf(1.0, tk * 400.0)
			var k_phase := TAU * (44.0 * tk + 62.0 * (1.0 - exp(-tk * 38.0)) / 38.0)
			var accent := 1.0 if fmod(t, beat_sec * 2.0) < 0.15 else 0.72
			sample += sin(k_phase) * k_env * (0.28 if driving else 0.22) * accent
		# 2. 细腻机械木击反拍（2/4 拍，呼应十字铁道滑块机械节拍）
		var tr := fmod(t + beat_sec, beat_sec * 2.0)
		if tr < 0.055:
			var r_env := exp(-tr * 68.0) * minf(1.0, tr * 700.0)
			sample += (sin(TAU * 620.0 * tr) * 0.6 + sin(TAU * 1340.0 * tr) * 0.4) * r_env * (0.13 if driving else 0.09)
		# 3. 轻扫高帽雪沙声（climax: 反拍8分；storm: 16分推进律动）
		seed_s = int((seed_s * 1103515245 + 12345) & 0x7fffffff)
		var wn := (float(seed_s) / 1073741824.0) - 1.0
		var hat_step := (beat_sec * 0.25) if driving else (beat_sec * 0.5)
		var th := fmod(t + (0.0 if driving else (beat_sec * 0.5)), hat_step)
		if (driving or fmod(t, beat_sec) >= (beat_sec * 0.48)) and th < 0.032:
			var h_env := exp(-th * 125.0)
			var h_acc := 1.0 if fmod(t, beat_sec * 0.5) >= (beat_sec * 0.24) else 0.55
			sample += wn * h_env * (0.085 if driving else 0.065) * h_acc
		var s16 := clampi(roundi(sample * 32767.0), -32767, 32767)
		var off := i * 4
		pcm.encode_s16(off, s16)
		pcm.encode_s16(off + 2, s16)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = sr
	wav.stereo = true
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n_frames
	wav.data = pcm
	return wav

func _stage_dsp_params(stage: String) -> Dictionary:
	# 第一章《遗忘都市》bgm_snow 随 4 大区域鲜明可闻的 5 阶声场 + 120 BPM 打击分层演进（保留 Inner_Goth / Cassette_Jam 给后续章节！）
	match stage:
		"intro":
			# 1-1 山麓雪道：温暖蒙雪八音盒距离感（低通 780Hz + 宽阔雪谷混响，进钟楼豁然开朗！）
			return {"track": "snow", "db": BGM_NORMAL_DB - 3.2, "cutoff": 780.0, "wet": 0.34, "room": 0.78, "low_eq": -1.0, "hi_eq": -3.0, "chorus": 0.0, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.0}
		"city":
			# 1-2 ~ 1-4 遗忘都市废墟：雪幕揭开，钢琴原声全频通透清亮
			return {"track": "snow", "db": BGM_NORMAL_DB + 0.2, "cutoff": 16000.0, "wet": 0.06, "room": 0.52, "low_eq": 0.5, "hi_eq": 0.5, "chorus": 0.0, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.0}
		"climax":
			# 1-5 ~ 1-6 十字铁道机械枢纽：低高频抬升 + 120 BPM 温和机械节拍层平滑切入！
			return {"track": "snow", "db": BGM_NORMAL_DB + 1.0, "cutoff": 20500.0, "wet": 0.04, "room": 0.45, "low_eq": 3.0, "hi_eq": 3.0, "chorus": 0.0, "pulse": "half", "pulse_db": -12.5, "silence": 0.0}
		"storm":
			# 1-7 ~ 1-8A 暴风雪岭终局：全开能量 + 16 分推进脉冲 + 狂风呼啸！
			return {"track": "snow", "db": BGM_NORMAL_DB + 1.6, "cutoff": 20500.0, "wet": 0.02, "room": 0.40, "low_eq": 4.0, "hi_eq": 4.0, "chorus": 0.0, "pulse": "drive", "pulse_db": -9.0, "silence": 0.0}
		"cassette":
			# 1-6U 地下节拍磁带殿堂：切停外景雪曲，启用原版级 180 BPM D小调帧锁定步进合成器（温暖 7.2kHz 磁带色泽 + 16% 石室混响 + 12% 合唱！）
			return {"track": "cassette_synth", "db": BGM_SILENT_DB, "cutoff": 7200.0, "wet": 0.16, "room": 0.58, "low_eq": 1.5, "hi_eq": 0.5, "chorus": 0.12, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.0}
		"cavern":
			# 备选洞窟声场：深井 560Hz 闷响 + 复古磁带颤音 Chorus + 宽洞窟混响
			return {"track": "snow", "db": BGM_NORMAL_DB - 2.8, "cutoff": 560.0, "wet": 0.44, "room": 0.85, "low_eq": 1.5, "hi_eq": -4.0, "chorus": 0.45, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.0}
		"epilogue":
			# 1-8B 暮色纪念碑营地：0.60s 静默留白 -> 回归温暖标题主题曲
			return {"track": "title", "db": BGM_TITLE_DB + 0.5, "cutoff": 18500.0, "wet": 0.10, "room": 0.60, "low_eq": 0.0, "hi_eq": 0.0, "chorus": 0.0, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.60}
		_:
			return {"track": "title", "db": BGM_TITLE_DB, "cutoff": 18500.0, "wet": 0.04, "room": 0.50, "low_eq": 0.0, "hi_eq": 0.0, "chorus": 0.0, "pulse": "", "pulse_db": BGM_SILENT_DB, "silence": 0.0}

func set_bgm_stage(stage: String, instant: bool = false) -> void:
	_bgm_stage = stage
	var p := _stage_dsp_params(stage)
	var track_key := String(p["track"])
	var db := float(p["db"])
	var silence := float(p["silence"])
	if track_key == "cassette_synth":
		_active_bgm_key = "cassette_synth"
		_sync_pulse_layer("", BGM_SILENT_DB, instant)
		stop_bgm(0.0 if instant else 0.18)
		_apply_bgm_dsp(instant)
		return
	stop_cassette_synth()
	var dur := 0.0 if instant else (1.8 if stage == "epilogue" else 1.1)
	play_bgm_track(track_key, db, dur, 0.0 if instant else silence)
	_sync_pulse_layer(String(p["pulse"]), float(p["pulse_db"]), instant)
	_apply_bgm_dsp(instant)

func _kill_pulse_tween() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null

func _sync_pulse_layer(pulse_key: String, target_db: float, instant: bool = false) -> void:
	if _pulse_player == null:
		return
	_pulse_target_db = target_db
	_kill_pulse_tween()
	if muted or not bgm_enabled or pulse_key == "":
		_active_pulse_key = ""
		if instant or not _pulse_player.playing:
			_pulse_player.stop()
			_pulse_player.volume_db = BGM_SILENT_DB
			return
		_pulse_tween = create_tween()
		_pulse_tween.tween_property(_pulse_player, "volume_db", BGM_SILENT_DB, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_pulse_tween.tween_callback(func():
			if _pulse_player: _pulse_player.stop()
		)
		return
	var eff_db: float = minf(target_db, BGM_UNFOCUSED_DB) if not _window_focused else target_db
	var stream = _pulse_streams.get(pulse_key, null)
	if stream == null:
		return
	if _pulse_player.playing and _active_pulse_key == pulse_key:
		if instant:
			_pulse_player.volume_db = eff_db
		else:
			_pulse_tween = create_tween()
			_pulse_tween.tween_property(_pulse_player, "volume_db", eff_db, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	_active_pulse_key = pulse_key
	var sync_pos: float = fmod(_bgm_player.get_playback_position(), 1.92) if (_bgm_player and _bgm_player.playing) else 0.0
	if instant:
		_pulse_player.stop()
		_pulse_player.stream = stream
		_pulse_player.volume_db = eff_db
		_pulse_player.play(sync_pos)
		return
	_pulse_player.stop()
	_pulse_player.stream = stream
	_pulse_player.volume_db = BGM_SILENT_DB
	_pulse_player.play(sync_pos)
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_pulse_player, "volume_db", eff_db, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func set_bgm_muffled(muffled: bool, instant: bool = false) -> void:
	if _bgm_muffled == muffled and not instant:
		return
	_bgm_muffled = muffled
	_apply_bgm_dsp(instant)

func get_bgm_stage() -> String:
	return _bgm_stage

func get_bgm_lpf_cutoff() -> float:
	return _bgm_lpf.cutoff_hz if _bgm_lpf != null else 20000.0

func _apply_bgm_dsp(instant: bool = false) -> void:
	if _bgm_lpf == null or _bgm_reverb == null or _bgm_eq == null:
		return
	var p := _stage_dsp_params(_bgm_stage)
	var target_cutoff := minf(float(p["cutoff"]), 900.0) if _bgm_muffled else float(p["cutoff"])
	var target_wet := maxf(float(p["wet"]), 0.22) if _bgm_muffled else float(p["wet"])
	var target_room := float(p["room"])
	var target_low := -2.0 if _bgm_muffled else float(p["low_eq"])
	var target_hi := -3.5 if _bgm_muffled else float(p["hi_eq"])
	var target_chorus := float(p["chorus"])
	if _bgm_dsp_tween != null and _bgm_dsp_tween.is_valid():
		_bgm_dsp_tween.kill()
	_bgm_dsp_tween = null
	if instant:
		_bgm_lpf.cutoff_hz = target_cutoff
		_bgm_reverb.wet = target_wet
		_bgm_reverb.room_size = target_room
		_bgm_eq.set_band_gain_db(0, target_low)
		_bgm_eq.set_band_gain_db(1, target_low * 0.7)
		_bgm_eq.set_band_gain_db(4, target_hi)
		_bgm_eq.set_band_gain_db(5, target_hi)
		if _bgm_chorus: _bgm_chorus.wet = target_chorus
		return
	_bgm_dsp_tween = create_tween().set_parallel(true)
	_bgm_dsp_tween.tween_property(_bgm_lpf, "cutoff_hz", target_cutoff, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bgm_dsp_tween.tween_property(_bgm_reverb, "wet", target_wet, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bgm_dsp_tween.tween_property(_bgm_reverb, "room_size", target_room, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _bgm_chorus:
		_bgm_dsp_tween.tween_property(_bgm_chorus, "wet", target_chorus, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bgm_dsp_tween.tween_method(func(v: float):
		if _bgm_eq:
			_bgm_eq.set_band_gain_db(0, v)
			_bgm_eq.set_band_gain_db(1, v * 0.7)
	, _bgm_eq.get_band_gain_db(0), target_low, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bgm_dsp_tween.tween_method(func(v: float):
		if _bgm_eq:
			_bgm_eq.set_band_gain_db(4, v)
			_bgm_eq.set_band_gain_db(5, v)
	, _bgm_eq.get_band_gain_db(4), target_hi, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _load_looping_wav(path: String, loop_begin_sec: float = 0.0, loop_end_sec: float = -1.0):
	if not ResourceLoader.exists(path):
		return null
	var stream = load(path)
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream.duplicate()
		# 使用 get_length() * mix_rate 而非 data.size()/4，完美兼容 Godot 4.8 QOA 压缩采样（解锁完整 2:47 主曲！）
		var total_frames: int = roundi(wav.get_length() * float(wav.mix_rate))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = clampi(roundi(loop_begin_sec * float(wav.mix_rate)), 0, maxi(0, total_frames - 1))
		wav.loop_end = clampi(roundi(loop_end_sec * float(wav.mix_rate)), wav.loop_begin + 1, total_frames) if loop_end_sec > 0.0 else total_frames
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
	if track_key == "cassette_synth":
		_active_bgm_key = "cassette_synth"
		stop_bgm(minf(0.20, duration))
		return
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
		stop_cassette_synth()
		if _bgm_player and _bgm_player.playing and not muted and bgm_enabled:
			_kill_bgm_tween()
			_bgm_player.volume_db = minf(_bgm_player.volume_db, BGM_UNFOCUSED_DB)
		if _pulse_player and _pulse_player.playing and not muted and bgm_enabled:
			_kill_pulse_tween()
			_pulse_player.volume_db = minf(_pulse_player.volume_db, BGM_UNFOCUSED_DB)
		if _amb_player and _amb_player.playing and not muted and bgm_enabled:
			_kill_amb_tween()
			_amb_player.volume_db = minf(_amb_player.volume_db, AMB_UNFOCUSED_DB)
	else:
		if _bgm_player and _bgm_player.playing and not muted and bgm_enabled:
			fade_bgm_to(_bgm_target_db, 0.35, 0.0)
		if _pulse_player and _pulse_player.playing and not muted and bgm_enabled and _active_pulse_key != "":
			_sync_pulse_layer(_active_pulse_key, _pulse_target_db, false)
		if _amb_player and _amb_player.playing and not muted and bgm_enabled:
			fade_ambience_to(_amb_target_db, 0.45, 0.0)

func stop_bgm(fade_sec: float = 0.35) -> void:
	_kill_bgm_tween()
	_sync_pulse_layer("", BGM_SILENT_DB, fade_sec <= 0.01)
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
		stop_cassette_synth()
		_sync_pulse_layer("", BGM_SILENT_DB, true)
	else:
		fade_ambience_to(_amb_target_db, 0.5, 0.0)
		var p := _stage_dsp_params(_bgm_stage)
		_sync_pulse_layer(String(p["pulse"]), float(p["pulse_db"]), false)
	ensure_bgm()

func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
	if not enabled:
		stop_ambience(0.25)
		stop_cassette_synth()
		_sync_pulse_layer("", BGM_SILENT_DB, false)
	else:
		fade_ambience_to(_amb_target_db, 0.6, 0.0)
		var p := _stage_dsp_params(_bgm_stage)
		_sync_pulse_layer(String(p["pulse"]), float(p["pulse_db"]), false)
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
