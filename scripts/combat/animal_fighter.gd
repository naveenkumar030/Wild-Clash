class_name AnimalFighter
extends Node2D

# Reusable standalone modular animal fighter scene/component driven by AnimalAbilityDef.
# Supports Health, Stamina, Ability/Dash Cooldowns, 3-stage Evolution, Attack Animations,
# Strengths/Weaknesses via CombatMath, optional AI control, and PC/Mobile inputs.
# Drop scenes/animal_fighter.tscn into any arena or test scene and assign `animal_id` or `def`.

signal damaged(amount: float, tag: String, attacker: AnimalFighter)
signal evolved(stage: int, stage_name: String)
signal ability_cast(ability_id: String)
signal died(killer: AnimalFighter)
signal stats_changed

@export var animal_id: String = "lion"
@export var def: AnimalAbilityDef = null
@export var is_player_controlled: bool = true
@export var is_ai_controlled: bool = false
@export var team_id: int = 0
@export var armor_tier: int = 0
@export var fighter_name: String = ""

var hp: float = 120.0
var max_hp: float = 120.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var shield: float = 0.0
var evo_stage: int = 0
var xp: float = 0.0
var alive: bool = true

var atk_cd: float = 0.0
var ab_cd: float = 0.0
var dash_cd: float = 0.0
var stam_delay: float = 0.0
var stun_t: float = 0.0
var slow_t: float = 0.0
var frenzy_t: float = 0.0
var haste_t: float = 0.0
var aim_angle: float = 0.0
var velocity := Vector2.ZERO

# Animation & VFX state
var _walk_phase: float = 0.0
var _lunge_t: float = 0.0
var _hit_flash: float = 0.0
var _popups: Array[Dictionary] = []
var _slash_t: float = 0.0
var _ring_t: float = 0.0
var _ring_r: float = 0.0

var _ai_target: AnimalFighter = null
var _ai_timer: float = 0.0

func _ready() -> void:
	if def == null:
		def = AnimalRegistry.get_def(animal_id)
	if fighter_name.is_empty():
		fighter_name = def.display_name
	reset_stats()

func setup_animal(p_id: String, p_team: int = 0, p_armor_tier: int = 0) -> void:
	animal_id = p_id
	def = AnimalRegistry.get_def(p_id)
	team_id = p_team
	armor_tier = clampi(p_armor_tier, 0, 6)
	fighter_name = def.display_name
	reset_stats()

func reset_stats() -> void:
	evo_stage = 0
	xp = 0.0
	alive = true
	max_hp = def.get_stage_hp(0)
	hp = max_hp
	max_stamina = def.max_stamina
	stamina = max_stamina
	shield = 0.0
	atk_cd = 0.0
	ab_cd = 0.0
	dash_cd = 0.0
	stam_delay = 0.0
	stun_t = 0.0
	slow_t = 0.0
	frenzy_t = 0.0
	haste_t = 0.0
	_popups.clear()
	stats_changed.emit()

func grant_xp(amount: float) -> void:
	if not alive or evo_stage >= 2:
		return
	xp += amount * (1.35 if def.id == "sheep" else 1.0)
	while evo_stage < 2 and xp >= def.get_xp_req(evo_stage):
		evo_stage += 1
		var old_max: float = max_hp
		max_hp = def.get_stage_hp(evo_stage)
		hp = minf(max_hp, hp + (max_hp - old_max) + round(max_hp * 0.2))
		max_stamina = def.max_stamina + float(evo_stage) * 10.0
		stamina = max_stamina
		_ring_t = 0.45
		_ring_r = 72.0
		_add_popup(def.get_stage_name(evo_stage).to_upper() + "!", Color("#ffe25a"))
		evolved.emit(evo_stage, def.get_stage_name(evo_stage))
		stats_changed.emit()

func try_attack(targets: Array) -> bool:
	if not alive or stun_t > 0.0 or atk_cd > 0.0:
		return false
	if not CombatMath.can_spend_stamina(stamina, def.attack_stamina_cost):
		_add_popup("LOW STAM", Color("#ff8a65"))
		return false
	stamina -= def.attack_stamina_cost
	stam_delay = CombatMath.STAMINA_REGEN_DELAY
	atk_cd = def.attack_cd * def.get_stage_cd_mult(evo_stage)
	_lunge_t = 0.16
	_slash_t = 0.18
	var aim_dir := Vector2(cos(aim_angle), sin(aim_angle))
	var hit_any: bool = false
	for t_v in targets:
		var t: AnimalFighter = t_v as AnimalFighter
		if t == null or t == self or not t.alive or t.team_id == team_id:
			continue
		if CombatMath.is_in_attack_cone(global_position, aim_dir, t.global_position, t.def.body_radius, def.attack_range, def.attack_arc_cos):
			var res: Dictionary = CombatMath.compute_attack_damage(
				def, t.def, evo_stage, 1.0, hp / maxf(1.0, max_hp), frenzy_t > 0.0, false, t.armor_tier
			)
			t.receive_damage(float(res["damage"]), str(res["tag"]), self, aim_dir * 160.0)
			hit_any = true
	if hit_any:
		grant_xp(6.0)
	stats_changed.emit()
	return true

func try_ability(targets: Array) -> bool:
	if not alive or stun_t > 0.0 or ab_cd > 0.0:
		return false
	if not CombatMath.can_spend_stamina(stamina, def.ability_stamina_cost):
		_add_popup("LOW STAM", Color("#ff8a65"))
		return false
	stamina -= def.ability_stamina_cost
	stam_delay = CombatMath.STAMINA_REGEN_DELAY
	ab_cd = def.ability_cd * def.get_stage_cd_mult(evo_stage)
	_ring_t = 0.42
	_ring_r = def.ability_range
	var dmg: float = def.ability_power * def.get_stage_dmg_mult(evo_stage)
	match def.ability_id:
		"roar":
			frenzy_t = def.ability_duration
			_pulse_damage(targets, def.ability_range, dmg, "ROAR")
		"wool_guard":
			shield = minf(90.0, shield + def.ability_power)
			_add_popup("+%d SHIELD" % int(def.ability_power), Color("#5ee7ff"))
		"fleet_gale":
			haste_t = def.ability_duration
			dash_cd = 0.0
			hp = minf(max_hp, hp + def.ability_power)
			stamina = minf(max_stamina, stamina + 35.0)
			_add_popup("HASTE!", Color("#7cf7ff"))
		_:
			_pulse_damage(targets, def.ability_range, dmg, def.ability_name.to_upper())
	ability_cast.emit(def.ability_id)
	stats_changed.emit()
	return true

func _pulse_damage(targets: Array, radius: float, raw_dmg: float, tag: String) -> void:
	for t_v in targets:
		var t: AnimalFighter = t_v as AnimalFighter
		if t == null or t == self or not t.alive or t.team_id == team_id:
			continue
		var dvec: Vector2 = t.global_position - global_position
		if dvec.length() <= radius + t.def.body_radius:
			var mm: float = CombatMath.get_matchup_mult(def, t.def)
			t.receive_damage(round(raw_dmg * mm), tag, self, dvec.normalized() * 240.0)

func try_dash(move_dir: Vector2) -> bool:
	if not alive or stun_t > 0.0 or dash_cd > 0.0:
		return false
	if not CombatMath.can_spend_stamina(stamina, def.dash_stamina_cost):
		return false
	stamina -= def.dash_stamina_cost
	stam_delay = CombatMath.STAMINA_REGEN_DELAY
	dash_cd = def.dash_cd * def.get_stage_cd_mult(evo_stage)
	var d: Vector2 = move_dir.normalized() if move_dir.length_squared() > 0.04 else Vector2(cos(aim_angle), sin(aim_angle))
	global_position += d * def.dash_distance
	_ring_t = 0.25
	_ring_r = 42.0
	stats_changed.emit()
	return true

func receive_damage(amount: float, tag: String, attacker: AnimalFighter = null, knock: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	var dmg: float = maxf(1.0, amount)
	if shield > 0.0:
		var ab: float = minf(shield, dmg)
		shield -= ab
		dmg -= ab
	hp = maxf(0.0, hp - dmg)
	_hit_flash = 0.16
	global_position += knock * (1.0 - def.knockback_resist) * 0.08
	var pcol: Color = Color("#ffe25a") if tag == "STRONG!" or tag == "AMBUSH!" else (Color("#a8b8c7") if tag == "RESIST" else Color("#ff8b78"))
	_add_popup(("-%d %s" % [int(round(amount)), tag]).strip_edges(), pcol)
	damaged.emit(amount, tag, attacker)
	if hp <= 0.0:
		alive = false
		if attacker != null:
			attacker.grant_xp(30.0)
		died.emit(attacker)
	stats_changed.emit()

func _add_popup(txt: String, col: Color) -> void:
	if _popups.size() > 12:
		_popups.pop_front()
	_popups.append({"text": txt, "pos": Vector2(0.0, -def.body_radius - 16.0), "col": col, "life": 0.75, "max_life": 0.75})

func _physics_process(delta: float) -> void:
	var dt: float = minf(0.05, delta)
	atk_cd = maxf(0.0, atk_cd - dt)
	ab_cd = maxf(0.0, ab_cd - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	stam_delay = maxf(0.0, stam_delay - dt)
	stun_t = maxf(0.0, stun_t - dt)
	slow_t = maxf(0.0, slow_t - dt)
	frenzy_t = maxf(0.0, frenzy_t - dt)
	haste_t = maxf(0.0, haste_t - dt)
	_lunge_t = maxf(0.0, _lunge_t - dt)
	_slash_t = maxf(0.0, _slash_t - dt)
	_hit_flash = maxf(0.0, _hit_flash - dt)
	_ring_t = maxf(0.0, _ring_t - dt)

	var kept: Array[Dictionary] = []
	for p in _popups:
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) > 0.0:
			p["pos"] = (p["pos"] as Vector2) + Vector2(0.0, -42.0 * dt)
			kept.append(p)
	_popups = kept

	if not alive:
		queue_redraw()
		return

	var move_dir := Vector2.ZERO
	if is_player_controlled:
		if Input.is_action_pressed("br_move_left"): move_dir.x -= 1.0
		if Input.is_action_pressed("br_move_right"): move_dir.x += 1.0
		if Input.is_action_pressed("br_move_up"): move_dir.y -= 1.0
		if Input.is_action_pressed("br_move_down"): move_dir.y += 1.0
		if move_dir.length_squared() > 1.0:
			move_dir = move_dir.normalized()
		if not DisplayServer.is_touchscreen_available():
			var d_m: Vector2 = get_global_mouse_position() - global_position
			if d_m.length_squared() > 16.0:
				aim_angle = d_m.angle()
		elif move_dir.length_squared() > 0.04:
			aim_angle = move_dir.angle()
	elif is_ai_controlled:
		_ai_timer -= dt
		if _ai_timer <= 0.0:
			_ai_timer = 0.22
			_pick_ai_target()
		if _ai_target != null and _ai_target.alive:
			var to_t: Vector2 = _ai_target.global_position - global_position
			var dist: float = to_t.length()
			aim_angle = to_t.angle()
			if dist > def.attack_range * 0.85:
				move_dir = to_t.normalized()
			else:
				try_attack([_ai_target])
			if dist <= def.ability_range * 0.9:
				try_ability([_ai_target])

	var spd: float = def.base_speed * def.get_stage_spd_mult(evo_stage)
	if frenzy_t > 0.0: spd *= 1.25
	if haste_t > 0.0: spd *= 1.42
	if slow_t > 0.0: spd *= 0.62
	velocity = Vector2.ZERO if stun_t > 0.0 else move_dir * spd
	global_position += velocity * dt
	if velocity.length_squared() > 16.0:
		_walk_phase += dt * clampf(velocity.length() / 28.0, 2.0, 8.0)

	stamina = CombatMath.step_stamina(stamina, max_stamina, def.stamina_regen, stam_delay, move_dir.length_squared() > 0.04, dt)
	queue_redraw()

func _pick_ai_target() -> void:
	_ai_target = null
	var best_d: float = 650.0
	for n in get_tree().get_nodes_in_group("animal_fighters"):
		var f: AnimalFighter = n as AnimalFighter
		if f == null or f == self or not f.alive or f.team_id == team_id:
			continue
		var d: float = global_position.distance_to(f.global_position)
		if d < best_d:
			best_d = d
			_ai_target = f

func _draw() -> void:
	if not alive or def == null:
		return
	var sc: float = 1.0 + float(evo_stage) * 0.10
	var lunge_off: Vector2 = Vector2(cos(aim_angle), sin(aim_angle)) * (sin((_lunge_t / 0.16) * PI) * 12.0 if _lunge_t > 0.0 else 0.0)
	if _ring_t > 0.0:
		var rp: float = 1.0 - _ring_t / 0.45
		draw_arc(Vector2.ZERO, lerpf(16.0, _ring_r, rp), 0.0, TAU, 28, Color(def.accent_color.r, def.accent_color.g, def.accent_color.b, 1.0 - rp), 4.0, true)
	if _slash_t > 0.0:
		var sp: float = 1.0 - _slash_t / 0.18
		draw_arc(lunge_off + Vector2(cos(aim_angle), sin(aim_angle)) * 20.0, def.attack_range * 0.65, aim_angle - 0.8, aim_angle + 0.8, 12, Color(def.accent_color.r, def.accent_color.g, def.accent_color.b, 1.0 - sp), 6.0 * (1.0 - sp), true)
	DrawUtil.oval(self, 0.0, 12.0, def.body_radius * 0.9 * sc, def.body_radius * 0.4 * sc, Color(0, 0, 0, 0.32), 14)
	var anim := {"rot": aim_angle + PI * 0.5, "walk_phase": _walk_phase, "vel_norm": clampf(velocity.length() / maxf(1.0, def.base_speed), 0.0, 1.4), "chomp": _lunge_t / 0.16}
	AnimalRenderer.draw_animal(self, def.id, lunge_off.x, lunge_off.y, def.body_radius * sc, team_id, false, evo_stage, "", null, _hit_flash, 1.0, Transform2D.IDENTITY, anim, armor_tier)

	# Compact HP + Stamina bars above fighter
	var bw: float = 42.0
	var by: float = -def.body_radius * sc - 14.0
	draw_rect(Rect2(-bw * 0.5 - 1.0, by - 1.0, bw + 2.0, 9.5), Color(0, 0, 0, 0.72))
	draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0), 4.0), Color("#49e368") if team_id == 0 else Color("#ff5b4a"))
	draw_rect(Rect2(-bw * 0.5, by + 4.8, bw * clampf(stamina / maxf(1.0, max_stamina), 0.0, 1.0), 2.8), Color("#ffca28"))
	DrawUtil.text_outline(self, def.get_stage_name(evo_stage), 0.0, by - 9.0, 9, Color("#fffdf5"), Color(0, 0, 0, 0.75), 2)

	for p in _popups:
		var pa: float = clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var pc: Color = p["col"]
		DrawUtil.text_outline(self, str(p["text"]), (p["pos"] as Vector2).x, (p["pos"] as Vector2).y, 11, Color(pc.r, pc.g, pc.b, pa), Color(0, 0, 0, pa * 0.85), 3)
