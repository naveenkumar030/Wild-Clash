extends Node

# Autoload singleton managing ENetMultiplayerPeer sessions for up to 50 BR players.
# Supports SOLO (offline + 49 bots), HOST (listen server), CLIENT, and DEDICATED (--server).

enum NetMode { SOLO, HOST, CLIENT, DEDICATED, DUEL_SERVER, DUEL_CLIENT }

signal connection_succeeded
signal connection_failed(reason: String)
signal server_disconnected
signal lobby_updated(players: Dictionary, host_started: bool, map_seed: int, fill_bots: bool, map_id: String)
signal match_started(map_seed: int, local_actor_id: int, map_id: String)
signal snapshot_received(snapshot: Dictionary)
signal kill_event_received(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int)
signal fx_event_received(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String)
signal damage_event_received(pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int)
signal match_over_received(summary: Dictionary)
signal leaderboard_received(rows: Array, metric: String, is_server: bool)
signal team_ping_received(team_id: int, sender_name: String, pos: Vector2, label: String)
# 2-Player Private Room Duel signals
signal room_state_updated(state: Dictionary)
signal room_joined(room_code: String, session_token: String, is_host: bool)
signal room_error(reason: String)
signal opponent_connection_changed(status: String, seconds_left: int)
signal duel_rtt_updated(rtt_ms: int)

var mode: int = NetMode.SOLO
var port: int = BRTypes.DEFAULT_PORT
var server_ip: String = "127.0.0.1"
var fill_bots: bool = true
var queue_size: int = BRTypes.QUEUE_SOLO
var map_seed: int = 1337
var map_id: String = "forest"
var local_name: String = "WildHunter"
var local_animal: String = "lion"
var local_armor_tier: int = 0
var local_skin: String = "classic"
var local_trail: String = "biome"
var local_title: String = "wildling"
var match_in_progress: bool = false
var server_lb := ServerLeaderboard.new()

# 2-Player Private Room Duel state
var room_manager: RoomManager = null
var duel_server_ip: String = "127.0.0.1"
var duel_port: int = BRTypes.DUEL_PORT
var duel_room_code: String = ""
var duel_session_token: String = ""
var duel_is_room_host: bool = false
var duel_room_state: Dictionary = {}
var last_rtt_ms: int = 0

# peer_id -> {name: String, animal: String, armor_tier: int, skin_idx: int, actor_id: int}
var lobby_players: Dictionary = {}
var _peer: ENetMultiplayerPeer = null
var _signals_bound: bool = false

func _ready() -> void:
	_bind_multiplayer_signals()
	server_lb.load_data()

func _bind_multiplayer_signals() -> void:
	if _signals_bound:
		return
	_signals_bound = true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_authority() -> bool:
	return mode == NetMode.SOLO or mode == NetMode.HOST or mode == NetMode.DEDICATED or mode == NetMode.DUEL_SERVER

func is_online() -> bool:
	return mode != NetMode.SOLO

func is_duel_server() -> bool:
	return mode == NetMode.DUEL_SERVER

func is_duel_client() -> bool:
	return mode == NetMode.DUEL_CLIENT

func attach_duel_room_manager(rm: RoomManager) -> void:
	room_manager = rm

func get_local_peer_id() -> int:
	if mode == NetMode.SOLO or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func set_local_profile(p_name: String, p_animal: String, p_tier: int, p_skin: String = "") -> void:
	local_name = p_name.strip_edges().left(16)
	if local_name.is_empty():
		local_name = "WildHunter"
	local_animal = p_animal if AnimalRegistry.has_id(p_animal) else "lion"
	local_armor_tier = clampi(p_tier, 0, 6)
	if not p_skin.is_empty() and SkinRegistry.has_skin(p_skin):
		local_skin = p_skin
	var sk_idx: int = SkinRegistry.skin_to_idx(local_skin)
	if mode == NetMode.HOST:
		lobby_players[1] = {"name": local_name, "animal": local_animal, "armor_tier": local_armor_tier, "skin_idx": sk_idx, "actor_id": 1}
		_broadcast_lobby()
	elif mode == NetMode.CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_register_profile.rpc_id(1, local_name, local_animal, local_armor_tier, sk_idx)
	elif mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null and not duel_room_code.is_empty():
		_rpc_room_profile.rpc_id(1, local_name, local_animal, local_armor_tier, sk_idx)

func start_solo() -> void:
	leave_session()
	mode = NetMode.SOLO
	fill_bots = true
	map_seed = randi_range(1000, 999999)
	lobby_players.clear()
	lobby_players[1] = {"name": local_name, "animal": local_animal, "armor_tier": local_armor_tier, "skin_idx": SkinRegistry.skin_to_idx(local_skin), "actor_id": 1}
	lobby_updated.emit(lobby_players, false, map_seed, fill_bots, map_id)

func start_host(p_port: int = BRTypes.DEFAULT_PORT, p_fill_bots: bool = true) -> Error:
	leave_session()
	port = clampi(p_port, 1024, 65535)
	fill_bots = p_fill_bots
	map_seed = randi_range(1000, 999999)
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_server(port, BRTypes.MAX_PLAYERS)
	if err != OK:
		_peer = null
		connection_failed.emit("Failed to host on port %d (err %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = _peer
	mode = NetMode.HOST
	match_in_progress = false
	lobby_players.clear()
	lobby_players[1] = {"name": local_name, "animal": local_animal, "armor_tier": local_armor_tier, "skin_idx": SkinRegistry.skin_to_idx(local_skin), "actor_id": 1}
	lobby_updated.emit(lobby_players, false, map_seed, fill_bots, map_id)
	connection_succeeded.emit()
	return OK

func start_dedicated(p_port: int = BRTypes.DEFAULT_PORT, p_fill_bots: bool = true) -> Error:
	leave_session()
	port = clampi(p_port, 1024, 65535)
	fill_bots = p_fill_bots
	map_seed = randi_range(1000, 999999)
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_server(port, BRTypes.MAX_PLAYERS)
	if err != OK:
		_peer = null
		push_error("Dedicated server failed to bind port %d (err %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = _peer
	mode = NetMode.DEDICATED
	match_in_progress = false
	lobby_players.clear()
	print("[WildClash Server] Listening on UDP port %d (max %d players, bots=%s)" % [port, BRTypes.MAX_PLAYERS, str(fill_bots)])
	return OK

func join_server(p_ip: String, p_port: int = BRTypes.DEFAULT_PORT) -> Error:
	leave_session()
	server_ip = p_ip.strip_edges()
	if server_ip.is_empty():
		server_ip = "127.0.0.1"
	port = clampi(p_port, 1024, 65535)
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_client(server_ip, port)
	if err != OK:
		_peer = null
		connection_failed.emit("Could not connect to %s:%d (err %d)" % [server_ip, port, err])
		return err
	multiplayer.multiplayer_peer = _peer
	mode = NetMode.CLIENT
	match_in_progress = false
	lobby_players.clear()
	return OK

# --- 2-Player Private Room Dedicated Server & Client API ---
func start_duel_server(p_port: int = BRTypes.DUEL_PORT) -> Error:
	leave_session()
	duel_port = clampi(p_port, 1024, 65535)
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_server(duel_port, RoomManager.MAX_ROOMS * 2)
	if err != OK:
		_peer = null
		push_error("Duel server failed to bind UDP port %d (err %d)" % [duel_port, err])
		return err
	multiplayer.multiplayer_peer = _peer
	mode = NetMode.DUEL_SERVER
	match_in_progress = false
	print("[WildClash DuelServer] Listening on UDP port %d (max %d private 2P rooms)" % [duel_port, RoomManager.MAX_ROOMS])
	return OK

func connect_to_duel_server(p_ip: String, p_port: int = BRTypes.DUEL_PORT) -> Error:
	leave_session()
	duel_server_ip = p_ip.strip_edges()
	if duel_server_ip.is_empty():
		duel_server_ip = "127.0.0.1"
	duel_port = clampi(p_port, 1024, 65535)
	_peer = ENetMultiplayerPeer.new()
	var err: Error = _peer.create_client(duel_server_ip, duel_port)
	if err != OK:
		_peer = null
		connection_failed.emit("Could not connect to duel server %s:%d (err %d)" % [duel_server_ip, duel_port, err])
		return err
	multiplayer.multiplayer_peer = _peer
	mode = NetMode.DUEL_CLIENT
	match_in_progress = false
	return OK

func _duel_profile_dict() -> Dictionary:
	return {
		"name": local_name,
		"animal": local_animal,
		"armor_tier": local_armor_tier,
		"skin_idx": SkinRegistry.skin_to_idx(local_skin),
	}

func create_private_room(p_map_id: String = "forest") -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_create_room.rpc_id(1, _duel_profile_dict(), p_map_id)

func join_private_room(p_code: String) -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_join_room.rpc_id(1, BRTypes.sanitize_room_code(p_code), _duel_profile_dict())

func rejoin_private_room(p_code: String, p_token: String) -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_rejoin_room.rpc_id(1, BRTypes.sanitize_room_code(p_code), p_token)

func leave_private_room() -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null and not duel_room_code.is_empty():
		_rpc_leave_room.rpc_id(1)
	duel_room_code = ""
	duel_session_token = ""
	duel_room_state = {}
	duel_is_room_host = false
	match_in_progress = false

func set_duel_ready(ready: bool) -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null and not duel_room_code.is_empty():
		_rpc_room_ready.rpc_id(1, ready)

func set_duel_map(p_map_id: String) -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null and not duel_room_code.is_empty():
		_rpc_room_map.rpc_id(1, p_map_id)

func request_duel_rematch() -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null and not duel_room_code.is_empty():
		_rpc_room_rematch.rpc_id(1)

func send_duel_ping() -> void:
	if mode == NetMode.DUEL_CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_ping.rpc_id(1, Time.get_ticks_msec())

# --- Dedicated server targeted room senders ---
func send_room_state_to_peers(peer_ids: Array, state: Dictionary) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	for pid in peer_ids:
		_rpc_room_state.rpc_id(int(pid), state)

func send_duel_match_started(peer_ids: Array, p_seed: int, p_map_id: String, peer_actor_map: Dictionary) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	for pid in peer_ids:
		var aid: int = int(peer_actor_map.get(int(pid), 1))
		_rpc_match_started.rpc_id(int(pid), p_seed, aid, p_map_id, BRTypes.QUEUE_SOLO)

func send_duel_snapshot(peer_id: int, snapshot: Dictionary, reliable: bool = false) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	if reliable:
		_rpc_snapshot_reliable.rpc_id(peer_id, snapshot)
	else:
		_rpc_snapshot.rpc_id(peer_id, snapshot)

func send_duel_kill(peer_ids: Array, killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	for pid in peer_ids:
		_rpc_kill_event.rpc_id(int(pid), killer_name, victim_name, weapon_tag, killer_id, victim_id)

func send_duel_fx(peer_ids: Array, kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	for pid in peer_ids:
		_rpc_fx_event.rpc_id(int(pid), kind, pos.x, pos.y, dir.x, dir.y, radius, color_hex, actor_id, animal_k)

func send_duel_dmg(peer_ids: Array, pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	for pid in peer_ids:
		_rpc_dmg_event.rpc_id(int(pid), pos.x, pos.y, amount, tag, color_hex, target_id)

func send_duel_match_over(peer_ids: Array, summary: Dictionary) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	record_match_to_server_lb(summary)
	for pid in peer_ids:
		_rpc_match_over.rpc_id(int(pid), summary)

func send_opponent_status(peer_id: int, status: String, seconds_left: int) -> void:
	if mode != NetMode.DUEL_SERVER:
		return
	_rpc_opponent_status.rpc_id(peer_id, status, seconds_left)

func leave_session() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	mode = NetMode.SOLO
	match_in_progress = false
	lobby_players.clear()

func trigger_start_match() -> void:
	if not is_authority():
		return
	map_seed = randi_range(1000, 999999)
	match_in_progress = true
	var actor_idx: int = 1
	for pid in lobby_players.keys():
		lobby_players[pid]["actor_id"] = actor_idx
		actor_idx += 1
	if mode == NetMode.HOST or mode == NetMode.DEDICATED:
		_broadcast_lobby()
		for pid in lobby_players.keys():
			var aid: int = int(lobby_players[pid]["actor_id"])
			if int(pid) == 1 and mode == NetMode.HOST:
				match_started.emit(map_seed, aid, map_id)
			else:
				_rpc_match_started.rpc_id(int(pid), map_seed, aid, map_id, queue_size)
		if mode == NetMode.DEDICATED:
			match_started.emit(map_seed, 0, map_id)
	else:
		match_started.emit(map_seed, 1, map_id)

func _broadcast_lobby() -> void:
	if mode == NetMode.HOST or mode == NetMode.DEDICATED:
		_rpc_lobby_state.rpc(lobby_players, match_in_progress, map_seed, fill_bots, map_id, queue_size)
		lobby_updated.emit(lobby_players, match_in_progress, map_seed, fill_bots, map_id)

func request_leaderboard(metric: String = "rating") -> void:
	var key: String = metric if metric in ["rating", "wins", "kills"] else "rating"
	if (mode == NetMode.CLIENT or mode == NetMode.DUEL_CLIENT) and multiplayer.multiplayer_peer != null:
		_rpc_request_leaderboard.rpc_id(1, key)
	elif mode == NetMode.HOST or mode == NetMode.DEDICATED or mode == NetMode.DUEL_SERVER:
		leaderboard_received.emit(server_lb.get_top(key, 25), key, true)
	else:
		leaderboard_received.emit([], key, false)

func send_team_ping(team_id: int, pos: Vector2, label: String = "RALLY") -> void:
	var clean_lbl: String = label.strip_edges().left(16)
	if mode == NetMode.CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_team_ping.rpc_id(1, team_id, pos.x, pos.y, clean_lbl)
	else:
		team_ping_received.emit(team_id, local_name, pos, clean_lbl)
		if mode == NetMode.HOST or mode == NetMode.DEDICATED:
			_rpc_team_ping_broadcast.rpc(team_id, local_name, pos.x, pos.y, clean_lbl)

func record_match_to_server_lb(summary: Dictionary) -> void:
	if mode != NetMode.HOST and mode != NetMode.DEDICATED and mode != NetMode.DUEL_SERVER:
		return
	var total_p: int = int(summary.get("total_players", BRTypes.MAX_PLAYERS))
	var res_arr = summary.get("results", [])
	if res_arr is Array:
		for r in res_arr:
			if r is Dictionary:
				server_lb.record_player_result(str(r.get("name", "")), str(r.get("animal", "lion")), int(r.get("placement", total_p)), total_p, int(r.get("kills", 0)))

func send_client_input(move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if (mode != NetMode.CLIENT and mode != NetMode.DUEL_CLIENT) or multiplayer.multiplayer_peer == null:
		return
	_rpc_input.rpc_id(1, move_vec.x, move_vec.y, aim_ang, want_attack, want_ability, want_dash)

func send_snapshot_to_peer(peer_id: int, snapshot: Dictionary) -> void:
	if mode != NetMode.HOST and mode != NetMode.DEDICATED:
		return
	if peer_id == 1:
		return
	_rpc_snapshot.rpc_id(peer_id, snapshot)

func broadcast_kill(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int) -> void:
	kill_event_received.emit(killer_name, victim_name, weapon_tag, killer_id, victim_id)
	if mode == NetMode.HOST or mode == NetMode.DEDICATED:
		_rpc_kill_event.rpc(killer_name, victim_name, weapon_tag, killer_id, victim_id)

func broadcast_fx(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String, audience_peers: Array[int] = [], use_audience: bool = false) -> void:
	fx_event_received.emit(kind, pos, dir, radius, color_hex, actor_id, animal_k)
	if mode != NetMode.HOST and mode != NetMode.DEDICATED:
		return
	if not use_audience:
		_rpc_fx_event.rpc(kind, pos.x, pos.y, dir.x, dir.y, radius, color_hex, actor_id, animal_k)
	else:
		for pid in audience_peers:
			if pid != 1:
				_rpc_fx_event.rpc_id(pid, kind, pos.x, pos.y, dir.x, dir.y, radius, color_hex, actor_id, animal_k)

func broadcast_dmg(pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int, audience_peers: Array[int] = [], use_audience: bool = false) -> void:
	damage_event_received.emit(pos, amount, tag, color_hex, target_id)
	if mode != NetMode.HOST and mode != NetMode.DEDICATED:
		return
	if not use_audience:
		_rpc_dmg_event.rpc(pos.x, pos.y, amount, tag, color_hex, target_id)
	else:
		for pid in audience_peers:
			if pid != 1:
				_rpc_dmg_event.rpc_id(pid, pos.x, pos.y, amount, tag, color_hex, target_id)

func broadcast_match_over(summary: Dictionary) -> void:
	match_in_progress = false
	record_match_to_server_lb(summary)
	match_over_received.emit(summary)
	if mode == NetMode.HOST or mode == NetMode.DEDICATED:
		_rpc_match_over.rpc(summary)

# --- Multiplayer signal callbacks ---
func _on_peer_connected(peer_id: int) -> void:
	if mode == NetMode.DUEL_SERVER:
		print("[WildClash DuelServer] Peer %d connected." % peer_id)
		return
	if not is_authority():
		return
	lobby_players[peer_id] = {"name": "Player_%d" % peer_id, "animal": "lion", "armor_tier": 0, "skin_idx": 0, "actor_id": 0}
	_broadcast_lobby()

func _on_peer_disconnected(peer_id: int) -> void:
	if mode == NetMode.DUEL_SERVER:
		if room_manager != null:
			room_manager.on_peer_disconnected(peer_id)
		return
	if not is_authority():
		return
	lobby_players.erase(peer_id)
	_broadcast_lobby()

func _on_connected_to_server() -> void:
	if mode == NetMode.DUEL_CLIENT:
		connection_succeeded.emit()
		return
	_rpc_register_profile.rpc_id(1, local_name, local_animal, local_armor_tier, SkinRegistry.skin_to_idx(local_skin))
	connection_succeeded.emit()

func _on_connection_failed() -> void:
	leave_session()
	connection_failed.emit("Connection failed. Check IP/port and firewall.")

func _on_server_disconnected() -> void:
	leave_session()
	server_disconnected.emit()

# --- Client -> Server RPCs ---
signal server_input_received(peer_id: int, move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool)

@rpc("any_peer", "reliable")
func _rpc_register_profile(p_name: String, p_animal: String, p_tier: int, p_skin_idx: int = 0) -> void:
	if not is_authority():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var clean_name: String = p_name.strip_edges().left(16)
	if clean_name.is_empty():
		clean_name = "Player_%d" % sender
	var clean_animal: String = p_animal if AnimalRegistry.has_id(p_animal) else "lion"
	lobby_players[sender] = {
		"name": clean_name,
		"animal": clean_animal,
		"armor_tier": clampi(p_tier, 0, 6),
		"skin_idx": clampi(p_skin_idx, 0, SkinRegistry.SKIN_ORDER.size() - 1),
		"actor_id": int(lobby_players.get(sender, {}).get("actor_id", 0)),
	}
	_broadcast_lobby()

@rpc("any_peer", "reliable")
func _rpc_request_leaderboard(metric: String) -> void:
	if not is_authority():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var key: String = metric if metric in ["rating", "wins", "kills"] else "rating"
	_rpc_leaderboard_data.rpc_id(sender, server_lb.get_top(key, 25), key)

@rpc("any_peer", "unreliable")
func _rpc_team_ping(team_id: int, px: float, py: float, label: String) -> void:
	if not is_authority():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var sname: String = str(lobby_players.get(sender, {}).get("name", "Ally"))
	var clean_lbl: String = label.strip_edges().left(16)
	team_ping_received.emit(team_id, sname, Vector2(px, py), clean_lbl)
	_rpc_team_ping_broadcast.rpc(team_id, sname, px, py, clean_lbl)

@rpc("any_peer", "unreliable_ordered")
func _rpc_input(mx: float, my: float, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if not is_authority():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var mv := Vector2(clampf(mx, -1.0, 1.0), clampf(my, -1.0, 1.0))
	if mv.length_squared() > 1.0:
		mv = mv.normalized()
	if mode == NetMode.DUEL_SERVER:
		if room_manager != null:
			room_manager.apply_input(sender, mv, aim_ang, want_attack, want_ability, want_dash)
		return
	server_input_received.emit(sender, mv, aim_ang, want_attack, want_ability, want_dash)

# --- Private 2P Room RPCs (Client -> Duel Server) ---
@rpc("any_peer", "reliable")
func _rpc_create_room(profile_dict: Dictionary, p_map_id: String) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = room_manager.create_room(sender, profile_dict, p_map_id)
	if bool(res["ok"]):
		_rpc_room_joined.rpc_id(sender, str(res["room_code"]), str(res["token"]), true, res["state"])
	else:
		_rpc_room_error.rpc_id(sender, str(res["error"]))

@rpc("any_peer", "reliable")
func _rpc_join_room(p_code: String, profile_dict: Dictionary) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = room_manager.join_room(sender, p_code, profile_dict)
	if bool(res["ok"]):
		_rpc_room_joined.rpc_id(sender, str(res["room_code"]), str(res["token"]), false, res["state"])
	else:
		_rpc_room_error.rpc_id(sender, str(res["error"]))

@rpc("any_peer", "reliable")
func _rpc_rejoin_room(p_code: String, p_token: String) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = room_manager.rejoin_room(sender, p_code, p_token)
	if bool(res["ok"]):
		_rpc_room_joined.rpc_id(sender, str(res["room_code"]), str(res["token"]), bool(res["is_host"]), res["state"])
	else:
		_rpc_room_error.rpc_id(sender, str(res["error"]))

@rpc("any_peer", "reliable")
func _rpc_leave_room() -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	room_manager.leave_room(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func _rpc_room_ready(ready: bool) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	room_manager.set_ready(multiplayer.get_remote_sender_id(), ready)

@rpc("any_peer", "reliable")
func _rpc_room_profile(p_name: String, p_animal: String, p_tier: int, p_skin_idx: int) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	room_manager.update_profile(multiplayer.get_remote_sender_id(), p_name, p_animal, p_tier, p_skin_idx)

@rpc("any_peer", "reliable")
func _rpc_room_map(p_map_id: String) -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	room_manager.set_map(multiplayer.get_remote_sender_id(), p_map_id)

@rpc("any_peer", "reliable")
func _rpc_room_rematch() -> void:
	if mode != NetMode.DUEL_SERVER or room_manager == null:
		return
	room_manager.request_rematch(multiplayer.get_remote_sender_id())

@rpc("any_peer", "unreliable")
func _rpc_ping(client_ms: int) -> void:
	if not is_authority():
		return
	_rpc_pong.rpc_id(multiplayer.get_remote_sender_id(), client_ms)

# --- Private 2P Room RPCs (Duel Server -> Client) ---
@rpc("authority", "reliable")
func _rpc_room_joined(p_code: String, p_token: String, is_host: bool, state: Dictionary) -> void:
	duel_room_code = p_code
	duel_session_token = p_token
	duel_is_room_host = is_host
	duel_room_state = state
	room_joined.emit(p_code, p_token, is_host)
	room_state_updated.emit(state)

@rpc("authority", "reliable")
func _rpc_room_state(state: Dictionary) -> void:
	duel_room_state = state
	duel_room_code = str(state.get("code", duel_room_code))
	duel_is_room_host = (int(state.get("host_peer_id", -1)) == get_local_peer_id())
	room_state_updated.emit(state)

@rpc("authority", "reliable")
func _rpc_room_error(reason: String) -> void:
	room_error.emit(reason)

@rpc("authority", "reliable")
func _rpc_opponent_status(status: String, seconds_left: int) -> void:
	opponent_connection_changed.emit(status, seconds_left)

@rpc("authority", "unreliable")
func _rpc_pong(client_ms: int) -> void:
	last_rtt_ms = maxi(0, Time.get_ticks_msec() - client_ms)
	duel_rtt_updated.emit(last_rtt_ms)

# --- Server -> Client RPCs ---
@rpc("authority", "reliable")
func _rpc_lobby_state(players: Dictionary, started: bool, p_seed: int, p_fill_bots: bool, p_map_id: String, p_queue_size: int = 1) -> void:
	lobby_players = players.duplicate(true)
	match_in_progress = started
	map_seed = p_seed
	fill_bots = p_fill_bots
	queue_size = p_queue_size if (p_queue_size in [1, 2, 4]) else 1
	if BRMapRegistry.has_id(p_map_id):
		map_id = p_map_id
	lobby_updated.emit(lobby_players, started, map_seed, fill_bots, map_id)

@rpc("authority", "reliable")
func _rpc_match_started(p_seed: int, local_actor_id: int, p_map_id: String, p_queue_size: int = 1) -> void:
	map_seed = p_seed
	queue_size = p_queue_size if (p_queue_size in [1, 2, 4]) else 1
	if BRMapRegistry.has_id(p_map_id):
		map_id = p_map_id
	match_in_progress = true
	match_started.emit(map_seed, local_actor_id, map_id)

@rpc("authority", "reliable")
func _rpc_leaderboard_data(rows: Array, metric: String) -> void:
	leaderboard_received.emit(rows, metric, true)

@rpc("authority", "unreliable")
func _rpc_team_ping_broadcast(team_id: int, sender_name: String, px: float, py: float, label: String) -> void:
	team_ping_received.emit(team_id, sender_name, Vector2(px, py), label)

@rpc("authority", "unreliable_ordered")
func _rpc_snapshot(snapshot: Dictionary) -> void:
	snapshot_received.emit(snapshot)

@rpc("authority", "reliable")
func _rpc_snapshot_reliable(snapshot: Dictionary) -> void:
	snapshot_received.emit(snapshot)

@rpc("authority", "reliable")
func _rpc_kill_event(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int) -> void:
	kill_event_received.emit(killer_name, victim_name, weapon_tag, killer_id, victim_id)

@rpc("authority", "unreliable")
func _rpc_fx_event(kind: String, px: float, py: float, dx: float, dy: float, radius: float, color_hex: String, actor_id: int, animal_k: String) -> void:
	fx_event_received.emit(kind, Vector2(px, py), Vector2(dx, dy), radius, color_hex, actor_id, animal_k)

@rpc("authority", "unreliable")
func _rpc_dmg_event(px: float, py: float, amount: int, tag: String, color_hex: String, target_id: int) -> void:
	damage_event_received.emit(Vector2(px, py), amount, tag, color_hex, target_id)

@rpc("authority", "reliable")
func _rpc_match_over(summary: Dictionary) -> void:
	match_in_progress = false
	match_over_received.emit(summary)
