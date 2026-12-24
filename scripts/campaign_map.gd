class_name CampaignMap
extends Control

signal level_selected(level_id: int)
signal drag_scroll(delta_y: float)
signal biome_changed(biome_id: String)

const MAP_W: float = 440.0
const TILE_H: float = 832.0
const STEP_Y: float = 66.0
const TOP_MARGIN: float = 128.0
const BOT_MARGIN: float = 186.0
const MAP_H: float = TOP_MARGIN + float(CampaignData.MAX_LEVEL - 1) * STEP_Y + BOT_MARGIN
const NODE_R: float = 21.0

var campaign_data: CampaignData = null
var selected_level: int = 1
var scroll_offset_y: float = 0.0

var _pulse_t: float = 0.0
var _node_pos: Array[Vector2] = []
var _bg_tex: Texture2D = null
var _bg_load_tried: bool = false

var _node_sc: Array[float] = []
var _node_vsc: Array[float] = []
var _clicks_fx: Array[Dictionary] = []
var _seam_tex: GradientTexture2D = null

# Dynamic hopping Lion Hero Avatar
var _hero_target_lv: int = 1
var _hero_pos := Vector2.ZERO
var _hero_z: float = 0.0
var _hero_hop_t: float = 0.0
var _hero_hopping: bool = false
var _hero_from := Vector2.ZERO
var _hero_to := Vector2.ZERO
var _hero_sx: float = 1.0
var _hero_sy: float = 1.0
var _hero_facing: float = 1.0
var _hero_blink_t: float = 2.6
var _hero_blink_dur: float = 0.0

var _last_biome: String = "meadow"
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start := Vector2.ZERO
var _last_drag_y: float = 0.0
var _hover_lv: int = 0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	custom_minimum_size = Vector2(MAP_W, MAP_H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	sg.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.82), Color(1, 1, 1, 0.0)])
	_seam_tex = GradientTexture2D.new()
	_seam_tex.gradient = sg
	_seam_tex.width = 4
	_seam_tex.height = 128
	_seam_tex.fill_from = Vector2(0.0, 0.0)
	_seam_tex.fill_to = Vector2(0.0, 1.0)

	for lv in range(1, CampaignData.MAX_LEVEL + 1):
		var y: float = MAP_H - BOT_MARGIN - float(lv - 1) * STEP_Y
		var x: float = 220.0 + sin(float(lv - 1) * 0.72) * 86.0
		_node_pos.append(Vector2(clampf(x, 68.0, MAP_W - 68.0), y))
		_node_sc.append(1.0)
		_node_vsc.append(0.0)
	_hero_pos = _node_pos[0]

func set_hero_instant(level_id: int) -> void:
	var idx: int = clampi(level_id - 1, 0, _node_pos.size() - 1)
	selected_level = idx + 1
	_hero_target_lv = selected_level
	_hero_pos = _node_pos[idx]
	_hero_hopping = false
	_hero_z = 0.0

func hop_hero_to(level_id: int) -> void:
	var clamped: int = clampi(level_id, 1, _node_pos.size())
	selected_level = clamped
	if clamped == _hero_target_lv and not _hero_hopping:
		_hero_from = _node_pos[clamped - 1]
		_hero_to = _hero_from
		_hero_hop_t = 0.0
		_hero_hopping = true
		return
	_hero_from = _hero_pos
	_hero_to = _node_pos[clamped - 1]
	_hero_facing = 1.0 if _hero_to.x >= _hero_from.x else -1.0
	_hero_target_lv = clamped
	_hero_hop_t = 0.0
	_hero_hopping = true
	_hero_sx = 0.78
	_hero_sy = 1.24

func spawn_burst_at_level(level_id: int, col: Color) -> void:
	var idx: int = clampi(level_id - 1, 0, _node_pos.size() - 1)
	var p: Vector2 = _node_pos[idx]
	_node_vsc[idx] = -4.2
	_clicks_fx.append({"kind": "ring", "x": p.x, "y": p.y, "r": NODE_R * 0.6, "max_r": NODE_R * 2.1, "life": 0.44, "max_life": 0.44, "c": col})
	for i in 10:
		var a: float = float(i) * TAU / 10.0 + _rng.randf_range(-0.18, 0.18)
		var spd: float = _rng.randf_range(42.0, 92.0)
		_clicks_fx.append({
			"kind": "spark", "x": p.x, "y": p.y,
			"vx": cos(a) * spd, "vy": sin(a) * spd,
			"r": _rng.randf_range(2.2, 4.0),
			"life": _rng.randf_range(0.32, 0.52), "max_life": 0.52,
			"c": col if (i % 2 == 0) else Color("#fff8d6"),
		})

func get_node_y(level_id: int) -> float:
	var idx: int = clampi(level_id - 1, 0, _node_pos.size() - 1)
	return _node_pos[idx].y

func _level_at_y(wy: float) -> int:
	return clampi(int(round((MAP_H - BOT_MARGIN - wy) / STEP_Y)) + 1, 1, CampaignData.MAX_LEVEL)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_pulse_t += dt

	var view_lv: int = _level_at_y(scroll_offset_y + 340.0)
	var biome_id: String = str(CampaignData.BIOMES[clampi((view_lv - 1) / 20, 0, 4)]["id"])
	if biome_id != _last_biome:
		_last_biome = biome_id
		biome_changed.emit(biome_id)

	var first_i: int = maxi(0, _level_at_y(scroll_offset_y + 820.0) - 2)
	var last_i: int = mini(_node_pos.size() - 1, _level_at_y(scroll_offset_y - 100.0) + 1)
	for i in range(first_i, last_i + 1):
		var lv: int = i + 1
		var target_sc: float = 1.0
		if lv == _hover_lv and campaign_data != null and lv <= campaign_data.unlocked_level:
			target_sc = 1.13
		elif lv == selected_level:
			target_sc = 1.06
		var sc: float = _node_sc[i]
		var vsc: float = _node_vsc[i]
		vsc += ((target_sc - sc) * 210.0 - vsc * 14.0) * dt
		_node_sc[i] = clampf(sc + vsc * dt, 0.78, 1.28)
		_node_vsc[i] = vsc

	if _hero_hopping:
		_hero_hop_t += dt * 3.0
		if _hero_hop_t >= 1.0:
			_hero_hop_t = 1.0
			_hero_hopping = false
			_hero_pos = _hero_to
			_hero_z = 0.0
			_hero_sx = 1.24
			_hero_sy = 0.78
			_clicks_fx.append({"kind": "ring", "x": _hero_pos.x, "y": _hero_pos.y + 4.0, "r": 6.0, "max_r": 28.0, "life": 0.34, "max_life": 0.34, "c": Color("#fff2a8")})
		else:
			var t: float = _hero_hop_t
			var ease_t: float = t * t * (3.0 - 2.0 * t)
			_hero_pos = _hero_from.lerp(_hero_to, ease_t)
			var dist: float = _hero_from.distance_to(_hero_to)
			var hop_h: float = clampf(26.0 + dist * 0.14, 26.0, 68.0)
			_hero_z = sin(t * PI) * hop_h
			_hero_sx = lerpf(0.84, 1.06, sin(t * PI))
			_hero_sy = lerpf(1.20, 0.94, sin(t * PI))
	else:
		_hero_sx = lerpf(_hero_sx, 1.0, minf(1.0, dt * 11.0))
		_hero_sy = lerpf(_hero_sy, 1.0, minf(1.0, dt * 11.0))
		_hero_z = sin(_pulse_t * 3.8) * 2.5

	if _hero_blink_dur > 0.0:
		_hero_blink_dur = maxf(0.0, _hero_blink_dur - dt)
	else:
		_hero_blink_t -= dt
		if _hero_blink_t <= 0.0:
			_hero_blink_dur = 0.12
			_hero_blink_t = _rng.randf_range(2.2, 4.8)

	var kept_fx: Array[Dictionary] = []
	for fx in _clicks_fx:
		fx["life"] = float(fx["life"]) - dt
		if float(fx["life"]) <= 0.0:
			continue
		if fx["kind"] == "ring":
			var p_r: float = 1.0 - float(fx["life"]) / float(fx["max_life"])
			fx["r"] = lerpf(NODE_R * 0.5, float(fx["max_r"]), 1.0 - pow(1.0 - p_r, 3.0))
		else:
			fx["x"] = float(fx["x"]) + float(fx["vx"]) * dt
			fx["y"] = float(fx["y"]) + float(fx["vy"]) * dt
			fx["vx"] = float(fx["vx"]) * pow(0.15, dt)
			fx["vy"] = float(fx["vy"]) * pow(0.15, dt) + 55.0 * dt
		kept_fx.append(fx)
	_clicks_fx = kept_fx

	queue_redraw()

func _find_level_at(pos: Vector2) -> int:
	var first_i: int = maxi(0, _level_at_y(pos.y + 42.0) - 2)
	var last_i: int = mini(_node_pos.size() - 1, _level_at_y(pos.y - 42.0) + 1)
	for i in range(first_i, last_i + 1):
		if pos.distance_to(_node_pos[i]) <= NODE_R + 10.0:
			return i + 1
	return 0

func _gui_input(event: InputEvent) -> void:
	if campaign_data == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			var dy: float = mm.position.y - _last_drag_y
			_last_drag_y = mm.position.y
			if mm.position.distance_to(_drag_start) > 7.0:
				_drag_moved = true
			if _drag_moved:
				drag_scroll.emit(-dy)
				accept_event()
		else:
			var h: int = _find_level_at(mm.position)
			if h != _hover_lv:
				_hover_lv = h
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (h > 0 and h <= campaign_data.unlocked_level) else Control.CURSOR_ARROW
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_start = mb.position
				_last_drag_y = mb.position.y
			else:
				if _dragging and not _drag_moved:
					_try_click_level(mb.position)
				_dragging = false
				_drag_moved = false
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_dragging = true
			_drag_moved = false
			_drag_start = st.position
			_last_drag_y = st.position.y
		else:
			if _dragging and not _drag_moved:
				_try_click_level(st.position)
			_dragging = false
			_drag_moved = false
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _dragging:
			var dy: float = sd.position.y - _last_drag_y
			_last_drag_y = sd.position.y
			if sd.position.distance_to(_drag_start) > 7.0:
				_drag_moved = true
			if _drag_moved:
				drag_scroll.emit(-dy)
				accept_event()

func _try_click_level(pos: Vector2) -> void:
	var lv: int = _find_level_at(pos)
	if lv <= 0:
		return
	if lv <= campaign_data.unlocked_level:
		hop_hero_to(lv)
		spawn_burst_at_level(lv, Color("#ffe04a"))
		Sfx.deploy(clampi(lv - 1, 0, 4))
		level_selected.emit(lv)
	else:
		_node_vsc[lv - 1] = -2.2
		spawn_burst_at_level(lv, Color("#8aa399"))
		Sfx.tone(170.0, 0.09, "sawtooth", 0.03, -45.0)

func _ensure_bg_tex() -> void:
	if _bg_load_tried:
		return
	_bg_load_tried = true
	if ResourceLoader.exists("res://campaign_map_bg.png"):
		_bg_tex = load("res://campaign_map_bg.png")

func _draw() -> void:
	_ensure_bg_tex()
	var view_top: float = scroll_offset_y - 120.0
	var view_bot: float = scroll_offset_y + 860.0

	# 1. Right-side-up tiled painted world background + soft horizon mist seam + biome atmosphere wash!
	var first_tile: int = maxi(0, int(floor(view_top / TILE_H)))
	var last_tile: int = int(ceil(view_bot / TILE_H))
	for ti in range(first_tile, last_tile + 1):
		var ty: float = float(ti) * TILE_H
		if ty > MAP_H:
			break
		var mid_lv: int = _level_at_y(ty + TILE_H * 0.5)
		var b_idx: int = clampi((mid_lv - 1) / 20, 0, 4)
		var biome_tint: Color = CampaignData.BIOMES[b_idx]["tint"]
		if _bg_tex != null:
			draw_texture_rect(_bg_tex, Rect2(0, ty, MAP_W, TILE_H + 1.0), false, biome_tint)
		else:
			draw_rect(Rect2(0, ty, MAP_W, TILE_H), Color("#26592d"))
		# Distinct chapter atmosphere wash (so Obsidian & Celestial chapters feel epic!)
		if b_idx == 1:
			draw_rect(Rect2(0, ty, MAP_W, TILE_H + 1.0), Color(0.05, 0.35, 0.45, 0.14))
		elif b_idx == 2:
			draw_rect(Rect2(0, ty, MAP_W, TILE_H + 1.0), Color(0.85, 0.55, 0.08, 0.14))
		elif b_idx == 3:
			draw_rect(Rect2(0, ty, MAP_W, TILE_H + 1.0), Color(0.32, 0.06, 0.42, 0.24))
		elif b_idx == 4:
			draw_rect(Rect2(0, ty, MAP_W, TILE_H + 1.0), Color(0.08, 0.14, 0.46, 0.28))
		# Silky smooth gradient cloud/fog transition band bridging tile joins
		if ti > 0 and _seam_tex != null:
			var seam_col: Color = Color("#243f31") if b_idx <= 1 else (Color("#452735") if b_idx == 3 else (Color("#1d2b57") if b_idx == 4 else Color("#59401f")))
			draw_texture_rect(_seam_tex, Rect2(0.0, ty - 68.0, MAP_W, 136.0), false, seam_col)

	# Subtle animated atmospheric sparkles across the visible band
	for si in 14:
		var sx: float = fposmod(float(si) * 97.3 + sin(_pulse_t * 0.7 + float(si)) * 18.0, MAP_W - 24.0) + 12.0
		var sy: float = scroll_offset_y + fposmod(float(si) * 143.7 - _pulse_t * (12.0 + float(si % 4) * 5.0), 760.0)
		var tw: float = maxf(0.0, sin(_pulse_t * 2.4 + float(si) * 1.5))
		if tw > 0.2:
			DrawUtil.oval(self, sx, sy, 2.5 * tw, 2.5 * tw, Color(1.0, 0.96, 0.76, tw * 0.7), 8)

	# Determine visible node range (super fast 60 FPS for 100 levels!)
	var first_i: int = maxi(0, _level_at_y(view_bot) - 2)
	var last_i: int = mini(_node_pos.size() - 1, _level_at_y(view_top) + 1)
	var unlocked: int = campaign_data.unlocked_level if campaign_data != null else 1

	# 2. Stepping-stone road connecting visible nodes
	for i in range(first_i, mini(last_i, _node_pos.size() - 2) + 1):
		var p0: Vector2 = _node_pos[i]
		var p1: Vector2 = _node_pos[i + 1]
		var bend: float = 18.0 if (i % 2 == 0) else -18.0
		var ctrl := Vector2((p0.x + p1.x) * 0.5 + bend, (p0.y + p1.y) * 0.5)
		var cleared_edge: bool = (i + 2) <= unlocked
		var ribbon_pts := PackedVector2Array()
		for s in 9:
			var t: float = float(s) / 8.0
			var inv: float = 1.0 - t
			ribbon_pts.append(p0 * (inv * inv) + ctrl * (2.0 * inv * t) + p1 * (t * t))
		draw_polyline(ribbon_pts, Color(0.06, 0.12, 0.05, 0.30), 13.0, true)
		for s in range(1, 4):
			var t: float = float(s) / 4.0
			var inv: float = 1.0 - t
			var pt: Vector2 = p0 * (inv * inv) + ctrl * (2.0 * inv * t) + p1 * (t * t)
			if cleared_edge:
				var wave: float = 0.5 + 0.5 * sin(_pulse_t * 4.5 - (float(i) * 1.1 + t * 2.5))
				DrawUtil.oval(self, pt.x, pt.y + 1.4, 5.0, 4.0, Color(0.38, 0.22, 0.03, 0.72), 10)
				DrawUtil.oval(self, pt.x, pt.y, 4.4 + wave * 0.8, 3.6 + wave * 0.6, Color("#ffd447").lerp(Color("#fff8b8"), wave * 0.65), 10)
			else:
				DrawUtil.oval(self, pt.x, pt.y + 1.2, 4.4, 3.4, Color(0.08, 0.14, 0.10, 0.52), 10)
				DrawUtil.oval(self, pt.x, pt.y, 3.8, 2.9, Color(0.95, 0.94, 0.86, 0.55), 10)

	# 3. Chapter Banners at Lv 1, 21, 41, 61, 81
	for b in CampaignData.BIOMES:
		var start_lv: int = int(b["start"])
		var by: float = _node_pos[start_lv - 1].y + 38.0
		if by < view_top - 40.0 or by > view_bot + 40.0:
			continue
		var t_col: Color = b["tag_col"]
		var bg_col: Color = b["bg_col"]
		var bw: float = 210.0
		DrawUtil.round_rect(self, Rect2(MAP_W * 0.5 - bw * 0.5, by - 12.0, bw, 24.0), 12.0, Color(bg_col.r, bg_col.g, bg_col.b, 0.90), t_col, 1.8)
		DrawUtil.text_mid(self, "CH %d • %s" % [((start_lv - 1) / 20) + 1, str(b["name"])], MAP_W * 0.5, by, 10, t_col)

	# 4. Glossy 3D-Extruded Medallions
	for i in range(first_i, last_i + 1):
		var lv: int = i + 1
		var p: Vector2 = _node_pos[i]
		var def: Dictionary = CampaignData.LEVELS[i]
		var is_unlocked: bool = lv <= unlocked
		var is_current: bool = lv == unlocked
		var is_selected: bool = lv == selected_level and is_unlocked
		var lv_stars: int = campaign_data.get_stars(lv) if campaign_data != null else 0
		var is_boss: bool = bool(def.get("is_boss", false))
		var is_mini: bool = bool(def.get("is_mini_boss", false))

		var pulse: float = sin(_pulse_t * 5.0) if is_current else 0.0
		var size_m: float = 1.22 if is_boss else (1.10 if is_mini else 1.0)
		var rad: float = NODE_R * size_m * _node_sc[i] + (pulse * 0.9 if is_current else 0.0)

		if is_current:
			draw_arc(p, rad + 6.0 + pulse * 3.5, 0.0, TAU, 32, Color(1.0, 0.88, 0.28, 0.58 + 0.3 * pulse), 3.4, true)
		if is_selected:
			draw_arc(p, rad + 4.5, 0.0, TAU, 32, Color("#fff8d6"), 2.8, true)

		DrawUtil.oval(self, p.x, p.y + 8.5, rad * 1.02, rad * 0.62, Color(0, 0, 0, 0.42), 20)

		var top_col: Color = Color("#4f665f")
		var side_col: Color = Color("#24332e")
		var rim_col: Color = Color("#8aa399")
		var inner_hi: Color = Color(1, 1, 1, 0.16)
		if is_unlocked:
			if lv_stars >= 3:
				top_col = Color("#ffbd24")
				side_col = Color("#a86200")
				rim_col = Color("#fff3a8")
				inner_hi = Color(1, 1, 1, 0.46)
			elif lv_stars > 0:
				top_col = Color("#2fc965")
				side_col = Color("#136b32")
				rim_col = Color("#d8ff99")
				inner_hi = Color(1, 1, 1, 0.38)
			elif is_boss:
				top_col = Color("#f04d3a")
				side_col = Color("#8c1e12")
				rim_col = Color("#ffd566")
				inner_hi = Color(1, 1, 1, 0.38)
			elif is_mini:
				top_col = Color("#a845f5")
				side_col = Color("#571c8a")
				rim_col = Color("#f0ccff")
				inner_hi = Color(1, 1, 1, 0.38)
			else:
				top_col = Color("#36a6f5")
				side_col = Color("#13518f")
				rim_col = Color("#c8ecff")
				inner_hi = Color(1, 1, 1, 0.42)

		DrawUtil.oval(self, p.x, p.y + 4.5, rad + 1.0, rad * 0.92, side_col, 24)
		DrawUtil.oval(self, p.x, p.y, rad + 1.2, rad * 0.94, rim_col, 24)
		DrawUtil.oval(self, p.x, p.y, rad - 2.2, (rad - 2.2) * 0.92, top_col, 24)
		DrawUtil.oval(self, p.x, p.y - rad * 0.32, rad * 0.62, rad * 0.30, inner_hi, 16)

		if lv_stars >= 3 or lv == 100:
			var glint_t: float = fposmod(_pulse_t * 0.45 + float(i) * 0.27, 1.0)
			if glint_t < 0.28:
				var gp: float = sin((glint_t / 0.28) * PI)
				DrawUtil.draw_sparkle(self, p.x - rad * 0.35 + glint_t * rad * 2.2, p.y - rad * 0.32, 6.0 * gp, Color(1.0, 1.0, 0.92, 0.9 * gp))

		if is_boss:
			var c_bob: float = sin(_pulse_t * 3.0 + float(i)) * 1.5
			DrawUtil.draw_crown(self, p.x, p.y - rad + 4.0 + c_bob, 0.88 if lv == 100 else 0.72, Color("#ffd53d"))

		if is_unlocked:
			var f_sz: int = 13 if lv >= 100 else (15 if is_boss else 14)
			DrawUtil.text_mid(self, str(lv), p.x + 1.0, p.y + 1.5, f_sz, Color(0, 0, 0, 0.45))
			DrawUtil.text_mid(self, str(lv), p.x, p.y, f_sz, Color("#fffdf5"))
		else:
			DrawUtil.draw_padlock(self, p.x, p.y, 8.8, Color("#d4e3dc"))

		# Crate reward badge on Mini-Boss & Chapter Boss nodes!
		var rc: String = str(def.get("reward_crate", ""))
		if rc == "epic" or rc == "legendary":
			var r_col: Color = CampaignData.RARITY_COLOR[rc]
			var bx: float = p.x + rad * 0.80
			var by: float = p.y - rad * 0.56
			DrawUtil.round_rect(self, Rect2(bx - 7.5, by - 6.0, 15.0, 12.0), 3.0, r_col, Color("#fff5b8"), 1.2)
			draw_rect(Rect2(bx - 1.5, by - 6.0, 3.0, 12.0), Color("#fff5b8"))
		elif int(def.get("gift_tier", 0)) > 0:
			var sc_c: Color = CampaignData.ARMOR_TIERS[clampi(int(def["gift_tier"]), 0, 6)]["color"]
			var bx2: float = p.x + rad * 0.78
			var by2: float = p.y - rad * 0.62
			DrawUtil.draw_shield_icon(self, bx2, by2, 7.6, Color("#13261b"), sc_c)

		if is_unlocked:
			for si in 3:
				var sx: float = p.x + float(si - 1) * 13.0
				var sy: float = p.y + rad + (10.0 if si == 1 else 7.8)
				var filled: bool = (si < lv_stars)
				DrawUtil.draw_star(self, sx, sy + 1.0, 6.2, 2.7, Color(0.05, 0.09, 0.06, 0.85))
				DrawUtil.draw_star(self, sx, sy, 5.0, 2.2, Color("#ffd633") if filled else Color(0.28, 0.38, 0.32, 0.9))

	# 5. Click FX
	for fx in _clicks_fx:
		var a: float = maxf(0.0, float(fx["life"]) / float(fx["max_life"]))
		var fc: Color = fx["c"]
		if fx["kind"] == "ring":
			draw_arc(Vector2(float(fx["x"]), float(fx["y"])), float(fx["r"]), 0.0, TAU, 24, Color(fc.r, fc.g, fc.b, a * 0.85), 3.0, true)
		else:
			DrawUtil.oval(self, float(fx["x"]), float(fx["y"]), float(fx["r"]) * a, float(fx["r"]) * a, Color(fc.r, fc.g, fc.b, a), 8)

	# 6. Dynamic Armored Lion Hero Avatar perched on your selected level!
	if _hero_pos.y >= view_top - 60.0 and _hero_pos.y <= view_bot + 60.0:
		var hero_tier: int = campaign_data.get_tier("lion") if campaign_data != null else 0
		var h_x: float = _hero_pos.x
		var h_ground_y: float = _hero_pos.y - NODE_R - 14.0
		var h_y: float = h_ground_y - _hero_z
		var sh_s: float = clampf(1.0 - _hero_z / 120.0, 0.45, 1.0)
		DrawUtil.oval(self, h_x, h_ground_y + 12.0, 12.0 * sh_s, 4.5 * sh_s, Color(0, 0, 0, 0.35 * sh_s), 14)
		if not _hero_hopping:
			DrawUtil.draw_chevron(self, h_x, h_ground_y + 11.0, 5.5, true, Color("#ffe04a"))
		var hero_anim: Dictionary = {
			"sx": _hero_sx, "sy": _hero_sy,
			"walk_phase": _pulse_t * (6.5 if _hero_hopping else 1.8),
			"vel_norm": 1.0 if _hero_hopping else 0.0,
			"tail_sway": sin(_pulse_t * 3.2) * 4.5,
			"breath": sin(_pulse_t * 3.4) * 0.035,
			"blink": _hero_blink_dur > 0.0,
			"rot": sin(_pulse_t * 2.5) * 0.04 if not _hero_hopping else _hero_facing * 0.14,
		}
		AnimalRenderer.draw_animal(self, "lion", h_x, h_y, 16.5, 0, false, 1 if hero_tier >= 3 else 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, hero_anim, hero_tier)
