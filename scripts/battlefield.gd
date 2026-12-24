class_name Battlefield
extends Node2D

signal clock_updated(match_time: float, is_stampede: bool)
signal match_ended(dead_side: int, is_two_player: bool, match_stats: Dictionary)
signal discovery_updated

var discovery: Discovery = null
var campaign_data: CampaignData = null
var active_level: Dictionary = {}

var mode_key: String = "standard"
var ai_diff_key: String = "smart"
var unit_seq: int = 1
var two_player: bool = false
var playing: bool = false
var paused: bool = false

var anim_time: float = 0.0
var match_time: float = 0.0
var last_clock_sec: int = -1
var stampede: bool = false
var hit_stop: float = 0.0
var shake: float = 0.0
var cam_pos := Vector2.ZERO
var cam_vel := Vector2.ZERO
var wind_x: float = 0.0
var pollen: Array[Dictionary] = []

var units: Array[Dictionary] = []
var players: Array[Dictionary] = []
var situations: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var floats: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var starbursts: Array[Dictionary] = []
var swoops: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var cracks: Array[Dictionary] = []
var deploy_beams: Array[Dictionary] = []
var footsteps: Array[Dictionary] = []

var arena_flash: Dictionary = {"color": Color("#2ff5d4"), "alpha": 0.0, "max_life": 0.45, "life": 0.0}
var ribbon: Variant = null # Dictionary or null
var blocked_flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var base_flash: Array[float] = [0.0, 0.0]
var lane_control: Array[int] = [-1, -1, -1, -1, -1]
var momentum_count: Array[int] = [0, 0]

var next_sit_timer: float = 7.0
var ai_timer: float = 0.9
var hover_lane: int = -1
var hover_side: int = 0
var active_pointers: Dictionary = {} # finger_index -> {side, lane}

var stats: Dictionary = {
	"kos": [0, 0],
	"eats": [0, 0],
	"evos": [0, 0],
	"muts": [0, 0],
	"peak_mom": [0, 0],
}

var deco: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _sun_tex: GradientTexture2D = null
var _vignette_tex: GradientTexture2D = null
var _flash_tex: GradientTexture2D = null
var _arena_tex: Texture2D = null
var _arena_load_tried: bool = false

func _ensure_arena_tex() -> void:
	if _arena_load_tried:
		return
	_arena_load_tried = true
	if ResourceLoader.exists("res://arena_bg.png"):
		_arena_tex = load("res://arena_bg.png")

func _ready() -> void:
	_rng.randomize()
	_build_deco()
	_build_pollen()
	_sun_tex = DrawUtil.make_radial_tex(Color(1.0, 0.957, 0.706, 0.16), Color(1.0, 0.957, 0.706, 0.0), 128)
	_vignette_tex = DrawUtil.make_radial_tex(Color(0.078, 0.216, 0.098, 0.0), Color(0.078, 0.216, 0.098, 0.22), 128)
	_flash_tex = DrawUtil.make_radial_tex(Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), 128)
	reset_match()

func _build_pollen() -> void:
	pollen.clear()
	for _i in 22:
		pollen.append({
			"x": _rng.randf_range(0.0, GameData.W),
			"y": _rng.randf_range(GameData.TOP, GameData.BOT),
			"r": _rng.randf_range(1.2, 2.6),
			"vx": _rng.randf_range(6.0, 16.0),
			"vy": _rng.randf_range(-10.0, 10.0),
			"phase": _rng.randf_range(0.0, TAU),
			"a": _rng.randf_range(0.22, 0.55),
		})

func _build_deco() -> void:
	deco.clear()
	var flower_colors: Array[Color] = [Color("#fff7b2"), Color("#ffffff"), Color("#ffd1e3")]
	for i in 36:
		deco.append({
			"x": _rng.randf_range(8.0, GameData.W - 8.0),
			"y": _rng.randf_range(GameData.TOP + 16.0, GameData.BOT - 16.0),
			"type": "flower" if (i % 5 == 0) else "grass",
			"c": flower_colors[i % 3],
			"phase": _rng.randf_range(0.0, TAU),
		})

func cfg() -> Dictionary:
	return GameData.MODES[mode_key]

func _process(delta: float) -> void:
	var dt: float = minf(0.05, delta)
	if playing and not paused:
		step(dt)
	queue_redraw()

# =========================================================================
# MATCH CONTROL & HELPERS
# =========================================================================
func start_game(is_duo: bool, level_def: Dictionary = {}) -> void:
	Sfx.unlock()
	_ensure_arena_tex()
	active_level = level_def.duplicate(true)
	if not active_level.is_empty():
		mode_key = str(active_level["mode"])
		ai_diff_key = str(active_level["ai_diff"])
	two_player = is_duo
	paused = false
	reset_match()
	if not active_level.is_empty():
		players[1]["hp"] = int(active_level["enemy_hp"])
		var fs: String = str(active_level.get("forced_sit", ""))
		if not fs.is_empty() and GameData.SITUATIONS.has(fs):
			var def: Dictionary = GameData.SITUATIONS[fs]
			var lanes: Array[int] = []
			if fs == "dust" or fs == "drought":
				lanes.assign([0, 1, 2, 3, 4])
			elif fs == "flood":
				lanes.assign([1, 2])
			else:
				lanes.assign([1, 3])
			situations.append({
				"id": fs, "lanes": lanes, "def": def, "telegraph": true,
				"timer": 1.0, "max_dur": float(def["dur"]), "active_dur": float(def["dur"]),
			})
	playing = true

func stop_to_menu() -> void:
	playing = false
	paused = false
	hover_lane = -1
	active_pointers.clear()

func set_paused(p: bool) -> void:
	paused = p
	if p:
		hover_lane = -1
		active_pointers.clear()

func reset_match() -> void:
	units.clear()
	situations.clear()
	particles.clear()
	floats.clear()
	rings.clear()
	starbursts.clear()
	swoops.clear()
	slashes.clear()
	cracks.clear()
	deploy_beams.clear()
	footsteps.clear()
	arena_flash = {"color": Color("#2ff5d4"), "alpha": 0.0, "life": 0.0, "max_life": 0.45}
	ribbon = null
	match_time = 0.0
	last_clock_sec = -1
	stampede = false
	hover_lane = -1
	active_pointers.clear()
	blocked_flash.assign([0.0, 0.0, 0.0, 0.0, 0.0])
	base_flash.assign([0.0, 0.0])
	lane_control.assign([-1, -1, -1, -1, -1])
	momentum_count.assign([0, 0])
	hit_stop = 0.0
	shake = 0.0
	cam_pos = Vector2.ZERO
	cam_vel = Vector2.ZERO
	wind_x = 0.0
	next_sit_timer = 4.2 if mode_key == "chaos" else 6.0
	var diff: Dictionary = GameData.AI_DIFFS[ai_diff_key]
	ai_timer = float(diff["chaos_min"]) if mode_key == "chaos" else float(diff["cd_min"]) * 0.7
	stats = {
		"kos": [0, 0],
		"eats": [0, 0],
		"evos": [0, 0],
		"muts": [0, 0],
		"peak_mom": [0, 0],
	}
	var start_cd: float = float(cfg()["cd"])
	players = [
		{
			"dir": -1.0, "hp": GameData.MAX_HP, "cd": 0.0, "cd_max": start_cd,
			"swap_cd": 0.0, "swap_pop": 0.0, "cd_flash": 0.0, "mut_cd": 0.0,
			"drawn": 2, "next": _random_card(0, 0), "after": _random_card(0, 1),
		},
		{
			"dir": 1.0, "hp": GameData.MAX_HP, "cd": 0.0, "cd_max": start_cd,
			"swap_cd": 0.0, "swap_pop": 0.0, "cd_flash": 0.0, "mut_cd": 0.0,
			"drawn": 2, "next": _random_card(1, 0), "after": _random_card(1, 1),
		},
	]
	_emit_clock(true)

func _emit_clock(force: bool = false) -> void:
	var s: int = int(floor(match_time))
	if not force and s == last_clock_sec:
		return
	last_clock_sec = s
	clock_updated.emit(match_time, stampede)

func _random_card(side: int = -1, drawn_count: int = 99) -> Dictionary:
	var keys: Array[String] = GameData.ANIMAL_KEYS
	var k: String = keys[_rng.randi() % keys.size()]
	var gold_rate: float = float(cfg()["gold_rate"]) + (0.1 if stampede else 0.0)
	if side == 1 and not active_level.is_empty():
		gold_rate += float(active_level.get("enemy_gold_bonus", 0.0))
	var gold: bool = _rng.randf() < gold_rate
	var wild_mut: String = ""
	var allow_wild: bool = (mode_key == "chaos") or (drawn_count >= 3)
	if allow_wild and _rng.randf() < float(cfg()["wild_mut_rate"]):
		wild_mut = "thorny" if GameData.ANIMALS[k]["role"] == "prey" else "frenzied"
	return {"k": k, "gold": gold, "mutation": wild_mut}

func _has_sit(lane: int, id: String) -> bool:
	for s in situations:
		if not bool(s["telegraph"]) and s["id"] == id and (s["lanes"] as Array).has(lane):
			return true
	return false

func _find_unit(uid: int) -> Variant:
	if uid < 0:
		return null
	for u in units:
		if int(u["id"]) == uid:
			return u
	return null

func _init_unit_physics(u: Dictionary, drop_z: float = 34.0) -> void:
	var base: Dictionary = GameData.ANIMALS[u["k"]]
	var mass: float = float(base.get("mass", 1.5))
	if bool(u["gold"]):
		mass *= 1.35
	u["mass"] = mass
	u["restitution"] = float(base.get("restitution", 0.35))
	u["vx"] = 0.0
	u["vy"] = 0.0
	u["x_off"] = 0.0
	u["z"] = drop_z
	u["vz"] = 0.0
	u["rot"] = 0.0
	u["ang_vel"] = 0.0
	u["sx"] = 0.88 if drop_z > 0.0 else 1.0
	u["sy"] = 1.16 if drop_z > 0.0 else 1.0
	u["vsx"] = 0.0
	u["vsy"] = 0.0
	u["walk_phase"] = _rng.randf_range(0.0, TAU)
	u["tail_angle"] = 0.0
	u["tail_vel"] = 0.0
	u["step_timer"] = _rng.randf_range(0.05, 0.24)
	u["wake_timer"] = 0.0
	u["blink_timer"] = _rng.randf_range(1.6, 4.5)
	u["blink_dur"] = 0.0
	u["trail"] = []

func _unit_inv_mass(u: Dictionary) -> float:
	if u["k"] == "croc" and int(u["evo_stage"]) >= 2:
		return 0.0
	var inv_m: float = 1.0 / maxf(0.25, float(u.get("mass", 1.5)))
	if u["k"] == "croc":
		inv_m *= 0.45 if int(u["evo_stage"]) == 1 else 0.65
	return inv_m

func _apply_impulse(u: Dictionary, ix: float, iy: float, iz: float = 0.0, spin: float = 0.0, squash: float = 0.0) -> void:
	var inv_m: float = _unit_inv_mass(u)
	u["vx"] = float(u["vx"]) + ix * inv_m
	u["vy"] = float(u["vy"]) + iy * inv_m
	u["vz"] = float(u["vz"]) + iz * clampf(inv_m, 0.0, 1.35)
	u["ang_vel"] = float(u["ang_vel"]) + spin * clampf(inv_m, 0.0, 1.4)
	if squash != 0.0:
		u["vsx"] = float(u["vsx"]) + squash * 4.2
		u["vsy"] = float(u["vsy"]) - squash * 4.2

func _kick_camera(ix: float, iy: float) -> void:
	cam_vel += Vector2(ix, iy)

func _spawn_particles(x: float, y: float, color: Color, count: int = 6, spd: float = 56.0, vz_min: float = 55.0, vz_max: float = 155.0, bounce: float = 0.46) -> void:
	if particles.size() > 180:
		return
	for _i in count:
		var a: float = _rng.randf_range(0.0, TAU)
		var v: float = spd * _rng.randf_range(0.35, 1.2)
		particles.append({
			"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v,
			"z": _rng.randf_range(2.0, 8.0), "vz": _rng.randf_range(vz_min, vz_max),
			"bounce": bounce, "g_scale": _rng.randf_range(0.85, 1.2), "no_grav": false,
			"r": _rng.randf_range(2.0, 4.4),
			"life": _rng.randf_range(0.34, 0.62), "max_life": 0.62,
			"color": color,
		})

func _spawn_ring(x: float, y: float, color: Color, max_r: float = 46.0) -> void:
	rings.append({"x": x, "y": y, "color": color, "r": 10.0, "max_r": max_r, "life": 0.42, "max_life": 0.42})

func _spawn_slash(x: float, y: float, col: Color, dir_y: float, big: bool = false) -> void:
	if slashes.size() > 28:
		slashes.pop_front()
	var base_ang: float = -PI * 0.5 if dir_y < 0.0 else PI * 0.5
	slashes.append({
		"x": x + _rng.randf_range(-6.0, 6.0),
		"y": y,
		"ang": base_ang + _rng.randf_range(-0.55, 0.55),
		"r": 24.0 if big else 16.5,
		"color": col,
		"life": 0.22 if big else 0.16,
		"max_life": 0.22 if big else 0.16,
		"w": 5.2 if big else 3.4,
	})

func _spawn_crack(x: float, y: float, radius: float = 28.0) -> void:
	if cracks.size() > 14:
		cracks.pop_front()
	var rays: Array[float] = []
	var cnt: int = _rng.randi_range(5, 7)
	for i in cnt:
		rays.append((float(i) / float(cnt)) * TAU + _rng.randf_range(-0.25, 0.25))
	cracks.append({"x": x, "y": y, "r": radius, "rays": rays, "life": 1.15, "max_life": 1.15})

func _spawn_deploy_beam(x: float, y: float, col: Color, heavy: bool = false) -> void:
	if deploy_beams.size() > 12:
		deploy_beams.pop_front()
	deploy_beams.append({"x": x, "y": y, "color": col, "w": 56.0 if heavy else 40.0, "life": 0.34, "max_life": 0.34})
	_spawn_ring(x, y, col, 44.0 if heavy else 32.0)
	if heavy:
		_spawn_crack(x, y, 30.0)
		_spawn_particles(x, y, Color("#e0d2ab"), 10, 72.0, 50.0, 125.0, 0.42)
	else:
		_spawn_particles(x, y, col, 6, 48.0, 35.0, 90.0, 0.35)

func _add_float(x: float, y: float, txt: String, color: Color = Color("#fff8e7"), size: int = 12) -> void:
	if floats.size() > 24:
		floats.pop_front()
	floats.append({
		"x": x, "y": y,
		"vx": _rng.randf_range(-18.0, 18.0),
		"vy": -66.0 if size <= 12 else -88.0,
		"text": txt, "color": color, "size": size,
		"life": 0.92, "max_life": 0.92,
	})

func _trigger_hit_stop(dur: float = 0.032, shake_amt: float = 4.5) -> void:
	hit_stop = maxf(hit_stop, dur)
	shake = maxf(shake, shake_amt)
	_kick_camera(_rng.randf_range(-1.0, 1.0) * shake_amt * 26.0, _rng.randf_range(-1.0, 1.0) * shake_amt * 26.0)

func _discover_evo(k: String, stage: int, x: float, y: float) -> void:
	if discovery == null:
		return
	if discovery.register_evo(k, stage):
		discovery_updated.emit()
		if playing:
			_add_float(x, y - 46.0, "NEW EVO!", Color("#ffe87c"), 11)
			Sfx.discover()

func _discover_mut(mut_id: String, x: float, y: float, show_float: bool = true) -> void:
	if discovery == null or mut_id.is_empty():
		return
	if discovery.register_mut(mut_id):
		discovery_updated.emit()
		if playing and show_float:
			_add_float(x, y - 58.0, "NEW MUT!", Color("#5cf5e0"), 11)
			Sfx.discover()

func _grant_evo_xp(u: Dictionary, amount: float) -> void:
	var side: int = int(u["side"])
	var evo_stage: int = int(u["evo_stage"])
	if side == -1 or evo_stage >= 2:
		return
	var xp_mult: float = float(cfg()["xp_mult"]) * (1.5 if stampede else 1.0)
	u["evo_xp"] = float(u["evo_xp"]) + amount * xp_mult
	var k: String = u["k"]
	while evo_stage < 2 and float(u["evo_xp"]) >= float(GameData.EVO_REQ[k][evo_stage]):
		evo_stage += 1
		u["evo_stage"] = evo_stage
		stats["evos"][side] = int(stats["evos"][side]) + 1
		u["power"] = round(float(u["power"]) * (1.28 if evo_stage == 1 else 1.25) * 10.0) / 10.0
		u["max_hp"] = round(float(u["max_hp"]) * (1.3 if evo_stage == 1 else 1.28))
		u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + round(float(u["max_hp"]) * 0.38))
		if k == "sheep" or k == "deer":
			u["power"] = maxf(3.0 if evo_stage == 1 else 4.5, float(u["power"]))
			var evo_base_spd: float = (62.0 if evo_stage == 1 else 68.0) if k == "sheep" else (104.0 if evo_stage == 1 else 112.0)
			u["speed"] = round(evo_base_spd * float(u.get("spd_mult", 1.0)))
		if k == "tiger" and evo_stage >= 2:
			u["ambush_ready"] = true
		var arm_t: int = int(u.get("armor_tier", 0))
		var arm_mass_m: float = 1.0 + float(arm_t) * 0.08 if arm_t > 0 else 1.0
		u["mass"] = float(GameData.ANIMALS[k]["mass"]) * (1.35 if bool(u["gold"]) else 1.0) * (1.45 if evo_stage == 2 else 1.2) * arm_mass_m * float(u.get("mass_mult", 1.0))
		_apply_impulse(u, 0.0, 0.0, 140.0, 0.0, 1.4)
		var lx: float = float(u["lane"]) * GameData.LW + GameData.LW * 0.5
		_spawn_ring(lx, float(u["y"]), Color("#ffe25a") if evo_stage == 2 else Color("#ffcf48"), 54.0)
		_spawn_particles(lx, float(u["y"]), Color("#ffe25a"), 14, 92.0)
		_add_float(lx, float(u["y"]) - 30.0, GameData.EVO_TITLES[k][evo_stage], Color("#ffe25a"), 14)
		_discover_evo(k, evo_stage, lx, float(u["y"]))
		Sfx.evo(evo_stage)
		_trigger_hit_stop(0.036, 5.5)

func _trigger_climax_mutation(u: Dictionary, mut_id: String) -> void:
	if not str(u["mutation"]).is_empty() or int(u["side"]) == -1:
		return
	var side: int = int(u["side"])
	u["mutation"] = mut_id
	u["mutating"] = null
	u["hazard_exposure"] = 0.0
	stats["muts"][side] = int(stats["muts"][side]) + 1
	var lx: float = float(u["lane"]) * GameData.LW + GameData.LW * 0.5
	var uy: float = float(u["y"])
	var label_txt: String = str(GameData.MUT_LABEL.get(mut_id, "MUTATED!"))
	var col: Color = GameData.MUT_COLOR.get(mut_id, Color("#2ff5d4"))
	var flash_col: Color = GameData.MUT_FLASH_COLOR.get(mut_id, Color("#2ff5d4"))
	if mut_id == "camo":
		u["camo_ambush_ready"] = true

	# Vitality Surge heal (+25% max HP)
	var heal: float = maxf(2.0, round(float(u["max_hp"]) * 0.25))
	u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + heal)

	# Tactical Knockback Pulse against nearby rival units in same lane
	_apply_impulse(u, 0.0, 0.0, 190.0, 0.0, 1.8)
	for v in units:
		if int(v["lane"]) == int(u["lane"]) and int(v["side"]) != side and int(v["side"]) != -1 and absf(float(v["y"]) - uy) <= 72.0:
			var push_dir: float = -1.0 if float(v["y"]) < uy else 1.0
			_apply_impulse(v, _rng.randf_range(-55.0, 55.0), push_dir * 320.0, 210.0, _rng.randf_range(-9.0, 9.0), 1.3)
			v["stun_timer"] = maxf(float(v["stun_timer"]), 0.45)
			v["flash"] = 0.25

	# Visual Climax
	_trigger_hit_stop(0.085, 8.0)
	arena_flash = {"color": flash_col, "alpha": 0.42, "life": 0.45, "max_life": 0.45}
	starbursts.append({"x": lx, "y": uy, "color": col, "life": 0.55, "max_life": 0.55, "rot": _rng.randf_range(0.0, PI)})
	_spawn_ring(lx, uy, col, 68.0)
	_spawn_ring(lx, uy, Color.WHITE, 42.0)

	var p_colors: Array[Color] = []
	if mut_id == "amphibious":
		p_colors.assign([Color("#2ff5d4"), Color("#8ef8ff"), Color.WHITE])
	elif mut_id == "thickHide":
		p_colors.assign([Color("#ff9838"), Color("#ffe25a"), Color("#70655c")])
	else:
		p_colors.assign([Color("#b6ff5e"), Color("#c97bff"), Color("#2e9e56")])
	for i in 32:
		var a: float = (float(i) / 32.0) * TAU + _rng.randf_range(0.0, 0.2)
		var spd: float = _rng.randf_range(50.0, 160.0)
		particles.append({
			"x": lx, "y": uy, "vx": cos(a) * spd, "vy": sin(a) * spd,
			"z": 10.0, "vz": _rng.randf_range(90.0, 220.0), "bounce": 0.5, "g_scale": 1.0, "no_grav": false,
			"r": _rng.randf_range(2.2, 5.0),
			"life": _rng.randf_range(0.45, 0.8), "max_life": 0.8,
			"color": p_colors[i % p_colors.size()],
		})

	_add_float(lx, uy - 30.0, label_txt, col, 14)
	_add_float(lx, uy - 45.0, "+%d HP" % int(heal), Color("#6eff8a"), 11)
	_discover_mut(mut_id, lx, uy)
	var clean_label: String = label_txt.replace("!", "")
	ribbon = {
		"text": "MUTATION! %s -> %s" % [str(GameData.ANIMALS[u["k"]]["name"]).to_upper(), clean_label],
		"color": col, "life": 1.9, "max_life": 1.9,
	}
	Sfx.mut_climax(mut_id)

func _lane_counter_info(card: Dictionary, side: int, lane: int) -> Variant:
	if lane < 0 or lane >= GameData.L:
		return null
	var k: String = card["k"]
	var mut_id: String = str(card.get("mutation", ""))
	var has_enemy_feaster := false
	var has_enemy_mutating := false
	var has_enemy_pred_base := false
	var has_ally_mutating := false
	var has_ally_same := false
	var has_wild := false
	for u in units:
		if int(u["lane"]) != lane:
			continue
		var us: int = int(u["side"])
		if us == -1:
			has_wild = true
		elif us == side:
			if u["mutating"] != null:
				has_ally_mutating = true
			if u["k"] == k:
				has_ally_same = true
		else:
			if int(u["eating_target_id"]) != -1:
				has_enemy_feaster = true
			if u["mutating"] != null:
				has_enemy_mutating = true
			if GameData.ANIMALS[u["k"]]["role"] == "predator" and int(u["evo_stage"]) == 0:
				has_enemy_pred_base = true

	if k == "eagle" and has_enemy_feaster:
		return {"good": true, "tag": "INTERRUPT!"}
	if has_enemy_mutating:
		return {"good": true, "tag": "STOP MUT!"}
	if has_ally_mutating and (k == "sheep" or k == "elephant" or k == "lion"):
		return {"good": true, "tag": "PROTECT!"}
	if mut_id == "thorny" and has_enemy_pred_base:
		return {"good": true, "tag": "TRAP!"}
	if has_wild and GameData.ANIMALS[k]["role"] == "predator":
		return {"good": true, "tag": "FEAST!"}
	if _has_sit(lane, "grazing") and (k == "sheep" or k == "deer"):
		return {"good": true, "tag": "EVO +XP"}
	if (_has_sit(lane, "flood") or _has_sit(lane, "mud")) and (k == "croc" or mut_id == "amphibious"):
		return {"good": true, "tag": "DOMINANT"}
	if _has_sit(lane, "grass") and (k == "tiger" or k == "lion" or mut_id == "camo"):
		return {"good": true, "tag": "AMBUSH"}
	if _has_sit(lane, "drought") and mut_id == "thickHide":
		return {"good": true, "tag": "SHIELD"}
	if has_ally_same:
		return {"good": true, "tag": "PACK x2"}
	return null

func _lane_match_score(k: String, mut_id: String, lane: int) -> float:
	var score: float = 0.0
	for s in situations:
		if not (s["lanes"] as Array).has(lane):
			continue
		var sid: String = s["id"]
		if sid == "grazing" and (k == "sheep" or k == "deer"):
			score += 3.0
		if sid == "wild" and GameData.ANIMALS[k]["role"] == "predator":
			score += 2.5
		if sid == "flood":
			if k == "croc" or mut_id == "amphibious":
				score += 2.0
			elif not bool(GameData.ANIMALS[k]["flying"]):
				score -= 0.5
		if sid == "mud" and (k == "croc" or mut_id == "amphibious"):
			score += 2.0
		if sid == "grass" and (k == "tiger" or k == "lion"):
			score += 2.0
		if sid == "drought" and (mut_id == "thickHide" or k == "lion" or k == "eagle"):
			score += 1.5
	return score

# =========================================================================
# ACTIONS & INPUT
# =========================================================================
func dispatch_action(side: int, action: String, lane: int = -1) -> bool:
	if not playing or paused:
		return false
	if action == "swap":
		return _handle_swap(side)
	if action == "send":
		return _handle_send(side, lane)
	return false

func _handle_swap(side: int) -> bool:
	var p: Dictionary = players[side]
	if float(p["swap_cd"]) > 0.0:
		return false
	var tmp: Dictionary = p["next"]
	p["next"] = p["after"]
	p["after"] = tmp
	p["swap_cd"] = GameData.SWAP_CD
	p["swap_pop"] = 1.0
	Sfx.swap()
	return true

func _handle_send(side: int, lane: int) -> bool:
	var p: Dictionary = players[side]
	if lane < 0 or lane >= GameData.L or float(p["cd"]) > 0.0:
		return false
	var spawn_y: float = GameData.BOT if side == 0 else GameData.TOP
	for existing in units:
		if int(existing["lane"]) == lane and int(existing["side"]) == side and absf(float(existing["y"]) - spawn_y) < GameData.R * 1.85:
			blocked_flash[lane] = 0.25
			return false

	var card: Dictionary = p["next"]
	var k: String = card["k"]
	var is_gold: bool = bool(card["gold"])
	var mut_id: String = str(card.get("mutation", ""))
	var base: Dictionary = GameData.ANIMALS[k]
	var mult: float = 2.0 if is_gold else 1.0
	var armor_tier: int = 0
	var armor_val: int = 0
	var stat_hp_mult: float = 1.0
	var stat_pwr_mult: float = 1.0
	var stat_spd_mult: float = 1.0
	var stat_mass_mult: float = 1.0
	if not active_level.is_empty():
		if side == 0 and campaign_data != null:
			armor_tier = campaign_data.get_tier(k)
			var ti: Dictionary = campaign_data.get_tier_info(armor_tier)
			var eq: Dictionary = campaign_data.get_equipped_bonuses()
			armor_val = int(ti["armor"]) + int(eq["armor"])
			stat_hp_mult = float(ti["hp_mult"]) * (1.0 + float(eq["hp_pct"]))
			stat_pwr_mult = float(ti["pwr_mult"]) * (1.0 + float(eq["pwr_pct"]))
			stat_spd_mult = 1.0 + float(eq["spd_pct"])
			stat_mass_mult = 1.0 + float(eq["mass_pct"])
		elif side == 1:
			armor_tier = int(active_level.get("enemy_tier", 0))
			var ti_e: Dictionary = CampaignData.ARMOR_TIERS[clampi(armor_tier, 0, CampaignData.ARMOR_TIERS.size() - 1)]
			var lv_mult: float = float(active_level.get("enemy_stat_mult", 1.0))
			armor_val = int(ti_e["armor"])
			stat_hp_mult = float(ti_e["hp_mult"]) * lv_mult
			stat_pwr_mult = float(ti_e["pwr_mult"]) * lv_mult
	var final_max_hp: float = round(float(base["hp"]) * mult * stat_hp_mult)
	var final_pwr: float = round(float(base["p"]) * mult * stat_pwr_mult * 10.0) / 10.0
	var final_spd: float = round(float(base["s"]) * stat_spd_mult)
	var u: Dictionary = {
		"id": unit_seq, "side": side, "lane": lane, "y": spawn_y, "k": k, "gold": is_gold,
		"evo_stage": 0, "evo_xp": 0.0, "midline_awarded": false, "tank_dmg_acc": 0.0,
		"armor": armor_val, "armor_tier": armor_tier,
		"spd_mult": stat_spd_mult, "mass_mult": stat_mass_mult,
		"mutation": mut_id, "hazard_exposure": 0.0, "mutating": null,
		"absorbed": null, "camo_ambush_ready": false,
		"power": final_pwr, "hp": final_max_hp, "max_hp": final_max_hp, "speed": final_spd,
		"atk_cd": 0.28, "stun_timer": 0.0, "heat_tick": 0.9, "recharge_cd": 3.4, "slow_timer": 0.0,
		"ambush_ready": (k == "tiger"), "charge_ready": (k == "rhino"),
		"eating_target_id": -1, "eaten_by_id": -1, "eat_progress": 0.0, "eat_duration": 0.0, "chomp_timer": 0.0,
		"lunge": 0.0, "flash": 0.0, "weakened": false, "pack_count": 1, "wobble": _rng.randf_range(0.0, TAU),
		"wild_life": 0.0, "fleeing": false, "ripple_timer": 0.0,
	}
	unit_seq += 1
	_init_unit_physics(u, 22.0 if k == "eagle" else 34.0)
	if armor_tier > 0:
		u["mass"] = float(u["mass"]) * (1.0 + float(armor_tier) * 0.08)
	if stat_mass_mult > 1.0:
		u["mass"] = float(u["mass"]) * stat_mass_mult
	u["vy"] = (-1.0 if side == 0 else 1.0) * float(base["s"]) * 0.65
	units.append(u)

	var lx: float = float(lane) * GameData.LW + GameData.LW * 0.5
	var beam_col: Color = Color("#ffe25a") if is_gold else (Color("#54b8ff") if side == 0 else Color("#ff6b57"))
	_spawn_deploy_beam(lx, spawn_y + (-10.0 if side == 0 else 10.0), beam_col, (k == "elephant" or k == "rhino"))
	if not mut_id.is_empty():
		var wc: Color = Color("#c45cff") if mut_id == "thorny" else Color("#ff6b3d")
		_spawn_ring(lx, spawn_y, wc, 44.0)
		_spawn_particles(lx, spawn_y, wc, 16, 78.0)
		shake = maxf(shake, 3.0)
		_add_float(lx, spawn_y + (-28.0 if side == 0 else 28.0), "RARE THORNY!" if mut_id == "thorny" else "RARE FRENZIED!", wc, 12)
		_discover_mut(mut_id, lx, spawn_y)
		Sfx.wild_spawn(mut_id)
	elif k == "elephant":
		Sfx.thud()
		if side == 0 or two_player:
			Sfx.animal_call(k, lane)
	else:
		if side == 0 or two_player:
			Sfx.deploy(lane)
			Sfx.animal_call(k, lane)

	# Eagle dive: weakens front enemy AND interrupts any feasting enemy predator
	if k == "eagle":
		var enemies: Array[Dictionary] = []
		for v in units:
			if int(v["lane"]) == lane and int(v["side"]) != side and int(v["side"]) != -1:
				enemies.append(v)
		enemies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["y"]) > float(b["y"]) if side == 0 else float(a["y"]) < float(b["y"])
		)
		var target: Variant = null
		for e in enemies:
			if int(e["eating_target_id"]) != -1:
				target = e
				break
		if target == null and not enemies.is_empty():
			target = enemies[0]
		if target != null:
			var t_dict: Dictionary = target
			var drop: float = 6.0 if is_gold else 3.0
			var was_feasting: bool = int(t_dict["eating_target_id"]) != -1
			swoops.append({
				"x0": lx, "y0": spawn_y, "x1": lx, "y1": float(t_dict["y"]),
				"life": 0.3, "max_life": 0.3, "side": side, "interrupt": was_feasting, "gold": is_gold,
			})
			t_dict["power"] = maxf(1.0, float(t_dict["power"]) - drop)
			t_dict["weakened"] = true
			t_dict["flash"] = 0.24
			_spawn_particles(lx, float(t_dict["y"]), Color("#ffc531"), 9, 76.0)

			if was_feasting:
				var victim: Variant = _find_unit(int(t_dict["eating_target_id"]))
				t_dict["eating_target_id"] = -1
				t_dict["eat_progress"] = 0.0
				t_dict["stun_timer"] = 0.95
				t_dict["hp"] = float(t_dict["hp"]) - (5.0 if is_gold else 3.0)
				_apply_impulse(t_dict, _rng.randf_range(-40.0, 40.0), (-290.0 if side == 0 else 290.0), 195.0, _rng.randf_range(-8.0, 8.0), 1.35)
				if victim != null:
					var v_dict: Dictionary = victim
					v_dict["eaten_by_id"] = -1
					if float(v_dict["hp"]) / maxf(1.0, float(v_dict["max_hp"])) > 0.22:
						_apply_impulse(v_dict, 0.0, (-140.0 if side == 0 else 140.0), 120.0, 0.0, 0.9)
					else:
						v_dict["hp"] = 0.0
				_add_float(lx, float(t_dict["y"]) - 24.0, "INTERRUPT!", Color("#ffdf4d"), 12)
				_trigger_hit_stop(0.036, 5.0)
				_kick_camera(0.0, -140.0 if side == 0 else 140.0)
				_grant_evo_xp(u, 1.0)
			else:
				_add_float(lx, float(t_dict["y"]) - 22.0, "SWOOP -%d" % int(drop), Color("#ffd84d"), 11)
				_grant_evo_xp(u, 0.75)
			if float(t_dict["hp"]) <= 0.0:
				stats["kos"][side] = int(stats["kos"][side]) + 1
				_grant_evo_xp(u, 1.0)

	var base_cd: float = float(cfg()["cd"]) * (0.72 if stampede else 1.0)
	p["cd"] = base_cd
	p["cd_max"] = base_cd
	if k == "sheep":
		p["cd"] = maxf(0.25, float(p["cd"]) - 0.45)
		p["cd_flash"] = 0.45
		_add_float(lx, spawn_y + (-10.0 if side == 0 else 10.0), "-0.45s CD", Color("#6eff8a"), 11)
	p["drawn"] = int(p["drawn"]) + 1
	p["next"] = p["after"]
	p["after"] = _random_card(side, int(p["drawn"]))
	return true

func _to_local_event(pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * pos

func _unhandled_input(event: InputEvent) -> void:
	if not playing or paused:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			Sfx.unlock()
			var lp: Vector2 = _to_local_event(mb.position)
			if lp.x < 0.0 or lp.x > GameData.W or lp.y < 0.0 or lp.y > GameData.H:
				return
			if lp.y >= GameData.BOT:
				if lp.x >= 165.0 and lp.x <= 350.0:
					dispatch_action(0, "swap")
				return
			if lp.y <= GameData.TOP:
				if two_player and lp.x >= GameData.W - 350.0 and lp.x <= GameData.W - 165.0:
					dispatch_action(1, "swap")
				return
			var lane: int = clampi(int(lp.x / GameData.LW), 0, GameData.L - 1)
			var side: int = 1 if (two_player and lp.y < GameData.H * 0.5) else 0
			dispatch_action(side, "send", lane)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var lp: Vector2 = _to_local_event(mm.position)
		if lp.y > GameData.TOP and lp.y < GameData.BOT and lp.x >= 0.0 and lp.x <= GameData.W:
			hover_side = 1 if (two_player and lp.y < GameData.H * 0.5) else 0
			hover_lane = clampi(int(lp.x / GameData.LW), 0, GameData.L - 1)
		else:
			hover_lane = -1
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var lp: Vector2 = _to_local_event(st.position)
		if st.pressed:
			Sfx.unlock()
			if lp.x < 0.0 or lp.x > GameData.W or lp.y < 0.0 or lp.y > GameData.H:
				return
			if lp.y >= GameData.BOT:
				if lp.x >= 165.0 and lp.x <= 350.0:
					dispatch_action(0, "swap")
				return
			if lp.y <= GameData.TOP:
				if two_player and lp.x >= GameData.W - 350.0 and lp.x <= GameData.W - 165.0:
					dispatch_action(1, "swap")
				return
			var lane: int = clampi(int(lp.x / GameData.LW), 0, GameData.L - 1)
			var side: int = 1 if (two_player and lp.y < GameData.H * 0.5) else 0
			active_pointers[st.index] = {"side": side, "lane": lane}
			hover_side = side
			hover_lane = lane
		else:
			if active_pointers.has(st.index):
				var entry: Dictionary = active_pointers[st.index]
				active_pointers.erase(st.index)
				if active_pointers.is_empty():
					hover_lane = -1
				if int(entry["lane"]) >= 0:
					dispatch_action(int(entry["side"]), "send", int(entry["lane"]))
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if active_pointers.has(sd.index):
			var lp: Vector2 = _to_local_event(sd.position)
			var entry: Dictionary = active_pointers[sd.index]
			if lp.y > GameData.TOP and lp.y < GameData.BOT and lp.x >= 0.0 and lp.x <= GameData.W:
				entry["lane"] = clampi(int(lp.x / GameData.LW), 0, GameData.L - 1)
				hover_side = int(entry["side"])
				hover_lane = int(entry["lane"])
			else:
				entry["lane"] = -1
				hover_lane = -1

# =========================================================================
# DYNAMIC SITUATIONS
# =========================================================================
func _queue_situation() -> void:
	if not bool(cfg()["situations"]) or situations.size() >= int(cfg()["max_active"]):
		return
	var active_ids: Dictionary = {}
	for s in situations:
		active_ids[s["id"]] = true
	var choices: Array[String] = []
	for k in GameData.SIT_KEYS:
		if not active_ids.has(k):
			choices.append(k)
	var id: String = choices[_rng.randi() % choices.size()] if not choices.is_empty() else GameData.SIT_KEYS[0]
	var def: Dictionary = GameData.SITUATIONS[id]

	var lanes: Array[int] = []
	if id == "dust" or id == "drought":
		lanes.assign([0, 1, 2, 3, 4])
	elif id == "flood":
		var start_l: int = _rng.randi() % 4
		if _rng.randf() < 0.7:
			lanes.assign([start_l, start_l + 1])
		else:
			lanes.assign([start_l])
	else:
		var a: int = _rng.randi() % GameData.L
		if _rng.randf() < 0.65:
			var b: int = (a + 1 + (_rng.randi() % 3)) % GameData.L
			lanes.assign([a, b])
			lanes.sort()
		else:
			lanes.assign([a])

	var dur: float = float(def["dur"])
	situations.append({
		"id": id, "lanes": lanes, "def": def, "telegraph": true,
		"timer": GameData.TELEGRAPH_TIME, "max_dur": dur, "active_dur": dur,
	})
	Sfx.warn()

func _activate_situation(s: Dictionary) -> void:
	s["telegraph"] = false
	s["timer"] = float(s["active_dur"])
	var id: String = s["id"]
	if id == "flood":
		Sfx.splash()
	elif id == "dust":
		Sfx.wind()
	elif id == "mud":
		Sfx.mud()
	elif id == "wild":
		var lanes: Array = s["lanes"]
		for idx in lanes.size():
			var lane: int = int(lanes[idx])
			var kind: String = "sheep" if _rng.randf() < 0.55 else "deer"
			var base: Dictionary = GameData.ANIMALS[kind]
			var wu: Dictionary = {
				"id": unit_seq, "side": -1, "lane": lane, "y": GameData.H * 0.5 + (-18.0 if idx == 0 else 18.0),
				"k": kind, "gold": false, "evo_stage": 0, "evo_xp": 0.0, "midline_awarded": true, "tank_dmg_acc": 0.0,
				"mutation": "", "hazard_exposure": 0.0, "mutating": null, "absorbed": null, "camo_ambush_ready": false,
				"power": float(base["p"]), "hp": float(base["hp"]), "max_hp": float(base["hp"]), "speed": float(base["s"]),
				"atk_cd": 1.0, "stun_timer": 0.0, "heat_tick": 1.0, "recharge_cd": 9.0, "slow_timer": 0.0,
				"ambush_ready": false, "charge_ready": false,
				"eating_target_id": -1, "eaten_by_id": -1, "eat_progress": 0.0, "eat_duration": 0.0, "chomp_timer": 0.0,
				"lunge": 0.0, "flash": 0.0, "weakened": false, "pack_count": 1, "wobble": float(idx) * PI,
				"wild_life": 11.0, "fleeing": false, "ripple_timer": 0.0,
			}
			_init_unit_physics(wu, 28.0)
			wu["vz"] = 95.0
			units.append(wu)
			unit_seq += 1
			_add_float(float(lane) * GameData.LW + GameData.LW * 0.5, GameData.H * 0.5 - 26.0, "WILD %s!" % kind.to_upper(), Color("#ffce54"), 11)

# =========================================================================
# SMART AI
# =========================================================================
func _run_ai() -> void:
	var p: Dictionary = players[1]
	if float(p["cd"]) > 0.0:
		return
	var diff: Dictionary = GameData.AI_DIFFS[ai_diff_key]

	if _rng.randf() > float(diff["smart_focus"]):
		var threat_list: Array[Dictionary] = []
		for u in units:
			if int(u["side"]) == 0:
				threat_list.append(u)
		threat_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
		var pick: int = int(threat_list[0]["lane"]) if (not threat_list.is_empty() and _rng.randf() < 0.6) else (_rng.randi() % GameData.L)
		dispatch_action(1, "send", pick)
		return

	var b1_l: int = 0
	var b1_s: float = -999.0
	var b2_l: int = 0
	var b2_s: float = -999.0
	for l in GameData.L:
		var s1: float = _score_card_lane(p["next"], l)
		var s2: float = _score_card_lane(p["after"], l)
		if s1 > b1_s:
			b1_s = s1
			b1_l = l
		if s2 > b2_s:
			b2_s = s2
			b2_l = l

	if float(p["swap_cd"]) <= 0.0 and b2_s > b1_s + float(diff["swap_bias"]):
		dispatch_action(1, "swap")
		dispatch_action(1, "send", b2_l)
	elif b1_s > -900.0:
		dispatch_action(1, "send", b1_l)

func _score_card_lane(card: Dictionary, l: int) -> float:
	var k: String = card["k"]
	var mut_id: String = str(card.get("mutation", ""))
	var is_gold: bool = bool(card["gold"])
	var role: String = GameData.ANIMALS[k]["role"]
	var enemies: Array[Dictionary] = []
	var allies: Array[Dictionary] = []
	var wilds: Array[Dictionary] = []
	for u in units:
		if int(u["lane"]) != l:
			continue
		var us: int = int(u["side"])
		if us == 1 and absf(float(u["y"]) - GameData.TOP) < GameData.R * 1.85:
			return -999.0
		if us == 0:
			enemies.append(u)
		elif us == 1:
			allies.append(u)
		else:
			wilds.append(u)

	var sc: float = _rng.randf_range(0.0, 7.0) + _lane_match_score(k, mut_id, l) * 16.0
	if allies.any(func(a: Dictionary) -> bool: return a["k"] == k):
		sc += 12.0
	if not wilds.is_empty() and role == "predator":
		sc += 32.0
	if _has_sit(l, "grazing") and (k == "sheep" or k == "deer"):
		sc += 26.0

	if not enemies.is_empty():
		var closest: Dictionary = enemies[0]
		for e in enemies:
			if float(e["y"]) < float(closest["y"]):
				closest = e
		var urgency: float = maxf(0.0, (GameData.BOT - float(closest["y"])) / (GameData.BOT - GameData.TOP))
		sc += 18.0 + urgency * 36.0
		if enemies.any(func(e: Dictionary) -> bool: return e["mutating"] != null):
			if k == "tiger" or k == "rhino" or k == "eagle" or is_gold:
				sc += 44.0
			else:
				sc += 22.0
		if k == "eagle" and enemies.any(func(e: Dictionary) -> bool: return int(e["eating_target_id"]) != -1):
			sc += 52.0
		if mut_id == "thorny" and enemies.any(func(e: Dictionary) -> bool: return GameData.ANIMALS[e["k"]]["role"] == "predator" and int(e["evo_stage"]) == 0):
			sc += 34.0
		if role == "predator" and enemies.any(func(e: Dictionary) -> bool: return GameData.ANIMALS[e["k"]]["role"] == "prey" and int(e["evo_stage"]) == 0 and str(e["mutation"]) != "thorny"):
			sc += 30.0
		if enemies.any(func(e: Dictionary) -> bool: return int(e["eating_target_id"]) != -1) and (role == "heavy" or is_gold):
			sc += 30.0
	elif allies.is_empty() and (k == "deer" or k == "tiger"):
		sc += 18.0

	if allies.any(func(a: Dictionary) -> bool: return a["mutating"] != null) and (k == "sheep" or k == "elephant" or k == "lion"):
		sc += 38.0
	return sc

# =========================================================================
# SIMULATION STEP
# =========================================================================
func step(dt: float) -> void:
	anim_time += dt
	match_time += dt
	if not stampede and match_time >= GameData.STAMPEDE_TIME:
		stampede = true
		arena_flash = {"color": Color("#ff7b3b"), "alpha": 0.45, "life": 0.6, "max_life": 0.6}
		shake = 6.0
		ribbon = {"text": "STAMPEDE! FAST CD • +GOLD • 1.5x EVO", "color": Color("#ff9642"), "life": 2.8, "max_life": 2.8}
		Sfx.stampede()
		_emit_clock(true)
	else:
		_emit_clock(false)

	shake = maxf(0.0, shake - dt * 22.0)
	var cam_acc: Vector2 = -cam_pos * GameData.CAM_SPRING_K - cam_vel * GameData.CAM_SPRING_DAMP
	cam_vel += cam_acc * dt
	cam_pos += cam_vel * dt

	# Dynamic wind vector (gusts hard during Dust Storm)
	var dust_active: bool = situations.any(func(s: Dictionary) -> bool: return not bool(s["telegraph"]) and s["id"] == "dust")
	var target_wind: float = (sin(anim_time * 1.45) * GameData.DUST_WIND_ACCEL + 32.0) if dust_active else (sin(anim_time * 0.55) * 6.0)
	wind_x = lerpf(wind_x, target_wind, minf(1.0, dt * 3.0))
	for pt in pollen:
		var px: float = float(pt["x"]) + (float(pt["vx"]) + wind_x * (1.8 if dust_active else 0.35)) * dt
		var py: float = float(pt["y"]) + (float(pt["vy"]) + sin(anim_time * 1.6 + float(pt["phase"])) * 9.0) * dt
		if px > GameData.W + 8.0: px = -8.0
		elif px < -8.0: px = GameData.W + 8.0
		if py > GameData.BOT: py = GameData.TOP + 2.0
		elif py < GameData.TOP: py = GameData.BOT - 2.0
		pt["x"] = px
		pt["y"] = py
	base_flash[0] = maxf(0.0, base_flash[0] - dt)
	base_flash[1] = maxf(0.0, base_flash[1] - dt)
	for i in GameData.L:
		blocked_flash[i] = maxf(0.0, blocked_flash[i] - dt)

	var kept_rings: Array[Dictionary] = []
	for r in rings:
		r["life"] = float(r["life"]) - dt
		r["r"] = float(r["max_r"]) * (1.0 - float(r["life"]) / float(r["max_life"]))
		if float(r["life"]) > 0.0:
			kept_rings.append(r)
	rings = kept_rings

	var kept_sb: Array[Dictionary] = []
	for sb in starbursts:
		sb["life"] = float(sb["life"]) - dt
		sb["rot"] = float(sb["rot"]) + dt * 1.4
		if float(sb["life"]) > 0.0:
			kept_sb.append(sb)
	starbursts = kept_sb

	var kept_sw: Array[Dictionary] = []
	for sw in swoops:
		sw["life"] = float(sw["life"]) - dt
		if float(sw["life"]) > 0.0:
			kept_sw.append(sw)
	swoops = kept_sw

	if float(arena_flash["life"]) > 0.0:
		arena_flash["life"] = float(arena_flash["life"]) - dt
		arena_flash["alpha"] = 0.42 * maxf(0.0, float(arena_flash["life"]) / float(arena_flash["max_life"]))
	if ribbon != null:
		var rb: Dictionary = ribbon
		rb["life"] = float(rb["life"]) - dt
		if float(rb["life"]) <= 0.0:
			ribbon = null

	if hit_stop > 0.0:
		hit_stop = maxf(0.0, hit_stop - dt)
		return

	# Situations lifecycle
	if bool(cfg()["situations"]):
		next_sit_timer -= dt
		if next_sit_timer <= 0.0 and situations.size() < int(cfg()["max_active"]):
			_queue_situation()
			next_sit_timer = _rng.randf_range(float(cfg()["sit_min"]), float(cfg()["sit_max"]))
		var kept_sits: Array[Dictionary] = []
		for s in situations:
			s["timer"] = float(s["timer"]) - dt
			if bool(s["telegraph"]) and float(s["timer"]) <= 0.0:
				_activate_situation(s)
				kept_sits.append(s)
			elif float(s["timer"]) > 0.0:
				kept_sits.append(s)
		situations = kept_sits

	# Cooldown ticks (Territory Momentum >= 3 lanes gives +18% CD speed)
	for i in 2:
		var p: Dictionary = players[i]
		var rate: float = 1.18 if momentum_count[i] >= 3 else 1.0
		p["cd"] = maxf(0.0, float(p["cd"]) - dt * rate)
		p["swap_cd"] = maxf(0.0, float(p["swap_cd"]) - dt)
		p["swap_pop"] = maxf(0.0, float(p["swap_pop"]) - dt * 6.0)
		p["cd_flash"] = maxf(0.0, float(p["cd_flash"]) - dt)
		p["mut_cd"] = maxf(0.0, float(p["mut_cd"]) - dt)

	# Per-unit timers, evolution triggers & rare mutation progression
	for u in units:
		u["stun_timer"] = maxf(0.0, float(u["stun_timer"]) - dt)
		u["slow_timer"] = maxf(0.0, float(u["slow_timer"]) - dt)
		u["lunge"] = maxf(0.0, float(u["lunge"]) - dt * 6.0)
		u["flash"] = maxf(0.0, float(u["flash"]) - dt)
		u["wobble"] = float(u["wobble"]) + dt * 7.0
		_step_unit_springs(u, dt)

		if u["absorbed"] != null:
			var ab: Dictionary = u["absorbed"]
			ab["t"] = float(ab["t"]) - dt
			if float(ab["t"]) <= 0.0:
				u["absorbed"] = null

		var side: int = int(u["side"])
		var lane: int = int(u["lane"])
		var k: String = u["k"]
		var uy: float = float(u["y"])
		var lx: float = float(lane) * GameData.LW + GameData.LW * 0.5

		if side == -1 and int(u["eaten_by_id"]) == -1:
			u["wild_life"] = float(u["wild_life"]) - dt
			if float(u["wild_life"]) <= 0.0:
				u["fleeing"] = true

		# Clear stale eating links
		if int(u["eaten_by_id"]) != -1:
			var pred_chk: Variant = _find_unit(int(u["eaten_by_id"]))
			if pred_chk == null or float(pred_chk["hp"]) <= 0.0 or int(pred_chk["eating_target_id"]) != int(u["id"]):
				u["eaten_by_id"] = -1
		if int(u["eating_target_id"]) != -1:
			var prey_chk: Variant = _find_unit(int(u["eating_target_id"]))
			if prey_chk == null or float(prey_chk["hp"]) <= 0.0 or int(prey_chk["lane"]) != lane or absf(float(prey_chk["y"]) - uy) > GameData.R * 2.8:
				u["eating_target_id"] = -1
				u["eat_progress"] = 0.0

		# Prey midline crossing evolution trigger (+1.5 XP once; +0.12 XP/s in rival half)
		if side != -1 and (k == "sheep" or k == "deer"):
			var in_rival_half: bool = (side == 0 and uy < GameData.H * 0.5) or (side == 1 and uy > GameData.H * 0.5)
			if in_rival_half:
				if not bool(u["midline_awarded"]):
					u["midline_awarded"] = true
					_grant_evo_xp(u, 1.5)
				_grant_evo_xp(u, 0.12 * dt)

		# Lush Grazing Patch heals Sheep/Deer & grants slow Evo XP (+0.25/s)
		if _has_sit(lane, "grazing") and int(u["eaten_by_id"]) == -1 and (k == "sheep" or k == "deer"):
			u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + 1.4 * dt)
			_grant_evo_xp(u, 0.25 * dt)

		# Drought Heatwave minor drain on unadapted ground units
		if _has_sit(lane, "drought") and side != -1 and not bool(GameData.ANIMALS[k]["flying"]) and str(u["mutation"]) != "thickHide":
			u["heat_tick"] = float(u["heat_tick"]) - dt
			if float(u["heat_tick"]) <= 0.0:
				u["heat_tick"] = 1.4
				u["hp"] = maxf(1.0, float(u["hp"]) - 1.0)
				_add_float(lx, uy - 16.0, "-1 HEAT", Color("#ff9642"), 10)

		# Active Mutation Struggle (2.8s build-up)
		if u["mutating"] != null:
			var m: Dictionary = u["mutating"]
			m["t"] = float(m["t"]) + dt
			var prog: float = clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
			var pulse_interval: float = 0.22 if prog > 0.65 else 0.55
			if float(m["t"]) - float(m["last_pulse"]) >= pulse_interval:
				m["last_pulse"] = float(m["t"])
				var p_col: Color = GameData.MUT_COLOR.get(m["type"], Color("#2ff5d4"))
				_spawn_ring(lx, uy, p_col, 34.0 + prog * 18.0)
				Sfx.mut_tick(prog)
			if _rng.randf() < (0.35 + prog * 0.45):
				var a: float = _rng.randf_range(0.0, TAU)
				var dist: float = _rng.randf_range(32.0, 46.0)
				var m_type: String = m["type"]
				var p_col2: Color = Color("#2ff5d4") if m_type == "amphibious" else (Color("#ff9838") if m_type == "thickHide" else Color("#c97bff"))
				particles.append({
					"x": lx + cos(a) * dist, "y": uy + sin(a) * dist,
					"vx": -cos(a) * dist * 2.2, "vy": -sin(a) * dist * 2.2,
					"z": 6.0, "vz": 0.0, "bounce": 0.0, "g_scale": 0.0, "no_grav": true,
					"r": 2.0, "life": 0.36, "max_life": 0.36, "color": p_col2,
				})
			if float(m["t"]) >= float(m["dur"]):
				_trigger_climax_mutation(u, m["type"])
		elif str(u["mutation"]).is_empty() and side != -1 and not bool(GameData.ANIMALS[k]["flying"]) and bool(cfg()["situations"]):
			var target_mut: String = ""
			if _has_sit(lane, "flood") or _has_sit(lane, "mud"):
				target_mut = "amphibious"
			elif _has_sit(lane, "drought"):
				target_mut = "thickHide"
			elif _has_sit(lane, "dust") or _has_sit(lane, "grass"):
				target_mut = "camo"
			if not target_mut.is_empty():
				u["hazard_exposure"] = float(u["hazard_exposure"]) + dt
				var tp: Dictionary = players[side]
				var team_busy: bool = units.any(func(v: Dictionary) -> bool: return int(v["side"]) == side and v["mutating"] != null)
				if float(u["hazard_exposure"]) >= float(cfg()["adapt_min_exp"]) and float(tp["mut_cd"]) <= 0.0 and not team_busy:
					if _rng.randf() < dt * float(cfg()["adapt_chance"]):
						u["mutating"] = {"type": target_mut, "t": 0.0, "dur": GameData.MUTATE_STRUGGLE_DUR, "last_pulse": 0.0}
						tp["mut_cd"] = float(cfg()["mut_team_cd"])
						_add_float(lx, uy - 30.0, "ADAPTING...", Color("#2ff5d4"), 11)
						Sfx.mut_tick(0.0)
			else:
				u["hazard_exposure"] = maxf(0.0, float(u["hazard_exposure"]) - dt * 0.5)

		# Amphibious water ripple rings
		if str(u["mutation"]) == "amphibious" and (_has_sit(lane, "flood") or _has_sit(lane, "mud")):
			u["ripple_timer"] = float(u["ripple_timer"]) - dt
			if float(u["ripple_timer"]) <= 0.0:
				u["ripple_timer"] = 0.7
				_spawn_ring(lx, uy, Color(0.431, 0.961, 1.0, 0.65), 30.0)

	# Per-lane resolution
	var ctrl0: int = 0
	var ctrl1: int = 0
	var mid: float = GameData.H * 0.5
	for l in GameData.L:
		var lane_units: Array[Dictionary] = []
		for u in units:
			if int(u["lane"]) == l and not bool(u["fleeing"]):
				lane_units.append(u)
		lane_units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) > float(b["y"]))

		var u0_lead: Variant = null
		var u1_lead: Variant = null
		for u in lane_units:
			var s_u: int = int(u["side"])
			if s_u == 0:
				if u0_lead == null or float(u["y"]) < float(u0_lead["y"]):
					u0_lead = u
			elif s_u == 1:
				if u1_lead == null or float(u["y"]) > float(u1_lead["y"]):
					u1_lead = u

		if u0_lead != null and (u1_lead == null or (mid - float(u0_lead["y"])) > (float(u1_lead["y"]) - mid)) and float(u0_lead["y"]) < mid - 10.0:
			lane_control[l] = 0
			ctrl0 += 1
		elif u1_lead != null and float(u1_lead["y"]) > mid + 10.0:
			lane_control[l] = 1
			ctrl1 += 1
		else:
			lane_control[l] = -1

		if lane_units.is_empty():
			continue

		for u in lane_units:
			if int(u["side"]) == -1:
				u["pack_count"] = 1
			else:
				var cnt: int = 0
				for v in lane_units:
					if int(v["side"]) == int(u["side"]) and v["k"] == u["k"]:
						cnt += 1
				u["pack_count"] = cnt

		var flood: bool = _has_sit(l, "flood")
		var dust: bool = _has_sit(l, "dust")
		var grass: bool = _has_sit(l, "grass")
		var mud: bool = _has_sit(l, "mud")
		var lion_push: Array[float] = [1.0, 1.0]
		var lion_atk_spd: Array[float] = [1.0, 1.0]
		for s in 2:
			var best_lion: Variant = null
			for u in lane_units:
				if int(u["side"]) == s and u["k"] == "lion":
					if best_lion == null or int(u["evo_stage"]) > int(best_lion["evo_stage"]):
						best_lion = u
			if best_lion != null:
				var stg: int = int(best_lion["evo_stage"])
				lion_push[s] = 1.55 if stg == 2 else (1.4 if stg == 1 else 1.25)
				if stg == 2:
					lion_atk_spd[s] = 1.2

		# Contact groups
		var groups: Array = []
		for u in lane_units:
			if not groups.is_empty():
				var g_arr: Array = groups[groups.size() - 1]
				var prev: Dictionary = g_arr[g_arr.size() - 1]
				if float(prev["y"]) - float(u["y"]) <= GameData.R * 2.0 + 3.0:
					g_arr.append(u)
					continue
			groups.append([u])

		var lx: float = float(l) * GameData.LW + GameData.LW * 0.5
		for g_arr in groups:
			var grp: Array = g_arr
			var has0: bool = false
			var has1: bool = false
			var has_n: bool = false
			for u in grp:
				var s_u: int = int(u["side"])
				if s_u == 0: has0 = true
				elif s_u == 1: has1 = true
				else: has_n = true

			if (has0 and has1) or ((has0 or has1) and has_n):
				var f_a: Variant = null
				var f_b: Variant = null
				for i in grp.size() - 1:
					if int(grp[i]["side"]) != int(grp[i + 1]["side"]):
						f_a = grp[i]
						f_b = grp[i + 1]
						break

				var active_eat: bool = false
				if f_a != null and f_b != null:
					var ua: Dictionary = f_a
					var ub: Dictionary = f_b
					var r_a: String = GameData.ANIMALS[ua["k"]]["role"]
					var r_b: String = GameData.ANIMALS[ub["k"]]["role"]
					var pred: Variant = null
					var prey: Variant = null
					if r_a == "predator" and int(ua["side"]) != -1 and r_b == "prey" and int(ub["evo_stage"]) == 0 and float(ua["stun_timer"]) <= 0.0:
						pred = ua
						prey = ub
					elif r_b == "predator" and int(ub["side"]) != -1 and r_a == "prey" and int(ua["evo_stage"]) == 0 and float(ub["stun_timer"]) <= 0.0:
						pred = ub
						prey = ua

					if pred != null and prey != null:
						active_eat = true
						var pd: Dictionary = pred
						var py: Dictionary = prey
						if int(pd["eating_target_id"]) != int(py["id"]):
							pd["eating_target_id"] = int(py["id"])
							py["eaten_by_id"] = int(pd["id"])
							pd["eat_progress"] = 0.0
							var dur: float = float(GameData.ANIMALS[py["k"]]["eat_time"])
							if bool(pd["gold"]): dur *= 0.85
							if str(pd["mutation"]) == "frenzied": dur *= 0.55
							if pd["k"] == "croc" and int(pd["evo_stage"]) == 1: dur *= 0.7
							if pd["k"] == "croc" and int(pd["evo_stage"]) >= 2: dur *= 0.5
							pd["eat_duration"] = dur
							pd["chomp_timer"] = 0.08
							_add_float(lx, (float(pd["y"]) + float(py["y"])) * 0.5, "FEASTING", Color("#ff9d42"), 11)
						pd["eat_progress"] = float(pd["eat_progress"]) + dt / maxf(0.1, float(pd["eat_duration"]))
						pd["chomp_timer"] = float(pd["chomp_timer"]) - dt
						py["hp"] = maxf(1.0, ceil(float(py["max_hp"]) * (1.0 - float(pd["eat_progress"]))))

						if float(pd["chomp_timer"]) <= 0.0:
							pd["chomp_timer"] = 0.34
							pd["lunge"] = 1.0
							py["flash"] = 0.14
							_apply_impulse(pd, 0.0, 0.0, 35.0, 0.0, 1.05)
							_apply_impulse(py, _rng.randf_range(-28.0, 28.0), 0.0, 48.0, _rng.randf_range(-5.0, 5.0), 0.9)
							if str(py["mutation"]) == "thorny":
								pd["hp"] = float(pd["hp"]) - 1.2
								_spawn_particles(lx, float(pd["y"]), Color("#c45cff"), 5, 48.0)
								Sfx.poison()
							else:
								_spawn_particles(lx, float(py["y"]), Color.WHITE if py["k"] == "sheep" else Color("#d99b52"), 4, 46.0)
								Sfx.chomp()

						if float(pd["eat_progress"]) >= 1.0:
							py["hp"] = 0.0
							pd["eating_target_id"] = -1
							pd["eat_progress"] = 0.0
							var ps: int = int(pd["side"])
							stats["eats"][ps] = int(stats["eats"][ps]) + 1
							if str(py["mutation"]) == "thorny":
								var burst: float = round(float(pd["max_hp"]) * 0.28)
								pd["hp"] = float(pd["hp"]) - burst
								pd["stun_timer"] = 0.65
								_apply_impulse(pd, _rng.randf_range(-40.0, 40.0), (140.0 if ps == 0 else -140.0), 175.0, _rng.randf_range(-7.0, 7.0), 1.4)
								_spawn_particles(lx, float(pd["y"]), Color("#c45cff"), 14, 85.0)
								_add_float(lx, float(pd["y"]) - 24.0, "POISONED! -%d" % int(burst), Color("#d978ff"), 12)
								Sfx.poison()
								_trigger_hit_stop(0.032, 4.5)
							else:
								var heal: float = round(float(pd["max_hp"]) * 0.2)
								pd["hp"] = minf(float(pd["max_hp"]), float(pd["hp"]) + heal)
								_add_float(lx, float(pd["y"]) - 22.0, "+%d HP" % int(heal), Color("#6eff8a"), 11)
								if py["k"] == "deer":
									pd["absorbed"] = {"type": "swift", "t": GameData.ABSORB_DUR}
									_add_float(lx, float(pd["y"]) - 36.0, "+SWIFT!", Color("#69e8ff"), 12)
									Sfx.absorb()
								elif py["k"] == "sheep":
									pd["absorbed"] = {"type": "wool", "t": GameData.ABSORB_DUR}
									_add_float(lx, float(pd["y"]) - 36.0, "+WOOL!", Color("#fff8e7"), 12)
									Sfx.absorb()
								if pd["k"] == "tiger" and int(pd["evo_stage"]) >= 2:
									pd["ambush_ready"] = true
								_grant_evo_xp(pd, 1.0)
					elif int(ua["side"]) != -1 and int(ub["side"]) != -1:
						# Head-to-head combat
						for pair in [[ua, ub], [ub, ua]]:
							var att: Dictionary = pair[0]
							var def: Dictionary = pair[1]
							if float(att["hp"]) <= 0.0 or float(def["hp"]) <= 0.0 or float(att["stun_timer"]) > 0.0:
								continue
							var att_s: int = int(att["side"])
							var def_s: int = int(def["side"])
							var atk_rate: float = 1.18 if int(att["pack_count"]) >= 2 else 1.0
							atk_rate *= lion_atk_spd[att_s]
							if str(att["mutation"]) == "frenzied": atk_rate *= 1.2
							if att["absorbed"] != null and str(att["absorbed"]["type"]) == "swift": atk_rate *= 1.2
							if float(att["slow_timer"]) > 0.0: atk_rate *= 0.65

							# Juggernaut Rhino periodic mini-recharge
							if att["k"] == "rhino" and int(att["evo_stage"]) >= 2 and not bool(att["charge_ready"]):
								att["recharge_cd"] = float(att["recharge_cd"]) - dt
								if float(att["recharge_cd"]) <= 0.0:
									att["charge_ready"] = true
									att["recharge_cd"] = 3.4

							att["atk_cd"] = float(att["atk_cd"]) - dt * atk_rate
							if float(att["atk_cd"]) <= 0.0:
								att["atk_cd"] = 0.56
								att["lunge"] = 1.0
								def["flash"] = 0.14
								# Stretch forward on attack, squash defender on contact
								att["vsx"] = float(att["vsx"]) - 3.6
								att["vsy"] = float(att["vsy"]) + 3.8
								var push_sgn: float = -1.0 if att_s == 0 else 1.0
								_apply_impulse(def, _rng.randf_range(-26.0, 26.0), push_sgn * 58.0, 22.0, _rng.randf_range(-2.8, 2.8), 1.0)
								var dmg: float = float(att["power"]) * lion_push[att_s] * 0.55
								if att["k"] == "deer" and int(att["evo_stage"]) >= 1 and GameData.ANIMALS[def["k"]]["role"] == "predator":
									dmg *= 1.45
								if bool(att["ambush_ready"]) or bool(att["camo_ambush_ready"]):
									var is_camo: bool = bool(att["camo_ambush_ready"])
									att["ambush_ready"] = false
									att["camo_ambush_ready"] = false
									dmg *= 1.8 if is_camo else 1.75
									_apply_impulse(def, _rng.randf_range(-40.0, 40.0), push_sgn * 165.0, 125.0, _rng.randf_range(-5.5, 5.5), 1.4)
									_kick_camera(0.0, push_sgn * 110.0)
									_add_float(lx, float(def["y"]) - 22.0, "AMBUSH!", Color("#8ef564") if is_camo else Color("#ff9233"), 11)
								var is_rhino: bool = false
								if bool(att["charge_ready"]) or (att["k"] == "sheep" and int(att["evo_stage"]) >= 1 and _rng.randf() < 0.35):
									is_rhino = bool(att["charge_ready"])
									if is_rhino:
										att["charge_ready"] = false
									var imp_mag: float = 0.0
									var launch_z: float = 0.0
									if not (def["k"] == "croc" and int(def["evo_stage"]) >= 2):
										if is_rhino:
											imp_mag = 290.0 if int(att["evo_stage"]) >= 1 else 220.0
											launch_z = 195.0 if int(att["evo_stage"]) >= 1 else 155.0
										else:
											imp_mag = 195.0 if int(att["evo_stage"]) >= 2 else 145.0
											launch_z = 115.0
									_apply_impulse(def, _rng.randf_range(-52.0, 52.0), push_sgn * imp_mag, launch_z, _rng.randf_range(-9.5, 9.5), 1.65)
									_apply_impulse(att, 0.0, -push_sgn * 95.0, 0.0, 0.0, 1.1)
									if is_rhino:
										def["stun_timer"] = 0.45 if int(att["evo_stage"]) >= 1 else 0.32
										dmg *= 1.45
										Sfx.charge()
										_add_float(lx, float(def["y"]) - 22.0, "CHARGE!", Color("#ffe066"), 12)
										_trigger_hit_stop(0.032, 4.5)
										_kick_camera(0.0, push_sgn * 195.0)
										_spawn_ring(lx, (float(att["y"]) + float(def["y"])) * 0.5, Color("#ffe066"), 48.0)
									else:
										_add_float(lx, float(def["y"]) - 20.0, "RAM!", Color("#ffe066"), 11)
								elif att["k"] == "elephant" and int(att["evo_stage"]) >= 2:
									def["slow_timer"] = 1.6
									_apply_impulse(def, 0.0, push_sgn * 180.0, 140.0, _rng.randf_range(-4.0, 4.0), 1.5)
									_kick_camera(0.0, push_sgn * 150.0)
									_spawn_ring(lx, float(def["y"]), Color("#e6d8a8"), 38.0)
									Sfx.thud()
								elif bool(att["gold"]) and bool(def["gold"]):
									_trigger_hit_stop(0.028, 3.5)
									Sfx.hit()
								elif att["k"] == "elephant":
									_kick_camera(0.0, push_sgn * 80.0)
									Sfx.thud()
								else:
									Sfx.hit()

								if int(def["eating_target_id"]) != -1 and not grass: dmg *= 1.35
								if def["mutating"] != null: dmg *= 1.2
								if str(def["mutation"]) == "thickHide": dmg *= 0.7
								if def["absorbed"] != null and str(def["absorbed"]["type"]) == "wool": dmg *= 0.65
								var def_armor: int = int(def.get("armor", 0))
								if def_armor > 0:
									dmg *= CampaignData.armor_damage_mult(def_armor)
									var a_tier_c: Color = CampaignData.ARMOR_TIERS[clampi(int(def.get("armor_tier", 0)), 0, CampaignData.ARMOR_TIERS.size() - 1)]["color"]
									_spawn_particles(lx, float(def["y"]), a_tier_c, 3, 62.0, 55.0, 120.0, 0.55)

								var final_dmg: float = maxf(1.0, round(dmg))
								def["hp"] = float(def["hp"]) - final_dmg
								var hit_mid_y: float = (float(att["y"]) + float(def["y"])) * 0.5
								var sl_col: Color = Color("#ffe25a") if (bool(att["gold"]) or is_rhino) else (Color("#82d8ff") if att_s == 0 else Color("#ff8b78"))
								_spawn_slash(lx, hit_mid_y, sl_col, push_sgn, is_rhino or att["k"] == "elephant" or bool(att["gold"]))
								if is_rhino or att["k"] == "elephant":
									_spawn_crack(lx, float(def["y"]), 26.0)
								_spawn_particles(lx, hit_mid_y, Color("#ffe066"), 6 if is_rhino else 4, 68.0 if is_rhino else 50.0)
								_add_float(lx + _rng.randf_range(-8.0, 8.0), float(def["y"]) - 12.0, "-%d" % int(final_dmg), Color("#ffe885") if final_dmg >= 5.0 else Color("#fff8e7"), 12 if final_dmg >= 5.0 else 10)

								if str(def["mutation"]) == "thorny" and int(def["evo_stage"]) >= 1:
									att["hp"] = float(att["hp"]) - 1.0
									_spawn_particles(lx, float(att["y"]), Color("#c45cff"), 3, 40.0)
									if float(att["hp"]) <= 0.0:
										stats["kos"][def_s] = int(stats["kos"][def_s]) + 1
										_grant_evo_xp(def, 1.0)
								if def["k"] == "elephant":
									def["tank_dmg_acc"] = float(def["tank_dmg_acc"]) + final_dmg
									if float(def["tank_dmg_acc"]) >= 18.0:
										def["tank_dmg_acc"] = float(def["tank_dmg_acc"]) - 18.0
										_grant_evo_xp(def, 0.5)
								if att["k"] == "rhino" and is_rhino:
									_grant_evo_xp(att, 0.5)
								if float(def["hp"]) <= 0.0:
									stats["kos"][att_s] = int(stats["kos"][att_s]) + 1
									_spawn_ring(lx, float(def["y"]), Color("#ffe25a"), 48.0)
									_spawn_particles(lx, float(def["y"]), Color("#ffcf4a"), 12, 92.0, 65.0, 150.0, 0.48)
									_add_float(lx, float(def["y"]) - 22.0, "KO!", Color("#ffcf4a"), 14)
									_grant_evo_xp(att, 1.0)
									if att["k"] == "tiger" and int(att["evo_stage"]) >= 2:
										att["ambush_ready"] = true

				# Tug-of-war push force with real group inertia (F = m * a)
				var f0: float = 0.0
				var f1: float = 0.0
				var grp_mass: float = 0.0
				for u in grp:
					grp_mass += float(u.get("mass", 1.5))
					var us: int = int(u["side"])
					if us == -1:
						continue
					var pwr: float = float(u["power"]) * lion_push[us] * (1.15 if int(u["pack_count"]) >= 2 else 1.0)
					if flood and u["k"] == "croc": pwr *= 1.45
					if mud and u["k"] == "croc": pwr *= 1.3
					if int(u["eating_target_id"]) != -1 and not grass: pwr *= 0.5
					if us == 0: f0 += pwr
					else: f1 += pwr
				var target_vel: float = -(f0 - f1) * 4.3
				if active_eat:
					target_vel *= 0.16
				var pushed: Variant = null
				var push_side: int = 1 if target_vel < 0.0 else 0
				for u in grp:
					if int(u["side"]) == push_side:
						pushed = u
						break
				if pushed != null and pushed["k"] == "croc" and int(pushed["eating_target_id"]) == -1:
					var ps_evo: int = int(pushed["evo_stage"])
					target_vel *= 0.0 if ps_evo >= 2 else (0.35 if ps_evo == 1 else 0.5)
				var inertia_gain: float = clampf(9.0 / sqrt(maxf(0.5, grp_mass * 0.35)), 3.2, 11.5)
				if flood or mud:
					inertia_gain *= 0.65
				for u in grp:
					var cur_vy: float = float(u["vy"])
					var new_vy: float = cur_vy + (target_vel - cur_vy) * minf(1.0, inertia_gain * dt)
					if float(u["stun_timer"]) <= 0.0:
						u["vy"] = new_vy
					u["y"] = float(u["y"]) + float(u["vy"]) * dt
			elif int(grp[0]["side"]) != -1:
				# Uncontested march with acceleration, grip, water current & cross-wind
				var side: int = int(grp[0]["side"])
				var dir: float = float(players[side]["dir"])
				var min_spd: float = INF
				for u in grp:
					if float(u["stun_timer"]) > 0.0:
						min_spd = 0.0
						break
					var spd: float = float(u["speed"])
					if u["mutating"] != null: spd *= 0.55
					if u["absorbed"] != null and str(u["absorbed"]["type"]) == "swift": spd *= 1.45
					if float(u["slow_timer"]) > 0.0: spd *= 0.65
					if not bool(GameData.ANIMALS[u["k"]]["flying"]):
						if flood and str(u["mutation"]) != "amphibious":
							spd *= 1.4 if u["k"] == "croc" else 0.68
						if mud and str(u["mutation"]) != "amphibious":
							spd *= 1.25 if u["k"] == "croc" else 0.68
						if dust and str(u["mutation"]) != "camo":
							spd *= 0.84
					min_spd = minf(min_spd, spd)
				if min_spd < INF:
					for u in grp:
						var is_fly: bool = bool(GameData.ANIMALS[u["k"]]["flying"])
						var grip: float = 10.5
						if not is_fly:
							if flood and str(u["mutation"]) != "amphibious" and u["k"] != "croc":
								grip = 4.6
								u["vx"] = float(u["vx"]) + sin(anim_time * 1.9 + float(l)) * GameData.FLOOD_SWIRL_ACCEL * dt
							elif mud and str(u["mutation"]) != "amphibious" and u["k"] != "croc":
								grip = 5.4
							elif dust and str(u["mutation"]) != "camo":
								grip = 8.2
								u["vx"] = float(u["vx"]) + wind_x * 0.55 * dt
						var target_vy: float = dir * min_spd
						if float(u["stun_timer"]) <= 0.0:
							u["vy"] = float(u["vy"]) + (target_vy - float(u["vy"])) * minf(1.0, grip * dt)
						else:
							u["vy"] = float(u["vy"]) * pow(0.08, dt)
						u["y"] = float(u["y"]) + float(u["vy"]) * dt
			else:
				# Wild prey coasts with ground friction
				for u in grp:
					u["vy"] = float(u["vy"]) * pow(0.06, dt)
					u["y"] = float(u["y"]) + float(u["vy"]) * dt

		# Momentum-conserving collision impulse resolution + inverse-mass separation
		for i in range(1, lane_units.size()):
			var below: Dictionary = lane_units[i - 1]
			var above: Dictionary = lane_units[i]
			var gap: float = float(below["y"]) - float(above["y"])
			if gap < GameData.R * 2.0:
				var inv_b: float = _unit_inv_mass(below)
				var inv_a: float = _unit_inv_mass(above)
				var inv_sum: float = inv_b + inv_a
				if inv_sum <= 0.0001:
					inv_b = 0.5
					inv_a = 0.5
					inv_sum = 1.0
				var overlap: float = GameData.R * 2.0 - gap
				below["y"] = float(below["y"]) + overlap * (inv_b / inv_sum)
				above["y"] = float(above["y"]) - overlap * (inv_a / inv_sum)

				var rel_v: float = float(below["vy"]) - float(above["vy"])
				if rel_v < 0.0:
					var rest: float = minf(float(below.get("restitution", 0.32)), float(above.get("restitution", 0.32)))
					var j: float = -(1.0 + rest) * rel_v / inv_sum
					below["vy"] = float(below["vy"]) + j * inv_b
					above["vy"] = float(above["vy"]) - j * inv_a
					if absf(rel_v) > 38.0:
						var sq: float = clampf(absf(rel_v) / 190.0, 0.2, 1.35)
						below["vsx"] = float(below["vsx"]) + sq * 3.8
						below["vsy"] = float(below["vsy"]) - sq * 3.8
						above["vsx"] = float(above["vsx"]) + sq * 3.8
						above["vsy"] = float(above["vsy"]) - sq * 3.8
						var side_nudge: float = _rng.randf_range(-1.0, 1.0) * absf(rel_v) * 0.22
						below["vx"] = float(below["vx"]) + side_nudge * inv_b
						above["vx"] = float(above["vx"]) - side_nudge * inv_a
						_spawn_particles(lx, (float(below["y"]) + float(above["y"])) * 0.5, Color("#e8dcb8"), 3, 44.0, 35.0, 95.0)

	momentum_count.assign([ctrl0, ctrl1])
	stats["peak_mom"][0] = maxi(int(stats["peak_mom"][0]), ctrl0)
	stats["peak_mom"][1] = maxi(int(stats["peak_mom"][1]), ctrl1)

	# Cleanup & base scoring
	var kept_units: Array[Dictionary] = []
	for u in units:
		var lx: float = float(u["lane"]) * GameData.LW + GameData.LW * 0.5
		var uy: float = float(u["y"])
		var side: int = int(u["side"])
		if bool(u["fleeing"]):
			_spawn_particles(lx, uy, Color("#e8dcb8"), 7, 46.0)
			_add_float(lx, uy - 12.0, "FLED", Color("#e8dcb8"), 10)
			continue
		if float(u["hp"]) <= 0.0:
			if u["mutating"] != null:
				_add_float(lx, uy - 24.0, "INTERRUPTED!", Color("#c8d6d2"), 12)
				_spawn_particles(lx, uy, Color("#7fa6a0"), 12, 72.0)
				Sfx.mut_cancel()
			_spawn_particles(lx, uy, Color("#ffe082") if side == -1 else (Color("#5bb4ff") if side == 0 else Color("#ff6b57")), 8, 66.0)
			continue
		if side == -1:
			kept_units.append(u)
			continue
		if side == 0 and uy > GameData.BOT:
			u["y"] = GameData.BOT
			u["vy"] = -absf(float(u["vy"])) * 0.3
			kept_units.append(u)
			continue
		if side == 1 and uy < GameData.TOP:
			u["y"] = GameData.TOP
			u["vy"] = absf(float(u["vy"])) * 0.3
			kept_units.append(u)
			continue
		if uy < GameData.TOP - GameData.R * 0.5:
			if side == 0:
				var dmg: int = maxi(1, int(ceil(float(u["power"]) * 0.5)))
				players[1]["hp"] = maxi(0, int(players[1]["hp"]) - dmg)
				base_flash[1] = 0.3
				shake = 6.0
				_kick_camera(0.0, -240.0)
				Sfx.hurt()
				_add_float(lx, GameData.TOP + 18.0, "-%d HP" % dmg, Color("#ff5252"), 15)
			continue
		if uy > GameData.BOT + GameData.R * 0.5:
			if side == 1:
				var dmg: int = maxi(1, int(ceil(float(u["power"]) * 0.5)))
				players[0]["hp"] = maxi(0, int(players[0]["hp"]) - dmg)
				base_flash[0] = 0.3
				shake = 6.0
				_kick_camera(0.0, 240.0)
				Sfx.hurt()
				_add_float(lx, GameData.BOT - 18.0, "-%d HP" % dmg, Color("#ff5252"), 15)
			continue
		kept_units.append(u)
	units = kept_units

	var kept_parts: Array[Dictionary] = []
	for p in particles:
		p["life"] = float(p["life"]) - dt
		p["x"] = float(p["x"]) + float(p["vx"]) * dt
		p["y"] = float(p["y"]) + float(p["vy"]) * dt
		if bool(p.get("no_grav", false)):
			p["vx"] = float(p["vx"]) * pow(0.32, dt)
			p["vy"] = float(p["vy"]) * pow(0.32, dt)
		else:
			var g_s: float = float(p.get("g_scale", 1.0))
			var vz: float = float(p.get("vz", 0.0)) - GameData.GRAVITY * g_s * dt
			var z: float = float(p.get("z", 0.0)) + vz * dt
			if z < 0.0:
				z = 0.0
				vz = -vz * float(p.get("bounce", 0.45))
				p["vx"] = float(p["vx"]) * 0.72
				p["vy"] = float(p["vy"]) * 0.72
			else:
				p["vx"] = float(p["vx"]) * pow(0.28, dt)
				p["vy"] = float(p["vy"]) * pow(0.28, dt)
			p["z"] = z
			p["vz"] = vz
		if float(p["life"]) > 0.0:
			kept_parts.append(p)
	particles = kept_parts

	var kept_floats: Array[Dictionary] = []
	for f in floats:
		f["life"] = float(f["life"]) - dt
		f["x"] = float(f["x"]) + float(f.get("vx", 0.0)) * dt
		f["y"] = float(f["y"]) + float(f.get("vy", -24.0)) * dt
		f["vx"] = float(f.get("vx", 0.0)) * pow(0.18, dt)
		f["vy"] = float(f.get("vy", -24.0)) + 92.0 * dt
		if float(f["life"]) > 0.0:
			kept_floats.append(f)
	floats = kept_floats

	var kept_sl: Array[Dictionary] = []
	for sl in slashes:
		sl["life"] = float(sl["life"]) - dt
		if float(sl["life"]) > 0.0:
			kept_sl.append(sl)
	slashes = kept_sl

	var kept_cr: Array[Dictionary] = []
	for cr in cracks:
		cr["life"] = float(cr["life"]) - dt
		if float(cr["life"]) > 0.0:
			kept_cr.append(cr)
	cracks = kept_cr

	var kept_db: Array[Dictionary] = []
	for db in deploy_beams:
		db["life"] = float(db["life"]) - dt
		if float(db["life"]) > 0.0:
			kept_db.append(db)
	deploy_beams = kept_db

	var kept_fs: Array[Dictionary] = []
	for fs in footsteps:
		fs["life"] = float(fs["life"]) - dt
		if float(fs["life"]) > 0.0:
			kept_fs.append(fs)
	footsteps = kept_fs

	if not two_player:
		ai_timer -= dt
		if ai_timer <= 0.0:
			var diff: Dictionary = GameData.AI_DIFFS[ai_diff_key]
			if mode_key == "chaos":
				ai_timer = _rng.randf_range(float(diff["chaos_min"]), float(diff["chaos_max"]))
			else:
				ai_timer = _rng.randf_range(float(diff["cd_min"]), float(diff["cd_max"]))
			_run_ai()

	var dead: int = -1
	for i in 2:
		if int(players[i]["hp"]) <= 0:
			dead = i
			break
	if dead >= 0:
		playing = false
		hover_lane = -1
		active_pointers.clear()
		match_ended.emit(dead, two_player, stats.duplicate(true))

func _step_unit_springs(u: Dictionary, dt: float) -> void:
	var k: String = u["k"]
	var lane: int = int(u["lane"])
	var is_fly: bool = bool(GameData.ANIMALS[k]["flying"])
	var speed_y: float = absf(float(u["vy"]))
	var vel_norm: float = clampf(speed_y / maxf(25.0, float(u["speed"])), 0.0, 1.5)

	# Accumulate walk / hop / wing-flap cycle from real velocity
	u["walk_phase"] = float(u["walk_phase"]) + dt * (2.6 + vel_norm * (9.5 if is_fly else 7.2))

	# Lateral lane spring + elastic wall bounce
	var x_off: float = float(u["x_off"])
	var vx: float = float(u["vx"])
	var ax: float = -x_off * GameData.SPRING_X_K - vx * GameData.SPRING_X_DAMP
	vx += ax * dt
	x_off += vx * dt
	var wall: float = GameData.LW * 0.5 - GameData.R * 0.9
	if x_off > wall:
		x_off = wall
		vx = -absf(vx) * 0.52
	elif x_off < -wall:
		x_off = -wall
		vx = absf(vx) * 0.52
	u["x_off"] = x_off
	u["vx"] = vx

	# Vertical height gravity + ground bounce
	var z: float = float(u["z"])
	var vz: float = float(u["vz"])
	if is_fly:
		var target_z: float = 14.0 + sin(float(u["walk_phase"]) * 1.4) * 3.5
		vz += ((target_z - z) * 28.0 - vz * 6.5) * dt
		z += vz * dt
	else:
		if z > 0.0 or vz > 0.0:
			vz -= GameData.GRAVITY * dt
			z += vz * dt
			if z <= 0.0:
				var impact: float = absf(vz)
				z = 0.0
				if impact > 90.0:
					vz = impact * float(u.get("restitution", 0.35)) * 0.72
					var sq: float = clampf(impact / 240.0, 0.25, 1.5)
					u["vsx"] = float(u["vsx"]) + sq * 4.5
					u["vsy"] = float(u["vsy"]) - sq * 4.5
					_spawn_particles(float(lane) * GameData.LW + GameData.LW * 0.5 + x_off, float(u["y"]), Color("#d8cfa8"), 4, 42.0, 28.0, 75.0, 0.35)
					if k == "elephant":
						_kick_camera(0.0, clampf(impact * 0.35, 30.0, 95.0))
				else:
					vz = 0.0
		elif (k == "sheep" or k == "deer") and vel_norm > 0.25 and float(u["stun_timer"]) <= 0.0 and int(u["eaten_by_id"]) == -1:
			# Subtle hop cadence (sheep already uses 4-frame animated hooves)
			var hop: float = maxf(0.0, sin(float(u["walk_phase"]) * 1.4))
			z = hop * (1.8 if k == "sheep" else 3.2) * minf(1.0, vel_norm)
	u["z"] = maxf(0.0, z)
	u["vz"] = vz

	# Damped harmonic squash & stretch oscillator
	var sx: float = float(u["sx"])
	var sy: float = float(u["sy"])
	var vsx: float = float(u["vsx"])
	var vsy: float = float(u["vsy"])
	var target_sx: float = 1.0
	var target_sy: float = 1.0
	vsx += ((target_sx - sx) * GameData.SPRING_SCALE_K - vsx * GameData.SPRING_SCALE_DAMP) * dt
	vsy += ((target_sy - sy) * GameData.SPRING_SCALE_K - vsy * GameData.SPRING_SCALE_DAMP) * dt
	u["sx"] = clampf(sx + vsx * dt, 0.68, 1.42)
	u["sy"] = clampf(sy + vsy * dt, 0.68, 1.42)
	u["vsx"] = vsx
	u["vsy"] = vsy

	# Rotational spring (strictly for combat impacts/knockback — zero walking tilt!)
	var rot: float = float(u["rot"])
	var ang_vel: float = float(u["ang_vel"])
	var sway_target: float = 0.0
	var a_rot: float = (sway_target - rot) * GameData.SPRING_ROT_K - ang_vel * GameData.SPRING_ROT_DAMP
	ang_vel += a_rot * dt
	u["rot"] = clampf(rot + ang_vel * dt, -0.55, 0.55)
	u["ang_vel"] = ang_vel

	# Secondary pendulum tail / trunk lag from lateral velocity
	var t_ang: float = float(u["tail_angle"])
	var t_vel: float = float(u["tail_vel"])
	var t_target: float = clampf(-vx * 0.14, -12.0, 12.0)
	t_vel += ((t_target - t_ang) * 45.0 - t_vel * 7.5) * dt
	u["tail_angle"] = t_ang + t_vel * dt
	u["tail_vel"] = t_vel

	# Eye blink cycle
	var b_dur: float = float(u["blink_dur"])
	if b_dur > 0.0:
		u["blink_dur"] = maxf(0.0, b_dur - dt)
	else:
		var bt: float = float(u["blink_timer"]) - dt
		if bt <= 0.0:
			u["blink_dur"] = 0.11
			u["blink_timer"] = _rng.randf_range(2.2, 5.2)
		else:
			u["blink_timer"] = bt

	# Footstep paw/hoof marks, dust, flood wake & mud splatter driven by speed!
	if not is_fly and vel_norm > 0.25 and z < 4.0:
		var cx_u: float = float(lane) * GameData.LW + GameData.LW * 0.5 + x_off
		var step_side: float = 1.0 if bool(u.get("step_alt", false)) else -1.0
		if _has_sit(lane, "flood"):
			u["wake_timer"] = float(u["wake_timer"]) - dt
			if float(u["wake_timer"]) <= 0.0:
				u["wake_timer"] = 0.22
				_spawn_ring(cx_u, float(u["y"]) + 8.0, Color(0.75, 0.96, 1.0, 0.45), 24.0)
				_spawn_particles(cx_u, float(u["y"]) + 10.0, Color("#a8eeff"), 2, 30.0, 22.0, 55.0, 0.2)
		elif _has_sit(lane, "mud"):
			u["step_timer"] = float(u["step_timer"]) - dt
			if float(u["step_timer"]) <= 0.0:
				u["step_timer"] = 0.20
				u["step_alt"] = not bool(u.get("step_alt", false))
				_stamp_footstep(cx_u + step_side * 7.5, float(u["y"]) + 10.0, k, int(u["side"]), true)
				_spawn_particles(cx_u, float(u["y"]) + 10.0, Color("#6e4926"), 2, 26.0, 25.0, 58.0, 0.22)
		else:
			u["step_timer"] = float(u["step_timer"]) - dt
			if float(u["step_timer"]) <= 0.0:
				u["step_timer"] = 0.34 if k == "elephant" else (0.28 if k == "rhino" else 0.19)
				u["step_alt"] = not bool(u.get("step_alt", false))
				_stamp_footstep(cx_u + step_side * (9.0 if k == "elephant" else 6.8), float(u["y"]) + (10.0 if int(u["side"]) == 0 else -10.0), k, int(u["side"]), false)
				if k == "elephant" or k == "rhino" or vel_norm > 1.05:
					_spawn_particles(cx_u + step_side * 6.0, float(u["y"]) + 10.0, Color("#e0d6b4"), 2, 26.0, 16.0, 42.0, 0.25)
					if k == "elephant":
						_spawn_ring(cx_u, float(u["y"]) + 10.0, Color(0.85, 0.80, 0.62, 0.35), 22.0)

	# Afterimage motion trail for high-speed dashes / knockback flights
	var trail: Array = u["trail"]
	var total_spd: float = Vector2(vx, float(u["vy"])).length()
	if total_spd > 105.0 or (vz > 85.0 and not is_fly):
		trail.append({
			"x": float(lane) * GameData.LW + GameData.LW * 0.5 + x_off,
			"y": float(u["y"]) - z * 0.68,
			"life": 0.18, "max_life": 0.18,
			"r": GameData.R * 0.78,
			"c": Color("#ffe25a") if bool(u["gold"]) else (Color("#5bb4ff") if int(u["side"]) == 0 else Color("#ff6b57")),
		})
		if trail.size() > 6:
			trail.pop_front()
	var kept_tr: Array = []
	for tr in trail:
		tr["life"] = float(tr["life"]) - dt
		if float(tr["life"]) > 0.0:
			kept_tr.append(tr)
	u["trail"] = kept_tr

# =========================================================================
# RENDERING
# =========================================================================
func _draw() -> void:
	var shake_vec := cam_pos
	if shake > 0.2:
		shake_vec += Vector2(_rng.randf_range(-0.4, 0.4) * shake, _rng.randf_range(-0.4, 0.4) * shake)
	var shake_xf := Transform2D(0.0, Vector2(clampf(shake_vec.x, -12.0, 12.0), clampf(shake_vec.y, -12.0, 12.0)))
	draw_set_transform_matrix(shake_xf)

	# Clip backdrop behind board
	draw_rect(Rect2(0, 0, GameData.W, GameData.H), Color("#0f2319"))

	_draw_grassland()
	_draw_cracks()
	_draw_footsteps()
	_draw_situations()

	# Ambient biome-aware drifting motes / embers / stars / rain!
	var b_id: String = str(active_level.get("biome", "meadow"))
	for pt in pollen:
		var pa: float = float(pt["a"]) * (0.7 + 0.3 * sin(anim_time * 2.5 + float(pt["phase"])))
		var mc: Color = Color(1.0, 0.96, 0.72, pa)
		if b_id == "obsidian":
			mc = Color(1.0, 0.45, 0.25, pa * 1.25)
		elif b_id == "celestial":
			mc = Color(0.65, 0.95, 1.0, pa * 1.25)
		elif b_id == "monsoon":
			mc = Color(0.75, 0.96, 1.0, pa)
		DrawUtil.oval(self, float(pt["x"]), float(pt["y"]), float(pt["r"]), float(pt["r"]), mc, 8)
	if b_id == "monsoon":
		for ri in 14:
			var rx: float = fposmod(float(ri) * 73.1 - anim_time * 65.0, GameData.W)
			var ry: float = GameData.TOP + fposmod(float(ri) * 91.7 + anim_time * 240.0, GameData.BOT - GameData.TOP)
			draw_line(Vector2(rx, ry), Vector2(rx - 4.0, ry + 13.0), Color(0.78, 0.95, 1.0, 0.20), 1.3, true)

	# Rotating radial starburst rays on Mutation climax
	for sb in starbursts:
		var a: float = maxf(0.0, float(sb["life"]) / float(sb["max_life"]))
		var col: Color = sb["color"]
		var r_col := Color(col.r, col.g, col.b, a * 0.65)
		var rot: float = float(sb["rot"])
		var sbx: float = float(sb["x"])
		var sby: float = float(sb["y"])
		for i in 10:
			var ang: float = rot + float(i) * (PI / 5.0)
			draw_set_transform_matrix(shake_xf * Transform2D(ang, Vector2(sbx, sby)))
			DrawUtil.tri(self, r_col, Vector2.ZERO, Vector2(-6.0, -80.0), Vector2(6.0, -80.0))
		draw_set_transform_matrix(shake_xf)

	# Expanding rings & deploy impact light beams
	for db in deploy_beams:
		var dba: float = maxf(0.0, float(db["life"]) / float(db["max_life"]))
		var dbc: Color = db["color"]
		var bw_d: float = float(db["w"]) * (0.45 + 0.55 * dba)
		var dbx: float = float(db["x"])
		var dby: float = float(db["y"])
		draw_rect(Rect2(dbx - bw_d * 0.5, dby - 95.0, bw_d, 105.0), Color(dbc.r, dbc.g, dbc.b, dba * 0.30))
		draw_rect(Rect2(dbx - bw_d * 0.2, dby - 95.0, bw_d * 0.4, 105.0), Color(1.0, 1.0, 0.95, dba * 0.42))

	for r in rings:
		var col: Color = r["color"]
		var a: float = maxf(0.0, float(r["life"]) / float(r["max_life"]))
		draw_arc(Vector2(float(r["x"]), float(r["y"])), float(r["r"]), 0.0, TAU, 36, Color(col.r, col.g, col.b, col.a * a), 3.2, true)

	_draw_hover_preview(shake_xf)
	_draw_units(shake_xf)
	_draw_slashes()
	_draw_swoops()

	# Ballistic 2.5D Particles (shadow on ground + height offset)
	for p in particles:
		var col: Color = p["color"]
		var a: float = maxf(0.0, float(p["life"]) / float(p["max_life"]))
		var px: float = float(p["x"])
		var py: float = float(p["y"])
		var pz: float = float(p.get("z", 0.0))
		var pr: float = float(p["r"])
		if pz > 1.5 and not bool(p.get("no_grav", false)):
			var sh_s: float = clampf(1.0 - pz / 120.0, 0.35, 1.0)
			DrawUtil.oval(self, px, py, pr * 0.9 * sh_s, pr * 0.45 * sh_s, Color(0.0, 0.0, 0.0, 0.22 * a * sh_s), 8)
		DrawUtil.oval(self, px, py - pz * 0.55, pr * (0.65 + 0.35 * a), pr * (0.65 + 0.35 * a), Color(col.r, col.g, col.b, col.a * a), 12)

	# Spring-pop Floating combat text
	for f in floats:
		var life_r: float = maxf(0.0, float(f["life"]) / float(f["max_life"]))
		var age: float = float(f["max_life"]) - float(f["life"])
		var pop: float = 1.0 + 0.36 * exp(-age * 11.0) * cos(age * 24.0)
		var col: Color = f["color"]
		var a: float = minf(1.0, life_r * 1.6)
		var fx: float = float(f["x"])
		var fy: float = float(f["y"])
		var fsz: int = int(round(float(f["size"]) * pop))
		DrawUtil.text_mid(self, str(f["text"]), fx + 1.0, fy + 1.0, fsz, Color(0.0, 0.0, 0.0, 0.55 * a))
		DrawUtil.text_mid(self, str(f["text"]), fx, fy, fsz, Color(col.r, col.g, col.b, a))

	# Full-arena radial flash vignette on climax
	var f_alpha: float = float(arena_flash["alpha"])
	if f_alpha > 0.01 and _flash_tex != null:
		var fc: Color = arena_flash["color"]
		draw_texture_rect(_flash_tex, Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), false, Color(fc.r, fc.g, fc.b, f_alpha))

	# Flaming Stampede overdrive vignette + speed streaks!
	if stampede:
		var sp_p: float = 0.22 + 0.14 * sin(anim_time * 8.0)
		if _flash_tex != null:
			draw_texture_rect(_flash_tex, Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), false, Color(1.0, 0.34, 0.08, sp_p))
		for si in 10:
			var sx: float = 12.0 if (si % 2 == 0) else GameData.W - 12.0
			var sy: float = GameData.TOP + fposmod(float(si) * 86.0 + anim_time * 320.0, GameData.BOT - GameData.TOP - 40.0)
			draw_line(Vector2(sx, sy), Vector2(sx, sy + 36.0), Color(1.0, 0.72, 0.22, 0.45), 2.5, true)

	_draw_situation_banners()

	# Announcement ribbon
	if ribbon != null:
		var rb: Dictionary = ribbon
		var ra: float = minf(1.0, float(rb["life"]) * 3.0)
		var ry: float = GameData.TOP + 8.0 + float(mini(2, situations.size())) * 29.0
		var rc: Color = rb["color"]
		DrawUtil.round_rect(
			self,
			Rect2(GameData.W * 0.5 - 154.0, ry, 308.0, 26.0),
			12.0,
			Color(0.039, 0.110, 0.078, 0.92 * ra),
			Color(rc.r, rc.g, rc.b, ra),
			2.0
		)
		DrawUtil.text_mid(self, str(rb["text"]), GameData.W * 0.5, ry + 13.0, 11, Color(rc.r, rc.g, rc.b, ra))

	_draw_hud(shake_xf)

	# Outer gold rim outline like CSS canvas box-shadow border
	draw_rect(Rect2(1, 1, GameData.W - 2, GameData.H - 2), Color(1.0, 0.773, 0.192, 0.28), false, 2.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _stamp_footstep(x: float, y: float, k: String, side: int, muddy: bool) -> void:
	if footsteps.size() > 72:
		footsteps.pop_front()
	footsteps.append({"x": x, "y": y, "k": k, "dir": -1.0 if side == 0 else 1.0, "muddy": muddy, "life": 1.35, "max_life": 1.35})

func _draw_footsteps() -> void:
	for fs in footsteps:
		var a: float = clampf(float(fs["life"]) / float(fs["max_life"]), 0.0, 1.0)
		var col: Color = Color(0.24, 0.14, 0.06, 0.42 * a) if bool(fs["muddy"]) else Color(0.14, 0.26, 0.08, 0.34 * a)
		var fx: float = float(fs["x"])
		var fy: float = float(fs["y"])
		var d: float = float(fs["dir"])
		var fk: String = str(fs["k"])
		if fk == "elephant" or fk == "rhino":
			DrawUtil.oval(self, fx, fy, 6.2 if fk == "elephant" else 4.8, 4.6 if fk == "elephant" else 3.8, col, 10)
		elif fk == "lion" or fk == "tiger":
			DrawUtil.oval(self, fx, fy, 3.0, 2.5, col, 8)
			for tx in [-2.6, 0.0, 2.6]:
				DrawUtil.oval(self, fx + tx, fy + d * 3.4, 1.1, 1.1, col, 6)
		elif fk == "croc":
			DrawUtil.oval(self, fx, fy, 2.6, 1.8, col, 6)
			draw_line(Vector2(fx, fy - d * 3.0), Vector2(fx, fy + d * 4.5), col, 1.2, true)
		else:
			# Sheep / Deer split hoof print
			DrawUtil.oval(self, fx - 1.5, fy, 1.4, 2.6, col, 6)
			DrawUtil.oval(self, fx + 1.5, fy, 1.4, 2.6, col, 6)

func _draw_cracks() -> void:
	for cr in cracks:
		var a: float = clampf(float(cr["life"]) / float(cr["max_life"]), 0.0, 1.0)
		var cx_c: float = float(cr["x"])
		var cy_c: float = float(cr["y"])
		var r_c: float = float(cr["r"])
		DrawUtil.oval(self, cx_c, cy_c, r_c * 0.45, r_c * 0.24, Color(0.14, 0.09, 0.04, 0.32 * a), 12)
		var rays: Array = cr["rays"]
		for ang in rays:
			var rad_f: float = r_c * (0.72 + 0.28 * sin(float(ang) * 3.0))
			var p1 := Vector2(cx_c + cos(float(ang)) * 5.0, cy_c + sin(float(ang)) * 3.0)
			var p2 := Vector2(cx_c + cos(float(ang)) * rad_f, cy_c + sin(float(ang)) * rad_f * 0.62)
			draw_line(p1, p2, Color(0.18, 0.11, 0.05, 0.62 * a), 2.1, true)

func _draw_slashes() -> void:
	for sl in slashes:
		var a: float = maxf(0.0, float(sl["life"]) / float(sl["max_life"]))
		var prog: float = 1.0 - a
		var sx: float = float(sl["x"])
		var sy: float = float(sl["y"])
		var r_s: float = float(sl["r"]) * (0.75 + prog * 0.48)
		var ang: float = float(sl["ang"])
		var col: Color = sl["color"]
		draw_arc(Vector2(sx, sy), r_s, ang - 0.95, ang + 0.95, 14, Color(col.r, col.g, col.b, a * 0.95), float(sl["w"]) * a + 1.0, true)
		draw_arc(Vector2(sx, sy), r_s - 2.0, ang - 0.7, ang + 0.7, 10, Color(1.0, 1.0, 0.95, a * 0.85), maxf(1.2, float(sl["w"]) * 0.45 * a), true)

func _draw_grassland() -> void:
	if _arena_tex != null:
		draw_texture_rect(_arena_tex, Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), false)
	else:
		for l in GameData.L:
			draw_rect(Rect2(float(l) * GameData.LW, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), Color("#68ae43") if (l % 2 == 1) else Color("#73ba4c"))

	# Biome-themed atmosphere wash across the 5 Campaign Chapters!
	var b_id: String = str(active_level.get("biome", "meadow"))
	if b_id == "monsoon":
		draw_rect(Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), Color(0.04, 0.30, 0.40, 0.22))
	elif b_id == "savanna":
		draw_rect(Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), Color(0.88, 0.56, 0.06, 0.16))
	elif b_id == "obsidian":
		draw_rect(Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), Color(0.28, 0.06, 0.38, 0.28))
	elif b_id == "celestial":
		draw_rect(Rect2(0, GameData.TOP, GameData.W, GameData.BOT - GameData.TOP), Color(0.08, 0.16, 0.48, 0.28))

	for l in GameData.L:
		if blocked_flash[l] > 0.0:
			draw_rect(Rect2(float(l) * GameData.LW, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), Color(1.0, 0.235, 0.235, minf(0.55, blocked_flash[l] * 1.4)))

	# Timber/stone battle gate posts & spawn lane pads (TOP enemy crimson / BOT player blue)
	for l in GameData.L:
		var lx_c: float = float(l) * GameData.LW + GameData.LW * 0.5
		# Subtle spawn pad rings
		DrawUtil.oval(self, lx_c, GameData.TOP + 6.0, 26.0, 7.5, Color(0.85, 0.22, 0.18, 0.26), 14)
		DrawUtil.oval(self, lx_c, GameData.BOT - 6.0, 26.0, 7.5, Color(0.22, 0.62, 1.0, 0.28), 14)
		# Crisp numbered lane keycap pill (1-5) along player's spawn edge!
		DrawUtil.round_rect(self, Rect2(lx_c - 9.0, GameData.BOT - 18.0, 18.0, 14.0), 5.0, Color(0.06, 0.16, 0.28, 0.72), Color(0.45, 0.80, 1.0, 0.55), 1.0)
		DrawUtil.text_mid(self, str(l + 1), lx_c, GameData.BOT - 11.0, 8, Color("#e8f6ff"))

	# Subtle lane border posts at TOP and BOT
	for l in range(1, GameData.L):
		var px: float = float(l) * GameData.LW
		DrawUtil.round_rect(self, Rect2(px - 3.0, GameData.TOP - 2.0, 6.0, 12.0), 2.5, Color("#5e3c1f"), Color("#2a1a0c"), 1.0)
		DrawUtil.round_rect(self, Rect2(px - 3.0, GameData.BOT - 10.0, 6.0, 12.0), 2.5, Color("#5e3c1f"), Color("#2a1a0c"), 1.0)

	# Subtle swaying grass blades
	var sway: float = sin(anim_time * 1.8) * 1.8
	var blade_col := Color(0.18, 0.38, 0.09, 0.32)
	for d in deco:
		var dx: float = float(d["x"])
		var dy: float = float(d["y"])
		if d["type"] != "flower":
			draw_line(Vector2(dx, dy), Vector2(dx - 3.0 + sway, dy - 6.0), blade_col, 1.5, true)
			draw_line(Vector2(dx, dy), Vector2(dx + 2.0 + sway, dy - 5.0), blade_col, 1.5, true)

	# Soft warm sunlit radial glow
	if _sun_tex != null:
		draw_texture_rect(_sun_tex, Rect2(-80, GameData.TOP - 110, GameData.W + 160, 560), false)

	# Adaptation spotlight shaft & base danger pulses
	for l in GameData.L:
		var x0: float = float(l) * GameData.LW
		if units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == l and u["mutating"] != null):
			var sp: float = 0.11 + 0.08 * sin(anim_time * 9.0)
			draw_rect(Rect2(x0, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), Color(0.184, 0.961, 0.831, sp * 0.85))
			draw_rect(Rect2(x0, GameData.TOP, GameData.LW, 120.0), Color(0.184, 0.961, 0.831, sp * 0.55))
			draw_rect(Rect2(x0, GameData.BOT - 120.0, GameData.LW, 120.0), Color(0.184, 0.961, 0.831, sp * 0.55))
			var bob: float = sin(anim_time * 10.0) * 3.0
			DrawUtil.draw_chevron(self, x0 + GameData.LW * 0.5, GameData.TOP + 14.0 + bob, 6.5, true, Color("#2ff5d4"))
			DrawUtil.draw_chevron(self, x0 + GameData.LW * 0.5, GameData.BOT - 14.0 - bob, 6.5, false, Color("#2ff5d4"))

		var p: float = 0.22 + 0.16 * sin(anim_time * 10.0)
		if units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == l and int(u["side"]) == 1 and float(u["y"]) > GameData.BOT - 115.0):
			draw_rect(Rect2(x0, GameData.BOT - 70.0, GameData.LW, 70.0), Color(1.0, 0.216, 0.216, p))
		if units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == l and int(u["side"]) == 0 and float(u["y"]) < GameData.TOP + 115.0):
			draw_rect(Rect2(x0, GameData.TOP, GameData.LW, 70.0), Color(0.235, 0.627, 1.0, p))

func _draw_situations() -> void:
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 8.0)
	for s in situations:
		var id: String = s["id"]
		var def: Dictionary = s["def"]
		for l_var in s["lanes"]:
			var l: int = int(l_var)
			var x0: float = float(l) * GameData.LW
			if bool(s["telegraph"]):
				draw_rect(Rect2(x0, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), Color(1.0, 0.773, 0.192, 0.08 + pulse * 0.14))
				var border_c := Color(1.0, 0.773, 0.192, 0.48 + pulse * 0.42)
				draw_dashed_line(Vector2(x0 + 2, GameData.TOP + 2), Vector2(x0 + GameData.LW - 2, GameData.TOP + 2), border_c, 2.0, 6.0)
				draw_dashed_line(Vector2(x0 + 2, GameData.BOT - 2), Vector2(x0 + GameData.LW - 2, GameData.BOT - 2), border_c, 2.0, 6.0)
				draw_dashed_line(Vector2(x0 + 2, GameData.TOP + 2), Vector2(x0 + 2, GameData.BOT - 2), border_c, 2.0, 6.0)
				draw_dashed_line(Vector2(x0 + GameData.LW - 2, GameData.TOP + 2), Vector2(x0 + GameData.LW - 2, GameData.BOT - 2), border_c, 2.0, 6.0)
			else:
				draw_rect(Rect2(x0, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), def["bg"])
				if id == "flood":
					var off: float = fposmod(anim_time * 50.0, 44.0)
					var wc := Color(0.765, 0.961, 1.0, 0.38)
					var y: float = GameData.TOP + off
					while y < GameData.BOT - 4.0:
						var wave := PackedVector2Array([
							Vector2(x0 + 8.0, y),
							Vector2(x0 + GameData.LW * 0.32, y - 4.5),
							Vector2(x0 + GameData.LW * 0.68, y - 4.5),
							Vector2(x0 + GameData.LW - 8.0, y),
						])
						draw_polyline(wave, wc, 2.0, true)
						y += 44.0
				elif id == "dust":
					var dx_off: float = fposmod(anim_time * 110.0, GameData.W)
					var dc := Color(1.0, 0.863, 0.627, 0.28)
					var y: float = GameData.TOP + 30.0
					while y < GameData.BOT:
						var sx: float = fposmod(dx_off + y * 2.0, GameData.W) - 40.0
						var x_start: float = maxf(x0, sx)
						var x_end: float = minf(x0 + GameData.LW, sx + 55.0)
						if x_end > x_start:
							var t0: float = (x_start - sx) / 55.0
							var t1: float = (x_end - sx) / 55.0
							draw_line(Vector2(x_start, y + t0 * 6.0), Vector2(x_end, y + t1 * 6.0), dc, 2.0, true)
						y += 48.0
				elif id == "grass":
					var sw: float = sin(anim_time * 3.5) * 4.0
					var gc := Color(0.098, 0.373, 0.176, 0.65)
					var gy: float = GameData.H * 0.5 - 90.0
					while gy <= GameData.H * 0.5 + 90.0:
						var gx: float = x0 + 12.0
						while gx < x0 + GameData.LW - 8.0:
							draw_line(Vector2(gx, gy), Vector2(gx + sw, gy - 16.0), gc, 3.0, true)
							gx += 22.0
						gy += 34.0
				elif id == "grazing":
					var y: float = GameData.TOP + 40.0
					while y < GameData.BOT - 40.0:
						DrawUtil.oval(self, x0 + GameData.LW * 0.5 + sin(y) * 14.0, y, 4.5, 4.5, Color(1.0, 0.965, 0.510, 0.75), 12)
						y += 64.0
				elif id == "mud":
					var y: float = GameData.TOP + 55.0
					while y < GameData.BOT - 45.0:
						DrawUtil.oval(self, x0 + GameData.LW * 0.5 + cos(y) * 12.0, y, 22.0, 13.0, Color(0.255, 0.165, 0.078, 0.45), 16)
						y += 92.0

				# Center situation badge circle with vector icon
				DrawUtil.oval(self, x0 + GameData.LW * 0.5, GameData.H * 0.5, 14.0, 14.0, Color(0.055, 0.141, 0.098, 0.72), 20)
				DrawUtil.draw_sit_icon(self, id, x0 + GameData.LW * 0.5, GameData.H * 0.5, 9.0)

	# Re-apply danger pulse slightly over situation overlays (matches original HTML)
	for l in GameData.L:
		var x0: float = float(l) * GameData.LW
		var p: float = 0.22 + 0.16 * sin(anim_time * 10.0)
		if units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == l and int(u["side"]) == 1 and float(u["y"]) > GameData.BOT - 115.0):
			draw_rect(Rect2(x0, GameData.BOT - 70.0, GameData.LW, 70.0), Color(1.0, 0.216, 0.216, p))
		if units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == l and int(u["side"]) == 0 and float(u["y"]) < GameData.TOP + 115.0):
			draw_rect(Rect2(x0, GameData.TOP, GameData.LW, 70.0), Color(0.235, 0.627, 1.0, p))

func _draw_hover_preview(base_xf: Transform2D) -> void:
	if not playing or paused or hover_lane < 0 or hover_lane >= GameData.L or players.size() < 2:
		return
	var p: Dictionary = players[hover_side]
	var x0: float = float(hover_lane) * GameData.LW
	var lx: float = x0 + GameData.LW * 0.5
	var gy: float = GameData.BOT if hover_side == 0 else GameData.TOP
	var blocked: bool = units.any(func(u: Dictionary) -> bool: return int(u["lane"]) == hover_lane and int(u["side"]) == hover_side and absf(float(u["y"]) - gy) < GameData.R * 1.85)
	var card: Dictionary = p["next"]
	var info: Variant = null if blocked else _lane_counter_info(card, hover_side, hover_lane)

	var fill_c: Color = Color(1.0, 0.235, 0.235, 0.14) if blocked else (Color(1.0, 0.839, 0.267, 0.16) if info != null else Color(1, 1, 1, 0.09))
	var stroke_c: Color = Color(1.0, 0.314, 0.314, 0.7) if blocked else (Color("#ffd644") if info != null else Color(1, 1, 1, 0.38))
	draw_rect(Rect2(x0, GameData.TOP, GameData.LW, GameData.BOT - GameData.TOP), fill_c)
	draw_rect(Rect2(x0 + 1.5, GameData.TOP + 1.5, GameData.LW - 3.0, GameData.BOT - GameData.TOP - 3.0), stroke_c, false, 2.5 if info != null else 1.5)

	var alpha: float = 0.3 if blocked else (0.38 if float(p["cd"]) > 0.0 else 0.62)
	var ghost_y: float = GameData.BOT - 30.0 if hover_side == 0 else GameData.TOP + 30.0
	AnimalRenderer.draw_animal(self, card["k"], lx, ghost_y, GameData.R * 0.92, hover_side, bool(card["gold"]), 0, str(card.get("mutation", "")), null, 0.0, alpha, base_xf)

	if info != null:
		var ty: float = GameData.BOT - 62.0 if hover_side == 0 else GameData.TOP + 62.0
		if hover_side == 1 and two_player:
			draw_set_transform_matrix(base_xf * Transform2D(PI, Vector2(lx, ty)) * Transform2D(0.0, Vector2(-lx, -ty)))
		DrawUtil.round_rect(self, Rect2(lx - 34.0, ty - 9.0, 68.0, 18.0), 6.0, Color(0.078, 0.149, 0.055, 0.9), Color("#ffd644"), 1.4)
		DrawUtil.text_mid(self, str(info["tag"]), lx, ty + 0.5, 9, Color("#ffe26a"))
		draw_set_transform_matrix(base_xf)

func _draw_swoops() -> void:
	for sw in swoops:
		var life_r: float = maxf(0.0, float(sw["life"]) / float(sw["max_life"]))
		var t: float = 1.0 - life_r
		var side: int = int(sw["side"])
		var x0: float = float(sw["x0"])
		var y0: float = float(sw["y0"])
		var x1: float = float(sw["x1"])
		var y1: float = float(sw["y1"])
		var is_gold: bool = bool(sw["gold"])
		var is_int: bool = bool(sw["interrupt"])
		var ctrl_x: float = x0 + (-36.0 if side == 0 else 36.0)
		var ctrl_y: float = (y0 + y1) * 0.5

		var lc: Color = Color("#ffe25a") if (is_int or is_gold) else Color("#d8b482")
		lc.a = life_r * 0.85
		var lw: float = 4.0 if is_int else 3.0
		var segs: int = 12
		for i in segs:
			if i % 2 == 1:
				continue
			var s0: float = float(i) / float(segs)
			var s1: float = float(i + 1) / float(segs)
			var p0: Vector2 = _quad_bezier(Vector2(x0, y0), Vector2(ctrl_x, ctrl_y), Vector2(x1, y1), s0)
			var p1: Vector2 = _quad_bezier(Vector2(x0, y0), Vector2(ctrl_x, ctrl_y), Vector2(x1, y1), s1)
			draw_line(p0, p1, lc, lw, true)

		var curve_x: float = x0 + (-24.0 if side == 0 else 24.0) * sin(t * PI)
		var cur_y: float = y0 + (y1 - y0) * t
		var body_c: Color = Color("#ffe25a") if is_gold else Color("#7a4a2b")
		var tip_c: Color = Color("#fff3a0") if is_gold else Color("#f7f2e8")
		body_c.a = life_r * 0.85
		tip_c.a = life_r * 0.85
		DrawUtil.oval(self, curve_x, cur_y, 9.0, 4.0, body_c, 12)
		DrawUtil.tri(self, tip_c, Vector2(curve_x - 11.0, cur_y - 3.0), Vector2(curve_x + 11.0, cur_y - 3.0), Vector2(curve_x, cur_y + (-12.0 if side == 0 else 12.0)))

func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)

func _draw_units(base_xf: Transform2D) -> void:
	var lane_lion_push: Array = []
	for l in GameData.L:
		var lx: float = float(l) * GameData.LW + GameData.LW * 0.5
		var lu: Array[Dictionary] = []
		for u in units:
			if int(u["lane"]) == l:
				lu.append(u)
		var lp: Array[float] = [1.0, 1.0]
		for s in 2:
			var best_lion: Variant = null
			for u in lu:
				if int(u["side"]) == s and u["k"] == "lion":
					if best_lion == null or int(u["evo_stage"]) > int(best_lion["evo_stage"]):
						best_lion = u
			if best_lion != null:
				var bl: Dictionary = best_lion
				var stg: int = int(bl["evo_stage"])
				lp[s] = 1.55 if stg == 2 else (1.4 if stg == 1 else 1.25)
				var aura_pulse: float = 0.25 + 0.16 * sin(anim_time * 5.5)
				draw_arc(Vector2(lx, float(bl["y"])), GameData.R + 7.0 + sin(anim_time * 4.0) * 2.0, 0.0, TAU, 32, Color(1.0, 0.745, 0.235, aura_pulse), 2.5, true)
				for al in lu:
					if int(al["side"]) == s and int(al["id"]) != int(bl["id"]):
						draw_dashed_line(Vector2(lx, float(bl["y"])), Vector2(lx, float(al["y"])), Color(1.0, 0.745, 0.235, 0.26 + 0.14 * sin(anim_time * 6.0)), 2.0, 4.0)
		lane_lion_push.append(lp)

		for u in lu:
			if int(u["pack_count"]) < 2:
				continue
			for v in lu:
				if int(v["id"]) > int(u["id"]) and int(v["side"]) == int(u["side"]) and v["k"] == u["k"]:
					draw_line(Vector2(lx, float(u["y"])), Vector2(lx, float(v["y"])), Color(1.0, 0.843, 0.251, 0.48), 3.0, true)
					break

	for u in units:
		var l: int = int(u["lane"])
		var side: int = int(u["side"])
		var k: String = u["k"]
		var x_off: float = float(u.get("x_off", 0.0))
		var z: float = float(u.get("z", 0.0))
		var ground_x: float = float(l) * GameData.LW + GameData.LW * 0.5 + x_off
		var cx: float = ground_x
		var lunge_y: float = (-1.0 if side == 0 else 1.0) * float(u["lunge"]) * 6.0
		var wob: float = 0.0
		var shiver_x: float = sin(anim_time * 48.0) * 1.8 if int(u["eaten_by_id"]) != -1 else 0.0
		var jitter_x: float = sin(anim_time * 55.0) * 2.2 if u["mutating"] != null else 0.0
		var ground_y: float = float(u["y"]) + lunge_y
		var cy: float = ground_y - z * 0.68

		# High-speed / launch afterimage motion streaks
		var trail: Array = u.get("trail", [])
		for tr in trail:
			var ta: float = maxf(0.0, float(tr["life"]) / float(tr["max_life"]))
			var tc: Color = tr["c"]
			DrawUtil.oval(self, float(tr["x"]), float(tr["y"]), float(tr["r"]) * ta, float(tr["r"]) * ta, Color(tc.r, tc.g, tc.b, ta * 0.28), 14)

		# Slow ring
		if float(u["slow_timer"]) > 0.0:
			DrawUtil.dashed_arc(self, Vector2(cx, ground_y), GameData.R + 3.0, Color(0.510, 0.824, 1.0, 0.85), 3.0, 0.34, 0.22)
		# Weakened ring
		if bool(u["weakened"]):
			draw_arc(Vector2(cx, cy), GameData.R + 2.0, 0.0, TAU, 28, Color(0.729, 0.408, 1.0, 0.8), 2.5, true)

		# Breathing golden halo when >= 75% to next Evolution stage
		var evo_stage: int = int(u["evo_stage"])
		if side != -1 and evo_stage < 2:
			var prev_req: float = 0.0 if evo_stage == 0 else float(GameData.EVO_REQ[k][0])
			var next_req: float = float(GameData.EVO_REQ[k][evo_stage])
			var evo_prog: float = (float(u["evo_xp"]) - prev_req) / (next_req - prev_req)
			if evo_prog >= 0.75:
				var halo: float = 0.25 + 0.2 * sin(anim_time * 5.0)
				draw_arc(Vector2(cx, cy), GameData.R + 5.0, 0.0, TAU, 28, Color(1.0, 0.878, 0.353, halo), 4.0, true)

		# Grounded dynamic contact shadow (shrinks and softens with height z)
		var sh_scale: float = clampf(1.0 - z / 95.0, 0.42, 1.0)
		var sh_w: float = (18.0 if k == "eagle" else GameData.R * 0.88) * (1.2 if evo_stage == 2 else (1.1 if evo_stage == 1 else 1.0)) * sh_scale
		var sh_h: float = sh_w * 0.42
		var sh_alpha: float = (0.28 if k == "eagle" else 0.24) * sh_scale
		DrawUtil.oval(self, ground_x, ground_y + 11.0, sh_w, sh_h, Color(0.0, 0.0, 0.0, sh_alpha), 18)

		var spd_norm: float = clampf(absf(float(u.get("vy", 0.0))) / maxf(25.0, float(u["speed"])), 0.0, 1.5)
		var anim_state: Dictionary = {
			"sx": float(u.get("sx", 1.0)),
			"sy": float(u.get("sy", 1.0)),
			"rot": float(u.get("rot", 0.0)),
			"walk_phase": float(u.get("walk_phase", 0.0)),
			"vel_norm": spd_norm,
			"tail_sway": float(u.get("tail_angle", 0.0)),
			"chomp": float(u["lunge"]),
			"breath": sin(anim_time * 3.1 + float(u["id"]) * 1.37) * 0.032,
			"blink": float(u.get("blink_dur", 0.0)) > 0.0,
		}
		AnimalRenderer.draw_animal(
			self, k, cx + wob + shiver_x + jitter_x, cy, GameData.R,
			side, bool(u["gold"]), evo_stage, str(u["mutation"]), u["absorbed"], float(u["flash"]), 1.0, base_xf, anim_state, int(u.get("armor_tier", 0))
		)

		# Armor shield pip on bottom-left rim
		var u_armor: int = int(u.get("armor", 0))
		if u_armor > 0:
			var a_tier: int = clampi(int(u.get("armor_tier", 0)), 0, CampaignData.ARMOR_TIERS.size() - 1)
			var sh_col: Color = CampaignData.ARMOR_TIERS[a_tier]["color"]
			DrawUtil.draw_shield_icon(self, cx - 18.0, cy + 15.0, 8.2, Color("#102419"), sh_col)
			DrawUtil.text_mid(self, str(u_armor), cx - 18.0, cy + 15.0, 8, sh_col)

		# Orbiting dizzy sparkles while stunned
		if float(u["stun_timer"]) > 0.0:
			for sk in 3:
				var a: float = anim_time * 8.0 + float(sk) * (TAU / 3.0)
				DrawUtil.draw_sparkle(self, cx + cos(a) * 14.0, cy - GameData.R - 2.0 + sin(a) * 4.0, 4.8, Color("#ffe866"))

		# Weakened badge
		if bool(u["weakened"]):
			DrawUtil.oval(self, cx + 18.0, cy - 16.0, 7.0, 7.0, Color("#2f143d"), 14)
			DrawUtil.draw_down_arrow(self, cx + 18.0, cy - 16.0, 4.5, Color("#d988ff"))

		# Compact effective Power pip on bottom-right rim
		if side != -1:
			var lp: float = float(lane_lion_push[l][side])
			var eff_pwr: float = float(u["power"]) * lp * (1.15 if int(u["pack_count"]) >= 2 else 1.0)
			if _has_sit(l, "flood") and k == "croc": eff_pwr *= 1.45
			if _has_sit(l, "mud") and k == "croc": eff_pwr *= 1.3
			var p_col: Color = Color("#ffe25a") if eff_pwr > float(u["power"]) + 0.05 else (Color("#d988ff") if bool(u["weakened"]) else Color("#fff8e7"))
			DrawUtil.oval(self, cx + 18.0, cy + 15.0, 8.8, 8.8, Color("#102419"), 18)
			draw_arc(Vector2(cx + 18.0, cy + 15.0), 8.5, 0.0, TAU, 18, p_col, 1.3, true)
			DrawUtil.text_mid(self, str(int(round(eff_pwr))), cx + 18.0, cy + 15.3, 9, p_col)

		# Active Mutation Struggle: DNA orbiters + progress arc + pill
		if u["mutating"] != null:
			var m: Dictionary = u["mutating"]
			var m_type: String = m["type"]
			var prog: float = clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
			var m_col: Color = GameData.MUT_COLOR.get(m_type, Color("#2ff5d4"))
			var m_col2: Color = Color.WHITE if m_type == "amphibious" else (Color("#ffe25a") if m_type == "thickHide" else Color("#c97bff"))
			draw_arc(Vector2(cx, cy), GameData.R + 8.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, m_col, 4.0, true)
			var spin: float = anim_time * (6.0 + prog * 12.0)
			var rad: float = GameData.R + 12.0 - prog * 5.0
			for ok in 2:
				var a: float = spin + float(ok) * PI
				DrawUtil.oval(self, cx + cos(a) * rad, cy + sin(a) * rad * 0.8, 3.8, 3.8, m_col if ok == 0 else m_col2, 12)
			DrawUtil.round_rect(self, Rect2(cx - 28.0, cy + GameData.R + 2.0, 56.0, 12.0), 5.0, Color(0.047, 0.118, 0.086, 0.88))
			DrawUtil.text_mid(self, "ADAPTING...", cx, cy + GameData.R + 8.0, 7, m_col)

		# Corner Mutation Badge
		if not str(u["mutation"]).is_empty():
			AnimalRenderer.draw_mut_badge(self, str(u["mutation"]), cx - 18.0, cy - 16.0, 1.0, base_xf)

		# Compact HP bar + segmented Evo XP pips
		if float(u["hp"]) < float(u["max_hp"]) or int(u["eating_target_id"]) != -1 or float(u["evo_xp"]) > 0.0:
			var bw: float = 34.0
			var bh: float = 5.0
			var bx: float = cx - bw * 0.5
			var by: float = cy - GameData.R - 9.0
			draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, bh + 2.0), Color(0, 0, 0, 0.65))
			var rt: float = clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
			var hp_col: Color = Color("#5ce668") if rt > 0.5 else (Color("#ffc531") if rt > 0.25 else Color("#ff4d4d"))
			draw_rect(Rect2(bx, by, bw * rt, bh), hp_col)
			if evo_stage < 2 and side != -1:
				var segs: int = 4 if evo_stage == 0 else 5
				var prev_req: float = 0.0 if evo_stage == 0 else float(GameData.EVO_REQ[k][0])
				var cur_xp: float = maxf(0.0, float(u["evo_xp"]) - prev_req)
				var gap: float = 1.5
				var seg_w: float = (bw - gap * float(segs - 1)) / float(segs)
				for i in segs:
					var fill: float = clampf(cur_xp - float(i), 0.0, 1.0)
					var sx: float = bx + float(i) * (seg_w + gap)
					draw_rect(Rect2(sx, by + bh + 1.5, seg_w, 3.0), Color(0, 0, 0, 0.55))
					if fill > 0.0:
						draw_rect(Rect2(sx, by + bh + 1.5, seg_w * fill, 3.0), Color("#ffe580") if evo_stage == 0 else Color("#ffaa1d"))

		# Feasting ring
		if int(u["eating_target_id"]) != -1:
			var ep: float = minf(1.0, float(u["eat_progress"]))
			draw_arc(Vector2(cx, cy), GameData.R + 6.0, -PI * 0.5, -PI * 0.5 + TAU * ep, 28, Color("#ff9233"), 4.0, true)
			DrawUtil.round_rect(self, Rect2(cx - 25.0, cy + GameData.R - 2.0, 50.0, 12.0), 5.0, Color(0.137, 0.047, 0.0, 0.85))
			DrawUtil.text_mid(self, "FEASTING", cx, cy + GameData.R + 4.0, 8, Color("#ffb84d"))

func _draw_situation_banners() -> void:
	var count: int = mini(2, situations.size())
	for idx in count:
		var s: Dictionary = situations[idx]
		var def: Dictionary = s["def"]
		var is_tele: bool = bool(s["telegraph"])
		var y: float = GameData.TOP + 8.0 + float(idx) * 29.0
		var bw: float = 294.0
		var bx: float = GameData.W * 0.5 - bw * 0.5
		var bg: Color = Color(0.255, 0.149, 0.0, 0.9) if is_tele else Color(0.055, 0.141, 0.098, 0.88)
		var border: Color = Color("#ffc531") if is_tele else def["color"]
		DrawUtil.round_rect(self, Rect2(bx, y, bw, 24.0), 10.0, bg, border, 1.6)
		DrawUtil.draw_sit_icon(self, s["id"], bx + 16.0, y + 12.0, 7.5)
		var lanes: Array = s["lanes"]
		if is_tele:
			var l_txt: String = "ALL"
			if lanes.size() < 5:
				var parts := PackedStringArray()
				for ln in lanes:
					parts.append(str(int(ln) + 1))
				l_txt = "L" + ",".join(parts)
			DrawUtil.text_mid(self, "IN %ds: %s (%s)" % [int(ceil(float(s["timer"]))), def["name"], l_txt], GameData.W * 0.5 + 8.0, y + 12.0, 10, Color("#ffe066"))
		else:
			DrawUtil.text_mid(self, "%s: %s" % [def["name"], def["hint"]], GameData.W * 0.5 + 8.0, y + 10.5, 9, Color("#fff8e7"))
			var ratio: float = clampf(float(s["timer"]) / maxf(0.1, float(s["max_dur"])), 0.0, 1.0)
			draw_rect(Rect2(bx + 10.0, y + 20.0, (bw - 20.0) * ratio, 2.5), def["color"])

func _draw_hud(base_xf: Transform2D) -> void:
	if players.size() < 2:
		return
	for i in 2:
		var p: Dictionary = players[i]
		var y: float = 0.0 if i == 1 else GameData.BOT
		var is_hit: bool = base_flash[i] > 0.0
		var base_dk: Color = Color("#4d1610") if i == 1 else Color("#0e2e4f")
		var base_top: Color = Color("#c73828") if is_hit else (Color("#8f2820") if i == 1 else Color("#185185"))
		var accent_rim: Color = Color("#ff7c68") if i == 1 else Color("#58b9ff")

		# Layered 3D glossy deck strip
		draw_rect(Rect2(0, y, GameData.W, GameData.TOP), base_dk)
		draw_rect(Rect2(0, y, GameData.W, GameData.TOP * 0.56), base_top)
		draw_rect(Rect2(0, y + (GameData.TOP - 3.0 if i == 1 else 0.0), GameData.W, 3.0), accent_rim)

		var hud_xf: Transform2D = base_xf
		if i == 1 and two_player:
			hud_xf = base_xf * Transform2D(PI, Vector2(GameData.W, y * 2.0 + GameData.TOP))
		draw_set_transform_matrix(hud_xf)

		var pname: String = ("RED" if two_player else "CPU") if i == 1 else ("BLUE" if two_player else "YOU")
		var max_hp: int = int(active_level.get("enemy_hp", GameData.MAX_HP)) if (i == 1 and not active_level.is_empty()) else GameData.MAX_HP
		var cur_hp: int = maxi(0, int(p["hp"]))
		var hp_ratio: float = clampf(float(cur_hp) / maxf(1.0, float(max_hp)), 0.0, 1.0)

		# Sleek Player Badge + Glossy HP Bar
		DrawUtil.round_rect(self, Rect2(10.0, y + 12.0, 118.0, 54.0), 12.0, Color(0, 0, 0, 0.34), Color(accent_rim.r, accent_rim.g, accent_rim.b, 0.55), 1.4)
		DrawUtil.text_mid(self, pname, 20.0, y + 25.0, 12, Color("#fffdf5"), HORIZONTAL_ALIGNMENT_LEFT)
		var low: bool = cur_hp <= 5 and sin(anim_time * 9.0) > 0.0
		var hp_c: Color = Color("#ff5c5c") if low else Color("#5ce86e")
		DrawUtil.draw_heart(self, 24.0, y + 48.0, 6.8, Color("#ff6868") if low else Color("#ffcf5c"))
		DrawUtil.round_rect(self, Rect2(36.0, y + 41.0, 82.0, 14.0), 7.0, Color(0, 0, 0, 0.52))
		if hp_ratio > 0.01:
			DrawUtil.round_rect(self, Rect2(36.0, y + 41.0, maxf(10.0, 82.0 * hp_ratio), 14.0), 7.0, hp_c)
			DrawUtil.round_rect(self, Rect2(38.0, y + 42.5, maxf(6.0, 82.0 * hp_ratio - 4.0), 4.0), 2.0, Color(1, 1, 1, 0.32))
		DrawUtil.text_mid(self, "%d/%d" % [cur_hp, max_hp], 77.0, y + 49.0, 8, Color(0, 0, 0, 0.7))
		DrawUtil.text_mid(self, "%d/%d" % [cur_hp, max_hp], 77.0, y + 48.0, 8, Color("#fffdf5"))

		if momentum_count[i] >= 3:
			DrawUtil.round_rect(self, Rect2(74.0, y + 17.0, 48.0, 18.0), 6.0, Color("#ffc531"), Color("#fff5b8"), 1.0)
			DrawUtil.draw_bolt(self, 83.0, y + 26.0, 4.8, Color("#3a2500"))
			DrawUtil.text_mid(self, "%d/5" % momentum_count[i], 90.0, y + 26.0, 9, Color("#3a2500"), HORIZONTAL_ALIGNMENT_LEFT)

		# Recessed Glossy Card Frame for NEXT!
		var pop: float = 1.0 + float(p["swap_pop"]) * 0.14
		var nxt: Dictionary = p["next"]
		var nxt_mut: String = str(nxt.get("mutation", ""))
		var nxt_gold: bool = bool(nxt["gold"])
		var nxt_rim: Color = Color("#ffe25a") if nxt_gold else (Color("#c45cff") if nxt_mut == "thorny" else (Color("#ff8b3d") if not nxt_mut.is_empty() else accent_rim))
		DrawUtil.round_rect(self, Rect2(142.0, y + 11.0, 82.0, 56.0), 12.0, Color(0, 0, 0, 0.42), nxt_rim, 2.0 if (nxt_gold or not nxt_mut.is_empty()) else 1.4)
		DrawUtil.text_mid(self, "NEXT", 159.0, y + 22.0, 8, Color("#ffe885") if nxt_gold else Color("#d8eadb"))
		var nxt_tier: int = 0
		if not active_level.is_empty():
			nxt_tier = (campaign_data.get_tier(nxt["k"]) if (i == 0 and campaign_data != null) else int(active_level.get("enemy_tier", 0)))
		AnimalRenderer.draw_animal(self, nxt["k"], 194.0, y + 40.0, 21.0 * pop, i, nxt_gold, 0, nxt_mut, null, 0.0, 1.0, hud_xf, {}, nxt_tier)
		if not nxt_mut.is_empty():
			AnimalRenderer.draw_mut_badge(self, nxt_mut, 174.0, y + 26.0, 0.85, hud_xf)

		# 3D Glossy SWAP Button with bottom lip & cooldown sweep!
		var sb_x: float = 236.0
		var sb_y: float = y + 16.0
		var sb_w: float = 54.0
		var sb_h: float = 46.0
		var ready: bool = float(p["swap_cd"]) <= 0.0
		DrawUtil.round_rect(self, Rect2(sb_x, sb_y + 4.0, sb_w, sb_h - 4.0), 10.0, Color("#8f5000") if ready else Color("#0b1712"))
		DrawUtil.round_rect(self, Rect2(sb_x, sb_y, sb_w, sb_h - 4.0), 10.0, Color("#fff3a8") if ready else Color(1, 1, 1, 0.25))
		DrawUtil.round_rect(self, Rect2(sb_x + 1.5, sb_y + 1.5, sb_w - 3.0, sb_h - 7.0), 8.5, Color("#f0a208") if ready else Color(0, 0, 0, 0.45))
		if ready:
			DrawUtil.round_rect(self, Rect2(sb_x + 1.5, sb_y + 1.5, sb_w - 3.0, (sb_h - 7.0) * 0.55), 8.5, Color("#ffda47"))
		else:
			var fill_w: float = (sb_w - 3.0) * clampf(1.0 - float(p["swap_cd"]) / GameData.SWAP_CD, 0.0, 1.0)
			DrawUtil.round_rect(self, Rect2(sb_x + 1.5, sb_y + 1.5, maxf(6.0, fill_w), sb_h - 7.0), 8.5, Color(1.0, 0.773, 0.192, 0.48))
		DrawUtil.draw_swap_icon(self, sb_x + sb_w * 0.5, sb_y + (sb_h - 4.0) * 0.5, 10.5, Color("#3a2500") if ready else Color("#fff8e7"))

		# Recessed THEN Card Frame!
		var aft: Dictionary = p["after"]
		var aft_mut: String = str(aft.get("mutation", ""))
		var aft_gold: bool = bool(aft["gold"])
		DrawUtil.round_rect(self, Rect2(302.0, y + 12.0, 62.0, 54.0), 11.0, Color(0, 0, 0, 0.36), Color("#ffe25a") if aft_gold else Color(1, 1, 1, 0.22), 1.3)
		DrawUtil.text_mid(self, "THEN", 333.0, y + 21.0, 8, Color("#b9d6c1"))
		var aft_tier: int = 0
		if not active_level.is_empty():
			aft_tier = (campaign_data.get_tier(aft["k"]) if (i == 0 and campaign_data != null) else int(active_level.get("enemy_tier", 0)))
		AnimalRenderer.draw_animal(self, aft["k"], 333.0, y + 43.0, 15.0 * pop, i, aft_gold, 0, aft_mut, null, 0.0, 1.0, hud_xf, {}, aft_tier)
		if not aft_mut.is_empty():
			AnimalRenderer.draw_mut_badge(self, aft_mut, 319.0, y + 29.0, 0.72, hud_xf)

		# Live Energy / Ready Pill on far right!
		var cd_ratio: float = clampf(1.0 - float(p["cd"]) / maxf(0.05, float(p["cd_max"])), 0.0, 1.0)
		var is_ready: bool = float(p["cd"]) <= 0.0
		var r_col: Color = Color("#49e368") if is_ready else Color("#ffc531")
		DrawUtil.round_rect(self, Rect2(374.0, y + 16.0, 56.0, 44.0), 10.0, Color(0, 0, 0, 0.42), r_col, 1.6)
		DrawUtil.text_mid(self, "READY" if is_ready else "%.1fs" % float(p["cd"]), 402.0, y + 31.0, 10, r_col)
		DrawUtil.round_rect(self, Rect2(380.0, y + 43.0, 44.0, 8.0), 4.0, Color(0, 0, 0, 0.5))
		if cd_ratio > 0.01:
			DrawUtil.round_rect(self, Rect2(380.0, y + 43.0, maxf(6.0, 44.0 * cd_ratio), 8.0), 4.0, r_col)

		# Cooldown bar along lane border
		var bar_y: float = y + GameData.TOP - 5.0 if i == 1 else y
		draw_rect(Rect2(0, bar_y, GameData.W, 5.0), Color(0, 0, 0, 0.38))
		var cd_col: Color = Color("#6eff8a") if (float(p["cd_flash"]) > 0.0 or is_ready) else Color("#ffc531")
		draw_rect(Rect2(0, bar_y, GameData.W * cd_ratio, 5.0), cd_col)

		draw_set_transform_matrix(base_xf)
