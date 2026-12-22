class_name AnimalRenderer
extends RefCounted

static func draw_mut_badge(ci: CanvasItem, mut_id: String, x: float, y: float, badge_scale: float = 1.0, base_transform: Transform2D = Transform2D.IDENTITY) -> void:
	if mut_id.is_empty():
		return
	var col: Color = GameData.MUT_BADGE_COLOR.get(mut_id, Color.WHITE)
	var xf := base_transform * Transform2D(0.0, Vector2(x, y)).scaled_local(Vector2(badge_scale, badge_scale))
	ci.draw_set_transform_matrix(xf)

	DrawUtil.oval(ci, 0.0, 0.0, 8.0, 8.0, Color("#13241a"), 18)
	ci.draw_arc(Vector2.ZERO, 7.5, 0.0, TAU, 20, col, 1.8, true)

	match mut_id:
		"amphibious":
			var pts := PackedVector2Array([
				Vector2(0.0, -5.0),
				Vector2(2.6, -0.6),
				Vector2(3.4, 2.2),
				Vector2(0.0, 5.0),
				Vector2(-3.4, 2.2),
				Vector2(-2.6, -0.6),
			])
			ci.draw_colored_polygon(pts, col)
		"thickHide":
			var pts := PackedVector2Array([
				Vector2(0.0, -4.5),
				Vector2(4.0, -2.0),
				Vector2(3.0, 3.0),
				Vector2(0.0, 5.0),
				Vector2(-3.0, 3.0),
				Vector2(-4.0, -2.0),
			])
			ci.draw_colored_polygon(pts, col)
		"camo":
			var pts := PackedVector2Array()
			for i in 12:
				var a: float = float(i) * TAU / 12.0
				var lx: float = cos(a) * 2.8
				var ly: float = sin(a) * 5.0
				var rx: float = lx * 0.7071 - ly * 0.7071
				var ry: float = lx * 0.7071 + ly * 0.7071
				pts.append(Vector2(rx, ry))
			ci.draw_colored_polygon(pts, col)
		"thorny":
			DrawUtil.tri(ci, col, Vector2(0.0, -5.0), Vector2(2.5, 2.0), Vector2(-2.5, 2.0))
			DrawUtil.tri(ci, col, Vector2(-4.5, 3.0), Vector2(4.5, 3.0), Vector2(0.0, -1.0))
		"frenzied":
			var pts := PackedVector2Array([
				Vector2(1.0, -5.0),
				Vector2(-3.0, 0.5),
				Vector2(0.5, 0.5),
				Vector2(-1.0, 5.0),
				Vector2(3.0, -0.5),
				Vector2(-0.5, -0.5),
			])
			ci.draw_colored_polygon(pts, col)

	ci.draw_set_transform_matrix(base_transform)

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
	base_transform: Transform2D = Transform2D.IDENTITY
) -> void:
	var evo_scale: float = 1.24 if evo_stage == 2 else (1.12 if evo_stage == 1 else 1.0)
	var sc: float = (r / 26.0) * evo_scale
	var rot: float = PI if side == 1 else 0.0
	var local_xf := Transform2D(rot, Vector2(x, y)).scaled_local(Vector2(sc, sc))
	var xf := base_transform * local_xf
	ci.draw_set_transform_matrix(xf)

	var col_a := func(col: Color) -> Color:
		return Color(col.r, col.g, col.b, col.a * alpha)

	# Secondary Food-Chain Absorption aura
	if absorbed is Dictionary:
		var a_type: String = str(absorbed.get("type", ""))
		if a_type == "swift":
			ci.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, col_a.call(Color(0.373, 0.922, 1.0, 0.85)), 3.5, true)
		else:
			DrawUtil.dashed_arc(ci, Vector2.ZERO, 30.0, col_a.call(Color(1.0, 0.98, 0.922, 0.9)), 3.5, 0.34, 0.2)

	# Permanent Thorny Mutation spikes
	if mut_id == "thorny":
		var sp_col: Color = col_a.call(Color("#c45cff"))
		for i in 8:
			var a: float = float(i) * TAU / 8.0
			var spike_xf := xf * Transform2D(a, Vector2.ZERO)
			ci.draw_set_transform_matrix(spike_xf)
			DrawUtil.tri(ci, sp_col, Vector2(-4.0, -23.0), Vector2(4.0, -23.0), Vector2(0.0, -33.0))
		ci.draw_set_transform_matrix(xf)

	# Team disc base
	var disc_col: Color = Color("#e0a943") if side == -1 else (Color("#e8533f") if side == 1 else Color("#2f8fe0"))
	DrawUtil.oval(ci, 0.0, 0.0, 26.0, 26.0, col_a.call(disc_col), 28)
	if gold:
		ci.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 28, col_a.call(Color("#ffe25a")), 4.0, true)

	var base_def: Dictionary = GameData.ANIMALS[k]
	var c: Color = col_a.call(Color("#6a8255") if mut_id == "camo" else base_def["c"])

	match k:
		"lion":
			var mane_r: float = 24.0 if evo_stage >= 1 else 22.0
			var mane_c: Color = Color("#c47b16") if evo_stage >= 2 else Color("#a5541c")
			DrawUtil.oval(ci, 0.0, 0.0, mane_r, mane_r, col_a.call(mane_c), 24)
			DrawUtil.oval(ci, 0.0, 1.0, 15.0, 15.0, c, 20)
		"elephant":
			var ear_c: Color = col_a.call(Color("#7f8da0"))
			DrawUtil.oval(ci, -15.0, -2.0, 10.0, 14.0, ear_c, 18)
			DrawUtil.oval(ci, 15.0, -2.0, 10.0, 14.0, ear_c, 18)
			var body_c: Color = col_a.call(Color("#7c624d")) if evo_stage >= 1 else c
			DrawUtil.oval(ci, 0.0, -2.0, 14.0, 15.0, body_c, 20)
			DrawUtil.oval(ci, 0.0, -14.0, 5.0, 10.0, c, 14)
			var t_len: float = -27.0 if evo_stage >= 1 else -20.0
			var tusk_c: Color = col_a.call(Color.WHITE)
			DrawUtil.tri(ci, tusk_c, Vector2(-9.0, -9.0), Vector2(-4.0, -9.0), Vector2(-9.0, t_len))
			DrawUtil.tri(ci, tusk_c, Vector2(9.0, -9.0), Vector2(4.0, -9.0), Vector2(9.0, t_len))
		"tiger":
			DrawUtil.tri(ci, c, Vector2(-17.0, 16.0), Vector2(-4.0, 11.0), Vector2(-14.0, 0.0))
			DrawUtil.tri(ci, c, Vector2(17.0, 16.0), Vector2(4.0, 11.0), Vector2(14.0, 0.0))
			DrawUtil.oval(ci, 0.0, 0.0, 18.0, 17.0, c, 22)
			var stripe_c: Color = col_a.call(Color("#33200f"))
			for s in [-1.0, 1.0]:
				DrawUtil.tri(ci, stripe_c, Vector2(18.0 * s, 2.0), Vector2(8.0 * s, -1.0), Vector2(18.0 * s, -3.0))
				DrawUtil.tri(ci, stripe_c, Vector2(17.0 * s, -7.0), Vector2(8.0 * s, -8.0), Vector2(15.0 * s, -11.0))
			if evo_stage >= 2:
				var fang_c: Color = col_a.call(Color.WHITE)
				DrawUtil.tri(ci, fang_c, Vector2(-5.0, -13.0), Vector2(-2.0, -13.0), Vector2(-3.5, -22.0))
				DrawUtil.tri(ci, fang_c, Vector2(5.0, -13.0), Vector2(2.0, -13.0), Vector2(3.5, -22.0))
		"rhino":
			DrawUtil.tri(ci, c, Vector2(-17.0, 17.0), Vector2(-6.0, 10.0), Vector2(-15.0, 1.0))
			DrawUtil.tri(ci, c, Vector2(17.0, 17.0), Vector2(6.0, 10.0), Vector2(15.0, 1.0))
			var body_c: Color = col_a.call(Color("#707b82")) if evo_stage >= 1 else c
			DrawUtil.oval(ci, 0.0, -2.0, 15.0, 18.0, body_c, 22)
			var horn_c: Color = col_a.call(Color("#d8e4ec") if evo_stage >= 1 else Color("#fff1d0"))
			var horn_tip: float = -25.0 if evo_stage >= 1 else -19.0
			DrawUtil.tri(ci, horn_c, Vector2(-6.0, -10.0), Vector2(6.0, -10.0), Vector2(0.0, horn_tip))
		"croc":
			var body_c: Color = col_a.call(Color("#367532")) if evo_stage >= 1 else c
			DrawUtil.oval(ci, 0.0, -3.0, 13.0, 21.0, body_c, 22)
			DrawUtil.oval(ci, -9.0, 10.0, 8.0, 8.0, c, 14)
			DrawUtil.oval(ci, 9.0, 10.0, 8.0, 8.0, c, 14)
			var tooth_c: Color = col_a.call(Color.WHITE)
			for s in [-1.0, 1.0]:
				for i in 3:
					var ty: float = -3.0 - float(i) * 6.0
					DrawUtil.tri(ci, tooth_c, Vector2(11.0 * s, ty), Vector2(15.0 * s, ty - 3.0), Vector2(11.0 * s, ty - 5.0))
		"eagle":
			var wing_c: Color = col_a.call(Color("#3d6d9e")) if evo_stage >= 1 else c
			DrawUtil.oval(ci, 0.0, 0.0, 20.0, 15.0, wing_c, 22)
			DrawUtil.oval(ci, 0.0, 2.0, 13.0, 13.0, col_a.call(Color("#f7f2e8")), 18)
			DrawUtil.tri(ci, col_a.call(Color("#ffc531")), Vector2(-6.0, -5.0), Vector2(6.0, -5.0), Vector2(0.0, -20.0))
		"sheep":
			var wool_c: Color = col_a.call(Color.WHITE)
			for i in 8:
				var a: float = float(i) * TAU / 8.0
				DrawUtil.oval(ci, cos(a) * 13.0, sin(a) * 13.0, 8.5, 8.5, wool_c, 12)
			DrawUtil.oval(ci, 0.0, 0.0, 14.0, 14.0, col_a.call(Color("#f7f4eb")), 18)
			DrawUtil.oval(ci, 0.0, -4.0, 9.5, 10.0, col_a.call(Color("#3b3531")), 16)
			if evo_stage >= 1:
				var h_col: Color = col_a.call(Color("#c5d3de") if evo_stage >= 2 else Color("#ffd24d"))
				ci.draw_arc(Vector2(-11.0, -7.0), 7.0, 0.4, PI * 1.4, 12, h_col, 4.5, true)
				ci.draw_arc(Vector2(11.0, -7.0), 7.0, -PI * 0.4, PI * 0.6, 12, h_col, 4.5, true)
		"deer":
			var antler_c: Color = col_a.call(Color("#ffe26a") if evo_stage >= 2 else (Color("#f5b841") if evo_stage == 1 else Color("#5c3b1e")))
			var aw: float = 3.8 if evo_stage >= 1 else 3.0
			var alen: float = 27.0 if evo_stage >= 2 else (24.0 if evo_stage == 1 else 19.0)
			for s in [-1.0, 1.0]:
				ci.draw_line(Vector2(6.0 * s, 10.0), Vector2(13.0 * s, alen), antler_c, aw, true)
				ci.draw_line(Vector2(10.0 * s, 15.0), Vector2(18.0 * s, 12.0), antler_c, aw, true)
			DrawUtil.oval(ci, 0.0, -2.0, 13.0, 15.0, c, 20)
			DrawUtil.oval(ci, 0.0, -11.0, 6.5, 4.5, col_a.call(Color("#f6e4c8")), 14)

	# Eyes
	var ey: float = 11.0 if k == "croc" else (-2.0 if k == "sheep" else 4.0)
	var ex: float = 9.0 if k == "croc" else (4.5 if k == "sheep" else 6.5)
	var sclera: Color = col_a.call(Color.WHITE)
	var pupil: Color = col_a.call(Color("#111111"))
	for s in [-1.0, 1.0]:
		DrawUtil.oval(ci, ex * s, -ey, 3.3, 3.3, sclera, 12)
		DrawUtil.oval(ci, ex * s, -ey, 1.8, 1.8, pupil, 10)

	# Evolution badge on top rim (star / crown)
	if evo_stage == 2:
		DrawUtil.draw_crown(ci, 0.0, -21.0, 1.0, col_a.call(Color("#ffd53d")))
	elif evo_stage == 1:
		DrawUtil.draw_star(ci, 0.0, -25.0, 6.5, 2.8, col_a.call(Color("#ffe25a")))

	if flash > 0.0:
		var fa: float = minf(0.75, flash * 3.5) * alpha
		DrawUtil.oval(ci, 0.0, 0.0, 26.0, 26.0, Color(1.0, 1.0, 1.0, fa), 24)

	ci.draw_set_transform_matrix(base_transform)
