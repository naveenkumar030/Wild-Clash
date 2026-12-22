extends Control

var discovery := Discovery.new()
var battlefield: Battlefield = null

var _clock_panel: PanelContainer = null
var _clock_label: Label = null
var _clock_normal_sb: StyleBoxFlat = null
var _clock_stampede_sb: StyleBoxFlat = null
var _clock_icon: Control = null
var _clock_is_stampede: bool = false

var _btn_mute: IconButton = null
var _btn_guide: IconButton = null
var _btn_home: IconButton = null

var _menu_overlay: PanelContainer = null
var _end_overlay: PanelContainer = null
var _guide_overlay: PanelContainer = null

var _mode_buttons: Dictionary = {}
var _diff_buttons: Dictionary = {}
var _mode_desc_label: Label = null

var _end_title: Label = null
var _end_msg: Label = null
var _st_head0: Label = null
var _st_head1: Label = null
var _stat_labels: Dictionary = {}

var _tab_buttons: Array[Button] = []
var _tab_lists: Array[Control] = []
var _disc_summary: Label = null
var _disc_muts: HFlowContainer = null
var _disc_evos: HFlowContainer = null

var _pulse_t: float = 0.0

func _ready() -> void:
	discovery.load_data()
	_build_backdrop()
	_build_top_bar()
	_build_battlefield()
	_build_menu_overlay()
	_build_end_overlay()
	_build_guide_overlay()
	_render_discovery_log()
	_show_only("menu")

func _process(delta: float) -> void:
	if _clock_is_stampede and _clock_panel != null:
		_pulse_t += delta
		var s: float = 1.0 + 0.03 * (0.5 + 0.5 * sin(_pulse_t * 9.0))
		_clock_panel.pivot_offset = _clock_panel.size * 0.5
		_clock_panel.scale = Vector2(s, s)
	elif _clock_panel != null and _clock_panel.scale != Vector2.ONE:
		_clock_panel.scale = Vector2.ONE

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#122a1e")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_top_bar() -> void:
	var bar := Control.new()
	bar.position = Vector2(0, 0)
	bar.size = Vector2(GameData.W, GameData.TOP_BAR_H)
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(6, 4)
	hbox.size = Vector2(GameData.W - 12, 28)
	hbox.add_theme_constant_override("separation", 6)
	bar.add_child(hbox)

	_clock_normal_sb = DrawUtil.make_stylebox(Color(0.055, 0.141, 0.098, 0.88), Color(1.0, 0.773, 0.192, 0.34), 9, 1, 10, 2)
	_clock_stampede_sb = DrawUtil.make_stylebox(Color(0.75, 0.24, 0.08, 0.96), Color("#ff7b3b"), 9, 1, 10, 2)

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
	battlefield.position = Vector2(0, GameData.TOP_BAR_H)
	battlefield.clock_updated.connect(_on_clock_updated)
	battlefield.match_ended.connect(_on_match_ended)
	battlefield.discovery_updated.connect(_render_discovery_log)
	add_child(battlefield)

func _make_overlay_shell() -> PanelContainer:
	var ov := PanelContainer.new()
	ov.position = Vector2(18, GameData.TOP_BAR_H + 18)
	ov.size = Vector2(GameData.W - 36, GameData.H - 36)
	var sb := DrawUtil.make_stylebox(Color(0.055, 0.141, 0.098, 0.96), Color(1.0, 0.773, 0.192, 0.45), 16, 2, 16, 16)
	ov.add_theme_stylebox_override("panel", sb)
	add_child(ov)
	return ov

func _make_cta_button(label_txt: String, style: String = "primary") -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(220, 42)
	btn.add_theme_font_size_override("font_size", 16)
	if style == "primary":
		btn.add_theme_stylebox_override("normal", DrawUtil.make_stylebox(Color("#ffc531"), Color("#a87800"), 12, 2, 16, 8))
		btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color("#ffd65e"), Color("#a87800"), 12, 2, 16, 8))
		btn.add_theme_stylebox_override("pressed", DrawUtil.make_stylebox(Color("#e6ae1f"), Color("#876000"), 12, 2, 16, 8))
		btn.add_theme_color_override("font_color", Color("#2a1c00"))
		btn.add_theme_color_override("font_hover_color", Color("#2a1c00"))
		btn.add_theme_color_override("font_pressed_color", Color("#2a1c00"))
	elif style == "secondary":
		btn.add_theme_stylebox_override("normal", DrawUtil.make_stylebox(Color("#1f5a8a"), Color("#6cc0ff"), 12, 2, 16, 8))
		btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color("#2a6ea3"), Color("#8cd0ff"), 12, 2, 16, 8))
		btn.add_theme_stylebox_override("pressed", DrawUtil.make_stylebox(Color("#17476e"), Color("#56aef5"), 12, 2, 16, 8))
		btn.add_theme_color_override("font_color", Color("#fff8e7"))
	else:
		btn.add_theme_stylebox_override("normal", DrawUtil.make_stylebox(Color(1, 1, 1, 0.08), Color(1.0, 0.773, 0.192, 0.35), 12, 1, 16, 7))
		btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(1, 1, 1, 0.16), Color(1.0, 0.773, 0.192, 0.65), 12, 1, 16, 7))
		btn.add_theme_stylebox_override("pressed", DrawUtil.make_stylebox(Color(1, 1, 1, 0.12), Color("#ffc531"), 12, 1, 16, 7))
		btn.add_theme_color_override("font_color", Color("#ffe9a8"))
	var fg_main: Color = Color("#2a1c00") if style == "primary" else (Color("#fff8e7") if style == "secondary" else Color("#ffe9a8"))
	btn.add_theme_color_override("font_color", fg_main)
	btn.add_theme_color_override("font_hover_color", fg_main)
	btn.add_theme_color_override("font_pressed_color", fg_main)
	btn.add_theme_color_override("font_focus_color", fg_main)
	return btn

func _make_pill_button(label_txt: String) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 12)
	return btn

func _style_mode_pills() -> void:
	for k in _mode_buttons.keys():
		var btn: Button = _mode_buttons[k]
		var active: bool = (k == battlefield.mode_key)
		if active:
			var sb_a := DrawUtil.make_stylebox(Color(1.0, 0.773, 0.192, 0.24), Color("#ffc531"), 8, 1, 12, 5)
			btn.add_theme_stylebox_override("normal", sb_a)
			btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(1.0, 0.773, 0.192, 0.30), Color("#ffc531"), 8, 1, 12, 5))
			btn.add_theme_stylebox_override("pressed", sb_a)
			btn.add_theme_stylebox_override("focus", sb_a)
			btn.add_theme_color_override("font_color", Color("#ffe885"))
			btn.add_theme_color_override("font_hover_color", Color("#fff2b2"))
			btn.add_theme_color_override("font_pressed_color", Color("#ffe885"))
		else:
			var sb_i := DrawUtil.make_stylebox(Color(0, 0, 0, 0.28), Color(1, 1, 1, 0.12), 8, 1, 12, 5)
			btn.add_theme_stylebox_override("normal", sb_i)
			btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.28), 8, 1, 12, 5))
			btn.add_theme_stylebox_override("pressed", sb_i)
			btn.add_theme_stylebox_override("focus", sb_i)
			btn.add_theme_color_override("font_color", Color("#c7e2cf"))
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
			btn.add_theme_color_override("font_pressed_color", Color("#c7e2cf"))
	if _mode_desc_label != null:
		_mode_desc_label.text = str(GameData.MODES[battlefield.mode_key]["desc"])

func _style_diff_pills() -> void:
	for k in _diff_buttons.keys():
		var btn: Button = _diff_buttons[k]
		var active: bool = (k == battlefield.ai_diff_key)
		if active:
			var sb_a := DrawUtil.make_stylebox(Color(0.227, 0.910, 0.816, 0.22), Color(0.227, 0.910, 0.816, 0.65), 6, 1, 10, 4)
			btn.add_theme_stylebox_override("normal", sb_a)
			btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(0.227, 0.910, 0.816, 0.28), Color(0.227, 0.910, 0.816, 0.8), 6, 1, 10, 4))
			btn.add_theme_stylebox_override("pressed", sb_a)
			btn.add_theme_stylebox_override("focus", sb_a)
			btn.add_theme_color_override("font_color", Color("#6ef7e4"))
			btn.add_theme_color_override("font_hover_color", Color("#9afbef"))
			btn.add_theme_color_override("font_pressed_color", Color("#6ef7e4"))
		else:
			var sb_i := DrawUtil.make_stylebox(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0), 6, 0, 10, 4)
			btn.add_theme_stylebox_override("normal", sb_i)
			btn.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 6, 0, 10, 4))
			btn.add_theme_stylebox_override("pressed", sb_i)
			btn.add_theme_stylebox_override("focus", sb_i)
			btn.add_theme_color_override("font_color", Color("#c7e2cf"))
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
			btn.add_theme_color_override("font_pressed_color", Color("#c7e2cf"))

func _build_menu_overlay() -> void:
	_menu_overlay = _make_overlay_shell()
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	_menu_overlay.add_child(vbox)

	# Wild Clash minimal logo
	var logo := TextureRect.new()
	logo.texture = load("res://logo_menu.png")
	logo.custom_minimum_size = Vector2(290, 184)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(logo)

	var msg := Label.new()
	msg.text = "One sunlit grassland. Evolve animals, forge Mutations in dynamic Situations, and absorb Food-Chain traits!"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 13)
	msg.add_theme_color_override("font_color", Color("#e5f2e8"))
	vbox.add_child(msg)

	# Mode selector
	var mode_row := HBoxContainer.new()
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_row.add_theme_constant_override("separation", 6)
	for mk in GameData.MODE_KEYS:
		var btn := _make_pill_button(str(GameData.MODES[mk]["label"]))
		btn.pressed.connect(func() -> void:
			Sfx.unlock()
			battlefield.mode_key = mk
			_style_mode_pills()
		)
		_mode_buttons[mk] = btn
		mode_row.add_child(btn)
	vbox.add_child(mode_row)

	_mode_desc_label = Label.new()
	_mode_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_label.add_theme_font_size_override("font_size", 11)
	_mode_desc_label.add_theme_color_override("font_color", Color("#ffe28a"))
	vbox.add_child(_mode_desc_label)

	# Difficulty row
	var diff_wrap := PanelContainer.new()
	diff_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	diff_wrap.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0, 0, 0, 0.24), Color(1, 1, 1, 0.12), 10, 1, 8, 4))
	vbox.add_child(diff_wrap)

	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 5)
	diff_wrap.add_child(diff_row)

	var diff_lbl := Label.new()
	diff_lbl.text = "CPU:"
	diff_lbl.add_theme_font_size_override("font_size", 11)
	diff_lbl.add_theme_color_override("font_color", Color("#b8d6c2"))
	diff_row.add_child(diff_lbl)

	for dk in GameData.AI_DIFF_KEYS:
		var btn := _make_pill_button(str(GameData.AI_DIFFS[dk]["label"]))
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void:
			Sfx.unlock()
			battlefield.ai_diff_key = dk
			_style_diff_pills()
		)
		_diff_buttons[dk] = btn
		diff_row.add_child(btn)

	# Buttons
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 9)
	vbox.add_child(stack)

	var btn_solo := _make_cta_button("Play vs CPU", "primary")
	btn_solo.pressed.connect(func() -> void: _start_game(false))
	stack.add_child(btn_solo)

	var btn_duo := _make_cta_button("2 Player Local", "secondary")
	btn_duo.pressed.connect(func() -> void: _start_game(true))
	stack.add_child(btn_duo)

	var btn_guide := _make_cta_button("Field Guide", "tertiary")
	btn_guide.pressed.connect(func() -> void:
		_render_discovery_log()
		battlefield.set_paused(true)
		_show_only("guide")
	)
	stack.add_child(btn_guide)

	var keys_hint := Label.new()
	keys_hint.text = "1-5 Send • Space/E Swap • M Mute • P Guide (2P: 6-0, Shift/Q)"
	keys_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys_hint.add_theme_font_size_override("font_size", 10)
	keys_hint.add_theme_color_override("font_color", Color("#a9ceb7"))
	vbox.add_child(keys_hint)

	_style_mode_pills()
	_style_diff_pills()

func _build_end_overlay() -> void:
	_end_overlay = _make_overlay_shell()
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	_end_overlay.add_child(vbox)

	_end_title = Label.new()
	_end_title.text = "VICTORY!"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	_end_title.add_theme_color_override("font_color", Color("#ffc531"))
	vbox.add_child(_end_title)

	_end_msg = Label.new()
	_end_msg.text = "You conquered the grassland."
	_end_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_msg.add_theme_font_size_override("font_size", 13)
	_end_msg.add_theme_color_override("font_color", Color("#e5f2e8"))
	vbox.add_child(_end_msg)

	var table_panel := PanelContainer.new()
	table_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table_panel.custom_minimum_size = Vector2(300, 0)
	table_panel.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(1, 1, 1, 0.06), Color(1.0, 0.773, 0.192, 0.28), 12, 1, 0, 0))
	vbox.add_child(table_panel)

	var t_vbox := VBoxContainer.new()
	t_vbox.add_theme_constant_override("separation", 0)
	table_panel.add_child(t_vbox)

	var head_panel := PanelContainer.new()
	head_panel.add_theme_stylebox_override("panel", DrawUtil.make_stylebox(Color(0, 0, 0, 0.28), Color(0, 0, 0, 0), 8, 0, 8, 6))
	t_vbox.add_child(head_panel)

	var head_grid := HBoxContainer.new()
	head_panel.add_child(head_grid)
	_st_head0 = _make_cell("YOU", Color("#6cc0ff"), 13)
	var h_mid := _make_cell("STAT", Color("#c7e2cf"), 11)
	_st_head1 = _make_cell("CPU", Color("#ff8470"), 13)
	head_grid.add_child(_st_head0)
	head_grid.add_child(h_mid)
	head_grid.add_child(_st_head1)

	for row_def in [["kos", "KOs"], ["eats", "Meals"], ["evos", "Evos"], ["muts", "Muts"], ["peak_mom", "Peak Mom"]]:
		var row_p := PanelContainer.new()
		var row_sb := DrawUtil.make_stylebox(Color(0, 0, 0, 0), Color(1, 1, 1, 0.08), 0, 0, 8, 6)
		row_sb.border_width_top = 1
		row_p.add_theme_stylebox_override("panel", row_sb)
		t_vbox.add_child(row_p)
		var r_box := HBoxContainer.new()
		row_p.add_child(r_box)
		var l0 := _make_cell("0", Color("#fff8e7"), 17)
		var l_lbl := _make_cell(row_def[1], Color("#c7e2cf"), 11)
		var l1 := _make_cell("0", Color("#fff8e7"), 17)
		r_box.add_child(l0)
		r_box.add_child(l_lbl)
		r_box.add_child(l1)
		_stat_labels[row_def[0]] = [l0, l1]

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 8)
	vbox.add_child(stack)

	var btn_rematch := _make_cta_button("Rematch", "primary")
	btn_rematch.pressed.connect(func() -> void: _start_game(battlefield.two_player))
	stack.add_child(btn_rematch)

	var btn_menu := _make_cta_button("Menu / Modes", "tertiary")
	btn_menu.pressed.connect(func() -> void: _show_only("menu"))
	stack.add_child(btn_menu)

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
		var tb := _make_pill_button(tab_names[i])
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

	var btn_resume := _make_cta_button("Resume", "primary")
	btn_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_resume.custom_minimum_size = Vector2(180, 38)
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
		var tb: Button = _tab_buttons[i]
		if active:
			var sb_a := DrawUtil.make_stylebox(Color(1.0, 0.773, 0.192, 0.24), Color("#ffc531"), 8, 1, 8, 5)
			tb.add_theme_stylebox_override("normal", sb_a)
			tb.add_theme_stylebox_override("hover", sb_a)
			tb.add_theme_stylebox_override("pressed", sb_a)
			tb.add_theme_stylebox_override("focus", sb_a)
			tb.add_theme_color_override("font_color", Color("#ffe885"))
			tb.add_theme_color_override("font_hover_color", Color("#fff2b2"))
			tb.add_theme_color_override("font_pressed_color", Color("#ffe885"))
		else:
			var sb_i := DrawUtil.make_stylebox(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.14), 8, 1, 8, 5)
			tb.add_theme_stylebox_override("normal", sb_i)
			tb.add_theme_stylebox_override("hover", DrawUtil.make_stylebox(Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.26), 8, 1, 8, 5))
			tb.add_theme_stylebox_override("pressed", sb_i)
			tb.add_theme_stylebox_override("focus", sb_i)
			tb.add_theme_color_override("font_color", Color("#b8d6c2"))
			tb.add_theme_color_override("font_hover_color", Color.WHITE)
			tb.add_theme_color_override("font_pressed_color", Color("#b8d6c2"))
	for i in _tab_lists.size():
		_tab_lists[i].visible = (i == idx)
	if idx == 2:
		_render_discovery_log()

func _show_only(which: String) -> void:
	_menu_overlay.visible = (which == "menu")
	_end_overlay.visible = (which == "end")
	_guide_overlay.visible = (which == "guide")

func _start_game(is_duo: bool) -> void:
	_show_only("none")
	battlefield.start_game(is_duo)

func _on_toggle_mute() -> void:
	Sfx.unlock()
	Sfx.muted = not Sfx.muted
	_btn_mute.set_kind("mute" if Sfx.muted else "sound")

func _toggle_guide(show: bool) -> void:
	battlefield.set_paused(show)
	if show:
		_render_discovery_log()
		_show_only("guide")
	else:
		if not battlefield.playing and not _end_overlay.visible:
			_show_only("menu")
		elif _end_overlay.visible:
			_show_only("end")
		else:
			_show_only("none")

func _on_toggle_guide() -> void:
	_toggle_guide(not _guide_overlay.visible)

func _on_go_home() -> void:
	battlefield.stop_to_menu()
	_show_only("menu")

func _on_clock_updated(match_time: float, is_stampede: bool) -> void:
	_clock_is_stampede = is_stampede
	_clock_panel.add_theme_stylebox_override("panel", _clock_stampede_sb if is_stampede else _clock_normal_sb)
	var t_str: String = GameData.format_clock(match_time)
	_clock_label.text = ("STAMPEDE " + t_str) if is_stampede else t_str
	_clock_label.add_theme_color_override("font_color", Color("#fff8e7") if is_stampede else Color("#ffe9a8"))
	_clock_icon.queue_redraw()

func _on_match_ended(dead_side: int, is_two_player: bool, match_stats: Dictionary) -> void:
	if is_two_player:
		_end_title.text = "BLUE WINS!" if dead_side == 1 else "RED WINS!"
		_end_msg.text = "Blue ruled the grassland!" if dead_side == 1 else "Red conquered the valley!"
		_st_head0.text = "BLUE"
		_st_head1.text = "RED"
	else:
		_end_title.text = "VICTORY!" if dead_side == 1 else "DEFEAT"
		_end_msg.text = "Your evolved pack conquered the wild!" if dead_side == 1 else "The computer broke through. Try again!"
		_st_head0.text = "YOU"
		_st_head1.text = "CPU"

	for key in ["kos", "eats", "evos", "muts"]:
		var pair: Array = _stat_labels[key]
		(pair[0] as Label).text = str(match_stats[key][0])
		(pair[1] as Label).text = str(match_stats[key][1])
	var mom_pair: Array = _stat_labels["peak_mom"]
	(mom_pair[0] as Label).text = "%d/5" % int(match_stats["peak_mom"][0])
	(mom_pair[1] as Label).text = "%d/5" % int(match_stats["peak_mom"][1])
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
