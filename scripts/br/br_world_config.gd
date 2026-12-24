class_name BRWorldConfig
extends RefCounted

# Deterministic procedural large biome map shared identically between server & clients.
var seed_val: int = 1337
var map_def: BRMapDef = null
var world_size: float = BRTypes.WORLD_SIZE

var rivers: Array[Dictionary] = []           # {points: PackedVector2Array, width: float, is_lava: bool}
var bridges: Array[Dictionary] = []          # {pos: Vector2, dir: Vector2, len: float, width: float}
var water_ponds: Array[Dictionary] = []      # {pos: Vector2, rx: float, ry: float, is_lava: bool}
var terrain_patches: Array[Dictionary] = []  # {pos: Vector2, rx: float, ry: float, kind: int}
var bushes: Array[Dictionary] = []           # {pos: Vector2, r: float}
var obstacles: Array[Dictionary] = []        # {pos: Vector2, r: float, kind: "rock"|"tree"}
var loot_locations: Array[Dictionary] = []   # {name: String, pos: Vector2, r: float}
var hidden_locations: Array[Dictionary] = [] # {id: int, name: String, pos: Vector2, r: float}
var initial_interactables: Array[Dictionary] = [] # {id, kind, pos, hp, max_hp}

# Static SpatialGrids + 128x128 PackedByteArray O(1) lookup masks (48 KB total RAM)
const TERRAIN_GRID_RES: int = 128
var _obstacle_grid := SpatialGrid.new(180.0)
var _bush_grid := SpatialGrid.new(180.0)
var _terrain_grid := PackedByteArray()
var _bush_mask := PackedByteArray()
var _near_bush_mask := PackedByteArray()
var _hidden_mask := PackedByteArray()
var _obs_near_mask := PackedByteArray()
var _inv_world_to_cell: float = float(TERRAIN_GRID_RES) / BRTypes.WORLD_SIZE
var _obs_buf: Array[int] = []
var _bush_buf: Array[int] = []

func build(p_seed: int = 1337, p_map_id: String = "forest") -> void:
	seed_val = p_seed
	map_def = BRMapRegistry.get_def(p_map_id)
	world_size = maxf(2400.0, map_def.world_size)

	rivers.clear()
	bridges.clear()
	water_ponds.clear()
	terrain_patches.clear()
	bushes.clear()
	obstacles.clear()
	loot_locations.clear()
	hidden_locations.clear()
	initial_interactables.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var is_lava_map: bool = (map_def.liquid_kind == "lava")
	var center := Vector2(world_size * 0.5, world_size * 0.5)

	# 1. Curved rivers crossing the island
	for ri in map_def.river_count:
		var pts := PackedVector2Array()
		var horizontal: bool = (ri % 2 == 0)
		var base_off: float = rng.randf_range(-0.14, 0.14) * world_size
		var phase: float = rng.randf_range(0.0, TAU)
		var amp: float = rng.randf_range(160.0, 290.0)
		var steps: int = 14
		for si in steps + 1:
			var t: float = float(si) / float(steps)
			var wave: float = sin(t * TAU * 1.15 + phase) * amp
			var p: Vector2
			if horizontal:
				p = Vector2(lerpf(60.0, world_size - 60.0, t), center.y + base_off + wave)
			else:
				p = Vector2(center.x + base_off + wave, lerpf(60.0, world_size - 60.0, t))
			pts.append(p)
		var rw: float = rng.randf_range(76.0, 108.0)
		rivers.append({"points": pts, "width": rw, "is_lava": is_lava_map})
		# Add 2 safe wooden/stone bridges crossing each river
		for bi in [4, 10]:
			var bp: Vector2 = pts[bi]
			var next_p: Vector2 = pts[mini(steps, bi + 1)]
			var dir: Vector2 = (next_p - pts[maxi(0, bi - 1)]).normalized()
			var perp := Vector2(-dir.y, dir.x)
			bridges.append({"pos": bp, "dir": perp, "len": rw + 54.0, "width": 78.0})

	# 2. Lakes / Oasis lagoons / Magma basins
	for li in map_def.lake_count:
		var rx: float = rng.randf_range(125.0, 205.0)
		var ry: float = rng.randf_range(95.0, 155.0)
		for _attempt in 16:
			var ang: float = (float(li) / float(maxi(1, map_def.lake_count))) * TAU + rng.randf_range(-0.35, 0.35)
			var dist: float = 0.0 if li == 0 and not is_lava_map else rng.randf_range(420.0, world_size * 0.36)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			var ok: bool = true
			for wp in water_ponds:
				if p.distance_to(wp["pos"] as Vector2) < rx + float(wp["rx"]) + 160.0:
					ok = false
					break
			if ok:
				water_ponds.append({"pos": p, "rx": rx, "ry": ry, "is_lava": is_lava_map})
				break

	# 3. Special terrain patches (mud / quicksand / ice / ash)
	var pk_id: int = _patch_kind_to_int(map_def.patch_kind)
	for _pi in map_def.patch_count:
		var rx: float = rng.randf_range(95.0, 175.0)
		var ry: float = rng.randf_range(80.0, 145.0)
		for _attempt in 12:
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(240.0, world_size * 0.43)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if is_in_liquid(p, 24.0):
				continue
			terrain_patches.append({"pos": p, "rx": rx, "ry": ry, "kind": pk_id})
			break

	# 4. Named Loot Locations (POIs)
	for i in map_def.poi_count:
		var p_name: String = map_def.poi_names[i % map_def.poi_names.size()] if not map_def.poi_names.is_empty() else "Camp %d" % (i + 1)
		for _attempt in 20:
			var ang: float = (float(i) / float(maxi(1, map_def.poi_count))) * TAU + rng.randf_range(-0.28, 0.28)
			var dist: float = rng.randf_range(520.0, world_size * 0.37)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if is_in_liquid(p, 70.0):
				continue
			var ok: bool = true
			for poi in loot_locations:
				if p.distance_to(poi["pos"] as Vector2) < 520.0:
					ok = false
					break
			if ok:
				loot_locations.append({"name": p_name, "pos": p, "r": 145.0})
				break

	# 5. Hidden Secret Locations (caves / vaults / hollow groves concealing high-tier loot!)
	for i in map_def.hidden_count:
		var h_name: String = map_def.hidden_names[i % map_def.hidden_names.size()] if not map_def.hidden_names.is_empty() else "Secret %d" % (i + 1)
		for _attempt in 24:
			var ang: float = (float(i) / float(maxi(1, map_def.hidden_count))) * TAU + 0.55 + rng.randf_range(-0.32, 0.32)
			var dist: float = rng.randf_range(760.0, world_size * 0.41)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if is_in_liquid(p, 85.0):
				continue
			var ok: bool = true
			for poi in loot_locations:
				if p.distance_to(poi["pos"] as Vector2) < 320.0:
					ok = false
					break
			for hl in hidden_locations:
				if p.distance_to(hl["pos"] as Vector2) < 420.0:
					ok = false
					break
			if ok:
				hidden_locations.append({"id": i + 1, "name": h_name, "pos": p, "r": 106.0})
				break

	# 6. Solid trees, cacti, pines, palms, basalt spires & boulders
	for i in map_def.obstacle_count:
		var is_rock: bool = (i % 3 == 0)
		var r: float = rng.randf_range(28.0, 48.0) if is_rock else rng.randf_range(34.0, 52.0)
		for _attempt in 16:
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(180.0, world_size * 0.46)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if is_in_liquid(p, r + 26.0) or _is_near_poi(p, r + 62.0) or _is_on_bridge(p, r + 24.0):
				continue
			var ok: bool = true
			for o in obstacles:
				if p.distance_to(o["pos"] as Vector2) < r + float(o["r"]) + 76.0:
					ok = false
					break
			if ok:
				obstacles.append({"pos": p, "r": r, "kind": "rock" if is_rock else "tree"})
				break

	# 7. Concealing ambush bushes
	for _i in map_def.bush_count:
		var r: float = rng.randf_range(50.0, 80.0)
		for _attempt in 12:
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(150.0, world_size * 0.46)
			var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
			if is_in_liquid(p, r * 0.55) or _is_on_bridge(p, 16.0):
				continue
			var ok: bool = true
			for o in obstacles:
				if p.distance_to(o["pos"] as Vector2) < r * 0.55 + float(o["r"]) + 10.0:
					ok = false
					break
			if ok:
				bushes.append({"pos": p, "r": r})
				break

	# 8. Build static SpatialGrids + baked 128x128 terrain/bush masks for O(1) runtime lookups
	_obstacle_grid.clear()
	for oi in obstacles.size():
		_obstacle_grid.insert(oi, obstacles[oi]["pos"] as Vector2)
	_bush_grid.clear()
	for bi in bushes.size():
		_bush_grid.insert(bi, bushes[bi]["pos"] as Vector2)
	_bake_terrain_and_bush_grids()

	# 9. Seed deterministic interactive environmental objects (crates, geysers, campfires, barrels, berries)
	_seed_interactables(rng, center)

func _seed_interactables(rng: RandomNumberGenerator, center: Vector2) -> void:
	var oid: int = 1
	# Place guaranteed crates at every POI & hidden location
	for poi in loot_locations:
		for _k in 2:
			var p: Vector2 = resolve_obstacle_push((poi["pos"] as Vector2) + Vector2(rng.randf_range(-72, 72), rng.randf_range(-72, 72)), 24.0)
			initial_interactables.append({"id": oid, "kind": BRTypes.OBJ_CRATE, "pos": p, "hp": 36.0, "max_hp": 36.0})
			oid += 1
	for hl in hidden_locations:
		var hp_pos: Vector2 = resolve_obstacle_push((hl["pos"] as Vector2) + Vector2(rng.randf_range(-36, 36), rng.randf_range(-36, 36)), 24.0)
		initial_interactables.append({"id": oid, "kind": BRTypes.OBJ_CRATE, "pos": hp_pos, "hp": 36.0, "max_hp": 36.0})
		oid += 1

	var quotas: Array[Array] = [
		[BRTypes.OBJ_CRATE, maxi(0, map_def.crate_count - oid + 1), 36.0],
		[BRTypes.OBJ_GEYSER, map_def.geyser_count, 999.0],
		[BRTypes.OBJ_CAMPFIRE, map_def.campfire_count, 999.0],
		[BRTypes.OBJ_BARREL, map_def.barrel_count, 24.0],
		[BRTypes.OBJ_BERRY, map_def.berry_count, 999.0],
	]
	for q in quotas:
		var kind: int = int(q[0])
		var cnt: int = int(q[1])
		var mhp: float = float(q[2])
		for _i in cnt:
			for _attempt in 14:
				var ang: float = rng.randf_range(0.0, TAU)
				var dist: float = rng.randf_range(220.0, world_size * 0.44)
				var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
				if is_in_liquid(p, 38.0) or _is_on_bridge(p, 24.0):
					continue
				p = resolve_obstacle_push(p, 26.0)
				initial_interactables.append({"id": oid, "kind": kind, "pos": p, "hp": mhp, "max_hp": mhp})
				oid += 1
				break

func _patch_kind_to_int(pk: String) -> int:
	match pk:
		"quicksand": return BRTypes.TERRAIN_QUICKSAND
		"ice": return BRTypes.TERRAIN_ICE
		"ash": return BRTypes.TERRAIN_ASH
		_: return BRTypes.TERRAIN_MUD

func _is_near_poi(p: Vector2, pad: float) -> bool:
	for poi in loot_locations:
		if p.distance_to(poi["pos"] as Vector2) < float(poi["r"]) + pad:
			return true
	for hl in hidden_locations:
		if p.distance_to(hl["pos"] as Vector2) < float(hl["r"]) + pad:
			return true
	return false

func _is_on_bridge(pos: Vector2, pad: float = 0.0) -> bool:
	for br in bridges:
		var c: Vector2 = br["pos"] as Vector2
		var d: Vector2 = br["dir"] as Vector2
		var perp := Vector2(-d.y, d.x)
		var rel: Vector2 = pos - c
		var along: float = absf(rel.dot(d))
		var across: float = absf(rel.dot(perp))
		if along <= float(br["len"]) * 0.5 + pad and across <= float(br["width"]) * 0.5 + pad:
			return true
	return false

func is_in_river(pos: Vector2, margin: float = 0.0) -> bool:
	for rv in rivers:
		var pts: PackedVector2Array = rv["points"]
		var hw: float = float(rv["width"]) * 0.5 + margin
		var hw_sq: float = hw * hw
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var ab: Vector2 = b - a
			var len_sq: float = maxf(0.0001, ab.length_squared())
			var t: float = clampf((pos - a).dot(ab) / len_sq, 0.0, 1.0)
			var closest: Vector2 = a + ab * t
			if pos.distance_squared_to(closest) <= hw_sq:
				return true
	return false

func is_in_liquid(pos: Vector2, margin: float = 0.0) -> bool:
	if margin <= 0.0 and _is_on_bridge(pos):
		return false
	for wp in water_ponds:
		var c: Vector2 = wp["pos"] as Vector2
		var rx: float = float(wp["rx"]) + margin
		var ry: float = float(wp["ry"]) + margin
		var dx: float = (pos.x - c.x) / maxf(1.0, rx)
		var dy: float = (pos.y - c.y) / maxf(1.0, ry)
		if dx * dx + dy * dy <= 1.0:
			return true
	return is_in_river(pos, margin)

func is_in_water(pos: Vector2, margin: float = 0.0) -> bool:
	if map_def != null and map_def.liquid_kind == "lava":
		return false
	return is_in_liquid(pos, margin)

func is_in_lava(pos: Vector2, margin: float = 0.0) -> bool:
	if map_def == null or map_def.liquid_kind != "lava":
		return false
	return is_in_liquid(pos, margin)

func _bake_terrain_and_bush_grids() -> void:
	var n: int = TERRAIN_GRID_RES
	var total: int = n * n
	_inv_world_to_cell = float(n) / maxf(1.0, world_size)
	_terrain_grid.resize(total)
	_terrain_grid.fill(BRTypes.TERRAIN_NORMAL)
	_bush_mask.resize(total)
	_bush_mask.fill(0)
	_near_bush_mask.resize(total)
	_near_bush_mask.fill(0)
	_hidden_mask.resize(total)
	_hidden_mask.fill(0)
	_obs_near_mask.resize(total)
	_obs_near_mask.fill(0)

	var cell_sz: float = world_size / float(n)
	var liq_id: int = BRTypes.TERRAIN_LAVA if (map_def != null and map_def.liquid_kind == "lava") else BRTypes.TERRAIN_WATER

	# Stamp terrain patches (lowest priority)
	for tp in terrain_patches:
		_stamp_ellipse(_terrain_grid, n, cell_sz, tp["pos"] as Vector2, float(tp["rx"]), float(tp["ry"]), int(tp["kind"]))
	# Stamp rivers & lakes/lava basins (override patches)
	for rv in rivers:
		var pts: PackedVector2Array = rv["points"]
		var hw: float = float(rv["width"]) * 0.5
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var min_x: int = clampi(int(floor((minf(a.x, b.x) - hw) * _inv_world_to_cell)), 0, n - 1)
			var max_x: int = clampi(int(ceil((maxf(a.x, b.x) + hw) * _inv_world_to_cell)), 0, n - 1)
			var min_y: int = clampi(int(floor((minf(a.y, b.y) - hw) * _inv_world_to_cell)), 0, n - 1)
			var max_y: int = clampi(int(ceil((maxf(a.y, b.y) + hw) * _inv_world_to_cell)), 0, n - 1)
			var ab: Vector2 = b - a
			var len_sq: float = maxf(0.0001, ab.length_squared())
			var hw_sq: float = hw * hw
			for gy in range(min_y, max_y + 1):
				var wy: float = (float(gy) + 0.5) * cell_sz
				var row_off: int = gy * n
				for gx in range(min_x, max_x + 1):
					var p := Vector2((float(gx) + 0.5) * cell_sz, wy)
					var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
					if p.distance_squared_to(a + ab * t) <= hw_sq:
						_terrain_grid[row_off + gx] = liq_id
	for wp in water_ponds:
		_stamp_ellipse(_terrain_grid, n, cell_sz, wp["pos"] as Vector2, float(wp["rx"]), float(wp["ry"]), liq_id)
	# Stamp bridges (override liquid back to NORMAL)
	for br in bridges:
		var c: Vector2 = br["pos"] as Vector2
		var d: Vector2 = br["dir"] as Vector2
		var perp := Vector2(-d.y, d.x)
		var hl: float = float(br["len"]) * 0.5
		var hw: float = float(br["width"]) * 0.5
		var ext: float = maxf(hl, hw) + cell_sz
		var min_x: int = clampi(int(floor((c.x - ext) * _inv_world_to_cell)), 0, n - 1)
		var max_x: int = clampi(int(ceil((c.x + ext) * _inv_world_to_cell)), 0, n - 1)
		var min_y: int = clampi(int(floor((c.y - ext) * _inv_world_to_cell)), 0, n - 1)
		var max_y: int = clampi(int(ceil((c.y + ext) * _inv_world_to_cell)), 0, n - 1)
		for gy in range(min_y, max_y + 1):
			var wy: float = (float(gy) + 0.5) * cell_sz
			var row_off: int = gy * n
			for gx in range(min_x, max_x + 1):
				var rel := Vector2((float(gx) + 0.5) * cell_sz - c.x, wy - c.y)
				if absf(rel.dot(d)) <= hl and absf(rel.dot(perp)) <= hw:
					_terrain_grid[row_off + gx] = BRTypes.TERRAIN_NORMAL
	# Stamp bushes and deer near-bush aura (+60 px)
	for b in bushes:
		var c: Vector2 = b["pos"] as Vector2
		var r: float = float(b["r"])
		_stamp_ellipse(_bush_mask, n, cell_sz, c, r, r, 1)
		_stamp_ellipse(_near_bush_mask, n, cell_sz, c, r + 60.0, r + 60.0, 1)
	# Stamp hidden locations (store index+1 for O(1) lookup)
	for hi in hidden_locations.size():
		var hl: Dictionary = hidden_locations[hi]
		_stamp_ellipse(_hidden_mask, n, cell_sz, hl["pos"] as Vector2, float(hl["r"]) + cell_sz * 0.6, float(hl["r"]) + cell_sz * 0.6, hi + 1)
	# Stamp obstacle broadphase mask (r + 68 px) + border clamp zone (3 cells ~ 93 px)
	for o in obstacles:
		var orad: float = float(o["r"]) + 68.0
		_stamp_ellipse(_obs_near_mask, n, cell_sz, o["pos"] as Vector2, orad, orad, 1)
	for gy in n:
		var edge_y: bool = (gy <= 2 or gy >= n - 3)
		var row_off: int = gy * n
		for gx in n:
			if edge_y or gx <= 2 or gx >= n - 3:
				_obs_near_mask[row_off + gx] = 1

func _stamp_ellipse(arr: PackedByteArray, n: int, cell_sz: float, c: Vector2, rx: float, ry: float, val: int) -> void:
	var min_x: int = clampi(int(floor((c.x - rx) * _inv_world_to_cell)), 0, n - 1)
	var max_x: int = clampi(int(ceil((c.x + rx) * _inv_world_to_cell)), 0, n - 1)
	var min_y: int = clampi(int(floor((c.y - ry) * _inv_world_to_cell)), 0, n - 1)
	var max_y: int = clampi(int(ceil((c.y + ry) * _inv_world_to_cell)), 0, n - 1)
	var inv_rx2: float = 1.0 / maxf(1.0, rx * rx)
	var inv_ry2: float = 1.0 / maxf(1.0, ry * ry)
	for gy in range(min_y, max_y + 1):
		var dy: float = (float(gy) + 0.5) * cell_sz - c.y
		var dy2: float = dy * dy * inv_ry2
		var row_off: int = gy * n
		for gx in range(min_x, max_x + 1):
			var dx: float = (float(gx) + 0.5) * cell_sz - c.x
			if dx * dx * inv_rx2 + dy2 <= 1.0:
				arr[row_off + gx] = val

func _cell_index(pos: Vector2) -> int:
	var gx: int = clampi(int(pos.x * _inv_world_to_cell), 0, TERRAIN_GRID_RES - 1)
	var gy: int = clampi(int(pos.y * _inv_world_to_cell), 0, TERRAIN_GRID_RES - 1)
	return gy * TERRAIN_GRID_RES + gx

func get_terrain_at(pos: Vector2) -> int:
	if _terrain_grid.size() == TERRAIN_GRID_RES * TERRAIN_GRID_RES:
		return int(_terrain_grid[_cell_index(pos)])
	if _is_on_bridge(pos):
		return BRTypes.TERRAIN_NORMAL
	if is_in_liquid(pos):
		return BRTypes.TERRAIN_LAVA if (map_def != null and map_def.liquid_kind == "lava") else BRTypes.TERRAIN_WATER
	return BRTypes.TERRAIN_NORMAL

func find_hidden_at(pos: Vector2) -> Dictionary:
	if _hidden_mask.size() == TERRAIN_GRID_RES * TERRAIN_GRID_RES:
		var code: int = _hidden_mask[_cell_index(pos)]
		if code == 0:
			return {}
		var hl: Dictionary = hidden_locations[code - 1]
		var c: Vector2 = hl["pos"] as Vector2
		var r: float = float(hl["r"])
		if pos.distance_squared_to(c) <= r * r:
			return hl
		return {}
	for hl in hidden_locations:
		var c: Vector2 = hl["pos"] as Vector2
		var r: float = float(hl["r"])
		if pos.distance_squared_to(c) <= r * r:
			return hl
	return {}

func is_in_bush(pos: Vector2) -> bool:
	if _bush_mask.size() == TERRAIN_GRID_RES * TERRAIN_GRID_RES:
		return _bush_mask[_cell_index(pos)] != 0
	return false

func is_near_bush(pos: Vector2, extra: float = 70.0) -> bool:
	if extra <= 65.0 and _near_bush_mask.size() == TERRAIN_GRID_RES * TERRAIN_GRID_RES:
		return _near_bush_mask[_cell_index(pos)] != 0
	_bush_grid.query_radius(pos, 90.0 + extra, _bush_buf)
	for bi in _bush_buf:
		if bi < 0 or bi >= bushes.size():
			continue
		var b: Dictionary = bushes[bi]
		var c: Vector2 = b["pos"] as Vector2
		var r: float = float(b["r"]) + extra
		if pos.distance_squared_to(c) <= r * r:
			return true
	return false

func resolve_obstacle_push(pos: Vector2, body_r: float) -> Vector2:
	if body_r <= 40.0 and _obs_near_mask.size() == TERRAIN_GRID_RES * TERRAIN_GRID_RES:
		if _obs_near_mask[_cell_index(pos)] == 0:
			return pos
	var out: Vector2 = pos
	_obstacle_grid.query_radius(out, body_r + 60.0, _obs_buf)
	for oi in _obs_buf:
		if oi < 0 or oi >= obstacles.size():
			continue
		var o: Dictionary = obstacles[oi]
		var c: Vector2 = o["pos"] as Vector2
		var min_d: float = float(o["r"]) + body_r
		var dvec: Vector2 = out - c
		var dsq: float = dvec.length_squared()
		if dsq < min_d * min_d:
			var d: float = sqrt(maxf(0.0001, dsq))
			out = c + (dvec / d) * min_d
	var pad: float = body_r + 18.0
	out.x = clampf(out.x, pad, world_size - pad)
	out.y = clampf(out.y, pad, world_size - pad)
	return out

func get_spawn_point(slot_idx: int, total_slots: int, rng: RandomNumberGenerator) -> Vector2:
	var center := Vector2(world_size * 0.5, world_size * 0.5)
	var base_ang: float = (float(slot_idx) / float(maxi(1, total_slots))) * TAU
	for attempt in 14:
		var ang: float = base_ang + rng.randf_range(-0.08, 0.08) + float(attempt) * 0.11
		var dist: float = rng.randf_range(world_size * 0.24, world_size * 0.42)
		var p: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		if not is_in_liquid(p, 36.0):
			return resolve_obstacle_push(p, 26.0)
	return resolve_obstacle_push(center + Vector2(cos(base_ang), sin(base_ang)) * (world_size * 0.34), 26.0)
