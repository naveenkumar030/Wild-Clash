class_name CustomizationView
extends Control

signal closed
signal appearance_changed

var profile: PlayerProfile = null
var campaign_data: CampaignData = null
var animal_id: String = "lion"
var _active_tab: String = "skins" # skins | trails | titles
var _t: float = 0.0

var _coins_lbl: Label = null
var _status_lbl: Label = null
var _preview: Control = null
var _list_v: VBoxContainer = null
var _tab_btns: Dictionary = {}
var _animal_btns: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = UITheme.BG_DEEP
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
		Sfx.ui_back()
		closed.emit()
	)
	hdr.add_child(b_back)

	var title := UITheme.make_header_label("SKINS & STYLE", 20, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_coins_lbl = Label.new()
	_coins_lbl.add_theme_font_size_override("font_size", 12)
	_coins_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	hdr.add_child(_coins_lbl)
	root_v.add_child(hdr)

	# Live preview card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.PURPLE, 14, 14, 10))
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(118, 108)
	_preview.draw.connect(_draw_preview)
	hh.add_child(_preview)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	_status_lbl = UITheme.make_body_label("Tap any skin, trail, or title to customize your fighter.", 11, UITheme.TEXT_MAIN)
	hv.add_child(_status_lbl)

	var a_grid := GridContainer.new()
	a_grid.columns = 4
	a_grid.add_theme_constant_override("h_separation", 4)
	a_grid.add_theme_constant_override("v_separation", 4)
	for ak in AnimalRegistry.ORDER:
		var def: AnimalAbilityDef = AnimalRegistry.get_def(ak)
		var ab := GlossyButton.new()
		ab.setup(def.display_name.left(4).to_upper(), "glass", "", 9, 6.0, 2.0)
		ab.custom_minimum_size = Vector2(0, 26)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ak_cap: String = ak
		ab.pressed.connect(func() -> void:
			animal_id = ak_cap
			Sfx.ui_click()
			refresh()
		)
		_animal_btns[ak] = ab
		a_grid.add_child(ab)
	hv.add_child(a_grid)
	hh.add_child(hv)
	root_v.add_child(hero)

	# Tabs: SKINS | TRAILS | TITLES
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for tk in [["skins", "SKINS"], ["trails", "TRAILS"], ["titles", "TITLES"]]:
		var tb := GlossyButton.new()
		tb.setup(tk[1], "glass", "", 11, 9.0, 3.0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		var t_id: String = tk[0]
		tb.pressed.connect(func() -> void:
			_active_tab = t_id
			Sfx.ui_click()
			refresh()
		)
		_tab_btns[t_id] = tb
		tabs.add_child(tb)
	root_v.add_child(tabs)

	_list_v = VBoxContainer.new()
	_list_v.add_theme_constant_override("separation", 8)
	root_v.add_child(_list_v)

	refresh()

func refresh() -> void:
	if _list_v == null or profile == null:
		return
	_coins_lbl.text = "%d COINS" % (campaign_data.coins if campaign_data != null else 0)
	for tk in _tab_btns.keys():
		(_tab_btns[tk] as GlossyButton).set_style("gold" if tk == _active_tab else "glass")
	for ak in _animal_btns.keys():
		(_animal_btns[ak] as GlossyButton).set_style("emerald" if ak == animal_id else "glass")

	for child in _list_v.get_children():
		child.queue_free()

	if _active_tab == "skins":
		_build_skins_list()
	elif _active_tab == "trails":
		_build_trails_list()
	else:
		_build_titles_list()

func _build_skins_list() -> void:
	var eq_skin: String = profile.get_skin_for(animal_id)
	for sid in SkinRegistry.SKIN_ORDER:
		var sd: Dictionary = SkinRegistry.get_skin(sid)
		var owned: bool = profile.unlocked_skins.has(sid)
		var is_eq: bool = (eq_skin == sid)
		var col: Color = sd["accent"]

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD if is_eq else col, 11, 12, 9))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.text = "%s  [%s]" % [str(sd["name"]).to_upper(), str(sd["rarity"]).to_upper()]
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", col)
		info.add_child(name_l)
		var req_parts: Array[String] = [str(sd["desc"])]
		if not owned:
			var rq: Array[String] = []
			if int(sd["req_level"]) > 1: rq.append("LV %d" % int(sd["req_level"]))
			if int(sd["req_wins"]) > 0: rq.append("%d WIN" % int(sd["req_wins"]))
			rq.append("%d COINS" % int(sd["cost"]))
			req_parts.append("Need: " + ", ".join(rq))
		var sub_l := UITheme.make_body_label(" • ".join(req_parts), 10, UITheme.TEXT_SUB)
		info.add_child(sub_l)
		row.add_child(info)

		if owned:
			var b_eq := GlossyButton.new()
			b_eq.setup("EQUIPPED" if is_eq else "EQUIP", "emerald" if is_eq else "blue", "", 10, 8.0, 2.5)
			b_eq.custom_minimum_size = Vector2(78, 32)
			var s_cap: String = sid
			b_eq.pressed.connect(func() -> void:
				profile.equip_skin(animal_id, s_cap, false)
				_status_lbl.text = "Equipped %s on %s." % [str(sd["name"]), animal_id.capitalize()]
				Sfx.ui_confirm()
				appearance_changed.emit()
				refresh()
			)
			row.add_child(b_eq)
			var b_all := GlossyButton.new()
			b_all.setup("ALL", "glass", "", 9, 6.0, 2.5)
			b_all.custom_minimum_size = Vector2(44, 32)
			b_all.pressed.connect(func() -> void:
				profile.equip_skin(animal_id, s_cap, true)
				_status_lbl.text = "Applied %s to all 8 animals!" % str(sd["name"])
				Sfx.ui_confirm()
				appearance_changed.emit()
				refresh()
			)
			row.add_child(b_all)
		else:
			var b_buy := GlossyButton.new()
			b_buy.setup("%dC" % int(sd["cost"]), "gold", "", 10, 8.0, 2.5)
			b_buy.custom_minimum_size = Vector2(68, 32)
			var s_cap2: String = sid
			b_buy.pressed.connect(func() -> void:
				var res: Dictionary = profile.buy_skin(s_cap2, campaign_data)
				_status_lbl.text = str(res["reason"])
				if bool(res["ok"]):
					profile.equip_skin(animal_id, s_cap2, false)
					Sfx.ui_confirm()
					appearance_changed.emit()
				else:
					Sfx.ui_back()
				refresh()
			)
			row.add_child(b_buy)
		_list_v.add_child(card)

func _build_trails_list() -> void:
	for tid in SkinRegistry.TRAIL_ORDER:
		var td: Dictionary = SkinRegistry.get_trail(tid)
		var owned: bool = profile.unlocked_trails.has(tid)
		var is_eq: bool = (profile.equipped_trail == tid)
		var tc: Color = td["color"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD if is_eq else Color(tc.r, tc.g, tc.b, 0.75), 11, 12, 9))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var sw := ColorRect.new()
		sw.color = tc
		sw.custom_minimum_size = Vector2(22, 22)
		row.add_child(sw)
		var lbl := Label.new()
		lbl.text = str(td["name"]).to_upper()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
		row.add_child(lbl)
		var btn := GlossyButton.new()
		btn.setup("EQUIPPED" if is_eq else ("EQUIP" if owned else "BUY %dC" % int(td["cost"])), "emerald" if is_eq else ("blue" if owned else "gold"), "", 10, 8.0, 2.5)
		btn.custom_minimum_size = Vector2(88, 32)
		var t_cap: String = tid
		btn.pressed.connect(func() -> void:
			var res: Dictionary = profile.buy_or_equip_trail(t_cap, campaign_data)
			_status_lbl.text = str(res["reason"])
			if bool(res["ok"]):
				Sfx.ui_confirm()
				appearance_changed.emit()
			else:
				Sfx.ui_back()
			refresh()
		)
		row.add_child(btn)
		_list_v.add_child(card)

func _build_titles_list() -> void:
	for tid in SkinRegistry.TITLE_ORDER:
		var td: Dictionary = SkinRegistry.get_title(tid)
		var unlocked: bool = profile.is_title_unlocked(tid)
		var is_eq: bool = (profile.equipped_title == tid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD if is_eq else (UITheme.CYAN if unlocked else UITheme.TEXT_DIM), 11, 12, 9))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nl := Label.new()
		nl.text = str(td["label"])
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if is_eq else (UITheme.TEXT_MAIN if unlocked else UITheme.TEXT_DIM))
		info.add_child(nl)
		info.add_child(UITheme.make_body_label(str(td["req_desc"]), 10, UITheme.TEXT_SUB))
		row.add_child(info)
		var btn := GlossyButton.new()
		btn.setup("ACTIVE" if is_eq else ("EQUIP" if unlocked else "LOCKED"), "emerald" if is_eq else ("blue" if unlocked else "glass"), "", 10, 8.0, 2.5)
		btn.custom_minimum_size = Vector2(82, 32)
		var t_cap: String = tid
		btn.pressed.connect(func() -> void:
			if profile.equip_title(t_cap):
				_status_lbl.text = "Equipped title: " + str(td["label"])
				Sfx.ui_confirm()
				appearance_changed.emit()
				refresh()
			else:
				_status_lbl.text = "Locked: " + str(td["req_desc"])
				Sfx.ui_back()
		)
		row.add_child(btn)
		_list_v.add_child(card)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += minf(0.05, delta)
	if _preview != null:
		_preview.queue_redraw()

func _draw_preview() -> void:
	if profile == null:
		return
	var c: Vector2 = _preview.size * 0.5
	var skin_id: String = profile.get_skin_for(animal_id)
	var trail_c: Color = SkinRegistry.get_trail(profile.equipped_trail)["color"]
	# Animated trail preview dots behind hero
	for ti in 4:
		var phase: float = fposmod(_t * 1.4 + float(ti) * 0.25, 1.0)
		var tx: float = c.x - phase * 42.0
		var ty: float = c.y + 18.0 + sin(_t * 3.0 + float(ti)) * 4.0
		DrawUtil.oval(_preview, tx, ty, (1.0 - phase) * 7.0, (1.0 - phase) * 7.0, Color(trail_c.r, trail_c.g, trail_c.b, (1.0 - phase) * 0.8), 8)
	var tier: int = campaign_data.get_tier(animal_id) if campaign_data != null else 0
	DrawUtil.oval(_preview, c.x, c.y + 28.0, 32.0, 10.0, Color(0, 0, 0, 0.36), 16)
	var anim := {"walk_phase": _t * 3.2, "vel_norm": 0.65, "breath": sin(_t * 3.0) * 0.04}
	AnimalRenderer.draw_animal(_preview, animal_id, c.x, c.y - 2.0, 34.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, anim, tier, skin_id)
