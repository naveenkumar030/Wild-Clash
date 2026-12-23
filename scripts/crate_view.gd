class_name CrateView
extends Control

signal back_pressed
signal data_changed

const W: float = 440.0
const H: float = 736.0

var campaign_data: CampaignData = null
var active_tab: String = "boxes" # "boxes" or "gear"

var _t: float = 0.0
var _sun_tex: GradientTexture2D = null
var _coins_lbl: Label = null
var _btn_back: GlossyButton = null
var _btn_tab_boxes: GlossyButton = null
var _btn_tab_gear: GlossyButton = null
var _box_btns: Dictionary = {}
var _btn_collect: GlossyButton = null

# Crate opening state machine: "" | "shake" | "reveal"
var _anim_state: String = ""
var _anim_t: float = 0.0
var _anim_crate: String = "normal"
var _rewards: Array[Dictionary] = []
var _fx: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _item_rects: Array[Rect2] = []
var _hover_item: int = -1

func _init() -> void:
	_rng.randomize()
	position = Vector2.ZERO
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sun_tex = DrawUtil.make_radial_tex(Color(1.0, 0.85, 0.35, 0.32), Color(0.05, 0.14, 0.09, 0.0), 128)
	# 3x4 Gear grid
	var cw: float = 128.0
	var ch: float = 104.0
	var gx: float = 10.0
	var gy: float = 10.0
	var x0: float = (W - (cw * 3.0 + gx * 2.0)) * 0.5
	var y0: float = 228.0
	for i in 12:
		var col_i: int = i % 3
		var row_i: int = i / 3
		_item_rects.append(Rect2(x0 + float(col_i) * (cw + gx), y0 + float(row_i) * (ch + gy), cw, ch))

func _ready() -> void:
	_btn_back = GlossyButton.new()
	_btn_back.setup("Back", "glass", "back", 11, 10.0, 3.0)
	_btn_back.icon_size = 6.0
	_btn_back.position = Vector2(12, 12)
	_btn_back.size = Vector2(76, 34)
	_btn_back.pressed.connect(func() -> void:
		if not _anim_state.is_empty():
			_finish_reveal()
		else:
			back_pressed.emit()
	)
	add_child(_btn_back)

	# Floating Coin Pill
	var coins_p := PanelContainer.new()
	coins_p.position = Vector2(W - 102, 13)
	coins_p.size = Vector2(90, 30)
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

	# Tab buttons
	_btn_tab_boxes = GlossyButton.new()
	_btn_tab_boxes.setup("CREDIT BOXES", "gold", "star", 12, 11.0, 3.5)
	_btn_tab_boxes.icon_size = 6.5
	_btn_tab_boxes.position = Vector2(22, 58)
	_btn_tab_boxes.size = Vector2(192, 36)
	_btn_tab_boxes.pressed.connect(func() -> void: _set_tab("boxes"))
	add_child(_btn_tab_boxes)

	_btn_tab_gear = GlossyButton.new()
	_btn_tab_gear.setup("ITEMS & GEAR", "glass", "shield", 12, 11.0, 3.5)
	_btn_tab_gear.icon_size = 6.5
	_btn_tab_gear.position = Vector2(226, 58)
	_btn_tab_gear.size = Vector2(192, 36)
	_btn_tab_gear.pressed.connect(func() -> void: _set_tab("gear"))
	add_child(_btn_tab_gear)

	# Action buttons for the 3 Credit Boxes
	var card_ys: Array[float] = [122.0, 316.0, 510.0]
	for i in CampaignData.CRATE_KEYS.size():
		var ck: String = CampaignData.CRATE_KEYS[i]
		var btn := GlossyButton.new()
		btn.setup("OPEN", "emerald", "play", 13, 12.0, 4.0)
		btn.position = Vector2(166, card_ys[i] + 114.0)
		btn.size = Vector2(230, 42)
		var crate_k: String = ck
		btn.pressed.connect(func() -> void: _on_crate_button(crate_k))
		_box_btns[ck] = btn
		add_child(btn)

	_btn_collect = GlossyButton.new()
	_btn_collect.setup("COLLECT", "gold", "check", 16, 14.0, 5.0)
	_btn_collect.position = Vector2(88, 636)
	_btn_collect.size = Vector2(W - 176, 52)
	_btn_collect.visible = false
	_btn_collect.pressed.connect(_finish_reveal)
	add_child(_btn_collect)

	refresh()

func _set_tab(t: String) -> void:
	if not _anim_state.is_empty():
		return
	active_tab = t
	Sfx.deploy(1 if t == "boxes" else 3)
	refresh()

func open_to_tab(t: String) -> void:
	active_tab = t
	_anim_state = ""
	_rewards.clear()
	_fx.clear()
	refresh()

func refresh() -> void:
	if campaign_data == null:
		return
	if _coins_lbl != null:
		_coins_lbl.text = str(campaign_data.coins)
	var opening: bool = not _anim_state.is_empty()
	if _btn_tab_boxes != null:
		_btn_tab_boxes.visible = not opening
		_btn_tab_boxes.set_style("gold" if active_tab == "boxes" else "glass")
	if _btn_tab_gear != null:
		_btn_tab_gear.visible = not opening
		_btn_tab_gear.set_style("gold" if active_tab == "gear" else "glass")
		_btn_tab_gear.set_label("GEAR (%d/12)" % campaign_data.owned_items.size())

	for ck in CampaignData.CRATE_KEYS:
		var btn: GlossyButton = _box_btns.get(ck)
		if btn == null:
			continue
		btn.visible = (active_tab == "boxes" and not opening)
		var owned: int = int(campaign_data.crates.get(ck, 0))
		var def: Dictionary = CampaignData.CRATE_DEFS[ck]
		var cost: int = int(def["cost"])
		if owned > 0:
			btn.disabled = false
			btn.set_style("gold" if ck == "legendary" else ("emerald" if ck == "normal" else "blue"), "play")
			btn.set_label("OPEN BOX  (%d)" % owned)
		elif campaign_data.coins >= cost:
			btn.disabled = false
			btn.set_style("gold" if ck == "legendary" else "glass", "coin")
			btn.set_label("BUY BOX  •  %d" % cost)
		else:
			btn.disabled = true
			btn.set_style("glass", "coin")
			btn.set_label("NEED %d COINS" % cost)

	if _btn_collect != null:
		_btn_collect.visible = (_anim_state == "reveal" and _anim_t > 0.35)
	queue_redraw()

func _on_crate_button(ck: String) -> void:
	if campaign_data == null or not _anim_state.is_empty():
		return
	var owned: int = int(campaign_data.crates.get(ck, 0))
	if owned <= 0:
		if not campaign_data.buy_crate(ck):
			return
		data_changed.emit()
	_rewards = campaign_data.open_crate(ck, true)
	if _rewards.is_empty():
		return
	_anim_crate = ck
	_anim_state = "shake"
	_anim_t = 0.0
	_fx.clear()
	Sfx.charge()
	refresh()
	data_changed.emit()

func _spawn_burst(col: Color) -> void:
	var c := Vector2(W * 0.5, 210.0)
	_fx.append({"kind": "ring", "x": c.x, "y": c.y, "r": 24.0, "max_r": 210.0, "life": 0.65, "max_life": 0.65, "c": col})
	_fx.append({"kind": "ring", "x": c.x, "y": c.y, "r": 14.0, "max_r": 140.0, "life": 0.45, "max_life": 0.45, "c": Color.WHITE})
	for i in 36:
		var a: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(80.0, 260.0)
		_fx.append({
			"kind": "spark", "x": c.x, "y": c.y,
			"vx": cos(a) * spd, "vy": sin(a) * spd - 65.0,
			"r": _rng.randf_range(2.6, 5.8),
			"life": _rng.randf_range(0.55, 1.05), "max_life": 1.05,
			"c": col if (i % 3 != 0) else Color("#fff8d6"),
		})

func _finish_reveal() -> void:
	_anim_state = ""
	_rewards.clear()
	_fx.clear()
	refresh()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt

	if _anim_state == "shake":
		_anim_t += dt
		if _anim_t >= 0.62:
			_anim_state = "reveal"
			_anim_t = 0.0
			var def: Dictionary = CampaignData.CRATE_DEFS[_anim_crate]
			_spawn_burst(def["color"])
			Sfx.crate_open(_anim_crate == "legendary")
			refresh()
	elif _anim_state == "reveal":
		var prev_t: float = _anim_t
		_anim_t += dt
		if prev_t <= 0.35 and _anim_t > 0.35 and _btn_collect != null:
			_btn_collect.visible = true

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
			fx["vy"] = float(fx["vy"]) + 280.0 * dt
		kept.append(fx)
	_fx = kept
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if campaign_data == null or active_tab != "gear" or not _anim_state.is_empty():
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_hover_item = -1
		for i in _item_rects.size():
			if _item_rects[i].has_point(mm.position):
				_hover_item = i
				break
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover_item >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			for i in _item_rects.size():
				if _item_rects[i].has_point(mb.position):
					var iid: String = str(CampaignData.ITEM_DEFS[i]["id"])
					if campaign_data.equip_item(iid):
						Sfx.absorb()
						data_changed.emit()
						refresh()
					else:
						Sfx.tone(170.0, 0.08, "sawtooth", 0.03, -40.0)
					accept_event()
					return
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			for i in _item_rects.size():
				if _item_rects[i].has_point(st.position):
					var iid: String = str(CampaignData.ITEM_DEFS[i]["id"])
					if campaign_data.equip_item(iid):
						Sfx.absorb()
						data_changed.emit()
						refresh()
					accept_event()
					return

func _draw() -> void:
	if campaign_data == null:
		return

	# Rich vault backdrop
	draw_rect(Rect2(0, 0, W, H), Color("#0d1e18"))
	draw_rect(Rect2(0, 0, W, 320.0), Color("#152e26"))
	if _sun_tex != null:
		var glow_col: Color = Color("#ffc531") if active_tab == "boxes" else Color("#5ef2ff")
		if not _anim_state.is_empty():
			glow_col = CampaignData.CRATE_DEFS[_anim_crate]["color"]
		draw_texture_rect(_sun_tex, Rect2(W * 0.5 - 210.0, 120.0, 420.0, 420.0), false, Color(glow_col.r, glow_col.g, glow_col.b, 0.65))

	# Header Title
	DrawUtil.text_mid(self, "CREDIT VAULT", W * 0.5, 30.0 + 1.5, 20, Color(0, 0, 0, 0.45))
	DrawUtil.text_mid(self, "CREDIT VAULT", W * 0.5, 30.0, 20, Color("#ffd54f"))

	if not _anim_state.is_empty():
		_draw_opening_stage()
		return

	if active_tab == "boxes":
		_draw_boxes_tab()
	else:
		_draw_gear_tab()

func _draw_boxes_tab() -> void:
	var card_ys: Array[float] = [122.0, 316.0, 510.0]
	var odds_txt: Array[String] = [
		"Normal+ (18% Epic, 3% Leg) • Coins/Armor",
		"Epic+ (22% Leg) • Armor Up • Coins",
		"100% Legendary + Epic+ • Armor Up",
	]
	for i in CampaignData.CRATE_KEYS.size():
		var ck: String = CampaignData.CRATE_KEYS[i]
		var def: Dictionary = CampaignData.CRATE_DEFS[ck]
		var col: Color = def["color"]
		var dark: Color = def["dark"]
		var trim: Color = def["trim"]
		var owned: int = int(campaign_data.crates.get(ck, 0))
		var r := Rect2(22.0, card_ys[i], W - 44.0, 174.0)

		# Extruded card
		DrawUtil.round_rect(self, Rect2(r.position.x, r.position.y + 5.0, r.size.x, r.size.y), 16.0, Color(0, 0, 0, 0.4))
		DrawUtil.round_rect(self, r, 16.0, col if owned > 0 else Color(col.r, col.g, col.b, 0.55))
		DrawUtil.round_rect(self, Rect2(r.position.x + 2.5, r.position.y + 2.5, r.size.x - 5.0, r.size.y - 5.0), 14.0, dark.darkened(0.32))
		DrawUtil.round_rect(self, Rect2(r.position.x + 2.5, r.position.y + 2.5, r.size.x - 5.0, 58.0), 14.0, Color(col.r, col.g, col.b, 0.14))

		# Animated 3D Chest on the left
		var bob: float = sin(_t * 3.2 + float(i) * 1.4) * (3.5 if owned > 0 else 1.2)
		_draw_chest(90.0, r.position.y + 92.0 + bob, 1.0, col, trim, dark, false)

		if owned > 0:
			DrawUtil.round_rect(self, Rect2(r.position.x + 12.0, r.position.y + 12.0, 48.0, 22.0), 8.0, Color("#ff3b30"), Color("#fff5b8"), 1.6)
			DrawUtil.text_mid(self, "x%d" % owned, r.position.x + 36.0, r.position.y + 23.0, 11, Color("#fffdf5"))

		# Right side text
		DrawUtil.text_mid(self, str(def["name"]), 166.0, r.position.y + 40.0, 18, trim, HORIZONTAL_ALIGNMENT_LEFT)
		var tag_txt: String = "COMMON" if ck == "normal" else ("EPIC" if ck == "epic" else "LEGENDARY")
		DrawUtil.round_rect(self, Rect2(166.0, r.position.y + 56.0, 76.0, 18.0), 6.0, col)
		DrawUtil.text_mid(self, tag_txt, 204.0, r.position.y + 65.0, 9, Color("#15110a") if ck == "legendary" else Color("#fffdf5"))
		DrawUtil.text_mid(self, odds_txt[i], 166.0, r.position.y + 92.0, 9, Color("#d9ebe0"), HORIZONTAL_ALIGNMENT_LEFT)

func _draw_gear_tab() -> void:
	# Top Equipped Summary Loadout (3 slots)
	var eq: Dictionary = campaign_data.get_equipped_bonuses()
	var slot_labels: Array[Array] = [["armor", "ARMOR"], ["weapon", "WEAPON"], ["charm", "CHARM"]]
	for si in 3:
		var sl: String = slot_labels[si][0]
		var sx: float = 22.0 + float(si) * 135.0
		var sr := Rect2(sx, 110.0, 126.0, 68.0)
		var iid: String = str(campaign_data.equipped.get(sl, ""))
		var item_d: Dictionary = campaign_data.get_item_def(iid) if not iid.is_empty() else {}
		var col: Color = CampaignData.RARITY_COLOR.get(str(item_d.get("rarity", "normal")), Color("#4e665a")) if not item_d.is_empty() else Color("#3b5246")
		DrawUtil.round_rect(self, sr, 12.0, Color(0.05, 0.14, 0.10, 0.92), col, 2.0)
		DrawUtil.text_mid(self, slot_labels[si][1], sr.position.x + sr.size.x * 0.5, sr.position.y + 13.0, 8, col)
		if not item_d.is_empty():
			_draw_item_icon(str(item_d["slot"]), sr.position.x + 24.0, sr.position.y + 42.0, 11.0, col)
			DrawUtil.text_mid(self, str(item_d["name"]), sr.position.x + 42.0, sr.position.y + 37.0, 10, Color("#fffdf5"), HORIZONTAL_ALIGNMENT_LEFT)
			DrawUtil.text_mid(self, "RANK %d" % campaign_data.get_item_rank(iid), sr.position.x + 42.0, sr.position.y + 52.0, 8, Color("#ffe885"), HORIZONTAL_ALIGNMENT_LEFT)
		else:
			DrawUtil.text_mid(self, "EMPTY", sr.position.x + sr.size.x * 0.5, sr.position.y + 42.0, 10, Color("#6d8779"))

	# Total bonus strip
	var sum_r := Rect2(22.0, 188.0, W - 44.0, 28.0)
	DrawUtil.round_rect(self, sum_r, 9.0, Color(0.03, 0.09, 0.06, 0.9), Color(1, 1, 1, 0.16), 1.0)
	var sum_txt: String = "BONUS:  +%d ARM  •  +%d%% HP  •  +%d%% PWR  •  +%d%% SPD" % [
		int(eq["armor"]), int(round(float(eq["hp_pct"]) * 100.0)),
		int(round(float(eq["pwr_pct"]) * 100.0)), int(round(float(eq["spd_pct"]) * 100.0)),
	]
	DrawUtil.text_mid(self, sum_txt, W * 0.5, 202.0, 10, Color("#ffe885"))

	# 12 Collectible Gear Item cards (3x4)
	for i in CampaignData.ITEM_DEFS.size():
		var d: Dictionary = CampaignData.ITEM_DEFS[i]
		var iid: String = str(d["id"])
		var rar: String = str(d["rarity"])
		var col: Color = CampaignData.RARITY_COLOR[rar]
		var bg: Color = CampaignData.RARITY_BG[rar]
		var rank: int = campaign_data.get_item_rank(iid)
		var owned: bool = (rank > 0)
		var is_eq: bool = (str(campaign_data.equipped.get(str(d["slot"]), "")) == iid)
		var r: Rect2 = _item_rects[i]
		var lift: float = -2.5 if (i == _hover_item and owned) else 0.0
		var cr := Rect2(r.position.x, r.position.y + lift, r.size.x, r.size.y)

		DrawUtil.round_rect(self, Rect2(cr.position.x, cr.position.y + 3.0, cr.size.x, cr.size.y), 12.0, Color(0, 0, 0, 0.36))
		DrawUtil.round_rect(self, cr, 12.0, Color("#fff5b8") if is_eq else (col if owned else Color(col.r, col.g, col.b, 0.32)))
		DrawUtil.round_rect(self, Rect2(cr.position.x + 2.0, cr.position.y + 2.0, cr.size.x - 4.0, cr.size.y - 4.0), 10.0, bg if owned else Color("#121f19"))

		# Icon
		_draw_item_icon(str(d["slot"]), cr.position.x + cr.size.x * 0.5, cr.position.y + 33.0, 14.0, col if owned else Color("#4a6155"))
		if not owned:
			DrawUtil.draw_padlock(self, cr.position.x + cr.size.x * 0.5 + 16.0, cr.position.y + 24.0, 6.5, Color("#8aa396"))

		# Rank / rarity pill top-left
		DrawUtil.round_rect(self, Rect2(cr.position.x + 6.0, cr.position.y + 6.0, 34.0, 15.0), 5.0, col if owned else Color(0, 0, 0, 0.5))
		DrawUtil.text_mid(self, ("R%d" % rank) if owned else rar.left(3).to_upper(), cr.position.x + 23.0, cr.position.y + 13.5, 8, Color("#15110a") if (owned and rar == "legendary") else Color("#fffdf5"))

		if is_eq:
			DrawUtil.oval(self, cr.position.x + cr.size.x - 13.0, cr.position.y + 13.0, 8.0, 8.0, Color("#31c962"), 12)
			draw_line(Vector2(cr.position.x + cr.size.x - 17.0, cr.position.y + 13.5), Vector2(cr.position.x + cr.size.x - 13.8, cr.position.y + 16.5), Color.WHITE, 1.8, true)
			draw_line(Vector2(cr.position.x + cr.size.x - 13.8, cr.position.y + 16.5), Vector2(cr.position.x + cr.size.x - 9.0, cr.position.y + 9.5), Color.WHITE, 1.8, true)

		DrawUtil.text_mid(self, str(d["name"]), cr.position.x + cr.size.x * 0.5, cr.position.y + 66.0, 10, Color("#fffdf5") if owned else Color("#7d9488"))
		DrawUtil.text_mid(self, str(d["desc"]), cr.position.x + cr.size.x * 0.5, cr.position.y + 84.0, 8, col if owned else Color("#5f756a"))

func _draw_opening_stage() -> void:
	var def: Dictionary = CampaignData.CRATE_DEFS[_anim_crate]
	var col: Color = def["color"]
	var trim: Color = def["trim"]
	var dark: Color = def["dark"]

	# Darkened dramatic scrim
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.06, 0.04, 0.78))

	# Rotating sunburst rays
	var ray_c := Vector2(W * 0.5, 220.0)
	var ray_rot: float = _t * (1.2 if _anim_state == "shake" else 0.35)
	for i in 12:
		var a: float = ray_rot + float(i) * (TAU / 12.0)
		var pts := PackedVector2Array([
			ray_c,
			ray_c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 280.0,
			ray_c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 280.0,
		])
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.14 if (i % 2 == 0) else 0.04))

	if _anim_state == "shake":
		var prog: float = clampf(_anim_t / 0.62, 0.0, 1.0)
		var jx: float = sin(_anim_t * 58.0) * (4.0 + prog * 9.0)
		var jy: float = cos(_anim_t * 47.0) * (2.5 + prog * 5.0)
		# Vertical charge beam
		var beam_w: float = 20.0 + prog * 90.0
		draw_rect(Rect2(W * 0.5 - beam_w * 0.5, 0.0, beam_w, 260.0), Color(col.r, col.g, col.b, 0.12 + prog * 0.32))
		_draw_chest(W * 0.5 + jx, 230.0 + jy, 1.55 + prog * 0.28, col, trim, dark, false)
		DrawUtil.text_mid(self, "OPENING " + str(def["name"]) + "...", W * 0.5, 360.0, 15, trim)
	else:
		# Opened chest at top + exploding burst FX
		_draw_chest(W * 0.5, 168.0, 1.25, col, trim, dark, true)
		for fx in _fx:
			var a: float = maxf(0.0, float(fx["life"]) / float(fx["max_life"]))
			var fc: Color = fx["c"]
			if fx["kind"] == "ring":
				draw_arc(Vector2(float(fx["x"]), float(fx["y"])), float(fx["r"]), 0.0, TAU, 32, Color(fc.r, fc.g, fc.b, a * 0.9), 4.0, true)
			else:
				DrawUtil.oval(self, float(fx["x"]), float(fx["y"]), float(fx["r"]) * a, float(fx["r"]) * a, Color(fc.r, fc.g, fc.b, a), 8)

		DrawUtil.text_mid(self, str(def["name"]) + " OPENED!", W * 0.5, 250.0, 18, trim)

		# Staggered Reward Cards (2 columns for up to 4 rewards!)
		var cnt: int = _rewards.size()
		var cw: float = 188.0
		var ch: float = 152.0
		var gap: float = 14.0
		for i in cnt:
			var rw: Dictionary = _rewards[i]
			var delay: float = 0.06 + float(i) * 0.11
			var p: float = clampf((_anim_t - delay) / 0.24, 0.0, 1.0)
			if p <= 0.01:
				continue
			var sc: float = 1.0 if p >= 1.0 else p * (1.45 - 0.45 * p)
			var col_i: int = i % 2
			var row_i: int = i / 2
			var total_row: int = 1 if (cnt == 1) else 2
			var rx0: float = (W - (cw * float(total_row) + gap * float(total_row - 1))) * 0.5
			var cx: float = rx0 + float(col_i) * (cw + gap) + cw * 0.5
			var cy: float = 282.0 + float(row_i) * (ch + 14.0) + ch * 0.5
			var rar: String = str(rw.get("rarity", "normal"))
			var rcol: Color = CampaignData.RARITY_COLOR[rar]
			var rbg: Color = CampaignData.RARITY_BG[rar]

			var card_xf := Transform2D(0.0, Vector2(cx, cy)).scaled_local(Vector2(sc, sc))
			draw_set_transform_matrix(card_xf)
			var rect := Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
			DrawUtil.round_rect(self, Rect2(rect.position.x, rect.position.y + 5.0, cw, ch), 15.0, Color(0, 0, 0, 0.45))
			DrawUtil.round_rect(self, rect, 15.0, rcol)
			DrawUtil.round_rect(self, Rect2(rect.position.x + 2.5, rect.position.y + 2.5, cw - 5.0, ch - 5.0), 13.0, rbg)

			# Badge pill top
			DrawUtil.round_rect(self, Rect2(-44.0, -ch * 0.5 + 10.0, 88.0, 18.0), 6.0, rcol)
			DrawUtil.text_mid(self, str(rw.get("badge", "")), 0.0, -ch * 0.5 + 19.0, 9, Color("#15110a") if rar == "legendary" else Color("#fffdf5"))

			var kind: String = str(rw.get("kind", "coins"))
			if kind == "item":
				_draw_item_icon(str(rw.get("slot", "weapon")), 0.0, -8.0, 22.0, rcol)
			elif kind == "armor":
				AnimalRenderer.draw_animal(self, str(rw.get("animal_k", "lion")), 0.0, -10.0, 24.0, 0, int(rw.get("tier", 0)) >= 4, 0, "", null, 0.0, 1.0, card_xf, {}, int(rw.get("tier", 1)))
				draw_set_transform_matrix(card_xf)
			else:
				DrawUtil.draw_coin_icon(self, 0.0, -10.0, 22.0)

			DrawUtil.text_mid(self, str(rw.get("name", "")), 0.0, 32.0, 13, Color("#fffdf5"))
			DrawUtil.text_mid(self, str(rw.get("desc", "")), 0.0, 50.0, 10, rcol)
			DrawUtil.text_mid(self, rar.to_upper(), 0.0, 65.0, 8, Color("#e8f2ec"))
			draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_chest(cx: float, cy: float, sc: float, col: Color, trim: Color, dark: Color, opened: bool) -> void:
	draw_set_transform(Vector2(cx, cy), 0.0, Vector2(sc, sc))
	DrawUtil.oval(self, 0.0, 28.0, 38.0, 10.0, Color(0, 0, 0, 0.42), 20)
	# Chest body
	DrawUtil.round_rect(self, Rect2(-32.0, -6.0, 64.0, 34.0), 7.0, col, trim, 2.2)
	DrawUtil.round_rect(self, Rect2(-26.0, 0.0, 52.0, 24.0), 5.0, dark)
	# Vertical straps
	draw_rect(Rect2(-18.0, -6.0, 7.0, 34.0), trim)
	draw_rect(Rect2(11.0, -6.0, 7.0, 34.0), trim)
	if opened:
		# Glowing light pouring out
		DrawUtil.oval(self, 0.0, -8.0, 26.0, 10.0, Color(1.0, 0.96, 0.72, 0.85), 16)
		# Lid tilted back
		DrawUtil.round_rect(self, Rect2(-34.0, -34.0, 68.0, 20.0), 8.0, col.lightened(0.18), trim, 2.2)
	else:
		# Closed dome lid
		DrawUtil.round_rect(self, Rect2(-35.0, -24.0, 70.0, 23.0), 9.0, col.lightened(0.16), trim, 2.2)
		draw_rect(Rect2(-18.0, -24.0, 7.0, 23.0), trim)
		draw_rect(Rect2(11.0, -24.0, 7.0, 23.0), trim)
		DrawUtil.round_rect(self, Rect2(-24.0, -20.0, 48.0, 6.0), 3.0, Color(1, 1, 1, 0.28))
		# Center gem clasp
		DrawUtil.round_rect(self, Rect2(-8.0, -10.0, 16.0, 16.0), 4.0, Color("#151e1a"), trim, 2.0)
		DrawUtil.oval(self, 0.0, -2.0, 4.2, 4.2, trim, 10)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_item_icon(slot_k: String, cx: float, cy: float, r: float, col: Color) -> void:
	match slot_k:
		"armor":
			DrawUtil.draw_shield_icon(self, cx, cy, r, col, Color("#fff8d6"))
		"weapon":
			draw_line(Vector2(cx - r * 0.72, cy + r * 0.72), Vector2(cx + r * 0.72, cy - r * 0.72), col, maxf(2.5, r * 0.26), true)
			DrawUtil.tri(self, Color("#fff8d6"), Vector2(cx + r * 0.25, cy - r * 0.8), Vector2(cx + r * 0.9, cy - r * 0.9), Vector2(cx + r * 0.8, cy - r * 0.25))
			draw_line(Vector2(cx - r * 0.55, cy + r * 0.05), Vector2(cx - r * 0.05, cy + r * 0.55), Color("#ffe066"), maxf(2.0, r * 0.22), true)
		_:
			DrawUtil.draw_star(self, cx, cy, r * 0.95, r * 0.42, col)
			DrawUtil.draw_star(self, cx, cy, r * 0.5, r * 0.22, Color("#fff8d6"))
