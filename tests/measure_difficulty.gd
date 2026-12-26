# SPDX-License-Identifier: LicenseRef-MITNC-1.1
extends SceneTree

# 1:1 Godot 4.8 Port of official aigamedev-ai/platformer-levels `measure-difficulty.mjs` (--model full)
# Implements exact Mulberry32 + Box-Muller + AR(1) rho=0.5 + Busy Hands (loadGap=0.20, loadGain=0.50,
# switchGain=1.25) + Reaction Delay + Improving Reached Player S(n) = end + (start-end)*exp(-n/R),
# plus --check (2x repeatability), --playthrough (main-only skipping optional rooms), --verify-elements
# (temporary element removal MUST fail), --runs N, --seeds 1,2, and table.txt + report.html output!

const C = preload("res://scripts/constants.gd")
const GE = preload("res://scripts/entities.gd")

const FPS: int = 60
const FIXED_DT: float = 1.0 / 60.0
const SIGMAS: Array[float] = [0.10, 0.05, 0.02]
const REACT_MEANS: Array[float] = [0.30, 0.22, 0.18]
const REACT_SPREAD: float = 0.25
const REACT_MIN: float = 0.10
const LOAD_GAP: float = 0.20
const LOAD_GAIN: float = 0.50
const SWITCH_GAIN: float = 1.25
const RHO: float = 0.50
const SKILL_START: float = 0.10
const SKILL_END: float = 0.05
const SKILL_ROOMS: float = 12.0
const TIMEOUT_FRAMES: int = 24 * FPS

var _game = null
var _ran: bool = false

# Mulberry32 exact 32-bit PRNG (matching measure-difficulty.mjs)
class Mulberry32 extends RefCounted:
	var s: int = 1
	func _init(seed_val: int) -> void:
		s = seed_val & 0xFFFFFFFF
	func next_f() -> float:
		s = (s + 0x6D2B79F5) & 0xFFFFFFFF
		var t: int = s
		t = _imul32(t ^ ((t >> 15) & 0xFFFFFFFF), (t | 1) & 0xFFFFFFFF)
		t = (t ^ ((t + _imul32(t ^ ((t >> 7) & 0xFFFFFFFF), (t | 61) & 0xFFFFFFFF)) & 0xFFFFFFFF)) & 0xFFFFFFFF
		var u: int = (t ^ ((t >> 14) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float(u) / 4294967296.0
	func next_gauss() -> float:
		var u1 := maxf(1e-12, next_f())
		var u2 := next_f()
		return sqrt(-2.0 * log(u1)) * cos(TAU * u2)
	static func _imul32(a: int, b: int) -> int:
		var ah := (a >> 16) & 0xFFFF
		var al := a & 0xFFFF
		var bh := (b >> 16) & 0xFFFF
		var bl := b & 0xFFFF
		return ((al * bl) + (((ah * bl + al * bh) & 0xFFFF) << 16)) & 0xFFFFFFFF

func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_game = scene.instantiate()
	root.add_child(_game)

func _parse_args() -> Dictionary:
	var cfg := {
		"mode": "all", # "check" | "playthrough" | "verify_elements" | "full" | "all" | "trace"
		"runs": 50,
		"seeds": [1],
		"model": "full",
		"rooms_filter": [],
		"trace_room": "",
		"trace_sigma": 0.0,
		"routes_path": "res://tests/routes.json",
		"out_dir": "C:/Users/Administrator/.gemini/antigravity/brain/5641516d-f262-43dd-8977-002d6281734f/scratch/difficulty_report"
	}
	var argv := OS.get_cmdline_user_args()
	var i := 0
	while i < argv.size():
		var k := String(argv[i])
		if k == "--check": cfg["mode"] = "check"
		elif k == "--playthrough": cfg["mode"] = "playthrough"
		elif k == "--verify-elements": cfg["mode"] = "verify_elements"
		elif k == "--full": cfg["mode"] = "full"
		elif k == "--all": cfg["mode"] = "all"
		elif k == "--runs" and i + 1 < argv.size(): i += 1; cfg["runs"] = int(argv[i])
		elif k == "--seed" and i + 1 < argv.size(): i += 1; cfg["seeds"] = [int(argv[i])]
		elif k == "--seeds" and i + 1 < argv.size():
			i += 1
			var s_arr: Array[int] = []
			for tok in String(argv[i]).split(",", false):
				s_arr.append(int(tok.strip_edges()))
			if not s_arr.is_empty(): cfg["seeds"] = s_arr
		elif k == "--model" and i + 1 < argv.size(): i += 1; cfg["model"] = String(argv[i])
		elif k == "--rooms" and i + 1 < argv.size():
			i += 1
			var r_arr: Array[String] = []
			for tok in String(argv[i]).split(",", false):
				r_arr.append(tok.strip_edges())
			cfg["rooms_filter"] = r_arr
		elif k == "--trace" and i + 1 < argv.size(): i += 1; cfg["mode"] = "trace"; cfg["trace_room"] = String(argv[i])
		elif k == "--sigma" and i + 1 < argv.size(): i += 1; cfg["trace_sigma"] = float(argv[i])
		elif k == "--out" and i + 1 < argv.size(): i += 1; cfg["out_dir"] = String(argv[i])
		i += 1
	return cfg

func _load_routes(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Routes file not found: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		push_error("Invalid routes JSON: " + path)
		return {}
	return parsed

func _compile_route(steps_raw: Array) -> Array:
	var out: Array = []
	var started := false
	for i in range(steps_raw.size()):
		var s: Dictionary = steps_raw[i]
		var key_name := ""
		var is_down := false
		if s.has("press"):
			key_name = String(s["press"]); is_down = true
		elif s.has("release"):
			key_name = String(s["release"]); is_down = false
		var when_val = s.get("when", null)
		var after_f := int(round(float(s.get("after", 0.0)) * float(FPS))) if s.has("after") else 0
		if when_val != null or s.has("after"):
			started = true
		var is_react := bool(s.get("react", false))
		var is_exact := (not started) or (key_name == "")
		var last_jump := -1
		for j in range(out.size() - 1, -1, -1):
			if String(out[j]["key"]) == "jump" and bool(out[j]["down"]):
				last_jump = j; break
		out.append({
			"key": key_name,
			"down": is_down,
			"when": when_val,
			"after": after_f,
			"react": is_react,
			"exact": is_exact,
			"last_jump": last_jump,
			"dir": "L" if key_name == "left" else ("R" if key_name == "right" else ""),
			"raw": s
		})
	return out

func _cond_met(when_val, st: Dictionary, f: int, last_jump_frame: int, last_air_frame: int, prev_anchor: int) -> bool:
	if when_val == null:
		return true
	if when_val is String:
		if when_val == "apex":
			return float(st["vy"]) >= 0.0 and f >= last_jump_frame + 3
		elif when_val == "land":
			return bool(st["onGround"]) and f >= last_jump_frame + 5 and last_air_frame >= maxi(prev_anchor, last_jump_frame)
		elif when_val == "falling":
			return float(st["vy"]) > 0.0 and not bool(st["onGround"])
		return false
	if when_val is Dictionary:
		for k in when_val.keys():
			var ks := String(k)
			var val := float(when_val[k])
			if ks == "x>=": return float(st["x"]) >= val
			elif ks == "x<=": return float(st["x"]) <= val
			elif ks == "y>=": return float(st["y"]) >= val
			elif ks == "y<=": return float(st["y"]) <= val
			elif ks == "vx>=": return float(st["vx"]) >= val
			elif ks == "vx<=": return float(st["vx"]) <= val
			elif ks == "vy>=": return float(st["vy"]) >= val
			elif ks == "vy<=": return float(st["vy"]) <= val
	return false

func _react_mean_for_sigma(sigma: float) -> float:
	if sigma <= SIGMAS[2]: return REACT_MEANS[2]
	if sigma >= SIGMAS[0]: return REACT_MEANS[0]
	if sigma <= SIGMAS[1]:
		var t := (sigma - SIGMAS[2]) / (SIGMAS[1] - SIGMAS[2])
		return lerpf(REACT_MEANS[2], REACT_MEANS[1], t)
	var t2 := (sigma - SIGMAS[1]) / (SIGMAS[0] - SIGMAS[1])
	return lerpf(REACT_MEANS[1], REACT_MEANS[0], t2)

func _build_noise(route: Array, seed_att: int, sigma: float, model: String) -> Dictionary:
	var n := route.size()
	var z1: Array[float] = []
	var z2: Array[float] = []
	var rng1 := Mulberry32.new(seed_att)
	var rng2 := Mulberry32.new(seed_att ^ 0x2c1b3c6d)
	for _i in range(n):
		z1.append(rng1.next_gauss())
		z2.append(rng2.next_gauss())
	var e_arr: Array[float] = []
	var prev_e := 0.0
	var has_prev := false
	var corr_scale := sqrt(1.0 - RHO * RHO)
	for i in range(n):
		if bool(route[i]["exact"]):
			e_arr.append(0.0)
		elif model == "simple" or not has_prev:
			e_arr.append(z1[i])
			prev_e = z1[i]
			has_prev = true
		else:
			var cur_e := RHO * prev_e + corr_scale * z1[i]
			e_arr.append(cur_e)
			prev_e = cur_e
	var late_arr: Array[int] = []
	var r_mean := _react_mean_for_sigma(sigma)
	for i in range(n):
		if sigma > 0.0 and model == "full" and bool(route[i]["react"]):
			var delay_s := maxf(REACT_MIN, r_mean * (1.0 + REACT_SPREAD * z2[i]))
			late_arr.append(roundi(delay_s * float(FPS)))
		else:
			late_arr.append(0)
	return {"e": e_arr, "late": late_arr, "sigma": sigma, "model": model}

func _offset_frames(k: int, anchor_f: int, anchor_t: Array[int], route: Array, noise: Dictionary) -> int:
	var sigma: float = float(noise["sigma"])
	if sigma <= 0.0 or bool(route[k]["exact"]):
		return 0
	var mult := 1.0
	if String(noise["model"]) == "full":
		var prev_k := -1
		for j in range(k - 1, -1, -1):
			if String(route[j]["key"]) != "" and anchor_t[j] >= 0:
				prev_k = j; break
		if prev_k >= 0:
			var gap_s := float(anchor_f - anchor_t[prev_k]) / float(FPS)
			if gap_s < LOAD_GAP:
				mult *= 1.0 + LOAD_GAIN * maxf(0.0, (LOAD_GAP - gap_s) / LOAD_GAP)
		if bool(route[k]["down"]):
			var switched := false
			var cur_dir := String(route[k]["dir"])
			if cur_dir != "":
				for j in range(k - 1, -1, -1):
					if bool(route[j]["down"]) and String(route[j]["dir"]) != "":
						if String(route[j]["dir"]) != cur_dir:
							switched = true
						break
			if not switched:
				for j in range(k - 1, -1, -1):
					if String(route[j]["key"]) != "" and anchor_t[j] >= 0:
						var dt_s := float(anchor_f - anchor_t[j]) / float(FPS)
						if dt_s > LOAD_GAP:
							break
						if (not bool(route[j]["down"])) and String(route[j]["key"]) != String(route[k]["key"]):
							switched = true
							break
			if switched:
				mult *= SWITCH_GAIN
	return roundi(float(noise["e"][k]) * sigma * mult * float(FPS))

func _sim_once(room_id: String, route: Array, noise: Dictionary, known_fire: Dictionary, remove_types: Array = [], trace: bool = false, goto_reset: bool = true) -> Dictionary:
	var g = _game
	if goto_reset:
		g.level_hook_goto(room_id, true)
		if not remove_types.is_empty():
			for ei in range(g.entities.size() - 1, -1, -1):
				var ent = g.entities[ei]
				var ek := String(ent.get("kind"))
				if remove_types.has(ek):
					if ent is GE.SolidEntity:
						ent.collidable = false
						if g.world and g.world.solids.has(ent):
							g.world.solids.erase(ent)
					g.entities.remove_at(ei)
		for _s in range(3):
			g.test_keys_override = []
			g.step_fixed(FIXED_DT)

	var saved_deaths: int = g.run_deaths
	var start_rid: String = g.current_room_id
	var n := route.size()
	var anchor_t: Array[int] = []
	var fire_t: Array[int] = []
	var fired: Array[bool] = []
	anchor_t.resize(n); anchor_t.fill(-1)
	fire_t.resize(n); fire_t.fill(-1)
	fired.resize(n); fired.fill(false)
	for kk in known_fire.keys():
		fire_t[int(kk)] = int(known_fire[kk])

	var held: Dictionary = {}
	var next_anchor := 0
	var last_air := -1
	var stuck_frames := 0
	var last_pos := Vector2(-9999.0, -9999.0)
	var last_fired_step := -1
	var cond_t: Array[int] = []
	cond_t.resize(n); cond_t.fill(-1)
	var cached_off: Array[int] = []
	var has_off: Array[bool] = []
	cached_off.resize(n); cached_off.fill(0)
	has_off.resize(n); has_off.fill(false)

	for f in range(TIMEOUT_FRAMES):
		var st: Dictionary = g.level_hook_state(saved_deaths, start_rid)
		if not bool(st["onGround"]):
			last_air = f

		# 1:1 match with official measure-difficulty.mjs lines 324-340 (only replay when ev.when != null!)
		while next_anchor < n:
			var step: Dictionary = route[next_anchor]
			var prev_a := anchor_t[next_anchor - 1] if next_anchor > 0 else 0
			if step["when"] != null:
				if f < prev_a:
					break
				if cond_t[next_anchor] < 0:
					var lj: int = int(step["last_jump"])
					var lj_f: int = fire_t[lj] if (lj >= 0 and fired[lj]) else -1
					if lj >= 0 and not fired[lj]:
						break
					if _cond_met(step["when"], st, f, lj_f, last_air, prev_a):
						cond_t[next_anchor] = f
					else:
						break
				if f < cond_t[next_anchor] + int(step["after"]):
					break
			elif f < prev_a + int(step["after"]):
				break

			var a_f := f + int(noise["late"][next_anchor])
			anchor_t[next_anchor] = a_f
			if not has_off[next_anchor]:
				cached_off[next_anchor] = _offset_frames(next_anchor, a_f, anchor_t, route, noise)
				has_off[next_anchor] = true
			var off := cached_off[next_anchor]
			if off < 0 and (not known_fire.has(next_anchor)) and (not fired[next_anchor]) and step["when"] != null:
				var at_f := maxi(prev_a, a_f + off)
				if at_f < f:
					return {"needs": next_anchor, "at": at_f}
				known_fire[next_anchor] = at_f
			next_anchor += 1

		# 1:1 match with official measure-difficulty.mjs lines 341-361 (fire due key events)
		for k in range(n):
			if fired[k]:
				continue
			var step_k: Dictionary = route[k]
			var due := false
			if known_fire.has(k):
				due = (f >= int(known_fire[k]))
			elif step_k["when"] == null:
				var prev_k := anchor_t[k - 1] if k > 0 else 0
				if prev_k >= 0:
					var m_k := prev_k + int(step_k["after"]) + int(noise["late"][k])
					if not has_off[k]:
						cached_off[k] = _offset_frames(k, m_k, anchor_t, route, noise)
						has_off[k] = true
					var ok_f := cached_off[k]
					if ok_f < 0:
						due = (f >= maxi(prev_k, m_k + ok_f))
					else:
						due = (anchor_t[k] >= 0 and f >= anchor_t[k] + ok_f)
			else:
				if anchor_t[k] >= 0:
					if not has_off[k]:
						cached_off[k] = _offset_frames(k, anchor_t[k], anchor_t, route, noise)
						has_off[k] = true
					due = (f >= anchor_t[k] + cached_off[k])
			if not due:
				continue
			var kn := String(step_k["key"])
			if kn != "":
				var blocked := false
				for pj in range(k):
					if String(route[pj]["key"]) == kn and ((not fired[pj]) or fire_t[pj] >= f):
						blocked = true; break
				if blocked:
					continue
				if bool(step_k["down"]):
					held[kn] = true
				else:
					held.erase(kn)
			fired[k] = true
			fire_t[k] = f
			last_fired_step = maxi(last_fired_step, k)
			if trace:
				print("  f=%3d (%.2fs) | STEP %d: %s %s | pos=(%.1f,%.1f) v=(%.0f,%.0f) gnd=%s" % [
					f, float(f) / float(FPS), k + 1, "PRESS" if bool(step_k["down"]) else ("REL" if kn != "" else "WAIT"), kn,
					float(st["x"]), float(st["y"]), float(st["vx"]), float(st["vy"]), bool(st["onGround"])])

		var keys_arr: Array = []
		for hk in held.keys():
			keys_arr.append(hk)
		g.test_keys_override = keys_arr
		g.step_fixed(FIXED_DT)

		var st2: Dictionary = g.level_hook_state(saved_deaths, start_rid)
		if trace and f % 15 == 0:
			print("  f=%3d (%.2fs) | pos=(%.1f,%.1f) v=(%.0f,%.0f) gnd=%s state=%s" % [
				f, float(f) / float(FPS), float(st2["x"]), float(st2["y"]), float(st2["vx"]), float(st2["vy"]), bool(st2["onGround"]), g.player.state])
		if bool(st2["dead"]):
			return {"ok": false, "reason": "died", "frames": f, "step": last_fired_step, "x": float(st2["x"]), "y": float(st2["y"])}
		if bool(st2["done"]):
			return {"ok": true, "reason": "done", "frames": f, "step": last_fired_step, "x": float(st2["x"]), "y": float(st2["y"]), "berry": bool(st2.get("holding_collectible", false))}

		if next_anchor >= n:
			var cur_pos := Vector2(float(st2["x"]), float(st2["y"]))
			if cur_pos.distance_to(last_pos) < 2.0:
				stuck_frames += 1
				if stuck_frames >= 45:
					return {"ok": false, "reason": "stuck", "frames": f, "step": last_fired_step, "x": cur_pos.x, "y": cur_pos.y}
			else:
				stuck_frames = 0
				last_pos = cur_pos

	var st_end: Dictionary = g.level_hook_state(saved_deaths, start_rid)
	return {"ok": false, "reason": "timeout", "frames": TIMEOUT_FRAMES, "step": last_fired_step, "x": float(st_end["x"]), "y": float(st_end["y"])}

func _run_attempt(room_id: String, route: Array, seed_att: int, sigma: float, model: String, remove_types: Array = [], trace: bool = false) -> Dictionary:
	var noise := _build_noise(route, seed_att, sigma, model)
	var known := {}
	for _iter in range(route.size() + 2):
		var res := _sim_once(room_id, route, noise, known, remove_types, trace, true)
		if res.has("needs"):
			known[int(res["needs"])] = int(res["at"])
			continue
		return res
	return {"ok": false, "reason": "replay_loop", "frames": 0, "step": -1}

func _target_band(rm: Dictionary, first_area: int) -> Array[float]:
	var k := String(rm["kind"])
	var b := String(rm["beat"])
	if k == "rest": return [1.0, 1.0]
	if k == "optional" or b == "optional": return [-1.0, -1.0]
	if int(rm["area"]) == first_area: return [0.90, 1.0]
	if b == "introduce" or b == "rest": return [0.90, 1.0]
	if b == "develop" or b == "twist": return [0.60, 0.90]
	if b == "test" or b == "conclude": return [0.40, 0.70]
	return [0.60, 0.90]

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var g = _game
	g.audio.set_muted(true)
	var cfg := _parse_args()
	var routes_doc := _load_routes(String(cfg["routes_path"]))
	if routes_doc.is_empty():
		quit(2); return true

	var rooms_meta: Array = g.level_hook_rooms()
	var routes_raw: Dictionary = routes_doc.get("rooms", {})
	var compiled: Dictionary = {}
	for rm in rooms_meta:
		var rid := String(rm["id"])
		if routes_raw.has(rid):
			compiled[rid] = _compile_route(routes_raw[rid])

	if String(cfg["mode"]) == "trace":
		var tr_id := String(cfg["trace_room"])
		var ts := float(cfg["trace_sigma"])
		print("=== TRACE %s (sigma=%.2f) ===" % [tr_id, ts])
		var res := _run_attempt(tr_id, compiled[tr_id], int(cfg["seeds"][0]), ts, String(cfg["model"]), [], true)
		print("RESULT: " + str(res))
		quit(0 if bool(res["ok"]) else 1)
		return true

	var all_ok := true
	var rooms_filter: Array = cfg["rooms_filter"]

	# 1. --check (2x repeatability on every room)
	if ["check", "all"].has(String(cfg["mode"])):
		print("=== 1. CLEAN ROUTE CHECK (--check, 2x repeatability) ===")
		var fail_cnt := 0
		var checked_cnt := 0
		for rm in rooms_meta:
			var rid := String(rm["id"])
			if not rooms_filter.is_empty() and not rooms_filter.has(rid):
				continue
			checked_cnt += 1
			if not compiled.has(rid):
				print("  MISSING ROUTE: %s" % rid); fail_cnt += 1; continue
			var r1 := _run_attempt(rid, compiled[rid], 1, 0.0, "full")
			var r2 := _run_attempt(rid, compiled[rid], 1, 0.0, "full")
			var same: bool = (bool(r1["ok"]) == bool(r2["ok"]) and int(r1["frames"]) == int(r2["frames"]))
			var sec := float(r1["frames"]) / float(FPS)
			var status := "PASS" if (bool(r1["ok"]) and same) else "FAIL"
			if status == "FAIL":
				fail_cnt += 1; all_ok = false
			var opt_tag := (" [berry=%s]" % str(bool(r1.get("berry", false)))) if String(rm["kind"]) == "optional" else ""
			print("  %-8s | %-9s | %-9s | %5.2fs | repeat=%-5s | %s%s %s" % [
				rid, String(rm["kind"]), String(rm["beat"]), sec, str(same), status, opt_tag,
				"" if bool(r1["ok"]) else ("(%s @ step %d pos=(%.0f,%.0f))" % [String(r1["reason"]), int(r1["step"]) + 1, float(r1["x"]), float(r1["y"])])])
		print("CHECK SUMMARY: %d/%d passed" % [checked_cnt - fail_cnt, checked_cnt])
		if String(cfg["mode"]) == "check":
			quit(0 if fail_cnt == 0 else 1); return true

	# 2. --playthrough (Room 1 -> Victory strictly through real exits, skipping optional rooms!)
	if ["playthrough", "all"].has(String(cfg["mode"])):
		print("\n=== 2. FULL CHAPTER PLAYTHROUGH (--playthrough, main-only via real exits) ===")
		g.level_hook_goto("1-1R", true)
		for _s in range(3):
			g.test_keys_override = []; g.step_fixed(FIXED_DT)
		var visited_seq: Array[String] = []
		var pt_ok := true
		var guard := 0
		while guard < 40 and g.mode != "victory":
			guard += 1
			var cur_id: String = g.current_room_id
			visited_seq.append(cur_id)
			if not compiled.has(cur_id):
				print("  PLAYTHROUGH FAIL: no route for %s" % cur_id); pt_ok = false; break
			var noise0 := _build_noise(compiled[cur_id], 1, 0.0, "full")
			var res := _sim_once(cur_id, compiled[cur_id], noise0, {}, [], false, false)
			if not bool(res["ok"]):
				print("  PLAYTHROUGH FAIL in %s: %s @ step %d (%.0f,%.0f)" % [cur_id, String(res["reason"]), int(res["step"]) + 1, float(res["x"]), float(res["y"])])
				pt_ok = false; break
			# Finish AngledWipe transition naturally into next room!
			var wf := 0
			while g.transition_state != "none" and wf < 60:
				g.test_keys_override = []; g.step_fixed(FIXED_DT); wf += 1
			if g.mode == "victory" or g.cutscene_active:
				# Finish victory spotlight outro if monument triggered!
				var vf := 0
				while g.mode != "victory" and vf < 120:
					g.test_keys_override = []; g.step_fixed(FIXED_DT); vf += 1
				break
		var missed_main: Array[String] = []
		var skipped_opt: Array[String] = []
		var total_opt := 0
		for rm in rooms_meta:
			var rid := String(rm["id"])
			if String(rm["kind"]) == "optional":
				total_opt += 1
				if not visited_seq.has(rid): skipped_opt.append(rid)
			else:
				if not visited_seq.has(rid): missed_main.append(rid)
		var pt_pass: bool = pt_ok and g.mode == "victory" and missed_main.is_empty() and skipped_opt.size() == total_opt
		if not pt_pass: all_ok = false
		print("  Visited (%d rooms): %s" % [visited_seq.size(), " -> ".join(visited_seq)])
		print("  Missed main: %s | Skipped optional (%d/%d): %s | Finished: %s | Verdict: %s" % [
			str(missed_main), skipped_opt.size(), total_opt, str(skipped_opt), str(g.mode == "victory"), "PASS" if pt_pass else "FAIL"])
		if String(cfg["mode"]) == "playthrough":
			quit(0 if pt_pass else 1); return true

	# 3. --verify-elements (Element-Removal Necessity Proof per checking.md Step 4!)
	if ["verify_elements", "all"].has(String(cfg["mode"])):
		print("\n=== 3. ELEMENT-REMOVAL NECESSITY PROOF (--verify-elements) ===")
		var elem_checks := [
			{"room": "1-2A", "remove": ["spring"], "label": "Spring (1-2A Clocktower foyer)"},
			{"room": "1-2B", "remove": ["spring"], "label": "Spring (1-2B Belfry shaft)"},
			{"room": "1-3A", "remove": ["falling"], "label": "FallingBlock (1-3A Plug+Bridge)"},
			{"room": "1-3B", "remove": ["falling"], "label": "FallingBlock (1-3B Viaduct)"},
			{"room": "1-4A", "remove": ["crumble"], "label": "CrumbleWall (1-4A Cliff intro)"},
			{"room": "1-4B", "remove": ["crystal"], "label": "DashCrystal (1-4B Broken bridge)"},
			{"room": "1-4B", "remove": ["crumble"], "label": "CrumbleWall (1-4B 4-lock span)"},
			{"room": "1-5A", "remove": ["zip"], "label": "ZipMover (1-5A Crossing hub)"},
			{"room": "1-6",  "remove": ["crystal"], "label": "DashCrystal (1-6 Act 2)"},
			{"room": "1-6",  "remove": ["zip"], "label": "ZipMover (1-6 Dispatch hub)"},
			{"room": "1-6U", "remove": ["cassette_block"], "label": "CassetteBlock (1-6U Rhythm hall)"},
			{"room": "1-6U", "remove": ["spring"], "label": "Spring (1-6U Act 3 rhythm launch)"},
			{"room": "1-7",  "remove": ["crystal"], "label": "DashCrystal (1-7 Blizzard chasm)"},
			{"room": "1-8A", "remove": ["crystal"], "label": "DashCrystal x2 (1-8A Finale)"}
		]
		var elem_fail := 0
		for ec in elem_checks:
			var rid := String(ec["room"])
			var res := _run_attempt(rid, compiled[rid], 1, 0.0, "full", ec["remove"])
			var proved: bool = not bool(res["ok"])
			if not proved:
				elem_fail += 1; all_ok = false
			print("  %-6s | remove %-10s | %-30s | without=%-8s | %s" % [
				rid, str(ec["remove"]), String(ec["label"]), String(res["reason"]), "PROVED NECESSARY" if proved else "FAIL (BYPASSABLE!)"])
		if String(cfg["mode"]) == "verify_elements":
			quit(0 if elem_fail == 0 else 1); return true

	# 4. --model full Monte Carlo Difficulty Curve Measurement
	if ["full", "all"].has(String(cfg["mode"])):
		var runs_n: int = int(cfg["runs"])
		var seeds_list: Array = cfg["seeds"]
		var model_s: String = String(cfg["model"])
		var first_area: int = int(rooms_meta[0]["area"]) if not rooms_meta.is_empty() else 1
		for seed_base_v in seeds_list:
			var seed_base: int = int(seed_base_v)
			print("\n=== 4. SIMULATED-PLAYER DIFFICULTY CURVE (--model %s --runs %d --seed %d) ===" % [model_s, runs_n, seed_base])
			var hdr := "%-8s | A | %-8s | %-9s | New(.10) | Avg(.05) | Skl(.02) | Reached       | Target    | Verdict" % ["Room", "Kind", "Beat"]
			print(hdr)
			print("-".repeat(hdr.length()))

			var table_lines: Array[String] = [hdr, "-".repeat(hdr.length())]
			var rows_json: Array = []
			var notes: Array[String] = []
			var played_before := 0
			var bad_verdicts := 0
			for r_i in range(rooms_meta.size()):
				var rm: Dictionary = rooms_meta[r_i]
				var rid := String(rm["id"])
				var is_opt := (String(rm["kind"]) == "optional" or String(rm["beat"]) == "optional")
				var is_rest := (String(rm["kind"]) == "rest")
				var n_for_reached := maxi(0, played_before - 1) if is_opt else played_before
				var s_reached := SKILL_END + (SKILL_START - SKILL_END) * exp(-float(n_for_reached) / SKILL_ROOMS)

				if not rooms_filter.is_empty() and not rooms_filter.has(rid):
					if (not is_opt) and (not is_rest):
						played_before += 1
					continue

				var rates: Array[float] = []
				var fail_steps: Dictionary = {}
				var s_idx := 0
				for s_val in [SIGMAS[0], SIGMAS[1], SIGMAS[2], s_reached]:
					var pass_c := 0
					for run_i in range(runs_n):
						var s_att := (seed_base * 1000003 + r_i * 7919 + run_i * 104729) & 0xFFFFFFFF
						var rr := _run_attempt(rid, compiled[rid], s_att, s_val, model_s)
						if bool(rr["ok"]):
							pass_c += 1
						elif s_idx == 3:
							var fs := int(rr["step"]) + 1
							fail_steps[fs] = int(fail_steps.get(fs, 0)) + 1
					rates.append(float(pass_c) / float(runs_n))
					s_idx += 1

				var band := _target_band(rm, first_area)
				var verdict := "OK"
				var tgt_str := "-"
				if band[0] >= 0.0:
					tgt_str = "%3.0f-%3.0f%%" % [band[0] * 100.0, band[1] * 100.0]
					if is_rest:
						tgt_str = "100% ALL"
						if rates[0] < 1.0 or rates[1] < 1.0 or rates[2] < 1.0 or rates[3] < 1.0:
							verdict = "FAIL(rest<100%)"
					else:
						if rates[3] < band[0]: verdict = "too hard"
						elif rates[3] > band[1]: verdict = "too easy"
						elif absf(rates[3] - band[0]) <= 0.03 or absf(rates[3] - band[1]) <= 0.03:
							verdict = "OK (near edge)"
						if rates[2] < 0.95:
							verdict += " [skl<95%]"
				if verdict.begins_with("too") or verdict.begins_with("FAIL") or verdict.contains("skl<95%"):
					bad_verdicts += 1
				if not fail_steps.is_empty():
					var top_s := -1
					var top_c := 0
					for fk in fail_steps.keys():
						if int(fail_steps[fk]) > top_c:
							top_c = int(fail_steps[fk]); top_s = int(fk)
					notes.append("  %s (%s): top failure after step %d (%d/%d fails)" % [rid, verdict, top_s, top_c, int(round((1.0 - rates[3]) * runs_n))])

				var line := "%-8s | %d | %-8s | %-9s |   %5.1f%% |   %5.1f%% |   %5.1f%% | %5.1f%% (%.2fs) | %-9s | %s" % [
					rid, int(rm["area"]), String(rm["kind"]), String(rm["beat"]),
					rates[0] * 100.0, rates[1] * 100.0, rates[2] * 100.0,
					rates[3] * 100.0, s_reached, tgt_str, verdict]
				print(line)
				table_lines.append(line)
				rows_json.append({
					"id": rid, "area": int(rm["area"]), "kind": String(rm["kind"]), "beat": String(rm["beat"]),
					"new": rates[0], "avg": rates[1], "skilled": rates[2], "reached": rates[3],
					"sigma_reached": s_reached, "target": band, "verdict": verdict
				})

				if (not is_opt) and (not is_rest):
					played_before += 1

			if not notes.is_empty():
				print("\nFailure Step Notes (Reached player):")
				for nl in notes:
					print(nl)
					table_lines.append(nl)

			if rooms_filter.is_empty():
				var out_dir := String(cfg["out_dir"])
				DirAccess.make_dir_recursive_absolute(out_dir)
				var suf := "" if seeds_list.size() == 1 else ("_seed%d" % seed_base)
				var tf := FileAccess.open(out_dir + "/table%s.txt" % suf, FileAccess.WRITE)
				if tf: tf.store_string("\n".join(table_lines) + "\n")
				var jf := FileAccess.open(out_dir + "/results%s.json" % suf, FileAccess.WRITE)
				if jf: jf.store_string(JSON.stringify(rows_json, "  "))
				_write_html_report(out_dir + "/report%s.html" % suf, rows_json, table_lines)
				print("\nREPORT WRITTEN: %s/report%s.html (out-of-band notes: %d)" % [out_dir, suf, bad_verdicts])

	quit(0 if all_ok else 1)
	return true

func _write_html_report(path: String, rows: Array, table_lines: Array[String]) -> void:
	var pts: Array[String] = []
	var w := 960.0
	var h := 260.0
	var step_x := (w - 80.0) / maxf(1.0, float(rows.size() - 1))
	for i in range(rows.size()):
		var px := 40.0 + float(i) * step_x
		var py := 220.0 - float(rows[i]["reached"]) * 180.0
		pts.append("%.1f,%.1f" % [px, py])
	var html := """<!doctype html><html><head><meta charset="utf-8"><title>Azure Peak Chapter 1 Difficulty Curve</title>
<style>body{background:#0b1020;color:#dceaff;font-family:Consolas,monospace;padding:20px}svg{background:#121a30;border:1px solid #35527a;border-radius:8px}pre{background:#121a30;padding:14px;border-radius:8px;overflow:auto}</style></head>
<body><h2>Azure Peak · Chapter 1 Sawtooth Difficulty Curve (Simulated Reached-Player Pass Rate)</h2>
<svg width="960" height="260"><polyline fill="none" stroke="#5cffbf" stroke-width="2.5" points="%s"/></svg>
<pre>%s</pre></body></html>""" % [" ".join(pts), "\n".join(table_lines)]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(html)
