class_name AnimalSelectView
extends Control

signal back_pressed
signal animal_confirmed(animal_id: String)

var selected_id: String = "lion"
var campaign_data: CampaignData = null

var _t: float = 0.0
var _pop_t: float = 0.0
var _preview: Control = null
var _stat_canvas: Control = null
var _role_lbl: Label = null
var _title_lbl: Label = null
var _evo_lbl: Label = null
var _ab_lbl: Label = null
var _pass_lbl: Label = null
var _matchup_lbl: Label = null
var _cards: Dictionary = {}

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

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var b_back := GlossyButton.new()
	b_back.setup("BACK", "glass", "back", 11, 9.0, 3.0)
	b_back.custom_minimum_size = Vector2(78, 36)
	b_back.icon_size = 5.5
	b_back.pressed.connect(func() -> void:
		Sfx.ui_back()
		back_pressed.emit()
	)
	hdr.add_child(b_back)

	var h_lbl := UITheme.make_header_label("CHOOSE YOUR ANIMAL", 20, UITheme.GOLD)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(h_lbl)

	var b_test := GlossyButton.new()
	b_test.setup("TEST", "blue", "play", 10, 8.0, 3.0)
	b_test.custom_minimum_size = Vector2(68, 36)
	b_test.icon_size = 5.0
	b_test.pressed.connect(func() -> void:
		_pop_t = 0.35
		Sfx.br_ability(selected_id, 1.0)
	)
	hdr.add_child(b_test)
	v.add_child(hdr)

	# Hero Spotlight Card
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.GOLD, 16, 14, 12))
	var hero_h := HBoxContainer.new()
	hero_h.add_theme_constant_override("separation", 14)
	hero.add_child(hero_h)

	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(124, 128)
	_preview.draw.connect(_draw_preview)
	hero_h.add_child(_preview)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 4)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
	name_row.add_child(_title_lbl)
	_role_lbl = Label.new()
	_role_lbl.add_theme_font_size_override("font_size", 10)
	_role_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	name_row.add_child(_role_lbl)
	info_v.add_child(name_row)

	_stat_canvas = Control.new()
	_stat_canvas.custom_minimum_size = Vector2(200, 86)
	_stat_canvas.draw.connect(_draw_stats)
	info_v.add_child(_stat_canvas)
	hero_h.add_child(info_v)
	v.add_child(hero)

	# Details card (Ability, Passive, Evolution, Matchups)
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.CYAN, 12, 14, 10))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 5)
	_evo_lbl = UITheme.make_body_label("", 11, UITheme.GOLD_LIGHT)
	_ab_lbl = UITheme.make_body_label("", 11, UITheme.TEXT_MAIN)
	_pass_lbl = UITheme.make_body_label("", 10, UITheme.CYAN)
	_matchup_lbl = UITheme.make_body_label("", 10, UITheme.EMERALD)
	dv.add_child(_evo_lbl)
	dv.add_child(_ab_lbl)
	dv.add_child(_pass_lbl)
	dv.add_child(_matchup_lbl)
	det.add_child(dv)
	v.add_child(det)

	# 8-Animal Picker Grid (4 columns)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for ak in AnimalRegistry.get_order():
		var def: AnimalAbilityDef = AnimalRegistry.get_def(ak)
		var btn := GlossyButton.new()
		btn.setup(def.display_name.to_upper(), "glass", "", 11, 10.0, 3.5)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		var k_cap: String = ak
		btn.pressed.connect(func() -> void:
			selected_id = k_cap
			_pop_t = 0.25
			Sfx.animal_call(k_cap, 2)
			refresh()
		)
		_cards[ak] = btn
		grid.add_child(btn)
	v.add_child(grid)

	# Confirm CTA
	var b_ok := GlossyButton.new()
	b_ok.setup("SELECT & CONTINUE", "gold", "check", 16, 14.0, 5.5)
	b_ok.custom_minimum_size = Vector2(0, 52)
	b_ok.pressed.connect(func() -> void:
		Sfx.ui_confirm()
		animal_confirmed.emit(selected_id)
	)
	v.add_child(b_ok)

	refresh()

func refresh() -> void:
	if _title_lbl == null:
		return
	var def: AnimalAbilityDef = AnimalRegistry.get_def(selected_id)
	_title_lbl.text = def.display_name.to_upper()
	_role_lbl.text = "[%s]" % def.role.to_upper()
	_evo_lbl.text = "EVOLUTION: %s  →  %s  →  %s" % [def.get_stage_name(0), def.get_stage_name(1), def.get_stage_name(2)]
	_ab_lbl.text = "ABILITY [Q]: %s (%.1fs CD • %d STAM) — %s" % [def.ability_name, def.ability_cd, int(def.ability_stamina_cost), def.ability_desc]
	_pass_lbl.text = "PASSIVE: %s — %s" % [def.passive_name, def.passive_desc]
	_matchup_lbl.text = "STRONG vs: %s    |    WEAK vs: %s" % [CombatMath.format_matchup_list(def.strong_against), CombatMath.format_matchup_list(def.weak_against)]
	for ak in _cards.keys():
		(_cards[ak] as GlossyButton).set_style("emerald" if ak == selected_id else "glass")
	if _stat_canvas != null:
		_stat_canvas.queue_redraw()
	if _preview != null:
		_preview.queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt
	_pop_t = maxf(0.0, _pop_t - dt)
	if _preview != null:
		_preview.queue_redraw()

func _draw_preview() -> void:
	var c: Vector2 = _preview.size * 0.5
	var def: AnimalAbilityDef = AnimalRegistry.get_def(selected_id)
	var col: Color = def.accent_color
	# Rotating starburst glow behind hero
	for i in 10:
		var a: float = _t * 0.35 + float(i) * TAU / 10.0
		var pts := PackedVector2Array([
			c,
			c + Vector2(cos(a - 0.14), sin(a - 0.14)) * 62.0,
			c + Vector2(cos(a + 0.14), sin(a + 0.14)) * 62.0,
		])
		_preview.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.09 if i % 2 == 0 else 0.03))
	DrawUtil.oval(_preview, c.x, c.y + 34.0, 38.0, 11.0, Color(0, 0, 0, 0.38), 18)
	DrawUtil.oval_stroke(_preview, c.x, c.y + 32.0, 36.0, 10.0, col, 2.0, 18)
	var hop: float = sin((_pop_t / 0.35) * PI) * 18.0 if _pop_t > 0.0 else 0.0
	var tier: int = campaign_data.get_tier(selected_id) if campaign_data != null else 0
	var anim := {"walk_phase": _t * 3.4, "vel_norm": 0.6, "breath": sin(_t * 3.1) * 0.04, "chomp": 1.0 if _pop_t > 0.0 else 0.0}
	AnimalRenderer.draw_animal(_preview, selected_id, c.x, c.y - 4.0 - hop, 36.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, anim, tier)

func _draw_stats() -> void:
	var def: AnimalAbilityDef = AnimalRegistry.get_def(selected_id)
	var w: float = maxf(160.0, _stat_canvas.size.x)
	var rows: Array[Array] = [
		["HP",    def.max_hp,        200.0, Color("#49e368")],
		["STAM",  def.max_stamina,   140.0, Color("#ffca28")],
		["DMG",   def.attack_damage, 30.0,  Color("#ff7c38")],
		["RANGE", def.attack_range,  100.0, Color("#5ee7ff")],
		["SPEED", def.base_speed,    240.0, Color("#c89bff")],
	]
	for i in rows.size():
		var r: Array = rows[i]
		var y: float = 9.0 + float(i) * 16.5
		DrawUtil.text_mid(_stat_canvas, str(r[0]), 2.0, y, 9, UITheme.TEXT_SUB, HORIZONTAL_ALIGNMENT_LEFT)
		var bx: float = 48.0
		var bw: float = w - 88.0
		DrawUtil.round_rect(_stat_canvas, Rect2(bx, y - 4.5, bw, 9.0), 4.5, Color(0, 0, 0, 0.5))
		var frac: float = clampf(float(r[1]) / float(r[2]), 0.05, 1.0)
		DrawUtil.round_rect(_stat_canvas, Rect2(bx, y - 4.5, maxf(8.0, bw * frac), 9.0), 4.5, r[3])
		DrawUtil.text_mid(_stat_canvas, str(int(r[1])), bx + bw + 6.0, y, 9, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT)
