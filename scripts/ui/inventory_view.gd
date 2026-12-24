class_name InventoryView
extends Control

signal closed
signal open_vault_pressed
signal loadout_changed

var campaign_data: CampaignData = null
var br_stats_snapshot: Dictionary = {} # optional live in-match BR stats

var _grid: Control = null
var _summary_lbl: Label = null
var _br_strip: PanelContainer = null
var _br_lbl: Label = null
var _btn_vault: GlossyButton = null
var _slot_btns: Array[Label] = []
var _item_rects: Array[Rect2] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.08, 0.06, 0.94)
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

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var b_close := GlossyButton.new()
	b_close.setup("BACK", "glass", "back", 11, 9.0, 3.0)
	b_close.custom_minimum_size = Vector2(76, 34)
	b_close.icon_size = 5.5
	b_close.pressed.connect(func() -> void:
		Sfx.ui_back()
		closed.emit()
	)
	hdr.add_child(b_close)

	var t := UITheme.make_header_label("INVENTORY & LOADOUT", 20, UITheme.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)

	_btn_vault = GlossyButton.new()
	_btn_vault.setup("BOXES", "gold", "star", 10, 8.0, 3.0)
	_btn_vault.custom_minimum_size = Vector2(78, 34)
	_btn_vault.icon_size = 5.5
	_btn_vault.pressed.connect(func() -> void:
		Sfx.ui_click()
		open_vault_pressed.emit()
	)
	hdr.add_child(_btn_vault)
	v.add_child(hdr)

	# Live in-match BR backpack strip (shown only during active Battle Royale)
	_br_strip = PanelContainer.new()
	_br_strip.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.CYAN, 11, 12, 8))
	_br_lbl = UITheme.make_body_label("", 11, UITheme.CYAN)
	_br_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_br_strip.add_child(_br_lbl)
	_br_strip.visible = false
	v.add_child(_br_strip)

	# Equipped 3-Slot Summary Row
	var slot_row := HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 8)
	for sname in ["ARMOR", "WEAPON", "CHARM"]:
		var sc := PanelContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD, 11, 10, 8))
		var lbl := Label.new()
		lbl.text = "%s\nEMPTY" % sname
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
		sc.add_child(lbl)
		_slot_btns.append(lbl)
		slot_row.add_child(sc)
	v.add_child(slot_row)

	# Total effective bonuses (including Rank 2-5 scaling!)
	var sum_card := PanelContainer.new()
	sum_card.add_theme_stylebox_override("panel", UITheme.pill_box(UITheme.BG_INNER, Color(1, 1, 1, 0.16), 9))
	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lbl.add_theme_font_size_override("font_size", 11)
	_summary_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	sum_card.add_child(_summary_lbl)
	v.add_child(sum_card)

	# Collectible 12-item grid (responsive 3 columns, tap to equip/unequip)
	_grid = Control.new()
	_grid.custom_minimum_size = Vector2(396, 444)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_on_grid_input)
	v.add_child(_grid)

	refresh()

func set_br_context(active_in_br: bool, stats: Dictionary = {}) -> void:
	br_stats_snapshot = stats
	if _br_strip != null:
		_br_strip.visible = active_in_br
	if _btn_vault != null:
		_btn_vault.visible = not active_in_br
	if active_in_br and _br_lbl != null:
		_br_lbl.text = "MATCH KIT:  %s  •  HP %d/%d  •  STAM %d/%d  •  SHIELD %d  •  EVO S%d  •  KOs %d" % [
			str(stats.get("animal", "LION")).to_upper(),
			int(stats.get("hp", 0)), int(stats.get("max_hp", 100)),
			int(stats.get("stamina", 0)), int(stats.get("max_stamina", 100)),
			int(stats.get("shield", 0)), int(stats.get("evo_stage", 0)) + 1, int(stats.get("kills", 0)),
		]
	refresh()

func refresh() -> void:
	if campaign_data == null or _summary_lbl == null:
		return
	var slots: Array[Array] = [["armor", "ARMOR"], ["weapon", "WEAPON"], ["charm", "CHARM"]]
	for i in 3:
		var sk: String = slots[i][0]
		var iid: String = str(campaign_data.equipped.get(sk, ""))
		if iid.is_empty():
			_slot_btns[i].text = "%s\n— EMPTY —" % slots[i][1]
			_slot_btns[i].add_theme_color_override("font_color", UITheme.TEXT_DIM)
		else:
			var d: Dictionary = campaign_data.get_item_def(iid)
			_slot_btns[i].text = "%s\n%s (R%d)" % [slots[i][1], str(d.get("name", iid)), campaign_data.get_item_rank(iid)]
			_slot_btns[i].add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	var eq: Dictionary = campaign_data.get_equipped_bonuses()
	_summary_lbl.text = "TOTAL GEAR: +%d ARM  •  +%d%% HP  •  +%d%% PWR  •  +%d%% SPD  •  +%d%% MASS  •  +%d%% COINS" % [
		int(eq["armor"]),
		int(round(float(eq["hp_pct"]) * 100.0)),
		int(round(float(eq["pwr_pct"]) * 100.0)),
		int(round(float(eq["spd_pct"]) * 100.0)),
		int(round(float(eq["mass_pct"]) * 100.0)),
		int(round(float(eq["coin_pct"]) * 100.0)),
	]
	if _grid != null:
		_grid.queue_redraw()

func _draw_grid() -> void:
	if campaign_data == null:
		return
	_item_rects.clear()
	var cw: float = 124.0
	var ch: float = 102.0
	var gx: float = 10.0
	var gy: float = 10.0
	for i in CampaignData.ITEM_DEFS.size():
		var d: Dictionary = CampaignData.ITEM_DEFS[i]
		var col_i: int = i % 3
		var row_i: int = i / 3
		var r := Rect2(float(col_i) * (cw + gx), float(row_i) * (ch + gy), cw, ch)
		_item_rects.append(r)

		var iid: String = str(d["id"])
		var rar: String = str(d["rarity"])
		var rcol: Color = CampaignData.RARITY_COLOR[rar]
		var rbg: Color = CampaignData.RARITY_BG[rar]
		var rank: int = campaign_data.get_item_rank(iid)
		var owned: bool = (rank > 0)
		var is_eq: bool = (str(campaign_data.equipped.get(str(d["slot"]), "")) == iid)

		DrawUtil.round_rect(_grid, Rect2(r.position.x, r.position.y + 3.0, cw, ch), 11.0, Color(0, 0, 0, 0.35))
		DrawUtil.round_rect(_grid, r, 11.0, UITheme.GOLD_LIGHT if is_eq else (rcol if owned else Color(rcol.r, rcol.g, rcol.b, 0.28)))
		DrawUtil.round_rect(_grid, Rect2(r.position.x + 2.0, r.position.y + 2.0, cw - 4.0, ch - 4.0), 9.0, rbg if owned else Color("#12211b"))

		DrawUtil.round_rect(_grid, Rect2(r.position.x + 6, r.position.y + 6, 36, 15), 5.0, rcol if owned else Color(0, 0, 0, 0.5))
		DrawUtil.text_mid(_grid, ("R%d" % rank) if owned else rar.left(3).to_upper(), r.position.x + 24, r.position.y + 13.5, 8, Color("#15110a") if (owned and rar == "legendary") else UITheme.TEXT_MAIN)
		if is_eq:
			DrawUtil.round_rect(_grid, Rect2(r.position.x + cw - 38, r.position.y + 6, 32, 15), 5.0, UITheme.EMERALD)
			DrawUtil.text_mid(_grid, "ON", r.position.x + cw - 22, r.position.y + 13.5, 8, Color("#0a2410"))
		elif not owned:
			DrawUtil.draw_padlock(_grid, r.position.x + cw - 16, r.position.y + 15, 6.0, UITheme.TEXT_DIM)

		DrawUtil.text_mid(_grid, str(d["name"]), r.position.x + cw * 0.5, r.position.y + 42.0, 10, UITheme.TEXT_MAIN if owned else UITheme.TEXT_DIM)
		# Show scaled effective description for owned Rank 2-5 items!
		var desc_txt: String = str(d["desc"])
		if owned and rank >= 2:
			var bonus_pct: int = int(round(float(rank - 1) * 14.0))
			desc_txt += " (+%d%%)" % bonus_pct
			if rank >= 4 and int(d["armor"]) > 0:
				desc_txt += " +1A"
		DrawUtil.text_mid(_grid, desc_txt, r.position.x + cw * 0.5, r.position.y + 66.0, 8, rcol if owned else Color("#5e766b"))
		DrawUtil.text_mid(_grid, str(d["slot"]).to_upper(), r.position.x + cw * 0.5, r.position.y + 84.0, 8, UITheme.TEXT_SUB if owned else Color("#4a5f55"))

func _on_grid_input(event: InputEvent) -> void:
	if campaign_data == null:
		return
	var pos := Vector2.ZERO
	var clicked := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION: return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			clicked = true
			pos = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			clicked = true
			pos = st.position
	if not clicked:
		return
	for i in _item_rects.size():
		if _item_rects[i].has_point(pos):
			var iid: String = str(CampaignData.ITEM_DEFS[i]["id"])
			if campaign_data.equip_item(iid):
				Sfx.absorb()
				loadout_changed.emit()
				refresh()
			else:
				Sfx.ui_back()
			_grid.accept_event()
			return
