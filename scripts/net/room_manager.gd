class_name RoomManager
extends RefCounted

# Authoritative multi-room manager for 2-player private online duels.
# Pure RefCounted logic (zero UI/audio deps) driven by the dedicated ENet server.

signal room_state_changed(peer_ids: Array, state: Dictionary)
signal match_started_for_room(peer_ids: Array, map_seed: int, map_id: String, peer_actor_map: Dictionary)
signal snapshot_for_peer(peer_id: int, snapshot: Dictionary, reliable: bool)
signal kill_for_room(peer_ids: Array, killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int)
signal fx_for_room(peer_ids: Array, kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String)
signal dmg_for_room(peer_ids: Array, pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int)
signal match_over_for_room(peer_ids: Array, summary: Dictionary)
signal opponent_status_for_peer(peer_id: int, status: String, seconds_left: int)
signal server_log(msg: String)

const MAX_ROOMS: int = 32
const START_COUNTDOWN_SEC: float = 3.0

enum RoomPhase { WAITING, STARTING, IN_MATCH, POST_MATCH }

var rooms: Dictionary = {} # room_code -> Dictionary
var peer_to_room: Dictionary = {} # peer_id -> room_code
var disconnected_tokens: Dictionary = {} # token -> {room_code, actor_id, old_peer_id, name, timer, last_sec}
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func _gen_unique_code() -> String:
	for _attempt in 64:
		var c: String = BRTypes.generate_room_code(_rng)
		if not rooms.has(c):
			return c
	return "R%05d" % (_rng.randi() % 100000)

func _gen_token() -> String:
	return "%08x%08x" % [_rng.randi(), _rng.randi()]

func _sanitize_profile(prof: Dictionary, fallback_name: String) -> Dictionary:
	var nm: String = str(prof.get("name", fallback_name)).strip_edges().left(16)
	if nm.is_empty():
		nm = fallback_name
	var an: String = str(prof.get("animal", "lion"))
	if not AnimalRegistry.has_id(an):
		an = "lion"
	return {
		"name": nm,
		"animal": an,
		"armor_tier": clampi(int(prof.get("armor_tier", 0)), 0, 6),
		"skin_idx": clampi(int(prof.get("skin_idx", 0)), 0, SkinRegistry.SKIN_ORDER.size() - 1),
	}

func create_room(peer_id: int, raw_profile: Dictionary, map_id: String = "forest") -> Dictionary:
	if peer_to_room.has(peer_id):
		leave_room(peer_id)
	if rooms.size() >= MAX_ROOMS:
		return {"ok": false, "error": "Server is full (max %d rooms)." % MAX_ROOMS}
	var code: String = _gen_unique_code()
	var token: String = _gen_token()
	var chosen_map: String = map_id if BRMapRegistry.has_id(map_id) else "forest"
	var prof: Dictionary = _sanitize_profile(raw_profile, "Player_%d" % peer_id)
	var room: Dictionary = {
		"code": code,
		"phase": RoomPhase.WAITING,
		"host_peer_id": peer_id,
		"map_id": chosen_map,
		"map_seed": _rng.randi_range(1000, 999999),
		"countdown_t": -1.0,
		"last_cd_sec": -1,
		"snap_accum": 0.0,
		"world": null,
		"sim": null,
		"players": {
			peer_id: {
				"peer_id": peer_id,
				"actor_id": 1,
				"token": token,
				"name": prof["name"],
				"animal": prof["animal"],
				"armor_tier": prof["armor_tier"],
				"skin_idx": prof["skin_idx"],
				"ready": false,
				"rematch": false,
				"connected": true,
			}
		},
	}
	rooms[code] = room
	peer_to_room[peer_id] = code
	server_log.emit("[Room %s] Created by %s (peer %d, map=%s)" % [code, prof["name"], peer_id, chosen_map])
	var state: Dictionary = _serialize_room(room)
	room_state_changed.emit(_room_peers(room), state)
	return {"ok": true, "room_code": code, "token": token, "is_host": true, "state": state}

func join_room(peer_id: int, raw_code: String, raw_profile: Dictionary) -> Dictionary:
	if peer_to_room.has(peer_id):
		leave_room(peer_id)
	var code: String = BRTypes.sanitize_room_code(raw_code)
	if code.length() != BRTypes.DUEL_ROOM_CODE_LEN or not rooms.has(code):
		return {"ok": false, "error": "Room '%s' not found." % code}
	var room: Dictionary = rooms[code]
	var players: Dictionary = room["players"]
	if int(room["phase"]) == RoomPhase.IN_MATCH:
		return {"ok": false, "error": "Match already in progress in room %s." % code}
	if players.size() >= 2:
		return {"ok": false, "error": "Room %s is already full (2/2)." % code}
	var token: String = _gen_token()
	var prof: Dictionary = _sanitize_profile(raw_profile, "Player_%d" % peer_id)
	var used_actor_ids: Array = []
	for p in players.values():
		used_actor_ids.append(int(p["actor_id"]))
	var aid: int = 2 if used_actor_ids.has(1) else 1
	players[peer_id] = {
		"peer_id": peer_id,
		"actor_id": aid,
		"token": token,
		"name": prof["name"],
		"animal": prof["animal"],
		"armor_tier": prof["armor_tier"],
		"skin_idx": prof["skin_idx"],
		"ready": false,
		"rematch": false,
		"connected": true,
	}
	peer_to_room[peer_id] = code
	room["phase"] = RoomPhase.WAITING
	room["countdown_t"] = -1.0
	server_log.emit("[Room %s] %s (peer %d) joined (2/2)" % [code, prof["name"], peer_id])
	var state: Dictionary = _serialize_room(room)
	room_state_changed.emit(_room_peers(room), state)
	return {"ok": true, "room_code": code, "token": token, "is_host": false, "state": state}

func rejoin_room(new_peer_id: int, raw_code: String, token: String) -> Dictionary:
	var code: String = BRTypes.sanitize_room_code(raw_code)
	if not disconnected_tokens.has(token):
		return {"ok": false, "error": "Reconnect session expired."}
	var rec: Dictionary = disconnected_tokens[token]
	if str(rec["room_code"]) != code or not rooms.has(code):
		return {"ok": false, "error": "Room no longer available."}
	var room: Dictionary = rooms[code]
	var players: Dictionary = room["players"]
	var old_peer_id: int = int(rec["old_peer_id"])
	if not players.has(old_peer_id):
		disconnected_tokens.erase(token)
		return {"ok": false, "error": "Player slot no longer available."}

	var entry: Dictionary = players[old_peer_id]
	players.erase(old_peer_id)
	entry["peer_id"] = new_peer_id
	entry["connected"] = true
	players[new_peer_id] = entry
	peer_to_room[new_peer_id] = code
	if int(room["host_peer_id"]) == old_peer_id:
		room["host_peer_id"] = new_peer_id
	disconnected_tokens.erase(token)

	var aid: int = int(entry["actor_id"])
	var sim: BRSimulation = room["sim"]
	if sim != null:
		sim.rebind_peer(old_peer_id, new_peer_id, aid)
	server_log.emit("[Room %s] %s reconnected (old peer %d -> new peer %d)" % [code, entry["name"], old_peer_id, new_peer_id])

	# Notify opponent immediately
	for pid in _room_peers(room):
		if pid != new_peer_id:
			opponent_status_for_peer.emit(pid, "reconnected", 0)
	var state: Dictionary = _serialize_room(room)
	room_state_changed.emit(_room_peers(room), state)
	var in_match: bool = (int(room["phase"]) == RoomPhase.IN_MATCH and sim != null)
	if in_match:
		match_started_for_room.emit([new_peer_id], int(room["map_seed"]), str(room["map_id"]), {new_peer_id: aid})
		snapshot_for_peer.emit(new_peer_id, sim.build_snapshot_for(aid), true)
	return {
		"ok": true, "room_code": code, "token": token,
		"is_host": (int(room["host_peer_id"]) == new_peer_id),
		"in_match": in_match, "actor_id": aid, "state": state,
	}

func update_profile(peer_id: int, p_name: String, p_animal: String, p_tier: int, p_skin_idx: int) -> void:
	if not peer_to_room.has(peer_id):
		return
	var room: Dictionary = rooms[peer_to_room[peer_id]]
	var p: Dictionary = room["players"].get(peer_id, {})
	if p.is_empty():
		return
	var clean: Dictionary = _sanitize_profile({"name": p_name, "animal": p_animal, "armor_tier": p_tier, "skin_idx": p_skin_idx}, str(p["name"]))
	p["name"] = clean["name"]
	p["animal"] = clean["animal"]
	p["armor_tier"] = clean["armor_tier"]
	p["skin_idx"] = clean["skin_idx"]
	room_state_changed.emit(_room_peers(room), _serialize_room(room))

func set_map(peer_id: int, map_id: String) -> void:
	if not peer_to_room.has(peer_id):
		return
	var room: Dictionary = rooms[peer_to_room[peer_id]]
	if int(room["host_peer_id"]) != peer_id:
		return
	if int(room["phase"]) == RoomPhase.IN_MATCH:
		return
	if not BRMapRegistry.has_id(map_id):
		return
	room["map_id"] = map_id
	room_state_changed.emit(_room_peers(room), _serialize_room(room))

func set_ready(peer_id: int, ready: bool) -> void:
	if not peer_to_room.has(peer_id):
		return
	var room: Dictionary = rooms[peer_to_room[peer_id]]
	var phase: int = int(room["phase"])
	if phase != RoomPhase.WAITING and phase != RoomPhase.STARTING:
		return
	var p: Dictionary = room["players"].get(peer_id, {})
	if p.is_empty():
		return
	p["ready"] = ready
	_check_start_countdown(room)
	room_state_changed.emit(_room_peers(room), _serialize_room(room))

func request_rematch(peer_id: int) -> void:
	if not peer_to_room.has(peer_id):
		return
	var room: Dictionary = rooms[peer_to_room[peer_id]]
	if int(room["phase"]) != RoomPhase.POST_MATCH:
		return
	var p: Dictionary = room["players"].get(peer_id, {})
	if p.is_empty():
		return
	p["rematch"] = true
	p["ready"] = true
	_check_start_countdown(room)
	room_state_changed.emit(_room_peers(room), _serialize_room(room))

func _check_start_countdown(room: Dictionary) -> void:
	var players: Dictionary = room["players"]
	var both_present: bool = (players.size() == 2)
	var all_ready: bool = both_present
	for p in players.values():
		if not bool(p["connected"]) or not bool(p["ready"]):
			all_ready = false
			break
	if all_ready:
		room["phase"] = RoomPhase.STARTING
		room["countdown_t"] = START_COUNTDOWN_SEC
		room["last_cd_sec"] = int(ceil(START_COUNTDOWN_SEC))
		server_log.emit("[Room %s] Both players ready! Starting in %.0fs..." % [room["code"], START_COUNTDOWN_SEC])
	elif int(room["phase"]) == RoomPhase.STARTING:
		room["phase"] = RoomPhase.WAITING
		room["countdown_t"] = -1.0
		room["last_cd_sec"] = -1

func leave_room(peer_id: int) -> void:
	if not peer_to_room.has(peer_id):
		return
	var code: String = peer_to_room[peer_id]
	peer_to_room.erase(peer_id)
	if not rooms.has(code):
		return
	var room: Dictionary = rooms[code]
	var players: Dictionary = room["players"]
	var leaving: Dictionary = players.get(peer_id, {})
	var leaving_token: String = str(leaving.get("token", ""))
	if not leaving_token.is_empty():
		disconnected_tokens.erase(leaving_token)

	if int(room["phase"]) == RoomPhase.IN_MATCH and room["sim"] != null:
		var sim: BRSimulation = room["sim"]
		var loser_aid: int = int(leaving.get("actor_id", -1))
		players.erase(peer_id)
		for pid in _room_peers(room):
			opponent_status_for_peer.emit(pid, "left", 0)
		server_log.emit("[Room %s] %s forfeited by leaving." % [code, leaving.get("name", "Player")])
		sim.force_forfeit(loser_aid, "FORFEIT")
	else:
		players.erase(peer_id)
		for pid in _room_peers(room):
			opponent_status_for_peer.emit(pid, "left", 0)
		_reset_room_after_leave(room)

	if players.is_empty():
		_destroy_room(code)

func on_peer_disconnected(peer_id: int) -> void:
	if not peer_to_room.has(peer_id):
		return
	var code: String = peer_to_room[peer_id]
	peer_to_room.erase(peer_id)
	if not rooms.has(code):
		return
	var room: Dictionary = rooms[code]
	var players: Dictionary = room["players"]
	if not players.has(peer_id):
		return
	var entry: Dictionary = players[peer_id]
	if int(room["phase"]) == RoomPhase.IN_MATCH and room["sim"] != null:
		entry["connected"] = false
		var token: String = str(entry["token"])
		var aid: int = int(entry["actor_id"])
		(room["sim"] as BRSimulation).freeze_actor(aid)
		disconnected_tokens[token] = {
			"room_code": code,
			"actor_id": aid,
			"old_peer_id": peer_id,
			"name": str(entry["name"]),
			"timer": BRTypes.DUEL_RECONNECT_GRACE_SEC,
			"last_sec": int(ceil(BRTypes.DUEL_RECONNECT_GRACE_SEC)),
		}
		server_log.emit("[Room %s] %s disconnected mid-match (%.0fs reconnect grace)" % [code, entry["name"], BRTypes.DUEL_RECONNECT_GRACE_SEC])
		for pid in _room_peers(room):
			opponent_status_for_peer.emit(pid, "disconnected", int(ceil(BRTypes.DUEL_RECONNECT_GRACE_SEC)))
		# If BOTH disconnected, close room immediately
		if _connected_count(room) == 0:
			_destroy_room(code)
	else:
		leave_room(peer_id)

func _reset_room_after_leave(room: Dictionary) -> void:
	var players: Dictionary = room["players"]
	if players.is_empty():
		return
	room["phase"] = RoomPhase.WAITING
	room["countdown_t"] = -1.0
	room["last_cd_sec"] = -1
	var first_pid: int = int(players.keys()[0])
	room["host_peer_id"] = first_pid
	for p in players.values():
		p["ready"] = false
		p["rematch"] = false
	room_state_changed.emit(_room_peers(room), _serialize_room(room))

func _destroy_room(code: String) -> void:
	if not rooms.has(code):
		return
	var room: Dictionary = rooms[code]
	for p in room["players"].values():
		disconnected_tokens.erase(str(p.get("token", "")))
	rooms.erase(code)
	server_log.emit("[Room %s] Closed." % code)

func apply_input(peer_id: int, mv: Vector2, aim_ang: float, want_atk: bool, want_ab: bool, want_dash: bool) -> void:
	if not peer_to_room.has(peer_id):
		return
	var room: Dictionary = rooms.get(peer_to_room[peer_id], {})
	if room.is_empty() or int(room["phase"]) != RoomPhase.IN_MATCH:
		return
	var sim: BRSimulation = room["sim"]
	if sim != null:
		sim.apply_peer_input(peer_id, mv, aim_ang, want_atk, want_ab, want_dash)

func _start_room_match(room: Dictionary) -> void:
	var code: String = str(room["code"])
	var seed_val: int = _rng.randi_range(1000, 999999)
	room["map_seed"] = seed_val
	room["phase"] = RoomPhase.IN_MATCH
	room["countdown_t"] = -1.0
	room["snap_accum"] = 0.0

	var world := BRWorldConfig.new()
	world.build(seed_val, str(room["map_id"]))
	var sim := BRSimulation.new()
	var profiles: Dictionary = {}
	var peer_actor_map: Dictionary = {}
	var aid_seq: int = 1
	for pid_v in room["players"].keys():
		var pid: int = int(pid_v)
		var p: Dictionary = room["players"][pid]
		p["actor_id"] = aid_seq
		p["rematch"] = false
		p["ready"] = false
		profiles[pid] = {
			"name": str(p["name"]),
			"animal": str(p["animal"]),
			"armor_tier": int(p["armor_tier"]),
			"skin_idx": int(p["skin_idx"]),
			"actor_id": aid_seq,
		}
		peer_actor_map[pid] = aid_seq
		aid_seq += 1

	sim.kill_occurred.connect(func(kname: String, vname: String, wtag: String, kid: int, vid: int) -> void:
		kill_for_room.emit(_room_peers(room), kname, vname, wtag, kid, vid)
	)
	sim.fx_occurred.connect(func(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String) -> void:
		fx_for_room.emit(_room_peers(room), kind, pos, dir, radius, color_hex, actor_id, animal_k)
	)
	sim.dmg_occurred.connect(func(pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int) -> void:
		dmg_for_room.emit(_room_peers(room), pos, amount, tag, color_hex, target_id)
	)
	sim.match_ended.connect(func(summary: Dictionary) -> void:
		room["phase"] = RoomPhase.POST_MATCH
		# Clear any pending reconnect timers for this finished match
		for p in room["players"].values():
			disconnected_tokens.erase(str(p.get("token", "")))
		# Drop disconnected players cleanly after match ends
		var to_drop: Array = []
		for pid_k in room["players"].keys():
			if not bool(room["players"][pid_k]["connected"]):
				to_drop.append(pid_k)
		for dk in to_drop:
			room["players"].erase(dk)
		server_log.emit("[Room %s] Duel finished! Winner: %s (%s)" % [code, str(summary.get("winner_name", "?")), str(summary.get("winner_animal", "?"))])
		match_over_for_room.emit(_room_peers(room), summary)
		if room["players"].is_empty():
			_destroy_room(code)
		else:
			room_state_changed.emit(_room_peers(room), _serialize_room(room))
	)

	sim.setup_match(world, profiles, false, seed_val, BRTypes.QUEUE_SOLO, true)
	room["world"] = world
	room["sim"] = sim
	server_log.emit("[Room %s] Started 1v1 Duel on %s (seed=%d)" % [code, str(room["map_id"]), seed_val])
	match_started_for_room.emit(_room_peers(room), seed_val, str(room["map_id"]), peer_actor_map)
	for pid in _room_peers(room):
		var aid: int = int(peer_actor_map.get(pid, -1))
		if aid > 0:
			snapshot_for_peer.emit(pid, sim.build_snapshot_for(aid), true)

func step(dt: float) -> void:
	# 1. Step reconnect grace timers
	var expired_tokens: Array[String] = []
	for tok in disconnected_tokens.keys():
		var rec: Dictionary = disconnected_tokens[tok]
		rec["timer"] = float(rec["timer"]) - dt
		var sec_left: int = maxi(0, int(ceil(float(rec["timer"]))))
		if sec_left != int(rec["last_sec"]):
			rec["last_sec"] = sec_left
			var code: String = str(rec["room_code"])
			if rooms.has(code):
				for pid in _room_peers(rooms[code]):
					opponent_status_for_peer.emit(pid, "disconnected", sec_left)
		if float(rec["timer"]) <= 0.0:
			expired_tokens.append(str(tok))
	for tok in expired_tokens:
		var rec: Dictionary = disconnected_tokens[tok]
		disconnected_tokens.erase(tok)
		var code: String = str(rec["room_code"])
		if rooms.has(code):
			var room: Dictionary = rooms[code]
			server_log.emit("[Room %s] %s reconnect timeout -> FORFEIT!" % [code, rec["name"]])
			var sim: BRSimulation = room["sim"]
			if sim != null and int(room["phase"]) == RoomPhase.IN_MATCH:
				sim.force_forfeit(int(rec["actor_id"]), "DISCONNECT")

	# 2. Step countdowns & active simulations
	var codes: Array = rooms.keys().duplicate()
	for code in codes:
		if not rooms.has(code):
			continue
		var room: Dictionary = rooms[code]
		var phase: int = int(room["phase"])
		if phase == RoomPhase.STARTING:
			room["countdown_t"] = float(room["countdown_t"]) - dt
			var sec_i: int = maxi(0, int(ceil(float(room["countdown_t"]))))
			if sec_i != int(room["last_cd_sec"]):
				room["last_cd_sec"] = sec_i
				room_state_changed.emit(_room_peers(room), _serialize_room(room))
			if float(room["countdown_t"]) <= 0.0:
				_start_room_match(room)
		elif phase == RoomPhase.IN_MATCH and room["sim"] != null:
			var sim: BRSimulation = room["sim"]
			sim.step(dt)
			if not sim.match_active:
				continue
			room["snap_accum"] = float(room["snap_accum"]) + dt
			if float(room["snap_accum"]) >= BRTypes.SNAPSHOT_INTERVAL:
				room["snap_accum"] = 0.0
				for pid in _room_peers(room):
					var p_entry: Dictionary = room["players"].get(pid, {})
					var aid: int = int(p_entry.get("actor_id", -1))
					if aid > 0:
						snapshot_for_peer.emit(pid, sim.build_snapshot_for(aid), false)

func _room_peers(room: Dictionary) -> Array:
	var out: Array = []
	for pid_k in room["players"].keys():
		var p: Dictionary = room["players"][pid_k]
		if bool(p.get("connected", true)):
			out.append(int(pid_k))
	return out

func _connected_count(room: Dictionary) -> int:
	var cnt: int = 0
	for p in room["players"].values():
		if bool(p.get("connected", true)):
			cnt += 1
	return cnt

func _serialize_room(room: Dictionary) -> Dictionary:
	var plist: Array = []
	for pid_k in room["players"].keys():
		var p: Dictionary = room["players"][pid_k]
		plist.append({
			"peer_id": int(p["peer_id"]),
			"actor_id": int(p["actor_id"]),
			"name": str(p["name"]),
			"animal": str(p["animal"]),
			"armor_tier": int(p["armor_tier"]),
			"skin_idx": int(p["skin_idx"]),
			"ready": bool(p["ready"]),
			"rematch": bool(p["rematch"]),
			"connected": bool(p["connected"]),
			"is_host": (int(p["peer_id"]) == int(room["host_peer_id"])),
		})
	return {
		"code": str(room["code"]),
		"phase": int(room["phase"]),
		"map_id": str(room["map_id"]),
		"host_peer_id": int(room["host_peer_id"]),
		"countdown": maxi(0, int(ceil(maxf(0.0, float(room["countdown_t"]))))),
		"players": plist,
	}

func get_room_stats() -> Dictionary:
	var active_matches: int = 0
	for r in rooms.values():
		if int(r["phase"]) == RoomPhase.IN_MATCH:
			active_matches += 1
	return {"rooms": rooms.size(), "active_matches": active_matches, "peers": peer_to_room.size()}
