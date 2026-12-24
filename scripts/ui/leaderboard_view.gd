class_name LeaderboardView
extends Control

signal closed

var profile: PlayerProfile = null
var _metric: String = "rating" # rating | wins | kills | history
var _server_rows: Array = []
var _using_server: bool = false

var _src_lbl: Label = null
var _rank_lbl: Label = null
var _list_v: VBoxContainer = null
var _tab_btns: Dictionary = {}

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

	var title := UITheme.make_header_label("LEADERBOARDS", 20, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var b_ref := GlossyButton.new()
	b_ref.setup("SYNC", "blue", "retry", 10, 8.0, 3.0)
	b_ref.custom_minimum_size = Vector2(68, 34)
	b_ref.icon_size = 5.0
	b_ref.pressed.connect(func() -> void:
		Sfx.ui_click()
		request_sync()
	)
	hdr.add_child(b_ref)
	root_v.add_child(hdr)

	# Player Tier Summary Card
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.GOLD, 12, 14, 10))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	_rank_lbl = Label.new()
	_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank_lbl.add_theme_font_size_override("font_size", 13)
	_rank_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	sv.add_child(_rank_lbl)
	_src_lbl = UITheme.make_body_label("LOCAL RANKINGS", 10, UITheme.CYAN)
	_src_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(_src_lbl)
	summary.add_child(sv)
	root_v.add_child(summary)

	# Tabs: RATING | WINS | KILLS | HISTORY
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for tk in [["rating", "RP RANK"], ["wins", "WINS"], ["kills", "KOs"], ["history", "HISTORY"]]:
		var tb := GlossyButton.new()
		tb.setup(tk[1], "glass", "", 10, 8.0, 2.5)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		var key: String = tk[0]
		tb.pressed.connect(func() -> void:
			_metric = key
			Sfx.ui_click()
			if _metric != "history" and NetworkManager.is_online():
				request_sync()
			refresh()
		)
		_tab_btns[key] = tb
		tabs.add_child(tb)
	root_v.add_child(tabs)

	_list_v = VBoxContainer.new()
	_list_v.add_theme_constant_override("separation", 6)
	root_v.add_child(_list_v)

	NetworkManager.leaderboard_received.connect(_on_server_lb)
	refresh()

func request_sync() -> void:
	if _metric == "history":
		refresh()
		return
	NetworkManager.request_leaderboard(_metric)

func _on_server_lb(rows: Array, metric: String, is_server: bool) -> void:
	if metric == _metric:
		_server_rows = rows
		_using_server = is_server and not rows.is_empty()
		refresh()

func refresh() -> void:
	if profile == null or _list_v == null:
		return
	for tk in _tab_btns.keys():
		(_tab_btns[tk] as GlossyButton).set_style("gold" if tk == _metric else "glass")
	var rk: Dictionary = profile.get_rank_info()
	_rank_lbl.text = "%s  •  %s (%d RP)  •  %d W  •  %d KOs  •  BEST %d" % [
		NetworkManager.local_name.to_upper(), str(rk["name"]), int(rk["rp"]),
		int(profile.stats.get("wins", 0)), int(profile.stats.get("kills", 0)), int(profile.stats.get("best_kills", 0))
	]
	_src_lbl.text = "LIVE ONLINE SERVER LEADERBOARD" if (_using_server and NetworkManager.is_online() and _metric != "history") else ("RECENT MATCH HISTORY (LAST 10)" if _metric == "history" else "LOCAL SEASON RANKINGS (Connect online to sync server board)")

	for child in _list_v.get_children():
		child.queue_free()

	if _metric == "history":
		if profile.history.is_empty():
			_list_v.add_child(UITheme.make_body_label("No Battle Royale matches played yet. Drop in to start climbing!", 12, UITheme.TEXT_SUB))
			return
		for h in profile.history:
			var won: bool = (int(h.get("placement", 50)) == 1)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD if won else Color(1, 1, 1, 0.16), 10, 12, 8))
			var txt: String = "#%d  •  %s %s  •  %s  •  %d KOs  •  +%d XP  •  %+d RP" % [
				int(h.get("placement", 50)), str(h.get("queue", "SOLO")), str(h.get("map", "forest")).to_upper(),
				str(h.get("animal", "lion")).capitalize(), int(h.get("kills", 0)),
				int(h.get("xp", 0)), int(h.get("rp", 0))
			]
			card.add_child(UITheme.make_body_label(txt, 10, UITheme.GOLD_LIGHT if won else UITheme.TEXT_MAIN))
			_list_v.add_child(card)
		return

	var rows: Array = _server_rows if (_using_server and NetworkManager.is_online()) else profile.build_local_leaderboard(_metric, NetworkManager.local_name, NetworkManager.local_animal)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var is_me: bool = bool(r.get("is_self", false)) or (NetworkManager.is_online() and str(r.get("name", "")) == NetworkManager.local_name)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.CYAN if is_me else (UITheme.GOLD if i < 3 else Color(1, 1, 1, 0.12)), 10, 12, 7))
		var row_h := HBoxContainer.new()
		row_h.add_theme_constant_override("separation", 10)
		card.add_child(row_h)

		var pos_l := Label.new()
		pos_l.text = "#%d" % (i + 1)
		pos_l.custom_minimum_size = Vector2(32, 0)
		pos_l.add_theme_font_size_override("font_size", 12)
		pos_l.add_theme_color_override("font_color", UITheme.GOLD if i < 3 else UITheme.TEXT_SUB)
		row_h.add_child(pos_l)

		var name_l := Label.new()
		name_l.text = "%s (%s)" % [str(r.get("name", "?")), str(r.get("animal", "lion")).capitalize()]
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_font_size_override("font_size", 11)
		name_l.add_theme_color_override("font_color", UITheme.CYAN if is_me else UITheme.TEXT_MAIN)
		row_h.add_child(name_l)

		var val_txt: String = ("%d RP" % int(r.get("rating", 1000))) if _metric == "rating" else (("%d W" % int(r.get("wins", 0))) if _metric == "wins" else ("%d KO" % int(r.get("kills", 0))))
		var val_l := Label.new()
		val_l.text = val_txt
		val_l.add_theme_font_size_override("font_size", 12)
		val_l.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
		row_h.add_child(val_l)
		_list_v.add_child(card)
