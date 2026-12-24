extends Control

var discovery := Discovery.new()
var campaign := CampaignData.new()
var profile := PlayerProfile.new()
var battlefield: Battlefield = null

var _top_bar: Control = null
var _clock_panel: PanelContainer = null
var _clock_label: Label = null
var _clock_normal_sb: StyleBoxFlat = null
var _clock_stampede_sb: StyleBoxFlat = null
var _clock_icon: Control = null
var _clock_is_stampede: bool = false

var _btn_mute: IconButton = null
var _btn_guide: IconButton = null
var _btn_home: IconButton = null

var _stage: Control = null
var _br_lobby: BRLobbyView = null
var _br_scene: BattleRoyaleScene = null
var _animal_select_view: AnimalSelectView = null
var _matchmaking_view: MatchmakingView = null
var _inventory_view: InventoryView = null
var _settings_view: SettingsView = null
var _custom_view: CustomizationView = null
var _missions_view: MissionsView = null
var _lb_view: LeaderboardView = null
var _duel_lobby: PrivateDuelLobby = null
var _transition: ScreenTransition = null

var _br_low_quality: bool = false
var _opt_volume: float = 0.9
var _opt_screen_shake: bool = true
var _opt_damage_pops: bool = true
var _opt_weather_fx: bool = true
var _opt_touch_mode: String = "auto"
var _return_to_from_settings: String = "menu"
var _return_to_from_inventory: String = "br_lobby"
var _pending_solo_launch: bool = false
var _launched_from_duel: bool = false

var _menu_overlay: MenuView = null
var _end_overlay: EndView = null
var _guide_overlay: PanelContainer = null
var _map_overlay: Control = null
var _armory_overlay: ArmoryView = null
var _crate_overlay: CrateView = null

var _campaign_map: CampaignMap = null
var _map_scroll: ScrollContainer = null
var _map_coins_lbl: Label = null
var _map_stars_lbl: Label = null
var _map_armory_btn: GlossyButton = null
var _map_crates_btn: GlossyButton = null
var _brief_panel: PanelContainer = null
var _brief_title: Label = null
var _brief_reward: Label = null
var _brief_play_btn: GlossyButton = null
var _selected_level_id: int = 1
var _map_scroll_target: float = -1.0
var _map_scroll_f: float = 0.0
var _map_biome_col := Color("#ffc531")
var _map_biome_target := Color("#ffc531")

var _return_to_from_armory: String = "map"
var _return_to_from_crates: String = "menu"
var _return_to_from_guide: String = "menu"

var _end_is_campaign: bool = false
var _end_won: bool = false
var _end_level_id: int = 1

var _quick_mode_key: String = "standard"
var _quick_ai_diff_key: String = "smart"

var _tab_buttons: Array[GlossyButton] = []
var _tab_lists: Array[Control] = []
var _disc_summary: Label = null
var _disc_muts: HFlowContainer = null
var _disc_evos: HFlowContainer = null

var _pulse_t: float = 0.0

func _ready() -> void:
	discovery.load_data()
	campaign.load_data()
	profile.load_data()
	_load_settings()
	NetworkManager.local_skin = profile.get_skin_for(NetworkManager.local_animal)
	NetworkManager.local_trail = profile.equipped_trail
	NetworkManager.local_title = profile.equipped_title
	_selected_level_id = campaign.unlocked_level
	_build_backdrop()
	_stage = Control.new()
	_stage.size = Vector2(GameData.W, GameData.H + GameData.TOP_BAR_H)
	_stage.clip_contents = true
	add_child(_stage)
	get_viewport().size_changed.connect(_center_stage)
	_center_stage()
	_build_top_bar()
	_btn_mute.set_kind("mute" if Sfx.muted else "sound")
	_build_battlefield()
	battlefield.mode_key = _quick_mode_key
	battlefield.ai_diff_key = _quick_ai_diff_key
	_build_menu_overlay()
	_menu_overlay.set_muted(Sfx.muted)
	_build_map_overlay()
	_build_armory_overlay()
	_build_crate_overlay()
	_build_end_overlay()
	_build_guide_overlay()
	_build_br_lobby()
	_build_pro_ui_overlays()
	_apply_all_options()
	_render_discovery_log()
	_refresh_campaign_ui()
	_show_only("menu")
	_check_server_cli_args()

func _exit_tree() -> void:
	DrawUtil.clear_cache()

func _center_stage() -> void:
	if _stage == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	_stage.position = Vector2(
		maxf(0.0, (vp.x - _stage.size.x) * 0.5),
		maxf(0.0, (vp.y - _stage.size.y) * 0.5)
	)

func _check_server_cli_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--duel-server"):
		get_tree().call_deferred("change_scene_to_file", "res://scenes/dedicated_server.tscn")
		return
	if not args.has("--server"):
		return
	var p: int = BRTypes.DEFAULT_PORT
	var fill: bool = not args.has("--no-bots")
	for a in args:
		if a.begins_with("--port="):
			p = clampi(int(a.trim_prefix("--port=")), 1024, 65535)
		elif a.begins_with("--map="):
			var mid: String = a.trim_prefix("--map=")
			if BRMapRegistry.has_id(mid):
				NetworkManager.map_id = mid
		elif a.begins_with("--queue="):
			var qstr: String = a.trim_prefix("--queue=").to_lower()
			if qstr == "duo": NetworkManager.queue_size = BRTypes.QUEUE_DUO
			elif qstr == "squad": NetworkManager.queue_size = BRTypes.QUEUE_SQUAD
			else: NetworkManager.queue_size = BRTypes.QUEUE_SOLO
	var err: Error = NetworkManager.start_dedicated(p, fill)
	if err == OK:
		_launch_br_scene()
		NetworkManager.trigger_start_match()
		_br_scene.start_match(NetworkManager.map_seed, 0, NetworkManager.map_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings_view != null and _settings_view.visible:
			_close_settings()
		elif _inventory_view != null and _inventory_view.visible:
			_close_inventory()
		elif _animal_select_view != null and _animal_select_view.visible:
			_show_only("br_lobby")
		elif _custom_view != null and _custom_view.visible:
			_open_br_lobby()
		elif _missions_view != null and _missions_view.visible:
			_open_br_lobby()
		elif _lb_view != null and _lb_view.visible:
			_open_br_lobby()
		elif _duel_lobby != null and _duel_lobby.visible:
			if NetworkManager.is_duel_client():
				NetworkManager.leave_private_room()
				NetworkManager.leave_session()
			_show_only("menu")
		elif _matchmaking_view != null and _matchmaking_view.visible:
			_cancel_matchmaking()
		elif _br_scene != null:
			_close_br_scene()
		elif _br_lobby != null and _br_lobby.visible:
			NetworkManager.leave_session()
			_show_only("menu")
		elif _guide_overlay != null and _guide_overlay.visible:
			_toggle_guide(false)
		elif _crate_overlay != null and _crate_overlay.visible:
			_show_only(_return_to_from_crates)
		elif _armory_overlay != null and _armory_overlay.visible:
			_show_only(_return_to_from_armory)
		elif _map_overlay != null and _map_overlay.visible:
			_show_only("menu")
		elif battlefield != null and battlefield.playing:
			_on_go_home()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GameData.SETTINGS_PATH) != OK:
		return
	var saved_muted: Variant = cfg.get_value("settings", "muted", false)
	Sfx.muted = saved_muted if saved_muted is bool else false
	var saved_mode: String = str(cfg.get_value("settings", "mode", "standard"))
	if GameData.MODES.has(saved_mode):
		_quick_mode_key = saved_mode
	var saved_diff: String = str(cfg.get_value("settings", "ai_diff", "smart"))
	if GameData.AI_DIFFS.has(saved_diff):
		_quick_ai_diff_key = saved_diff
	NetworkManager.local_name = str(cfg.get_value("br", "name", "WildHunter")).left(16)
	var br_an: String = str(cfg.get_value("br", "animal", "lion"))
	if AnimalRegistry.has_id(br_an):
		NetworkManager.local_animal = br_an
	var br_q: Variant = cfg.get_value("br", "low_quality", false)
	_br_low_quality = br_q if br_q is bool else false
	var br_m: String = str(cfg.get_value("br", "map", "forest"))
	if BRMapRegistry.has_id(br_m):
		NetworkManager.map_id = br_m
	_opt_volume = clampf(float(cfg.get_value("settings", "volume", 0.9)), 0.0, 1.0)
	_opt_screen_shake = bool(cfg.get_value("settings", "screen_shake", true))
	_opt_damage_pops = bool(cfg.get_value("settings", "damage_pops", true))
	_opt_weather_fx = bool(cfg.get_value("settings", "weather_fx", true))
	var tm: String = str(cfg.get_value("settings", "touch_mode", "auto"))
	if tm in ["auto", "always", "off"]:
		_opt_touch_mode = tm

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "muted", Sfx.muted)
	cfg.set_value("settings", "volume", _opt_volume)
	cfg.set_value("settings", "mode", _quick_mode_key)
	cfg.set_value("settings", "ai_diff", _quick_ai_diff_key)
	cfg.set_value("settings", "screen_shake", _opt_screen_shake)
	cfg.set_value("settings", "damage_pops", _opt_damage_pops)
	cfg.set_value("settings", "weather_fx", _opt_weather_fx)
	cfg.set_value("settings", "touch_mode", _opt_touch_mode)
	cfg.set_value("br", "name", NetworkManager.local_name)
	cfg.set_value("br", "animal", NetworkManager.local_animal)
	cfg.set_value("br", "low_quality", _br_low_quality)
	cfg.set_value("br", "map", NetworkManager.map_id)
	var err: Error = cfg.save(GameData.SETTINGS_PATH)
	if err != OK:
		push_warning("Failed to save settings to %s (error %d)" % [GameData.SETTINGS_PATH, err])

func _get_options_dict() -> Dictionary:
	return {
		"muted": Sfx.muted,
		"volume": _opt_volume,
		"low_quality": _br_low_quality,
		"screen_shake": _opt_screen_shake,
		"damage_pops": _opt_damage_pops,
		"weather_fx": _opt_weather_fx,
		"touch_mode": _opt_touch_mode,
		"player_name": NetworkManager.local_name,
		"mode": _quick_mode_key,
		"ai_diff": _quick_ai_diff_key,
	}

func _apply_all_options() -> void:
	Sfx.set_master_volume(_opt_volume)
	if _btn_mute != null:
		_btn_mute.set_kind("mute" if Sfx.muted else "sound")
	if _menu_overlay != null:
		_menu_overlay.set_muted(Sfx.muted)
		_menu_overlay.mode_key = _quick_mode_key
		_menu_overlay.ai_diff_key = _quick_ai_diff_key
		_menu_overlay.refresh()
	if battlefield != null and not battlefield.playing:
		battlefield.mode_key = _quick_mode_key
		battlefield.ai_diff_key = _quick_ai_diff_key
	if _br_lobby != null:
		_br_lobby.low_quality = _br_low_quality
		_br_lobby.player_name = NetworkManager.local_name
		_br_lobby.selected_animal = NetworkManager.local_animal
	if _br_scene != null:
		_br_scene.apply_options(_get_options_dict())
	if _settings_view != null:
		_settings_view.sync_from_dict(_get_options_dict())

func _process(delta: float) -> void:
	if _clock_is_stampede and _clock_panel != null:
		_pulse_t += delta
		var s: float = 1.0 + 0.03 * (0.5 + 0.5 * sin(_pulse_t * 9.0))
		_clock_panel.pivot_offset = _clock_panel.size * 0.5
		_clock_panel.scale = Vector2(s, s)
	elif _clock_panel != null and _clock_panel.scale != Vector2.ONE:
		_clock_panel.scale = Vector2.ONE

	if _map_overlay != null and _map_overlay.visible and _map_scroll != null and _campaign_map != null:
		if _map_scroll_target >= 0.0:
			_map_scroll_f = lerpf(_map_scroll_f, _map_scroll_target, minf(1.0, delta * 7.5))
			_map_scroll.scroll_vertical = int(round(_map_scroll_f))
			if absf(_map_scroll_f - _map_scroll_target) < 1.5:
				_map_scroll.scroll_vertical = int(round(_map_scroll_target))
				_map_scroll_target = -1.0
		_campaign_map.scroll_offset_y = float(_map_scroll.scroll_vertical)
		# Smoothly tint Briefing Card rim to match the currently viewed biome
		_map_biome_col = _map_biome_col.lerp(_map_biome_target, minf(1.0, delta * 4.5))
		if _brief_panel != null:
			var bsb: StyleBoxFlat = _brief_panel.get_theme_stylebox("panel") as StyleBoxFlat
			if bsb != null:
				bsb.border_color = _map_biome_col

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#122a1e")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_top_bar() -> void:
	var bar := Control.new()
	_top_bar = bar
	bar.position = Vector2(0, 0)
	bar.size = Vector2(GameData.W, GameData.TOP_BAR_H)
	_stage.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(6, 4)
	hbox.size = Vector2(GameData.W - 12, 28)
	hbox.add_theme_constant_override("separation", 6)
	bar.add_child(hbox)

	_clock_normal_sb = DrawUtil.make_stylebox(Color(0.065, 0.175, 0.125, 0.94), Color(1.0, 0.773, 0.192, 0.55), 10, 1, 11, 2)
	_clock_normal_sb.border_width_bottom = 3
	_clock_stampede_sb = DrawUtil.make_stylebox(Color(0.82, 0.27, 0.08, 0.98), Color("#ff9c42"), 10, 1, 11, 2)
	_clock_stampede_sb.border_width_bottom = 3

	_clock_panel = PanelContainer.new()
	_clock_panel.add_theme_stylebox_override("panel", _clock_normal_sb)
	_clock_panel.custom_minimum_size = Vector2(0, 28)
	hbox.add_child(_clock_panel)

	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 5)
	clock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_clock_panel.add_child(clock_row)

	_clock_icon = Control.new()
	_clock_icon.custom_minimum_size = Vector2(14, 14)
	_clock_icon.draw.connect(_draw_clock_icon)
	clock_row.add_child(_clock_icon)

	_clock_label = Label.new()
	_clock_label.text = "0:00"
	_clock_label.add_theme_font_size_override("font_size", 13)
	_clock_label.add_theme_color_override("font_color", Color("#ffe9a8"))
	clock_row.add_child(_clock_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(spacer)

	_btn_mute = IconButton.new()
	_btn_mute.setup("sound", "Toggle Sound (M)")
	_btn_mute.pressed.connect(_on_toggle_mute)
	hbox.add_child(_btn_mute)

	_btn_guide = IconButton.new()
	_btn_guide.setup("guide", "Field Guide (P)")
	_btn_guide.pressed.connect(_on_toggle_guide)
	hbox.add_child(_btn_guide)

	_btn_home = IconButton.new()
	_btn_home.setup("menu", "Menu")
	_btn_home.pressed.connect(_on_go_home)
	hbox.add_child(_btn_home)

func _draw_clock_icon() -> void:
	var c := Vector2(7, 7)
	if _clock_is_stampede:
		# Flame silhouette
		var pts := PackedVector2Array([
			Vector2(c.x, c.y - 6.0),
			Vector2(c.x + 4.8, c.y - 0.5),
			Vector2(c.x + 4.2, c.y + 4.2),
			Vector2(c.x, c.y + 6.2),
			Vector2(c.x - 4.2, c.y + 4.2),
			Vector2(c.x - 4.8, c.y - 0.5),
		])
		_clock_icon.draw_colored_polygon(pts, Color("#ffe25a"))
		DrawUtil.oval(_clock_icon, c.x, c.y + 2.2, 2.2, 2.8, Color("#ff6b2b"), 10)
	else:
		_clock_icon.draw_arc(c, 5.5, 0.0, TAU, 16, Color("#ffe9a8"), 1.5, true)
		_clock_icon.draw_line(c, Vector2(c.x, c.y - 3.2), Color("#ffe9a8"), 1.5, true)
		_clock_icon.draw_line(c, Vector2(c.x + 2.6, c.y + 0.8), Color("#ffe9a8"), 1.5, true)

func _build_battlefield() -> void:
	battlefield = Battlefield.new()
	battlefield.discovery = discovery
	battlefield.campaign_data = campaign
	battlefield.position = Vector2(0, GameData.TOP_BAR_H)
	battlefield.clock_updated.connect(_on_clock_updated)
	battlefield.match_ended.connect(_on_match_ended)
	battlefield.discovery_updated.connect(_render_discovery_log)
	_stage.add_child(battlefield)

func _make_overlay_shell() -> PanelContainer:
	var ov := PanelContainer.new()
	ov.position = Vector2(18, GameData.TOP_BAR_H + 18)
	ov.size = Vector2(GameData.W - 36, GameData.H - 36)
	var sb := DrawUtil.make_stylebox(Color(0.055, 0.141, 0.098, 0.96), Color(1.0, 0.773, 0.192, 0.45), 16, 2, 16, 16)
	ov.add_theme_stylebox_override("panel", sb)
	_stage.add_child(ov)
	return ov

func _make_cta_button(label_txt: String, style: String = "gold", icon: String = "", font_size: int = 15) -> GlossyButton:
	var btn := GlossyButton.new()
	var mapped_style: String = style
	if style == "primary": mapped_style = "gold"
	elif style == "secondary": mapped_style = "blue"
	elif style == "tertiary": mapped_style = "glass"
	btn.setup(label_txt, mapped_style, icon, font_size, 12.0, 4.0)
	btn.custom_minimum_size = Vector2(220, 42)
	return btn

func _make_pill_button(label_txt: String, style: String = "glass", icon: String = "", font_size: int = 11) -> GlossyButton:
	var btn := GlossyButton.new()
	btn.setup(label_txt, style, icon, font_size, 9.0, 3.0)
	btn.custom_minimum_size = Vector2(72, 29)
	return btn

func _build_menu_overlay() -> void:
	_menu_overlay = MenuView.new()
	_menu_overlay.campaign_data = campaign
	_menu_overlay.mode_key = _quick_mode_key
	_menu_overlay.ai_diff_key = _quick_ai_diff_key
	_menu_overlay.battle_royale_pressed.connect(func() -> void:
		Sfx.unlock()
		_open_br_lobby()
	)
	_menu_overlay.duel_1v1_pressed.connect(func() -> void:
		Sfx.unlock()
		_open_duel_lobby()
	)
	_menu_overlay.levels_pressed.connect(func() -> void:
		Sfx.unlock()
		_open_campaign_map()
	)
	_menu_overlay.quick_match_pressed.connect(func() -> void: _start_game(false))
	_menu_overlay.duo_pressed.connect(func() -> void: _start_game(true))
	_menu_overlay.armory_pressed.connect(func() -> void:
		Sfx.unlock()
		_open_armory("menu")
	)
	_menu_overlay.crates_pressed.connect(func() -> void:
		Sfx.unlock()
		_open_crates("menu", "boxes")
	)
	_menu_overlay.guide_pressed.connect(func() -> void:
		_return_to_from_guide = "menu"
		_render_discovery_log()
		battlefield.set_paused(true)
		_show_only("guide")
	)
	_menu_overlay.mode_cycled.connect(func() -> void:
		Sfx.unlock()
		var idx: int = GameData.MODE_KEYS.find(_quick_mode_key)
		_quick_mode_key = GameData.MODE_KEYS[(idx + 1) % GameData.MODE_KEYS.size()]
		battlefield.mode_key = _quick_mode_key
		_menu_overlay.mode_key = _quick_mode_key
		_menu_overlay.refresh()
		_save_settings()
	)
	_menu_overlay.diff_cycled.connect(func() -> void:
		Sfx.unlock()
		var idx: int = GameData.AI_DIFF_KEYS.find(_quick_ai_diff_key)
		_quick_ai_diff_key = GameData.AI_DIFF_KEYS[(idx + 1) % GameData.AI_DIFF_KEYS.size()]
		battlefield.ai_diff_key = _quick_ai_diff_key
		_menu_overlay.ai_diff_key = _quick_ai_diff_key
		_menu_overlay.refresh()
		_save_settings()
	)
	_menu_overlay.mute_toggled.connect(_on_toggle_mute)
	_menu_overlay.settings_pressed.connect(func() -> void: _open_settings("menu"))
	_stage.add_child(_menu_overlay)

func _build_end_overlay() -> void:
	_end_overlay = EndView.new()
	_end_overlay.primary_pressed.connect(_on_end_primary)
	_end_overlay.armory_pressed.connect(func() -> void: _open_armory("map"))
	_end_overlay.map_pressed.connect(_open_campaign_map)
	_end_overlay.menu_pressed.connect(func() -> void:
		_refresh_campaign_ui()
		_show_only("menu")
	)
	_stage.add_child(_end_overlay)

func _build_map_overlay() -> void:
	var full_h: float = float(GameData.H + GameData.TOP_BAR_H)
	_map_overlay = Control.new()
	_map_overlay.position = Vector2.ZERO
	_map_overlay.size = Vector2(GameData.W, full_h)
	_map_overlay.clip_contents = true
	_stage.add_child(_map_overlay)

	# Solid backdrop beneath map (zero battlefield bleed!)
	var bg := ColorRect.new()
	bg.color = Color("#132e1d")
	bg.position = Vector2.ZERO
	bg.size = Vector2(GameData.W, full_h)
	_map_overlay.add_child(bg)

	# Full-bleed scrollable Candy Crush painted world map (clean hidden scrollbar, drag + wheel scroll)
	_map_scroll = ScrollContainer.new()
	_map_scroll.position = Vector2.ZERO
	_map_scroll.size = Vector2(GameData.W, full_h)
	_map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_map_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_map_scroll.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_map_scroll_target = -1.0
	)
	_campaign_map = CampaignMap.new()
	_campaign_map.campaign_data = campaign
	_campaign_map.level_selected.connect(_select_level)
	_campaign_map.biome_changed.connect(func(b: String) -> void:
		if b == "savanna": _map_biome_target = Color("#ffc531")
		elif b == "monsoon": _map_biome_target = Color("#48e5f5")
		else: _map_biome_target = Color("#88e865")
	)
	_campaign_map.drag_scroll.connect(func(dy: float) -> void:
		_map_scroll_target = -1.0
		_map_scroll.scroll_vertical = maxi(0, _map_scroll.scroll_vertical + int(round(dy)))
		_map_scroll_f = float(_map_scroll.scroll_vertical)
	)
	_map_scroll.add_child(_campaign_map)
	_map_overlay.add_child(_map_scroll)

	# Floating frosted top bar inside map
	var top := HBoxContainer.new()
	top.position = Vector2(10, 8)
	top.size = Vector2(GameData.W - 20, 32)
	top.add_theme_constant_override("separation", 6)
	_map_overlay.add_child(top)

	var btn_back := _make_pill_button("Menu", "glass", "back", 11)
	btn_back.custom_minimum_size = Vector2(78, 31)
	btn_back.icon_size = 6.0
	btn_back.pressed.connect(func() -> void:
		_refresh_campaign_ui()
		_show_only("menu")
	)
	top.add_child(btn_back)

	var coins_p := PanelContainer.new()
	coins_p.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.14, 0.10, 0.02, 0.90), Color("#ffc531"), 10, 1, 9, 4))
	var coins_r := HBoxContainer.new()
	coins_r.add_theme_constant_override("separation", 5)
	coins_r.alignment = BoxContainer.ALIGNMENT_CENTER
	var coin_ic := Control.new()
	coin_ic.custom_minimum_size = Vector2(14, 14)
	coin_ic.draw.connect(func() -> void: DrawUtil.draw_coin_icon(coin_ic, 7.0, 7.0, 6.2))
	coins_r.add_child(coin_ic)
	_map_coins_lbl = Label.new()
	_map_coins_lbl.text = "0"
	_map_coins_lbl.add_theme_font_size_override("font_size", 12)
	_map_coins_lbl.add_theme_color_override("font_color", Color("#ffe885"))
	coins_r.add_child(_map_coins_lbl)
	coins_p.add_child(coins_r)
	top.add_child(coins_p)

	var stars_p := PanelContainer.new()
	stars_p.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.05, 0.16, 0.12, 0.90), Color("#3ae8d0"), 10, 1, 9, 4))
	var stars_r := HBoxContainer.new()
	stars_r.add_theme_constant_override("separation", 5)
	stars_r.alignment = BoxContainer.ALIGNMENT_CENTER
	var star_ic := Control.new()
	star_ic.custom_minimum_size = Vector2(14, 14)
	star_ic.draw.connect(func() -> void: DrawUtil.draw_star(star_ic, 7.0, 7.0, 6.5, 2.9, Color("#ffd633")))
	stars_r.add_child(star_ic)
	_map_stars_lbl = Label.new()
	_map_stars_lbl.text = "0/300"
	_map_stars_lbl.add_theme_font_size_override("font_size", 12)
	_map_stars_lbl.add_theme_color_override("font_color", Color("#6ef7e4"))
	stars_r.add_child(_map_stars_lbl)
	stars_p.add_child(stars_r)
	top.add_child(stars_p)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)

	_map_armory_btn = _make_pill_button("ARMOR", "blue", "shield", 10)
	_map_armory_btn.custom_minimum_size = Vector2(78, 31)
	_map_armory_btn.icon_size = 5.8
	_map_armory_btn.pressed.connect(func() -> void: _open_armory("map"))
	top.add_child(_map_armory_btn)

	_map_crates_btn = _make_pill_button("BOX", "gold", "star", 10)
	_map_crates_btn.custom_minimum_size = Vector2(68, 31)
	_map_crates_btn.icon_size = 5.8
	_map_crates_btn.pressed.connect(func() -> void: _open_crates("map", "boxes"))
	top.add_child(_map_crates_btn)

	# Quick Chapter Jump Pills on right edge (1 / 21 / 41 / 61 / 81)
	var jump_col := VBoxContainer.new()
	jump_col.position = Vector2(GameData.W - 42, 134)
	jump_col.add_theme_constant_override("separation", 6)
	for b in CampaignData.BIOMES:
		var start_lv: int = int(b["start"])
		var jb := _make_pill_button(str(start_lv), "glass", "", 9)
		jb.custom_minimum_size = Vector2(32, 24)
		var target_lv: int = start_lv
		jb.pressed.connect(func() -> void:
			Sfx.deploy(clampi((target_lv - 1) / 20, 0, 4))
			_scroll_map_to_level(target_lv, false)
		)
		jump_col.add_child(jb)
	_map_overlay.add_child(jump_col)

	# Sleek floating bottom level chip + chunky PLAY button (zero dark card covering the map!)
	var chip := PanelContainer.new()
	_brief_panel = chip
	chip.position = Vector2(56, float(GameData.H + GameData.TOP_BAR_H) - 102.0)
	chip.size = Vector2(GameData.W - 112, 28)
	var chip_sb := DrawUtil.make_stylebox(Color(0.045, 0.135, 0.090, 0.88), Color("#ffc531"), 12, 1, 12, 4)
	chip_sb.border_width_bottom = 2
	chip_sb.shadow_color = Color(0, 0, 0, 0.35)
	chip_sb.shadow_size = 6
	chip.add_theme_stylebox_override("panel", chip_sb)
	_map_overlay.add_child(chip)

	var c_row := HBoxContainer.new()
	c_row.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row.add_theme_constant_override("separation", 8)
	chip.add_child(c_row)

	_brief_title = Label.new()
	_brief_title.add_theme_font_size_override("font_size", 11)
	_brief_title.add_theme_color_override("font_color", Color("#fff8e7"))
	c_row.add_child(_brief_title)

	var coin_ic2 := Control.new()
	coin_ic2.custom_minimum_size = Vector2(13, 13)
	coin_ic2.draw.connect(func() -> void: DrawUtil.draw_coin_icon(coin_ic2, 6.5, 6.5, 5.8))
	c_row.add_child(coin_ic2)

	_brief_reward = Label.new()
	_brief_reward.add_theme_font_size_override("font_size", 11)
	_brief_reward.add_theme_color_override("font_color", Color("#ffe48a"))
	c_row.add_child(_brief_reward)

	_brief_play_btn = _make_cta_button("PLAY LEVEL 1", "gold", "play", 17)
	_brief_play_btn.position = Vector2(40, float(GameData.H + GameData.TOP_BAR_H) - 68.0)
	_brief_play_btn.size = Vector2(GameData.W - 80, 52)
	_brief_play_btn.lip_h = 5.5
	_brief_play_btn.pressed.connect(func() -> void: _start_campaign_level(_selected_level_id))
	_map_overlay.add_child(_brief_play_btn)

func _build_armory_overlay() -> void:
	_armory_overlay = ArmoryView.new()
	_armory_overlay.campaign_data = campaign
	_armory_overlay.back_pressed.connect(func() -> void:
		_refresh_campaign_ui()
		_show_only(_return_to_from_armory)
	)
	_armory_overlay.crates_pressed.connect(func() -> void:
		_open_crates("armory", "boxes" if campaign.total_crates() > 0 else "gear")
	)
	_armory_overlay.data_changed.connect(_refresh_campaign_ui)
	_stage.add_child(_armory_overlay)

func _build_crate_overlay() -> void:
	_crate_overlay = CrateView.new()
	_crate_overlay.campaign_data = campaign
	_crate_overlay.back_pressed.connect(func() -> void:
		_refresh_campaign_ui()
		_show_only(_return_to_from_crates)
	)
	_crate_overlay.data_changed.connect(_refresh_campaign_ui)
	_stage.add_child(_crate_overlay)

func _build_br_lobby() -> void:
	_br_lobby = BRLobbyView.new()
	_br_lobby.campaign_data = campaign
	_br_lobby.profile = profile
	_br_lobby.low_quality = _br_low_quality
	_br_lobby.visible = false
	_br_lobby.back_pressed.connect(func() -> void:
		_save_settings()
		_refresh_campaign_ui()
		_show_only("menu")
	)
	_br_lobby.quality_changed.connect(func(is_low: bool) -> void:
		_br_low_quality = is_low
		_save_settings()
	)
	_br_lobby.open_animal_select_pressed.connect(func() -> void:
		if _animal_select_view != null:
			_animal_select_view.selected_id = NetworkManager.local_animal
			_animal_select_view.refresh()
		_transition_to("animal_select")
	)
	_br_lobby.open_inventory_pressed.connect(func() -> void: _open_inventory("br_lobby", false, {}))
	_br_lobby.open_settings_pressed.connect(func() -> void: _open_settings("br_lobby"))
	_br_lobby.open_customization_pressed.connect(func() -> void:
		if _custom_view != null:
			_custom_view.animal_id = NetworkManager.local_animal
			_custom_view.refresh()
		_transition_to("customization")
	)
	_br_lobby.open_missions_pressed.connect(func() -> void:
		if _missions_view != null:
			_missions_view.refresh()
		_transition_to("missions")
	)
	_br_lobby.open_leaderboard_pressed.connect(func() -> void:
		if _lb_view != null:
			_lb_view.refresh()
			if NetworkManager.is_online():
				_lb_view.request_sync()
		_transition_to("leaderboard")
	)
	_br_lobby.launch_match_requested.connect(_on_br_launch_requested)
	NetworkManager.match_started.connect(_on_net_match_started)
	add_child(_br_lobby)

func _build_pro_ui_overlays() -> void:
	_transition = ScreenTransition.new()
	add_child(_transition)

	_animal_select_view = AnimalSelectView.new()
	_animal_select_view.campaign_data = campaign
	_animal_select_view.selected_id = NetworkManager.local_animal
	_animal_select_view.visible = false
	_animal_select_view.back_pressed.connect(func() -> void: _transition_to("br_lobby"))
	_animal_select_view.animal_confirmed.connect(func(aid: String) -> void:
		NetworkManager.set_local_profile(NetworkManager.local_name, aid, campaign.get_tier(aid))
		if _br_lobby != null:
			_br_lobby.selected_animal = aid
			_br_lobby._refresh_ui()
		_save_settings()
		_transition_to("br_lobby")
	)
	add_child(_animal_select_view)

	_matchmaking_view = MatchmakingView.new()
	_matchmaking_view.visible = false
	_matchmaking_view.cancelled.connect(_cancel_matchmaking)
	_matchmaking_view.ready_to_drop.connect(func() -> void:
		if _pending_solo_launch:
			_pending_solo_launch = false
			NetworkManager.start_solo()
			NetworkManager.trigger_start_match()
	)
	add_child(_matchmaking_view)

	_custom_view = CustomizationView.new()
	_custom_view.profile = profile
	_custom_view.campaign_data = campaign
	_custom_view.visible = false
	_custom_view.closed.connect(func() -> void: _open_br_lobby())
	_custom_view.appearance_changed.connect(func() -> void:
		NetworkManager.local_skin = profile.get_skin_for(NetworkManager.local_animal)
		NetworkManager.local_trail = profile.equipped_trail
		NetworkManager.local_title = profile.equipped_title
		NetworkManager.set_local_profile(NetworkManager.local_name, NetworkManager.local_animal, campaign.get_tier(NetworkManager.local_animal), NetworkManager.local_skin)
		if _br_lobby != null:
			_br_lobby._refresh_ui()
		_refresh_campaign_ui()
	)
	add_child(_custom_view)

	_missions_view = MissionsView.new()
	_missions_view.profile = profile
	_missions_view.campaign_data = campaign
	_missions_view.visible = false
	_missions_view.closed.connect(func() -> void: _open_br_lobby())
	_missions_view.rewards_claimed.connect(func() -> void:
		if _br_lobby != null:
			_br_lobby._refresh_ui()
		_refresh_campaign_ui()
	)
	add_child(_missions_view)

	_lb_view = LeaderboardView.new()
	_lb_view.profile = profile
	_lb_view.visible = false
	_lb_view.closed.connect(func() -> void: _open_br_lobby())
	add_child(_lb_view)

	_duel_lobby = PrivateDuelLobby.new()
	_duel_lobby.profile = profile
	_duel_lobby.campaign_data = campaign
	_duel_lobby.visible = false
	_duel_lobby.back_pressed.connect(func() -> void:
		_refresh_campaign_ui()
		_show_only("menu")
	)
	add_child(_duel_lobby)

	var modal_layer := CanvasLayer.new()
	modal_layer.layer = 30
	add_child(modal_layer)

	_inventory_view = InventoryView.new()
	_inventory_view.campaign_data = campaign
	_inventory_view.visible = false
	_inventory_view.closed.connect(_close_inventory)
	_inventory_view.open_vault_pressed.connect(func() -> void: _open_crates("br_lobby", "boxes"))
	_inventory_view.loadout_changed.connect(_refresh_campaign_ui)
	modal_layer.add_child(_inventory_view)

	_settings_view = SettingsView.new()
	_settings_view.visible = false
	_settings_view.closed.connect(_close_settings)
	_settings_view.settings_changed.connect(func(opts: Dictionary) -> void:
		Sfx.muted = bool(opts.get("muted", Sfx.muted))
		_opt_volume = clampf(float(opts.get("volume", _opt_volume)), 0.0, 1.0)
		_br_low_quality = bool(opts.get("low_quality", _br_low_quality))
		_opt_screen_shake = bool(opts.get("screen_shake", _opt_screen_shake))
		_opt_damage_pops = bool(opts.get("damage_pops", _opt_damage_pops))
		_opt_weather_fx = bool(opts.get("weather_fx", _opt_weather_fx))
		_opt_touch_mode = str(opts.get("touch_mode", _opt_touch_mode))
		NetworkManager.local_name = str(opts.get("player_name", NetworkManager.local_name)).strip_edges().left(16)
		var m: String = str(opts.get("mode", _quick_mode_key))
		if GameData.MODES.has(m): _quick_mode_key = m
		var d: String = str(opts.get("ai_diff", _quick_ai_diff_key))
		if GameData.AI_DIFFS.has(d): _quick_ai_diff_key = d
		_apply_all_options()
		_save_settings()
	)
	_settings_view.reset_requested.connect(func() -> void:
		Sfx.muted = false
		_opt_volume = 0.9
		_br_low_quality = false
		_opt_screen_shake = true
		_opt_damage_pops = true
		_opt_weather_fx = true
		_opt_touch_mode = "auto"
		_quick_mode_key = "standard"
		_quick_ai_diff_key = "smart"
		_apply_all_options()
		_save_settings()
	)
	modal_layer.add_child(_settings_view)

func _transition_to(which: String) -> void:
	if _transition != null:
		_transition.play(func() -> void: _show_only(which), 0.22)
	else:
		_show_only(which)

func _open_settings(return_to: String) -> void:
	_return_to_from_settings = return_to
	_settings_view.sync_from_dict(_get_options_dict())
	_settings_view.visible = true

func _close_settings() -> void:
	if _settings_view != null:
		_settings_view.visible = false
	if _return_to_from_settings != "br_game":
		_show_only(_return_to_from_settings)

func _open_inventory(return_to: String, in_br: bool, stats: Dictionary) -> void:
	_return_to_from_inventory = return_to
	_inventory_view.set_br_context(in_br, stats)
	_inventory_view.visible = true

func _close_inventory() -> void:
	if _inventory_view != null:
		_inventory_view.visible = false
	if _return_to_from_inventory != "br_game":
		_show_only(_return_to_from_inventory)

func _cancel_matchmaking() -> void:
	_pending_solo_launch = false
	NetworkManager.leave_session()
	_transition_to("br_lobby")

func _open_duel_lobby() -> void:
	if _duel_lobby != null:
		_duel_lobby.refresh()
		_duel_lobby.visible = true
	_transition_to("duel_lobby")

func _open_br_lobby() -> void:
	if _br_lobby != null:
		_br_lobby.low_quality = _br_low_quality
		_br_lobby.selected_animal = NetworkManager.local_animal
		_br_lobby.selected_queue = NetworkManager.queue_size
		_br_lobby._refresh_ui()
		_br_lobby.visible = true
	_transition_to("br_lobby")

func _on_br_launch_requested(p_mode: int, _ip: String, _port: int, p_fill_bots: bool, p_name: String, p_animal: String) -> void:
	NetworkManager.local_skin = profile.get_skin_for(p_animal)
	NetworkManager.local_trail = profile.equipped_trail
	NetworkManager.local_title = profile.equipped_title
	NetworkManager.set_local_profile(p_name, p_animal, campaign.get_tier(p_animal), NetworkManager.local_skin)
	NetworkManager.fill_bots = p_fill_bots
	_save_settings()
	if p_mode == NetworkManager.NetMode.SOLO:
		if DisplayServer.get_name() == "headless":
			NetworkManager.start_solo()
			NetworkManager.trigger_start_match()
		else:
			_pending_solo_launch = true
			_show_only("matchmaking")
			_matchmaking_view.start_search("FINDING WILD CONTENDERS", p_animal, NetworkManager.map_id, true, 1.35)
	elif p_mode == NetworkManager.NetMode.HOST and NetworkManager.mode == NetworkManager.NetMode.HOST:
		NetworkManager.trigger_start_match()

func _on_net_match_started(map_seed: int, local_actor_id: int, p_map_id: String = "forest") -> void:
	_pending_solo_launch = false
	_launch_br_scene()
	_br_scene.start_match(map_seed, local_actor_id, p_map_id)

func _launch_br_scene() -> void:
	if _br_scene != null:
		_br_scene.queue_free()
		_br_scene = null
	_launched_from_duel = NetworkManager.is_duel_client()
	var packed := load("res://scenes/battle_royale.tscn") as PackedScene
	_br_scene = packed.instantiate() as BattleRoyaleScene
	_br_scene.low_quality = _br_low_quality
	_br_scene.screen_shake_enabled = _opt_screen_shake
	_br_scene.show_damage_pops = _opt_damage_pops
	_br_scene.show_weather_fx = _opt_weather_fx
	_br_scene.touch_mode = _opt_touch_mode
	_br_scene.exit_to_lobby.connect(_close_br_scene)
	_br_scene.inventory_requested.connect(func(br_kit: Dictionary) -> void: _open_inventory("br_game", true, br_kit))
	_br_scene.settings_requested.connect(func() -> void: _open_settings("br_game"))
	_br_scene.match_completed_profile.connect(func(match_res: Dictionary) -> void:
		var rew: Dictionary = profile.record_br_match(match_res, campaign)
		if _br_scene != null:
			_br_scene.append_reward_summary(rew)
		_refresh_campaign_ui()
	)
	add_child(_br_scene)
	_show_only("br_game")

func _close_br_scene() -> void:
	if _br_scene != null:
		_br_low_quality = _br_scene.low_quality
		_br_scene.queue_free()
		_br_scene = null
	_save_settings()
	if _launched_from_duel:
		_launched_from_duel = false
		_open_duel_lobby()
	else:
		_open_br_lobby()

func _open_crates(return_to: String, tab: String = "boxes") -> void:
	_return_to_from_crates = return_to
	_crate_overlay.open_to_tab(tab)
	_show_only("crates")

func _render_armory() -> void:
	if _armory_overlay != null:
		_armory_overlay.refresh()

func _open_campaign_map() -> void:
	_selected_level_id = mini(_selected_level_id, campaign.unlocked_level)
	_campaign_map.set_hero_instant(_selected_level_id)
	_refresh_campaign_ui()
	_select_level(_selected_level_id)
	_show_only("map")
	call_deferred("_scroll_map_to_level", _selected_level_id, true)

func _scroll_map_to_level(level_id: int, instant: bool = false) -> void:
	if _map_scroll == null or _campaign_map == null:
		return
	var usable_center: float = (_map_scroll.size.y - 92.0) * 0.5 + 16.0
	var max_s: float = maxf(0.0, _campaign_map.custom_minimum_size.y - _map_scroll.size.y)
	var target_y: float = clampf(_campaign_map.get_node_y(level_id) - usable_center, 0.0, max_s)
	if instant:
		_map_scroll_target = -1.0
		_map_scroll_f = target_y
		_map_scroll.scroll_vertical = int(round(target_y))
		_campaign_map.scroll_offset_y = target_y
	else:
		_map_scroll_f = float(_map_scroll.scroll_vertical)
		_map_scroll_target = target_y

func _open_armory(return_to: String) -> void:
	_return_to_from_armory = return_to
	_render_armory()
	_show_only("armory")

func _select_level(level_id: int) -> void:
	_selected_level_id = clampi(level_id, 1, campaign.unlocked_level)
	var def: Dictionary = campaign.get_level_def(_selected_level_id)
	var is_first_clear: bool = (campaign.get_stars(_selected_level_id) == 0)
	_brief_title.text = "LV %d • %s" % [_selected_level_id, str(def["name"]).to_upper()]
	var coin_reward: int = int(def["coins"]) if is_first_clear else int(round(float(def["coins"]) * 0.35))
	var reward_txt: String = "+%d" % coin_reward
	var rc: String = str(def.get("reward_crate", ""))
	if is_first_clear:
		if rc == "legendary":
			reward_txt += " • +3 LEG BOX" if _selected_level_id == 100 else " • +LEG BOX"
		elif rc == "epic":
			reward_txt += " • +EPIC BOX"
	elif bool(def.get("is_boss", false)):
		reward_txt += " • +NORMAL BOX"
	var gk: String = str(def.get("gift_animal", ""))
	var gt: int = int(def.get("gift_tier", 0))
	if not gk.is_empty() and gt > campaign.get_tier(gk):
		reward_txt += " • +%s" % GameData.ANIMALS[gk]["name"]
	_brief_reward.text = reward_txt
	_brief_play_btn.set_label("PLAY LEVEL %d" % _selected_level_id)
	_scroll_map_to_level(_selected_level_id, false)

func _refresh_campaign_ui() -> void:
	if _menu_overlay != null:
		_menu_overlay.refresh()
	if _armory_overlay != null:
		_armory_overlay.refresh()
	if _crate_overlay != null:
		_crate_overlay.refresh()
	if _map_coins_lbl != null:
		_map_coins_lbl.text = str(campaign.coins)
	if _map_stars_lbl != null:
		_map_stars_lbl.text = "%d/%d" % [campaign.total_stars(), CampaignData.MAX_STARS]
	if _map_armory_btn != null:
		var affordable: bool = campaign.can_afford_any()
		if affordable:
			_map_armory_btn.set_style("gold", "shield")
			_map_armory_btn.set_label("ARMOR+")
		else:
			_map_armory_btn.set_style("blue", "shield")
			_map_armory_btn.set_label("ARMOR")
	if _map_crates_btn != null:
		var cc: int = campaign.total_crates()
		if cc > 0:
			_map_crates_btn.set_style("gold", "star")
			_map_crates_btn.set_label("BOX %d" % cc)
		else:
			_map_crates_btn.set_style("glass", "star")
			_map_crates_btn.set_label("BOX")
	if _campaign_map != null:
		_campaign_map.queue_redraw()

func _start_campaign_level(level_id: int) -> void:
	var def: Dictionary = campaign.get_level_def(level_id)
	battlefield.start_game(false, def)
	_show_only("none")

func _on_end_primary() -> void:
	if _end_is_campaign:
		if _end_won and _end_level_id < CampaignData.MAX_LEVEL:
			_start_campaign_level(_end_level_id + 1)
		else:
			_start_campaign_level(_end_level_id)
	else:
		_start_game(battlefield.two_player)

func _make_cell(txt: String, col: Color, font_size: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l

func _build_guide_overlay() -> void:
	_guide_overlay = _make_overlay_shell()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_guide_overlay.add_child(vbox)

	var title := Label.new()
	title.text = "FIELD GUIDE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#ffc531"))
	vbox.add_child(title)

	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 6)
	vbox.add_child(tab_row)

	var tab_names: Array[String] = ["Animals", "Situations", "Evo & Mut"]
	for i in tab_names.size():
		var tb := _make_pill_button(tab_names[i], "glass", "", 11)
		tb.custom_minimum_size = Vector2(0, 32)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx: int = i
		tb.pressed.connect(func() -> void: _set_guide_tab(idx))
		_tab_buttons.append(tb)
		tab_row.add_child(tb)

	# Animals tab
	var sc_animals := _make_scroll_list()
	var list_animals: VBoxContainer = sc_animals.get_child(0)
	for entry in GameData.GUIDE_ANIMALS:
		list_animals.add_child(_make_animal_card(entry))
	vbox.add_child(sc_animals)
	_tab_lists.append(sc_animals)

	# Situations tab
	var sc_sits := _make_scroll_list()
	var list_sits: VBoxContainer = sc_sits.get_child(0)
	for entry in GameData.GUIDE_SITUATIONS:
		list_sits.add_child(_make_situation_card(entry))
	vbox.add_child(sc_sits)
	_tab_lists.append(sc_sits)

	# Evo & Mut tab
	var sc_evo := _make_scroll_list()
	var list_evo: VBoxContainer = sc_evo.get_child(0)
	list_evo.add_child(_make_discovery_panel())
	var evo_cards: Array[Array] = [
		["Slow Evolution (0 -> 1 -> 2)", "Hard-earned! Needs 4 XP -> Stage 1 (Alpha/Veteran) & +5 XP (9 total) -> Stage 2 (Apex/Mythic). Chaos: 1.35x XP. Predators: +1 meal/KO. Heavy/Air: +1 KO/interrupt, +0.5 charge/tanked. Prey: +0.25/s grazing, +1.5 midline, +0.12/s rival half.", Color("#ffe25a")],
		["Very Rare Wild Muts", "2.5% spawn in Standard/Classic (never first 3 cards), 6% in Chaos. Thorny (Prey) poisons feasting predators & cancels heal. Frenzied cuts eat time 45% & +20% atk spd.", Color("#c45cff")],
		["Rare Situation Sparks", "After 3.0s exposure (2.0s Chaos): 3.5%/s (20s team CD) in Standard; 9%/s (10s CD) in Chaos. Max 1 adapting unit per team!", Color("#3ae8d0")],
		["Adaptation Struggle (2.8s)", "Unit trembles with swirling DNA orbiters, -45% speed & +20% dmg taken. Kill it to trigger INTERRUPTED! Protect it for the Climax Burst!", Color("#6ef7e4")],
		["Breakthrough Climax", "85ms hit-stop, shockwave knockback (28px), +25% HP heal & permanent trait: Amphibious (Flood/Mud), Thick Hide (Drought), or Camo (Dust/Grass).", Color("#ff9838")],
		["Food-Chain Absorption (6.5s)", "Eating a normal Deer grants +SWIFT (+45% spd, +20% atk). Eating a normal Sheep grants +WOOL (-35% dmg taken).", Color("#69e8ff")],
	]
	for card in evo_cards:
		list_evo.add_child(_make_info_card(card[0], card[1], card[2]))
	vbox.add_child(sc_evo)
	_tab_lists.append(sc_evo)

	var btn_resume := _make_cta_button("Resume", "gold", "play", 14)
	btn_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_resume.custom_minimum_size = Vector2(186, 40)
	btn_resume.pressed.connect(func() -> void: _toggle_guide(false))
	vbox.add_child(btn_resume)

	_set_guide_tab(0)

func _make_scroll_list() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	return sc

func _make_animal_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(1, 1, 1, 0.06), Color(1.0, 0.773, 0.192, 0.22), 10, 1, 8, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var portrait := AnimalPortrait.new()
	portrait.setup_animal(entry["k"], 0, false)
	portrait.custom_minimum_size = Vector2(32, 32)
	row.add_child(portrait)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var name_l := Label.new()
	name_l.text = entry["title"]
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.add_theme_color_override("font_color", Color("#fff8e7"))
	head.add_child(name_l)

	var stat_l := Label.new()
	stat_l.text = entry["stats"]
	stat_l.add_theme_font_size_override("font_size", 10)
	stat_l.add_theme_color_override("font_color", Color("#ffe28a"))
	head.add_child(stat_l)

	var desc_l := Label.new()
	desc_l.text = entry["desc"]
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 10)
	desc_l.add_theme_color_override("font_color", Color("#d3e6d9"))
	col.add_child(desc_l)
	return card

func _make_situation_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var def: Dictionary = GameData.SITUATIONS[entry["id"]]
	var border_c: Color = def["color"]
	card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(1, 1, 1, 0.06), Color(border_c.r, border_c.g, border_c.b, 0.42), 10, 1, 8, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var icon := AnimalPortrait.new()
	icon.setup_situation(entry["id"])
	icon.custom_minimum_size = Vector2(30, 30)
	row.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var name_l := Label.new()
	name_l.text = entry["title"]
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.add_theme_color_override("font_color", Color("#fff8e7"))
	head.add_child(name_l)

	var stat_l := Label.new()
	stat_l.text = entry["stats"]
	stat_l.add_theme_font_size_override("font_size", 10)
	stat_l.add_theme_color_override("font_color", border_c)
	head.add_child(stat_l)

	var desc_l := Label.new()
	desc_l.text = entry["desc"]
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 10)
	desc_l.add_theme_color_override("font_color", Color("#d3e6d9"))
	col.add_child(desc_l)

	if not str(entry["mut"]).is_empty():
		var mut_l := Label.new()
		mut_l.text = entry["mut"]
		mut_l.add_theme_font_size_override("font_size", 10)
		mut_l.add_theme_color_override("font_color", Color("#6ef7e4"))
		col.add_child(mut_l)
	return card

func _make_info_card(title_txt: String, body_txt: String, accent: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(1, 1, 1, 0.06), Color(accent.r, accent.g, accent.b, 0.35), 10, 1, 9, 7))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var t := Label.new()
	t.text = title_txt
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", accent)
	col.add_child(t)
	var b := Label.new()
	b.text = body_txt
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", Color("#d8eade"))
	col.add_child(b)
	return card

func _make_discovery_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0.08, 0.21, 0.145, 0.85), Color(0.306, 0.949, 0.863, 0.42), 10, 1, 9, 8))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "DISCOVERY LOG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color("#fff8e7"))
	head.add_child(title)

	_disc_summary = Label.new()
	_disc_summary.text = "0/16 Evos • 0/5 Muts"
	_disc_summary.add_theme_font_size_override("font_size", 10)
	_disc_summary.add_theme_color_override("font_color", Color("#4ef2dc"))
	head.add_child(_disc_summary)

	_disc_muts = HFlowContainer.new()
	_disc_muts.add_theme_constant_override("h_separation", 4)
	_disc_muts.add_theme_constant_override("v_separation", 4)
	col.add_child(_disc_muts)

	_disc_evos = HFlowContainer.new()
	_disc_evos.add_theme_constant_override("h_separation", 4)
	_disc_evos.add_theme_constant_override("v_separation", 4)
	col.add_child(_disc_evos)
	return panel

func _render_discovery_log() -> void:
	if _disc_summary == null or _disc_muts == null or _disc_evos == null:
		return
	var evo_count: int = 0
	for v in discovery.evos.values():
		if bool(v): evo_count += 1
	var mut_count: int = 0
	for v in discovery.muts.values():
		if bool(v): mut_count += 1
	_disc_summary.text = "%d/16 Evos • %d/5 Muts" % [evo_count, mut_count]

	for ch in _disc_muts.get_children():
		ch.queue_free()
	for m in GameData.MUT_META:
		var found: bool = bool(discovery.muts.get(m["id"], false))
		var chip := _make_chip(("* " + str(m["name"])) if found else "???", "mut" if found else "none")
		_disc_muts.add_child(chip)

	for ch in _disc_evos.get_children():
		ch.queue_free()
	for k in GameData.ANIMAL_KEYS:
		var s1: bool = bool(discovery.evos.get("%s_1" % k, false))
		var s2: bool = bool(discovery.evos.get("%s_2" % k, false))
		var mark1: String = "S1" if s1 else "--"
		var mark2: String = "S2" if s2 else "--"
		var chip := _make_chip("%s: %s/%s" % [GameData.ANIMALS[k]["name"], mark1, mark2], "evo" if (s1 or s2) else "none")
		_disc_evos.add_child(chip)

func _make_chip(txt: String, kind: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg: Color = Color(0, 0, 0, 0.35)
	var border: Color = Color(1, 1, 1, 0.12)
	var fg: Color = Color("#8da899")
	if kind == "evo":
		bg = Color(1.0, 0.773, 0.192, 0.16)
		border = Color(1.0, 0.773, 0.192, 0.55)
		fg = Color("#ffe27a")
	elif kind == "mut":
		bg = Color(0.227, 0.910, 0.816, 0.18)
		border = Color(0.227, 0.910, 0.816, 0.65)
		fg = Color("#6ef7e4")
	pc.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(bg, border, 6, 1, 6, 2))
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", fg)
	pc.add_child(l)
	return pc

func _set_guide_tab(idx: int) -> void:
	for i in _tab_buttons.size():
		var active: bool = (i == idx)
		_tab_buttons[i].set_style("gold" if active else "glass")
	for i in _tab_lists.size():
		_tab_lists[i].visible = (i == idx)
	if idx == 2:
		_render_discovery_log()

func _show_only(which: String) -> void:
	var in_full: bool = (which in ["br_lobby", "br_game", "animal_select", "matchmaking", "customization", "missions", "leaderboard", "duel_lobby"])
	if _stage != null:
		_stage.visible = not in_full
	if _br_lobby != null:
		_br_lobby.visible = (which == "br_lobby")
	if _animal_select_view != null:
		_animal_select_view.visible = (which == "animal_select")
	if _matchmaking_view != null:
		_matchmaking_view.visible = (which == "matchmaking")
	if _custom_view != null:
		_custom_view.visible = (which == "customization")
	if _missions_view != null:
		_missions_view.visible = (which == "missions")
	if _lb_view != null:
		_lb_view.visible = (which == "leaderboard")
	if _duel_lobby != null:
		_duel_lobby.visible = (which == "duel_lobby")
	if _inventory_view != null and which != "inventory":
		_inventory_view.visible = false
	if _settings_view != null and which != "settings":
		_settings_view.visible = false
	_menu_overlay.visible = (which == "menu")
	_map_overlay.visible = (which == "map")
	_armory_overlay.visible = (which == "armory")
	if _crate_overlay != null:
		_crate_overlay.visible = (which == "crates")
	_end_overlay.visible = (which == "end")
	_guide_overlay.visible = (which == "guide")
	if _top_bar != null:
		var show_bar: bool = (which == "none") or (which == "guide" and battlefield.playing)
		_top_bar.visible = show_bar
	if _clock_panel != null:
		_clock_panel.visible = battlefield.playing

func _start_game(is_duo: bool) -> void:
	battlefield.mode_key = _quick_mode_key
	battlefield.ai_diff_key = _quick_ai_diff_key
	battlefield.start_game(is_duo)
	_show_only("none")

func _on_toggle_mute() -> void:
	Sfx.unlock()
	Sfx.muted = not Sfx.muted
	_btn_mute.set_kind("mute" if Sfx.muted else "sound")
	if _menu_overlay != null:
		_menu_overlay.set_muted(Sfx.muted)
	_save_settings()

func _toggle_guide(show: bool) -> void:
	battlefield.set_paused(show)
	if show:
		_return_to_from_guide = "none" if battlefield.playing else ("end" if _end_overlay.visible else "menu")
		_render_discovery_log()
		_show_only("guide")
	else:
		if not battlefield.playing and not _end_overlay.visible:
			_show_only(_return_to_from_guide if _return_to_from_guide != "none" else "menu")
		elif _end_overlay.visible:
			_show_only("end")
		else:
			_show_only("none")

func _on_toggle_guide() -> void:
	_toggle_guide(not _guide_overlay.visible)

func _on_go_home() -> void:
	battlefield.stop_to_menu()
	battlefield.mode_key = _quick_mode_key
	battlefield.ai_diff_key = _quick_ai_diff_key
	_refresh_campaign_ui()
	_show_only("menu")

func _on_clock_updated(match_time: float, is_stampede: bool) -> void:
	_clock_is_stampede = is_stampede
	_clock_panel.add_theme_stylebox_override("panel", _clock_stampede_sb if is_stampede else _clock_normal_sb)
	var t_str: String = GameData.format_clock(match_time)
	_clock_label.text = ("STAMPEDE " + t_str) if is_stampede else t_str
	_clock_label.add_theme_color_override("font_color", Color("#fff8e7") if is_stampede else Color("#ffe9a8"))
	_clock_icon.queue_redraw()

func _on_match_ended(dead_side: int, is_two_player: bool, match_stats: Dictionary) -> void:
	_end_is_campaign = not battlefield.active_level.is_empty()
	_end_won = (dead_side == 1)
	if is_two_player or _end_won:
		Sfx.win()
	else:
		Sfx.lose()

	var cfg: Dictionary = {
		"is_campaign": _end_is_campaign,
		"won": _end_won,
		"two_player": is_two_player,
		"stats": match_stats,
		"champion_k": "lion",
		"champion_side": 0 if dead_side == 1 else 1,
		"champion_tier": 0,
	}

	if _end_is_campaign:
		_end_level_id = int(battlefield.active_level["id"])
		var hp_left: int = int(battlefield.players[0]["hp"])
		var res: Dictionary = campaign.record_level_result(_end_level_id, _end_won, hp_left)
		var r_parts: Array[String] = ["+%d Coins" % int(res["coins"])]
		if not str(res.get("crate", "")).is_empty():
			r_parts.append("+" + str(res["crate"]))
		if int(res["unlocked"]) > 0:
			r_parts.append("Lv %d!" % int(res["unlocked"]))
		if not str(res["gift"]).is_empty():
			r_parts.append(str(res["gift"]))
		var has_next: bool = (_end_won and _end_level_id < CampaignData.MAX_LEVEL)
		cfg["title"] = ("LEVEL %d CLEAR!" % _end_level_id) if _end_won else ("LEVEL %d FAILED" % _end_level_id)
		cfg["subtitle"] = ("Victory with %d HP remaining!" % hp_left) if _end_won else "Upgrade Armor in the Armory and try again!"
		cfg["stars"] = int(res["stars"])
		cfg["reward"] = " • ".join(r_parts)
		cfg["head0"] = "YOU"
		cfg["head1"] = "CPU"
		cfg["primary_label"] = ("NEXT LEVEL (%d)" % (_end_level_id + 1)) if has_next else "RETRY LEVEL"
		cfg["primary_style"] = "gold"
		cfg["primary_icon"] = "next" if has_next else "retry"
		cfg["champion_k"] = "lion" if _end_won else "rhino"
		cfg["champion_tier"] = campaign.get_tier("lion") if _end_won else int(battlefield.active_level["enemy_tier"])
		_refresh_campaign_ui()
	else:
		cfg["primary_label"] = "REMATCH"
		cfg["primary_style"] = "gold"
		cfg["primary_icon"] = "retry"
		if is_two_player:
			cfg["title"] = "BLUE WINS!" if dead_side == 1 else "RED WINS!"
			cfg["subtitle"] = "Blue ruled the grassland!" if dead_side == 1 else "Red conquered the valley!"
			cfg["head0"] = "BLUE"
			cfg["head1"] = "RED"
			cfg["champion_k"] = "lion" if dead_side == 1 else "tiger"
		else:
			cfg["title"] = "VICTORY!" if dead_side == 1 else "DEFEAT"
			cfg["subtitle"] = "Your evolved pack conquered the wild!" if dead_side == 1 else "The computer broke through. Try again!"
			cfg["head0"] = "YOU"
			cfg["head1"] = "CPU"
			cfg["champion_k"] = "lion" if dead_side == 1 else "rhino"

	_end_overlay.configure(cfg)
	_show_only("end")

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var kc: int = ke.keycode
	if kc == KEY_M:
		_on_toggle_mute()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_P:
		_on_toggle_guide()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_ESCAPE and _guide_overlay.visible:
		_toggle_guide(false)
		get_viewport().set_input_as_handled()
		return
	if not battlefield.playing or battlefield.paused:
		return
	Sfx.unlock()
	match kc:
		KEY_1: battlefield.dispatch_action(0, "send", 0)
		KEY_2: battlefield.dispatch_action(0, "send", 1)
		KEY_3: battlefield.dispatch_action(0, "send", 2)
		KEY_4: battlefield.dispatch_action(0, "send", 3)
		KEY_5: battlefield.dispatch_action(0, "send", 4)
		KEY_6:
			if battlefield.two_player: battlefield.dispatch_action(1, "send", 0)
		KEY_7:
			if battlefield.two_player: battlefield.dispatch_action(1, "send", 1)
		KEY_8:
			if battlefield.two_player: battlefield.dispatch_action(1, "send", 2)
		KEY_9:
			if battlefield.two_player: battlefield.dispatch_action(1, "send", 3)
		KEY_0:
			if battlefield.two_player: battlefield.dispatch_action(1, "send", 4)
		KEY_SPACE, KEY_E:
			battlefield.dispatch_action(0, "swap")
			get_viewport().set_input_as_handled()
		KEY_SHIFT, KEY_Q:
			if battlefield.two_player:
				battlefield.dispatch_action(1, "swap")
				get_viewport().set_input_as_handled()
