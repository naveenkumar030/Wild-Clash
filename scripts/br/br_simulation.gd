class_name BRSimulation
extends RefCounted

# Pure headless 50-player top-down Animal Battle Royale simulation.
# Runs identically in Solo mode, Listen Host, and Dedicated Headless Server.

signal kill_occurred(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int)
signal fx_occurred(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String)
signal dmg_occurred(pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int)
signal match_ended(summary: Dictionary)

var world: BRWorldConfig = null
var interactables := BRInteractiveObjects.new()
var actor_grid := SpatialGrid.new(160.0)
var pickup_grid := SpatialGrid.new(140.0)

# Dynamic weather state (server-authoritative)
var weather_id: String = "clear"
var weather_timer: float = 28.0
var weather_wind_dir := Vector2(1.0, 0.25).normalized()

# actor_id -> Dictionary (typed field conventions kept compact & fast)
var actors: Array[Dictionary] = []
var actor_by_id: Dictionary = {} # actor_id -> index in actors
var peer_to_actor: Dictionary = {} # peer_id -> actor_id

var pickups: Array[Dictionary] = []
var _pickups_dirty: bool = true
var _pickups_version: int = 1
var _pickup_near_mask := PackedByteArray() # 128x128 occupancy mask (16 KB) for O(1) skip
var _pickup_mask_inv: float = 128.0 / BRTypes.WORLD_SIZE
var _known_names: Dictionary = {} # viewer_actor_id -> {actor_id: true}
var _viewer_sync: Dictionary = {} # viewer_actor_id -> {p_ver, o_ver, p_pos, o_pos, p_t, o_t}
var _next_pickup_id: int = 1
var _query_buf: Array[int] = []
var _query_buf2: Array[int] = []

var match_time: float = 0.0
var match_active: bool = false
var alive_count: int = 0
var queue_size: int = BRTypes.QUEUE_SOLO
var alive_teams: int = 0
var duel_mode: bool = false
var _zone_phases: Array[Array] = BRTypes.ZONE_PHASES
var _team_spawn_centers: Dictionary = {} # team_id -> Vector2

# Safe Zone (storm circle)
var zone_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var zone_radius: float = 1620.0
var zone_start_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var zone_start_radius: float = 1620.0
var next_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var next_radius: float = 1150.0
var zone_phase_idx: int = 0
var zone_timer: float = 18.0
var zone_shrinking: bool = false
var zone_dps: float = 2.5

var _rng := RandomNumberGenerator.new()
var _placement_order: Array[Dictionary] = [] # eliminated actors in reverse order

# Bitflags synced in snapshots
const FLAG_ALIVE: int = 1
const FLAG_BUSH: int = 2
const FLAG_AIR: int = 4
const FLAG_SHIELD_BUBBLE: int = 8
const FLAG_FRENZY: int = 16
const FLAG_HASTE: int = 32
const FLAG_SLOWED: int = 64
const FLAG_STUNNED: int = 128
const FLAG_CHARGING: int = 256
const FLAG_BOT: int = 512

func setup_match(p_world: BRWorldConfig, human_profiles: Dictionary, fill_with_bots: bool, seed_val: int, p_queue_size: int = BRTypes.QUEUE_SOLO, p_duel_mode: bool = false) -> void:
	world = p_world
	duel_mode = p_duel_mode
	queue_size = BRTypes.QUEUE_SOLO if duel_mode else (p_queue_size if (p_queue_size in [1, 2, 4]) else BRTypes.QUEUE_SOLO)
	_zone_phases = BRTypes.DUEL_ZONE_PHASES if duel_mode else BRTypes.ZONE_PHASES
	_rng.seed = seed_val + 917
	actors.clear()
	actor_by_id.clear()
	peer_to_actor.clear()
	pickups.clear()
	_pickups_dirty = true
	_pickups_version += 1
	_known_names.clear()
	_viewer_sync.clear()
	_team_spawn_centers.clear()
	_placement_order.clear()
	_next_pickup_id = 1
	match_time = 0.0
	match_active = true

	# Configure safe zone phases (tight arena for 1v1 Duel, full island for 50p BR)
	var half: float = world.world_size * 0.5
	var w_c: Vector2 = _find_duel_center(Vector2(half, half)) if duel_mode else Vector2(half, half)
	zone_center = w_c
	zone_radius = BRTypes.DUEL_INITIAL_RADIUS if duel_mode else (world.world_size * 0.53)
	zone_start_center = zone_center
	zone_start_radius = zone_radius
	zone_phase_idx = 0
	zone_shrinking = false
	var first_p: Array = _zone_phases[0]
	zone_timer = float(first_p[0])
	next_radius = float(first_p[2])
	zone_dps = float(first_p[3])
	next_center = zone_center if duel_mode else _pick_next_center(zone_center, zone_radius, next_radius)

	# Initialize dynamic weather from biome weather pool
	weather_id = "clear"
	weather_timer = _rng.randf_range(22.0, 32.0)
	var wa: float = _rng.randf_range(0.0, TAU)
	weather_wind_dir = Vector2(cos(wa), sin(wa))

	# Initialize interactive environmental objects
	interactables.reset_from_world(world)

	# Build roster: humans first, then bots up to MAX_PLAYERS.
	var roster: Array[Dictionary] = []
	for pid in human_profiles.keys():
		var prof: Dictionary = human_profiles[pid]
		roster.append({
			"peer_id": int(pid),
			"is_bot": false,
			"name": str(prof.get("name", "Player")),
			"animal": str(prof.get("animal", "lion")),
			"armor_tier": clampi(int(prof.get("armor_tier", 0)), 0, 6),
			"skin_idx": clampi(int(prof.get("skin_idx", 0)), 0, SkinRegistry.SKIN_ORDER.size() - 1),
			"actor_id": int(prof.get("actor_id", roster.size() + 1)),
		})
	var next_id: int = roster.size() + 1
	var bot_count: int = (BRTypes.MAX_PLAYERS - roster.size()) if fill_with_bots else 0
	for bi in bot_count:
		var ak: String = AnimalRegistry.ORDER[_rng.randi() % AnimalRegistry.ORDER.size()]
		var bname: String = BRTypes.BOT_NAMES[bi % BRTypes.BOT_NAMES.size()]
		if bi >= BRTypes.BOT_NAMES.size():
			bname += str(bi)
		roster.append({
			"peer_id": 0,
			"is_bot": true,
			"name": bname,
			"animal": ak,
			"armor_tier": _rng.randi_range(0, 3),
			"skin_idx": _rng.randi() % mini(4, SkinRegistry.SKIN_ORDER.size()),
			"actor_id": next_id,
		})
		next_id += 1

	var total: int = roster.size()
	var total_teams: int = maxi(1, int(ceil(float(total) / float(queue_size))))
	for ti in total_teams:
		_team_spawn_centers[ti + 1] = world.get_spawn_point(ti, total_teams, _rng)

	for i in total:
		var entry: Dictionary = roster[i]
		var def: AnimalAbilityDef = AnimalRegistry.get_def(str(entry["animal"]))
		var team_id: int = (i / queue_size) + 1
		var spawn_pos: Vector2
		var spawn_aim: float = _rng.randf_range(0.0, TAU)
		if duel_mode:
			var side_sign: float = -1.0 if (i % 2 == 0) else 1.0
			spawn_pos = world.resolve_obstacle_push(zone_center + Vector2(side_sign * BRTypes.DUEL_SPAWN_OFFSET, 0.0), def.body_radius)
			spawn_aim = 0.0 if side_sign < 0.0 else PI
		else:
			var t_center: Vector2 = _team_spawn_centers.get(team_id, world.get_spawn_point(i, total, _rng))
			spawn_pos = t_center if queue_size == 1 else world.resolve_obstacle_push(t_center + Vector2(_rng.randf_range(-52.0, 52.0), _rng.randf_range(-52.0, 52.0)), def.body_radius)
		var aid: int = int(entry["actor_id"])
		var a: Dictionary = {
			"id": aid,
			"peer_id": int(entry["peer_id"]),
			"is_bot": bool(entry["is_bot"]),
			"team_id": team_id,
			"name": str(entry["name"]),
			"animal": def.id,
			"def": def,
			"animal_idx": AnimalRegistry.ORDER.find(def.id),
			"armor_tier": int(entry["armor_tier"]),
			"skin_idx": int(entry["skin_idx"]),
			"pos": spawn_pos,
			"vel": Vector2.ZERO,
			"knock_vel": Vector2.ZERO,
			"aim": spawn_aim,
			"radius": def.body_radius,
			"alive": true,
			"hp": def.max_hp,
			"max_hp": def.max_hp,
			"stamina": def.max_stamina,
			"max_stamina": def.max_stamina,
			"stam_delay": 0.0,
			"shield": 0.0,
			"max_shield": 90.0,
			"power_mult": 1.0,
			"speed_mult": 1.0,
			"evo_stage": 0,
			"xp": 0.0,
			"kills": 0,
			"dmg_dealt": 0.0,
			"crates_broken": 0,
			"hidden_found": 0,
			"evos_done": 0,
			"placement": total_teams,
			# Cooldowns & timers
			"atk_cd": 0.0,
			"lunge_t": 0.0,
			"ab_cd": 0.0,
			"dash_cd": 0.0,
			"dash_t": 0.0,
			"dash_dir": Vector2.RIGHT,
			"charge_t": 0.0,
			"charge_dir": Vector2.RIGHT,
			"charge_hit": {},
			"air_t": 0.0,
			"air_start": spawn_pos,
			"air_target": spawn_pos,
			"stun_t": 0.0,
			"slow_t": 0.0,
			"frenzy_t": 0.0,
			"haste_t": 0.0,
			"wool_t": 0.0,
			"in_bush": false,
			"was_in_bush": false,
			"ambush_ready": false,
			"reveal_t": 0.0,
			"storm_tick": 0.0,
			"lava_tick": 0.0,
			"terrain": BRTypes.TERRAIN_NORMAL,
			"ice_vel": Vector2.ZERO,
			"discovered": {},
			# Input buffer
			"in_move": Vector2.ZERO,
			"in_aim": 0.0,
			"in_attack": false,
			"in_ability": false,
			"in_dash": false,
			# AI brain state
			"ai_t": _rng.randf_range(0.0, 0.35),
			"ai_target_pos": spawn_pos,
			"ai_strafe": 1.0 if _rng.randf() < 0.5 else -1.0,
			"last_attacker_id": -1,
			"last_attacker_name": "STORM",
			"last_weapon": "CLAW",
		}
		actor_by_id[aid] = actors.size()
		if int(entry["peer_id"]) > 0:
			peer_to_actor[int(entry["peer_id"])] = aid
		actors.append(a)

	alive_count = actors.size()
	alive_teams = _count_alive_teams()
	if duel_mode:
		_spawn_duel_loot()
	else:
		var loot_cnt: int = world.map_def.loot_count if world.map_def != null else 150
		_spawn_initial_loot(loot_cnt)
	_rebuild_grids()

func _find_duel_center(preferred: Vector2) -> Vector2:
	if world == null or not world.is_in_liquid(preferred, 110.0):
		return preferred
	for ring_r in [180.0, 320.0, 480.0, 660.0]:
		for step_i in 12:
			var ang: float = float(step_i) * TAU / 12.0
			var cand: Vector2 = preferred + Vector2(cos(ang), sin(ang)) * ring_r
			if not world.is_in_liquid(cand, 90.0):
				return cand
	return preferred

func _spawn_duel_loot() -> void:
	# Fair symmetric loot ring inside the 1v1 duel arena
	var kinds: Array[int] = [
		BRTypes.PICKUP_HEAL, BRTypes.PICKUP_SHIELD, BRTypes.PICKUP_POWER,
		BRTypes.PICKUP_XP, BRTypes.PICKUP_STAMINA, BRTypes.PICKUP_SPEED,
	]
	for i in kinds.size():
		var ang: float = (float(i) / float(kinds.size())) * TAU + 0.35
		var p: Vector2 = zone_center + Vector2(cos(ang), sin(ang)) * 165.0
		spawn_pickup_at(kinds[i], p)

func freeze_actor(actor_id: int) -> void:
	if not actor_by_id.has(actor_id):
		return
	var a: Dictionary = actors[int(actor_by_id[actor_id])]
	a["in_move"] = Vector2.ZERO
	a["in_attack"] = false
	a["in_ability"] = false
	a["in_dash"] = false

func rebind_peer(old_peer_id: int, new_peer_id: int, actor_id: int) -> void:
	if old_peer_id > 0:
		peer_to_actor.erase(old_peer_id)
	if actor_by_id.has(actor_id):
		var a: Dictionary = actors[int(actor_by_id[actor_id])]
		a["peer_id"] = new_peer_id
		peer_to_actor[new_peer_id] = actor_id
	_known_names.erase(actor_id)
	_viewer_sync.erase(actor_id)

func force_forfeit(loser_actor_id: int, reason: String = "FORFEIT") -> void:
	if not match_active or not actor_by_id.has(loser_actor_id):
		return
	var loser: Dictionary = actors[int(actor_by_id[loser_actor_id])]
	if bool(loser["alive"]):
		_eliminate_actor(loser, -1, reason, reason)
	if alive_teams <= 1 and match_active:
		_finish_match()

func _count_alive_teams() -> int:
	var seen: Dictionary = {}
	for a in actors:
		if bool(a["alive"]):
			seen[int(a["team_id"])] = true
	return seen.size()

func _pick_next_center(cur_c: Vector2, cur_r: float, nxt_r: float) -> Vector2:
	var ws: float = world.world_size if world != null else BRTypes.WORLD_SIZE
	var half: float = ws * 0.5
	var max_shift: float = maxf(0.0, (cur_r - nxt_r) * 0.55)
	for _try in 8:
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(0.0, max_shift)
		var p: Vector2 = cur_c + Vector2(cos(ang), sin(ang)) * dist
		var margin: float = nxt_r + 120.0
		p.x = clampf(p.x, minf(half, margin), maxf(half, ws - margin))
		p.y = clampf(p.y, minf(half, margin), maxf(half, ws - margin))
		if world == null or not world.is_in_lava(p, 40.0):
			return p
	return cur_c

func _spawn_initial_loot(count: int) -> void:
	var ws: float = world.world_size
	var center := Vector2(ws * 0.5, ws * 0.5)
	# Rich guaranteed loot clusters inside named POIs & secret hidden locations!
	for poi in world.loot_locations:
		for _k in 5:
			var p: Vector2 = world.resolve_obstacle_push((poi["pos"] as Vector2) + Vector2(_rng.randf_range(-95, 95), _rng.randf_range(-95, 95)), 18.0)
			_spawn_pickup(_rng.randi_range(0, 5), p)
	for hl in world.hidden_locations:
		for _k in 4:
			var p: Vector2 = world.resolve_obstacle_push((hl["pos"] as Vector2) + Vector2(_rng.randf_range(-56, 56), _rng.randf_range(-56, 56)), 18.0)
			_spawn_pickup([BRTypes.PICKUP_SHIELD, BRTypes.PICKUP_POWER, BRTypes.PICKUP_XP, BRTypes.PICKUP_HEAL][_rng.randi() % 4], p)
	for _i in count:
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = sqrt(_rng.randf()) * (ws * 0.45)
		var pos: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		if world.is_in_liquid(pos, 22.0):
			continue
		pos = world.resolve_obstacle_push(pos, 18.0)
		var roll: float = _rng.randf()
		var kind: int = BRTypes.PICKUP_XP
		if roll < 0.24: kind = BRTypes.PICKUP_HEAL
		elif roll < 0.42: kind = BRTypes.PICKUP_SHIELD
		elif roll < 0.68: kind = BRTypes.PICKUP_XP
		elif roll < 0.80: kind = BRTypes.PICKUP_STAMINA
		elif roll < 0.90: kind = BRTypes.PICKUP_POWER
		else: kind = BRTypes.PICKUP_SPEED
		_spawn_pickup(kind, pos)

func spawn_pickup_at(kind: int, pos: Vector2) -> void:
	_spawn_pickup(kind, world.resolve_obstacle_push(pos, 18.0))

func _spawn_pickup(kind: int, pos: Vector2) -> void:
	pickups.append({"id": _next_pickup_id, "kind": kind, "pos": pos})
	_next_pickup_id += 1
	_pickups_dirty = true
	_pickups_version += 1

func apply_peer_input(peer_id: int, move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if not peer_to_actor.has(peer_id):
		return
	var aid: int = int(peer_to_actor[peer_id])
	apply_actor_input(aid, move_vec, aim_ang, want_attack, want_ability, want_dash)

func apply_actor_input(actor_id: int, move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if not actor_by_id.has(actor_id):
		return
	var a: Dictionary = actors[int(actor_by_id[actor_id])]
	if not bool(a["alive"]):
		return
	a["in_move"] = move_vec.limit_length(1.0)
	a["in_aim"] = aim_ang
	a["in_attack"] = want_attack
	if want_ability:
		a["in_ability"] = true
	if want_dash:
		a["in_dash"] = true

func _rebuild_grids() -> void:
	actor_grid.clear()
	for a in actors:
		if bool(a["alive"]):
			actor_grid.insert(int(a["id"]), a["pos"] as Vector2)
	if _pickups_dirty:
		_pickups_dirty = false
		pickup_grid.clear()
		var n: int = 128
		var ws: float = world.world_size if world != null else BRTypes.WORLD_SIZE
		_pickup_mask_inv = float(n) / maxf(1.0, ws)
		if _pickup_near_mask.size() != n * n:
			_pickup_near_mask.resize(n * n)
		_pickup_near_mask.fill(0)
		for i in pickups.size():
			var ppos: Vector2 = pickups[i]["pos"] as Vector2
			pickup_grid.insert(i, ppos)
			var gx: int = clampi(int(ppos.x * _pickup_mask_inv), 0, n - 1)
			var gy: int = clampi(int(ppos.y * _pickup_mask_inv), 0, n - 1)
			var x0: int = maxi(0, gx - 2)
			var x1: int = mini(n - 1, gx + 2)
			var y0: int = maxi(0, gy - 2)
			var y1: int = mini(n - 1, gy + 2)
			for my in range(y0, y1 + 1):
				var row_off: int = my * n
				for mx in range(x0, x1 + 1):
					_pickup_near_mask[row_off + mx] = 1

func step(dt: float) -> void:
	if not match_active:
		return
	match_time += dt
	_step_zone(dt)
	_step_weather(dt)
	interactables.step(dt)
	interactables.rebuild_grid()
	_rebuild_grids()

	# 1. Update AI bots & step every alive actor
	for a in actors:
		if not bool(a["alive"]):
			continue
		if bool(a["is_bot"]):
			_step_bot_ai(a, dt)
		_step_actor(a, dt)
		interactables.apply_proximity_effects(self, a, dt)

	# 2. Check pickups (after movement)
	_step_pickups()

	# 3. Light pairwise actor separation via SpatialGrid (never O(n^2)!)
	_step_actor_separation()

	# 4. Victory check (alive teams for Solo/Duo/Squad!)
	if alive_teams <= 1 and match_active:
		_finish_match()

func _step_weather(dt: float) -> void:
	weather_timer -= dt
	if weather_timer <= 0.0:
		weather_timer = _rng.randf_range(24.0, 38.0)
		if world != null and world.map_def != null and not world.map_def.weather_pool.is_empty():
			var pool: PackedStringArray = world.map_def.weather_pool
			weather_id = pool[_rng.randi() % pool.size()]
		else:
			weather_id = "clear"
		var wa: float = _rng.randf_range(0.0, TAU)
		weather_wind_dir = Vector2(cos(wa), sin(wa))

func _step_zone(dt: float) -> void:
	if zone_phase_idx >= _zone_phases.size():
		return
	var phase: Array = _zone_phases[zone_phase_idx]
	zone_dps = float(phase[3])
	zone_timer -= dt
	if zone_shrinking:
		var dur: float = maxf(0.1, float(phase[1]))
		var prog: float = clampf(1.0 - zone_timer / dur, 0.0, 1.0)
		zone_center = zone_start_center.lerp(next_center, prog)
		zone_radius = lerpf(zone_start_radius, next_radius, prog)
		if zone_timer <= 0.0:
			zone_center = next_center
			zone_radius = next_radius
			zone_shrinking = false
			zone_phase_idx += 1
			if zone_phase_idx < _zone_phases.size():
				var nxt_p: Array = _zone_phases[zone_phase_idx]
				zone_start_center = zone_center
				zone_start_radius = zone_radius
				next_radius = float(nxt_p[2])
				next_center = zone_center if duel_mode else _pick_next_center(zone_center, zone_radius, next_radius)
				zone_timer = float(nxt_p[0])
	else:
		if zone_timer <= 0.0:
			zone_shrinking = true
			zone_start_center = zone_center
			zone_start_radius = zone_radius
			zone_timer = float(phase[1])

func _step_actor(a: Dictionary, dt: float) -> void:
	var def: AnimalAbilityDef = a["def"] as AnimalAbilityDef
	a["atk_cd"] = maxf(0.0, float(a["atk_cd"]) - dt)
	a["lunge_t"] = maxf(0.0, float(a["lunge_t"]) - dt)
	a["ab_cd"] = maxf(0.0, float(a["ab_cd"]) - dt)
	a["dash_cd"] = maxf(0.0, float(a["dash_cd"]) - dt)
	a["stam_delay"] = maxf(0.0, float(a["stam_delay"]) - dt)
	a["stun_t"] = maxf(0.0, float(a["stun_t"]) - dt)
	a["slow_t"] = maxf(0.0, float(a["slow_t"]) - dt)
	a["frenzy_t"] = maxf(0.0, float(a["frenzy_t"]) - dt)
	a["haste_t"] = maxf(0.0, float(a["haste_t"]) - dt)
	a["wool_t"] = maxf(0.0, float(a["wool_t"]) - dt)
	a["reveal_t"] = maxf(0.0, float(a["reveal_t"]) - dt)

	var pos: Vector2 = a["pos"] as Vector2
	var terrain: int = world.get_terrain_at(pos)
	a["terrain"] = terrain
	var in_water: bool = (terrain == BRTypes.TERRAIN_WATER)
	var in_lava: bool = (terrain == BRTypes.TERRAIN_LAVA)
	var in_mud_or_sand: bool = (terrain == BRTypes.TERRAIN_MUD or terrain == BRTypes.TERRAIN_QUICKSAND)
	var on_ice: bool = (terrain == BRTypes.TERRAIN_ICE)
	var in_bush: bool = world.is_in_bush(pos)
	var hidden_loc: Dictionary = world.find_hidden_at(pos)
	var in_hidden: bool = not hidden_loc.is_empty()
	if in_hidden and not bool(a["is_bot"]):
		var hid: int = int(hidden_loc["id"])
		if not (a["discovered"] as Dictionary).has(hid):
			(a["discovered"] as Dictionary)[hid] = true
			a["hidden_found"] = int(a["hidden_found"]) + 1
			dmg_occurred.emit(pos + Vector2(0, -38), 0, "FOUND: " + str(hidden_loc["name"]).to_upper(), "#7cf7ff", int(a["id"]))
			_grant_xp(a, 18.0)

	a["was_in_bush"] = bool(a["in_bush"])
	a["in_bush"] = (in_bush or in_hidden) and float(a["reveal_t"]) <= 0.0 and float(a["air_t"]) <= 0.0

	# Passive: Tiger ambush charge when entering/leaving tall grass or secret caves
	if def.id == "tiger":
		if in_bush or in_hidden:
			a["ambush_ready"] = true
	# Passive: Croc heals steadily inside water or during rain/monsoon
	if def.id == "croc" and (in_water or weather_id == "rain" or weather_id == "monsoon"):
		a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + (5.5 if in_water else 1.8) * dt)

	# Airborne Eagle Sky Dive state
	if float(a["air_t"]) > 0.0:
		a["air_t"] = maxf(0.0, float(a["air_t"]) - dt)
		var prog: float = clampf(1.0 - float(a["air_t"]) / maxf(0.05, def.ability_duration), 0.0, 1.0)
		var new_p: Vector2 = (a["air_start"] as Vector2).lerp(a["air_target"] as Vector2, prog)
		a["pos"] = Vector2(clampf(new_p.x, 40.0, BRTypes.WORLD_SIZE - 40.0), clampf(new_p.y, 40.0, BRTypes.WORLD_SIZE - 40.0))
		if float(a["air_t"]) <= 0.0:
			a["pos"] = world.resolve_obstacle_push(a["pos"] as Vector2, float(a["radius"]))
			_eagle_slam_impact(a, def)
		return

	# Active Rhino Horn Stampede charge or Tiger Pounce lunge
	if float(a["charge_t"]) > 0.0:
		a["charge_t"] = maxf(0.0, float(a["charge_t"]) - dt)
		var ch_spd: float = 540.0 if def.id == "rhino" else 760.0
		var next_pos: Vector2 = pos + (a["charge_dir"] as Vector2) * ch_spd * dt
		a["pos"] = world.resolve_obstacle_push(next_pos, float(a["radius"]))
		a["vel"] = (a["charge_dir"] as Vector2) * ch_spd
		_check_charge_hits(a, def)
		return

	# Aim
	a["aim"] = float(a["in_aim"])

	# Actions (blocked while stunned; gated by stamina!)
	if float(a["stun_t"]) <= 0.0:
		if bool(a["in_dash"]) and float(a["dash_cd"]) <= 0.0:
			a["in_dash"] = false
			if CombatMath.can_spend_stamina(float(a["stamina"]), def.dash_stamina_cost):
				a["stamina"] = float(a["stamina"]) - def.dash_stamina_cost
				a["stam_delay"] = CombatMath.STAMINA_REGEN_DELAY
				var ddir: Vector2 = a["in_move"] as Vector2
				if ddir.length_squared() < 0.04:
					ddir = Vector2(cos(float(a["aim"])), sin(float(a["aim"])))
				a["dash_dir"] = ddir.normalized()
				a["dash_t"] = 0.16
				a["dash_cd"] = def.dash_cd * def.get_stage_cd_mult(int(a["evo_stage"]))
				a["reveal_t"] = maxf(float(a["reveal_t"]), 0.35)
				fx_occurred.emit("dash", pos, a["dash_dir"], float(a["radius"]) * 1.4, "#e8fff0", int(a["id"]), def.id)
			elif not bool(a["is_bot"]):
				dmg_occurred.emit(pos + Vector2(0, -24), 0, "LOW STAM", "#ff8a65", int(a["id"]))
		else:
			a["in_dash"] = false

		if bool(a["in_ability"]) and float(a["ab_cd"]) <= 0.0:
			a["in_ability"] = false
			if CombatMath.can_spend_stamina(float(a["stamina"]), def.ability_stamina_cost):
				_trigger_ability(a, def)
			elif not bool(a["is_bot"]):
				dmg_occurred.emit(pos + Vector2(0, -24), 0, "LOW STAM", "#ff8a65", int(a["id"]))
		else:
			a["in_ability"] = false

		if bool(a["in_attack"]) and float(a["atk_cd"]) <= 0.0:
			if CombatMath.can_spend_stamina(float(a["stamina"]), def.attack_stamina_cost):
				_trigger_attack(a, def)
			elif not bool(a["is_bot"]):
				dmg_occurred.emit(pos + Vector2(0, -24), 0, "LOW STAM", "#ff8a65", int(a["id"]))

	# Movement speed calculation with terrain + buffs + passives + evolution stage + weather
	var w_def: Dictionary = BRTypes.WEATHER_DEFS.get(weather_id, BRTypes.WEATHER_DEFS["clear"])
	var spd: float = def.base_speed * float(a["speed_mult"]) * def.get_stage_spd_mult(int(a["evo_stage"]))
	if float(a["frenzy_t"]) > 0.0: spd *= 1.25
	if float(a["haste_t"]) > 0.0: spd *= 1.42
	if float(a["wool_t"]) > 0.0: spd *= 1.20
	if float(a["slow_t"]) > 0.0: spd *= 0.62
	if in_water:
		if def.id == "croc": spd *= 1.40
		elif def.id != "eagle": spd *= 0.68
	elif in_mud_or_sand:
		if def.id == "croc": spd *= 1.20
		elif def.id != "eagle": spd *= 0.62
	elif on_ice and def.id != "eagle":
		spd *= 1.18
	elif terrain == BRTypes.TERRAIN_ASH and def.id != "eagle":
		spd *= 0.92
	if def.id == "deer" and world.is_near_bush(pos, 60.0):
		spd *= 1.16

	# Stamina regeneration (faster when stationary; slowed if exhausted or during heatwave/sandstorm)
	var is_moving: bool = (a["in_move"] as Vector2).length_squared() > 0.04
	var w_stam_rate: float = def.stamina_regen * float(w_def["stam_mult"])
	a["stamina"] = CombatMath.step_stamina(float(a["stamina"]), float(a["max_stamina"]), w_stam_rate, float(a["stam_delay"]), is_moving, dt)

	var desired_v: Vector2 = Vector2.ZERO if float(a["stun_t"]) > 0.0 else (a["in_move"] as Vector2) * spd
	# Slippery momentum on Snow Mountain ICE terrain!
	if on_ice and def.id != "eagle":
		var ice_v: Vector2 = (a["ice_vel"] as Vector2).lerp(desired_v, minf(1.0, dt * 2.4))
		a["ice_vel"] = ice_v
		desired_v = ice_v
	else:
		a["ice_vel"] = desired_v

	var move_v: Vector2 = desired_v
	if float(a["dash_t"]) > 0.0:
		a["dash_t"] = maxf(0.0, float(a["dash_t"]) - dt)
		var dash_spd: float = def.dash_distance / 0.16
		move_v = (a["dash_dir"] as Vector2) * dash_spd

	# Subtle weather crosswind push (ignored while airborne/dashing)
	var wind_v: Vector2 = Vector2.ZERO if def.id == "eagle" else weather_wind_dir * float(w_def["wind"])

	var knock_v: Vector2 = a["knock_vel"] as Vector2
	knock_v = knock_v * pow(0.002, dt)
	if knock_v.length_squared() < 16.0:
		knock_v = Vector2.ZERO
	a["knock_vel"] = knock_v

	var total_v: Vector2 = move_v + knock_v + wind_v
	a["vel"] = total_v
	a["pos"] = world.resolve_obstacle_push(pos + total_v * dt, float(a["radius"]))

	# Lava burn DPS (Eagles soar above lava safely!)
	if in_lava and def.id != "eagle":
		a["lava_tick"] = float(a["lava_tick"]) - dt
		if float(a["lava_tick"]) <= 0.0:
			a["lava_tick"] = 0.5
			_apply_damage(a, 7.0, -1, "LAVA", "LAVA", Vector2.ZERO, true)
			dmg_occurred.emit((a["pos"] as Vector2) + Vector2(0, -24), 7, "BURN", "#ff6b2b", int(a["id"]))
	else:
		a["lava_tick"] = 0.25

	# Storm damage outside safe circle
	var dist_z: float = (a["pos"] as Vector2).distance_to(zone_center)
	if dist_z > zone_radius:
		a["storm_tick"] = float(a["storm_tick"]) - dt
		if float(a["storm_tick"]) <= 0.0:
			a["storm_tick"] = 0.6
			_apply_damage(a, zone_dps * 0.6, -1, "STORM", "STORM", Vector2.ZERO, true)
	else:
		a["storm_tick"] = 0.2

func _trigger_attack(a: Dictionary, def: AnimalAbilityDef) -> void:
	var evo_stage: int = int(a["evo_stage"])
	a["stamina"] = maxf(0.0, float(a["stamina"]) - def.attack_stamina_cost)
	a["stam_delay"] = CombatMath.STAMINA_REGEN_DELAY
	a["atk_cd"] = def.attack_cd * def.get_stage_cd_mult(evo_stage)
	a["lunge_t"] = 0.16
	a["reveal_t"] = 0.85
	var pos: Vector2 = a["pos"] as Vector2
	var aim: float = float(a["aim"])
	var dir := Vector2(cos(aim), sin(aim))
	var is_ambush: bool = false
	if def.id == "tiger" and bool(a["ambush_ready"]):
		is_ambush = true
		a["ambush_ready"] = false

	var fx_kind: String = "slash_" + def.attack_style
	fx_occurred.emit(fx_kind, pos + dir * 28.0, dir, def.attack_range, "#ffe25a" if is_ambush else def.accent_color.to_html(false), int(a["id"]), def.id)

	# Check hits against breakable crates & explosive barrels!
	interactables.apply_hit_in_cone(self, a, pos, dir, def.attack_range, def.attack_arc_cos, def.attack_damage * float(a["power_mult"]))

	# Query nearby targets via SpatialGrid (O(k)!) & evaluate strengths/weaknesses via CombatMath
	actor_grid.query_radius(pos + dir * 24.0, def.attack_range + 30.0, _query_buf)
	var hit_any: bool = false
	var my_team: int = int(a["team_id"])
	for tid in _query_buf:
		if tid == int(a["id"]) or not actor_by_id.has(tid):
			continue
		var t: Dictionary = actors[int(actor_by_id[tid])]
		if not bool(t["alive"]) or float(t["air_t"]) > 0.0 or int(t["team_id"]) == my_team:
			continue
		var tpos: Vector2 = t["pos"] as Vector2
		if not CombatMath.is_in_attack_cone(pos, dir, tpos, float(t["radius"]), def.attack_range, def.attack_arc_cos):
			continue
		var tdef: AnimalAbilityDef = t["def"] as AnimalAbilityDef
		var dmg_res: Dictionary = CombatMath.compute_attack_damage(
			def, tdef, evo_stage, float(a["power_mult"]),
			float(a["hp"]) / maxf(1.0, float(a["max_hp"])),
			float(a["frenzy_t"]) > 0.0, is_ambush, int(t["armor_tier"]), false
		)
		var push_d: Vector2 = (tpos - pos).normalized() if (tpos - pos).length_squared() > 0.1 else dir
		var dmg_tag: String = str(dmg_res["tag"])
		var pop_col: String = "#ffe25a" if (bool(dmg_res["is_crit"]) or bool(dmg_res["is_strong"])) else ("#9fb2c2" if bool(dmg_res["is_resist"]) else "#fff8e7")
		_apply_damage(t, float(dmg_res["damage"]), int(a["id"]), str(a["name"]), dmg_tag if not dmg_tag.is_empty() else def.display_name.to_upper(), push_d * 180.0, false, true)
		dmg_occurred.emit(tpos + Vector2(0, -26), int(round(float(dmg_res["damage"]))), dmg_tag, pop_col, int(t["id"]))
		hit_any = true
	if hit_any:
		_grant_xp(a, 5.0)

func apply_aoe_damage(a: Dictionary, center: Vector2, radius: float, raw_dmg: float, weapon_tag: String, knock_mag: float, slow_dur: float, stun_dur: float) -> float:
	var aid: int = int(a["id"])
	var my_team: int = int(a["team_id"])
	var def: AnimalAbilityDef = a["def"] as AnimalAbilityDef
	var total_dealt: float = 0.0
	actor_grid.query_radius(center, radius + 30.0, _query_buf)
	for tid in _query_buf:
		if tid == aid or not actor_by_id.has(tid):
			continue
		var t: Dictionary = actors[int(actor_by_id[tid])]
		if not bool(t["alive"]) or float(t["air_t"]) > 0.0 or int(t["team_id"]) == my_team:
			continue
		var delta_p: Vector2 = (t["pos"] as Vector2) - center
		if delta_p.length() <= radius + float(t["radius"]):
			var tdef: AnimalAbilityDef = t["def"] as AnimalAbilityDef
			var mm: float = CombatMath.get_matchup_mult(def, tdef)
			var push_d: Vector2 = delta_p.normalized() if delta_p.length_squared() > 0.1 else Vector2.RIGHT
			var dealt: float = _apply_damage(t, raw_dmg * mm, aid, str(a["name"]), weapon_tag, push_d * knock_mag)
			total_dealt += dealt
			if slow_dur > 0.0:
				t["slow_t"] = maxf(float(t["slow_t"]), slow_dur)
			if stun_dur > 0.0:
				t["stun_t"] = maxf(float(t["stun_t"]), stun_dur)
			var m_tag: String = CombatMath.get_matchup_tag(mm)
			dmg_occurred.emit((t["pos"] as Vector2) + Vector2(0, -28), int(round(dealt)), m_tag if not m_tag.is_empty() else weapon_tag, "#ffe25a" if mm >= 1.2 else ("#9fb2c2" if mm <= 0.86 else "#ffc531"), int(t["id"]))
	return total_dealt

func _trigger_ability(a: Dictionary, def: AnimalAbilityDef) -> void:
	a["stamina"] = maxf(0.0, float(a["stamina"]) - def.ability_stamina_cost)
	a["stam_delay"] = CombatMath.STAMINA_REGEN_DELAY
	a["ab_cd"] = def.ability_cd * def.get_stage_cd_mult(int(a["evo_stage"]))
	a["reveal_t"] = 1.2
	AbilityExecutor.execute_br_ability(self, a, def)

func _check_charge_hits(a: Dictionary, def: AnimalAbilityDef) -> void:
	var pos: Vector2 = a["pos"] as Vector2
	var aid: int = int(a["id"])
	var my_team: int = int(a["team_id"])
	var hit_map: Dictionary = a["charge_hit"]
	actor_grid.query_radius(pos, float(a["radius"]) + 42.0, _query_buf)
	var pwr_scale: float = float(a["power_mult"]) * (1.0 + float(a["evo_stage"]) * 0.16)
	for tid in _query_buf:
		if tid == aid or hit_map.has(tid) or not actor_by_id.has(tid):
			continue
		var t: Dictionary = actors[int(actor_by_id[tid])]
		if not bool(t["alive"]) or float(t["air_t"]) > 0.0 or int(t["team_id"]) == my_team:
			continue
		if pos.distance_to(t["pos"] as Vector2) <= float(a["radius"]) + float(t["radius"]) + 10.0:
			hit_map[tid] = true
			var push_d: Vector2 = (a["charge_dir"] as Vector2)
			var tdef: AnimalAbilityDef = t["def"] as AnimalAbilityDef
			var mm: float = CombatMath.get_matchup_mult(def, tdef)
			var dealt: float = _apply_damage(t, def.ability_power * pwr_scale * mm, aid, str(a["name"]), "STAMPEDE" if def.id == "rhino" else "POUNCE", push_d * 460.0)
			var m_tag: String = CombatMath.get_matchup_tag(mm)
			dmg_occurred.emit((t["pos"] as Vector2) + Vector2(0, -28), int(round(dealt)), m_tag if not m_tag.is_empty() else ("STAMPEDE" if def.id == "rhino" else "POUNCE"), "#ffe25a", int(t["id"]))
			if def.id == "rhino":
				t["stun_t"] = maxf(float(t["stun_t"]), 0.95)
			else:
				t["slow_t"] = maxf(float(t["slow_t"]), 1.2)
			_grant_xp(a, 6.0)

func _eagle_slam_impact(a: Dictionary, def: AnimalAbilityDef) -> void:
	var pos: Vector2 = a["pos"] as Vector2
	var aid: int = int(a["id"])
	var pwr_scale: float = float(a["power_mult"]) * def.get_stage_dmg_mult(int(a["evo_stage"]))
	fx_occurred.emit("ring", pos, Vector2.DOWN, 130.0, "#ffd84d", aid, def.id)
	apply_aoe_damage(a, pos, 125.0, def.ability_power * pwr_scale, "SKY DIVE", 340.0, 1.1, 0.0)

func _apply_damage(target: Dictionary, raw_dmg: float, attacker_id: int, attacker_name: String, weapon_tag: String, knock: Vector2, ignore_shield: bool = false, armor_already_applied: bool = false) -> float:
	if not bool(target["alive"]):
		return 0.0
	var def: AnimalAbilityDef = target["def"] as AnimalAbilityDef
	var dmg: float = raw_dmg
	# Small fair BR armor benefit from shield tier (keeps matches competitive)
	if not ignore_shield and not armor_already_applied and int(target["armor_tier"]) > 0:
		dmg *= CampaignData.armor_damage_mult(mini(2, int(target["armor_tier"]) / 2))
	var dealt: float = dmg
	if not ignore_shield and float(target["shield"]) > 0.0:
		var absorbed: float = minf(float(target["shield"]), dmg)
		target["shield"] = float(target["shield"]) - absorbed
		dmg -= absorbed
	if dmg > 0.0:
		target["hp"] = maxf(0.0, float(target["hp"]) - dmg)
	if knock.length_squared() > 1.0:
		var resist: float = 1.0 - def.knockback_resist
		target["knock_vel"] = (target["knock_vel"] as Vector2) + knock * resist
	if attacker_id > 0:
		target["last_attacker_id"] = attacker_id
		target["last_attacker_name"] = attacker_name
		target["last_weapon"] = weapon_tag
		if actor_by_id.has(attacker_id):
			var att: Dictionary = actors[int(actor_by_id[attacker_id])]
			att["dmg_dealt"] = float(att["dmg_dealt"]) + dealt
	target["reveal_t"] = maxf(float(target["reveal_t"]), 0.65)

	if float(target["hp"]) <= 0.0:
		_eliminate_actor(target, attacker_id, attacker_name, weapon_tag)
	return dealt

func _eliminate_actor(victim: Dictionary, killer_id: int, killer_name: String, weapon_tag: String) -> void:
	if not bool(victim["alive"]):
		return
	victim["alive"] = false
	var v_team: int = int(victim["team_id"])
	var team_still_up: bool = false
	for other in actors:
		if bool(other["alive"]) and int(other["team_id"]) == v_team:
			team_still_up = true
			break
	alive_count = maxi(0, alive_count - 1)
	if not team_still_up:
		var place_rank: int = maxi(1, alive_teams)
		for other in actors:
			if int(other["team_id"]) == v_team:
				other["placement"] = place_rank
		alive_teams = maxi(0, alive_teams - 1)
	else:
		victim["placement"] = alive_teams
	_placement_order.append(victim)

	var vpos: Vector2 = victim["pos"] as Vector2
	# Drop loot burst on elimination
	_spawn_pickup(BRTypes.PICKUP_HEAL, vpos + Vector2(-22, -12))
	_spawn_pickup(BRTypes.PICKUP_XP, vpos + Vector2(22, -10))
	_spawn_pickup(BRTypes.PICKUP_SHIELD, vpos + Vector2(0, 22))

	var real_killer_id: int = killer_id
	var real_killer_name: String = killer_name
	var real_weapon: String = weapon_tag
	if real_killer_id <= 0 and int(victim["last_attacker_id"]) > 0 and weapon_tag == "STORM":
		real_killer_id = int(victim["last_attacker_id"])
		real_killer_name = str(victim["last_attacker_name"])
		real_weapon = "STORM"

	if real_killer_id > 0 and actor_by_id.has(real_killer_id):
		var killer: Dictionary = actors[int(actor_by_id[real_killer_id])]
		killer["kills"] = int(killer["kills"]) + 1
		_grant_xp(killer, 30.0)

	fx_occurred.emit("ko", vpos, Vector2.UP, 64.0, "#ff6b57", int(victim["id"]), str(victim["animal"]))
	kill_occurred.emit(real_killer_name, str(victim["name"]), real_weapon, real_killer_id, int(victim["id"]))

func _grant_xp(a: Dictionary, amt: float) -> void:
	var def: AnimalAbilityDef = a["def"] as AnimalAbilityDef
	var mult: float = 1.35 if def.id == "sheep" else 1.0
	a["xp"] = float(a["xp"]) + amt * mult
	var stage: int = int(a["evo_stage"])
	while stage < 2 and float(a["xp"]) >= def.get_xp_req(stage):
		stage += 1
		a["evo_stage"] = stage
		a["evos_done"] = int(a["evos_done"]) + 1
		var old_max: float = float(a["max_hp"])
		a["max_hp"] = def.get_stage_hp(stage)
		a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + (float(a["max_hp"]) - old_max) + round(float(a["max_hp"]) * 0.22))
		a["max_stamina"] = def.max_stamina + float(stage) * 10.0
		a["stamina"] = float(a["max_stamina"])
		fx_occurred.emit("evo", a["pos"] as Vector2, Vector2.UP, 78.0, "#ffe25a", int(a["id"]), def.id)
		dmg_occurred.emit((a["pos"] as Vector2) + Vector2(0, -34), 0, def.get_stage_name(stage).to_upper() + "!", "#ffe25a", int(a["id"]))

func _step_pickups() -> void:
	if pickups.is_empty():
		return
	var eaten: Dictionary = {}
	var has_mask: bool = (_pickup_near_mask.size() == 16384)
	for a in actors:
		if not bool(a["alive"]) or float(a["air_t"]) > 0.0:
			continue
		var pos: Vector2 = a["pos"] as Vector2
		if has_mask:
			var mgx: int = clampi(int(pos.x * _pickup_mask_inv), 0, 127)
			var mgy: int = clampi(int(pos.y * _pickup_mask_inv), 0, 127)
			if _pickup_near_mask[(mgy << 7) + mgx] == 0:
				continue
		var pr: float = float(a["radius"]) + 24.0
		pickup_grid.query_radius(pos, pr, _query_buf)
		for p_idx in _query_buf:
			if eaten.has(p_idx) or p_idx < 0 or p_idx >= pickups.size():
				continue
			var pk: Dictionary = pickups[p_idx]
			if pos.distance_squared_to(pk["pos"] as Vector2) <= pr * pr:
				eaten[p_idx] = true
				_consume_pickup(a, int(pk["kind"]))
	if not eaten.is_empty():
		var kept: Array[Dictionary] = []
		for i in pickups.size():
			if not eaten.has(i):
				kept.append(pickups[i])
		pickups = kept
		_pickups_dirty = true
		_pickups_version += 1

func _consume_pickup(a: Dictionary, kind: int) -> void:
	var is_sheep: bool = (str(a["animal"]) == "sheep")
	match kind:
		BRTypes.PICKUP_HEAL:
			a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + (44.0 if is_sheep else 32.0))
		BRTypes.PICKUP_SHIELD:
			a["shield"] = minf(float(a["max_shield"]), float(a["shield"]) + (36.0 if is_sheep else 26.0))
		BRTypes.PICKUP_XP:
			_grant_xp(a, 18.0)
		BRTypes.PICKUP_POWER:
			a["power_mult"] = minf(1.8, float(a["power_mult"]) + 0.08)
		BRTypes.PICKUP_SPEED:
			a["speed_mult"] = minf(1.45, float(a["speed_mult"]) + 0.06)
		BRTypes.PICKUP_STAMINA:
			a["stamina"] = minf(float(a["max_stamina"]), float(a["stamina"]) + 48.0)
	fx_occurred.emit("pickup", a["pos"] as Vector2, Vector2.UP, 34.0, BRTypes.PICKUP_COLORS[kind].to_html(false), int(a["id"]), str(a["animal"]))

func _step_actor_separation() -> void:
	for a in actors:
		if not bool(a["alive"]) or float(a["air_t"]) > 0.0:
			continue
		var pos: Vector2 = a["pos"] as Vector2
		var ra: float = float(a["radius"])
		var moved: bool = false
		actor_grid.query_radius(pos, ra * 2.5, _query_buf)
		for tid in _query_buf:
			if tid <= int(a["id"]) or not actor_by_id.has(tid):
				continue
			var b: Dictionary = actors[int(actor_by_id[tid])]
			if not bool(b["alive"]) or float(b["air_t"]) > 0.0:
				continue
			var bp: Vector2 = b["pos"] as Vector2
			var min_d: float = ra + float(b["radius"])
			var dvec: Vector2 = bp - pos
			var dsq: float = dvec.length_squared()
			if dsq > 0.001 and dsq < min_d * min_d:
				var d: float = sqrt(dsq)
				var push: Vector2 = (dvec / d) * (min_d - d) * 0.5
				pos -= push
				moved = true
				b["pos"] = world.resolve_obstacle_push(bp + push, float(b["radius"]))
		if moved:
			a["pos"] = world.resolve_obstacle_push(pos, ra)

func _step_bot_ai(a: Dictionary, dt: float) -> void:
	a["ai_t"] = float(a["ai_t"]) - dt
	var pos: Vector2 = a["pos"] as Vector2
	var def: AnimalAbilityDef = a["def"] as AnimalAbilityDef

	if float(a["ai_t"]) <= 0.0:
		a["ai_t"] = _rng.randf_range(0.18, 0.34)
		var dist_zone_sq: float = pos.distance_squared_to(zone_center)
		a["in_attack"] = false

		# Priority 1: flee storm if outside or near shrinking edge
		if dist_zone_sq > (zone_radius * 0.86) * (zone_radius * 0.86):
			var to_safe: Vector2 = (next_center - pos).normalized()
			a["in_move"] = to_safe
			a["in_aim"] = to_safe.angle()
			if float(a["dash_cd"]) <= 0.0 and dist_zone_sq > (zone_radius * 0.98) * (zone_radius * 0.98):
				a["in_dash"] = true
			return

		# Priority 2: find nearest visible ENEMY (ignore teammates in Duo/Squad!)
		var my_team: int = int(a["team_id"])
		var nearest_e: Variant = null
		var nearest_d_sq: float = 144400.0 # 380^2
		actor_grid.query_radius(pos, 380.0, _query_buf2)
		for tid in _query_buf2:
			if tid == int(a["id"]) or not actor_by_id.has(tid):
				continue
			var t: Dictionary = actors[int(actor_by_id[tid])]
			if not bool(t["alive"]) or int(t["team_id"]) == my_team:
				continue
			var d_sq: float = pos.distance_squared_to(t["pos"] as Vector2)
			if bool(t["in_bush"]) and d_sq > 16900.0: # 130^2
				continue
			if d_sq < nearest_d_sq:
				nearest_d_sq = d_sq
				nearest_e = t

		if nearest_e != null:
			var nearest_d: float = sqrt(nearest_d_sq)
			var e: Dictionary = nearest_e
			var e_def: AnimalAbilityDef = e["def"] as AnimalAbilityDef
			var match_m: float = CombatMath.get_matchup_mult(def, e_def)
			var to_e: Vector2 = (e["pos"] as Vector2) - pos
			var dir_e: Vector2 = to_e.normalized()
			a["in_aim"] = dir_e.angle()
			var hp_ratio: float = float(a["hp"]) / maxf(1.0, float(a["max_hp"]))
			var stam_ratio: float = float(a["stamina"]) / maxf(1.0, float(a["max_stamina"]))
			# Retreat if low HP (earlier if fighting a counter!)
			var flee_hp: float = 0.40 if match_m <= 0.86 else 0.26
			if hp_ratio < flee_hp and def.role != "heavy":
				a["in_move"] = (-dir_e + (next_center - pos).normalized() * 0.35).normalized()
				if float(a["ab_cd"]) <= 0.0 and float(a["stamina"]) >= def.ability_stamina_cost and def.id in ["sheep", "deer", "eagle"]:
					a["in_ability"] = true
				elif float(a["dash_cd"]) <= 0.0 and float(a["stamina"]) >= def.dash_stamina_cost:
					a["in_dash"] = true
			elif stam_ratio < 0.20:
				# Conserve stamina briefly while kiting around enemy range.
				a["in_move"] = dir_e.rotated(PI * 0.6 * float(a["ai_strafe"])) * 0.55
			else:
				if nearest_d <= def.attack_range + float(e["radius"]) + 8.0:
					a["in_attack"] = float(a["stamina"]) >= def.attack_stamina_cost
					a["in_move"] = dir_e.rotated(PI * 0.5 * float(a["ai_strafe"])) * 0.65
				else:
					a["in_move"] = dir_e
				if float(a["ab_cd"]) <= 0.0 and float(a["stamina"]) >= def.ability_stamina_cost and nearest_d <= def.ability_range * 0.9:
					a["in_ability"] = true
			return

		# Priority 3: grab nearby loot pickup (squared distances!)
		var best_p: Variant = null
		var best_pd_sq: float = 78400.0 # 280^2
		pickup_grid.query_radius(pos, 280.0, _query_buf2)
		for p_idx in _query_buf2:
			if p_idx < 0 or p_idx >= pickups.size():
				continue
			var pk: Dictionary = pickups[p_idx]
			var d_sq: float = pos.distance_squared_to(pk["pos"] as Vector2)
			if d_sq < best_pd_sq:
				best_pd_sq = d_sq
				best_p = pk
		if best_p != null:
			var to_p: Vector2 = ((best_p as Dictionary)["pos"] as Vector2) - pos
			a["in_move"] = to_p.normalized()
			a["in_aim"] = to_p.angle()
			return

		# Priority 3b: Duo/Squad regroup near closest alive teammate
		if queue_size > 1:
			var best_mate_p := Vector2.ZERO
			var best_mate_d_sq: float = 1e12
			var found_mate: bool = false
			for m in actors:
				if int(m["id"]) != int(a["id"]) and bool(m["alive"]) and int(m["team_id"]) == int(a["team_id"]):
					var mp: Vector2 = m["pos"] as Vector2
					var md_sq: float = pos.distance_squared_to(mp)
					if md_sq < best_mate_d_sq:
						best_mate_d_sq = md_sq
						best_mate_p = mp
						found_mate = true
			if found_mate and best_mate_d_sq > 48400.0: # > 220px
				var to_m: Vector2 = (best_mate_p - pos).normalized()
				a["in_move"] = to_m * 0.92
				a["in_aim"] = to_m.angle()
				return

		# Priority 4: roam towards next safe zone
		if pos.distance_squared_to(a["ai_target_pos"] as Vector2) < 8100.0 or _rng.randf() < 0.2:
			var ang: float = _rng.randf_range(0.0, TAU)
			var r_lim: float = minf(next_radius * 0.85, zone_radius * 0.78)
			a["ai_target_pos"] = world.resolve_obstacle_push(next_center + Vector2(cos(ang), sin(ang)) * _rng.randf_range(40.0, maxf(80.0, r_lim)), 28.0)
		var dir_r: Vector2 = ((a["ai_target_pos"] as Vector2) - pos).normalized()
		a["in_move"] = dir_r * 0.82
		a["in_aim"] = dir_r.angle()

func _finish_match() -> void:
	match_active = false
	var winning_team: int = -1
	var winner: Dictionary = {}
	for a in actors:
		if bool(a["alive"]):
			winning_team = int(a["team_id"])
			winner = a
			break
	if winning_team > 0:
		for a in actors:
			if int(a["team_id"]) == winning_team:
				a["placement"] = 1
	var top_list: Array[Dictionary] = []
	if not winner.is_empty():
		top_list.append({"id": winner["id"], "name": winner["name"], "animal": winner["animal"], "kills": winner["kills"], "placement": 1, "team_id": winning_team})
	var idx: int = _placement_order.size() - 1
	while idx >= 0 and top_list.size() < 5:
		var p: Dictionary = _placement_order[idx]
		if int(p["id"]) != int(winner.get("id", -1)):
			top_list.append({"id": p["id"], "name": p["name"], "animal": p["animal"], "kills": p["kills"], "placement": p["placement"], "team_id": p["team_id"]})
		idx -= 1
	var results: Array[Dictionary] = []
	for a in actors:
		if not bool(a["is_bot"]):
			results.append({
				"actor_id": int(a["id"]),
				"peer_id": int(a["peer_id"]),
				"name": str(a["name"]),
				"animal": str(a["animal"]),
				"team_id": int(a["team_id"]),
				"placement": int(a["placement"]),
				"kills": int(a["kills"]),
				"damage_dealt": int(round(float(a["dmg_dealt"]))),
				"crates_broken": int(a["crates_broken"]),
				"hidden_found": int(a["hidden_found"]),
				"evolutions": int(a["evos_done"]),
			})
	var summary: Dictionary = {
		"winner_id": int(winner.get("id", -1)),
		"winning_team": winning_team,
		"winner_name": str(winner.get("name", "None")),
		"winner_animal": str(winner.get("animal", "lion")),
		"total_players": actors.size(),
		"queue_size": queue_size,
		"map_id": world.map_def.id if (world != null and world.map_def != null) else "forest",
		"duration": match_time,
		"top": top_list,
		"results": results,
	}
	match_ended.emit(summary)

func build_snapshot_for(viewer_actor_id: int) -> Dictionary:
	var viewer_pos := Vector2(world.world_size * 0.5, world.world_size * 0.5) if world != null else Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
	var viewer_alive: bool = false
	var viewer_team: int = -1
	var viewer_sight: float = 680.0 if duel_mode else BRTypes.INTEREST_RADIUS
	if actor_by_id.has(viewer_actor_id):
		var v: Dictionary = actors[int(actor_by_id[viewer_actor_id])]
		viewer_pos = v["pos"] as Vector2
		viewer_alive = bool(v["alive"])
		viewer_team = int(v["team_id"])
		var vdef: AnimalAbilityDef = v["def"] as AnimalAbilityDef
		viewer_sight = (680.0 if duel_mode else BRTypes.INTEREST_RADIUS) * vdef.vision_bonus
	var viewer_sight_sq: float = viewer_sight * viewer_sight

	var header: Array = [
		alive_count,
		int(round(zone_center.x)), int(round(zone_center.y)), int(round(zone_radius)),
		int(round(next_center.x)), int(round(next_center.y)), int(round(next_radius)),
		zone_phase_idx, int(round(maxf(0.0, zone_timer) * 10.0)), 1 if zone_shrinking else 0,
		int(round(match_time * 10.0)),
		weather_id,
		alive_teams,
		queue_size,
	]

	var known: Dictionary = _known_names.get(viewer_actor_id, {})
	if known.is_empty():
		_known_names[viewer_actor_id] = known
	var new_names: Dictionary = {}

	# Flat PackedInt32Array (stride 21, zero per-actor Array headers, zero repeated names!)
	var vis_actors := PackedInt32Array()
	for a in actors:
		var aid: int = int(a["id"])
		var is_self: bool = (aid == viewer_actor_id)
		var is_mate: bool = (queue_size > 1 and viewer_team > 0 and int(a["team_id"]) == viewer_team)
		if not bool(a["alive"]) and not is_self:
			continue
		var apos: Vector2 = a["pos"] as Vector2
		var d_sq: float = apos.distance_squared_to(viewer_pos)
		if not is_self and not is_mate and viewer_alive and d_sq > viewer_sight_sq:
			continue
		# Server-authoritative bush/hidden-cave stealth (teammates stay visible!)
		if not is_self and not is_mate and bool(a["in_bush"]) and d_sq > 42025.0: # 205^2
			continue
		var flags: int = 0
		if bool(a["alive"]): flags |= FLAG_ALIVE
		if bool(a["in_bush"]): flags |= FLAG_BUSH
		if float(a["air_t"]) > 0.0: flags |= FLAG_AIR
		if float(a["wool_t"]) > 0.0: flags |= FLAG_SHIELD_BUBBLE
		if float(a["frenzy_t"]) > 0.0: flags |= FLAG_FRENZY
		if float(a["haste_t"]) > 0.0: flags |= FLAG_HASTE
		if float(a["slow_t"]) > 0.0: flags |= FLAG_SLOWED
		if float(a["stun_t"]) > 0.0: flags |= FLAG_STUNNED
		if float(a["charge_t"]) > 0.0: flags |= FLAG_CHARGING
		if bool(a["is_bot"]): flags |= FLAG_BOT
		var adef: AnimalAbilityDef = a["def"] as AnimalAbilityDef
		var xp_req: float = adef.get_xp_req(mini(1, int(a["evo_stage"])))
		var xp_prev: float = 0.0 if int(a["evo_stage"]) == 0 else adef.get_xp_req(0)
		var xp_pct: int = 100 if int(a["evo_stage"]) >= 2 else int(round(clampf((float(a["xp"]) - xp_prev) / maxf(1.0, xp_req - xp_prev), 0.0, 1.0) * 100.0))
		var vel: Vector2 = a["vel"] as Vector2
		if not known.has(aid):
			known[aid] = true
			new_names[aid] = str(a["name"])
		vis_actors.append(aid)
		vis_actors.append(int(a["animal_idx"]))
		vis_actors.append(int(round(apos.x)))
		vis_actors.append(int(round(apos.y)))
		vis_actors.append(int(round(vel.x)))
		vis_actors.append(int(round(vel.y)))
		vis_actors.append(int(round(float(a["aim"]) * 100.0)))
		vis_actors.append(int(ceil(float(a["hp"]))))
		vis_actors.append(int(round(float(a["max_hp"]))))
		vis_actors.append(int(round(float(a["shield"]))))
		vis_actors.append(int(a["evo_stage"]))
		vis_actors.append(xp_pct)
		vis_actors.append(flags)
		vis_actors.append(int(round(float(a["ab_cd"]) * 10.0)))
		vis_actors.append(int(round(float(a["dash_cd"]) * 10.0)))
		vis_actors.append(int(a["kills"]))
		vis_actors.append(BRTypes.pack_meta(int(a["armor_tier"]), int(a["skin_idx"]), int(a["team_id"])))
		vis_actors.append(int(a["placement"]))
		vis_actors.append(int(round(float(a["stamina"]))))
		vis_actors.append(int(round(float(a["max_stamina"]))))
		vis_actors.append(int(round(float(a["lunge_t"]) * 100.0)))

	# Delta-gate static pickups & interactables: resend on version change, >120px move, or 1.0s refresh.
	var vs: Dictionary = _viewer_sync.get(viewer_actor_id, {})
	if vs.is_empty():
		vs = {"p_ver": -1, "o_ver": -1, "p_pos": Vector2(-99999, -99999), "o_pos": Vector2(-99999, -99999), "p_t": -9.0, "o_t": -9.0}
		_viewer_sync[viewer_actor_id] = vs

	var snap: Dictionary = {"h": header, "a": vis_actors}
	if not new_names.is_empty():
		snap["n"] = new_names

	var need_p: bool = (int(vs["p_ver"]) != _pickups_version) or (viewer_pos.distance_squared_to(vs["p_pos"] as Vector2) > 14400.0) or (match_time - float(vs["p_t"]) >= 1.0)
	if need_p:
		var vis_pickups := PackedInt32Array()
		pickup_grid.query_radius(viewer_pos, viewer_sight, _query_buf)
		for p_idx in _query_buf:
			if p_idx < 0 or p_idx >= pickups.size():
				continue
			var pk: Dictionary = pickups[p_idx]
			var ppos: Vector2 = pk["pos"] as Vector2
			vis_pickups.append(int(pk["id"]))
			vis_pickups.append(int(pk["kind"]))
			vis_pickups.append(int(round(ppos.x)))
			vis_pickups.append(int(round(ppos.y)))
		snap["p"] = vis_pickups
		vs["p_ver"] = _pickups_version
		vs["p_pos"] = viewer_pos
		vs["p_t"] = match_time

	var o_ver: int = interactables.state_version
	var need_o: bool = (int(vs["o_ver"]) != o_ver) or (viewer_pos.distance_squared_to(vs["o_pos"] as Vector2) > 14400.0) or (match_time - float(vs["o_t"]) >= 1.0)
	if need_o:
		snap["o"] = interactables.serialize_nearby(viewer_pos, viewer_sight)
		vs["o_ver"] = o_ver
		vs["o_pos"] = viewer_pos
		vs["o_t"] = match_time

	return snap
