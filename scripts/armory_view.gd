class_name ArmoryView
extends Control

signal back_pressed
signal crates_pressed
signal data_changed

const W: float = 440.0
const H: float = 736.0
const TOP_H: float = 52.0

var campaign_data: CampaignData = null
var selected_k: String = "lion"

var _t: float = 0.0
var _hero_z: float = 0.0
var _hero_vz: float = 0.0
var _hero_sx: float = 1.0
var _hero_sy: float = 1.0
var _blink_t: float = 2.4
var _blink_dur: float = 0.0
var _fx: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _card_rects: Array[Rect2] = []
var _hover_card: int = -1
var _rng := RandomNumberGenerator.new()

var _btn_back: GlossyButton = null
var _btn_crates: GlossyButton = null
var _btn_upgrade: GlossyButton = null
var _coins_lbl: Label = null
var _sun_tex: GradientTexture2D = null

func _init() -> void:
	_rng.randomize()
	position = Vector2.ZERO
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sun_tex = DrawUtil.make_radial_tex(Color(1.0, 0.85, 0.35, 0.28), Color(0.05, 0.14, 0.09, 0.0), 128)
	for _i in 22:
		_sparks.append({
			"x": _rng.randf_range(20.0, W - 20.0),
			"y": _rng.randf_range(40.0, H - 20.0),
			"r": _rng.randf_range(1.2, 2.8),
			"vy": _rng.randf_range(-22.0, -8.0),
			"phase": _rng.randf_range(0.0, TAU),
		})
	# Compute crisp 4x2 deck grid
	var cw: float = 96.0
	var ch: float = 116.0
	var gap_x: float = 10.0
	var gap_y: float = 10.0
	var grid_w: float = cw * 4.0 + gap_x * 3.0
	var x0: float = (W - grid_w) * 0.5
	var y0: float = 476.0
	for i in 8:
		var col_i: int = i % 4
		var row_i: int = i / 4
		_card_rects.append(Rect2(x0 + float(col_i) * (cw + gap_x), y0 + float(row_i) * (ch + gap_y), cw, ch))

func _ready() -> void:
	_btn_back = GlossyButton.new()
	_btn_back.setup("Back", "glass", "back", 11, 10.0, 3.0)
	_btn_back.icon_size = 6.0
	_btn_back.position = Vector2(12, 12)
	_btn_back.size = Vector2(78, 34)
	_btn_back.pressed.connect(func() -> void: back_pressed.emit())
	add_child(_btn_back)

	# Floating Coin Pill
	var coins_p := PanelContainer.new()
	coins_p.position = Vector2(W - 96, 13)
	coins_p.size = Vector2(84, 30)
	var csb := DrawUtil.make_stylebox(Color(0.16, 0.11, 0.02, 0.94), Color("#ffc531"), 10, 1, 8, 3)
	csb.border_width_bottom = 3
	coins_p.add_theme_stylebox_override("panel", csb)
	var cr := HBoxContainer.new()
	cr.alignment = BoxContainer.ALIGNMENT_CENTER
	cr.add_theme_constant_override("separation", 5)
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

	_btn_upgrade = GlossyButton.new()
	_btn_upgrade.setup("UPGRADE", "gold", "coin", 15, 13.0, 4.5)
	_btn_upgrade.position = Vector2(44, 412)
	_btn_upgrade.size = Vector2(W - 88, 46)
	_btn_upgrade.pressed.connect(_on_upgrade_pressed)
	add_child(_btn_upgrade)

	_btn_crates = GlossyButton.new()
	_btn_crates.setup("BOXES", "blue", "star", 10, 9.0, 3.0)
	_btn_crates.icon_size = 5.5
	_btn_crates.position = Vector2(W - 94, 52)
	_btn_crates.size = Vector2(82, 28)
	_btn_crates.pressed.connect(func() -> void: crates_pressed.emit())
	add_child(_btn_crates)
	refresh()

func refresh() -> void:
	if campaign_data == null:
		return
	if _coins_lbl != null:
		_coins_lbl.text = str(campaign_data.coins)
	if _btn_crates != null:
		var cc: int = campaign_data.total_crates()
		_btn_crates.set_style("gold" if cc > 0 else "blue", "star")
		_btn_crates.set_label(("BOX (%d)" % cc) if cc > 0 else "GEAR")
	if _btn_upgrade != null:
		var cost: int = campaign_data.get_upgrade_cost(selected_k)
		var tier: int = campaign_data.get_tier(selected_k)
		if cost < 0:
			_btn_upgrade.disabled = true
			_btn_upgrade.set_style("gold_dim", "check")
			_btn_upgrade.set_label("MAXED  (CELESTIAL CROWN)")
		elif campaign_data.coins >= cost:
			var nx_name: String = str(campaign_data.get_tier_info(tier + 1)["name"]).to_upper()
			_btn_upgrade.disabled = false
			_btn_upgrade.set_style("gold", "coin")
			_btn_upgrade.set_label("UPGRADE -> %s  (%d)" % [nx_name, cost])
		else:
			var nx_name2: String = str(campaign_data.get_tier_info(tier + 1)["name"]).to_upper()
			_btn_upgrade.disabled = true
			_btn_upgrade.set_style("glass", "coin")
			_btn_upgrade.set_label("NEED %d COINS  (%s)" % [cost, nx_name2])
	queue_redraw()

func _trigger_hero_pop(col: Color, big: bool = false) -> void:
	_hero_vz = 260.0 if big else 145.0
	_hero_sx = 0.80 if big else 0.88
	_hero_sy = 1.24 if big else 1.15
	var c := Vector2(W * 0.5, 162.0)
	_fx.append({"kind": "ring", "x": c.x, "y": c.y, "r": 22.0, "max_r": 120.0 if big else 76.0, "life": 0.52, "max_life": 0.52, "c": col})
	var cnt: int = 24 if big else 8
	for i in cnt:
		var a: float = (float(i) / float(cnt)) * TAU + _rng.randf_range(-0.15, 0.15)
		var spd: float = _rng.randf_range(65.0, 175.0 if big else 95.0)
		_fx.append({
			"kind": "spark", "x": c.x, "y": c.y,
			"vx": cos(a) * spd, "vy": sin(a) * spd - 35.0,
			"r": _rng.randf_range(2.2, 5.0 if big else 3.4),
			"life": _rng.randf_range(0.38, 0.72), "max_life": 0.72,
			"c": col if (i % 2 == 0) else Color("#fff8d6"),
		})

func _on_upgrade_pressed() -> void:
	if campaign_data == null:
		return
	if campaign_data.upgrade_animal(selected_k):
		var ti: Dictionary = campaign_data.get_tier_info(campaign_data.get_tier(selected_k))
		Sfx.coin()
		Sfx.evo(2)
		_trigger_hero_pop(ti["color"], true)
		refresh()
		data_changed.emit()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt

	# Hero hop + squash/stretch
	if _hero_z > 0.0 or _hero_vz > 0.0:
		_hero_vz -= 780.0 * dt
		_hero_z += _hero_vz * dt
		if _hero_z <= 0.0:
			_hero_z = 0.0
			_hero_vz = 0.0
			_hero_sx = 1.20
			_hero_sy = 0.82
	_hero_sx = lerpf(_hero_sx, 1.0, minf(1.0, dt * 11.0))
	_hero_sy = lerpf(_hero_sy, 1.0, minf(1.0, dt * 11.0))

	if _blink_dur > 0.0:
		_blink_dur = maxf(0.0, _blink_dur - dt)
	else:
		_blink_t -= dt
		if _blink_t <= 0.0:
			_blink_dur = 0.12
			_blink_t = _rng.randf_range(2.0, 4.4)

	for sp in _sparks:
		var ny: float = float(sp["y"]) + float(sp["vy"]) * dt
		if ny < 20.0:
			ny = H - 10.0
			sp["x"] = _rng.randf_range(20.0, W - 20.0)
		sp["y"] = ny

	var kept: Array[Dictionary] = []
	for fx in _fx:
		fx["life"] = float(fx["life"]) - dt
		if float(fx["life"]) <= 0.0:
			continue
		if fx["kind"] == "ring":
			var p: float = 1.0 - float(fx["life"]) / float(fx["max_life"])
			fx["r"] = lerpf(20.0, float(fx["max_r"]), 1.0 - pow(1.0 - p, 3.0))
		else:
			fx["x"] = float(fx["x"]) + float(fx["vx"]) * dt
			fx["y"] = float(fx["y"]) + float(fx["vy"]) * dt
			fx["vy"] = float(fx["vy"]) + 240.0 * dt
		kept.append(fx)
	_fx = kept
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if campaign_data == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var prev_h: int = _hover_card
		_hover_card = -1
		for i in _card_rects.size():
			if _card_rects[i].has_point(mm.position):
				_hover_card = i
				break
		if prev_h != _hover_card:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover_card >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			for i in _card_rects.size():
				if _card_rects[i].has_point(mb.position):
					var nk: String = GameData.ANIMAL_KEYS[i]
					selected_k = nk
					Sfx.animal_call(nk, i % 5)
					_trigger_hero_pop(campaign_data.get_animal_stats(nk)["color"], false)
					refresh()
					accept_event()
					return
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			for i in _card_rects.size():
				if _card_rects[i].has_point(st.position):
					var nk: String = GameData.ANIMAL_KEYS[i]
					selected_k = nk
					Sfx.animal_call(nk, i % 5)
					_trigger_hero_pop(campaign_data.get_animal_stats(nk)["color"], false)
					refresh()
					accept_event()
					return

func _draw() -> void:
	if campaign_data == null:
		return

	var tier: int = campaign_data.get_tier(selected_k)
	var info: Dictionary = campaign_data.get_tier_info(tier)
	var accent: Color = info["color"]
	var base: Dictionary = GameData.ANIMALS[selected_k]

	# 1. Rich layered forge backdrop (warm deep emerald -> midnight gold vignette)
	draw_rect(Rect2(0, 0, W, H), Color("#0d2219"))
	draw_rect(Rect2(0, 0, W, 285.0), Color("#153528"))
	draw_rect(Rect2(0, 285.0, W, 180.0), Color("#10291e"))
	# Subtle chevron floor pattern behind cards
	for row_y in range(470, int(H), 44):
		draw_line(Vector2(0, float(row_y)), Vector2(W, float(row_y)), Color(1, 1, 1, 0.025), 1.0)

	# Title
	DrawUtil.text_mid(self, "ARMORY", W * 0.5, 30.0 + 1.5, 22, Color(0, 0, 0, 0.45))
	DrawUtil.text_mid(self, "ARMORY", W * 0.5, 30.0, 22, Color("#ffd54f"))

	# 2. Glowing Hero Spotlight + Rotating Sunburst Rays!
	var stage_c := Vector2(W * 0.5, 162.0)
	if _sun_tex != null:
		draw_texture_rect(_sun_tex, Rect2(stage_c.x - 165.0, stage_c.y - 165.0, 330.0, 330.0), false, Color(accent.r, accent.g, accent.b, 0.72))
	var ray_rot: float = _t * 0.25
	for i in 12:
		var a: float = ray_rot + float(i) * (TAU / 12.0)
		var pts := PackedVector2Array([
			stage_c,
			stage_c + Vector2(cos(a - 0.11), sin(a - 0.11)) * 160.0,
			stage_c + Vector2(cos(a + 0.11), sin(a + 0.11)) * 160.0,
		])
		draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.055 if (i % 2 == 0) else 0.02))

	# Floating ambient sparks
	for sp in _sparks:
		var sa: float = 0.22 + 0.45 * maxf(0.0, sin(_t * 2.5 + float(sp["phase"])))
		DrawUtil.oval(self, float(sp["x"]), float(sp["y"]), float(sp["r"]), float(sp["r"]), Color(accent.r, accent.g, accent.b, sa), 8)

	# 3. Chunky 3D Stone-and-Gold Hero Pedestal
	DrawUtil.oval(self, stage_c.x, 228.0, 82.0, 24.0, Color(0, 0, 0, 0.42), 28)
	DrawUtil.oval(self, stage_c.x, 221.0, 74.0, 21.0, accent.darkened(0.55), 28)
	DrawUtil.oval(self, stage_c.x, 212.0, 74.0, 21.0, accent, 28)
	DrawUtil.oval(self, stage_c.x, 211.0, 64.0, 16.5, Color("#183b2c"), 28)
	DrawUtil.oval(self, stage_c.x, 211.0, 52.0, 12.5, Color(accent.r, accent.g, accent.b, 0.20), 24)

	# Ground contact shadow shrinking with hop height
	var sh_s: float = clampf(1.0 - _hero_z / 120.0, 0.45, 1.0)
	DrawUtil.oval(self, stage_c.x, 208.0, 38.0 * sh_s, 11.0 * sh_s, Color(0, 0, 0, 0.36 * sh_s), 20)

	# BIG Live Armored Hero Animal!
	var hero_anim: Dictionary = {
		"sx": _hero_sx, "sy": _hero_sy,
		"walk_phase": _t * 2.2,
		"vel_norm": 0.4,
		"tail_sway": sin(_t * 2.8) * 6.0,
		"breath": sin(_t * 2.9) * 0.04,
		"blink": _blink_dur > 0.0,
		"rot": sin(_t * 1.9) * 0.03,
	}
	AnimalRenderer.draw_animal(self, selected_k, stage_c.x, stage_c.y - _hero_z, 46.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, hero_anim, tier)

	# Click/Upgrade burst FX
	for fx in _fx:
		var a: float = maxf(0.0, float(fx["life"]) / float(fx["max_life"]))
		var fc: Color = fx["c"]
		if fx["kind"] == "ring":
			draw_arc(Vector2(float(fx["x"]), float(fx["y"])), float(fx["r"]), 0.0, TAU, 32, Color(fc.r, fc.g, fc.b, a * 0.9), 3.4, true)
		else:
			DrawUtil.oval(self, float(fx["x"]), float(fx["y"]), float(fx["r"]) * a, float(fx["r"]) * a, Color(fc.r, fc.g, fc.b, a), 8)

	# Hero Name & Tier Ribbon Pill
	var pill_w: float = 236.0
	DrawUtil.round_rect(self, Rect2(W * 0.5 - pill_w * 0.5, 240.0, pill_w, 34.0), 12.0, Color(0.04, 0.11, 0.08, 0.94), accent, 2.0)
	DrawUtil.draw_shield_icon(self, W * 0.5 - pill_w * 0.5 + 22.0, 257.0, 9.5, Color("#102419"), accent)
	DrawUtil.text_mid(self, "%s  •  LV %d" % [str(base["name"]).to_upper(), tier + 1], W * 0.5 - 6.0, 251.0, 13, Color("#fffdf5"))
	DrawUtil.text_mid(self, str(info["name"]).to_upper(), W * 0.5 - 6.0, 265.0, 9, accent)

	# 4. Crisp Visual Stat Bars (including equipped Gear bonuses + golden next-tier preview!)
	var max_t: int = CampaignData.ARMOR_TIERS.size() - 1
	var eq: Dictionary = campaign_data.get_equipped_bonuses()
	var a_stats: Dictionary = campaign_data.get_animal_stats(selected_k)
	var cur_hp: float = float(a_stats["max_hp"])
	var cur_pwr: float = float(a_stats["power"])
	var cur_arm: float = float(a_stats["armor"])
	var cur_spd: float = round(float(base["s"]) * (1.0 + float(eq["spd_pct"])))

	var nx_info: Dictionary = campaign_data.get_tier_info(mini(tier + 1, max_t))
	var has_next: bool = tier < max_t
	var nx_hp: float = round(float(base["hp"]) * float(nx_info["hp_mult"]) * (1.0 + float(eq["hp_pct"]))) if has_next else cur_hp
	var nx_pwr: float = round(float(base["p"]) * float(nx_info["pwr_mult"]) * (1.0 + float(eq["pwr_pct"])) * 10.0) / 10.0 if has_next else cur_pwr
	var nx_arm: float = float(int(nx_info["armor"]) + int(eq["armor"])) if has_next else cur_arm

	var hp_cap: float = maxf(60.0, nx_hp * 1.05)
	var pwr_cap: float = maxf(20.0, nx_pwr * 1.05)
	var arm_cap: float = maxf(10.0, nx_arm + 1.0)
	var spd_cap: float = maxf(140.0, cur_spd * 1.05)

	var panel_r := Rect2(22.0, 286.0, W - 44.0, 114.0)
	DrawUtil.round_rect(self, panel_r, 14.0, Color(0.04, 0.11, 0.08, 0.88), Color(1, 1, 1, 0.14), 1.5)

	var bars: Array[Array] = [
		["HP",    cur_hp,  nx_hp,  hp_cap,  Color("#49e368"), "%d" % int(round(cur_hp)), ("-> %d" % int(round(nx_hp))) if has_next else "MAX"],
		["PWR",   cur_pwr, nx_pwr, pwr_cap, Color("#ff8f38"), "%.1f" % cur_pwr, ("-> %.1f" % nx_pwr) if has_next else "MAX"],
		["ARMOR", cur_arm, nx_arm, arm_cap, Color("#4ad8ff"), "%d" % int(cur_arm), ("-> %d" % int(nx_arm)) if has_next else "MAX"],
		["SPEED", cur_spd, cur_spd, spd_cap, Color("#c89bff"), "%d" % int(cur_spd), ""],
	]
	for bi in bars.size():
		var b: Array = bars[bi]
		var by: float = 304.0 + float(bi) * 24.0
		DrawUtil.text_mid(self, b[0], 38.0, by, 10, Color("#bfe0cb"), HORIZONTAL_ALIGNMENT_LEFT)
		var bar_x: float = 92.0
		var bar_w: float = 216.0
		var bar_h: float = 11.0
		DrawUtil.round_rect(self, Rect2(bar_x, by - bar_h * 0.5, bar_w, bar_h), 5.5, Color(0, 0, 0, 0.5))
		# Preview next-tier golden segment
		var nx_r: float = clampf(float(b[2]) / float(b[3]), 0.0, 1.0)
		if has_next and float(b[2]) > float(b[1]):
			DrawUtil.round_rect(self, Rect2(bar_x, by - bar_h * 0.5, maxf(8.0, bar_w * nx_r), bar_h), 5.5, Color(1.0, 0.82, 0.25, 0.45))
		var cur_r: float = clampf(float(b[1]) / float(b[3]), 0.0, 1.0)
		if cur_r > 0.01:
			DrawUtil.round_rect(self, Rect2(bar_x, by - bar_h * 0.5, maxf(8.0, bar_w * cur_r), bar_h), 5.5, b[4])
			DrawUtil.round_rect(self, Rect2(bar_x + 2.0, by - bar_h * 0.5 + 1.5, maxf(4.0, bar_w * cur_r - 4.0), 3.0), 1.5, Color(1, 1, 1, 0.35))
		var val_txt: String = str(b[5]) + ((" " + str(b[6])) if not str(b[6]).is_empty() else "")
		DrawUtil.text_mid(self, val_txt, bar_x + bar_w + 10.0, by, 10, Color("#ffe885") if (has_next and float(b[2]) > float(b[1])) else Color("#e2f2e8"), HORIZONTAL_ALIGNMENT_LEFT)

	# 5. Vibrant 4x2 Tier-Colored Animal Card Deck!
	for i in GameData.ANIMAL_KEYS.size():
		var k: String = GameData.ANIMAL_KEYS[i]
		var r: Rect2 = _card_rects[i]
		var ct: int = campaign_data.get_tier(k)
		var cinfo: Dictionary = campaign_data.get_tier_info(ct)
		var cc: Color = cinfo["color"]
		var cost: int = campaign_data.get_upgrade_cost(k)
		var is_sel: bool = (k == selected_k)
		var is_hov: bool = (i == _hover_card)
		var can_up: bool = (cost >= 0 and campaign_data.coins >= cost)

		var lift: float = -3.0 if (is_sel or is_hov) else 0.0
		var cr := Rect2(r.position.x, r.position.y + lift, r.size.x, r.size.y)

		# Extruded card lip + vibrant tier gradient body
		DrawUtil.round_rect(self, Rect2(cr.position.x, cr.position.y + 4.0, cr.size.x, cr.size.y - 2.0), 13.0, Color(0, 0, 0, 0.42))
		var rim: Color = Color("#fff5b8") if is_sel else (Color("#ffd54f") if (can_up and sin(_t * 6.0) > 0.0) else cc)
		DrawUtil.round_rect(self, cr, 13.0, rim)
		DrawUtil.round_rect(self, Rect2(cr.position.x + 2.2, cr.position.y + 2.2, cr.size.x - 4.4, cr.size.y - 4.4), 11.0, cc.darkened(0.68))
		DrawUtil.round_rect(self, Rect2(cr.position.x + 2.2, cr.position.y + 2.2, cr.size.x - 4.4, 52.0), 11.0, cc.darkened(0.45))

		# Live mini armored animal
		var mini_anim: Dictionary = {"breath": sin(_t * 3.0 + float(i) * 0.9) * 0.03}
		AnimalRenderer.draw_animal(self, k, cr.position.x + cr.size.x * 0.5, cr.position.y + 42.0, 23.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, mini_anim, ct)

		# Level badge top-left
		DrawUtil.round_rect(self, Rect2(cr.position.x + 6.0, cr.position.y + 6.0, 32.0, 16.0), 6.0, Color(0.03, 0.08, 0.06, 0.85), cc, 1.0)
		DrawUtil.text_mid(self, "L%d" % (ct + 1), cr.position.x + 22.0, cr.position.y + 14.0, 9, cc)

		# Affordable upgrade golden arrow badge top-right
		if can_up:
			var bob: float = sin(_t * 6.0 + float(i)) * 1.5
			DrawUtil.oval(self, cr.position.x + cr.size.x - 14.0, cr.position.y + 14.0 + bob, 9.0, 9.0, Color("#ffc531"), 12)
			DrawUtil.draw_chevron(self, cr.position.x + cr.size.x - 14.0, cr.position.y + 14.0 + bob, 4.5, false, Color("#2e1c00"))

		# Animal name
		DrawUtil.text_mid(self, str(GameData.ANIMALS[k]["name"]), cr.position.x + cr.size.x * 0.5, cr.position.y + 78.0, 11, Color("#fffdf5"))

		# Bottom price / MAX pill
		var pr := Rect2(cr.position.x + 9.0, cr.position.y + 89.0, cr.size.x - 18.0, 20.0)
		if cost < 0:
			DrawUtil.round_rect(self, pr, 7.0, Color("#c98a0e"), Color("#fff3a8"), 1.0)
			DrawUtil.text_mid(self, "MAX", pr.position.x + pr.size.x * 0.5, pr.position.y + 10.0, 9, Color("#2e1c00"))
		else:
			DrawUtil.round_rect(self, pr, 7.0, Color("#ffc531") if can_up else Color(0, 0, 0, 0.45))
			DrawUtil.draw_coin_icon(self, pr.position.x + 14.0, pr.position.y + 10.0, 5.2)
			DrawUtil.text_mid(self, str(cost), pr.position.x + pr.size.x * 0.5 + 6.0, pr.position.y + 10.0, 10, Color("#2e1c00") if can_up else Color("#c9ded1"))
