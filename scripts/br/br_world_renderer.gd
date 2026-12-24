class_name BRWorldRenderer
extends Node2D

# High-performance top-down 2D renderer for 50-player Battle Royale.
# Features frustum culling, client interpolation, pooled VFX, and Low/High quality toggle.

var world: BRWorldConfig = null
var map_renderer: BRMapRenderer = null
var low_quality: bool = false
var show_damage_pops: bool = true
var local_actor_id: int = 1
var local_team_id: int = 1
var queue_size: int = 1
var trail_color := Color(0.84, 0.80, 0.65, 0.45)
var focus_pos := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var cam_half_size := Vector2(560.0, 360.0)
var weather_id: String = "clear"
var _dust_timer: float = 0.0

var zone_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var zone_radius: float = 1680.0
var next_center := Vector2(BRTypes.WORLD_HALF, BRTypes.WORLD_HALF)
var next_radius: float = 1150.0
var zone_shrinking: bool = false

# Render state mirrored from snapshot (interpolated smoothly at 60 FPS)
# id -> Dictionary
var render_actors: Dictionary = {}
var _actor_names: Dictionary = {} # actor_id -> display name (synced once via delta "n")
var render_pickups := PackedInt32Array() # flat stride-4: id, kind, x, y
var render_objects := PackedInt32Array() # flat stride-6: id, kind, x, y, ready, hp_pct

# Pre-allocated pooled VFX rings & slashes (zero GC churn on low-end Android!)
var _rings: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _dmg_pops: Array[Dictionary] = []
var _pings: Array[Dictionary] = [] # {pos, sender, label, life}
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func bind_world(p_world: BRWorldConfig) -> void:
	world = p_world
	if map_renderer == null:
		var packed := load("res://scenes/br_map.tscn") as PackedScene
		if packed != null:
			map_renderer = packed.instantiate() as BRMapRenderer
		else:
			map_renderer = BRMapRenderer.new()
		map_renderer.visible = false
		add_child(map_renderer)
	map_renderer.low_quality = low_quality
	map_renderer.set_world(p_world)
	_actor_names.clear()
	_pings.clear()
	render_pickups = PackedInt32Array()
	render_objects = PackedInt32Array()

func add_team_ping(pos: Vector2, sender_name: String, label: String) -> void:
	_pings.append({"pos": pos, "sender": sender_name, "label": label, "life": 5.5})
	while _pings.size() > 6:
		_pings.pop_front()

func get_active_pings() -> Array[Dictionary]:
	return _pings

func apply_snapshot(snap: Dictionary, snap_lerp_reset: bool = false) -> void:
	var h: Array = snap.get("h", [])
	if h.size() >= 10:
		zone_center = Vector2(float(h[1]), float(h[2]))
		zone_radius = float(h[3])
		next_center = Vector2(float(h[4]), float(h[5]))
		next_radius = float(h[6])
		zone_shrinking = (int(h[9]) == 1)
	if h.size() >= 12:
		weather_id = str(h[11])
	if h.size() >= 14:
		queue_size = int(h[13])

	var name_delta: Dictionary = snap.get("n", {})
	if not name_delta.is_empty():
		for nk in name_delta.keys():
			_actor_names[int(nk)] = str(name_delta[nk])

	var seen: Dictionary = {}
	var a_raw = snap.get("a", PackedInt32Array())
	var a_buf: PackedInt32Array = a_raw if a_raw is PackedInt32Array else PackedInt32Array()
	var a_len: int = a_buf.size()
	var ai: int = 0
	while ai + 20 < a_len:
		var aid: int = a_buf[ai]
		seen[aid] = true
		var a_idx_in: int = a_buf[ai + 1]
		var target_pos := Vector2(float(a_buf[ai + 2]), float(a_buf[ai + 3]))
		var vel_v := Vector2(float(a_buf[ai + 4]), float(a_buf[ai + 5]))
		var aim_f: float = float(a_buf[ai + 6]) * 0.01
		var hp_i: int = a_buf[ai + 7]
		var existing: Dictionary = render_actors.get(aid, {})
		if existing.is_empty() or snap_lerp_reset or (existing["pos"] as Vector2).distance_squared_to(target_pos) > 129600.0:
			var a_idx: int = clampi(a_idx_in, 0, AnimalRegistry.ORDER.size() - 1)
			var ak: String = AnimalRegistry.ORDER[a_idx]
			existing = {
				"id": aid,
				"pos": target_pos,
				"target_pos": target_pos,
				"vel": vel_v,
				"aim": aim_f,
				"animal_idx": a_idx,
				"animal": ak,
				"def": AnimalRegistry.get_def(ak),
				"walk_phase": _rng.randf_range(0.0, TAU),
				"flash": 0.0,
			}
		else:
			if hp_i < int(existing.get("hp", hp_i)):
				existing["flash"] = 0.16
			existing["target_pos"] = target_pos
			existing["vel"] = vel_v
			existing["aim"] = aim_f
			if int(existing.get("animal_idx", -1)) != a_idx_in:
				var a_idx2: int = clampi(a_idx_in, 0, AnimalRegistry.ORDER.size() - 1)
				var ak2: String = AnimalRegistry.ORDER[a_idx2]
				existing["animal_idx"] = a_idx2
				existing["animal"] = ak2
				existing["def"] = AnimalRegistry.get_def(ak2)
		existing["hp"] = hp_i
		existing["max_hp"] = a_buf[ai + 8]
		existing["shield"] = a_buf[ai + 9]
		existing["evo_stage"] = a_buf[ai + 10]
		existing["xp_norm"] = float(a_buf[ai + 11]) * 0.01
		existing["flags"] = a_buf[ai + 12]
		existing["ab_cd"] = float(a_buf[ai + 13]) * 0.1
		existing["dash_cd"] = float(a_buf[ai + 14]) * 0.1
		existing["kills"] = a_buf[ai + 15]
		var meta_i: int = a_buf[ai + 16]
		existing["armor_tier"] = BRTypes.unpack_armor(meta_i)
		existing["skin_idx"] = BRTypes.unpack_skin_idx(meta_i)
		existing["team_id"] = BRTypes.unpack_team_id(meta_i)
		if aid == local_actor_id:
			local_team_id = int(existing["team_id"])
		existing["placement"] = a_buf[ai + 17]
		existing["name"] = str(_actor_names.get(aid, "Player"))
		existing["stamina"] = a_buf[ai + 18]
		existing["max_stamina"] = a_buf[ai + 19]
		existing["lunge_t"] = maxf(float(existing.get("lunge_t", 0.0)), float(a_buf[ai + 20]) * 0.01)
		render_actors[aid] = existing
		ai += 21

	# Prune stale actors no longer in snapshot interest radius
	var to_drop: Array = []
	for k in render_actors.keys():
		if not seen.has(k):
			to_drop.append(k)
	for k in to_drop:
		render_actors.erase(k)

	# Keep cached pickups & interactables when omitted by server delta sync
	if snap.has("p"):
		var p_raw = snap["p"]
		render_pickups = p_raw if p_raw is PackedInt32Array else PackedInt32Array()
	if snap.has("o"):
		var o_raw = snap["o"]
		render_objects = o_raw if o_raw is PackedInt32Array else PackedInt32Array()

func spawn_fx(kind: String, pos: Vector2, dir: Vector2, radius: float, color_hex: String, actor_id: int) -> void:
	var max_d: float = cam_half_size.length() + radius + 180.0
	if pos.distance_squared_to(focus_pos) > max_d * max_d:
		return
	var col := Color(color_hex) if color_hex.is_valid_html_color() else Color("#ffe25a")
	var spark_cap: int = 42 if low_quality else 110
	match kind:
		"slash", "slash_claw", "slash_bite", "slash_gore", "slash_slam", "slash_swoop", "slash_headbutt", "slash_kick":
			if _slashes.size() < 32:
				var arc_w: float = 1.15 if kind == "slash_slam" else (0.55 if kind == "slash_gore" else 0.85)
				var thick: float = 11.0 if kind == "slash_slam" else (9.5 if kind == "slash_bite" else 7.5)
				_slashes.append({"pos": pos, "ang": dir.angle(), "r": minf(64.0, radius * 0.68), "arc": arc_w, "thick": thick, "col": col, "life": 0.19, "max_life": 0.19})
			if render_actors.has(actor_id):
				render_actors[actor_id]["lunge_t"] = 0.16
		"ring", "shield", "evo", "dive", "quake", "ko":
			if _rings.size() < 24:
				_rings.append({"pos": pos, "r": 12.0, "max_r": maxf(34.0, radius), "col": col, "life": 0.42 if kind != "quake" else 0.62, "max_life": 0.42 if kind != "quake" else 0.62})
			if not low_quality or kind == "ko" or kind == "evo":
				var cnt: int = 5 if low_quality else (16 if kind == "ko" or kind == "quake" else 9)
				for _i in cnt:
					if _sparks.size() >= spark_cap:
						break
					var a: float = _rng.randf_range(0.0, TAU)
					var spd: float = _rng.randf_range(55.0, 195.0)
					_sparks.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * spd, "r": _rng.randf_range(2.5, 5.2), "col": col, "life": _rng.randf_range(0.28, 0.55), "max_life": 0.55})
		"dash", "lunge":
			if _rings.size() < 24:
				_rings.append({"pos": pos, "r": 8.0, "max_r": 40.0, "col": col, "life": 0.24, "max_life": 0.24})
		"pickup":
			if _rings.size() < 24:
				_rings.append({"pos": pos, "r": 6.0, "max_r": 32.0, "col": col, "life": 0.25, "max_life": 0.25})
	if kind == "ko" and render_actors.has(actor_id):
		render_actors[actor_id]["flash"] = 0.25

func spawn_damage_pop(pos: Vector2, amount: int, tag: String, color_hex: String) -> void:
	if not show_damage_pops:
		return
	var max_d: float = cam_half_size.length() + 180.0
	if pos.distance_squared_to(focus_pos) > max_d * max_d:
		return
	var cap: int = 18 if low_quality else 40
	while _dmg_pops.size() >= cap:
		_dmg_pops.pop_front()
	var txt: String = ""
	if amount > 0 and not tag.is_empty():
		txt = "-%d %s" % [amount, tag]
	elif amount > 0:
		txt = "-%d" % amount
	else:
		txt = tag
	var col := Color(color_hex) if color_hex.is_valid_html_color() else Color("#fff8e7")
	_dmg_pops.append({
		"pos": pos + Vector2(_rng.randf_range(-12.0, 12.0), 0.0),
		"vel": Vector2(_rng.randf_range(-16.0, 16.0), -58.0),
		"text": txt,
		"col": col,
		"size": 13 if (tag == "STRONG!" or tag == "AMBUSH!" or amount == 0) else 11,
		"life": 0.80,
		"max_life": 0.80,
	})

func _process(delta: float) -> void:
	var dt: float = minf(0.05, delta)
	_t += dt
	if map_renderer != null:
		map_renderer.low_quality = low_quality
		map_renderer.step_anim(dt)

	# Smoothly interpolate remote & local actor positions
	var interp_f: float = minf(1.0, dt * 16.0)
	for aid in render_actors.keys():
		var ra: Dictionary = render_actors[aid]
		var cur_p: Vector2 = ra["pos"] as Vector2
		var tgt_p: Vector2 = ra["target_pos"] as Vector2
		var next_p: Vector2 = cur_p.lerp(tgt_p, interp_f)
		ra["pos"] = next_p
		var spd: float = (ra["vel"] as Vector2).length()
		if spd > 8.0:
			ra["walk_phase"] = float(ra["walk_phase"]) + dt * clampf(spd / 28.0, 2.0, 9.0)
		ra["flash"] = maxf(0.0, float(ra["flash"]) - dt)
		ra["lunge_t"] = maxf(0.0, float(ra.get("lunge_t", 0.0)) - dt)

	# Pooled movement dust / water ripple / snow puff / ember trail particles
	if not low_quality and world != null:
		_dust_timer -= dt
		if _dust_timer <= 0.0:
			_dust_timer = 0.09
			var cap: int = 120
			var cull_d_sq: float = pow(cam_half_size.length() + 40.0, 2.0)
			for aid in render_actors.keys():
				if _sparks.size() >= cap:
					break
				var ra: Dictionary = render_actors[aid]
				var pos: Vector2 = ra["pos"] as Vector2
				if pos.distance_squared_to(focus_pos) > cull_d_sq:
					continue
				if (ra["vel"] as Vector2).length_squared() < 4225.0 or (int(ra["flags"]) & BRSimulation.FLAG_AIR) != 0:
					continue
				var t_id: int = world.get_terrain_at(pos)
				var pcol: Color = trail_color if aid == local_actor_id else Color(0.84, 0.80, 0.65, 0.45)
				if t_id == BRTypes.TERRAIN_WATER: pcol = Color(0.75, 0.96, 1.0, 0.55)
				elif t_id == BRTypes.TERRAIN_ICE: pcol = Color(0.92, 0.99, 1.0, 0.60)
				elif t_id == BRTypes.TERRAIN_LAVA: pcol = Color(1.0, 0.52, 0.16, 0.65)
				elif t_id == BRTypes.TERRAIN_ASH: pcol = Color(0.38, 0.34, 0.34, 0.52)
				_sparks.append({
					"pos": pos + Vector2(_rng.randf_range(-8.0, 8.0), 10.0),
					"vel": -(ra["vel"] as Vector2).normalized() * _rng.randf_range(12.0, 28.0) + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-10, 10)),
					"r": _rng.randf_range(2.6, 4.6),
					"col": pcol,
					"life": 0.30,
					"max_life": 0.30,
				})

	# Step pooled VFX
	_step_fx_list(_rings, dt)
	_step_fx_list(_slashes, dt)
	_step_fx_list(_pings, dt)
	var kept_dp: Array[Dictionary] = []
	for dp in _dmg_pops:
		dp["life"] = float(dp["life"]) - dt
		if float(dp["life"]) > 0.0:
			dp["pos"] = (dp["pos"] as Vector2) + (dp["vel"] as Vector2) * dt
			dp["vel"] = (dp["vel"] as Vector2) * pow(0.35, dt)
			kept_dp.append(dp)
	_dmg_pops = kept_dp
	var kept_sp: Array[Dictionary] = []
	for sp in _sparks:
		sp["life"] = float(sp["life"]) - dt
		if float(sp["life"]) <= 0.0:
			continue
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * dt
		sp["vel"] = (sp["vel"] as Vector2) * pow(0.18, dt)
		kept_sp.append(sp)
	_sparks = kept_sp

	queue_redraw()

func _step_fx_list(arr: Array[Dictionary], dt: float) -> void:
	var kept: Array[Dictionary] = []
	for fx in arr:
		fx["life"] = float(fx["life"]) - dt
		if float(fx["life"]) > 0.0:
			kept.append(fx)
	arr.assign(kept)

func _draw() -> void:
	if world == null:
		return
	var view_rect := Rect2(focus_pos - cam_half_size - Vector2(110, 110), (cam_half_size + Vector2(110, 110)) * 2.0)

	# 1. Biome Ground, Curved Rivers, Bridges, Lakes/Lava, Patches, POIs & Hidden Floors
	if map_renderer != null:
		map_renderer.draw_ground_layer(self, view_rect)
		map_renderer.draw_interactables(self, render_objects, view_rect)

	# 2. Pickups (frustum culled, flat PackedInt32Array stride 4)
	var bob_p: float = sin(_t * 4.5) * 3.0
	var pi: int = 0
	var p_len: int = render_pickups.size()
	while pi + 3 < p_len:
		var px: float = float(render_pickups[pi + 2])
		var py: float = float(render_pickups[pi + 3])
		var kind: int = render_pickups[pi + 1]
		pi += 4
		if not view_rect.has_point(Vector2(px, py)):
			continue
		var pcol: Color = BRTypes.PICKUP_COLORS[clampi(kind, 0, BRTypes.PICKUP_COLORS.size() - 1)]
		DrawUtil.oval(self, px, py + 11.0, 11.0, 4.5, Color(0, 0, 0, 0.30), 10)
		DrawUtil.oval(self, px, py + bob_p, 13.0, 13.0, Color(pcol.r, pcol.g, pcol.b, 0.28), 14)
		DrawUtil.oval(self, px, py + bob_p, 9.5, 9.5, pcol, 14)
		DrawUtil.oval_stroke(self, px, py + bob_p, 9.5, 9.5, Color("#fffdf5"), 1.6, 14)
		var glyph: String = "+" if kind == BRTypes.PICKUP_HEAL else ("S" if kind == BRTypes.PICKUP_SHIELD else ("★" if kind == BRTypes.PICKUP_XP else ("!" if kind == BRTypes.PICKUP_POWER else ("E" if kind == BRTypes.PICKUP_STAMINA else "»"))))
		DrawUtil.text_mid(self, glyph, px, py + bob_p, 10, Color("#152018"))

	# 5. Actors (sorted softly by Y for clean top-down overlap, culled to viewport!)
	var visible_list: Array[Dictionary] = []
	for aid in render_actors.keys():
		var ra: Dictionary = render_actors[aid]
		var apos: Vector2 = ra["pos"] as Vector2
		if view_rect.has_point(apos):
			visible_list.append(ra)
	if visible_list.size() > 1:
		visible_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y
		)
	for ra in visible_list:
		_draw_actor(ra)

	# 6. Bushes, Hidden Secret Roofs & Biome Trees/Rocks
	if map_renderer != null:
		map_renderer.draw_canopy_layer(self, view_rect, focus_pos)

	# 8. Pooled VFX rings, slashes & sparks
	for fx in _rings:
		var p: float = 1.0 - float(fx["life"]) / float(fx["max_life"])
		var r_cur: float = lerpf(float(fx["r"]), float(fx["max_r"]), 1.0 - pow(1.0 - p, 2.0))
		var c: Color = fx["col"]
		draw_arc(fx["pos"] as Vector2, r_cur, 0.0, TAU, 24 if low_quality else 36, Color(c.r, c.g, c.b, (1.0 - p) * 0.85), maxf(2.0, (1.0 - p) * 6.5), true)
	for sl in _slashes:
		var p: float = 1.0 - float(sl["life"]) / float(sl["max_life"])
		var arc_w: float = float(sl.get("arc", 0.85))
		var thick: float = float(sl.get("thick", 8.0))
		var a0: float = float(sl["ang"]) - arc_w
		var a1: float = float(sl["ang"]) + arc_w
		var c: Color = sl["col"]
		draw_arc(sl["pos"] as Vector2, float(sl["r"]), a0, a1, 14, Color(c.r, c.g, c.b, 1.0 - p), maxf(2.0, (1.0 - p) * thick), true)
	for sp in _sparks:
		var a: float = clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
		var c: Color = sp["col"]
		DrawUtil.oval(self, (sp["pos"] as Vector2).x, (sp["pos"] as Vector2).y, float(sp["r"]) * a, float(sp["r"]) * a, Color(c.r, c.g, c.b, a), 6)
	for dp in _dmg_pops:
		var a: float = clampf(float(dp["life"]) / float(dp["max_life"]), 0.0, 1.0)
		var c: Color = dp["col"]
		var dpos: Vector2 = dp["pos"] as Vector2
		DrawUtil.text_outline(self, str(dp["text"]), dpos.x, dpos.y, int(dp["size"]), Color(c.r, c.g, c.b, a), Color(0, 0, 0, a * 0.88), 3)

	# 9. Next safe zone dashed guide + shrinking Storm Wall!
	DrawUtil.dashed_arc(self, next_center, next_radius, Color(1.0, 1.0, 1.0, 0.55), 3.0, 0.14, 0.10)
	_draw_storm_ring(view_rect)

	# 10. Guide arrow toward next safe zone if local player is outside it
	var dist_safe: float = focus_pos.distance_to(next_center)
	if dist_safe > next_radius + 10.0:
		var dir_safe: Vector2 = (next_center - focus_pos).normalized()
		var arrow_p: Vector2 = focus_pos + dir_safe * 76.0
		var perp := Vector2(-dir_safe.y, dir_safe.x)
		DrawUtil.tri(self, Color("#7cf7ff"), arrow_p + dir_safe * 14.0, arrow_p - perp * 8.0, arrow_p + perp * 8.0)

	# 11. Active Squad/Duo rally pings
	for pg in _pings:
		var pp: Vector2 = pg["pos"] as Vector2
		var pa: float = clampf(float(pg["life"]) / 1.5, 0.0, 1.0)
		var pr: float = 20.0 + fposmod(_t * 48.0, 44.0)
		draw_arc(pp, pr, 0.0, TAU, 20, Color(0.30, 0.96, 0.85, pa * 0.85), 2.5, true)
		DrawUtil.oval(self, pp.x, pp.y, 7.0, 7.0, Color(0.30, 0.96, 0.85, pa), 10)
		DrawUtil.text_outline(self, "%s: %s" % [str(pg["sender"]), str(pg["label"])], pp.x, pp.y - 22.0, 10, Color(0.55, 1.0, 0.94, pa), Color(0, 0, 0, pa * 0.85), 2)

func _draw_actor(ra: Dictionary) -> void:
	var aid: int = int(ra["id"])
	var flags: int = int(ra["flags"])
	if (flags & BRSimulation.FLAG_ALIVE) == 0:
		return
	var is_self: bool = (aid == local_actor_id)
	var is_mate: bool = (not is_self and queue_size > 1 and local_team_id > 0 and int(ra.get("team_id", -1)) == local_team_id)
	var pos: Vector2 = ra["pos"] as Vector2
	var animal_k: String = str(ra["animal"])
	var def: AnimalAbilityDef = ra.get("def", null) as AnimalAbilityDef
	if def == null:
		def = AnimalRegistry.get_def(animal_k)
		ra["def"] = def
	var air: bool = (flags & BRSimulation.FLAG_AIR) != 0
	var in_bush: bool = (flags & BRSimulation.FLAG_BUSH) != 0
	var evo_stage: int = int(ra["evo_stage"])
	var scale_f: float = 1.0 + float(evo_stage) * 0.10

	# Grounded contact shadow (smaller/offset while soaring!)
	DrawUtil.oval(self, pos.x, pos.y + (24.0 if air else 14.0), def.body_radius * (0.7 if air else 0.95) * scale_f, def.body_radius * 0.42 * scale_f, Color(0, 0, 0, 0.25 if air else 0.34), 14)

	# Local player crisp ring / Teammate emerald ring
	if is_self:
		draw_arc(pos, def.body_radius * scale_f + 7.0, 0.0, TAU, 24, Color("#6ef7e4"), 2.4, true)
		var aim_d := Vector2(cos(float(ra["aim"])), sin(float(ra["aim"])))
		draw_line(pos + aim_d * (def.body_radius + 4.0), pos + aim_d * (def.body_radius + 20.0), Color("#ffe25a"), 2.6, true)
	elif is_mate:
		draw_arc(pos, def.body_radius * scale_f + 6.0, 0.0, TAU, 20, Color("#49e368"), 2.2, true)

	# Buff/Status auras
	if (flags & BRSimulation.FLAG_FRENZY) != 0:
		draw_arc(pos, def.body_radius * scale_f + 10.0, 0.0, TAU, 20, Color("#ffc531"), 3.0, true)
	if (flags & BRSimulation.FLAG_SHIELD_BUBBLE) != 0:
		DrawUtil.oval(self, pos.x, pos.y, def.body_radius * 1.45, def.body_radius * 1.45, Color(0.85, 0.96, 1.0, 0.28), 18)
		draw_arc(pos, def.body_radius * 1.45, 0.0, TAU, 20, Color("#e8fbff"), 2.2, true)
	if (flags & BRSimulation.FLAG_HASTE) != 0:
		draw_arc(pos, def.body_radius * scale_f + 8.0, 0.0, TAU, 16, Color("#7cf7ff"), 2.0, true)
	if (flags & BRSimulation.FLAG_STUNNED) != 0:
		DrawUtil.draw_sparkle(self, pos.x + sin(_t * 9.0) * 14.0, pos.y - def.body_radius - 10.0, 5.5, Color("#ffe866"))

	var lunge_t: float = float(ra.get("lunge_t", 0.0))
	var lunge_p: float = sin((lunge_t / 0.16) * PI) if lunge_t > 0.0 else 0.0
	var lunge_off: Vector2 = Vector2(cos(float(ra["aim"])), sin(float(ra["aim"]))) * (lunge_p * 11.0)
	var vel: Vector2 = ra["vel"] as Vector2
	var spd_norm: float = clampf(vel.length() / maxf(1.0, def.base_speed), 0.0, 1.4)
	var anim_state: Dictionary = {
		"rot": float(ra["aim"]) + PI * 0.5,
		"walk_phase": float(ra["walk_phase"]),
		"vel_norm": spd_norm,
		"chomp": lunge_p,
		"breath": sin(_t * 3.0 + float(aid)) * 0.03,
	}
	var lift_y: float = -24.0 if air else 0.0
	var alpha: float = 0.55 if (in_bush and (is_self or is_mate)) else 1.0
	var skin_id: String = SkinRegistry.idx_to_skin_id(int(ra.get("skin_idx", 0)))
	AnimalRenderer.draw_animal(
		self, animal_k, pos.x + lunge_off.x, pos.y + lift_y + lunge_off.y, def.body_radius * scale_f,
		0 if (is_self or is_mate) else 1, false, evo_stage, "", null, float(ra["flash"]), alpha,
		Transform2D.IDENTITY, anim_state, int(ra["armor_tier"]), skin_id
	)

	# Compact HP + Shield + (Stamina for local player) bar + Nameplate
	var bw: float = 42.0
	var by: float = pos.y + lift_y - def.body_radius * scale_f - 14.0
	draw_rect(Rect2(pos.x - bw * 0.5 - 1.0, by - 1.0, bw + 2.0, 9.5 if is_self else 6.0), Color(0, 0, 0, 0.72))
	var hp_r: float = clampf(float(ra["hp"]) / maxf(1.0, float(ra["max_hp"])), 0.0, 1.0)
	var hp_col: Color = Color("#49e368") if is_self else (Color("#5ee7ff") if is_mate else Color("#ff5b4a"))
	draw_rect(Rect2(pos.x - bw * 0.5, by, bw * hp_r, 4.0), hp_col)
	if is_self:
		var st_max: float = maxf(1.0, float(ra.get("max_stamina", 100.0)))
		var st_r: float = clampf(float(ra.get("stamina", st_max)) / st_max, 0.0, 1.0)
		draw_rect(Rect2(pos.x - bw * 0.5, by + 4.8, bw * st_r, 2.8), Color("#ffca28") if st_r >= 0.2 else Color("#ff6e5a"))
	var sh_v: float = float(ra["shield"])
	if sh_v > 0.0:
		var sh_r: float = clampf(sh_v / 90.0, 0.0, 1.0)
		draw_rect(Rect2(pos.x - bw * 0.5, by - 3.5, bw * sh_r, 2.8), Color("#5ee7ff"))
	var name_col: Color = Color("#96fff0") if is_self else (Color("#7cf7a8") if is_mate else Color("#fffdf5"))
	DrawUtil.text_outline(self, str(ra["name"]), pos.x, by - 10.0, 9, name_col, Color(0, 0, 0, 0.75), 2)

func _draw_storm_ring(view_rect: Rect2) -> void:
	# Render visible storm danger zone using a crisp outer polygon band + bright pulsing edge
	var segs: int = 28 if low_quality else 48
	var inner_r: float = maxf(2.0, zone_radius)
	var ws: float = world.world_size if world != null else BRTypes.WORLD_SIZE
	var outer_r: float = maxf(inner_r + 1800.0, ws)
	var storm_col: Color = world.map_def.storm_color if (world != null and world.map_def != null) else Color(0.55, 0.12, 0.68, 0.36)
	var edge_col: Color = world.map_def.storm_edge_color if (world != null and world.map_def != null) else Color("#ff5af2")
	for i in segs:
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var p_in0: Vector2 = zone_center + d0 * inner_r
		var p_in1: Vector2 = zone_center + d1 * inner_r
		if not view_rect.intersects(Rect2(p_in0, Vector2.ZERO).expand(p_in1).grow(outer_r * 0.5)):
			continue
		var quad := PackedVector2Array([
			p_in0,
			zone_center + d0 * outer_r,
			zone_center + d1 * outer_r,
			p_in1,
		])
		draw_colored_polygon(quad, storm_col)
	draw_arc(zone_center, inner_r, 0.0, TAU, segs, edge_col, 6.0, true)
