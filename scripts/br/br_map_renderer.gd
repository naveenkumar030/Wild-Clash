class_name BRMapRenderer
extends Node2D

# Reusable top-down biome map renderer scene (scenes/br_map.tscn).
# Renders terrain, curved rivers, bridges, lakes/lava, terrain patches, POIs,
# hidden secret locations, biome-styled trees/rocks, and interactive objects.
# Also bakes a single 128x128 ImageTexture for zero-overhead minimap drawing!

var world: BRWorldConfig = null
var low_quality: bool = false
var minimap_texture: ImageTexture = null

var _grass_tile: Texture2D = null
var _grass_load_tried: bool = false
var _t: float = 0.0

func _ensure_grass_tile() -> void:
	if _grass_load_tried:
		return
	_grass_load_tried = true
	if ResourceLoader.exists("res://arena_bg.png"):
		_grass_tile = load("res://arena_bg.png") as Texture2D

func set_world(p_world: BRWorldConfig) -> void:
	world = p_world
	minimap_texture = bake_minimap_texture(128)
	queue_redraw()

func step_anim(dt: float) -> void:
	_t += dt

func bake_minimap_texture(tex_size: int = 128) -> ImageTexture:
	if world == null or world.map_def == null:
		return null
	var def: BRMapDef = world.map_def
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(def.base_ground_color)
	var sc: float = float(tex_size) / world.world_size

	# Paint terrain patches
	for tp in world.terrain_patches:
		_img_ellipse(img, (tp["pos"] as Vector2) * sc, float(tp["rx"]) * sc, float(tp["ry"]) * sc, def.patch_color, tex_size)
	# Paint lakes / lava basins
	for wp in world.water_ponds:
		_img_ellipse(img, (wp["pos"] as Vector2) * sc, float(wp["rx"]) * sc, float(wp["ry"]) * sc, def.liquid_color, tex_size)
	# Paint rivers
	for rv in world.rivers:
		var pts: PackedVector2Array = rv["points"]
		var rw: float = maxf(2.0, float(rv["width"]) * 0.5 * sc)
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] * sc
			var b: Vector2 = pts[i + 1] * sc
			var steps: int = maxi(1, int(ceil(a.distance_to(b))))
			for s in steps + 1:
				var p: Vector2 = a.lerp(b, float(s) / float(steps))
				_img_ellipse(img, p, rw, rw, def.liquid_color, tex_size)
	# Paint bridges
	for br in world.bridges:
		_img_ellipse(img, (br["pos"] as Vector2) * sc, 3.0, 3.0, Color("#b88a55"), tex_size)
	# Paint POI golden dots
	for poi in world.loot_locations:
		_img_ellipse(img, (poi["pos"] as Vector2) * sc, 4.0, 4.0, Color("#ffe25a"), tex_size)
	# Subtle border
	for i in tex_size:
		img.set_pixel(i, 0, def.border_color)
		img.set_pixel(i, tex_size - 1, def.border_color)
		img.set_pixel(0, i, def.border_color)
		img.set_pixel(tex_size - 1, i, def.border_color)

	return ImageTexture.create_from_image(img)

func _img_ellipse(img: Image, c: Vector2, rx: float, ry: float, col: Color, max_sz: int) -> void:
	var x0: int = maxi(0, int(floor(c.x - rx)))
	var x1: int = mini(max_sz - 1, int(ceil(c.x + rx)))
	var y0: int = maxi(0, int(floor(c.y - ry)))
	var y1: int = mini(max_sz - 1, int(ceil(c.y + ry)))
	var inv_rx2: float = 1.0 / maxf(0.25, rx * rx)
	var inv_ry2: float = 1.0 / maxf(0.25, ry * ry)
	for y in range(y0, y1 + 1):
		var dy: float = float(y) - c.y
		for x in range(x0, x1 + 1):
			var dx: float = float(x) - c.x
			if dx * dx * inv_rx2 + dy * dy * inv_ry2 <= 1.0:
				img.set_pixel(x, y, col)

func draw_ground_layer(ci: CanvasItem, view_rect: Rect2) -> void:
	if world == null or world.map_def == null:
		return
	var def: BRMapDef = world.map_def
	var ws: float = world.world_size

	# Ocean / lava sea border outside map
	ci.draw_rect(Rect2(view_rect.position.x - 420.0, view_rect.position.y - 420.0, view_rect.size.x + 840.0, view_rect.size.y + 840.0), def.ocean_color)
	var island_r := Rect2(0, 0, ws, ws)
	ci.draw_rect(island_r, def.base_ground_color)

	# Tiled biome ground pattern (culled to camera!)
	var tile_sz: float = 400.0
	var x0: int = maxi(0, int(floor(view_rect.position.x / tile_sz)))
	var x1: int = mini(int(ceil(ws / tile_sz)) - 1, int(floor(view_rect.end.x / tile_sz)))
	var y0: int = maxi(0, int(floor(view_rect.position.y / tile_sz)))
	var y1: int = mini(int(ceil(ws / tile_sz)) - 1, int(floor(view_rect.end.y / tile_sz)))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			var tr := Rect2(float(tx) * tile_sz, float(ty) * tile_sz, tile_sz, tile_sz)
			if def.use_grass_texture and not low_quality:
				_ensure_grass_tile()
			if _grass_tile != null and def.use_grass_texture and not low_quality:
				ci.draw_texture_rect(_grass_tile, tr, false, Color(0.92, 1.0, 0.88, 0.36))
			elif ((tx + ty) % 2) == 0:
				ci.draw_rect(tr, def.alt_ground_color)

	# Terrain patches (mud, quicksand, ice, ash)
	var patch_segs: int = 16 if low_quality else 24
	for tp in world.terrain_patches:
		var c: Vector2 = tp["pos"] as Vector2
		var rx: float = float(tp["rx"])
		var ry: float = float(tp["ry"])
		if not view_rect.intersects(Rect2(c - Vector2(rx + 8, ry + 8), Vector2((rx + 8) * 2, (ry + 8) * 2))):
			continue
		DrawUtil.oval(ci, c.x, c.y, rx, ry, def.patch_color, patch_segs)
		if int(tp["kind"]) == BRTypes.TERRAIN_ICE and not low_quality:
			DrawUtil.oval_stroke(ci, c.x, c.y, rx * 0.86, ry * 0.82, Color(0.92, 0.99, 1.0, 0.52), 2.2, 18)
			ci.draw_line(c + Vector2(-rx * 0.35, -ry * 0.2), c + Vector2(rx * 0.15, ry * 0.28), Color(1, 1, 1, 0.45), 3.0, true)

	# Curved rivers (shore bank -> liquid -> inner sheen)
	for rv in world.rivers:
		var pts: PackedVector2Array = rv["points"]
		var rw: float = float(rv["width"])
		ci.draw_polyline(pts, def.liquid_bank_color, rw + 22.0, true)
		ci.draw_polyline(pts, def.liquid_color, rw, true)
		if not low_quality:
			ci.draw_polyline(pts, def.liquid_inner_color, rw * 0.52, true)

	# Lakes / oasis lagoons / magma basins
	var l_segs: int = 20 if low_quality else 30
	for wp in world.water_ponds:
		var c: Vector2 = wp["pos"] as Vector2
		var rx: float = float(wp["rx"])
		var ry: float = float(wp["ry"])
		if not view_rect.intersects(Rect2(c - Vector2(rx + 26, ry + 26), Vector2((rx + 26) * 2, (ry + 26) * 2))):
			continue
		DrawUtil.oval(ci, c.x, c.y, rx + 12.0, ry + 12.0, def.liquid_bank_color, l_segs)
		DrawUtil.oval(ci, c.x, c.y, rx, ry, def.liquid_color, l_segs)
		DrawUtil.oval(ci, c.x - rx * 0.08, c.y - ry * 0.08, rx * 0.72, ry * 0.65, def.liquid_inner_color, maxi(12, l_segs - 6))
		if not low_quality:
			var pulse: float = 0.24 + 0.14 * sin(_t * (3.2 if def.liquid_kind == "lava" else 2.1) + c.x * 0.01)
			var rip_col: Color = Color(1.0, 0.92, 0.45, pulse) if def.liquid_kind == "lava" else Color(0.84, 0.98, 1.0, pulse)
			DrawUtil.oval_stroke(ci, c.x, c.y, rx * (0.45 + 0.07 * sin(_t * 1.5)), ry * (0.42 + 0.07 * sin(_t * 1.5)), rip_col, 2.4, 18)

	# Safe river bridges
	for br in world.bridges:
		var c: Vector2 = br["pos"] as Vector2
		if not view_rect.has_point(c) and view_rect.grow(160.0).has_point(c) == false:
			continue
		var d: Vector2 = br["dir"] as Vector2
		var b_len: float = float(br["len"])
		var b_w: float = float(br["width"])
		ci.draw_set_transform(c, d.angle(), Vector2.ONE)
		DrawUtil.round_rect(ci, Rect2(-b_len * 0.5, -b_w * 0.5, b_len, b_w), 6.0, Color("#855a34"), Color("#4d321c"), 3.0)
		for px in range(-int(b_len * 0.42), int(b_len * 0.44), 16):
			ci.draw_line(Vector2(float(px), -b_w * 0.46), Vector2(float(px), b_w * 0.46), Color("#5c3d22"), 2.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Named Loot Location pads (POIs)
	for poi in world.loot_locations:
		var c: Vector2 = poi["pos"] as Vector2
		var r: float = float(poi["r"])
		if not view_rect.intersects(Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2))):
			continue
		DrawUtil.oval(ci, c.x, c.y, r, r, Color(1.0, 0.85, 0.30, 0.10), 20)
		DrawUtil.dashed_arc(ci, c, r * 0.92, Color(1.0, 0.86, 0.32, 0.45), 2.5, 0.22, 0.14)
		DrawUtil.text_outline(ci, str(poi["name"]).to_upper(), c.x, c.y - r + 14.0, 10, Color("#ffe885"), Color(0, 0, 0, 0.78), 2)

	# Hidden location floor (revealed under roof!)
	for hl in world.hidden_locations:
		var c: Vector2 = hl["pos"] as Vector2
		var r: float = float(hl["r"])
		if not view_rect.intersects(Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2))):
			continue
		DrawUtil.oval(ci, c.x, c.y, r, r * 0.9, def.hidden_floor_color, 18)
		DrawUtil.oval_stroke(ci, c.x, c.y, r * 0.88, r * 0.80, Color("#ffe25a"), 1.6, 16)

	# Island boundary
	ci.draw_rect(island_r, def.border_color, false, 8.0)

func draw_interactables(ci: CanvasItem, interactables: PackedInt32Array, view_rect: Rect2) -> void:
	var n: int = interactables.size()
	if n < 6:
		return
	var pulse: float = 0.5 + 0.5 * sin(_t * 4.5)
	var oi: int = 0
	while oi + 5 < n:
		var kind: int = interactables[oi + 1]
		var ox: float = float(interactables[oi + 2])
		var oy: float = float(interactables[oi + 3])
		var ready: bool = (interactables[oi + 4] == 1)
		var hp_pct: int = interactables[oi + 5]
		oi += 6
		if not view_rect.has_point(Vector2(ox, oy)):
			continue
		match kind:
			BRTypes.OBJ_CRATE:
				DrawUtil.oval(ci, ox, oy + 14.0, 18.0, 6.5, Color(0, 0, 0, 0.35), 10)
				DrawUtil.round_rect(ci, Rect2(ox - 16, oy - 16, 32, 32), 6.0, Color("#c78534"), Color("#fff0a8"), 2.0)
				ci.draw_line(Vector2(ox - 13, oy - 13), Vector2(ox + 13, oy + 13), Color("#6e4112"), 2.5)
				ci.draw_line(Vector2(ox + 13, oy - 13), Vector2(ox - 13, oy + 13), Color("#6e4112"), 2.5)
				if hp_pct < 100:
					ci.draw_rect(Rect2(ox - 14, oy - 22, 28, 3.5), Color(0, 0, 0, 0.7))
					ci.draw_rect(Rect2(ox - 14, oy - 22, 28.0 * float(hp_pct) / 100.0, 3.5), Color("#ffe25a"))
			BRTypes.OBJ_GEYSER:
				var gc: Color = Color("#7cf7ff") if ready else Color("#556e75")
				DrawUtil.oval(ci, ox, oy, 22.0, 18.0, Color(0.14, 0.24, 0.28, 0.85), 14)
				DrawUtil.oval_stroke(ci, ox, oy, 16.0 + (pulse * 5.0 if ready else 0.0), 13.0 + (pulse * 4.0 if ready else 0.0), gc, 2.4, 14)
				if ready:
					DrawUtil.draw_chevron(ci, ox, oy - 2.0 - pulse * 3.0, 6.0, false, gc)
			BRTypes.OBJ_CAMPFIRE:
				DrawUtil.oval(ci, ox, oy, 76.0, 76.0, Color(1.0, 0.58, 0.16, 0.08 + pulse * 0.04), 18)
				DrawUtil.oval(ci, ox, oy, 15.0, 12.0, Color("#4a3a31"), 12)
				DrawUtil.oval(ci, ox, oy - 2.0, 9.0 + pulse * 2.5, 9.0 + pulse * 2.5, Color("#ff7c24"), 10)
				DrawUtil.oval(ci, ox, oy - 3.0, 4.5 + pulse, 5.5, Color("#ffe866"), 8)
			BRTypes.OBJ_BARREL:
				DrawUtil.oval(ci, ox, oy + 12.0, 14.0, 5.5, Color(0, 0, 0, 0.35), 10)
				DrawUtil.oval(ci, ox, oy, 14.0, 15.0, Color("#d93829"), 12)
				DrawUtil.oval_stroke(ci, ox, oy, 14.0, 15.0, Color("#ffd566"), 2.0, 12)
				DrawUtil.text_mid(ci, "!", ox, oy, 12, Color("#fff5b8"))
			BRTypes.OBJ_BERRY:
				DrawUtil.oval(ci, ox, oy, 16.0, 14.0, Color("#1c6e32") if ready else Color("#2f4f38"), 12)
				if ready:
					for bp in [Vector2(-6, -4), Vector2(5, -3), Vector2(0, 5)]:
						DrawUtil.oval(ci, ox + bp.x, oy + bp.y, 4.0, 4.0, Color("#ff5b7c"), 8)

func draw_canopy_layer(ci: CanvasItem, view_rect: Rect2, focus_pos: Vector2) -> void:
	if world == null or world.map_def == null:
		return
	var def: BRMapDef = world.map_def

	# Concealing bushes
	for b in world.bushes:
		var c: Vector2 = b["pos"] as Vector2
		var r: float = float(b["r"])
		if not view_rect.intersects(Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2))):
			continue
		var inside: bool = focus_pos.distance_squared_to(c) <= r * r
		var ba: float = 0.40 if inside else 0.88
		var sway: float = 0.0 if low_quality else sin(_t * 2.1 + c.x * 0.02) * 3.0
		var oc: Color = def.bush_outer_color
		var ic: Color = def.bush_inner_color
		DrawUtil.oval(ci, c.x + sway * 0.4, c.y, r, r * 0.88, Color(oc.r, oc.g, oc.b, ba), 12 if low_quality else 18)
		DrawUtil.oval(ci, c.x + sway, c.y - r * 0.1, r * 0.72, r * 0.64, Color(ic.r, ic.g, ic.b, ba), 10 if low_quality else 16)

	# Hidden location roofs (fade open when player enters!)
	for hl in world.hidden_locations:
		var c: Vector2 = hl["pos"] as Vector2
		var r: float = float(hl["r"])
		if not view_rect.intersects(Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2))):
			continue
		var inside: bool = focus_pos.distance_squared_to(c) <= r * r
		if inside:
			DrawUtil.text_outline(ci, str(hl["name"]).to_upper(), c.x, c.y - r + 14.0, 10, Color("#7cf7ff"), Color(0, 0, 0, 0.8), 2)
		else:
			var rc: Color = def.hidden_roof_color
			DrawUtil.oval(ci, c.x, c.y, r * 1.06, r * 0.96, rc, 18)
			DrawUtil.oval_stroke(ci, c.x, c.y, r * 0.96, r * 0.86, Color(1, 1, 1, 0.12), 2.0, 16)
			DrawUtil.text_mid(ci, "?", c.x, c.y, 16, Color(1.0, 0.92, 0.55, 0.65))

	# Biome-themed obstacles (oak, cactus, pine, palm, volcanic spire + rocks)
	for o in world.obstacles:
		var c: Vector2 = o["pos"] as Vector2
		var r: float = float(o["r"])
		if not view_rect.intersects(Rect2(c - Vector2(r + 16, r + 16), Vector2((r + 16) * 2, (r + 16) * 2))):
			continue
		DrawUtil.oval(ci, c.x + 4.0, c.y + r * 0.42, r * 1.05, r * 0.50, Color(0, 0, 0, 0.30), 12)
		if str(o["kind"]) == "rock":
			DrawUtil.oval(ci, c.x, c.y, r, r * 0.86, def.rock_color, 12)
			DrawUtil.oval(ci, c.x - r * 0.16, c.y - r * 0.18, r * 0.62, r * 0.48, def.rock_highlight_color, 10)
		else:
			_draw_biome_tree(ci, c, r, def)

func _draw_biome_tree(ci: CanvasItem, c: Vector2, r: float, def: BRMapDef) -> void:
	match def.tree_style:
		"cactus":
			DrawUtil.oval(ci, c.x, c.y, r * 0.52, r * 0.52, def.tree_color, 10)
			DrawUtil.oval(ci, c.x - r * 0.52, c.y - r * 0.10, r * 0.28, r * 0.22, def.tree_color, 8)
			DrawUtil.oval(ci, c.x + r * 0.52, c.y + r * 0.08, r * 0.28, r * 0.22, def.tree_color, 8)
			DrawUtil.oval(ci, c.x - r * 0.10, c.y - r * 0.12, r * 0.22, r * 0.22, def.tree_highlight_color, 8)
		"pine":
			DrawUtil.oval(ci, c.x, c.y, r * 1.05, r * 0.96, def.tree_color, 10)
			DrawUtil.oval(ci, c.x, c.y - r * 0.16, r * 0.72, r * 0.66, def.tree_highlight_color, 10)
			DrawUtil.oval(ci, c.x, c.y - r * 0.28, r * 0.36, r * 0.32, Color("#ffffff"), 8)
		"palm":
			for fi in 5:
				var a: float = float(fi) * TAU / 5.0 + c.x * 0.01
				var tip: Vector2 = c + Vector2(cos(a), sin(a)) * r * 1.15
				ci.draw_line(c, tip, def.tree_color, r * 0.38, true)
				ci.draw_line(c, c.lerp(tip, 0.72), def.tree_highlight_color, r * 0.16, true)
			DrawUtil.oval(ci, c.x, c.y, r * 0.26, r * 0.26, Color("#5c3a21"), 8)
		"spire":
			var pts := PackedVector2Array([
				c + Vector2(0, -r * 1.15),
				c + Vector2(r * 0.85, r * 0.18),
				c + Vector2(r * 0.42, r * 0.92),
				c + Vector2(-r * 0.62, r * 0.78),
				c + Vector2(-r * 0.92, -r * 0.12),
			])
			ci.draw_colored_polygon(pts, def.tree_color)
			DrawUtil.oval(ci, c.x, c.y - r * 0.18, r * 0.28, r * 0.22, def.tree_highlight_color, 8)
		_: # "oak"
			DrawUtil.oval(ci, c.x, c.y + r * 0.16, r * 0.28, r * 0.36, Color("#5c3a21"), 8)
			DrawUtil.oval(ci, c.x, c.y - r * 0.1, r * 1.08, r * 0.96, def.tree_color.darkened(0.28), 12)
			DrawUtil.oval(ci, c.x - r * 0.1, c.y - r * 0.26, r * 0.84, r * 0.72, def.tree_color, 12)
			DrawUtil.oval(ci, c.x - r * 0.24, c.y - r * 0.4, r * 0.44, r * 0.34, def.tree_highlight_color, 10)
