class_name AnimalRenderer
extends RefCounted

const OUT: Color = Color("#2b1c10")

static var _sprite_cache: Dictionary = {}
static var _walk_frames: Dictionary = {}
static var _sprites_loaded: bool = false

const NEUTRAL_FRAME: Dictionary = {
	"eagle": 0,
}

static func _ensure_sprites_loaded() -> void:
	if _sprites_loaded:
		return
	_sprites_loaded = true
	for ak in ["lion", "tiger", "croc", "eagle", "rhino", "elephant", "sheep", "deer"]:
		var p: String = "res://sprites/%s.png" % ak
		if ResourceLoader.exists(p):
			var tx: Texture2D = load(p) as Texture2D
			if tx != null:
				_sprite_cache[ak] = tx
		var frames: Array[Texture2D] = []
		var all_found: bool = true
		for fi in 4:
			var fp: String = "res://sprites/%s_f%d.png" % [ak, fi]
			if ResourceLoader.exists(fp):
				var ftx: Texture2D = load(fp) as Texture2D
				if ftx != null:
					frames.append(ftx)
				else:
					all_found = false
					break
			else:
				all_found = false
				break
		if all_found and frames.size() == 4:
			_walk_frames[ak] = frames

static func _has_walk_cycle(k: String) -> bool:
	_ensure_sprites_loaded()
	return _walk_frames.has(k)

static func _get_sprite_frame(k: String, frame_idx: int) -> Texture2D:
	_ensure_sprites_loaded()
	if _walk_frames.has(k):
		var frames: Array = _walk_frames[k]
		return frames[posmod(frame_idx, frames.size())] as Texture2D
	return _sprite_cache.get(k, null) as Texture2D

const SPRITE_SZ: Dictionary = {
	"lion": 80.0,
	"tiger": 80.0,
	"croc": 78.0,
	"eagle": 88.0,
	"rhino": 72.0,
	"elephant": 76.0,
	"sheep": 66.0,
	"deer": 64.0,
}

const ARMOR_FIT: Dictionary = {
	"lion": Vector2(0.76, 0.90),
	"tiger": Vector2(0.74, 0.90),
	"croc": Vector2(0.78, 0.92),
	"eagle": Vector2(0.84, 0.90),
	"elephant": Vector2(0.92, 0.96),
	"rhino": Vector2(0.96, 0.98),
	"sheep": Vector2(0.96, 0.96),
	"deer": Vector2(0.88, 0.92),
}

static func draw_mut_badge(ci: CanvasItem, mut_id: String, x: float, y: float, badge_scale: float = 1.0, base_transform: Transform2D = Transform2D.IDENTITY) -> void:
	if mut_id.is_empty():
		return
	var col: Color = GameData.MUT_BADGE_COLOR.get(mut_id, Color.WHITE)
	var xf := base_transform * Transform2D(0.0, Vector2(x, y)).scaled_local(Vector2(badge_scale, badge_scale))
	ci.draw_set_transform_matrix(xf)

	DrawUtil.oval(ci, 0.0, 0.0, 8.2, 8.2, Color("#13241a"), 18)
	ci.draw_arc(Vector2.ZERO, 7.6, 0.0, TAU, 20, col, 1.8, true)

	match mut_id:
		"amphibious":
			var pts := PackedVector2Array([Vector2(0, -5), Vector2(2.6, -0.6), Vector2(3.4, 2.2), Vector2(0, 5), Vector2(-3.4, 2.2), Vector2(-2.6, -0.6)])
			ci.draw_colored_polygon(pts, col)
		"thickHide":
			var pts := PackedVector2Array([Vector2(0, -4.5), Vector2(4, -2), Vector2(3, 3), Vector2(0, 5), Vector2(-3, 3), Vector2(-4, -2)])
			ci.draw_colored_polygon(pts, col)
		"camo":
			var pts := PackedVector2Array()
			for i in 12:
				var a: float = float(i) * TAU / 12.0
				var lx: float = cos(a) * 2.8
				var ly: float = sin(a) * 5.0
				pts.append(Vector2(lx * 0.7071 - ly * 0.7071, lx * 0.7071 + ly * 0.7071))
			ci.draw_colored_polygon(pts, col)
		"thorny":
			DrawUtil.tri(ci, col, Vector2(0, -5), Vector2(2.5, 2), Vector2(-2.5, 2))
			DrawUtil.tri(ci, col, Vector2(-4.5, 3), Vector2(4.5, 3), Vector2(0, -1))
		"frenzied":
			var pts := PackedVector2Array([Vector2(1, -5), Vector2(-3, 0.5), Vector2(0.5, 0.5), Vector2(-1, 5), Vector2(3, -0.5), Vector2(-0.5, -0.5)])
			ci.draw_colored_polygon(pts, col)
	ci.draw_set_transform_matrix(base_transform)

static func _o_oval(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, fill: Color, outline: Color, ow: float = 2.0, segs: int = 18) -> void:
	DrawUtil.oval(ci, cx, cy, rx + ow, ry + ow, outline, segs)
	DrawUtil.oval(ci, cx, cy, rx, ry, fill, segs)

static func _o_tri(ci: CanvasItem, p1: Vector2, p2: Vector2, p3: Vector2, fill: Color, outline: Color, ow: float = 2.0) -> void:
	var pts := PackedVector2Array([p1, p2, p3])
	var closed := PackedVector2Array([p1, p2, p3, p1])
	ci.draw_polyline(closed, outline, ow * 1.9, true)
	ci.draw_colored_polygon(pts, fill)

static func _o_poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, outline: Color, ow: float = 1.6) -> void:
	if pts.size() < 3:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, outline, ow * 2.0, true)
	ci.draw_colored_polygon(pts, fill)

static func _draw_armor_under(ci: CanvasItem, tier: int, alpha: float, out_c: Color, tail_sway: float, walk_phase: float, has_anim: bool) -> void:
	if tier < 3:
		return
	var col_a := func(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * alpha)
	var sway: float = clampf(tail_sway * 0.55, -5.0, 5.0) + (sin(walk_phase * 2.0) * 1.8 if has_anim else 0.0)

	# Outer mystical aura rings / angelic back-wings (drawn under body for depth!)
	if tier == 4:
		ci.draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 32, col_a.call(Color(1.0, 0.84, 0.24, 0.52)), 2.4, true)
	elif tier == 5:
		ci.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, col_a.call(Color(0.76, 0.28, 1.0, 0.72)), 2.8, true)
		DrawUtil.dashed_arc(ci, Vector2.ZERO, 33.0, col_a.call(Color(0.95, 0.45, 1.0, 0.45)), 1.8, 0.35, 0.45, walk_phase * 0.12 if has_anim else 0.2)
	elif tier >= 6:
		# Celestial radiant astral halo + sweeping feathered energy wings!
		ci.draw_arc(Vector2.ZERO, 31.0, 0.0, TAU, 32, col_a.call(Color(0.42, 0.96, 1.0, 0.78)), 2.8, true)
		DrawUtil.dashed_arc(ci, Vector2.ZERO, 35.0, col_a.call(Color(1.0, 0.95, 0.62, 0.78)), 2.2, 0.44, 0.34, walk_phase * 0.14 if has_anim else 0.0)
		var wing_f: float = sin(walk_phase * 2.2) * 1.6 if has_anim else 0.0
		for s in [-1.0, 1.0]:
			var outer_w := PackedVector2Array([
				Vector2(14.0 * s, 2.0),
				Vector2(31.0 * s, -8.0 + wing_f),
				Vector2(36.0 * s, 2.0 + wing_f),
				Vector2(30.0 * s, 9.0 + wing_f),
				Vector2(33.0 * s, 16.0 + wing_f),
				Vector2(20.0 * s, 19.0),
				Vector2(12.0 * s, 12.0),
			])
			_o_poly(ci, outer_w, col_a.call(Color(0.42, 0.94, 1.0, 0.78)), out_c, 1.3)
			var inner_w := PackedVector2Array([
				Vector2(16.0 * s, 5.0),
				Vector2(28.0 * s, -1.0 + wing_f),
				Vector2(30.0 * s, 7.0 + wing_f),
				Vector2(21.0 * s, 14.0),
			])
			ci.draw_colored_polygon(inner_w, col_a.call(Color("#fff8c4")))

	# Flowing sculpted battle cape trailing behind (+Y)
	var cape_fill: Color = Color("#166e50")
	var cape_trim: Color = Color("#f0cf62")
	var cape_len: float = 28.0
	var cape_w: float = 14.5
	if tier == 4:
		cape_fill = Color("#9e1c26") # Regal crimson velvet
		cape_trim = Color("#ffd54f")
		cape_len = 31.0
		cape_w = 16.0
	elif tier == 5:
		cape_fill = Color("#240d36") # Shadow obsidian warlord cloak
		cape_trim = Color("#dc66ff")
		cape_len = 33.0
		cape_w = 17.5
	elif tier >= 6:
		cape_fill = Color("#124d78") # Astral starlight mantle
		cape_trim = Color("#7cf7ff")
		cape_len = 34.0
		cape_w = 17.5

	var cape_pts := PackedVector2Array([
		Vector2(-12.5, 10.0),
		Vector2(12.5, 10.0),
		Vector2(cape_w + sway, cape_len),
		Vector2(5.5 + sway, cape_len - (4.5 if tier == 5 else 2.5)),
		Vector2(sway, cape_len + (3.5 if tier >= 5 else 1.5)),
		Vector2(-5.5 + sway, cape_len - (4.5 if tier == 5 else 2.5)),
		Vector2(-cape_w + sway, cape_len),
	])
	_o_poly(ci, cape_pts, col_a.call(cape_fill), out_c, 1.5)
	# Trim hem line along bottom of cape
	var hem := PackedVector2Array([
		Vector2(-cape_w + sway + 1.5, cape_len - 2.0),
		Vector2(sway, cape_len - (1.0 if tier >= 5 else 2.5)),
		Vector2(cape_w + sway - 1.5, cape_len - 2.0),
	])
	ci.draw_polyline(hem, col_a.call(cape_trim), 2.3, true)

static func _draw_armor_over(ci: CanvasItem, tier: int, alpha: float, out_c: Color, walk_phase: float, has_anim: bool) -> void:
	if tier < 1:
		return
	var col_a := func(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * alpha)

	match tier:
		1:
			# TIER 1: Leather Scout Brigandine (stitched harness + brass buckle + compact shoulder guards)
			var l_main: Color = col_a.call(Color("#9e5a28"))
			var l_hi: Color = col_a.call(Color("#c47c3e"))
			var brass: Color = col_a.call(Color("#f2c252"))
			# Curved rear leather saddle-collar
			var col_pts := PackedVector2Array([
				Vector2(-15.5, 11.0), Vector2(-9.0, 17.5), Vector2(0.0, 20.5),
				Vector2(9.0, 17.5), Vector2(15.5, 11.0), Vector2(13.0, 17.0),
				Vector2(0.0, 24.5), Vector2(-13.0, 17.0),
			])
			_o_poly(ci, col_pts, l_main, out_c, 1.4)
			# Crossed stitch highlight & square brass buckle
			ci.draw_arc(Vector2(0.0, 5.0), 17.5, PI * 0.25, PI * 0.75, 12, l_hi, 1.8, true)
			_o_poly(ci, PackedVector2Array([Vector2(-4.0, 17.5), Vector2(4.0, 17.5), Vector2(4.0, 24.0), Vector2(-4.0, 24.0)]), brass, out_c, 1.1)
			DrawUtil.oval(ci, 0.0, 20.7, 1.6, 1.6, col_a.call(Color("#613614")), 6)
			# Compact rounded leather shoulder pads with twin brass studs
			for s in [-1.0, 1.0]:
				var pad := PackedVector2Array([
					Vector2(16.0 * s, -2.5),
					Vector2(23.0 * s, 1.0),
					Vector2(23.5 * s, 9.5),
					Vector2(17.5 * s, 14.0),
					Vector2(14.5 * s, 8.0),
				])
				_o_poly(ci, pad, l_main, out_c, 1.3)
				ci.draw_circle(Vector2(19.5 * s, 3.0), 1.6, brass)
				ci.draw_circle(Vector2(19.5 * s, 9.2), 1.6, brass)

		2:
			# TIER 2: Knight Iron Plate (2-tier overlapping steel pauldrons + specular glint + gorget!)
			var st_dk: Color = col_a.call(Color("#4c5d6b"))
			var st_mid: Color = col_a.call(Color("#8197a8"))
			var st_hi: Color = col_a.call(Color("#e6f2fa"))
			# Steel backplate gorget curving neatly behind shoulders
			var gorg := PackedVector2Array([
				Vector2(-16.5, 10.5), Vector2(-8.0, 16.5), Vector2(0.0, 18.5),
				Vector2(8.0, 16.5), Vector2(16.5, 10.5), Vector2(14.5, 19.0),
				Vector2(0.0, 25.5), Vector2(-14.5, 19.0),
			])
			_o_poly(ci, gorg, st_dk, out_c, 1.5)
			ci.draw_arc(Vector2(0.0, 6.0), 16.8, PI * 0.24, PI * 0.76, 12, st_hi, 1.8, true)
			ci.draw_circle(Vector2(0.0, 21.5), 2.1, st_hi)
			# Overlapping 2-tier sculpted steel knight pauldrons!
			for s in [-1.0, 1.0]:
				var lower_p := PackedVector2Array([
					Vector2(15.5 * s, 3.0), Vector2(24.5 * s, 5.0),
					Vector2(25.5 * s, 12.5), Vector2(18.5 * s, 17.5), Vector2(14.0 * s, 11.5),
				])
				_o_poly(ci, lower_p, st_dk, out_c, 1.3)
				var upper_p := PackedVector2Array([
					Vector2(14.0 * s, -4.5), Vector2(23.5 * s, -2.5),
					Vector2(26.2 * s, 4.5), Vector2(23.0 * s, 10.5), Vector2(14.5 * s, 7.0),
				])
				_o_poly(ci, upper_p, st_mid, out_c, 1.4)
				# Specular metal glint strip + steel rivets
				ci.draw_line(Vector2(17.5 * s, -1.5), Vector2(23.0 * s, 2.5), st_hi, 2.0, true)
				ci.draw_circle(Vector2(18.0 * s, 4.8), 1.4, st_hi)
				ci.draw_circle(Vector2(22.2 * s, 7.2), 1.4, st_hi)

		3:
			# TIER 3: Emerald Guard (sweeping leaf-blade pauldrons + gold filigree + faceted emerald core!)
			var em_dk: Color = col_a.call(Color("#0f543e"))
			var em_mid: Color = col_a.call(Color("#1f9c73"))
			var em_hi: Color = col_a.call(Color("#69ffcb"))
			var gold_t: Color = col_a.call(Color("#f0c954"))
			# Ornate emerald & gold collar plate
			var col_em := PackedVector2Array([
				Vector2(-17.0, 11.0), Vector2(-9.0, 17.0), Vector2(0.0, 19.0),
				Vector2(9.0, 17.0), Vector2(17.0, 11.0), Vector2(13.5, 20.0),
				Vector2(0.0, 26.5), Vector2(-13.5, 20.0),
			])
			_o_poly(ci, col_em, em_dk, out_c, 1.5)
			ci.draw_polyline(PackedVector2Array([Vector2(-13.0, 16.5), Vector2(0.0, 23.0), Vector2(13.0, 16.5)]), gold_t, 2.0, true)
			# Sweeping leaf-blade pauldrons!
			for s in [-1.0, 1.0]:
				var blade := PackedVector2Array([
					Vector2(14.5 * s, -5.0), Vector2(24.0 * s, -7.5),
					Vector2(27.5 * s, 1.5), Vector2(25.0 * s, 11.5),
					Vector2(18.0 * s, 18.0), Vector2(14.0 * s, 9.5),
				])
				_o_poly(ci, blade, em_mid, out_c, 1.4)
				var trim_b := PackedVector2Array([Vector2(16.0 * s, -3.5), Vector2(23.5 * s, -5.2), Vector2(25.2 * s, 2.0)])
				ci.draw_polyline(trim_b, gold_t, 1.9, true)
				ci.draw_line(Vector2(19.0 * s, 1.5), Vector2(22.5 * s, 10.5), em_hi, 1.8, true)
			# Faceted diamond emerald gem crest in gold bezel!
			_o_poly(ci, PackedVector2Array([Vector2(0, 14.5), Vector2(5.5, 20.5), Vector2(0, 27.0), Vector2(-5.5, 20.5)]), gold_t, out_c, 1.2)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, 16.6), Vector2(3.6, 20.5), Vector2(0, 24.8), Vector2(-3.6, 20.5)]), em_hi)

		4:
			# TIER 4: Royal Gold Paladin (feathered winged gold pauldrons + ruby collar + sculpted 3-spike crown!)
			var g_dk: Color = col_a.call(Color("#a86a07"))
			var g_mid: Color = col_a.call(Color("#f2b318"))
			var g_hi: Color = col_a.call(Color("#fff5b8"))
			var ruby: Color = col_a.call(Color("#ff3855"))
			# Winged golden paladin pauldrons!
			for s in [-1.0, 1.0]:
				var wing_p := PackedVector2Array([
					Vector2(14.0 * s, -5.5), Vector2(27.0 * s, -10.5),
					Vector2(26.0 * s, -3.5), Vector2(29.5 * s, 1.5),
					Vector2(25.5 * s, 7.0), Vector2(26.5 * s, 12.5),
					Vector2(17.5 * s, 18.0), Vector2(14.0 * s, 9.0),
				])
				_o_poly(ci, wing_p, g_mid, out_c, 1.4)
				ci.draw_line(Vector2(16.5 * s, -3.0), Vector2(25.0 * s, -7.2), g_hi, 2.0, true)
				ci.draw_line(Vector2(17.0 * s, 2.5), Vector2(26.8 * s, 2.0), g_dk, 1.5, true)
				ci.draw_circle(Vector2(19.2 * s, 8.8), 2.1, ruby)
			# Royal gold collar gorget + sculpted 3-spike crown crest at back (+Y)!
			var c_base := PackedVector2Array([
				Vector2(-15.5, 13.0), Vector2(-12.5, 22.0), Vector2(-5.5, 17.5),
				Vector2(0.0, 26.5), Vector2(5.5, 17.5), Vector2(12.5, 22.0),
				Vector2(15.5, 13.0), Vector2(11.0, 16.5), Vector2(0.0, 18.0), Vector2(-11.0, 16.5),
			])
			_o_poly(ci, c_base, g_mid, out_c, 1.4)
			ci.draw_line(Vector2(-10.0, 16.8), Vector2(10.0, 16.8), g_hi, 1.8, true)
			_o_oval(ci, 0.0, 19.6, 3.2, 3.2, ruby, out_c, 1.0, 8)
			DrawUtil.oval(ci, -0.9, 18.7, 1.0, 1.0, col_a.call(Color.WHITE), 6)

		5:
			# TIER 5: Obsidian Plate (jagged dragon-scale pauldrons + curved warlord horns + glowing magenta rune!)
			var ob_dk: Color = col_a.call(Color("#1d0e2e"))
			var ob_mid: Color = col_a.call(Color("#4c1c75"))
			var rune: Color = col_a.call(Color("#eb6bff"))
			var rune_hi: Color = col_a.call(Color("#ffd1ff"))
			# Spiked dark-amethyst collar
			var ob_col := PackedVector2Array([
				Vector2(-16.5, 11.5), Vector2(-10.0, 18.5), Vector2(-4.0, 16.5),
				Vector2(0.0, 26.0), Vector2(4.0, 16.5), Vector2(10.0, 18.5),
				Vector2(16.5, 11.5), Vector2(14.0, 21.0), Vector2(0.0, 28.0), Vector2(-14.0, 21.0),
			])
			_o_poly(ci, ob_col, ob_dk, out_c, 1.5)
			ci.draw_polyline(PackedVector2Array([Vector2(-12.5, 19.0), Vector2(0.0, 24.5), Vector2(12.5, 19.0)]), rune, 2.0, true)
			# Jagged horned dragon-scale pauldrons with curved warlord horns!
			for s in [-1.0, 1.0]:
				var d_horn := PackedVector2Array([
					Vector2(20.0 * s, -3.5), Vector2(28.5 * s, -15.5), Vector2(30.5 * s, -6.5), Vector2(24.5 * s, 2.5),
				])
				_o_poly(ci, d_horn, col_a.call(Color("#2a1240")), out_c, 1.3)
				ci.draw_line(Vector2(23.5 * s, -4.0), Vector2(28.0 * s, -13.0), rune, 1.6, true)
				var blade_o := PackedVector2Array([
					Vector2(14.5 * s, -4.5), Vector2(25.0 * s, -2.5),
					Vector2(29.0 * s, 6.0), Vector2(23.5 * s, 12.0),
					Vector2(24.5 * s, 18.5), Vector2(15.5 * s, 15.5), Vector2(14.0 * s, 6.0),
				])
				_o_poly(ci, blade_o, ob_mid, out_c, 1.4)
				ci.draw_line(Vector2(17.5 * s, 1.0), Vector2(25.5 * s, 6.0), rune, 2.0, true)
				ci.draw_line(Vector2(17.5 * s, 10.0), Vector2(22.0 * s, 15.5), rune, 1.5, true)
			# Pulsing amethyst crystal core
			var pulse_r: float = (1.0 + sin(walk_phase * 4.5) * 0.16) if has_anim else 1.0
			_o_poly(ci, PackedVector2Array([
				Vector2(0, 15.0 - 1.0 * pulse_r), Vector2(5.2 * pulse_r, 20.5),
				Vector2(0, 26.5 + 1.0 * pulse_r), Vector2(-5.2 * pulse_r, 20.5),
			]), rune, out_c, 1.1)
			DrawUtil.oval(ci, 0.0, 20.2, 2.0 * pulse_r, 2.6 * pulse_r, rune_hi, 8)

		_:
			# TIER 6: Celestial Crown (pearl-gold & cyan winged pauldrons + divine 5-point sun crown + orbiting stars!)
			var c_deep: Color = col_a.call(Color("#115982"))
			var c_cyan: Color = col_a.call(Color("#5ef2ff"))
			var c_gold: Color = col_a.call(Color("#ffcf3b"))
			var c_white: Color = col_a.call(Color("#fffbe0"))
			# Sculpted pearl-gold & cyan winged pauldrons
			for s in [-1.0, 1.0]:
				var cp := PackedVector2Array([
					Vector2(14.0 * s, -5.5), Vector2(26.5 * s, -11.5),
					Vector2(29.0 * s, -2.5), Vector2(26.0 * s, 5.5),
					Vector2(28.5 * s, 12.5), Vector2(18.0 * s, 18.5), Vector2(14.0 * s, 8.5),
				])
				_o_poly(ci, cp, c_deep, out_c, 1.4)
				ci.draw_polyline(PackedVector2Array([Vector2(16.0 * s, -4.0), Vector2(25.2 * s, -9.2), Vector2(27.0 * s, -2.0)]), c_gold, 2.4, true)
				ci.draw_line(Vector2(17.5 * s, 2.5), Vector2(25.0 * s, 5.0), c_cyan, 2.2, true)
				ci.draw_circle(Vector2(20.0 * s, 10.5), 2.4, c_gold)
				ci.draw_circle(Vector2(20.0 * s, 10.5), 1.3, c_white)
			# Grand 5-point Celestial Sun-Crown crest! (non-self-intersecting clean winding)
			var crown_p := PackedVector2Array([
				Vector2(-16.5, 13.0), Vector2(-15.0, 23.0), Vector2(-9.0, 17.8),
				Vector2(-5.5, 24.8), Vector2(-2.2, 18.2), Vector2(0.0, 27.2),
				Vector2(2.2, 18.2), Vector2(5.5, 24.8), Vector2(9.0, 17.8),
				Vector2(15.0, 23.0), Vector2(16.5, 13.0),
			])
			_o_poly(ci, crown_p, c_gold, out_c, 1.3)
			# Central blazing diamond star gem
			_o_poly(ci, PackedVector2Array([Vector2(0, 14.5), Vector2(5.8, 20.5), Vector2(0, 27.0), Vector2(-5.8, 20.5)]), c_cyan, out_c, 1.1)
			DrawUtil.draw_sparkle(ci, 0.0, 20.5, 4.4, c_white)
			# Twin orbiting celestial 4-point sparkles!
			var orb_a: float = (walk_phase * 0.85) if has_anim else 0.7
			for oi in 2:
				var oa: float = orb_a + float(oi) * PI
				var ox: float = cos(oa) * 34.5
				var oy: float = sin(oa) * 34.5
				DrawUtil.draw_sparkle(ci, ox, oy, 5.2, c_white if oi == 0 else c_cyan)

static func draw_animal(
	ci: CanvasItem,
	k: String,
	x: float,
	y: float,
	r: float,
	side: int,
	gold: bool,
	evo_stage: int = 0,
	mut_id: String = "",
	absorbed: Variant = null,
	flash: float = 0.0,
	alpha: float = 1.0,
	base_transform: Transform2D = Transform2D.IDENTITY,
	anim_state: Dictionary = {},
	armor_tier: int = 0,
	skin_id: String = "classic"
) -> void:
	var evo_scale: float = 1.22 if evo_stage == 2 else (1.11 if evo_stage == 1 else 1.0)
	var base_sc: float = (r / 26.0) * evo_scale
	var sx: float = float(anim_state.get("sx", 1.0))
	var sy: float = float(anim_state.get("sy", 1.0))
	var breath: float = float(anim_state.get("breath", 0.0))
	var dyn_rot: float = float(anim_state.get("rot", 0.0))
	var walk_phase: float = float(anim_state.get("walk_phase", 0.0))
	var vel_norm: float = float(anim_state.get("vel_norm", 0.0))
	var tail_sway: float = float(anim_state.get("tail_sway", 0.0))
	var chomp: float = float(anim_state.get("chomp", 0.0))
	var blink: bool = bool(anim_state.get("blink", false))
	var has_anim: bool = not anim_state.is_empty()

	# Multi-frame hand-animated walk/fly cycle selection (zero cardboard tilt/squash wobble!)
	var has_cycle: bool = _has_walk_cycle(k)
	var frame_idx: int = int(NEUTRAL_FRAME.get(k, 1))
	var amp: float = clampf(vel_norm, 0.0, 1.35)
	if has_anim and has_cycle:
		if k == "eagle":
			frame_idx = posmod(int(floor(walk_phase * 0.72)), 4)
		elif vel_norm >= 0.12:
			frame_idx = posmod(int(floor(walk_phase * 0.78)), 4)

	# Keep torso, head & armor rock-steady; apply only tiny natural vertical weight settle
	var g_x: float = 0.0
	var g_y: float = 0.0
	var g_rot: float = 0.0
	var g_sx: float = 1.0
	var g_sy: float = 1.0
	var flap_mul_x: float = 1.0
	var flap_mul_y: float = 1.0
	if has_anim:
		if has_cycle:
			match k:
				"eagle":
					g_y = sin(walk_phase * 0.72 * PI * 0.5) * -2.0 * maxf(0.45, minf(1.0, amp))
				"lion", "tiger", "sheep":
					if vel_norm >= 0.12 and (frame_idx % 2 == 1):
						g_y = -1.2 * minf(1.0, amp)
				"rhino", "elephant":
					if vel_norm >= 0.12:
						g_y = (0.8 if (frame_idx % 2 == 0) else -0.6) * minf(1.0, amp)
				"croc":
					g_y = 0.0
		elif k == "deer":
			# Clean prancing vertical lift (no cardboard tilt) while awaiting 4-frame sheet
			g_y = -absf(sin(walk_phase * 1.4)) * 3.4 * minf(1.0, amp)

	var rot: float = (PI if side == 1 else 0.0) + dyn_rot
	var ground_xf := base_transform * Transform2D(rot, Vector2(x, y)).scaled_local(Vector2(base_sc, base_sc))
	ci.draw_set_transform_matrix(ground_xf)

	var col_a := func(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * alpha)
	var out_c: Color = col_a.call(OUT)

	# 1. Grounded glowing Team Base Ring (stays firmly planted on the grass!)
	var team_col: Color = Color("#f0b53e") if side == -1 else (Color("#ff4f3d") if side == 1 else Color("#35a7ff"))
	var ring_fill: Color = Color(team_col.r, team_col.g, team_col.b, 0.24 * alpha)
	var hop_sh: float = clampf(1.0 - absf(g_y) / 28.0, 0.62, 1.0)
	DrawUtil.oval(ci, 0.0, 2.0, 27.0 * hop_sh, 27.0 * hop_sh, Color(0.0, 0.0, 0.0, 0.26 * alpha * hop_sh), 24)
	DrawUtil.oval(ci, 0.0, 0.0, 26.5, 26.5, ring_fill, 24)
	ci.draw_arc(Vector2.ZERO, 26.5, 0.0, TAU, 28, col_a.call(Color("#ffe25a") if gold else team_col), 3.2 if gold else 2.6, true)

	# Rigid torso transform for sprite, armor, and badges (subtle breathing only)
	var breath_amt: float = breath * 0.25 if has_cycle else breath * 0.45
	var body_local_xf := Transform2D(rot + g_rot, Vector2(x, y) + Vector2(g_x, g_y).rotated(rot) * base_sc).scaled_local(
		Vector2(base_sc * sx * g_sx * (1.0 + breath_amt), base_sc * sy * g_sy * (1.0 - breath_amt * 0.8))
	)
	var xf := base_transform * body_local_xf
	ci.draw_set_transform_matrix(xf)

	# Secondary Food-Chain Absorption aura
	if absorbed is Dictionary:
		var a_type: String = str(absorbed.get("type", ""))
		if a_type == "swift":
			ci.draw_arc(Vector2.ZERO, 30.5, 0.0, TAU, 28, col_a.call(Color(0.373, 0.922, 1.0, 0.85)), 3.2, true)
		else:
			DrawUtil.dashed_arc(ci, Vector2.ZERO, 30.5, col_a.call(Color(1.0, 0.98, 0.922, 0.9)), 3.2, 0.34, 0.2)

	# Permanent Thorny Mutation spikes
	if mut_id == "thorny":
		var sp_col: Color = col_a.call(Color("#c45cff"))
		for i in 8:
			var a: float = float(i) * TAU / 8.0
			ci.draw_set_transform_matrix(xf * Transform2D(a, Vector2.ZERO))
			_o_tri(ci, Vector2(-4.0, -23.0), Vector2(4.0, -23.0), Vector2(0.0, -33.0), sp_col, out_c, 1.3)
		ci.draw_set_transform_matrix(xf)

	# 1b. Layered Armor Under-Elements (flowing battle capes, aura halos, celestial energy wings!)
	var a_fit: Vector2 = ARMOR_FIT.get(k, Vector2.ONE)
	if armor_tier >= 3:
		ci.draw_set_transform_matrix(xf * Transform2D.IDENTITY.scaled_local(a_fit))
		_draw_armor_under(ci, armor_tier, alpha, out_c, tail_sway, walk_phase, has_anim)
		ci.draw_set_transform_matrix(xf)

	# 2. Studio-Illustrated Cel-Shaded Animal Sprite (4-frame walk/fly cycle with static fallback!)
	var sp_tex: Texture2D = _get_sprite_frame(k, frame_idx)
	if sp_tex != null:
		var sp_sz: float = float(SPRITE_SZ.get(k, 64.0))
		var chomp_y: float = (1.0 + chomp * 0.09) * flap_mul_y
		var flap_x: float = flap_mul_x * (1.0 - chomp * 0.04)
		var sw: float = sp_sz * flap_x
		var sh: float = sp_sz * chomp_y
		var skin_def: Dictionary = SkinRegistry.get_skin(skin_id) if skin_id != "classic" else {}
		var mod_c: Color = Color(0.76, 0.90, 0.65, alpha) if mut_id == "camo" else Color(1.0, 1.0, 1.0, alpha)
		if not skin_def.is_empty():
			var st: Color = skin_def["tint"]
			mod_c = Color(mod_c.r * st.r, mod_c.g * st.g, mod_c.b * st.b, mod_c.a)
			var sa: Color = skin_def["aura"]
			if sa.a > 0.01:
				DrawUtil.oval(ci, 0.0, 0.0, sw * 0.43, sh * 0.40, Color(sa.r, sa.g, sa.b, sa.a * 0.42 * alpha), 18)
				ci.draw_arc(Vector2.ZERO, sw * 0.39, 0.0, TAU, 20, Color(sa.r, sa.g, sa.b, sa.a * 0.85 * alpha), 2.0, true)
		# Soft depth shadow tracking hop height
		ci.draw_texture_rect(sp_tex, Rect2(-sw * 0.5 + 1.5, -sh * 0.5 + 3.0 + absf(g_y) * 0.55, sw, sh), false, Color(0.0, 0.0, 0.0, 0.22 * alpha * hop_sh))
		ci.draw_texture_rect(sp_tex, Rect2(-sw * 0.5, -sh * 0.5 - chomp * 2.0, sw, sh), false, mod_c)
		if not skin_def.is_empty() and str(skin_def.get("rarity", "")) == "legendary":
			var sac: Color = skin_def["accent"]
			DrawUtil.draw_sparkle(ci, -17.0, -14.0, 4.5, Color(sac.r, sac.g, sac.b, 0.9 * alpha))
			DrawUtil.draw_sparkle(ci, 18.0, 12.0, 3.8, Color(sac.r, sac.g, sac.b, 0.82 * alpha))
		# Sculpted layered battle armor plates fitted snugly to species shoulders & collar
		if armor_tier >= 1:
			ci.draw_set_transform_matrix(xf * Transform2D.IDENTITY.scaled_local(a_fit))
			_draw_armor_over(ci, armor_tier, alpha, out_c, walk_phase, has_anim)
			ci.draw_set_transform_matrix(xf)
		# Evolution badge (crown / star)
		if evo_stage == 2:
			DrawUtil.draw_crown(ci, 0.0, -28.0, 0.98, col_a.call(Color("#ffd53d")))
		elif evo_stage == 1:
			DrawUtil.draw_star(ci, 0.0, -30.0, 6.4, 2.8, col_a.call(Color("#ffe25a")))
		if flash > 0.0:
			var fa: float = minf(0.78, flash * 3.4) * alpha
			DrawUtil.oval(ci, 0.0, 0.0, 26.0, 26.0, Color(1.0, 1.0, 1.0, fa), 20)
		ci.draw_set_transform_matrix(base_transform)
		return

	# 2b. Vector fallback (if sprite PNG missing)
	var base_def: Dictionary = GameData.ANIMALS[k]
	var c_base: Color = Color("#6a8255") if mut_id == "camo" else base_def["c"]
	var c: Color = col_a.call(c_base)
	var step_l: float = sin(walk_phase * 2.8) * (3.5 * vel_norm) if has_anim else 0.0

	if k == "lion" or k == "tiger":
		var tx: float = clampf(tail_sway, -11.0, 11.0) + (sin(walk_phase * 2.2) * 3.5 if has_anim else 0.0)
		var t_col: Color = col_a.call(Color("#c47b16") if k == "lion" else Color("#e06818"))
		var t_pts := PackedVector2Array([Vector2(0, 16), Vector2(tx * 0.55, 25), Vector2(tx, 34 - vel_norm * 2.5)])
		ci.draw_polyline(t_pts, out_c, 6.8, true)
		ci.draw_polyline(t_pts, t_col, 3.6, true)
		if k == "lion":
			_o_oval(ci, tx, 35.0 - vel_norm * 2.5, 4.4, 5.2, col_a.call(Color("#7a370e")), out_c, 1.5, 10)
		else:
			DrawUtil.oval(ci, tx, 35.0 - vel_norm * 2.5, 2.8, 3.6, col_a.call(Color("#2b1c10")), 8)
	elif k == "croc":
		var c_sway: float = (sin(walk_phase * 1.8) * (4.0 + vel_norm * 4.5) + clampf(tail_sway * 0.65, -7.0, 7.0)) if has_anim else 0.0
		var tc: Color = col_a.call(Color("#367532") if evo_stage >= 1 else c_base)
		_o_tri(ci, Vector2(-8.5, 15.0), Vector2(8.5, 15.0), Vector2(c_sway, 37.0), tc, out_c, 1.7)
		# Dorsal tail ridge scutes
		for ri in 3:
			var f: float = float(ri + 1) / 4.0
			DrawUtil.oval(ci, c_sway * f, 15.0 + f * 18.0, 2.8 - f * 1.2, 2.5, col_a.call(Color("#1f4d1c")), 8)
	elif k == "deer":
		var td: float = sin(walk_phase * 3.2) * 2.0 if has_anim else 0.0
		_o_oval(ci, td, 20.0, 4.2, 5.2, col_a.call(Color("#fff5e3")), out_c, 1.5, 10)

	# 3. Detailed Multi-Part Cel-Shaded Species Art (facing straight UP!)
	var brow_angry: bool = false
	var ey: float = -4.5
	var ex: float = 6.2
	var iris_col: Color = Color("#1b130d")

	match k:
		"lion":
			brow_angry = true
			ey = -3.0
			ex = 5.6
			iris_col = Color("#2e1808")
			# Front muscular paws
			for s in [-1.0, 1.0]:
				_o_oval(ci, 13.0 * s, -11.5 + step_l * s, 5.2, 5.8, col_a.call(Color("#e8a83c")), out_c, 1.5, 12)
			# Body shoulders
			_o_oval(ci, 0.0, 8.0, 15.0, 14.0, col_a.call(Color("#de9428")), out_c, 1.8, 18)
			# Lush 12-point jagged Lion Mane!
			var mane_c: Color = col_a.call(Color("#b86b14") if evo_stage >= 2 else Color("#8f3f12"))
			var mane_hi: Color = col_a.call(Color("#e09822") if evo_stage >= 2 else Color("#bd5a1a"))
			var m_poly := PackedVector2Array()
			var m_out := PackedVector2Array()
			var m_pts: int = 24
			for i in m_pts:
				var a: float = float(i) * TAU / float(m_pts)
				var rad: float = (23.0 if evo_stage >= 1 else 21.0) if (i % 2 == 0) else 16.0
				var jit: float = (sin(walk_phase * 2.4 + float(i)) * 0.7) if has_anim else 0.0
				m_poly.append(Vector2(cos(a) * (rad + jit), -1.0 + sin(a) * (rad + jit)))
				m_out.append(Vector2(cos(a) * (rad + 2.0 + jit), -1.0 + sin(a) * (rad + 2.0 + jit)))
			ci.draw_colored_polygon(m_out, out_c)
			ci.draw_colored_polygon(m_poly, mane_c)
			DrawUtil.oval(ci, 0.0, -3.0, 15.5, 13.0, mane_hi, 18)
			# Rounded tuft ears
			for s in [-1.0, 1.0]:
				_o_oval(ci, 13.0 * s, -7.5, 4.6, 4.6, col_a.call(Color("#f0ad38")), out_c, 1.4, 10)
				DrawUtil.oval(ci, 13.0 * s, -7.2, 2.2, 2.2, col_a.call(Color("#5e2c10")), 8)
			# Sculpted golden Lion Face + sleek Muzzle
			_o_oval(ci, 0.0, -2.5 - chomp * 1.4, 13.5, 12.2, col_a.call(Color("#f4b641")), out_c, 1.6, 18)
			DrawUtil.oval(ci, 0.0, 1.8, 7.2, 4.2, col_a.call(Color(1.0, 0.90, 0.58, 0.36)), 12)
			# Soft cream muzzle puffs & dark nose tip (no heavy ring overlap!)
			for s in [-1.0, 1.0]:
				DrawUtil.oval(ci, 3.3 * s, -9.8 - chomp * 1.5, 3.6, 2.8, col_a.call(Color("#fff0c4")), 10)
			DrawUtil.tri(ci, col_a.call(Color("#3b1e0f")), Vector2(-3.2, -12.6 - chomp * 1.6), Vector2(3.2, -12.6 - chomp * 1.6), Vector2(0.0, -9.6 - chomp * 1.6))

		"tiger":
			brow_angry = true
			ey = -3.2
			ex = 5.8
			iris_col = Color("#183316")
			# Muscular front paws
			for s in [-1.0, 1.0]:
				_o_oval(ci, 13.5 * s, -11.5 + step_l * s, 5.0, 5.8, col_a.call(Color("#f07822")), out_c, 1.5, 12)
				ci.draw_line(Vector2(13.5 * s - 1.8, -14.5 + step_l * s), Vector2(13.5 * s + 1.8, -14.5 + step_l * s), out_c, 1.4, true)
			# Striped back body
			_o_oval(ci, 0.0, 7.0, 15.5, 15.0, col_a.call(Color("#eb6e1a")), out_c, 1.8, 20)
			var st_c: Color = col_a.call(Color("#2b180a"))
			for dy in [3.0, 9.5, 15.0]:
				for s in [-1.0, 1.0]:
					DrawUtil.tri(ci, st_c, Vector2(15.0 * s, dy - 2.0), Vector2(5.5 * s, dy), Vector2(15.0 * s, dy + 2.2))
			# Ears with white backs
			var ear_tw: float = sin(walk_phase * 3.0) * 1.0 if has_anim else 0.0
			for s in [-1.0, 1.0]:
				_o_oval(ci, (13.2 + ear_tw * 0.4) * s, -8.5, 4.8, 4.8, col_a.call(Color("#e86c1a")), out_c, 1.4, 10)
				DrawUtil.oval(ci, (13.2 + ear_tw * 0.4) * s, -8.5, 2.2, 2.2, col_a.call(Color("#fff3e0")), 8)
			# White cheek ruffs + bold Tiger head
			for s in [-1.0, 1.0]:
				_o_tri(ci, Vector2(11.0 * s, -9.0), Vector2(11.0 * s, 2.0), Vector2(21.0 * s, -3.5), col_a.call(Color("#fff4e3")), out_c, 1.4)
			_o_oval(ci, 0.0, -3.5 - chomp * 1.5, 14.6, 12.6, col_a.call(Color("#ff8224")), out_c, 1.7, 20)
			# Bold forehead stripes
			for s in [-1.0, 1.0]:
				DrawUtil.tri(ci, st_c, Vector2(13.5 * s, -2.5), Vector2(7.0 * s, -1.5), Vector2(12.5 * s, 0.5))
				DrawUtil.tri(ci, st_c, Vector2(12.0 * s, -8.5), Vector2(5.5 * s, -7.2), Vector2(11.0 * s, -5.5))
			DrawUtil.oval(ci, 0.0, 2.5, 4.6, 1.6, st_c, 8)
			# Soft muzzle & saber fangs
			DrawUtil.oval(ci, 0.0, -10.8 - chomp * 1.6, 5.8, 3.2, col_a.call(Color("#fff3e0")), 12)
			DrawUtil.tri(ci, col_a.call(Color("#c44a50")), Vector2(-3.0, -13.6 - chomp * 1.6), Vector2(3.0, -13.6 - chomp * 1.6), Vector2(0.0, -10.4 - chomp * 1.6))
			if evo_stage >= 2:
				for s in [-1.0, 1.0]:
					_o_tri(ci, Vector2(3.5 * s, -15.0 - chomp * 1.5), Vector2(6.5 * s, -15.0 - chomp * 1.5), Vector2(5.0 * s, -23.5 - chomp * 2.5), col_a.call(Color.WHITE), out_c, 1.1)

		"rhino":
			brow_angry = true
			ey = -7.0
			ex = 6.8
			# Heavy hoofed feet
			for s in [-1.0, 1.0]:
				_o_oval(ci, 13.5 * s, -10.5 + step_l * s, 5.4, 5.8, col_a.call(Color("#6b747c")), out_c, 1.6, 12)
			# Heavy armored hide plates
			var r_body: Color = col_a.call(Color("#67747f") if evo_stage >= 1 else Color("#7f8992"))
			var r_hi: Color = col_a.call(Color("#9aa8b4"))
			_o_oval(ci, 0.0, 7.0, 17.5, 16.0, r_body, out_c, 2.0, 20)
			DrawUtil.oval(ci, 0.0, 3.5, 12.5, 7.0, r_hi, 14)
			ci.draw_arc(Vector2(0.0, 6.0), 14.5, PI * 0.16, PI * 0.84, 14, out_c, 2.2, true)
			# Pointed thick ears
			for s in [-1.0, 1.0]:
				_o_tri(ci, Vector2(9.0 * s, -1.0), Vector2(16.0 * s, -4.0), Vector2(15.0 * s, 6.5), r_body, out_c, 1.6)
			# Broad chunky Rhino head
			_o_oval(ci, 0.0, -5.5 - chomp * 1.5, 14.0, 14.5, col_a.call(Color("#8c96a0")), out_c, 1.9, 18)
			DrawUtil.oval(ci, -2.5, -6.5, 6.5, 3.2, col_a.call(Color(1, 1, 1, 0.25)), 10)
			# Rear horn + BIG curved ivory front horn!
			var h_col: Color = col_a.call(Color("#d8e6f0") if evo_stage >= 1 else Color("#fff2d1"))
			_o_tri(ci, Vector2(-3.5, -10.5), Vector2(3.5, -10.5), Vector2(0.0, -17.5), col_a.call(Color("#e8dbc0")), out_c, 1.3)
			var h_tip: float = (-29.0 if evo_stage >= 1 else -24.5) - chomp * 2.5
			_o_tri(ci, Vector2(-5.5, -14.5 - chomp * 1.2), Vector2(5.5, -14.5 - chomp * 1.2), Vector2(0.0, h_tip), h_col, out_c, 1.6)

		"elephant":
			ey = -5.5
			ex = 6.2
			# Huge scalloped flapping ears with soft inner pink fold
			var ef: float = sin(walk_phase * 1.7) * 2.2 if has_anim else 0.0
			var e_col: Color = col_a.call(Color("#76869b"))
			var e_in: Color = col_a.call(Color("#b59aa8"))
			for s in [-1.0, 1.0]:
				_o_oval(ci, (17.5 + ef * 0.5) * s, -2.0 + ef * 0.3, 11.5 + ef * 0.4, 15.0, e_col, out_c, 1.9, 16)
				DrawUtil.oval(ci, (17.0 + ef * 0.5) * s, -2.0 + ef * 0.3, 7.0, 10.0, e_in, 12)
			# Mighty broad back & head
			var el_body: Color = col_a.call(Color("#7c624d") if evo_stage >= 1 else Color("#8f9cb0"))
			_o_oval(ci, 0.0, 6.5, 16.8, 16.5, el_body, out_c, 2.0, 20)
			DrawUtil.oval(ci, 0.0, 1.5, 11.5, 7.5, col_a.call(Color(1, 1, 1, 0.18)), 14)
			_o_oval(ci, 0.0, -4.5, 13.8, 13.0, col_a.call(Color("#9aa7ba")), out_c, 1.8, 18)
			# Twin gleaming curved ivory tusks!
			var t_len: float = -29.0 if evo_stage >= 1 else -22.5
			for s in [-1.0, 1.0]:
				_o_tri(ci, Vector2(6.5 * s, -10.5), Vector2(10.8 * s, -10.5), Vector2(11.5 * s, t_len), col_a.call(Color("#fff8e8")), out_c, 1.5)
			# Segmented curving Trunk with ridge creases
			var t_sway: float = (clampf(-tail_sway * 0.45, -4.5, 4.5) + sin(walk_phase * 1.5) * 1.8) if has_anim else 0.0
			_o_oval(ci, t_sway * 0.35, -13.5 - chomp * 1.2, 5.2, 7.5, col_a.call(Color("#92a0b5")), out_c, 1.7, 12)
			_o_oval(ci, t_sway * 0.85, -21.0 - chomp * 2.0, 4.2, 6.2, col_a.call(Color("#8896ab")), out_c, 1.5, 12)
			for ry in [-12.0, -16.5, -21.0]:
				ci.draw_line(Vector2(-3.2 + t_sway * 0.5, ry), Vector2(3.2 + t_sway * 0.5, ry), out_c, 1.3, true)

		"croc":
			brow_angry = true
			ey = -1.5
			ex = 7.4
			iris_col = Color("#ffcf33")
			var cr_c: Color = col_a.call(Color("#368a38") if evo_stage >= 1 else Color("#46a844"))
			var cr_dk: Color = col_a.call(Color("#245e25"))
			# 4 splayed clawed legs
			for s in [-1.0, 1.0]:
				_o_oval(ci, 14.5 * s, -6.5 + step_l * s, 5.5, 4.2, cr_c, out_c, 1.5, 10)
				_o_oval(ci, 14.5 * s, 9.5 - step_l * s, 5.8, 4.4, cr_c, out_c, 1.5, 10)
			# Broad scaly torso & ridged back scutes
			_o_oval(ci, 0.0, 6.0, 12.8, 16.0, cr_c, out_c, 1.9, 18)
			for sy_i in [-2.0, 4.5, 11.0]:
				DrawUtil.oval(ci, -4.5, sy_i, 2.5, 2.8, cr_dk, 8)
				DrawUtil.oval(ci, 0.0, sy_i - 1.0, 3.0, 3.2, cr_dk, 8)
				DrawUtil.oval(ci, 4.5, sy_i, 2.5, 2.8, cr_dk, 8)
			# Long tapered toothed Croc snout!
			var snout_y: float = -13.5 - chomp * 2.0
			_o_oval(ci, 0.0, snout_y, 8.8 + chomp * 0.8, 14.5, col_a.call(Color("#54bd51")), out_c, 1.9, 18)
			for s in [-1.0, 1.0]:
				for ti in 3:
					var ty: float = -7.5 - float(ti) * 5.2 - chomp * 1.4
					_o_tri(ci, Vector2(7.8 * s, ty), Vector2(7.8 * s, ty - 4.0), Vector2((12.4 + chomp * 1.6) * s, ty - 2.0), col_a.call(Color.WHITE), out_c, 1.0)
				DrawUtil.oval(ci, 3.2 * s, snout_y - 9.0, 1.6, 1.6, cr_dk, 8)
			# Raised brow ridge bumps
			for s in [-1.0, 1.0]:
				_o_oval(ci, ex * s, ey + 0.5, 5.2, 4.8, cr_c, out_c, 1.5, 10)

		"eagle":
			brow_angry = true
			ey = -5.5
			ex = 4.6
			iris_col = Color("#ffce2e")
			var flap: float = sin(walk_phase * 2.8) if has_anim else 0.0
			var w_c: Color = col_a.call(Color("#366294") if evo_stage >= 1 else Color("#6e4427"))
			var w_tip: Color = col_a.call(Color("#254569") if evo_stage >= 1 else Color("#4a2c17"))
			# Flared tail feathers
			_o_tri(ci, Vector2(-9.0, 11.0), Vector2(9.0, 11.0), Vector2(0.0, 26.0), w_tip, out_c, 1.6)
			# Wide articulated scalloped gliding wings!
			var wy: float = -3.0 + flap * 6.5
			for s in [-1.0, 1.0]:
				_o_tri(ci, Vector2(6.0 * s, -6.0), Vector2(6.0 * s, 9.0), Vector2((31.0 + flap * 4.0) * s, wy - 5.0), w_c, out_c, 1.8)
				_o_tri(ci, Vector2(16.0 * s, 0.0), Vector2(20.0 * s, 9.0), Vector2((29.0 + flap * 3.5) * s, wy + 5.0), w_tip, out_c, 1.4)
			# Wing shoulder coverts + white bald-eagle head ruff!
			_o_oval(ci, 0.0, 2.0, 13.0, 13.5, w_c, out_c, 1.8, 16)
			_o_oval(ci, 0.0, -4.5, 11.5, 10.5, col_a.call(Color("#faf4e8")), out_c, 1.7, 16)
			# Sharp hooked golden beak!
			_o_tri(ci, Vector2(-5.5, -10.5), Vector2(5.5, -10.5), Vector2(0.0, -24.5 - chomp * 2.0), col_a.call(Color("#ffca28")), out_c, 1.5)
			DrawUtil.tri(ci, col_a.call(Color("#e89a0c")), Vector2(-2.5, -12.0), Vector2(2.5, -12.0), Vector2(0.0, -21.0 - chomp * 2.0))

		"sheep":
			ey = -5.5
			ex = 4.2
			# Tiny dark hooves peeking forward
			for s in [-1.0, 1.0]:
				_o_oval(ci, 7.5 * s, -12.0 + step_l * s, 3.6, 4.4, col_a.call(Color("#38312c")), out_c, 1.3, 10)
			# Lush cloud-puffed shaded wool body!
			var wool_sh: Color = col_a.call(Color("#d8e0e6"))
			var wool_hi: Color = col_a.call(Color("#fffef8"))
			for i in 8:
				var a: float = float(i) * TAU / 8.0
				var jig: float = (sin(walk_phase * 2.8 + float(i) * 1.1) * 0.9) if has_anim else 0.0
				_o_oval(ci, cos(a) * (13.2 + jig), 2.5 + sin(a) * (12.8 + jig), 7.8, 7.8, wool_hi if sin(a) < 0.25 else wool_sh, out_c, 1.6, 10)
			DrawUtil.oval(ci, 0.0, 2.0, 14.5, 13.5, wool_hi, 16)
			DrawUtil.oval(ci, -3.5, -2.5, 6.5, 5.0, col_a.call(Color.WHITE), 12)
			# Floppy dark ears + adorable dark face
			for s in [-1.0, 1.0]:
				_o_oval(ci, 10.5 * s, -5.0, 4.2, 2.6, col_a.call(Color("#473d36")), out_c, 1.3, 10)
			_o_oval(ci, 0.0, -6.5, 8.8, 9.2, col_a.call(Color("#423833")), out_c, 1.6, 14)
			# Fluffy top wool tuft
			_o_oval(ci, 0.0, 0.5, 6.8, 4.2, wool_hi, out_c, 1.3, 10)
			# Cute tiny pink nose
			DrawUtil.oval(ci, 0.0, -12.5, 2.4, 1.6, col_a.call(Color("#e89aa4")), 8)
			if evo_stage >= 1:
				var hc: Color = col_a.call(Color("#c5d3de") if evo_stage >= 2 else Color("#ffd24d"))
				ci.draw_arc(Vector2(-10.5, -8.5), 7.0, 0.4, PI * 1.4, 12, out_c, 6.8, true)
				ci.draw_arc(Vector2(10.5, -8.5), 7.0, -PI * 0.4, PI * 0.6, 12, out_c, 6.8, true)
				ci.draw_arc(Vector2(-10.5, -8.5), 7.0, 0.4, PI * 1.4, 12, hc, 4.0, true)
				ci.draw_arc(Vector2(10.5, -8.5), 7.0, -PI * 0.4, PI * 0.6, 12, hc, 4.0, true)

		"deer":
			ey = -5.5
			ex = 5.0
			var ant_sw: float = sin(walk_phase * 2.4) * 1.2 if has_anim else 0.0
			var ant_c: Color = col_a.call(Color("#ffe26a") if evo_stage >= 2 else (Color("#f5b841") if evo_stage == 1 else Color("#664022")))
			var aw: float = 3.8 if evo_stage >= 1 else 3.2
			# Sculpted branching antlers!
			for s in [-1.0, 1.0]:
				var root := Vector2(6.5 * s, 2.5)
				var tip := Vector2((18.0 + ant_sw * 0.6) * s, 18.0)
				var tine := Vector2((21.0 + ant_sw) * s, 6.5)
				ci.draw_line(root, tip, out_c, aw + 2.8, true)
				ci.draw_line(Vector2(11.5 * s, 9.5), tine, out_c, aw + 2.0, true)
				ci.draw_line(root, tip, ant_c, aw, true)
				ci.draw_line(Vector2(11.5 * s, 9.5), tine, ant_c, aw * 0.8, true)
			# Graceful chestnut body with cream fawn spots!
			_o_oval(ci, 0.0, 7.5, 13.0, 15.0, col_a.call(Color("#b8753e")), out_c, 1.8, 18)
			for sp in [Vector2(-5.5, 5.5), Vector2(5.5, 5.5), Vector2(-4.0, 12.0), Vector2(4.0, 12.0), Vector2(0.0, 8.8)]:
				DrawUtil.oval(ci, sp.x, sp.y, 2.2, 2.2, col_a.call(Color("#f7e3c4")), 8)
			# Large pointed ears
			for s in [-1.0, 1.0]:
				_o_oval(ci, 11.5 * s, -4.5, 5.2, 3.0, col_a.call(Color("#c98249")), out_c, 1.4, 10)
				DrawUtil.oval(ci, 11.5 * s, -4.5, 2.8, 1.4, col_a.call(Color("#f2c8a2")), 8)
			# Sleek Deer head & cream snout
			_o_oval(ci, 0.0, -5.5, 9.8, 12.0, col_a.call(Color("#d1884b")), out_c, 1.7, 16)
			_o_oval(ci, 0.0, -14.2, 5.2, 4.2, col_a.call(Color("#f7e6cc")), out_c, 1.3, 10)
			DrawUtil.oval(ci, 0.0, -16.8, 2.8, 2.0, col_a.call(Color("#2b1c10")), 8)

	# 4. Expressive Eyes with Catchlights + Fierce Predator Brows!
	var sclera: Color = col_a.call(Color.WHITE)
	var pupil: Color = col_a.call(iris_col)
	if blink and has_anim:
		for s in [-1.0, 1.0]:
			ci.draw_line(Vector2(ex * s - 2.6, ey), Vector2(ex * s + 2.6, ey), out_c, 2.0, true)
	else:
		for s in [-1.0, 1.0]:
			_o_oval(ci, ex * s, ey, 2.6, 2.7, sclera, out_c, 0.9, 10)
			DrawUtil.oval(ci, ex * s - 0.2 * s, ey - 0.65 - chomp * 0.35, 1.55, 1.55, pupil, 8)
			DrawUtil.oval(ci, ex * s + 0.55 * s, ey - 1.2, 0.7, 0.7, col_a.call(Color.WHITE), 6)
			if brow_angry:
				# Crisp fierce brow sweeping cleanly behind the sclera without sleepy eyelids
				var inner_x: float = ex * s - 2.4 * s
				var outer_x: float = ex * s + 2.8 * s
				if side == 1:
					ci.draw_line(Vector2(inner_x, ey - 3.6), Vector2(outer_x, ey - 2.0), out_c, 1.9, true)
				else:
					ci.draw_line(Vector2(inner_x, ey - 2.6), Vector2(outer_x, ey - 4.0), out_c, 1.9, true)

	# 5. Sculpted Layered Battle Armor Plates (Tiers 1..6 framing shoulders & collar, zero face occlusion!)
	if armor_tier >= 1:
		_draw_armor_over(ci, armor_tier, alpha, out_c, walk_phase, has_anim)

	# 6. Evolution badge (crown / star)
	if evo_stage == 2:
		DrawUtil.draw_crown(ci, 0.0, -24.5, 0.95, col_a.call(Color("#ffd53d")))
	elif evo_stage == 1:
		DrawUtil.draw_star(ci, 0.0, -27.0, 6.2, 2.7, col_a.call(Color("#ffe25a")))

	if flash > 0.0:
		var fa: float = minf(0.72, flash * 3.2) * alpha
		DrawUtil.oval(ci, 0.0, 0.0, 26.0, 26.0, Color(1.0, 1.0, 1.0, fa), 22)

	ci.draw_set_transform_matrix(base_transform)
