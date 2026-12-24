class_name MenuView
extends Control

signal battle_royale_pressed
signal duel_1v1_pressed
signal levels_pressed
signal quick_match_pressed
signal duo_pressed
signal armory_pressed
signal crates_pressed
signal guide_pressed
signal mode_cycled
signal diff_cycled
signal mute_toggled
signal settings_pressed

const W: float = 440.0
const H: float = 736.0

var campaign_data: CampaignData = null
var mode_key: String = "standard"
var ai_diff_key: String = "smart"

var _bg_tex: Texture2D = null
var _logo_tex: Texture2D = null
var _halo_tex: GradientTexture2D = null

var _t: float = 0.0
var _motes: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

# Diorama clash animation
var _lion_hop: float = 0.0
var _lion_vz: float = 0.0
var _rhino_hop: float = 0.0
var _rhino_vz: float = 0.0
var _clash_flash: float = 0.0
var _blink_t: float = 2.6
var _blink_dur: float = 0.0

# Floating UI elements
var _btn_mute: IconButton = null
var _btn_settings: IconButton = null
var _btn_mode: GlossyButton = null
var _btn_diff: GlossyButton = null
var _btn_br: GlossyButton = null
var _btn_levels: GlossyButton = null
var _btn_quick: GlossyButton = null
var _btn_duo: GlossyButton = null
var _btn_armory: GlossyButton = null
var _btn_crates: GlossyButton = null
var _btn_guide: GlossyButton = null
var _coins_lbl: Label = null
var _stars_lbl: Label = null

var _levels_badge_txt: String = "LV 1 • 0/300"
var _armory_alert: bool = false
var _crates_count: int = 0

func _init() -> void:
	_rng.randomize()
	position = Vector2.ZERO
	size = Vector2(W, H)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://menu_bg.png"):
		_bg_tex = load("res://menu_bg.png")
	if ResourceLoader.exists("res://logo_menu_nobg.png"):
		_logo_tex = load("res://logo_menu_nobg.png")
	_halo_tex = DrawUtil.make_radial_tex(Color(1.0, 0.94, 0.72, 0.34), Color(1.0, 0.85, 0.45, 0.0), 128)

	for _i in 28:
		_motes.append({
			"x": _rng.randf_range(12.0, W - 12.0),
			"y": _rng.randf_range(180.0, H - 10.0),
			"r": _rng.randf_range(1.2, 2.8),
			"vx": _rng.randf_range(-10.0, 12.0),
			"vy": _rng.randf_range(-20.0, -7.0),
			"phase": _rng.randf_range(0.0, TAU),
		})
	for _i in 4:
		_birds.append({
			"x": _rng.randf_range(0.0, W),
			"y": _rng.randf_range(58.0, 185.0),
			"spd": _rng.randf_range(16.0, 28.0),
			"sc": _rng.randf_range(0.75, 1.25),
			"ph": _rng.randf_range(0.0, TAU),
		})

func _ready() -> void:
	# Floating HUD pills (Top-left: Coins + Stars; Top-right: Mute)
	var coins_p := PanelContainer.new()
	coins_p.position = Vector2(12, 12)
	var csb := DrawUtil.make_stylebox(Color(0.14, 0.10, 0.02, 0.88), Color("#ffc531"), 11, 1, 9, 4)
	csb.border_width_bottom = 3
	coins_p.add_theme_stylebox_override("panel", csb)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 5)
	cr.alignment = BoxContainer.ALIGNMENT_CENTER
	var cic := Control.new()
	cic.custom_minimum_size = Vector2(14, 14)
	cic.draw.connect(func() -> void: DrawUtil.draw_coin_icon(cic, 7.0, 7.0, 6.2))
	cr.add_child(cic)
	_coins_lbl = Label.new()
	_coins_lbl.text = "0"
	_coins_lbl.add_theme_font_size_override("font_size", 12)
	_coins_lbl.add_theme_color_override("font_color", Color("#ffe885"))
	cr.add_child(_coins_lbl)
	coins_p.add_child(cr)
	add_child(coins_p)

	var stars_p := PanelContainer.new()
	stars_p.position = Vector2(88, 12)
	var ssb := DrawUtil.make_stylebox(Color(0.04, 0.16, 0.12, 0.88), Color("#3ae8d0"), 11, 1, 9, 4)
	ssb.border_width_bottom = 3
	stars_p.add_theme_stylebox_override("panel", ssb)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 5)
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	var sic := Control.new()
	sic.custom_minimum_size = Vector2(14, 14)
	sic.draw.connect(func() -> void: DrawUtil.draw_star(sic, 7.0, 7.0, 6.4, 2.8, Color("#ffd633")))
	sr.add_child(sic)
	_stars_lbl = Label.new()
	_stars_lbl.text = "0/300"
	_stars_lbl.add_theme_font_size_override("font_size", 12)
	_stars_lbl.add_theme_color_override("font_color", Color("#6ef7e4"))
	sr.add_child(_stars_lbl)
	stars_p.add_child(sr)
	add_child(stars_p)

	_btn_settings = IconButton.new()
	_btn_settings.setup("gear", "Settings & Graphics")
	_btn_settings.position = Vector2(W - 80, 12)
	_btn_settings.size = Vector2(32, 32)
	_btn_settings.pressed.connect(func() -> void:
		Sfx.ui_click()
		settings_pressed.emit()
	)
	add_child(_btn_settings)

	_btn_mute = IconButton.new()
	_btn_mute.setup("sound", "Toggle Sound (M)")
	_btn_mute.position = Vector2(W - 44, 12)
	_btn_mute.size = Vector2(32, 32)
	_btn_mute.pressed.connect(func() -> void: mute_toggled.emit())
	add_child(_btn_mute)

	# Compact 1-tap Mode & CPU cycle chips sitting cleanly above CTAs
	_btn_mode = GlossyButton.new()
	_btn_mode.setup("MODE: STANDARD", "glass", "star", 10, 10.0, 3.0)
	_btn_mode.icon_size = 5.5
	_btn_mode.position = Vector2(24, 468)
	_btn_mode.size = Vector2(214, 30)
	_btn_mode.pressed.connect(func() -> void: mode_cycled.emit())
	add_child(_btn_mode)

	_btn_diff = GlossyButton.new()
	_btn_diff.setup("CPU: SMART", "glass", "cpu", 10, 10.0, 3.0)
	_btn_diff.icon_size = 5.5
	_btn_diff.position = Vector2(246, 468)
	_btn_diff.size = Vector2(170, 30)
	_btn_diff.pressed.connect(func() -> void: diff_cycled.emit())
	add_child(_btn_diff)

	# Flagship Row: 50-Player BR + 1v1 Online Private Room Duel
	_btn_br = GlossyButton.new()
	_btn_br.setup("BATTLE ROYALE • 50P", "red", "star", 14, 14.0, 5.5)
	_btn_br.icon_size = 7.5
	_btn_br.position = Vector2(24, 506)
	_btn_br.size = Vector2(248, 50)
	_btn_br.pressed.connect(func() -> void: battle_royale_pressed.emit())
	add_child(_btn_br)

	var b_duel := GlossyButton.new()
	b_duel.setup("1v1 DUEL", "blue", "duo", 13, 14.0, 5.5)
	b_duel.icon_size = 6.8
	b_duel.position = Vector2(280, 506)
	b_duel.size = Vector2(136, 50)
	b_duel.pressed.connect(func() -> void: duel_1v1_pressed.emit())
	add_child(b_duel)

	# Campaign CTA: 100-Level Saga Map
	_btn_levels = GlossyButton.new()
	_btn_levels.setup("PLAY LEVELS", "gold", "levels", 16, 14.0, 5.0)
	_btn_levels.icon_size = 8.5
	_btn_levels.position = Vector2(24, 562)
	_btn_levels.size = Vector2(W - 48, 46)
	_btn_levels.pressed.connect(func() -> void: levels_pressed.emit())
	add_child(_btn_levels)

	# Secondary CTA: QUICK MATCH vs CPU (5-Lane)
	_btn_quick = GlossyButton.new()
	_btn_quick.setup("QUICK MATCH", "emerald", "cpu", 14, 13.0, 4.5)
	_btn_quick.icon_size = 7.5
	_btn_quick.position = Vector2(24, 614)
	_btn_quick.size = Vector2(W - 48, 40)
	_btn_quick.pressed.connect(func() -> void: quick_match_pressed.emit())
	add_child(_btn_quick)

	# Bottom 4-Tile Action Dock: 2P / ARMORY / BOXES / GUIDE
	var dock_w: float = (W - 48.0 - 21.0) / 4.0
	_btn_duo = GlossyButton.new()
	_btn_duo.setup("2P", "blue", "duo", 11, 12.0, 4.5)
	_btn_duo.icon_size = 6.8
	_btn_duo.position = Vector2(24, 662)
	_btn_duo.size = Vector2(dock_w, 46)
	_btn_duo.pressed.connect(func() -> void: duo_pressed.emit())
	add_child(_btn_duo)

	_btn_armory = GlossyButton.new()
	_btn_armory.setup("ARMOR", "red", "shield", 11, 12.0, 4.5)
	_btn_armory.icon_size = 6.8
	_btn_armory.position = Vector2(24 + dock_w + 7.0, 662)
	_btn_armory.size = Vector2(dock_w, 46)
	_btn_armory.pressed.connect(func() -> void: armory_pressed.emit())
	add_child(_btn_armory)

	_btn_crates = GlossyButton.new()
	_btn_crates.setup("BOXES", "gold", "star", 11, 12.0, 4.5)
	_btn_crates.icon_size = 6.8
	_btn_crates.position = Vector2(24 + (dock_w + 7.0) * 2.0, 662)
	_btn_crates.size = Vector2(dock_w, 46)
	_btn_crates.pressed.connect(func() -> void: crates_pressed.emit())
	add_child(_btn_crates)

	_btn_guide = GlossyButton.new()
	_btn_guide.setup("GUIDE", "glass", "book", 11, 12.0, 4.5)
	_btn_guide.icon_size = 6.8
	_btn_guide.position = Vector2(24 + (dock_w + 7.0) * 3.0, 662)
	_btn_guide.size = Vector2(dock_w, 46)
	_btn_guide.pressed.connect(func() -> void: guide_pressed.emit())
	add_child(_btn_guide)

	_add_overlay_badges()
	refresh()

func set_muted(muted: bool) -> void:
	if _btn_mute != null:
		_btn_mute.set_kind("mute" if muted else "sound")

func refresh() -> void:
	if _btn_mode != null and GameData.MODES.has(mode_key):
		var mlbl: String = str(GameData.MODES[mode_key]["label"]).to_upper()
		_btn_mode.set_label("MODE: " + mlbl)
	if _btn_diff != null and GameData.AI_DIFFS.has(ai_diff_key):
		var dlbl: String = str(GameData.AI_DIFFS[ai_diff_key]["label"]).to_upper()
		_btn_diff.set_label("CPU: " + dlbl)
	if campaign_data != null:
		if _coins_lbl != null:
			_coins_lbl.text = str(campaign_data.coins)
		if _stars_lbl != null:
			_stars_lbl.text = "%d/%d" % [campaign_data.total_stars(), CampaignData.MAX_STARS]
		_levels_badge_txt = "LV %d • %d/%d" % [campaign_data.unlocked_level, campaign_data.total_stars(), CampaignData.MAX_STARS]
		_armory_alert = campaign_data.can_afford_any()
		_crates_count = campaign_data.total_crates()
		if _btn_armory != null:
			_btn_armory.set_style("gold" if _armory_alert else "red", "shield")
		if _btn_crates != null:
			_btn_crates.set_style("gold" if _crates_count > 0 else "emerald", "star")
	queue_redraw()

func _trigger_clash() -> void:
	_lion_vz = 155.0
	_rhino_vz = 155.0
	_clash_flash = 0.55
	for i in 12:
		var a: float = (float(i) / 12.0) * TAU + _rng.randf_range(-0.2, 0.2)
		var spd: float = _rng.randf_range(50.0, 125.0)
		_sparks.append({
			"x": 220.0, "y": 414.0,
			"vx": cos(a) * spd, "vy": sin(a) * spd - 24.0,
			"r": _rng.randf_range(2.0, 4.2),
			"life": _rng.randf_range(0.32, 0.58),
			"max_life": 0.58,
			"c": Color("#ffe25a") if (i % 2 == 0) else Color("#fffdf0"),
		})

func _gui_input(event: InputEvent) -> void:
	var hit := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			hit = true
			pos = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			hit = true
			pos = st.position
	if hit and Rect2(95.0, 355.0, 250.0, 110.0).has_point(pos):
		Sfx.thud()
		Sfx.animal_call("lion", 2)
		_trigger_clash()
		accept_event()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt

	# Gentle floating pollen
	for m in _motes:
		m["x"] = float(m["x"]) + (float(m["vx"]) + sin(_t * 1.4 + float(m["phase"])) * 8.0) * dt
		m["y"] = float(m["y"]) + float(m["vy"]) * dt
		if float(m["y"]) < 160.0:
			m["y"] = H - 8.0
			m["x"] = _rng.randf_range(12.0, W - 12.0)
		if float(m["x"]) < 0.0: m["x"] = W
		elif float(m["x"]) > W: m["x"] = 0.0

	# Drifting distant birds
	for b in _birds:
		b["x"] = float(b["x"]) + float(b["spd"]) * dt
		if float(b["x"]) > W + 24.0:
			b["x"] = -24.0
			b["y"] = _rng.randf_range(58.0, 185.0)

	# Diorama hop physics
	if _lion_hop > 0.0 or _lion_vz > 0.0:
		_lion_vz -= 680.0 * dt
		_lion_hop += _lion_vz * dt
		if _lion_hop <= 0.0:
			_lion_hop = 0.0
			_lion_vz = 0.0
	if _rhino_hop > 0.0 or _rhino_vz > 0.0:
		_rhino_vz -= 680.0 * dt
		_rhino_hop += _rhino_vz * dt
		if _rhino_hop <= 0.0:
			_rhino_hop = 0.0
			_rhino_vz = 0.0
	_clash_flash = maxf(0.0, _clash_flash - dt)

	if _blink_dur > 0.0:
		_blink_dur = maxf(0.0, _blink_dur - dt)
	else:
		_blink_t -= dt
		if _blink_t <= 0.0:
			_blink_dur = 0.12
			_blink_t = _rng.randf_range(2.2, 4.6)

	var kept: Array[Dictionary] = []
	for sp in _sparks:
		sp["life"] = float(sp["life"]) - dt
		if float(sp["life"]) <= 0.0:
			continue
		sp["x"] = float(sp["x"]) + float(sp["vx"]) * dt
		sp["y"] = float(sp["y"]) + float(sp["vy"]) * dt
		sp["vy"] = float(sp["vy"]) + 210.0 * dt
		kept.append(sp)
	_sparks = kept
	queue_redraw()

func _draw() -> void:
	# 1. Painted savanna key art with ultra-subtle Ken Burns breathing zoom
	if _bg_tex != null:
		var z: float = 1.0 + 0.022 * (0.5 + 0.5 * sin(_t * 0.28))
		var dw: float = W * z
		var dh: float = H * z
		var ox: float = (W - dw) * 0.5 + sin(_t * 0.17) * 3.5
		var oy: float = (H - dh) * 0.5
		draw_texture_rect(_bg_tex, Rect2(ox, oy, dw, dh), false)
	else:
		draw_rect(Rect2(0, 0, W, H), Color("#1b4332"))

	# 2. Swaying warm golden sunbeams from the sunlit horizon
	var ray_o := Vector2(W * 0.52, 270.0)
	for i in 5:
		var a: float = -PI * 0.85 + float(i) * 0.31 + sin(_t * 0.35 + float(i) * 1.1) * 0.04
		var ray_alpha: float = 0.045 + 0.025 * sin(_t * 0.9 + float(i) * 1.7)
		var pts := PackedVector2Array([
			ray_o,
			ray_o + Vector2(cos(a - 0.08), sin(a - 0.08)) * 390.0,
			ray_o + Vector2(cos(a + 0.08), sin(a + 0.08)) * 390.0,
		])
		draw_colored_polygon(pts, Color(1.0, 0.92, 0.62, ray_alpha))

	# 3. Shimmering distant birds across the sky
	for b in _birds:
		var bx: float = float(b["x"])
		var by: float = float(b["y"]) + sin(_t * 2.1 + float(b["ph"])) * 3.0
		var wing: float = sin(_t * 6.8 + float(b["ph"])) * 3.4 * float(b["sc"])
		var s: float = 5.5 * float(b["sc"])
		var bcol := Color(0.22, 0.30, 0.28, 0.42)
		draw_line(Vector2(bx - s, by - wing), Vector2(bx, by), bcol, 1.4, true)
		draw_line(Vector2(bx, by), Vector2(bx + s, by - wing), bcol, 1.4, true)

	# 4. Twinkling sparkles along the winding turquoise river
	for ri in 6:
		var rx: float = 212.0 + float(ri % 3) * 20.0 + sin(_t * 0.8 + float(ri)) * 6.0
		var ry: float = 418.0 - float(ri) * 7.5
		var twinkle: float = maxf(0.0, sin(_t * 2.8 + float(ri) * 1.9))
		if twinkle > 0.35:
			DrawUtil.draw_sparkle(self, rx, ry, 2.2 + twinkle * 2.6, Color(1.0, 0.98, 0.82, twinkle * 0.72))

	# 5. Live Armored Lion vs Rhino Face-off Diorama in the lush foreground clearing!
	var clash_x: float = W * 0.5
	var clash_y: float = 416.0
	var p_tier: int = campaign_data.get_tier("lion") if campaign_data != null else 0
	var e_tier: int = 0
	if campaign_data != null:
		e_tier = int(campaign_data.get_level_def(campaign_data.unlocked_level)["enemy_tier"])

	# Grounded contact shadows
	var l_sh: float = clampf(1.0 - _lion_hop / 90.0, 0.5, 1.0)
	var r_sh: float = clampf(1.0 - _rhino_hop / 90.0, 0.5, 1.0)
	DrawUtil.oval(self, 156.0, 434.0, 30.0 * l_sh, 9.5 * l_sh, Color(0, 0, 0, 0.34 * l_sh), 20)
	DrawUtil.oval(self, 284.0, 434.0, 32.0 * r_sh, 10.0 * r_sh, Color(0, 0, 0, 0.34 * r_sh), 20)

	var bob_l: float = sin(_t * 3.1) * 1.6
	var bob_r: float = sin(_t * 3.1 + 1.4) * 1.6
	var lion_anim: Dictionary = {
		"rot": PI * 0.48 + sin(_t * 2.4) * 0.04,
		"breath": sin(_t * 2.9) * 0.04,
		"tail_sway": sin(_t * 3.8) * 7.0,
		"walk_phase": _t * 2.8,
		"blink": _blink_dur > 0.0,
	}
	var rhino_anim: Dictionary = {
		"rot": PI * 0.52 - sin(_t * 2.2) * 0.04,
		"breath": sin(_t * 2.6 + 1.0) * 0.04,
		"walk_phase": _t * 2.5 + 1.2,
		"blink": _blink_dur > 0.0,
	}
	AnimalRenderer.draw_animal(self, "lion", 156.0, clash_y - _lion_hop + bob_l, 29.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, lion_anim, p_tier)
	AnimalRenderer.draw_animal(self, "rhino", 284.0, clash_y - _rhino_hop + bob_r, 31.0, 1, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, rhino_anim, e_tier)

	# Ambient clash energy lightning bolt between the two rivals
	var bolt_s: float = 0.85 + 0.16 * sin(_t * 5.2) + _clash_flash * 0.5
	var bolt_a: float = 0.65 + 0.25 * sin(_t * 6.0)
	if _clash_flash > 0.01:
		draw_arc(Vector2(clash_x, clash_y - 2.0), 16.0 + (0.55 - _clash_flash) * 90.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.35, _clash_flash * 1.4), 3.0, true)
	DrawUtil.draw_bolt(self, clash_x, clash_y - 2.0 + sin(_t * 4.5) * 2.0, 13.0 * bolt_s, Color(1.0, 0.86, 0.24, bolt_a))

	# Click clash burst sparks
	for sp in _sparks:
		var sa: float = maxf(0.0, float(sp["life"]) / float(sp["max_life"]))
		var sc: Color = sp["c"]
		DrawUtil.oval(self, float(sp["x"]), float(sp["y"]), float(sp["r"]) * sa, float(sp["r"]) * sa, Color(sc.r, sc.g, sc.b, sa), 8)

	# 6. Soft bottom emerald gradient scrim so dock controls stay super crisp!
	var scrim_top: float = 446.0
	var bands: int = 16
	var band_h: float = (H - scrim_top) / float(bands)
	for bi in bands:
		var p: float = float(bi + 1) / float(bands)
		draw_rect(Rect2(0, scrim_top + float(bi) * band_h, W, band_h + 1.0), Color(0.035, 0.115, 0.078, p * p * 0.84))

	# 7. Warm floating pollen motes across foreground
	for m in _motes:
		var ma: float = 0.25 + 0.45 * maxf(0.0, sin(_t * 2.2 + float(m["phase"])))
		DrawUtil.oval(self, float(m["x"]), float(m["y"]), float(m["r"]), float(m["r"]), Color(1.0, 0.95, 0.68, ma), 8)

	# 8. Floating Wild Clash Logo directly over the bright sunlit sky (ZERO rectangle box!)
	var bob_logo: float = sin(_t * 1.9) * 3.5
	var lg_w: float = 318.0
	var lg_h: float = 203.0
	var lg_x: float = (W - lg_w) * 0.5
	var lg_y: float = 64.0 + bob_logo
	if _halo_tex != null:
		draw_texture_rect(_halo_tex, Rect2(W * 0.5 - 195.0, lg_y - 38.0, 390.0, 275.0), false)
	if _logo_tex != null:
		draw_texture_rect(_logo_tex, Rect2(lg_x, lg_y, lg_w, lg_h), false)
	# Subtle twinkle beside the logo's golden lightning bolt
	var sp_r: float = maxf(0.0, sin(_t * 3.4) * 6.5)
	if sp_r > 0.5:
		DrawUtil.draw_sparkle(self, W * 0.5 + 1.0, lg_y + 42.0, sp_r, Color(1.0, 0.98, 0.82, 0.9))

	# Draw subtle hint text inside the meadow clearing right below the diorama (above buttons).
	var hint_a: float = 0.65 + 0.25 * sin(_t * 2.5)
	DrawUtil.text_mid(self, "TAP HEROES TO CLASH", W * 0.5, 456.0, 9, Color(0.0, 0.0, 0.0, hint_a * 0.85))
	DrawUtil.text_mid(self, "TAP HEROES TO CLASH", W * 0.5, 455.0, 9, Color(1.0, 0.96, 0.80, hint_a))

func _add_overlay_badges() -> void:
	# Progress badge pinned neatly on top-right corner of LEVELS button
	var lv_badge := Control.new()
	lv_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_badge.position = Vector2(W - 122.0, 553.0)
	lv_badge.size = Vector2(96.0, 18.0)
	lv_badge.draw.connect(func() -> void:
		DrawUtil.round_rect(lv_badge, Rect2(0, 0, 96, 18), 8.0, Color("#0f2e1f"), Color("#ffe066"), 1.5)
		DrawUtil.text_mid(lv_badge, _levels_badge_txt, 48.0, 9.0, 9, Color("#ffe885"))
	)
	add_child(lv_badge)

	# ONLINE / BOTS pill badge on top-right corner of Battle Royale button
	var br_badge := Control.new()
	br_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_badge.position = Vector2(W - 114.0, 498.0)
	br_badge.size = Vector2(88.0, 18.0)
	br_badge.draw.connect(func() -> void:
		DrawUtil.round_rect(br_badge, Rect2(0, 0, 88, 18), 8.0, Color("#40100c"), Color("#ffe066"), 1.5)
		DrawUtil.text_mid(br_badge, "NEW • ONLINE", 44.0, 9.0, 8, Color("#ffe885"))
	)
	add_child(br_badge)

	# Bouncing golden notification badge on ARMORY when an upgrade is affordable!
	var arm_dot := Control.new()
	arm_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arm_dot.position = Vector2(_btn_armory.position.x + _btn_armory.size.x - 16.0, _btn_armory.position.y - 6.0)
	arm_dot.size = Vector2(20.0, 20.0)
	arm_dot.draw.connect(func() -> void:
		if not _armory_alert:
			return
		var bob: float = sin(_t * 6.5) * 2.0
		DrawUtil.oval(arm_dot, 10.0, 10.0 + bob, 9.0, 9.0, Color("#ff3b30"), 14)
		DrawUtil.oval_stroke(arm_dot, 10.0, 10.0 + bob, 9.0, 9.0, Color("#fff5b8"), 1.8, 14)
		DrawUtil.draw_chevron(arm_dot, 10.0, 9.8 + bob, 4.3, false, Color("#fffdf5"))
	)
	add_child(arm_dot)
	# Bouncing unopened-crate count badge on BOXES button!
	var crate_dot := Control.new()
	crate_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crate_dot.position = Vector2(_btn_crates.position.x + _btn_crates.size.x - 16.0, _btn_crates.position.y - 6.0)
	crate_dot.size = Vector2(22.0, 22.0)
	crate_dot.draw.connect(func() -> void:
		if _crates_count <= 0:
			return
		var bob: float = sin(_t * 6.5 + 1.0) * 2.0
		DrawUtil.oval(crate_dot, 11.0, 11.0 + bob, 9.5, 9.5, Color("#b44dff"), 14)
		DrawUtil.oval_stroke(crate_dot, 11.0, 11.0 + bob, 9.5, 9.5, Color("#fff5b8"), 1.8, 14)
		DrawUtil.text_mid(crate_dot, str(_crates_count), 11.0, 11.0 + bob, 9, Color("#fffdf5"))
	)
	add_child(crate_dot)

	set_meta("_lv_badge", lv_badge)
	set_meta("_arm_dot", arm_dot)
	set_meta("_crate_dot", crate_dot)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PROCESS and is_visible_in_tree():
		if has_meta("_lv_badge"):
			(get_meta("_lv_badge") as Control).queue_redraw()
		if has_meta("_arm_dot"):
			(get_meta("_arm_dot") as Control).queue_redraw()
		if has_meta("_crate_dot"):
			(get_meta("_crate_dot") as Control).queue_redraw()
