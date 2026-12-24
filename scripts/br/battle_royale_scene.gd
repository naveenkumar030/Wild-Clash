class_name BattleRoyaleScene
extends Node2D

signal exit_to_lobby
signal inventory_requested(br_stats: Dictionary)
signal settings_requested
signal match_completed_profile(match_res: Dictionary)

var world := BRWorldConfig.new()
var sim: BRSimulation = null
var renderer: BRWorldRenderer = null
var cam: Camera2D = null
var hud: BRHud = null

var local_actor_id: int = 1
var local_team_id: int = 1
var queue_size: int = BRTypes.QUEUE_SOLO
var _reward_reported: bool = false
var _last_local_stats: Dictionary = {}
var spectating: bool = false
var spectate_actor_id: int = -1
var low_quality: bool = false
var screen_shake_enabled: bool = true
var show_damage_pops: bool = true
var show_weather_fx: bool = true
var touch_mode: String = "auto"
var match_ended_shown: bool = false
var _last_local_hp: int = -1

var _snap_accum: float = 0.0
var _input_accum: float = 0.0
var _ping_accum: float = 0.0
var _opp_banner_clear_t: float = -1.0
var _last_sent_move := Vector2.ZERO
var _last_sent_aim: float = 0.0
var _last_sent_atk: bool = false
var _shake: float = 0.0
var _want_ability: bool = false
var _want_dash: bool = false
var _touch_attack: bool = false
var _total_players: int = BRTypes.MAX_PLAYERS
var _last_summary: Dictionary = {}
var _is_dedicated: bool = false
var _dedicated_restart_t: float = -1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_is_dedicated = (NetworkManager.mode == NetworkManager.NetMode.DEDICATED)

	renderer = BRWorldRenderer.new()
	renderer.low_quality = low_quality
	renderer.show_damage_pops = show_damage_pops
	add_child(renderer)

	if not _is_dedicated:
		cam = Camera2D.new()
		cam.enabled = true
		cam.position = Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
		add_child(cam)

		hud = BRHud.new()
		hud.low_quality = low_quality
		hud.show_weather_fx = show_weather_fx
		hud.touch_mode = touch_mode
		hud.leave_pressed.connect(_on_leave)
		hud.mute_pressed.connect(_on_mute)
		hud.quality_toggled.connect(_on_quality_toggle)
		hud.inventory_pressed.connect(_on_inventory_pressed)
		hud.settings_pressed.connect(func() -> void: settings_requested.emit())
		hud.ping_pressed.connect(_send_rally_ping)
		hud.play_again_pressed.connect(_on_play_again)
		hud.spectate_pressed.connect(_on_spectate)
		hud.ability_triggered.connect(func() -> void: _want_ability = true)
		hud.dash_triggered.connect(func() -> void: _want_dash = true)
		hud.attack_state_changed.connect(func(holding: bool) -> void: _touch_attack = holding)
		add_child(hud)

	NetworkManager.server_input_received.connect(_on_server_input)
	NetworkManager.snapshot_received.connect(_on_snapshot_received)
	NetworkManager.kill_event_received.connect(_on_kill_event)
	NetworkManager.fx_event_received.connect(_on_fx_event)
	NetworkManager.damage_event_received.connect(_on_dmg_event)
	NetworkManager.match_over_received.connect(_on_match_over)
	NetworkManager.team_ping_received.connect(_on_team_ping)
	NetworkManager.opponent_connection_changed.connect(_on_opponent_status)
	NetworkManager.duel_rtt_updated.connect(_on_duel_rtt)
	NetworkManager.server_disconnected.connect(_on_leave)

func start_match(map_seed: int, p_local_actor_id: int, p_map_id: String = "") -> void:
	local_actor_id = p_local_actor_id
	local_team_id = 1
	queue_size = NetworkManager.queue_size
	_reward_reported = false
	_last_local_stats = {"kills": 0, "damage_dealt": 0, "crates_broken": 0, "hidden_found": 0, "evolutions": 0, "placement": BRTypes.MAX_PLAYERS, "duration": 0.0, "animal": NetworkManager.local_animal}
	spectating = false
	spectate_actor_id = -1
	match_ended_shown = false
	_last_local_hp = -1
	_dedicated_restart_t = -1.0
	_snap_accum = 0.0
	_input_accum = 0.0
	_want_ability = false
	_want_dash = false
	_touch_attack = false

	var chosen_map: String = p_map_id if (not p_map_id.is_empty() and BRMapRegistry.has_id(p_map_id)) else NetworkManager.map_id
	world = BRWorldConfig.new()
	world.build(map_seed, chosen_map)
	if renderer != null:
		renderer.low_quality = low_quality
		renderer.bind_world(world)
		renderer.local_actor_id = local_actor_id
		renderer.queue_size = queue_size
		renderer.trail_color = SkinRegistry.get_trail(NetworkManager.local_trail)["color"]
		renderer.render_actors.clear()
		renderer.render_pickups = PackedInt32Array()
	if hud != null:
		hud.world = world
		hud.queue_size = queue_size
		hud.teammates.clear()
		hud.ping_dots.clear()
		hud.minimap_texture = renderer.map_renderer.minimap_texture if (renderer != null and renderer.map_renderer != null) else null
		hud.biome_label = world.map_def.display_name if world.map_def != null else chosen_map.to_upper()
		hud.weather_id = "clear"
		hud.terrain_label = ""
		hud.hide_result()
		hud.kill_feed.clear()
		hud.spectating_name = ""
		hud.set_quality(low_quality)
		var q_lbl: String = BRTypes.queue_label(queue_size)
		match NetworkManager.mode:
			NetworkManager.NetMode.SOLO: hud.mode_tag = "%s • 49 BOTS" % q_lbl
			NetworkManager.NetMode.HOST: hud.mode_tag = "%s • HOST" % q_lbl
			NetworkManager.NetMode.CLIENT: hud.mode_tag = "%s • ONLINE" % q_lbl
			NetworkManager.NetMode.DUEL_CLIENT: hud.mode_tag = "1v1 • %s" % NetworkManager.duel_room_code
			_: hud.mode_tag = "DEDICATED"
		hud.net_status_text = ""
		hud.rtt_ms = NetworkManager.last_rtt_ms if NetworkManager.is_duel_client() else -1

	if NetworkManager.is_authority():
		sim = BRSimulation.new()
		sim.kill_occurred.connect(_on_sim_kill)
		sim.fx_occurred.connect(_on_sim_fx)
		sim.dmg_occurred.connect(_on_sim_dmg)
		sim.match_ended.connect(_on_sim_match_ended)
		sim.setup_match(world, NetworkManager.lobby_players, NetworkManager.fill_bots, map_seed, queue_size)
		_total_players = sim.actors.size()
		if hud != null:
			hud.total_players = _total_players
			hud.alive_teams = sim.alive_teams
		if sim.actor_by_id.has(local_actor_id):
			local_team_id = int(sim.actors[int(sim.actor_by_id[local_actor_id])]["team_id"])
			if renderer != null:
				renderer.local_team_id = local_team_id
		# Push initial snapshot immediately so spawn frame has zero delay!
		_broadcast_snapshots(true)
	else:
		sim = null
		_total_players = BRTypes.MAX_PLAYERS
		if hud != null:
			hud.total_players = _total_players

func apply_options(opts: Dictionary) -> void:
	low_quality = bool(opts.get("low_quality", low_quality))
	screen_shake_enabled = bool(opts.get("screen_shake", true))
	show_damage_pops = bool(opts.get("damage_pops", true))
	show_weather_fx = bool(opts.get("weather_fx", true))
	touch_mode = str(opts.get("touch_mode", "auto"))
	if renderer != null:
		renderer.low_quality = low_quality
		renderer.show_damage_pops = show_damage_pops
	if hud != null:
		hud.set_quality(low_quality)
		hud.show_weather_fx = show_weather_fx
		hud.touch_mode = touch_mode
		hud.set_muted(Sfx.muted)

func set_quality(is_low: bool) -> void:
	low_quality = is_low
	if renderer != null:
		renderer.low_quality = low_quality
	if hud != null:
		hud.set_quality(low_quality)

func _on_inventory_pressed() -> void:
	var kit: Dictionary = {}
	if renderer != null and renderer.render_actors.has(local_actor_id):
		var ra: Dictionary = renderer.render_actors[local_actor_id]
		kit = {
			"animal": ra["animal"], "hp": ra["hp"], "max_hp": ra["max_hp"],
			"stamina": ra.get("stamina", 100), "max_stamina": ra.get("max_stamina", 100),
			"shield": ra["shield"], "evo_stage": ra["evo_stage"], "kills": ra["kills"],
		}
	inventory_requested.emit(kit)

func _physics_process(delta: float) -> void:
	var dt: float = minf(0.05, delta)

	# Dedicated server auto-restart cycle after match over
	if _is_dedicated and _dedicated_restart_t >= 0.0:
		_dedicated_restart_t -= dt
		if _dedicated_restart_t <= 0.0:
			_dedicated_restart_t = -1.0
			NetworkManager.trigger_start_match()
			start_match(NetworkManager.map_seed, 0, NetworkManager.map_id)
		return

	# Read local player controls (PC + Android virtual stick)
	if not _is_dedicated and not spectating and local_actor_id > 0:
		_handle_local_input(dt)

	if NetworkManager.is_duel_client():
		_ping_accum += dt
		if _ping_accum >= 1.5:
			_ping_accum = 0.0
			NetworkManager.send_duel_ping()
	if _opp_banner_clear_t >= 0.0:
		_opp_banner_clear_t -= dt
		if _opp_banner_clear_t <= 0.0:
			_opp_banner_clear_t = -1.0
			if hud != null:
				hud.net_status_text = ""

	# Run authoritative simulation on Solo / Host / Dedicated server
	if NetworkManager.is_authority() and sim != null:
		sim.step(dt)
		_snap_accum += dt
		if _snap_accum >= BRTypes.SNAPSHOT_INTERVAL:
			_snap_accum = 0.0
			_broadcast_snapshots(false)

	# Smooth top-down camera follow + Eagle vision zoom-out + screen shake
	if cam != null:
		_update_camera(dt)

func _handle_local_input(dt: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_action_pressed("br_move_left"): mv.x -= 1.0
	if Input.is_action_pressed("br_move_right"): mv.x += 1.0
	if Input.is_action_pressed("br_move_up"): mv.y -= 1.0
	if Input.is_action_pressed("br_move_down"): mv.y += 1.0
	if hud != null and hud.joy_vector.length_squared() > 0.01:
		mv = hud.joy_vector
	if mv.length_squared() > 1.0:
		mv = mv.normalized()

	var aim_ang: float = mv.angle() if mv.length_squared() > 0.04 else 0.0
	var local_ra: Dictionary = renderer.render_actors.get(local_actor_id, {})
	if not local_ra.is_empty():
		aim_ang = float(local_ra.get("aim", 0.0))
		if mv.length_squared() > 0.04 and (hud != null and hud.joy_vector.length_squared() > 0.01):
			aim_ang = mv.angle()
		elif not DisplayServer.is_touchscreen_available():
			var mouse_w: Vector2 = get_global_mouse_position()
			var diff: Vector2 = mouse_w - (local_ra["pos"] as Vector2)
			if diff.length_squared() > 16.0:
				aim_ang = diff.angle()
		elif mv.length_squared() > 0.04:
			aim_ang = mv.angle()

	if Input.is_action_just_pressed("br_ability"):
		_want_ability = true
	if Input.is_action_just_pressed("br_dash"):
		_want_dash = true
	if InputMap.has_action("br_ping") and Input.is_action_just_pressed("br_ping"):
		_send_rally_ping()
	if InputMap.has_action("br_inventory") and Input.is_action_just_pressed("br_inventory"):
		_on_inventory_pressed()
	if InputMap.has_action("br_settings") and Input.is_action_just_pressed("br_settings"):
		settings_requested.emit()
	var want_atk: bool = _touch_attack or (not DisplayServer.is_touchscreen_available() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

	var send_ab: bool = _want_ability
	var send_da: bool = _want_dash
	_want_ability = false
	_want_dash = false

	if NetworkManager.is_authority() and sim != null:
		sim.apply_actor_input(local_actor_id, mv, aim_ang, want_atk, send_ab, send_da)
	else:
		_input_accum += dt
		var changed: bool = (mv.distance_squared_to(_last_sent_move) > 0.0025 or absf(aim_ang - _last_sent_aim) > 0.05 or want_atk != _last_sent_atk)
		if send_ab or send_da or (changed and _input_accum >= 0.05) or _input_accum >= 0.25:
			_input_accum = 0.0
			_last_sent_move = mv
			_last_sent_aim = aim_ang
			_last_sent_atk = want_atk
			NetworkManager.send_client_input(mv, aim_ang, want_atk, send_ab, send_da)

func _update_camera(dt: float) -> void:
	var target_id: int = local_actor_id
	if spectating:
		if spectate_actor_id <= 0 or not renderer.render_actors.has(spectate_actor_id) or (int(renderer.render_actors[spectate_actor_id]["flags"]) & BRSimulation.FLAG_ALIVE) == 0:
			# Pick next alive actor to spectate
			spectate_actor_id = -1
			for aid in renderer.render_actors.keys():
				if (int(renderer.render_actors[aid]["flags"]) & BRSimulation.FLAG_ALIVE) != 0:
					spectate_actor_id = int(aid)
					break
		target_id = spectate_actor_id

	var target_pos: Vector2 = cam.position
	var zoom_target: float = 0.96
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 600.0:
		zoom_target = 0.72 # wider FOV on portrait phones so fights feel readable!
	if renderer.render_actors.has(target_id):
		var ra: Dictionary = renderer.render_actors[target_id]
		target_pos = ra["pos"] as Vector2
		var def: AnimalAbilityDef = AnimalRegistry.get_def(str(ra["animal"]))
		zoom_target /= def.vision_bonus
		if hud != null:
			hud.spectating_name = str(ra["name"]) if (spectating and target_id != local_actor_id) else ""
	cam.zoom = cam.zoom.lerp(Vector2(zoom_target, zoom_target), minf(1.0, dt * 4.5))
	cam.position = cam.position.lerp(target_pos, minf(1.0, dt * 10.0))

	var shake_off := Vector2.ZERO
	if screen_shake_enabled and _shake > 0.01:
		_shake = maxf(0.0, _shake - dt * 28.0)
		shake_off = Vector2(_rng.randf_range(-_shake, _shake), _rng.randf_range(-_shake, _shake))
	else:
		_shake = 0.0
	cam.offset = shake_off

	renderer.focus_pos = cam.position
	renderer.cam_half_size = (vp * 0.5) / maxf(0.35, cam.zoom.x)

	if hud != null:
		hud.player_pos = target_pos
		if renderer.render_actors.has(target_id):
			var ra: Dictionary = renderer.render_actors[target_id]
			var def: AnimalAbilityDef = AnimalRegistry.get_def(str(ra["animal"]))
			var cur_hp_i: int = int(ra["hp"])
			if target_id == local_actor_id:
				if _last_local_hp > 0 and cur_hp_i < _last_local_hp:
					hud.flash_damage(0.55)
				_last_local_hp = cur_hp_i
			hud.player_aim = float(ra["aim"])
			hud.hp = cur_hp_i
			hud.max_hp = int(ra["max_hp"])
			hud.stamina = int(ra.get("stamina", int(def.max_stamina)))
			hud.max_stamina = int(ra.get("max_stamina", int(def.max_stamina)))
			hud.atk_stam_cost = def.attack_stamina_cost
			hud.ab_stam_cost = def.ability_stamina_cost
			hud.dash_stam_cost = def.dash_stamina_cost
			hud.shield = int(ra["shield"])
			hud.evo_stage = int(ra["evo_stage"])
			hud.evo_title = def.get_stage_name(int(ra["evo_stage"])).to_upper()
			hud.strong_txt = CombatMath.format_matchup_list(def.strong_against)
			hud.weak_txt = CombatMath.format_matchup_list(def.weak_against)
			hud.xp_norm = float(ra["xp_norm"])
			var t_id: int = world.get_terrain_at(target_pos)
			if not world.find_hidden_at(target_pos).is_empty():
				hud.terrain_label = "HIDDEN"
			else:
				hud.terrain_label = str(BRTypes.TERRAIN_LABELS.get(t_id, ""))
			hud.ab_cd = float(ra["ab_cd"])
			hud.ab_max_cd = def.ability_cd
			hud.ab_name = def.ability_name
			hud.dash_cd = float(ra["dash_cd"])
			hud.dash_max_cd = def.dash_cd
			hud.animal_name = def.display_name.to_upper()
			hud.animal_col = def.accent_color
			hud.kills = int(ra["kills"])

func _broadcast_snapshots(instant_lerp: bool) -> void:
	if sim == null:
		return
	# Local host/solo snapshot
	if not _is_dedicated and local_actor_id > 0:
		var local_snap: Dictionary = sim.build_snapshot_for(local_actor_id)
		_apply_snapshot_to_ui(local_snap, instant_lerp)
	# Remote connected peers (interest-managed per peer!)
	if NetworkManager.mode == NetworkManager.NetMode.HOST or NetworkManager.mode == NetworkManager.NetMode.DEDICATED:
		for pid in NetworkManager.lobby_players.keys():
			var p_int: int = int(pid)
			if p_int == 1 and NetworkManager.mode == NetworkManager.NetMode.HOST:
				continue
			var aid: int = int(sim.peer_to_actor.get(p_int, -1))
			if aid > 0:
				var snap: Dictionary = sim.build_snapshot_for(aid)
				NetworkManager.send_snapshot_to_peer(p_int, snap)

func _apply_snapshot_to_ui(snap: Dictionary, instant_lerp: bool) -> void:
	if renderer != null:
		renderer.apply_snapshot(snap, instant_lerp)
	if hud != null:
		var h: Array = snap.get("h", [])
		if h.size() >= 10:
			hud.alive_count = int(h[0])
			hud.zone_center = Vector2(float(h[1]), float(h[2]))
			hud.zone_radius = float(h[3])
			hud.next_center = Vector2(float(h[4]), float(h[5]))
			hud.next_radius = float(h[6])
			hud.zone_phase = int(h[7]) + 1
			hud.zone_timer = float(h[8]) * 0.1
			hud.zone_shrinking = (int(h[9]) == 1)
		if h.size() >= 12:
			hud.weather_id = str(h[11])
		if h.size() >= 14:
			hud.alive_teams = int(h[12])
			hud.queue_size = int(h[13])
			queue_size = int(h[13])
		if renderer != null:
			local_team_id = renderer.local_team_id
			hud.ping_dots = renderer.get_active_pings()
			var mates: Array[Dictionary] = []
			if queue_size > 1:
				for aid in renderer.render_actors.keys():
					if int(aid) == local_actor_id:
						continue
					var mra: Dictionary = renderer.render_actors[aid]
					if int(mra.get("team_id", -1)) == local_team_id:
						mates.append({
							"name": str(mra["name"]),
							"hp": int(mra["hp"]),
							"max_hp": int(mra["max_hp"]),
							"alive": (int(mra["flags"]) & BRSimulation.FLAG_ALIVE) != 0,
							"pos": mra["pos"] as Vector2,
						})
			hud.teammates = mates
	# Check if local player was eliminated -> show result card (with Spectate button!)
	if not _is_dedicated and not match_ended_shown and renderer != null and renderer.render_actors.has(local_actor_id):
		var me: Dictionary = renderer.render_actors[local_actor_id]
		if (int(me["flags"]) & BRSimulation.FLAG_ALIVE) == 0 and int(me["placement"]) > 1:
			match_ended_shown = true
			var prog_note: String = _emit_match_result_once(int(me["placement"]), int(me["kills"]), str(me["animal"]))
			if hud != null:
				hud.show_result(
					"ELIMINATED  #%d" % int(me["placement"]),
					"Out of %d wild contenders" % _total_players,
					"KOs: %d  •  Evo Stage: %d%s" % [int(me["kills"]), int(me["evo_stage"]) + 1, prog_note],
					true,
					NetworkManager.mode == NetworkManager.NetMode.SOLO,
					false
				)

func _emit_match_result_once(placement: int, kills: int, animal: String) -> String:
	if _reward_reported or _is_dedicated:
		return ""
	_reward_reported = true
	var res: Dictionary = {
		"placement": placement,
		"total_players": _total_players,
		"kills": kills,
		"animal": animal,
		"queue_size": queue_size,
		"map_id": world.map_def.id if (world != null and world.map_def != null) else "forest",
		"duration": sim.match_time if sim != null else 0.0,
		"damage_dealt": 0, "crates_broken": 0, "hidden_found": 0, "evolutions": 0,
	}
	if sim != null and sim.actor_by_id.has(local_actor_id):
		var ma: Dictionary = sim.actors[int(sim.actor_by_id[local_actor_id])]
		res["damage_dealt"] = int(round(float(ma["dmg_dealt"])))
		res["crates_broken"] = int(ma["crates_broken"])
		res["hidden_found"] = int(ma["hidden_found"])
		res["evolutions"] = int(ma["evos_done"])
	match_completed_profile.emit(res)
	return ""

func _send_rally_ping() -> void:
	if queue_size <= 1 or renderer == null or not renderer.render_actors.has(local_actor_id):
		return
	var pos: Vector2 = renderer.render_actors[local_actor_id]["pos"] as Vector2
	NetworkManager.send_team_ping(local_team_id, pos, "RALLY")
	Sfx.ui_click()

func _on_team_ping(t_id: int, sender_name: String, pos: Vector2, label: String) -> void:
	if renderer == null or _is_dedicated:
		return
	if queue_size > 1 and t_id == local_team_id:
		renderer.add_team_ping(pos, sender_name, label)

# --- Signal handlers ---
func _on_server_input(peer_id: int, move_vec: Vector2, aim_ang: float, want_attack: bool, want_ability: bool, want_dash: bool) -> void:
	if sim != null:
		sim.apply_peer_input(peer_id, move_vec, aim_ang, want_attack, want_ability, want_dash)

func _on_snapshot_received(snap: Dictionary) -> void:
	if not NetworkManager.is_authority():
		_apply_snapshot_to_ui(snap, false)

func _on_sim_kill(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int) -> void:
	NetworkManager.broadcast_kill(killer_name, victim_name, weapon_tag, killer_id, victim_id)

func _on_sim_fx(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String) -> void:
	var audience: Array[int] = []
	var cull_r_sq: float = pow(BRTypes.INTEREST_RADIUS + radius, 2.0)
	if NetworkManager.mode == NetworkManager.NetMode.HOST or NetworkManager.mode == NetworkManager.NetMode.DEDICATED:
		for pid in NetworkManager.lobby_players.keys():
			var p_int: int = int(pid)
			var aid: int = int(sim.peer_to_actor.get(p_int, -1))
			if aid > 0 and sim.actor_by_id.has(aid):
				var ap: Vector2 = sim.actors[int(sim.actor_by_id[aid])]["pos"] as Vector2
				if ap.distance_squared_to(pos) <= cull_r_sq:
					audience.append(p_int)
	NetworkManager.broadcast_fx(kind, pos, dir, radius, color_hex, actor_id, animal_k, audience, true)

func _on_sim_dmg(pos: Vector2, amount: int, tag: String, color_hex: String, target_id: int) -> void:
	var audience: Array[int] = []
	var cull_r_sq: float = BRTypes.INTEREST_RADIUS * BRTypes.INTEREST_RADIUS
	if NetworkManager.mode == NetworkManager.NetMode.HOST or NetworkManager.mode == NetworkManager.NetMode.DEDICATED:
		for pid in NetworkManager.lobby_players.keys():
			var p_int: int = int(pid)
			var aid: int = int(sim.peer_to_actor.get(p_int, -1))
			if aid > 0 and sim.actor_by_id.has(aid):
				var ap: Vector2 = sim.actors[int(sim.actor_by_id[aid])]["pos"] as Vector2
				if ap.distance_squared_to(pos) <= cull_r_sq:
					audience.append(p_int)
	NetworkManager.broadcast_dmg(pos, amount, tag, color_hex, target_id, audience, true)

func _on_dmg_event(pos: Vector2, amount: int, tag: String, color_hex: String, _target_id: int) -> void:
	if renderer == null or _is_dedicated:
		return
	renderer.spawn_damage_pop(pos, amount, tag, color_hex)
	if (tag == "STRONG!" or tag == "AMBUSH!") and pos.distance_squared_to(renderer.focus_pos) < 102400.0:
		_shake = maxf(_shake, 4.5)

func _on_sim_match_ended(summary: Dictionary) -> void:
	if _is_dedicated:
		print("[WildClash Server] Match ended. Winner: %s (%s). Restarting in 6s..." % [str(summary.get("winner_name", "?")), str(summary.get("winner_animal", "?"))])
		_dedicated_restart_t = 6.0
	NetworkManager.broadcast_match_over(summary)

func _on_kill_event(killer_name: String, victim_name: String, weapon_tag: String, killer_id: int, victim_id: int) -> void:
	if hud == null:
		return
	var hl: bool = (killer_id == local_actor_id or victim_id == local_actor_id)
	hud.push_kill_feed(killer_name, victim_name, weapon_tag, hl)
	if killer_id == local_actor_id:
		Sfx.br_kill()
		_shake = maxf(_shake, 7.0)

func _on_fx_event(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int, animal_k: String) -> void:
	if renderer == null or _is_dedicated:
		return
	renderer.spawn_fx(kind, pos, dir, radius, color_hex, actor_id)
	var dist: float = pos.distance_to(renderer.focus_pos)
	var vol_s: float = clampf(1.0 - dist / 760.0, 0.0, 1.0)
	if kind == "pickup" and actor_id == local_actor_id:
		Sfx.br_pickup()
	elif kind == "dash" and actor_id == local_actor_id:
		Sfx.br_dash()
	elif kind == "evo" and actor_id == local_actor_id:
		Sfx.evo(1)
	elif kind == "quake" or kind == "dive":
		if vol_s > 0.2:
			_shake = maxf(_shake, 9.0 * vol_s)
			Sfx.br_ability(animal_k, vol_s)
	elif kind == "ring" or kind == "lunge" or kind == "shield":
		if actor_id == local_actor_id or vol_s > 0.45:
			Sfx.br_ability(animal_k, vol_s)
	elif kind.begins_with("slash") and actor_id == local_actor_id:
		Sfx.hit()

func _on_match_over(summary: Dictionary) -> void:
	_last_summary = summary
	if hud == null:
		return
	var winner_id: int = int(summary.get("winner_id", -1))
	var win_team: int = int(summary.get("winning_team", -1))
	var is_win: bool = (winner_id == local_actor_id) or (queue_size > 1 and win_team > 0 and win_team == local_team_id)
	if is_win:
		Sfx.win()
	match_ended_shown = true
	var my_kills: int = 0
	var my_animal: String = NetworkManager.local_animal
	var my_place: int = 1 if is_win else _total_players
	if renderer != null and renderer.render_actors.has(local_actor_id):
		var me: Dictionary = renderer.render_actors[local_actor_id]
		my_kills = int(me["kills"])
		my_animal = str(me["animal"])
		my_place = 1 if is_win else int(me["placement"])
	_emit_match_result_once(my_place, my_kills, my_animal)
	var top_lines: Array[String] = []
	var top_arr: Array = summary.get("top", [])
	for ti in mini(3, top_arr.size()):
		var tp: Dictionary = top_arr[ti]
		top_lines.append("#%d %s (%s) — %d KOs" % [int(tp.get("placement", ti + 1)), str(tp.get("name", "?")), str(tp.get("animal", "lion")).capitalize(), int(tp.get("kills", 0))])
	var top_str: String = ("\n" + "\n".join(top_lines)) if not top_lines.is_empty() else ""
	hud.show_result(
		"VICTORY ROYALE! #1" if is_win else "MATCH OVER  #%d" % my_place,
		"Champion: %s (%s)" % [str(summary.get("winner_name", "?")), str(summary.get("winner_animal", "lion")).capitalize()],
		"Your KOs: %d  •  Players: %d  •  Time: %s%s" % [my_kills, int(summary.get("total_players", _total_players)), GameData.format_clock(float(summary.get("duration", 0.0))), top_str],
		false,
		NetworkManager.is_authority() or NetworkManager.is_duel_client(),
		is_win
	)

func _on_opponent_status(status: String, seconds_left: int) -> void:
	if hud == null:
		return
	match status:
		"disconnected":
			_opp_banner_clear_t = -1.0
			hud.net_status_text = "OPPONENT DISCONNECTED — %ds to reconnect" % seconds_left
		"reconnected":
			_opp_banner_clear_t = 2.5
			hud.net_status_text = "OPPONENT RECONNECTED!"
		"left":
			_opp_banner_clear_t = 3.0
			hud.net_status_text = "OPPONENT LEFT THE ROOM"

func _on_duel_rtt(ms: int) -> void:
	if hud != null:
		hud.rtt_ms = ms

func append_reward_summary(rew: Dictionary) -> void:
	if hud == null or rew.is_empty():
		return
	var parts: Array[String] = [
		"+%d XP" % int(rew.get("xp_gained", 0)),
		"+%d Coins" % int(rew.get("coins_gained", 0)),
		"%+d RP (%s)" % [int(rew.get("rp_delta", 0)), str(rew.get("rank", "SILVER"))],
	]
	if not str(rew.get("box", "")).is_empty():
		parts.append("+" + str(rew["box"]))
	if int(rew.get("level_ups", 0)) > 0:
		parts.append("LEVEL %d!" % int(rew.get("new_level", 1)))
	if int(rew.get("missions_ready", 0)) > 0:
		parts.append("%d QUEST DONE!" % int(rew["missions_ready"]))
	hud._end_stats.text += "\n\n" + " • ".join(parts)

func _on_play_again() -> void:
	if NetworkManager.is_duel_client():
		NetworkManager.request_duel_rematch()
		if hud != null:
			hud.net_status_text = "REMATCH REQUESTED — waiting for opponent..."
	elif NetworkManager.is_authority():
		NetworkManager.trigger_start_match()
		start_match(NetworkManager.map_seed, local_actor_id, NetworkManager.map_id)

func _on_spectate() -> void:
	spectating = true
	spectate_actor_id = -1

func _on_mute() -> void:
	Sfx.unlock()
	Sfx.muted = not Sfx.muted
	if hud != null:
		hud.set_muted(Sfx.muted)

func _on_quality_toggle() -> void:
	set_quality(not low_quality)

func _on_leave() -> void:
	if NetworkManager.is_duel_client():
		NetworkManager.leave_private_room()
	else:
		NetworkManager.leave_session()
	exit_to_lobby.emit()
