class_name BRInteractiveObjects
extends RefCounted

# Modular interactive environmental object manager for Battle Royale maps.
# Objects:
#   OBJ_CRATE (0)    - Breakable supply crate -> drops 2-3 high-tier pickups
#   OBJ_GEYSER (1)   - Launch pad / steam vent -> knocks actor far forward (CD)
#   OBJ_CAMPFIRE (2) - Warmth / oasis shrine -> steady HP + Stamina heal aura
#   OBJ_BARREL (3)   - Explosive barrel / magma pod -> AoE blast + chain reaction
#   OBJ_BERRY (4)    - Rechargeable berry bush / healing vine -> instant heal + stam

var items: Array[Dictionary] = []
var grid := SpatialGrid.new(160.0)
var _buf: Array[int] = []
var _dirty: bool = true
var state_version: int = 1

func reset_from_world(world: BRWorldConfig) -> void:
	items.clear()
	for src in world.initial_interactables:
		items.append({
			"id": int(src["id"]),
			"kind": int(src["kind"]),
			"pos": src["pos"] as Vector2,
			"hp": float(src["hp"]),
			"max_hp": float(src["max_hp"]),
			"active": true,
			"cooldown": 0.0,
		})
	_dirty = true
	state_version += 1
	rebuild_grid()

func rebuild_grid() -> void:
	if not _dirty:
		return
	_dirty = false
	grid.clear()
	for i in items.size():
		if bool(items[i]["active"]):
			grid.insert(i, items[i]["pos"] as Vector2)

func step(dt: float) -> void:
	for obj in items:
		var cd: float = float(obj["cooldown"])
		if cd > 0.0:
			var next_cd: float = maxf(0.0, cd - dt)
			obj["cooldown"] = next_cd
			if next_cd == 0.0:
				state_version += 1

func apply_hit_in_cone(sim: BRSimulation, attacker: Dictionary, origin: Vector2, aim_dir: Vector2, atk_range: float, arc_cos: float, dmg: float) -> void:
	grid.query_radius(origin + aim_dir * 20.0, atk_range + 36.0, _buf)
	for idx in _buf:
		if idx < 0 or idx >= items.size():
			continue
		var obj: Dictionary = items[idx]
		if not bool(obj["active"]):
			continue
		var kind: int = int(obj["kind"])
		if kind != BRTypes.OBJ_CRATE and kind != BRTypes.OBJ_BARREL:
			continue
		var opos: Vector2 = obj["pos"] as Vector2
		if not CombatMath.is_in_attack_cone(origin, aim_dir, opos, 22.0, atk_range, arc_cos):
			continue
		damage_object(sim, idx, dmg, attacker)

func damage_object(sim: BRSimulation, idx: int, dmg: float, attacker: Dictionary) -> void:
	if idx < 0 or idx >= items.size():
		return
	var obj: Dictionary = items[idx]
	if not bool(obj["active"]):
		return
	var kind: int = int(obj["kind"])
	obj["hp"] = float(obj["hp"]) - dmg
	state_version += 1
	var opos: Vector2 = obj["pos"] as Vector2
	sim.fx_occurred.emit("pickup", opos, Vector2.UP, 28.0, "#ffd885" if kind == BRTypes.OBJ_CRATE else "#ff7c38", int(obj["id"]), str(attacker.get("animal", "lion")))
	if float(obj["hp"]) <= 0.0:
		obj["active"] = false
		_dirty = true
		if kind == BRTypes.OBJ_CRATE:
			# Breakable crate loot burst!
			if attacker.has("crates_broken"):
				attacker["crates_broken"] = int(attacker["crates_broken"]) + 1
			sim.spawn_pickup_at(BRTypes.PICKUP_HEAL, opos + Vector2(-20, -10))
			sim.spawn_pickup_at(BRTypes.PICKUP_SHIELD, opos + Vector2(20, -10))
			sim.spawn_pickup_at(BRTypes.PICKUP_XP, opos + Vector2(0, 20))
			sim.fx_occurred.emit("ring", opos, Vector2.UP, 58.0, "#ffe25a", int(obj["id"]), "lion")
			sim.dmg_occurred.emit(opos + Vector2(0, -18), 0, "LOOT!", "#ffe25a", int(attacker.get("id", -1)))
		elif kind == BRTypes.OBJ_BARREL:
			# Explosive AoE blast!
			sim.fx_occurred.emit("quake", opos, Vector2.UP, 155.0, "#ff5b2b", int(obj["id"]), "elephant")
			sim.apply_aoe_damage(attacker, opos, 145.0, 44.0, "BLAST", 460.0, 0.8, 0.35)
			# Chain-detonate nearby barrels
			var near_idx: Array[int] = []
			grid.query_radius(opos, 155.0, near_idx)
			for ni in near_idx:
				if ni != idx and ni >= 0 and ni < items.size() and bool(items[ni]["active"]) and int(items[ni]["kind"]) == BRTypes.OBJ_BARREL:
					damage_object(sim, ni, 999.0, attacker)

func apply_proximity_effects(sim: BRSimulation, actor: Dictionary, dt: float) -> void:
	if not bool(actor["alive"]) or float(actor["air_t"]) > 0.0:
		return
	var apos: Vector2 = actor["pos"] as Vector2
	grid.query_radius(apos, 96.0, _buf)
	for idx in _buf:
		if idx < 0 or idx >= items.size():
			continue
		var obj: Dictionary = items[idx]
		if not bool(obj["active"]):
			continue
		var kind: int = int(obj["kind"])
		var opos: Vector2 = obj["pos"] as Vector2
		var d_sq: float = apos.distance_squared_to(opos)
		match kind:
			BRTypes.OBJ_CAMPFIRE:
				if d_sq <= 7396.0: # 86^2
					actor["hp"] = minf(float(actor["max_hp"]), float(actor["hp"]) + 7.5 * dt)
					actor["stamina"] = minf(float(actor["max_stamina"]), float(actor["stamina"]) + 10.0 * dt)
			BRTypes.OBJ_GEYSER:
				if d_sq <= 1296.0 and float(obj["cooldown"]) <= 0.0: # 36^2
					obj["cooldown"] = 3.2
					state_version += 1
					var dir: Vector2 = (actor["vel"] as Vector2).normalized()
					if dir.length_squared() < 0.04:
						dir = Vector2(cos(float(actor["aim"])), sin(float(actor["aim"])))
					actor["knock_vel"] = dir * 680.0
					sim.fx_occurred.emit("ring", opos, dir, 68.0, "#7cf7ff", int(actor["id"]), str(actor["animal"]))
					sim.dmg_occurred.emit(apos + Vector2(0, -24), 0, "LAUNCH!", "#7cf7ff", int(actor["id"]))
			BRTypes.OBJ_BERRY:
				if d_sq <= 1156.0 and float(obj["cooldown"]) <= 0.0: # 34^2
					obj["cooldown"] = 14.0
					state_version += 1
					actor["hp"] = minf(float(actor["max_hp"]), float(actor["hp"]) + 28.0)
					actor["stamina"] = minf(float(actor["max_stamina"]), float(actor["stamina"]) + 40.0)
					sim.fx_occurred.emit("pickup", opos, Vector2.UP, 42.0, "#49e368", int(actor["id"]), str(actor["animal"]))
					sim.dmg_occurred.emit(apos + Vector2(0, -24), 0, "+28 HP", "#49e368", int(actor["id"]))

func serialize_nearby(center: Vector2, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	grid.query_radius(center, radius, _buf)
	for idx in _buf:
		if idx < 0 or idx >= items.size():
			continue
		var obj: Dictionary = items[idx]
		if not bool(obj["active"]):
			continue
		var p: Vector2 = obj["pos"] as Vector2
		var ready_flag: int = 1 if float(obj["cooldown"]) <= 0.0 else 0
		var hp_pct: int = int(round(clampf(float(obj["hp"]) / maxf(1.0, float(obj["max_hp"])), 0.0, 1.0) * 100.0))
		out.append(int(obj["id"]))
		out.append(int(obj["kind"]))
		out.append(int(round(p.x)))
		out.append(int(round(p.y)))
		out.append(ready_flag)
		out.append(hp_pct)
	return out
