class_name BRLobbyView
extends Control

signal back_pressed
signal launch_match_requested(mode: int, ip: String, port: int, fill_bots: bool, player_name: String, animal_k: String)
signal quality_changed(is_low: bool)
signal open_animal_select_pressed
signal open_inventory_pressed
signal open_settings_pressed
signal open_customization_pressed
signal open_missions_pressed
signal open_leaderboard_pressed

var selected_animal: String = "lion"
var selected_map: String = "forest"
var selected_mode: int = NetworkManager.NetMode.SOLO
var selected_queue: int = BRTypes.QUEUE_SOLO
var player_name: String = "WildHunter"
var fill_bots: bool = true
var low_quality: bool = false
var campaign_data: CampaignData = null
var profile: PlayerProfile = null

var _t: float = 0.0
var _panel: PanelContainer = null
var _preview: Control = null
var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _bots_chk: CheckButton = null
var _qual_btn: GlossyButton = null
var _status_lbl: Label = null
var _roster_lbl: Label = null
var _ability_lbl: Label = null
var _passive_lbl: Label = null
var _stats_lbl: Label = null
var _btn_play: GlossyButton = null
var _btn_connect: GlossyButton = null
var _animal_btns: Dictionary = {}
var _map_btns: Dictionary = {}
var _map_desc_lbl: Label = null
var _mode_btns: Array[GlossyButton] = []
var _queue_btns: Dictionary = {}
var _profile_lbl: Label = null
var _btn_missions: GlossyButton = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	player_name = NetworkManager.local_name
	selected_animal = NetworkManager.local_animal
	selected_map = NetworkManager.map_id if BRMapRegistry.has_id(NetworkManager.map_id) else "forest"

	var bg := ColorRect.new()
	bg.color = Color("#0c2018")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var b_back := GlossyButton.new()
	b_back.setup("BACK", "glass", "back", 11, 9.0, 3.0)
	b_back.custom_minimum_size = Vector2(76, 34)
	b_back.icon_size = 5.5
	b_back.pressed.connect(func() -> void:
		NetworkManager.leave_session()
		back_pressed.emit()
	)
	hdr.add_child(b_back)

	var title := Label.new()
	title.text = "BATTLE ROYALE • 50P"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#ffd54f"))
	hdr.add_child(title)

	_qual_btn = GlossyButton.new()
	_qual_btn.setup("GFX: HI", "glass", "", 10, 8.0, 3.0)
	_qual_btn.custom_minimum_size = Vector2(72, 34)
	_qual_btn.pressed.connect(func() -> void:
		low_quality = not low_quality
		_qual_btn.set_label("GFX: LOW" if low_quality else "GFX: HI")
		quality_changed.emit(low_quality)
	)
	hdr.add_child(_qual_btn)

	var b_set := IconButton.new()
	b_set.setup("gear", "Settings")
	b_set.custom_minimum_size = Vector2(34, 34)
	b_set.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_settings_pressed.emit()
	)
	hdr.add_child(b_set)
	root_v.add_child(hdr)

	# Profile Progress Strip (Level • Rank • Wins • KOs)
	var p_bar := PanelContainer.new()
	p_bar.add_theme_stylebox_override("panel", UITheme.pill_box(UITheme.BG_CARD, UITheme.GOLD, 9))
	_profile_lbl = Label.new()
	_profile_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_lbl.add_theme_font_size_override("font_size", 11)
	_profile_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	p_bar.add_child(_profile_lbl)
	root_v.add_child(p_bar)

	# Quick Lobby Actions Row: Animal Select & Inventory
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	var b_animals := GlossyButton.new()
	b_animals.setup("ANIMALS", "blue", "star", 10, 8.0, 2.5)
	b_animals.icon_size = 5.0
	b_animals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_animals.custom_minimum_size = Vector2(0, 32)
	b_animals.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_animal_select_pressed.emit()
	)
	act_row.add_child(b_animals)
	var b_inv := GlossyButton.new()
	b_inv.setup("GEAR", "emerald", "shield", 10, 8.0, 2.5)
	b_inv.icon_size = 5.0
	b_inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_inv.custom_minimum_size = Vector2(0, 32)
	b_inv.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_inventory_pressed.emit()
	)
	act_row.add_child(b_inv)
	var b_skins := GlossyButton.new()
	b_skins.setup("SKINS", "glass", "star", 10, 8.0, 2.5)
	b_skins.icon_size = 5.0
	b_skins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_skins.custom_minimum_size = Vector2(0, 32)
	b_skins.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_customization_pressed.emit()
	)
	act_row.add_child(b_skins)
	_btn_missions = GlossyButton.new()
	_btn_missions.setup("QUESTS", "gold", "", 10, 8.0, 2.5)
	_btn_missions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_missions.custom_minimum_size = Vector2(0, 32)
	_btn_missions.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_missions_pressed.emit()
	)
	act_row.add_child(_btn_missions)
	var b_lb := GlossyButton.new()
	b_lb.setup("RANKS", "blue", "", 10, 8.0, 2.5)
	b_lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lb.custom_minimum_size = Vector2(0, 32)
	b_lb.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_leaderboard_pressed.emit()
	)
	act_row.add_child(b_lb)
	root_v.add_child(act_row)

	# Team Queue Selector: SOLO / DUO / SQUAD
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 6)
	for qd in [["SOLO (1)", BRTypes.QUEUE_SOLO], ["DUO (2)", BRTypes.QUEUE_DUO], ["SQUAD (4)", BRTypes.QUEUE_SQUAD]]:
		var qb := GlossyButton.new()
		qb.setup(str(qd[0]), "glass", "", 10, 8.0, 2.5)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 30)
		var qv: int = int(qd[1])
		qb.pressed.connect(func() -> void:
			selected_queue = qv
			NetworkManager.queue_size = qv
			Sfx.ui_click()
			_refresh_ui()
		)
		_queue_btns[qv] = qb
		q_row.add_child(qb)
	root_v.add_child(q_row)

	# Mode tabs: SOLO / HOST / JOIN
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 6)
	var m_defs: Array[Array] = [
		["SOLO (49 BOTS)", NetworkManager.NetMode.SOLO],
		["HOST ONLINE", NetworkManager.NetMode.HOST],
		["JOIN IP", NetworkManager.NetMode.CLIENT],
	]
	for md in m_defs:
		var mb := GlossyButton.new()
		mb.setup(md[0], "glass", "", 11, 10.0, 3.0)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 34)
		var m_val: int = int(md[1])
		mb.pressed.connect(func() -> void: _set_mode(m_val))
		_mode_btns.append(mb)
		m_row.add_child(mb)
	root_v.add_child(m_row)

	# Name + Network settings card
	var net_card := PanelContainer.new()
	net_card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.05, 0.14, 0.10, 0.94), Color(1, 0.77, 0.19, 0.35), 12, 1, 12, 10))
	var net_v := VBoxContainer.new()
	net_v.add_theme_constant_override("separation", 6)
	net_card.add_child(net_v)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var n_lbl := Label.new()
	n_lbl.text = "NAME"
	n_lbl.add_theme_font_size_override("font_size", 11)
	n_lbl.add_theme_color_override("font_color", Color("#ffe885"))
	name_row.add_child(n_lbl)
	_name_edit = LineEdit.new()
	_name_edit.text = player_name
	_name_edit.max_length = 16
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(nt: String) -> void:
		player_name = nt
		_sync_profile()
	)
	name_row.add_child(_name_edit)
	net_v.add_child(name_row)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 6)
	_ip_edit = LineEdit.new()
	_ip_edit.text = NetworkManager.server_ip
	_ip_edit.placeholder_text = "Server IP (e.g. 192.168.1.5)"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_ip_edit)
	_port_edit = LineEdit.new()
	_port_edit.text = str(BRTypes.DEFAULT_PORT)
	_port_edit.custom_minimum_size = Vector2(74, 0)
	_port_edit.placeholder_text = "Port"
	ip_row.add_child(_port_edit)
	net_v.add_child(ip_row)

	var opt_row := HBoxContainer.new()
	_bots_chk = CheckButton.new()
	_bots_chk.text = "Fill empty slots with AI bots (up to 50)"
	_bots_chk.button_pressed = true
	_bots_chk.add_theme_font_size_override("font_size", 11)
	_bots_chk.toggled.connect(func(p: bool) -> void:
		fill_bots = p
		NetworkManager.fill_bots = p
	)
	opt_row.add_child(_bots_chk)
	net_v.add_child(opt_row)

	_btn_connect = GlossyButton.new()
	_btn_connect.setup("CONNECT", "blue", "play", 12, 10.0, 3.0)
	_btn_connect.custom_minimum_size = Vector2(0, 34)
	_btn_connect.pressed.connect(_on_connect_pressed)
	net_v.add_child(_btn_connect)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready: Play instantly vs 49 AI bots."
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color("#6ef7e4"))
	net_v.add_child(_status_lbl)

	_roster_lbl = Label.new()
	_roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster_lbl.add_theme_font_size_override("font_size", 10)
	_roster_lbl.add_theme_color_override("font_color", Color("#d3e8dc"))
	net_v.add_child(_roster_lbl)

	root_v.add_child(net_card)

	# Selected Animal Live Preview & Unique Ability Showcase
	var hero_card := PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.05, 0.14, 0.10, 0.94), Color("#3ae8d0"), 12, 1, 12, 10))
	var hero_h := HBoxContainer.new()
	hero_h.add_theme_constant_override("separation", 12)
	hero_card.add_child(hero_h)

	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(92, 92)
	_preview.draw.connect(_draw_preview)
	hero_h.add_child(_preview)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 3)
	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", Color("#ffe885"))
	info_v.add_child(_stats_lbl)
	_ability_lbl = Label.new()
	_ability_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_lbl.add_theme_font_size_override("font_size", 11)
	_ability_lbl.add_theme_color_override("font_color", Color("#fffdf5"))
	info_v.add_child(_ability_lbl)
	_passive_lbl = Label.new()
	_passive_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passive_lbl.add_theme_font_size_override("font_size", 10)
	_passive_lbl.add_theme_color_override("font_color", Color("#9be8d8"))
	info_v.add_child(_passive_lbl)
	hero_h.add_child(info_v)
	root_v.add_child(hero_card)

	# 8-Animal Picker Grid
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for ak in AnimalRegistry.ORDER:
		var def: AnimalAbilityDef = AnimalRegistry.get_def(ak)
		var ab := GlossyButton.new()
		ab.setup(def.display_name.to_upper(), "glass", "", 10, 9.0, 3.0)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 36)
		var k_cap: String = ak
		ab.pressed.connect(func() -> void:
			selected_animal = k_cap
			Sfx.animal_call(k_cap, 2)
			_sync_profile()
			_refresh_ui()
		)
		_animal_btns[ak] = ab
		grid.add_child(ab)
	root_v.add_child(grid)

	# 5-Biome Map Picker Card
	var map_card := PanelContainer.new()
	map_card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.05, 0.14, 0.10, 0.94), Color(1, 0.77, 0.19, 0.42), 12, 1, 12, 8))
	var map_v := VBoxContainer.new()
	map_v.add_theme_constant_override("separation", 6)
	map_card.add_child(map_v)
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 5)
	for mid in BRMapRegistry.get_order():
		var mdef: BRMapDef = BRMapRegistry.get_def(mid)
		var mbtn := GlossyButton.new()
		mbtn.setup(mid.to_upper(), "glass", "", 9, 8.0, 2.5)
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.custom_minimum_size = Vector2(0, 30)
		var mk: String = mid
		mbtn.pressed.connect(func() -> void:
			selected_map = mk
			NetworkManager.map_id = mk
			Sfx.deploy(2)
			_refresh_ui()
		)
		_map_btns[mid] = mbtn
		map_row.add_child(mbtn)
	map_v.add_child(map_row)
	_map_desc_lbl = Label.new()
	_map_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_desc_lbl.add_theme_font_size_override("font_size", 10)
	_map_desc_lbl.add_theme_color_override("font_color", Color("#d3e8dc"))
	map_v.add_child(_map_desc_lbl)
	root_v.add_child(map_card)

	# Primary Launch CTA
	_btn_play = GlossyButton.new()
	_btn_play.setup("PLAY BATTLE ROYALE (50P)", "gold", "play", 16, 14.0, 5.5)
	_btn_play.custom_minimum_size = Vector2(0, 52)
	_btn_play.pressed.connect(_on_play_pressed)
	root_v.add_child(_btn_play)

	# Bind NetworkManager signals
	NetworkManager.connection_succeeded.connect(_on_net_ok)
	NetworkManager.connection_failed.connect(_on_net_fail)
	NetworkManager.server_disconnected.connect(_on_net_disc)
	NetworkManager.lobby_updated.connect(_on_lobby_updated)

	_set_mode(NetworkManager.NetMode.SOLO)
	_refresh_ui()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += minf(0.05, delta)
	if _preview != null:
		_preview.queue_redraw()

func _sync_profile() -> void:
	var tier: int = campaign_data.get_tier(selected_animal) if campaign_data != null else 0
	var skin_id: String = profile.get_skin_for(selected_animal) if profile != null else "classic"
	NetworkManager.queue_size = selected_queue
	NetworkManager.set_local_profile(player_name, selected_animal, tier, skin_id)

func _set_mode(m: int) -> void:
	if m != NetworkManager.mode and NetworkManager.mode != NetworkManager.NetMode.SOLO:
		NetworkManager.leave_session()
	selected_mode = m
	_sync_profile()
	_refresh_ui()

func _refresh_ui() -> void:
	for i in _mode_btns.size():
		var m_val: int = [NetworkManager.NetMode.SOLO, NetworkManager.NetMode.HOST, NetworkManager.NetMode.CLIENT][i]
		_mode_btns[i].set_style("gold" if selected_mode == m_val else "glass")
	for qv in _queue_btns.keys():
		(_queue_btns[qv] as GlossyButton).set_style("emerald" if selected_queue == int(qv) else "glass")
	if _profile_lbl != null and profile != null:
		var rk: Dictionary = profile.get_rank_info()
		var t_lbl: String = str(SkinRegistry.get_title(profile.equipped_title)["label"])
		_profile_lbl.text = "%s  •  LV %d  •  %s (%d RP)  •  %d W  •  %d KO  •  %dC" % [
			t_lbl, profile.level, str(rk["name"]), int(rk["rp"]),
			int(profile.stats.get("wins", 0)), int(profile.stats.get("kills", 0)),
			campaign_data.coins if campaign_data != null else 0
		]
	if _btn_missions != null and profile != null:
		var claimable: int = profile.count_claimable()
		_btn_missions.set_label("QUEST (%d)" % claimable if claimable > 0 else "QUESTS")
	for ak in _animal_btns.keys():
		(_animal_btns[ak] as GlossyButton).set_style("emerald" if ak == selected_animal else "glass")
	for mid in _map_btns.keys():
		(_map_btns[mid] as GlossyButton).set_style("gold" if mid == selected_map else "glass")
	if _map_desc_lbl != null:
		var mdef: BRMapDef = BRMapRegistry.get_def(selected_map)
		_map_desc_lbl.text = "MAP: %s (%dx%d) — %s  •  Weather: %s" % [
			mdef.display_name, int(mdef.world_size), int(mdef.world_size),
			mdef.subtitle, ", ".join(mdef.weather_pool).to_upper()
		]

	var is_solo: bool = (selected_mode == NetworkManager.NetMode.SOLO)
	var is_host: bool = (selected_mode == NetworkManager.NetMode.HOST)
	var is_client: bool = (selected_mode == NetworkManager.NetMode.CLIENT)
	_ip_edit.visible = is_client
	_port_edit.visible = (is_host or is_client)
	_bots_chk.visible = is_host
	_btn_connect.visible = (is_host or is_client)
	_btn_connect.set_label("HOST SERVER" if (is_host and NetworkManager.mode != NetworkManager.NetMode.HOST) else ("RE-HOST" if is_host else "CONNECT TO HOST"))
	_btn_play.visible = is_solo or (is_host and NetworkManager.mode == NetworkManager.NetMode.HOST)
	_btn_play.set_label("DROP IN • %s (50P)" % BRTypes.queue_label(selected_queue) if is_solo else "START %s (%d/50)" % [BRTypes.queue_label(selected_queue), maxi(1, NetworkManager.lobby_players.size())])

	if is_solo:
		_status_lbl.text = "Offline instant %s match: You + 49 smart AI bots." % BRTypes.queue_label(selected_queue)
		_roster_lbl.text = ""

	var def: AnimalAbilityDef = AnimalRegistry.get_def(selected_animal)
	_stats_lbl.text = "%s • HP %d • STAM %d • DMG %d • RNG %d • SPD %d" % [
		def.display_name.to_upper(), int(def.max_hp), int(def.max_stamina),
		int(def.attack_damage), int(def.attack_range), int(def.base_speed)
	]
	_ability_lbl.text = "ABILITY [Q]: %s (%.1fs CD, %d STAM) — %s\nEVO: %s → %s → %s" % [
		def.ability_name, def.ability_cd, int(def.ability_stamina_cost), def.ability_desc,
		def.get_stage_name(0), def.get_stage_name(1), def.get_stage_name(2)
	]
	_passive_lbl.text = "PASSIVE: %s — %s\nSTRONG vs: %s   |   WEAK vs: %s" % [
		def.passive_name, def.passive_desc,
		CombatMath.format_matchup_list(def.strong_against),
		CombatMath.format_matchup_list(def.weak_against)
	]

func _on_connect_pressed() -> void:
	var p: int = clampi(int(_port_edit.text), 1024, 65535)
	_sync_profile()
	if selected_mode == NetworkManager.NetMode.HOST:
		var err: Error = NetworkManager.start_host(p, fill_bots)
		if err == OK:
			_status_lbl.text = "Hosting UDP port %d! Share your IP with friends." % p
	elif selected_mode == NetworkManager.NetMode.CLIENT:
		_status_lbl.text = "Connecting to %s:%d..." % [_ip_edit.text, p]
		NetworkManager.join_server(_ip_edit.text, p)
	_refresh_ui()

func _on_play_pressed() -> void:
	_sync_profile()
	var p: int = clampi(int(_port_edit.text), 1024, 65535)
	launch_match_requested.emit(selected_mode, _ip_edit.text, p, fill_bots, player_name, selected_animal)

func _on_net_ok() -> void:
	if NetworkManager.mode == NetworkManager.NetMode.CLIENT:
		_status_lbl.text = "Connected! Waiting for host to start match..."
	_refresh_ui()

func _on_net_fail(reason: String) -> void:
	_status_lbl.text = reason
	_refresh_ui()

func _on_net_disc() -> void:
	_status_lbl.text = "Disconnected from host."
	_refresh_ui()

func _on_lobby_updated(players: Dictionary, _started: bool, _seed: int, _bots: bool, p_map_id: String = "forest") -> void:
	if not is_visible_in_tree():
		return
	if BRMapRegistry.has_id(p_map_id):
		selected_map = p_map_id
	var names: Array[String] = []
	for pid in players.keys():
		var pr: Dictionary = players[pid]
		names.append("%s (%s)" % [str(pr.get("name", "?")), str(pr.get("animal", "lion")).capitalize()])
	_roster_lbl.text = "Lobby (%d/50): %s" % [names.size(), ", ".join(names.slice(0, 12))]
	_refresh_ui()

func _draw_preview() -> void:
	var c: Vector2 = _preview.size * 0.5
	var def: AnimalAbilityDef = AnimalRegistry.get_def(selected_animal)
	DrawUtil.oval(_preview, c.x, c.y + 24.0, 28.0, 9.0, Color(0, 0, 0, 0.36), 16)
	DrawUtil.oval(_preview, c.x, c.y, 40.0, 40.0, Color(def.accent_color.r, def.accent_color.g, def.accent_color.b, 0.14), 24)
	var tier: int = campaign_data.get_tier(selected_animal) if campaign_data != null else 0
	var skin_id: String = profile.get_skin_for(selected_animal) if profile != null else "classic"
	var anim: Dictionary = {"walk_phase": _t * 3.0, "vel_norm": 0.5, "breath": sin(_t * 3.2) * 0.04}
	AnimalRenderer.draw_animal(_preview, selected_animal, c.x, c.y - 2.0, 29.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, anim, tier, skin_id)
