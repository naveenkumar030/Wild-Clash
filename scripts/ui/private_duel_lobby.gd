class_name PrivateDuelLobby
extends Control

signal back_pressed

var profile: PlayerProfile = null
var campaign_data: CampaignData = null

var _t: float = 0.0
var _local_ready: bool = false
var _selected_map: String = "forest"
var _last_state: Dictionary = {}
var _saved_reconnect_code: String = ""
var _saved_reconnect_token: String = ""

var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _code_edit: LineEdit = null
var _btn_connect: GlossyButton = null
var _btn_reconnect: GlossyButton = null
var _status_lbl: Label = null
var _rtt_lbl: Label = null

var _entry_box: VBoxContainer = null
var _room_box: VBoxContainer = null
var _room_code_lbl: Label = null
var _cd_lbl: Label = null
var _vs_canvas: Control = null
var _btn_ready: GlossyButton = null
var _animal_btns: Dictionary = {}
var _map_btns: Dictionary = {}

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
		if NetworkManager.is_duel_client():
			NetworkManager.leave_private_room()
			NetworkManager.leave_session()
		Sfx.ui_back()
		back_pressed.emit()
	)
	hdr.add_child(b_back)

	var title := UITheme.make_header_label("1v1 ONLINE DUEL", 20, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_rtt_lbl = Label.new()
	_rtt_lbl.text = "OFFLINE"
	_rtt_lbl.add_theme_font_size_override("font_size", 10)
	_rtt_lbl.add_theme_color_override("font_color", UITheme.CYAN)
	hdr.add_child(_rtt_lbl)
	root_v.add_child(hdr)

	# Server Connection Card
	var conn_card := PanelContainer.new()
	conn_card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.CYAN, 12, 12, 10))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	conn_card.add_child(cv)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var nl := Label.new()
	nl.text = "NAME"
	nl.add_theme_font_size_override("font_size", 11)
	nl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	name_row.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.text = NetworkManager.local_name
	_name_edit.max_length = 16
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(nt: String) -> void:
		NetworkManager.local_name = nt.strip_edges().left(16)
		_sync_profile()
	)
	name_row.add_child(_name_edit)
	cv.add_child(name_row)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 6)
	_ip_edit = LineEdit.new()
	_ip_edit.text = NetworkManager.duel_server_ip
	_ip_edit.placeholder_text = "Dedicated Server IP (e.g. 127.0.0.1)"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_ip_edit)
	_port_edit = LineEdit.new()
	_port_edit.text = str(BRTypes.DUEL_PORT)
	_port_edit.custom_minimum_size = Vector2(74, 0)
	_port_edit.placeholder_text = "Port"
	ip_row.add_child(_port_edit)
	cv.add_child(ip_row)

	_btn_connect = GlossyButton.new()
	_btn_connect.setup("CONNECT TO DEDICATED SERVER", "blue", "play", 12, 10.0, 3.5)
	_btn_connect.custom_minimum_size = Vector2(0, 36)
	_btn_connect.pressed.connect(_on_connect_pressed)
	cv.add_child(_btn_connect)

	_status_lbl = UITheme.make_body_label("Enter server IP & port (default 7780) to create or join a private room.", 10, UITheme.CYAN)
	cv.add_child(_status_lbl)
	root_v.add_child(conn_card)

	# Room Entry Panel (Create / Join / Reconnect)
	_entry_box = VBoxContainer.new()
	_entry_box.add_theme_constant_override("separation", 8)
	var entry_card := PanelContainer.new()
	entry_card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.GOLD, 12, 12, 12))
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 8)
	entry_card.add_child(ev)

	var b_create := GlossyButton.new()
	b_create.setup("CREATE PRIVATE ROOM", "gold", "star", 14, 12.0, 4.5)
	b_create.custom_minimum_size = Vector2(0, 44)
	b_create.pressed.connect(func() -> void:
		if not NetworkManager.is_duel_client():
			_status_lbl.text = "Connect to the dedicated server first!"
			return
		_sync_profile()
		NetworkManager.create_private_room(_selected_map)
		_status_lbl.text = "Creating private room..."
	)
	ev.add_child(b_create)

	var sep_l := UITheme.make_body_label("— OR JOIN WITH 6-CHAR ROOM CODE —", 10, UITheme.TEXT_SUB)
	sep_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(sep_l)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_code_edit = LineEdit.new()
	_code_edit.max_length = BRTypes.DUEL_ROOM_CODE_LEN
	_code_edit.placeholder_text = "CODE (e.g. K7P4M9)"
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.text_changed.connect(func(nt: String) -> void:
		var clean: String = BRTypes.sanitize_room_code(nt)
		if clean != nt:
			_code_edit.text = clean
			_code_edit.caret_column = clean.length()
	)
	join_row.add_child(_code_edit)
	var b_join := GlossyButton.new()
	b_join.setup("JOIN ROOM", "emerald", "play", 12, 10.0, 3.5)
	b_join.custom_minimum_size = Vector2(118, 38)
	b_join.pressed.connect(func() -> void:
		if not NetworkManager.is_duel_client():
			_status_lbl.text = "Connect to the dedicated server first!"
			return
		var code: String = BRTypes.sanitize_room_code(_code_edit.text)
		if code.length() != BRTypes.DUEL_ROOM_CODE_LEN:
			_status_lbl.text = "Enter a valid 6-character room code."
			return
		_sync_profile()
		NetworkManager.join_private_room(code)
		_status_lbl.text = "Joining room %s..." % code
	)
	join_row.add_child(b_join)
	ev.add_child(join_row)

	_btn_reconnect = GlossyButton.new()
	_btn_reconnect.setup("RECONNECT", "blue", "retry", 12, 10.0, 3.0)
	_btn_reconnect.custom_minimum_size = Vector2(0, 36)
	_btn_reconnect.visible = false
	_btn_reconnect.pressed.connect(func() -> void:
		if not NetworkManager.is_duel_client():
			_status_lbl.text = "Reconnect to server first, then tap RECONNECT."
			return
		NetworkManager.rejoin_private_room(_saved_reconnect_code, _saved_reconnect_token)
	)
	ev.add_child(_btn_reconnect)
	_entry_box.add_child(entry_card)
	root_v.add_child(_entry_box)

	# Inside Room Panel (Room Code, Versus Preview, Ready, Map & Animal Pickers)
	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 8)
	_room_box.visible = false

	var code_card := PanelContainer.new()
	code_card.add_theme_stylebox_override("panel", UITheme.panel_box(UITheme.GOLD, 12, 14, 8))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	_room_code_lbl = Label.new()
	_room_code_lbl.text = "ROOM: ------"
	_room_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_code_lbl.add_theme_font_size_override("font_size", 22)
	_room_code_lbl.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
	cr.add_child(_room_code_lbl)
	var b_copy := GlossyButton.new()
	b_copy.setup("COPY", "glass", "", 11, 9.0, 3.0)
	b_copy.custom_minimum_size = Vector2(74, 34)
	b_copy.pressed.connect(func() -> void:
		if not NetworkManager.duel_room_code.is_empty():
			DisplayServer.clipboard_set(NetworkManager.duel_room_code)
			_status_lbl.text = "Copied room code %s!" % NetworkManager.duel_room_code
			Sfx.ui_confirm()
	)
	cr.add_child(b_copy)
	code_card.add_child(cr)
	_room_box.add_child(code_card)

	var vs_card := PanelContainer.new()
	vs_card.add_theme_stylebox_override("panel", UITheme.card_box(UITheme.CYAN, 12, 10, 10))
	var vsv := VBoxContainer.new()
	vsv.add_theme_constant_override("separation", 4)
	_vs_canvas = Control.new()
	_vs_canvas.custom_minimum_size = Vector2(360, 134)
	_vs_canvas.draw.connect(_draw_vs)
	vsv.add_child(_vs_canvas)
	_cd_lbl = UITheme.make_header_label("Waiting for opponent...", 13, UITheme.CYAN)
	vsv.add_child(_cd_lbl)
	vs_card.add_child(vsv)
	_room_box.add_child(vs_card)

	# 8-Animal Picker
	var a_grid := GridContainer.new()
	a_grid.columns = 4
	a_grid.add_theme_constant_override("h_separation", 6)
	a_grid.add_theme_constant_override("v_separation", 6)
	for ak in AnimalRegistry.ORDER:
		var def: AnimalAbilityDef = AnimalRegistry.get_def(ak)
		var ab := GlossyButton.new()
		ab.setup(def.display_name.to_upper(), "glass", "", 10, 8.0, 2.5)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 34)
		var ak_cap: String = ak
		ab.pressed.connect(func() -> void:
			NetworkManager.local_animal = ak_cap
			if profile != null:
				NetworkManager.local_skin = profile.get_skin_for(ak_cap)
			_sync_profile()
			Sfx.animal_call(ak_cap, 2)
			refresh()
		)
		_animal_btns[ak] = ab
		a_grid.add_child(ab)
	_room_box.add_child(a_grid)

	# 5-Biome Map Picker (host selects, synced to guest)
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 5)
	for mid in BRMapRegistry.get_order():
		var mb := GlossyButton.new()
		mb.setup(mid.to_upper(), "glass", "", 9, 7.0, 2.5)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 30)
		var mk: String = mid
		mb.pressed.connect(func() -> void:
			if NetworkManager.duel_is_room_host:
				_selected_map = mk
				NetworkManager.set_duel_map(mk)
				Sfx.deploy(2)
			else:
				_status_lbl.text = "Only the room host selects the biome."
		)
		_map_btns[mid] = mb
		m_row.add_child(mb)
	_room_box.add_child(m_row)

	var r_btns := HBoxContainer.new()
	r_btns.add_theme_constant_override("separation", 8)
	_btn_ready = GlossyButton.new()
	_btn_ready.setup("READY UP", "emerald", "check", 15, 13.0, 4.5)
	_btn_ready.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_ready.custom_minimum_size = Vector2(0, 48)
	_btn_ready.pressed.connect(func() -> void:
		_local_ready = not _local_ready
		NetworkManager.set_duel_ready(_local_ready)
		Sfx.ui_confirm()
		refresh()
	)
	r_btns.add_child(_btn_ready)

	var b_leave := GlossyButton.new()
	b_leave.setup("LEAVE", "red", "back", 12, 10.0, 4.0)
	b_leave.custom_minimum_size = Vector2(96, 48)
	b_leave.pressed.connect(func() -> void:
		_local_ready = false
		_last_state = {}
		NetworkManager.leave_private_room()
		_status_lbl.text = "Left room."
		refresh()
	)
	r_btns.add_child(b_leave)
	_room_box.add_child(r_btns)

	root_v.add_child(_room_box)

	NetworkManager.connection_succeeded.connect(_on_conn_ok)
	NetworkManager.connection_failed.connect(_on_conn_fail)
	NetworkManager.server_disconnected.connect(_on_disc)
	NetworkManager.room_joined.connect(_on_room_joined)
	NetworkManager.room_state_updated.connect(_on_room_state)
	NetworkManager.room_error.connect(_on_room_err)
	NetworkManager.duel_rtt_updated.connect(func(ms: int) -> void:
		if _rtt_lbl != null:
			_rtt_lbl.text = "RTT %d ms" % ms
	)
	refresh()

func refresh() -> void:
	var connected: bool = NetworkManager.is_duel_client()
	var in_room: bool = (connected and not NetworkManager.duel_room_code.is_empty() and not _last_state.is_empty())
	_entry_box.visible = not in_room
	_room_box.visible = in_room
	_btn_connect.set_label("DISCONNECT" if connected else "CONNECT TO DEDICATED SERVER")
	_btn_connect.set_style("glass" if connected else "blue")
	if _rtt_lbl != null:
		_rtt_lbl.text = ("RTT %d ms" % NetworkManager.last_rtt_ms) if connected else "OFFLINE"

	var has_recon: bool = (not _saved_reconnect_code.is_empty() and not _saved_reconnect_token.is_empty())
	_btn_reconnect.visible = (not in_room and has_recon)
	if has_recon:
		_btn_reconnect.set_label("RECONNECT TO %s" % _saved_reconnect_code)

	for ak in _animal_btns.keys():
		(_animal_btns[ak] as GlossyButton).set_style("emerald" if ak == NetworkManager.local_animal else "glass")
	var map_now: String = str(_last_state.get("map_id", _selected_map))
	for mk in _map_btns.keys():
		(_map_btns[mk] as GlossyButton).set_style("gold" if mk == map_now else "glass")

	if in_room:
		_room_code_lbl.text = "CODE:  %s" % NetworkManager.duel_room_code
		var phase: int = int(_last_state.get("phase", RoomManager.RoomPhase.WAITING))
		var plist: Array = _last_state.get("players", [])
		if phase == RoomManager.RoomPhase.STARTING:
			_cd_lbl.text = "DUEL STARTS IN %d..." % int(_last_state.get("countdown", 3))
		elif plist.size() < 2:
			_cd_lbl.text = "Share code %s — waiting for Player 2 (1/2)..." % NetworkManager.duel_room_code
		else:
			_cd_lbl.text = "2/2 Connected! Both players tap READY UP to duel."
		_btn_ready.set_label("UNREADY" if _local_ready else "READY UP")
		_btn_ready.set_style("gold" if _local_ready else "emerald")
	if _vs_canvas != null:
		_vs_canvas.queue_redraw()

func _sync_profile() -> void:
	var tier: int = campaign_data.get_tier(NetworkManager.local_animal) if campaign_data != null else 0
	var skin: String = profile.get_skin_for(NetworkManager.local_animal) if profile != null else "classic"
	NetworkManager.set_local_profile(NetworkManager.local_name, NetworkManager.local_animal, tier, skin)

func _on_connect_pressed() -> void:
	if NetworkManager.is_duel_client():
		NetworkManager.leave_private_room()
		NetworkManager.leave_session()
		_last_state = {}
		_local_ready = false
		_status_lbl.text = "Disconnected."
		refresh()
		return
	var p: int = clampi(int(_port_edit.text), 1024, 65535)
	_status_lbl.text = "Connecting to %s:%d..." % [_ip_edit.text, p]
	NetworkManager.connect_to_duel_server(_ip_edit.text, p)

func _on_conn_ok() -> void:
	if NetworkManager.is_duel_client():
		_status_lbl.text = "Connected! Create a private room or enter a 6-char code."
		NetworkManager.send_duel_ping()
		refresh()

func _on_conn_fail(reason: String) -> void:
	if is_visible_in_tree():
		_status_lbl.text = reason
		refresh()

func _on_disc() -> void:
	if not NetworkManager.duel_room_code.is_empty() and not NetworkManager.duel_session_token.is_empty():
		_saved_reconnect_code = NetworkManager.duel_room_code
		_saved_reconnect_token = NetworkManager.duel_session_token
	_last_state = {}
	_local_ready = false
	if is_visible_in_tree():
		_status_lbl.text = "Disconnected from server. Tap CONNECT then RECONNECT if within 12s."
		refresh()

func _on_room_joined(p_code: String, p_token: String, _is_host: bool) -> void:
	_saved_reconnect_code = p_code
	_saved_reconnect_token = p_token
	_local_ready = false
	_status_lbl.text = "Joined private room %s!" % p_code
	Sfx.ui_confirm()
	refresh()

func _on_room_state(state: Dictionary) -> void:
	_last_state = state
	_selected_map = str(state.get("map_id", _selected_map))
	var my_pid: int = NetworkManager.get_local_peer_id()
	for p in state.get("players", []):
		if int(p.get("peer_id", -1)) == my_pid:
			_local_ready = bool(p.get("ready", false))
	refresh()

func _on_room_err(reason: String) -> void:
	_status_lbl.text = "Error: " + reason
	Sfx.ui_back()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += minf(0.05, delta)
	if _room_box.visible and _vs_canvas != null:
		_vs_canvas.queue_redraw()

func _draw_vs() -> void:
	var w: float = _vs_canvas.size.x
	var h: float = _vs_canvas.size.y
	var plist: Array = _last_state.get("players", [])
	var slots: Array[float] = [w * 0.25, w * 0.75]
	DrawUtil.text_mid(_vs_canvas, "VS", w * 0.5, h * 0.48, 22, UITheme.GOLD)
	for si in 2:
		var cx: float = slots[si]
		var col: Color = UITheme.CYAN if si == 0 else UITheme.CRIMSON
		if si < plist.size():
			var p: Dictionary = plist[si]
			var ak: String = str(p.get("animal", "lion"))
			var sk_id: String = SkinRegistry.idx_to_skin_id(int(p.get("skin_idx", 0)))
			var ready: bool = bool(p.get("ready", false))
			DrawUtil.oval(_vs_canvas, cx, 78.0, 32.0, 10.0, Color(0, 0, 0, 0.35), 14)
			AnimalRenderer.draw_animal(_vs_canvas, ak, cx, 50.0, 30.0, si, false, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, {"walk_phase": _t * 3.0, "vel_norm": 0.45}, int(p.get("armor_tier", 0)), sk_id)
			var tag: String = str(p.get("name", "Player")) + (" ★" if bool(p.get("is_host", false)) else "")
			DrawUtil.text_mid(_vs_canvas, tag, cx, 98.0, 11, UITheme.TEXT_MAIN)
			DrawUtil.round_rect(_vs_canvas, Rect2(cx - 40.0, 109.0, 80.0, 18.0), 6.0, UITheme.EMERALD if ready else Color(0.18, 0.24, 0.22, 0.9))
			DrawUtil.text_mid(_vs_canvas, "READY" if ready else "WAITING", cx, 118.0, 9, Color("#0a2410") if ready else UITheme.TEXT_SUB)
		else:
			DrawUtil.oval_stroke(_vs_canvas, cx, 54.0, 26.0, 26.0, Color(col.r, col.g, col.b, 0.35), 2.0, 18)
			DrawUtil.text_mid(_vs_canvas, "?", cx, 54.0, 22, Color(col.r, col.g, col.b, 0.65))
			DrawUtil.text_mid(_vs_canvas, "OPEN SLOT", cx, 104.0, 10, UITheme.TEXT_DIM)
