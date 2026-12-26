# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name LevelData
extends RefCounted

# 第一章《遗忘都市》二维立体连通大地图数据总表（18 间高密度实玩房：4 大区域 Area 1~4 × 8 座 3D 雪山地标 1-1~1-8）
# - 砍光中后段全部空平地走廊（仅保留首尾 1-1R 篝火雪坡与 1-8B 暮色纪念碑双入口营地）
# - 4 条上下立体支线与跨房回环（1-2W 爬柱翻檐三楼回环、1-3U 坠石抽塞飞翼塔、1-5U 滑块回程车高架、1-6U 5px 下蹲钻底刺地下暗渠）
# - 全四向声明式 exits（含 Top-Exit Auto-Pop）、会话级暗室持久化、以及单曲 bgm_snow 4 阶实时 DSP 动态演进。
const CW = preload("res://scripts/collision_world.gd")
const GE = preload("res://scripts/entities.gd")
const LevelsEarlyCls = preload("res://scripts/levels_early.gd")
const LevelsLateCls = preload("res://scripts/levels_late.gd")

static func get_rooms() -> Array:
	var all_rooms: Array = []
	all_rooms.append_array(LevelsEarlyCls.get_rooms())
	all_rooms.append_array(LevelsLateCls.get_rooms())
	for i in range(all_rooms.size()):
		all_rooms[i]["id"] = i
	return all_rooms

static func build_room(room_def: Dictionary) -> Dictionary:
	var map_arr: Array = room_def["map"]
	var rows: int = map_arr.size()
	var cols: int = String(map_arr[0]).length()
	var rid: String = String(room_def.get("room_id", "room_%d" % int(room_def.get("id", 0))))
	var tile_grid: Array = []
	var jt_grid: Array = []
	var bg_grid: Array = []

	for y in range(rows):
		var s: String = map_arr[y]
		var tr := PackedInt32Array()
		var jr := PackedInt32Array()
		var br := PackedInt32Array()
		tr.resize(cols)
		jr.resize(cols)
		br.resize(cols)
		for x in range(cols):
			var ch := s.substr(x, 1) if x < s.length() else " "
			tr[x] = 1 if ch == "#" else (2 if ch == "=" else (3 if ch == "M" else 0))
			jr[x] = 1 if ch == "-" else 0
			br[x] = 1 if ch == ":" else 0
		tile_grid.append(tr)
		jt_grid.append(jr)
		bg_grid.append(br)

	var entities: Array = []
	var solids: Array = []
	for e in room_def["entities"]:
		var inst = null
		var etype := String(e["type"])
		var pkey := ""
		if e.has("persist_id"):
			pkey = "%s:%s" % [rid, String(e["persist_id"])]
		elif e.has("tx") and e.has("ty"):
			pkey = "%s:%s:%d,%d" % [rid, etype, int(e["tx"]), int(e["ty"])]
		match etype:
			"spike":
				inst = GE.Spike.new(e["tx"], e["ty"], e["len"], e["dir"])
			"crystal":
				inst = GE.DashCrystal.new(e["tx"], e["ty"], false)
			"pink_crystal":
				inst = GE.DashCrystal.new(e["tx"], e["ty"], true)
			"spring":
				inst = GE.Spring.new(e["tx"], e["ty"], e["dir"])
			"crumble":
				inst = GE.CrumbleBlock.new(e["tx"], e["ty"], e["w"], e["h"])
				solids.append(inst)
			"falling":
				inst = GE.FallingBlock.new(e["tx"], e["ty"], e["w"], e["h"])
				solids.append(inst)
			"dashblock":
				inst = GE.DashBlock.new(e["tx"], e["ty"], e["w"], e["h"], pkey, bool(e.get("persistent", true)), String(e.get("unlock_flag", "")))
				solids.append(inst)
			"zip":
				inst = GE.ZipMover.new(e["tx"], e["ty"], e["w"], e["h"], e["target_tx"], e["target_ty"], e["spikes"])
				solids.append(inst)
			"dreamblock":
				inst = GE.DreamBlock.new(e["tx"], e["ty"], e["w"], e["h"])
				solids.append(inst)
			"booster":
				inst = GE.Booster.new(e["tx"], e["ty"], bool(e.get("red", false)))
			"switch":
				inst = GE.TouchSwitch.new(e["tx"], e["ty"], String(e.get("persist_flag", "")))
			"switchgate":
				inst = GE.SwitchGate.new(e["tx"], e["ty"], e["w"], e["h"], e["target_tx"], e["target_ty"], String(e.get("require_flag", "")))
				solids.append(inst)
			"berry":
				inst = GE.Strawberry.new(e["id"], e["tx"], e["ty"], e["winged"])
			"cassette":
				inst = GE.Cassette.new(e["id"], e["tx"], e["ty"])
			"cassette_block":
				inst = GE.CassetteBlock.new(e["tx"], e["ty"], e["w"], e["h"], int(e.get("color", 0)))
				solids.append(inst)
			"sign":
				inst = GE.Signpost.new(e["tx"], e["ty"], e["speaker"], e["text"], e.get("dialog", []))
			"campfire":
				inst = GE.Campfire.new(e["tx"], e["ty"])
			"summit":
				inst = GE.SummitMonument.new(e["tx"], e["ty"])
			"bird":
				inst = GE.BlueBird.new(e["tx"], e["ty"], e.get("facing", 1))
			"checkpoint":
				inst = GE.Checkpoint.new(e["tx"], e["ty"])
			"secret_cover":
				inst = GE.SecretCover.new(e["tx"], e["ty"], e["w"], e["h"], pkey, bool(e.get("persistent", true)))
		if inst != null:
			entities.append(inst)

	var world := CW.new(cols, rows, tile_grid, jt_grid, solids, bg_grid)
	return {"def": room_def, "world": world, "entities": entities, "solids": solids}
