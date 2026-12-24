class_name MissionsView
extends Control

signal closed
signal rewards_claimed

var profile: PlayerProfile = null
var campaign_data: CampaignData = null
var _active_tab: String = "daily" # daily | achievements

var _level_lbl: Label = null
var _xp_bar: ColorRect = null
var _xp_bg: Control = null
var _list_v: VBoxContainer = null
var _tab_daily: GlossyButton = null
var _tab_ach: GlossyButton = null
var _date_lbl: Label = null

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

	var title := UITheme.make_header_label("MISSIONS & BADGES", 20, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	root_v.add_child(hdr)

	# Player Progression Card
	var prog := PanelContainer.new()
	prog.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.CYAN, 12, 14, 10))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_level_lbl = Label.new()
	_level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_lbl.add_theme_font_size_override("font_size", 13)
	_level_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	pv.add_child(_level_lbl)

	_xp_bg = Control.new()
	_xp_bg.custom_minimum_size = Vector2(0, 12)
	_xp_bg.draw.connect(_draw_xp_bar)
	pv.add_child(_xp_bg)

	_date_lbl = UITheme.make_body_label("", 10, UITheme.TEXT_SUB)
	_date_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_date_lbl)
	prog.add_child(pv)
	root_v.add_child(prog)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_tab_daily = GlossyButton.new()
	_tab_daily.setup("DAILY MISSIONS", "gold", "", 11, 10.0, 3.0)
	_tab_daily.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_daily.custom_minimum_size = Vector2(0, 34)
	_tab_daily.pressed.connect(func() -> void:
		_active_tab = "daily"
		Sfx.ui_click()
		refresh()
	)
	tabs.add_child(_tab_daily)
	_tab_ach = GlossyButton.new()
	_tab_ach.setup("ACHIEVEMENTS", "glass", "", 11, 10.0, 3.0)
	_tab_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_ach.custom_minimum_size = Vector2(0, 34)
	_tab_ach.pressed.connect(func() -> void:
		_active_tab = "achievements"
		Sfx.ui_click()
		refresh()
	)
	tabs.add_child(_tab_ach)
	root_v.add_child(tabs)

	_list_v = VBoxContainer.new()
	_list_v.add_theme_constant_override("separation", 8)
	root_v.add_child(_list_v)

	refresh()

func refresh() -> void:
	if profile == null or _list_v == null:
		return
	profile.ensure_daily_missions()
	var lp: Dictionary = profile.get_level_progress()
	var rk: Dictionary = profile.get_rank_info()
	_level_lbl.text = "LEVEL %d  •  %s (%d RP)  •  XP %d/%d" % [
		int(lp["level"]), str(rk["name"]), int(rk["rp"]), int(lp["xp"]), int(lp["req"])
	]
	_date_lbl.text = "Daily reset: %s  •  Wins: %d  •  KOs: %d  •  Matches: %d" % [
		profile.daily_date, int(profile.stats.get("wins", 0)),
		int(profile.stats.get("kills", 0)), int(profile.stats.get("matches", 0))
	]
	_tab_daily.set_style("gold" if _active_tab == "daily" else "glass")
	_tab_ach.set_style("gold" if _active_tab == "achievements" else "glass")
	_xp_bg.queue_redraw()

	for child in _list_v.get_children():
		child.queue_free()

	if _active_tab == "daily":
		for m in profile.daily_missions:
			_add_row(str(m["id"]), str(m["label"]), int(m["progress"]), int(m["target"]), int(m["coins"]), int(m["xp"]), str(m["crate"]), bool(m["claimed"]), true)
	else:
		for a in PlayerProfile.ACHIEVEMENTS:
			var aid: String = str(a["id"])
			var cur: int = mini(int(a["target"]), int(profile.stats.get(str(a["stat"]), 0)))
			_add_row(aid, "%s — %s" % [str(a["title"]), str(a["desc"])], cur, int(a["target"]), int(a["coins"]), int(a["xp"]), str(a["crate"]), profile.claimed_achievements.has(aid), false)

func _add_row(id: String, title_txt: String, cur: int, tgt: int, coins_r: int, xp_r: int, crate_r: String, claimed: bool, is_daily: bool) -> void:
	var ready: bool = (not claimed and cur >= tgt)
	var bcol: Color = UITheme.GOLD if ready else (UITheme.EMERALD if claimed else Color(1, 1, 1, 0.18))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(bcol, 11, 12, 9))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	var tl := Label.new()
	tl.text = title_txt
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_theme_font_size_override("font_size", 11)
	tl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if ready else (UITheme.TEXT_DIM if claimed else UITheme.TEXT_MAIN))
	v.add_child(tl)
	var rtxt: String = "%d/%d  •  +%d Coins  •  +%d XP" % [cur, tgt, coins_r, xp_r]
	if not crate_r.is_empty():
		rtxt += "  •  +%s BOX" % crate_r.to_upper()
	v.add_child(UITheme.make_body_label(rtxt, 9, UITheme.CYAN if ready else UITheme.TEXT_SUB))
	h.add_child(v)

	var btn := GlossyButton.new()
	btn.setup("CLAIMED" if claimed else ("CLAIM!" if ready else "%d%%" % int(round(100.0 * float(cur) / maxf(1.0, float(tgt))))), "emerald" if claimed else ("gold" if ready else "glass"), "", 10, 8.0, 2.5)
	btn.custom_minimum_size = Vector2(78, 34)
	btn.pressed.connect(func() -> void:
		if not ready:
			return
		var res: Dictionary = profile.claim_mission(id, campaign_data) if is_daily else profile.claim_achievement(id, campaign_data)
		if bool(res.get("ok", false)):
			Sfx.win()
			rewards_claimed.emit()
			refresh()
	)
	h.add_child(btn)
	_list_v.add_child(card)

func _draw_xp_bar() -> void:
	if profile == null:
		return
	var w: float = _xp_bg.size.x
	var h: float = _xp_bg.size.y
	var ratio: float = float(profile.get_level_progress()["ratio"])
	DrawUtil.round_rect(_xp_bg, Rect2(0, 0, w, h), 6.0, Color(0, 0, 0, 0.55))
	if ratio > 0.01:
		DrawUtil.round_rect(_xp_bg, Rect2(0, 0, maxf(10.0, w * ratio), h), 6.0, UITheme.CYAN)
