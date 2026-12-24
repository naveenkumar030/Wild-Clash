class_name BRHud
extends CanvasLayer

signal leave_pressed
signal mute_pressed
signal quality_toggled
signal inventory_pressed
signal settings_pressed
signal ping_pressed
signal play_again_pressed
signal spectate_pressed
signal ability_triggered
signal dash_triggered
signal attack_state_changed(holding: bool)

var _root: Control = null
var _overlay_draw: Control = null
var _minimap: Control = null
var _btn_leave: GlossyButton = null
var _btn_mute: IconButton = null
var _btn_qual: GlossyButton = null

# Touch action buttons (right side) & virtual joystick state (left side)
var _btn_attack: Control = null
var _btn_ability: Control = null
var _btn_dash: Control = null
var _joy_touch_id: int = -1
var _joy_origin := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var joy_vector := Vector2.ZERO
var touch_attack_held: bool = false
var _atk_touch_id: int = -1

# Results overlay
var _end_panel: PanelContainer = null
var _end_title: Label = null
var _end_sub: Label = null
var _end_stats: Label = null
var _btn_again: GlossyButton = null
var _btn_spectate: GlossyButton = null
var _btn_lobby: GlossyButton = null

# Dynamic state updated every frame from battle_royale_scene.gd
var alive_count: int = 50
var alive_teams: int = 50
var queue_size: int = 1
var total_players: int = 50
var teammates: Array[Dictionary] = [] # [{name, hp, max_hp, alive, pos}]
var ping_dots: Array[Dictionary] = [] # [{pos}]
var _btn_ping: GlossyButton = null
var kills: int = 0
var hp: int = 100
var max_hp: int = 100
var stamina: int = 100
var max_stamina: int = 100
var atk_stam_cost: float = 10.0
var ab_stam_cost: float = 25.0
var dash_stam_cost: float = 20.0
var shield: int = 0
var evo_stage: int = 0
var evo_title: String = "LION"
var strong_txt: String = ""
var weak_txt: String = ""
var xp_norm: float = 0.0
var ab_cd: float = 0.0
var ab_max_cd: float = 7.0
var ab_name: String = "ABILITY"
var dash_cd: float = 0.0
var dash_max_cd: float = 3.0
var animal_name: String = "LION"
var animal_col := Color("#ffc531")
var zone_phase: int = 1
var zone_timer: float = 18.0
var zone_shrinking: bool = false
var mode_tag: String = "SOLO • BOTS"
var low_quality: bool = false
var spectating_name: String = ""
var net_status_text: String = ""
var rtt_ms: int = -1

var world: BRWorldConfig = null
var minimap_texture: Texture2D = null
var weather_id: String = "clear"
var show_weather_fx: bool = true
var touch_mode: String = "auto" # auto | always | off
var terrain_label: String = ""
var biome_label: String = "FOREST"
var player_aim: float = 0.0
var _dmg_vignette: float = 0.0
var _wx_t: float = 0.0
var zone_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var zone_radius: float = 1680.0
var next_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var next_radius: float = 1150.0
var player_pos := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)

var kill_feed: Array[Dictionary] = [] # {text, life, col}
var _show_touch_hint: bool = false
var _minimap_accum: float = 0.0
var _pad_atk_key: String = ""
var _pad_ab_key: String = ""
var _pad_dash_key: String = ""

func _ready() -> void:
	layer = 10
	_show_touch_hint = DisplayServer.is_touchscreen_available()

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_root.gui_input.connect(_on_root_gui_input)
	add_child(_root)

	_overlay_draw = Control.new()
	_overlay_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_draw.draw.connect(_draw_hud)
	_root.add_child(_overlay_draw)

	# Minimap (top-right anchored)
	_minimap = Control.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-118, 10)
	_minimap.size = Vector2(108, 108)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	_root.add_child(_minimap)

	# Compact top utility buttons right below minimap
	_btn_leave = GlossyButton.new()
	_btn_leave.setup("LEAVE", "glass", "back", 9, 8.0, 2.5)
	_btn_leave.icon_size = 5.0
	_btn_leave.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_leave.position = Vector2(-118, 124)
	_btn_leave.size = Vector2(58, 26)
	_btn_leave.pressed.connect(func() -> void: leave_pressed.emit())
	_root.add_child(_btn_leave)

	_btn_mute = IconButton.new()
	_btn_mute.setup("mute" if Sfx.muted else "sound", "Toggle Mute")
	_btn_mute.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_mute.position = Vector2(-54, 124)
	_btn_mute.size = Vector2(28, 26)
	_btn_mute.pressed.connect(func() -> void: mute_pressed.emit())
	_root.add_child(_btn_mute)

	_btn_qual = GlossyButton.new()
	_btn_qual.setup("GFX: HI", "glass", "", 9, 7.0, 2.5)
	_btn_qual.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_qual.position = Vector2(-118, 154)
	_btn_qual.size = Vector2(58, 24)
	_btn_qual.pressed.connect(func() -> void: quality_toggled.emit())
	_root.add_child(_btn_qual)

	var b_bag := GlossyButton.new()
	b_bag.setup("BAG", "emerald", "", 9, 7.0, 2.5)
	b_bag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b_bag.position = Vector2(-56, 154)
	b_bag.size = Vector2(46, 24)
	b_bag.pressed.connect(func() -> void:
		Sfx.ui_click()
		inventory_pressed.emit()
	)
	_root.add_child(b_bag)

	var b_set := IconButton.new()
	b_set.setup("gear", "Settings")
	b_set.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b_set.position = Vector2(-24, 124)
	b_set.size = Vector2(24, 26)
	b_set.pressed.connect(func() -> void:
		Sfx.ui_click()
		settings_pressed.emit()
	)
	_root.add_child(b_set)

	_btn_ping = GlossyButton.new()
	_btn_ping.setup("PING [F]", "blue", "", 8, 6.0, 2.0)
	_btn_ping.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_ping.position = Vector2(-118, 182)
	_btn_ping.size = Vector2(68, 22)
	_btn_ping.visible = false
	_btn_ping.pressed.connect(func() -> void: ping_pressed.emit())
	_root.add_child(_btn_ping)

	# Touch/Click action pads anchored bottom-right
	_btn_attack = Control.new()
	_btn_attack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_attack.position = Vector2(-106, -106)
	_btn_attack.size = Vector2(88, 88)
	_btn_attack.draw.connect(_draw_attack_pad)
	_btn_attack.gui_input.connect(_on_attack_pad_input)
	_root.add_child(_btn_attack)

	_btn_ability = Control.new()
	_btn_ability.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_ability.position = Vector2(-188, -124)
	_btn_ability.size = Vector2(74, 74)
	_btn_ability.draw.connect(_draw_ability_pad)
	_btn_ability.gui_input.connect(_on_ability_pad_input)
	_root.add_child(_btn_ability)

	_btn_dash = Control.new()
	_btn_dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_dash.position = Vector2(-176, -48)
	_btn_dash.size = Vector2(60, 42)
	_btn_dash.draw.connect(_draw_dash_pad)
	_btn_dash.gui_input.connect(_on_dash_pad_input)
	_root.add_child(_btn_dash)

	_build_end_panel()
	set_muted(Sfx.muted)

func _build_end_panel() -> void:
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.position = Vector2(-160, -145)
	_end_panel.size = Vector2(320, 290)
	var sb := DrawUtil.make_stylebox(Color(0.045, 0.13, 0.095, 0.96), Color("#ffc531"), 16, 2, 18, 16)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 14
	_end_panel.custom_minimum_size = Vector2(340, 320)
	_end_panel.position = Vector2(-170, -160)
	_end_panel.add_theme_stylebox_override("panel", sb)
	_end_panel.visible = false
	_root.add_child(_end_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_end_panel.add_child(v)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 24)
	_end_title.add_theme_color_override("font_color", Color("#ffd54f"))
	v.add_child(_end_title)

	_end_sub = Label.new()
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.add_theme_font_size_override("font_size", 13)
	_end_sub.add_theme_color_override("font_color", Color("#d6f2e2"))
	v.add_child(_end_sub)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_stats.add_theme_font_size_override("font_size", 12)
	_end_stats.add_theme_color_override("font_color", Color("#ffe885"))
	v.add_child(_end_stats)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	_btn_again = GlossyButton.new()
	_btn_again.setup("PLAY AGAIN", "gold", "retry", 14, 12.0, 4.0)
	_btn_again.custom_minimum_size = Vector2(0, 42)
	_btn_again.pressed.connect(func() -> void: play_again_pressed.emit())
	v.add_child(_btn_again)

	_btn_spectate = GlossyButton.new()
	_btn_spectate.setup("SPECTATE", "blue", "play", 13, 11.0, 3.5)
	_btn_spectate.custom_minimum_size = Vector2(0, 36)
	_btn_spectate.pressed.connect(func() -> void:
		_end_panel.visible = false
		spectate_pressed.emit()
	)
	v.add_child(_btn_spectate)

	_btn_lobby = GlossyButton.new()
	_btn_lobby.setup("BACK TO LOBBY", "glass", "back", 12, 11.0, 3.0)
	_btn_lobby.custom_minimum_size = Vector2(0, 34)
	_btn_lobby.pressed.connect(func() -> void: leave_pressed.emit())
	v.add_child(_btn_lobby)

func set_muted(m: bool) -> void:
	if _btn_mute != null:
		_btn_mute.set_kind("mute" if m else "sound")

func set_quality(is_low: bool) -> void:
	low_quality = is_low
	if _btn_qual != null:
		_btn_qual.set_label("GFX: LOW" if low_quality else "GFX: HI")

func push_kill_feed(killer_name: String, victim_name: String, weapon_tag: String, highlight: bool) -> void:
	kill_feed.append({
		"text": "%s [%s] %s" % [killer_name, weapon_tag, victim_name],
		"life": 5.5,
		"col": Color("#ffe25a") if highlight else Color("#f2f7f4"),
	})
	while kill_feed.size() > 4:
		kill_feed.pop_front()

func flash_damage(strength: float = 0.55) -> void:
	_dmg_vignette = maxf(_dmg_vignette, clampf(strength, 0.15, 0.85))

func show_result(title_txt: String, sub_txt: String, stats_txt: String, allow_spectate: bool, allow_replay: bool, is_victory: bool = false) -> void:
	_end_title.text = title_txt
	_end_title.add_theme_color_override("font_color", UITheme.GOLD if is_victory else UITheme.CRIMSON)
	var sb: StyleBoxFlat = _end_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = UITheme.GOLD if is_victory else UITheme.CRIMSON
	_end_sub.text = sub_txt
	_end_stats.text = stats_txt
	_btn_spectate.visible = allow_spectate
	_btn_again.visible = allow_replay
	_end_panel.visible = true

func hide_result() -> void:
	_end_panel.visible = false

func _process(delta: float) -> void:
	var dt: float = minf(0.05, delta)
	_wx_t += dt
	_dmg_vignette = maxf(0.0, _dmg_vignette - dt * 1.65)
	var show_pads: bool = (touch_mode == "always") or (touch_mode == "auto" and true)
	if touch_mode == "off":
		show_pads = false
	if _btn_ping != null:
		_btn_ping.visible = (queue_size > 1)
	_btn_attack.visible = show_pads
	_btn_ability.visible = show_pads
	_btn_dash.visible = show_pads
	var kept: Array[Dictionary] = []
	for kf in kill_feed:
		kf["life"] = float(kf["life"]) - dt
		if float(kf["life"]) > 0.0:
			kept.append(kf)
	kill_feed = kept
	_overlay_draw.queue_redraw()
	_minimap_accum += dt
	if _minimap_accum >= BRTypes.SNAPSHOT_INTERVAL:
		_minimap_accum = 0.0
		_minimap.queue_redraw()
	if show_pads:
		var atk_key: String = "%d|%d|%d" % [1 if float(stamina) >= atk_stam_cost else 0, 1 if touch_attack_held else 0, int(atk_stam_cost)]
		if atk_key != _pad_atk_key:
			_pad_atk_key = atk_key
			_btn_attack.queue_redraw()
		var ab_key: String = "%d|%d|%s|%d" % [1 if float(stamina) >= ab_stam_cost else 0, int(round(ab_cd * 10.0)), ab_name, animal_col.to_rgba32()]
		if ab_key != _pad_ab_key:
			_pad_ab_key = ab_key
			_btn_ability.queue_redraw()
		var dash_key: String = "%d|%d" % [1 if float(stamina) >= dash_stam_cost else 0, int(round(dash_cd * 10.0))]
		if dash_key != _pad_dash_key:
			_pad_dash_key = dash_key
			_btn_dash.queue_redraw()

# --- Input handlers (left floating joystick + right action pads, emulation-safe!) ---
func _on_root_gui_input(event: InputEvent) -> void:
	var vp_w: float = _root.size.x
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and st.position.x < vp_w * 0.55 and _joy_touch_id == -1:
			_joy_touch_id = st.index
			_joy_origin = st.position
			_joy_knob = st.position
			joy_vector = Vector2.ZERO
			_show_touch_hint = true
		elif not st.pressed and st.index == _joy_touch_id:
			_joy_touch_id = -1
			joy_vector = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			var d: Vector2 = sd.position - _joy_origin
			var max_r: float = 54.0
			if d.length() > max_r:
				d = d.normalized() * max_r
			_joy_knob = _joy_origin + d
			joy_vector = d / max_r

func _on_attack_pad_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION: return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			touch_attack_held = mb.pressed
			attack_state_changed.emit(touch_attack_held)
			_btn_attack.accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_atk_touch_id = st.index
			touch_attack_held = true
			attack_state_changed.emit(true)
			_btn_attack.accept_event()
		elif st.index == _atk_touch_id:
			_atk_touch_id = -1
			touch_attack_held = false
			attack_state_changed.emit(false)
			_btn_attack.accept_event()

func _on_ability_pad_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION: return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			ability_triggered.emit()
			_btn_ability.accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			ability_triggered.emit()
			_btn_ability.accept_event()

func _on_dash_pad_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION: return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			dash_triggered.emit()
			_btn_dash.accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			dash_triggered.emit()
			_btn_dash.accept_event()

# --- Crisp Vector HUD Drawing ---
func _draw_hud() -> void:
	var vw: float = _root.size.x
	var vh: float = _root.size.y

	# Top-left status pills (ALIVE / TEAMS / KILLS / MODE)
	DrawUtil.round_rect(_overlay_draw, Rect2(10, 10, 102, 32), 10.0, Color(0.04, 0.12, 0.08, 0.86), Color("#ffc531"), 1.5)
	DrawUtil.text_mid(_overlay_draw, "ALIVE  %d/%d" % [alive_count, total_players], 61.0, 26.0, 12, Color("#ffe885"))

	DrawUtil.round_rect(_overlay_draw, Rect2(118, 10, 74, 32), 10.0, Color(0.04, 0.12, 0.08, 0.86), Color("#ff6b57"), 1.5)
	DrawUtil.text_mid(_overlay_draw, "KO  %d" % kills, 155.0, 26.0, 12, Color("#ffb0a3"))

	DrawUtil.round_rect(_overlay_draw, Rect2(10, 46, 118, 20), 7.0, Color(0.04, 0.12, 0.08, 0.78), Color("#3ae8d0"), 1.0)
	var m_txt: String = ("%s • T:%d" % [BRTypes.queue_label(queue_size), alive_teams]) if queue_size > 1 else mode_tag
	DrawUtil.text_mid(_overlay_draw, m_txt, 69.0, 56.0, 9, Color("#6ef7e4"))
	if rtt_ms >= 0:
		var rtt_col: Color = Color("#49e368") if rtt_ms < 80 else (Color("#ffd54f") if rtt_ms < 160 else Color("#ff6b57"))
		DrawUtil.round_rect(_overlay_draw, Rect2(134, 46, 60, 20), 7.0, Color(0.04, 0.12, 0.08, 0.80), rtt_col, 1.0)
		DrawUtil.text_mid(_overlay_draw, "%d ms" % rtt_ms, 164.0, 56.0, 9, rtt_col)

	# Top-center storm timer banner + Weather / Biome chip
	var z_col: Color = Color("#ff5af2") if zone_shrinking else Color("#d6b5ff")
	var z_txt: String = ("STORM CLOSING  %.0fs" % zone_timer) if zone_shrinking else ("PHASE %d  •  %.0fs" % [zone_phase, zone_timer])
	DrawUtil.round_rect(_overlay_draw, Rect2(vw * 0.5 - 88.0, 10.0, 176.0, 26.0), 9.0, Color(0.14, 0.04, 0.19, 0.85), z_col, 1.4)
	DrawUtil.text_mid(_overlay_draw, z_txt, vw * 0.5, 23.0, 11, z_col)

	var w_info: Dictionary = BRTypes.WEATHER_DEFS.get(weather_id, BRTypes.WEATHER_DEFS["clear"])
	var w_col: Color = w_info["col"]
	DrawUtil.round_rect(_overlay_draw, Rect2(vw * 0.5 - 92.0, 40.0, 184.0, 18.0), 7.0, Color(0.04, 0.12, 0.08, 0.78), w_col, 1.0)
	DrawUtil.text_mid(_overlay_draw, "%s  •  %s" % [biome_label.to_upper(), str(w_info["label"])], vw * 0.5, 49.0, 9, w_col)

	# Terrain warning/status badge right under weather chip
	if not terrain_label.is_empty():
		var t_col: Color = Color("#ff6b2b") if terrain_label == "LAVA!" else (Color("#7cf7ff") if terrain_label == "ICE" or terrain_label == "WATER" else Color("#ffd566"))
		DrawUtil.round_rect(_overlay_draw, Rect2(vw * 0.5 - 52.0, 62.0, 104.0, 18.0), 6.0, Color(0.05, 0.10, 0.08, 0.86), t_col, 1.1)
		DrawUtil.text_mid(_overlay_draw, terrain_label, vw * 0.5, 71.0, 9, t_col)

	# Subtle screen-space dynamic weather tint & pooled rain/snow/sand/ash particles
	if show_weather_fx:
		var w_tint: Color = w_info["tint"]
		if w_tint.a > 0.01:
			_overlay_draw.draw_rect(Rect2(0, 0, vw, vh), w_tint)
		if weather_id != "clear" and weather_id != "heatwave" and weather_id != "fog":
			var p_cnt: int = 16 if low_quality else 42
			for wi in p_cnt:
				var seed_f: float = float(wi)
				if weather_id == "rain" or weather_id == "monsoon":
					var rx: float = fposmod(seed_f * 97.3 + _wx_t * (140.0 if weather_id == "monsoon" else 40.0), vw)
					var ry: float = fposmod(seed_f * 151.7 + _wx_t * 620.0, vh)
					_overlay_draw.draw_line(Vector2(rx, ry), Vector2(rx + (6.0 if weather_id == "monsoon" else 2.0), ry + 18.0), Color(0.75, 0.94, 1.0, 0.42), 1.4)
				elif weather_id == "blizzard":
					var sx: float = fposmod(seed_f * 83.1 + _wx_t * 190.0 + sin(_wx_t * 2.0 + seed_f) * 20.0, vw)
					var sy: float = fposmod(seed_f * 137.9 + _wx_t * 150.0, vh)
					DrawUtil.oval(_overlay_draw, sx, sy, 2.8, 2.8, Color(1.0, 1.0, 1.0, 0.65), 6)
				elif weather_id == "sandstorm":
					var dx: float = fposmod(seed_f * 71.9 + _wx_t * 360.0, vw)
					var dy: float = fposmod(seed_f * 119.3 + _wx_t * 45.0, vh)
					_overlay_draw.draw_line(Vector2(dx, dy), Vector2(dx + 22.0, dy + 3.0), Color(0.95, 0.78, 0.44, 0.36), 1.8)
				elif weather_id == "ashfall":
					var ax: float = fposmod(seed_f * 103.5 + _wx_t * 65.0 + sin(_wx_t * 1.8 + seed_f) * 18.0, vw)
					var ay: float = fposmod(seed_f * 167.2 + _wx_t * 88.0, vh)
					var is_ember: bool = (wi % 4 == 0)
					DrawUtil.oval(_overlay_draw, ax, ay, 2.5 if is_ember else 2.2, 2.5 if is_ember else 2.2, Color("#ff7c24") if is_ember else Color(0.24, 0.22, 0.22, 0.58), 6)

	# Crimson damage vignette pulse along screen edges
	if _dmg_vignette > 0.01:
		var va: float = _dmg_vignette * 0.42
		var bw_v: float = 42.0
		_overlay_draw.draw_rect(Rect2(0, 0, vw, bw_v), Color(0.95, 0.16, 0.12, va))
		_overlay_draw.draw_rect(Rect2(0, vh - bw_v, vw, bw_v), Color(0.95, 0.16, 0.12, va))
		_overlay_draw.draw_rect(Rect2(0, bw_v, bw_v, vh - bw_v * 2.0), Color(0.95, 0.16, 0.12, va))
		_overlay_draw.draw_rect(Rect2(vw - bw_v, bw_v, bw_v, vh - bw_v * 2.0), Color(0.95, 0.16, 0.12, va))

	if not spectating_name.is_empty():
		DrawUtil.round_rect(_overlay_draw, Rect2(vw * 0.5 - 102.0, 42.0, 204.0, 22.0), 8.0, Color(0.04, 0.12, 0.08, 0.85), Color("#6ef7e4"), 1.2)
		DrawUtil.text_mid(_overlay_draw, "SPECTATING: " + spectating_name.to_upper(), vw * 0.5, 53.0, 10, Color("#96fff0"))
	if not net_status_text.is_empty():
		DrawUtil.round_rect(_overlay_draw, Rect2(vw * 0.5 - 138.0, 84.0, 276.0, 26.0), 9.0, Color(0.28, 0.14, 0.02, 0.92), Color("#ffd54f"), 1.5)
		DrawUtil.text_mid(_overlay_draw, net_status_text, vw * 0.5, 97.0, 11, Color("#ffe885"))

	# Kill feed + Duo/Squad teammate strip
	var feed_y0: float = 76.0
	if queue_size > 1 and not teammates.is_empty():
		for mi in teammates.size():
			var tm: Dictionary = teammates[mi]
			var my: float = 74.0 + float(mi) * 20.0
			var mr: float = clampf(float(tm["hp"]) / maxf(1.0, float(tm["max_hp"])), 0.0, 1.0)
			DrawUtil.round_rect(_overlay_draw, Rect2(10.0, my, 122.0, 16.0), 5.0, Color(0.03, 0.11, 0.08, 0.84), Color("#49e368") if bool(tm["alive"]) else Color("#6e7a74"), 1.0)
			if bool(tm["alive"]):
				DrawUtil.round_rect(_overlay_draw, Rect2(12.0, my + 11.0, 118.0 * mr, 3.0), 1.5, Color("#49e368"))
			DrawUtil.text_mid(_overlay_draw, str(tm["name"]).left(12), 16.0, my + 6.5, 8, Color("#c2ffd0") if bool(tm["alive"]) else Color("#808f88"), HORIZONTAL_ALIGNMENT_LEFT)
		feed_y0 = 78.0 + float(teammates.size()) * 20.0
	for i in kill_feed.size():
		var kf: Dictionary = kill_feed[i]
		var ka: float = clampf(float(kf["life"]) / 1.2, 0.0, 1.0)
		var kc: Color = kf["col"]
		var ky: float = feed_y0 + float(i) * 19.0
		DrawUtil.text_outline(_overlay_draw, str(kf["text"]), 12.0, ky + 6.0, 10, Color(kc.r, kc.g, kc.b, ka), Color(0, 0, 0, ka * 0.8), 2, HORIZONTAL_ALIGNMENT_LEFT)

	# Bottom-left Vitality & Stamina & Evo panel
	var vy: float = vh - 102.0
	DrawUtil.round_rect(_overlay_draw, Rect2(10.0, vy, 212.0, 92.0), 12.0, Color(0.04, 0.12, 0.08, 0.88), animal_col, 1.5)
	DrawUtil.text_mid(_overlay_draw, "%s  •  S%d" % [evo_title, evo_stage + 1], 20.0, vy + 14.0, 10, animal_col, HORIZONTAL_ALIGNMENT_LEFT)
	# HP bar
	DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 24.0, 192.0, 14.0), 6.0, Color(0, 0, 0, 0.55))
	var hp_r: float = clampf(float(hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)
	if hp_r > 0.01:
		DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 24.0, maxf(10.0, 192.0 * hp_r), 14.0), 6.0, Color("#49e368") if hp_r > 0.35 else Color("#ff5245"))
	DrawUtil.text_mid(_overlay_draw, "HP %d/%d" % [hp, max_hp], 116.0, vy + 31.0, 9, Color("#fffdf5"))
	# Stamina bar
	DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 42.0, 192.0, 11.0), 5.0, Color(0, 0, 0, 0.55))
	var st_r: float = clampf(float(stamina) / maxf(1.0, float(max_stamina)), 0.0, 1.0)
	if st_r > 0.01:
		DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 42.0, maxf(8.0, 192.0 * st_r), 11.0), 5.0, Color("#ffca28") if st_r >= 0.2 else Color("#ff6e5a"))
	DrawUtil.text_mid(_overlay_draw, "STAM %d/%d" % [stamina, max_stamina], 116.0, vy + 47.5, 8, Color("#241800") if st_r >= 0.4 else Color("#fffdf5"))
	# Shield bar
	DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 57.0, 192.0, 7.0), 3.5, Color(0, 0, 0, 0.5))
	if shield > 0:
		var sh_r: float = clampf(float(shield) / 90.0, 0.0, 1.0)
		DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 57.0, maxf(8.0, 192.0 * sh_r), 7.0), 3.5, Color("#5ee7ff"))
	# Evo XP bar
	DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 68.0, 192.0, 6.0), 3.0, Color(0, 0, 0, 0.5))
	if xp_norm > 0.01:
		DrawUtil.round_rect(_overlay_draw, Rect2(20.0, vy + 68.0, maxf(6.0, 192.0 * xp_norm), 6.0), 3.0, Color("#ffe25a"))
	# Compact strengths / weaknesses strip
	if not strong_txt.is_empty():
		DrawUtil.text_mid(_overlay_draw, "+%s  |  -%s" % [strong_txt, weak_txt], 20.0, vy + 82.0, 8, Color("#c9e6d6"), HORIZONTAL_ALIGNMENT_LEFT)

	# Subtle PC control strip when no touch joystick active
	if not _show_touch_hint and vw >= 680.0:
		DrawUtil.text_outline(_overlay_draw, "WASD Move • LMB Attack • Q/E Ability • Space Dash • I Bag • F Ping • Esc Settings", vw * 0.5, vh - 16.0, 10, Color(1, 1, 1, 0.72), Color(0, 0, 0, 0.65), 2)

	# Floating virtual joystick visual
	if _joy_touch_id != -1:
		DrawUtil.oval(_overlay_draw, _joy_origin.x, _joy_origin.y, 54.0, 54.0, Color(1, 1, 1, 0.14), 24)
		DrawUtil.oval_stroke(_overlay_draw, _joy_origin.x, _joy_origin.y, 54.0, 54.0, Color(1, 1, 1, 0.45), 2.0, 24)
		DrawUtil.oval(_overlay_draw, _joy_knob.x, _joy_knob.y, 24.0, 24.0, Color(0.42, 0.96, 0.85, 0.72), 18)

func _draw_minimap() -> void:
	var s: float = _minimap.size.x
	DrawUtil.round_rect(_minimap, Rect2(0, 0, s, s), 10.0, Color(0.06, 0.18, 0.15, 0.88), Color("#ffc531"), 1.6)
	var ws: float = world.world_size if world != null else BRTypes.WORLD_SIZE
	var sc: float = (s - 6.0) / ws
	var ox: float = 3.0
	var oy: float = 3.0
	if minimap_texture != null:
		_minimap.draw_texture_rect(minimap_texture, Rect2(ox, oy, s - 6.0, s - 6.0), false)
	else:
		_minimap.draw_rect(Rect2(ox, oy, s - 6.0, s - 6.0), Color("#245931"))
	# Next & current storm rings
	var edge_c: Color = world.map_def.storm_edge_color if (world != null and world.map_def != null) else Color("#ff5af2")
	_minimap.draw_arc(Vector2(ox + next_center.x * sc, oy + next_center.y * sc), maxf(2.0, next_radius * sc), 0.0, TAU, 24, Color(1, 1, 1, 0.78), 1.2, true)
	_minimap.draw_arc(Vector2(ox + zone_center.x * sc, oy + zone_center.y * sc), maxf(2.0, zone_radius * sc), 0.0, TAU, 24, edge_c, 1.6, true)
	# Teammate emerald dots & ping beacons on minimap
	for tm in teammates:
		if bool(tm["alive"]):
			var tp: Vector2 = tm["pos"] as Vector2
			DrawUtil.oval(_minimap, ox + tp.x * sc, oy + tp.y * sc, 3.0, 3.0, Color("#49e368"), 8)
	for pg in ping_dots:
		var gp: Vector2 = pg["pos"] as Vector2
		DrawUtil.oval_stroke(_minimap, ox + gp.x * sc, oy + gp.y * sc, 4.5, 4.5, Color("#7cf7ff"), 1.6, 8)
	# Directional player arrow on minimap
	var pp := Vector2(ox + player_pos.x * sc, oy + player_pos.y * sc)
	var fwd := Vector2(cos(player_aim), sin(player_aim))
	var perp := Vector2(-fwd.y, fwd.x)
	DrawUtil.tri(_minimap, Color("#7cf7ff"), pp + fwd * 6.0, pp - fwd * 4.0 - perp * 3.8, pp - fwd * 4.0 + perp * 3.8)

func _draw_attack_pad() -> void:
	var r: float = _btn_attack.size.x * 0.5
	var c := Vector2(r, r)
	var has_stam: bool = float(stamina) >= atk_stam_cost
	var bg_col: Color = Color(0.92, 0.28, 0.22, 0.84 if touch_attack_held else 0.68) if has_stam else Color(0.32, 0.22, 0.22, 0.72)
	DrawUtil.oval(_btn_attack, c.x, c.y, r - 2.0, r - 2.0, bg_col, 24)
	DrawUtil.oval_stroke(_btn_attack, c.x, c.y, r - 2.0, r - 2.0, Color("#fff5b8") if has_stam else Color("#786565"), 2.4, 24)
	DrawUtil.text_mid(_btn_attack, "ATK", c.x, c.y - 4.0, 14, Color("#fffdf5"))
	DrawUtil.text_mid(_btn_attack, "%d STAM" % int(atk_stam_cost), c.x, c.y + 12.0, 8, Color("#ffd8b8") if has_stam else Color("#ff8a65"))

func _draw_ability_pad() -> void:
	var r: float = _btn_ability.size.x * 0.5
	var c := Vector2(r, r)
	var has_stam: bool = float(stamina) >= ab_stam_cost
	var ready: bool = ab_cd <= 0.01 and has_stam
	var fill_c: Color = Color(animal_col.r, animal_col.g, animal_col.b, 0.84) if ready else Color(0.16, 0.22, 0.20, 0.78)
	DrawUtil.oval(_btn_ability, c.x, c.y, r - 2.0, r - 2.0, fill_c, 22)
	DrawUtil.oval_stroke(_btn_ability, c.x, c.y, r - 2.0, r - 2.0, Color("#fff5b8") if ready else Color("#6a8579"), 2.2, 22)
	if ab_cd > 0.01:
		var prog: float = clampf(1.0 - ab_cd / maxf(0.1, ab_max_cd), 0.0, 1.0)
		_btn_ability.draw_arc(c, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 22, Color("#ffe25a"), 3.4, true)
		DrawUtil.text_mid(_btn_ability, "%.1f" % ab_cd, c.x, c.y, 14, Color("#ffe885"))
	else:
		DrawUtil.text_mid(_btn_ability, "Q" if has_stam else "LOW", c.x, c.y - 9.0, 10, Color("#15110a") if has_stam else Color("#ff8a65"))
		DrawUtil.text_mid(_btn_ability, ab_name.left(6).to_upper(), c.x, c.y + 6.0, 9, Color("#fffdf5"))

func _draw_dash_pad() -> void:
	var w: float = _btn_dash.size.x
	var h: float = _btn_dash.size.y
	var has_stam: bool = float(stamina) >= dash_stam_cost
	var ready: bool = dash_cd <= 0.01 and has_stam
	DrawUtil.round_rect(_btn_dash, Rect2(0, 0, w, h), 12.0, Color(0.18, 0.58, 0.88, 0.82) if ready else Color(0.14, 0.20, 0.24, 0.76), Color("#bfe8ff") if ready else Color("#5b7480"), 1.8)
	DrawUtil.text_mid(_btn_dash, "DASH" if ready else (("%.1f" % dash_cd) if dash_cd > 0.01 else "LOW"), w * 0.5, h * 0.5, 10, Color("#fffdf5") if ready else Color("#ffb09c"))
