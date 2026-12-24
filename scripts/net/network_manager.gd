extends Node

# Autoload singleton managing ENetMultiplayerPeer sessions for up to 50 BR players.
# Supports SOLO (offline + 49 bots), HOST (listen server), CLIENT, and DEDICATED (--server).

enum NetMode { SOLO, HOST, CLIENT, DEDICATED }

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
	return mode == NetMode.SOLO or mode == NetMode.HOST or mode == NetMode.DEDICATED

func is_online() -> bool:
	return mode != NetMode.SOLO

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
	if mode == NetMode.CLIENT and multiplayer.multiplayer_peer != null:
		_rpc_request_leaderboard.rpc_id(1, key)
	elif mode == NetMode.HOST or mode == NetMode.DEDICATED:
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
	if mode != NetMode.HOST and mode != NetMode.DEDICATED:
		return
	var total_p: int = int(summary.get("total_players", BRTypes.MAX_PLAYERS))
	var res_arr = summary.get("results", [])
	if res_arr is Array:
		for r in res_arr:
			if r is Dictionary:
				server_lb.record_player_result(str(r.get("name", "")), str(r.get("animal", "lion")), int(r.get("placement", total_p)), total_p, int(r.get("kills", 0)))

func send_client_input(move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if mode != NetMode.CLIENT or multiplayer.multiplayer_peer == null:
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
	if not is_authority():
		return
	lobby_players[peer_id] = {"name": "Player_%d" % peer_id, "animal": "lion", "armor_tier": 0, "skin_idx": 0, "actor_id": 0}
	_broadcast_lobby()

func _on_peer_disconnected(peer_id: int) -> void:
	if not is_authority():
		return
	lobby_players.erase(peer_id)
	_broadcast_lobby()

func _on_connected_to_server() -> void:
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
	server_input_received.emit(sender, mv, aim_ang, want_attack, want_ability, want_dash)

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
