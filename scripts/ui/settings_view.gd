class_name SettingsView
extends Control

signal closed
signal settings_changed(opts: Dictionary)
signal reset_requested

var opts: Dictionary = {
	"muted": false,
	"volume": 0.9,
	"low_quality": false,
	"screen_shake": true,
	"damage_pops": true,
	"weather_fx": true,
	"touch_mode": "auto", # auto | always | off
	"player_name": "WildHunter",
	"mode": "standard",
	"ai_diff": "smart",
}

var _chk_mute: CheckButton = null
var _vol_slider: HSlider = null
var _vol_lbl: Label = null
var _chk_low: CheckButton = null
var _chk_shake: CheckButton = null
var _chk_dmg: CheckButton = null
var _chk_wx: CheckButton = null
var _btn_touch: GlossyButton = null
var _btn_mode: GlossyButton = null
var _btn_diff: GlossyButton = null
var _name_edit: LineEdit = null
var _syncing: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.06, 0.045, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var shell := PanelContainer.new()
	shell.custom_minimum_size = Vector2(396, 560)
	shell.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.GOLD, 16, 18, 16))
	center.add_child(shell)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)

	v.add_child(UITheme.make_header_label("SETTINGS & GRAPHICS", 21, UITheme.GOLD))

	# AUDIO CARD
	var a_card := _make_section("AUDIO")
	var av: VBoxContainer = a_card.get_child(0)
	_chk_mute = CheckButton.new()
	_chk_mute.text = "Mute All Audio"
	_chk_mute.toggled.connect(func(p: bool) -> void:
		if _syncing: return
		opts["muted"] = p
		_emit_update()
	)
	av.add_child(_chk_mute)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	var vl := Label.new()
	vl.text = "Volume"
	vl.custom_minimum_size = Vector2(58, 0)
	vl.add_theme_font_size_override("font_size", 12)
	vol_row.add_child(vl)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(func(val: float) -> void:
		if _syncing: return
		opts["volume"] = val
		_vol_lbl.text = "%d%%" % int(round(val * 100.0))
		_emit_update()
	)
	vol_row.add_child(_vol_slider)
	_vol_lbl = Label.new()
	_vol_lbl.custom_minimum_size = Vector2(40, 0)
	_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vol_lbl.add_theme_font_size_override("font_size", 12)
	_vol_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	vol_row.add_child(_vol_lbl)
	av.add_child(vol_row)
	v.add_child(a_card)

	# GRAPHICS CARD
	var g_card := _make_section("GRAPHICS & PERFORMANCE")
	var gv: VBoxContainer = g_card.get_child(0)
	_chk_low = CheckButton.new()
	_chk_low.text = "Low Graphics Mode (Best for Android)"
	_chk_low.toggled.connect(func(p: bool) -> void:
		if _syncing: return
		opts["low_quality"] = p
		_emit_update()
	)
	gv.add_child(_chk_low)

	_chk_shake = CheckButton.new()
	_chk_shake.text = "Screen Shake on Heavy Hits"
	_chk_shake.toggled.connect(func(p: bool) -> void:
		if _syncing: return
		opts["screen_shake"] = p
		_emit_update()
	)
	gv.add_child(_chk_shake)

	_chk_dmg = CheckButton.new()
	_chk_dmg.text = "Floating Damage Numbers"
	_chk_dmg.toggled.connect(func(p: bool) -> void:
		if _syncing: return
		opts["damage_pops"] = p
		_emit_update()
	)
	gv.add_child(_chk_dmg)

	_chk_wx = CheckButton.new()
	_chk_wx.text = "Dynamic Weather Particles"
	_chk_wx.toggled.connect(func(p: bool) -> void:
		if _syncing: return
		opts["weather_fx"] = p
		_emit_update()
	)
	gv.add_child(_chk_wx)
	v.add_child(g_card)

	# CONTROLS & PROFILE CARD
	var c_card := _make_section("PROFILE & CONTROLS")
	var cv: VBoxContainer = c_card.get_child(0)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 8)
	var nl := Label.new()
	nl.text = "Player"
	nl.custom_minimum_size = Vector2(58, 0)
	nl.add_theme_font_size_override("font_size", 12)
	nr.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(nt: String) -> void:
		if _syncing: return
		opts["player_name"] = nt
		_emit_update()
	)
	nr.add_child(_name_edit)
	cv.add_child(nr)

	_btn_touch = GlossyButton.new()
	_btn_touch.setup("TOUCH CONTROLS: AUTO", "glass", "", 11, 9.0, 3.0)
	_btn_touch.custom_minimum_size = Vector2(0, 34)
	_btn_touch.pressed.connect(func() -> void:
		Sfx.ui_click()
		var order: Array[String] = ["auto", "always", "off"]
		var idx: int = order.find(str(opts.get("touch_mode", "auto")))
		opts["touch_mode"] = order[(idx + 1) % order.size()]
		sync_from_dict(opts)
		_emit_update()
	)
	cv.add_child(_btn_touch)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 6)
	_btn_mode = GlossyButton.new()
	_btn_mode.setup("5-LANE: STANDARD", "glass", "", 10, 9.0, 3.0)
	_btn_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mode.custom_minimum_size = Vector2(0, 34)
	_btn_mode.pressed.connect(func() -> void:
		Sfx.ui_click()
		var idx: int = GameData.MODE_KEYS.find(str(opts.get("mode", "standard")))
		opts["mode"] = GameData.MODE_KEYS[(idx + 1) % GameData.MODE_KEYS.size()]
		sync_from_dict(opts)
		_emit_update()
	)
	q_row.add_child(_btn_mode)

	_btn_diff = GlossyButton.new()
	_btn_diff.setup("AI: SMART", "glass", "", 10, 9.0, 3.0)
	_btn_diff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diff.custom_minimum_size = Vector2(0, 34)
	_btn_diff.pressed.connect(func() -> void:
		Sfx.ui_click()
		var idx: int = GameData.AI_DIFF_KEYS.find(str(opts.get("ai_diff", "smart")))
		opts["ai_diff"] = GameData.AI_DIFF_KEYS[(idx + 1) % GameData.AI_DIFF_KEYS.size()]
		sync_from_dict(opts)
		_emit_update()
	)
	q_row.add_child(_btn_diff)
	cv.add_child(q_row)
	v.add_child(c_card)

	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 8)
	var b_reset := GlossyButton.new()
	b_reset.setup("RESET DEFAULTS", "red", "retry", 11, 10.0, 3.5)
	b_reset.icon_size = 6.0
	b_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_reset.custom_minimum_size = Vector2(0, 40)
	b_reset.pressed.connect(func() -> void:
		Sfx.ui_back()
		reset_requested.emit()
	)
	b_row.add_child(b_reset)

	var b_done := GlossyButton.new()
	b_done.setup("DONE", "gold", "check", 13, 10.0, 4.0)
	b_done.icon_size = 6.5
	b_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_done.custom_minimum_size = Vector2(0, 40)
	b_done.pressed.connect(func() -> void:
		Sfx.ui_confirm()
		closed.emit()
	)
	b_row.add_child(b_done)
	v.add_child(b_row)

	sync_from_dict(opts)

func _make_section(title_txt: String) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.card_box(Color(1, 1, 1, 0.14), 12, 12, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var t := Label.new()
	t.text = title_txt
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", UITheme.CYAN)
	v.add_child(t)
	return pc

func sync_from_dict(data: Dictionary) -> void:
	opts = data.duplicate(true)
	if _chk_mute == null:
		return
	_syncing = true
	_chk_mute.button_pressed = bool(opts.get("muted", false))
	var vol: float = clampf(float(opts.get("volume", 0.9)), 0.0, 1.0)
	_vol_slider.value = vol
	_vol_lbl.text = "%d%%" % int(round(vol * 100.0))
	_chk_low.button_pressed = bool(opts.get("low_quality", false))
	_chk_shake.button_pressed = bool(opts.get("screen_shake", true))
	_chk_dmg.button_pressed = bool(opts.get("damage_pops", true))
	_chk_wx.button_pressed = bool(opts.get("weather_fx", true))
	_name_edit.text = str(opts.get("player_name", "WildHunter"))
	_btn_touch.set_label("TOUCH CONTROLS: " + str(opts.get("touch_mode", "auto")).to_upper())
	var m: String = str(opts.get("mode", "standard"))
	var d: String = str(opts.get("ai_diff", "smart"))
	_btn_mode.set_label("5-LANE: " + str(GameData.MODES.get(m, GameData.MODES["standard"])["label"]).to_upper())
	_btn_diff.set_label("AI: " + str(GameData.AI_DIFFS.get(d, GameData.AI_DIFFS["smart"])["label"]).to_upper())
	_syncing = false

func _emit_update() -> void:
	settings_changed.emit(opts.duplicate(true))
