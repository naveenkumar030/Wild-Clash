class_name DrawUtil
extends RefCounted

static var _round_rect_cache: Dictionary = {}
const MAX_RR_CACHE: int = 128

static func clear_cache() -> void:
	_round_rect_cache.clear()

static func font() -> Font:
	return ThemeDB.fallback_font

static func oval(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, color: Color, segments: int = 28) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in segments:
		var a: float = float(i) * TAU / float(segments)
		pts[i] = Vector2(cx + cos(a) * rx, cy + sin(a) * ry)
	ci.draw_colored_polygon(pts, color)
	if color.a >= 0.9:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		ci.draw_polyline(closed, color, 1.1, true)

static func oval_stroke(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, color: Color, width: float = 2.0, segments: int = 28) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var pts := PackedVector2Array()
	pts.resize(segments + 1)
	for i in segments + 1:
		var a: float = float(i) * TAU / float(segments)
		pts[i] = Vector2(cx + cos(a) * rx, cy + sin(a) * ry)
	ci.draw_polyline(pts, color, width, true)

static func tri(ci: CanvasItem, color: Color, p1: Vector2, p2: Vector2, p3: Vector2) -> void:
	var pts := PackedVector2Array([p1, p2, p3])
	ci.draw_colored_polygon(pts, color)

static func round_rect(
	ci: CanvasItem,
	rect: Rect2,
	radius: float,
	fill_color: Color,
	border_color: Color = Color(0, 0, 0, 0),
	border_width: float = 0.0
) -> void:
	var r: int = maxi(0, int(round(radius)))
	var bw: int = maxi(1, int(round(border_width))) if (border_width > 0.0 and border_color.a > 0.0) else 0
	var key: String = "%d|%d|%d|%d" % [fill_color.to_rgba32(), border_color.to_rgba32() if bw > 0 else 0, r, bw]
	var sb: StyleBoxFlat = _round_rect_cache.get(key, null)
	if sb == null:
		if _round_rect_cache.size() >= MAX_RR_CACHE:
			_round_rect_cache.clear()
		sb = StyleBoxFlat.new()
		sb.bg_color = fill_color
		sb.corner_radius_top_left = r
		sb.corner_radius_top_right = r
		sb.corner_radius_bottom_right = r
		sb.corner_radius_bottom_left = r
		sb.anti_aliasing = true
		if bw > 0:
			sb.border_width_left = bw
			sb.border_width_top = bw
			sb.border_width_right = bw
			sb.border_width_bottom = bw
			sb.border_color = border_color
		_round_rect_cache[key] = sb
	ci.draw_style_box(sb, rect)

static func dashed_arc(
	ci: CanvasItem,
	center: Vector2,
	radius: float,
	color: Color,
	width: float = 3.0,
	dash_rad: float = 0.36,
	gap_rad: float = 0.22,
	start_angle: float = 0.0
) -> void:
	var angle: float = start_angle
	var end_limit: float = start_angle + TAU
	while angle < end_limit:
		var seg_end: float = minf(angle + dash_rad, end_limit)
		ci.draw_arc(center, radius, angle, seg_end, 8, color, width, true)
		angle += dash_rad + gap_rad

static func text_mid(
	ci: CanvasItem,
	txt: String,
	x: float,
	y: float,
	size: int,
	color: Color = Color("#fff8e7"),
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> void:
	var f: Font = font()
	var s: int = maxi(6, size)
	var baseline: float = y + (f.get_ascent(s) - f.get_descent(s)) * 0.5
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		var box_w: float = maxf(200.0, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 24.0)
		ci.draw_string(f, Vector2(x - box_w * 0.5, baseline), txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, s, color)
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		var box_w: float = maxf(200.0, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 12.0)
		ci.draw_string(f, Vector2(x - box_w, baseline), txt, HORIZONTAL_ALIGNMENT_RIGHT, box_w, s, color)
	else:
		ci.draw_string(f, Vector2(x, baseline), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)

static func text_outline(
	ci: CanvasItem,
	txt: String,
	x: float,
	y: float,
	size: int,
	color: Color = Color("#fff8e7"),
	outline_color: Color = Color(0.0, 0.0, 0.0, 0.78),
	outline_size: int = 3,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> void:
	var f: Font = font()
	var s: int = maxi(6, size)
	var baseline: float = y + (f.get_ascent(s) - f.get_descent(s)) * 0.5
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		var box_w: float = maxf(200.0, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 24.0)
		ci.draw_string_outline(f, Vector2(x - box_w * 0.5, baseline), txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, s, outline_size, outline_color)
		ci.draw_string(f, Vector2(x - box_w * 0.5, baseline), txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, s, color)
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		var box_w: float = maxf(200.0, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 12.0)
		ci.draw_string_outline(f, Vector2(x - box_w, baseline), txt, HORIZONTAL_ALIGNMENT_RIGHT, box_w, s, outline_size, outline_color)
		ci.draw_string(f, Vector2(x - box_w, baseline), txt, HORIZONTAL_ALIGNMENT_RIGHT, box_w, s, color)
	else:
		ci.draw_string_outline(f, Vector2(x, baseline), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s, outline_size, outline_color)
		ci.draw_string(f, Vector2(x, baseline), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)

static func draw_star(ci: CanvasItem, cx: float, cy: float, outer_r: float, inner_r: float, color: Color, points: int = 5) -> void:
	if outer_r < 0.4 or inner_r < 0.2:
		return
	var poly := PackedVector2Array()
	var total: int = points * 2
	poly.resize(total)
	for i in total:
		var a: float = -PI * 0.5 + float(i) * PI / float(points)
		var rad: float = outer_r if (i % 2 == 0) else inner_r
		poly[i] = Vector2(cx + cos(a) * rad, cy + sin(a) * rad)
	ci.draw_colored_polygon(poly, color)

static func draw_sparkle(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	if r < 0.4:
		return
	var poly := PackedVector2Array([
		Vector2(cx, cy - r),
		Vector2(cx + r * 0.28, cy - r * 0.28),
		Vector2(cx + r, cy),
		Vector2(cx + r * 0.28, cy + r * 0.28),
		Vector2(cx, cy + r),
		Vector2(cx - r * 0.28, cy + r * 0.28),
		Vector2(cx - r, cy),
		Vector2(cx - r * 0.28, cy - r * 0.28),
	])
	ci.draw_colored_polygon(poly, color)

static func draw_crown(ci: CanvasItem, cx: float, cy: float, scale_f: float, color: Color = Color("#ffd53d")) -> void:
	var pts := PackedVector2Array([
		Vector2(cx - 10.0 * scale_f, cy),
		Vector2(cx - 12.0 * scale_f, cy - 10.0 * scale_f),
		Vector2(cx - 4.0 * scale_f, cy - 4.0 * scale_f),
		Vector2(cx, cy - 12.0 * scale_f),
		Vector2(cx + 4.0 * scale_f, cy - 4.0 * scale_f),
		Vector2(cx + 12.0 * scale_f, cy - 10.0 * scale_f),
		Vector2(cx + 10.0 * scale_f, cy),
	])
	ci.draw_colored_polygon(pts, color)

static func draw_heart(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	ci.draw_circle(Vector2(cx - r * 0.44, cy - r * 0.24), r * 0.5, color)
	ci.draw_circle(Vector2(cx + r * 0.44, cy - r * 0.24), r * 0.5, color)
	tri(ci, color, Vector2(cx - r * 0.9, cy - r * 0.08), Vector2(cx + r * 0.9, cy - r * 0.08), Vector2(cx, cy + r * 0.95))

static func draw_bolt(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	var pts := PackedVector2Array([
		Vector2(cx + r * 0.16, cy - r),
		Vector2(cx - r * 0.58, cy + r * 0.08),
		Vector2(cx + r * 0.04, cy + r * 0.08),
		Vector2(cx - r * 0.18, cy + r),
		Vector2(cx + r * 0.62, cy - r * 0.12),
		Vector2(cx - r * 0.04, cy - r * 0.12),
	])
	ci.draw_colored_polygon(pts, color)

static func draw_swap_icon(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	var w: float = maxf(1.8, r * 0.23)
	# Top arrow pointing right
	ci.draw_line(Vector2(cx - r * 0.85, cy - r * 0.36), Vector2(cx + r * 0.55, cy - r * 0.36), color, w, true)
	tri(ci, color, Vector2(cx + r * 0.38, cy - r * 0.78), Vector2(cx + r * 0.95, cy - r * 0.36), Vector2(cx + r * 0.38, cy + r * 0.06))
	# Bottom arrow pointing left
	ci.draw_line(Vector2(cx + r * 0.85, cy + r * 0.36), Vector2(cx - r * 0.55, cy + r * 0.36), color, w, true)
	tri(ci, color, Vector2(cx - r * 0.38, cy - r * 0.06), Vector2(cx - r * 0.95, cy + r * 0.36), Vector2(cx - r * 0.38, cy + r * 0.78))

static func draw_chevron(ci: CanvasItem, cx: float, cy: float, r: float, point_down: bool, color: Color) -> void:
	var s: float = 1.0 if point_down else -1.0
	tri(ci, color, Vector2(cx - r, cy - r * 0.55 * s), Vector2(cx + r, cy - r * 0.55 * s), Vector2(cx, cy + r * 0.7 * s))

static func draw_down_arrow(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	ci.draw_line(Vector2(cx, cy - r * 0.78), Vector2(cx, cy + r * 0.22), color, maxf(1.6, r * 0.35), true)
	tri(ci, color, Vector2(cx - r * 0.65, cy + r * 0.1), Vector2(cx + r * 0.65, cy + r * 0.1), Vector2(cx, cy + r * 0.82))

static func draw_shield_icon(ci: CanvasItem, cx: float, cy: float, r: float, fill_col: Color, border_col: Color = Color("#13241a")) -> void:
	var pts := PackedVector2Array([
		Vector2(cx, cy - r),
		Vector2(cx + r * 0.82, cy - r * 0.56),
		Vector2(cx + r * 0.68, cy + r * 0.28),
		Vector2(cx, cy + r),
		Vector2(cx - r * 0.68, cy + r * 0.28),
		Vector2(cx - r * 0.82, cy - r * 0.56),
	])
	ci.draw_colored_polygon(pts, fill_col)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, border_col, maxf(1.2, r * 0.18), true)

static func draw_padlock(ci: CanvasItem, cx: float, cy: float, r: float, color: Color) -> void:
	ci.draw_arc(Vector2(cx, cy - r * 0.22), r * 0.42, PI, TAU, 10, color, maxf(1.8, r * 0.22), true)
	round_rect(ci, Rect2(cx - r * 0.62, cy - r * 0.18, r * 1.24, r * 0.96), r * 0.2, color)
	oval(ci, cx, cy + r * 0.28, r * 0.16, r * 0.16, Color("#153123"), 8)

static func draw_coin_icon(ci: CanvasItem, cx: float, cy: float, r: float) -> void:
	oval(ci, cx, cy, r, r, Color("#ffc531"), 16)
	oval_stroke(ci, cx, cy, r * 0.72, r * 0.72, Color("#a87800"), maxf(1.2, r * 0.16), 14)
	oval(ci, cx - r * 0.22, cy - r * 0.22, r * 0.22, r * 0.14, Color(1.0, 0.98, 0.85, 0.75), 8)

static func draw_sit_icon(ci: CanvasItem, id: String, cx: float, cy: float, r: float) -> void:
	match id:
		"flood":
			var c := Color("#5ad6ff")
			for row in [-0.36, 0.05, 0.44]:
				var y: float = cy + r * row
				var pts := PackedVector2Array([
					Vector2(cx - r * 0.75, y),
					Vector2(cx - r * 0.32, y - r * 0.26),
					Vector2(cx + r * 0.18, y + r * 0.22),
					Vector2(cx + r * 0.75, y - r * 0.1),
				])
				ci.draw_polyline(pts, c, maxf(1.6, r * 0.2), true)
		"dust":
			var c := Color("#f0c678")
			ci.draw_line(Vector2(cx - r * 0.75, cy - r * 0.32), Vector2(cx + r * 0.65, cy - r * 0.32), c, maxf(1.5, r * 0.18), true)
			ci.draw_line(Vector2(cx - r * 0.5, cy + r * 0.08), Vector2(cx + r * 0.78, cy + r * 0.08), c, maxf(1.5, r * 0.18), true)
			ci.draw_line(Vector2(cx - r * 0.72, cy + r * 0.46), Vector2(cx + r * 0.35, cy + r * 0.46), c, maxf(1.5, r * 0.18), true)
			ci.draw_arc(Vector2(cx + r * 0.52, cy - r * 0.5), r * 0.2, -PI * 0.6, PI * 0.5, 8, c, maxf(1.4, r * 0.16), true)
		"grass":
			var c := Color("#53d977")
			ci.draw_line(Vector2(cx - r * 0.42, cy + r * 0.7), Vector2(cx - r * 0.65, cy - r * 0.4), c, maxf(1.8, r * 0.2), true)
			ci.draw_line(Vector2(cx, cy + r * 0.7), Vector2(cx + r * 0.05, cy - r * 0.72), c, maxf(1.8, r * 0.2), true)
			ci.draw_line(Vector2(cx + r * 0.42, cy + r * 0.7), Vector2(cx + r * 0.68, cy - r * 0.35), c, maxf(1.8, r * 0.2), true)
		"grazing":
			var c := Color("#9ee856")
			ci.draw_circle(Vector2(cx - r * 0.32, cy - r * 0.22), r * 0.32, c)
			ci.draw_circle(Vector2(cx + r * 0.32, cy - r * 0.22), r * 0.32, c)
			ci.draw_circle(Vector2(cx, cy - r * 0.5), r * 0.28, c)
			ci.draw_line(Vector2(cx, cy + r * 0.05), Vector2(cx, cy + r * 0.75), Color("#6ec232"), maxf(1.6, r * 0.18), true)
		"mud":
			oval(ci, cx, cy + r * 0.1, r * 0.75, r * 0.45, Color("#8f6037"))
			oval(ci, cx - r * 0.18, cy - r * 0.04, r * 0.22, r * 0.12, Color("#b88554"))
			ci.draw_circle(Vector2(cx + r * 0.35, cy + r * 0.15), r * 0.14, Color("#59391e"))
		"wild":
			var antler := Color("#ffe082")
			ci.draw_line(Vector2(cx - r * 0.25, cy - r * 0.1), Vector2(cx - r * 0.58, cy - r * 0.72), antler, maxf(1.5, r * 0.18), true)
			ci.draw_line(Vector2(cx + r * 0.25, cy - r * 0.1), Vector2(cx + r * 0.58, cy - r * 0.72), antler, maxf(1.5, r * 0.18), true)
			oval(ci, cx, cy + r * 0.2, r * 0.48, r * 0.46, Color("#c9884f"))
			ci.draw_circle(Vector2(cx, cy + r * 0.48), r * 0.12, Color("#3a2210"))
		"drought":
			var c := Color("#ffb142")
			ci.draw_circle(Vector2(cx, cy), r * 0.42, c)
			for i in 8:
				var a: float = float(i) * TAU / 8.0
				ci.draw_line(
					Vector2(cx + cos(a) * r * 0.58, cy + sin(a) * r * 0.58),
					Vector2(cx + cos(a) * r * 0.88, cy + sin(a) * r * 0.88),
					c, maxf(1.4, r * 0.16), true
				)

static func make_stylebox(
	bg: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 8,
	border_w: int = 0,
	pad_h: int = 8,
	pad_v: int = 4
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func make_radial_tex(center_color: Color, edge_color: Color, size: int = 128) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([center_color, edge_color])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
