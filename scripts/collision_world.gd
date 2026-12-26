# SPDX-License-Identifier: LicenseRef-MITNC-1.1
class_name CollisionWorld
extends RefCounted

# 1:1 复刻 Maddy Thorson《Celeste & TowerFall Physics》整数像素 + 浮点余数 1px 步进碰撞内核
# 彻底摆脱浮点物理黏墙、抖动与卡边，像素级还原原版跳跃、抓墙、蹬墙与 LiftBoost 动量继承！
const C = preload("res://scripts/constants.gd")

var cols: int
var rows: int
var tile_grid: Array      # Array[PackedInt32Array]: 0=空, 1=雪岩(#), 2=废墟(=), 3=钢梁(M)
var jump_thru_grid: Array # Array[PackedInt32Array]: 1=单向栈桥(-)
var bg_grid: Array        # Array[PackedInt32Array]: 1=非碰撞背景砖墙(:)
var solids: Array = []    # 动态 Solid 实体数组 (CrumbleBlock, DashBlock, ZipMover)

func _init(p_cols: int, p_rows: int, p_tiles: Array, p_jump_thru: Array, p_solids: Array, p_bg: Array) -> void:
	cols = p_cols
	rows = p_rows
	tile_grid = p_tiles
	jump_thru_grid = p_jump_thru
	solids = p_solids
	bg_grid = p_bg

func get_tile(tx: int, ty: int) -> int:
	if tx < 0 or tx >= cols or ty < 0 or ty >= rows:
		return 0
	return tile_grid[ty][tx]

func is_tile_solid_at(tx: int, ty: int) -> bool:
	if tx < 0 or tx >= cols or ty < 0 or ty >= rows:
		return true
	return tile_grid[ty][tx] > 0

func is_bg_at(tx: int, ty: int) -> bool:
	if tx < 0 or tx >= cols or ty < 0 or ty >= rows:
		return false
	return bg_grid[ty][tx] > 0

func collide_solid(x: int, y: int, w: int, h: int, ignore_solid = null, ignore_dream: bool = false) -> Dictionary:
	var ts := C.TILE_SIZE
	var x0: int = maxi(0, floori(float(x) / ts))
	var x1: int = mini(cols - 1, floori(float(x + w - 1) / ts))
	var y0: int = maxi(0, floori(float(y) / ts))
	var y1: int = mini(rows - 1, floori(float(y + h - 1) / ts))

	for ty in range(y0, y1 + 1):
		var row: PackedInt32Array = tile_grid[ty]
		for tx in range(x0, x1 + 1):
			if row[tx] > 0:
				return {"type": "tile", "tx": tx, "ty": ty, "val": row[tx]}

	for s in solids:
		if s == ignore_solid or not s.collidable:
			continue
		if ignore_dream and s.get("kind") == "dreamblock":
			continue
		if C.rects_overlap(x, y, w, h, s.x, s.y, s.w, s.h):
			return {"type": "solid", "solid": s}

	return {}

func find_overlapping_dream_block(x: int, y: int, w: int, h: int):
	for s in solids:
		if s.collidable and s.get("kind") == "dreamblock":
			if C.rects_overlap(x, y, w, h, s.x, s.y, s.w, s.h):
				return s
	return null

func collide_jump_thru(x: int, y: int, w: int, h: int) -> Dictionary:
	var ts := C.TILE_SIZE
	var bottom: int = y + h
	var ty: int = floori(float(bottom) / ts)
	if ty < 0 or ty >= rows:
		return {}
	if bottom != ty * ts:
		return {}
	var x0: int = maxi(0, floori(float(x) / ts))
	var x1: int = mini(cols - 1, floori(float(x + w - 1) / ts))
	var row: PackedInt32Array = jump_thru_grid[ty]
	for tx in range(x0, x1 + 1):
		if row[tx] > 0:
			return {"type": "jumpthru", "tx": tx, "ty": ty}
	return {}

func collide_ground(x: int, y: int, w: int, h: int) -> Dictionary:
	var hit := collide_solid(x, y + 1, w, h)
	if not hit.is_empty():
		return hit
	return collide_jump_thru(x, y, w, h)
