class_name MatchmakingView
extends Control

signal cancelled
signal ready_to_drop

var mode_label: String = "SOLO MATCHMAKING"
var animal_id: String = "lion"
var map_id: String = "forest"
var target_players: int = 50
var found_players: int = 1
var auto_launch: bool = true

var _t: float = 0.0
var _launch_delay: float = 1.6
var _radar: Control = null
var _status_lbl: Label = null
var _count_lbl: Label = null
var _timer_lbl: Label = null
var _meta_lbl: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.09, 0.07, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 420)
	card.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.CYAN, 18, 22, 18))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)

	_status_lbl = UITheme.make_header_label("FINDING WILD CONTENDERS", 18, UITheme.GOLD)
	v.add_child(_status_lbl)

	_radar = Control.new()
	_radar.custom_minimum_size = Vector2(190, 190)
	_radar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_radar.draw.connect(_draw_radar)
	v.add_child(_radar)

	_count_lbl = UITheme.make_header_label("1 / 50 PLAYERS", 20, UITheme.CYAN)
	v.add_child(_count_lbl)

	_timer_lbl = UITheme.make_header_label("0:00", 14, UITheme.TEXT_SUB)
	v.add_child(_timer_lbl)

	_meta_lbl = UITheme.make_body_label("", 11, UITheme.GOLD_LIGHT)
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_meta_lbl)

	var b_cancel := GlossyButton.new()
	b_cancel.setup("CANCEL", "red", "back", 13, 12.0, 4.0)
	b_cancel.custom_minimum_size = Vector2(180, 42)
	b_cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_cancel.pressed.connect(func() -> void:
		Sfx.ui_back()
		cancelled.emit()
	)
	v.add_child(b_cancel)

func start_search(p_mode_lbl: String, p_animal: String, p_map: String, p_auto_launch: bool, p_delay: float = 1.45) -> void:
	mode_label = p_mode_lbl
	animal_id = p_animal
	map_id = p_map
	auto_launch = p_auto_launch
	_launch_delay = p_delay
	_t = 0.0
	found_players = 1
	var mdef: BRMapDef = BRMapRegistry.get_def(map_id)
	var adef: AnimalAbilityDef = AnimalRegistry.get_def(animal_id)
	_status_lbl.text = mode_label
	_meta_lbl.text = "%s  •  %s (%dx%d)" % [adef.display_name.to_upper(), mdef.display_name.to_upper(), int(mdef.world_size), int(mdef.world_size)]
	visible = true

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt
	if auto_launch:
		var prog: float = clampf(_t / maxf(0.4, _launch_delay), 0.0, 1.0)
		found_players = maxi(1, int(round(lerpf(1.0, float(target_players), 1.0 - pow(1.0 - prog, 2.0)))))
		_count_lbl.text = "%d / %d PLAYERS" % [found_players, target_players]
		if _t >= _launch_delay:
			auto_launch = false
			Sfx.match_found()
			ready_to_drop.emit()
	else:
		found_players = maxi(1, NetworkManager.lobby_players.size())
		_count_lbl.text = "%d / %d IN LOBBY" % [found_players, target_players]
	_timer_lbl.text = GameData.format_clock(_t)
	_radar.queue_redraw()

func _draw_radar() -> void:
	var c: Vector2 = _radar.size * 0.5
	var max_r: float = 84.0
	DrawUtil.oval(_radar, c.x, c.y, max_r, max_r, Color(0.04, 0.16, 0.13, 0.85), 32)
	for frac in [0.33, 0.66, 1.0]:
		_radar.draw_arc(c, max_r * frac, 0.0, TAU, 32, Color(0.31, 0.95, 0.86, 0.28), 1.6, true)
	# Sweeping radar cone
	var ang: float = _t * 3.4
	var sweep := PackedVector2Array([c])
	for si in 9:
		var sa: float = ang - 0.65 * (float(si) / 8.0)
		sweep.append(c + Vector2(cos(sa), sin(sa)) * max_r)
	_radar.draw_colored_polygon(sweep, Color(0.31, 0.95, 0.86, 0.22))
	_radar.draw_line(c, c + Vector2(cos(ang), sin(ang)) * max_r, UITheme.CYAN, 2.4, true)
	# Expanding pulse ring
	var pr: float = fposmod(_t * 0.75, 1.0)
	_radar.draw_arc(c, max_r * pr, 0.0, TAU, 28, Color(1.0, 0.88, 0.32, (1.0 - pr) * 0.7), 2.2, true)
	# Player blips appearing as count fills
	var blips: int = mini(14, found_players / 3 + 1)
	for bi in blips:
		var ba: float = float(bi) * 2.39996
		var bd: float = 20.0 + fposmod(float(bi) * 19.7, max_r - 28.0)
		DrawUtil.oval(_radar, c.x + cos(ba) * bd, c.y + sin(ba) * bd, 3.2, 3.2, UITheme.GOLD_LIGHT, 8)
	# Selected hero center
	AnimalRenderer.draw_animal(_radar, animal_id, c.x, c.y, 20.0, 0, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, {"breath": sin(_t * 3.0) * 0.04}, 0)
