class_name CombatMath
extends RefCounted

# Single source of truth for balanced Wild Clash combat math, strengths/weaknesses,
# stamina regen/consumption, evolution scaling, and attack arc checks.

const STRONG_MULT: float = 1.25
const WEAK_MULT: float = 0.82
const STAMINA_REGEN_DELAY: float = 0.55
const EXHAUST_REGEN_MULT: float = 0.65

static func get_matchup_mult(attacker: AnimalAbilityDef, defender: AnimalAbilityDef) -> float:
	if attacker == null or defender == null:
		return 1.0
	var is_strong: bool = attacker.strong_against.has(defender.id) or attacker.strong_against.has(defender.role)
	var is_weak: bool = attacker.weak_against.has(defender.id) or attacker.weak_against.has(defender.role)
	if is_strong and not is_weak:
		return STRONG_MULT
	if is_weak and not is_strong:
		return WEAK_MULT
	return 1.0

static func get_matchup_tag(mult: float) -> String:
	if mult >= 1.20:
		return "STRONG!"
	if mult <= 0.86:
		return "RESIST"
	return ""

static func format_matchup_list(tags: PackedStringArray) -> String:
	if tags.is_empty():
		return "None"
	var parts: Array[String] = []
	for t in tags:
		parts.append(str(t).capitalize())
	return ", ".join(parts)

static func compute_attack_damage(
	attacker_def: AnimalAbilityDef,
	defender_def: AnimalAbilityDef,
	evo_stage: int,
	power_mult: float,
	hp_ratio: float,
	frenzy_active: bool,
	ambush_active: bool,
	defender_armor_tier: int,
	ignore_armor: bool = false
) -> Dictionary:
	var dmg: float = attacker_def.attack_damage * power_mult * attacker_def.get_stage_dmg_mult(evo_stage)
	var is_crit: bool = false
	if frenzy_active:
		dmg *= 1.25
	if attacker_def.id == "lion" and hp_ratio > 0.5:
		dmg *= 1.15
	if ambush_active:
		dmg *= 1.60
		is_crit = true

	var matchup_mult: float = get_matchup_mult(attacker_def, defender_def)
	dmg *= matchup_mult

	if not ignore_armor and defender_armor_tier > 0:
		dmg *= CampaignData.armor_damage_mult(mini(2, defender_armor_tier / 2))

	dmg = maxf(1.0, round(dmg))
	return {
		"damage": dmg,
		"matchup_mult": matchup_mult,
		"tag": "AMBUSH!" if is_crit else get_matchup_tag(matchup_mult),
		"is_crit": is_crit,
		"is_strong": matchup_mult >= 1.20,
		"is_resist": matchup_mult <= 0.86,
	}

static func can_spend_stamina(current_stamina: float, cost: float) -> bool:
	return current_stamina >= cost

static func step_stamina(current: float, max_stam: float, regen_rate: float, regen_delay: float, is_moving: bool, dt: float) -> float:
	if regen_delay > 0.0:
		return current
	var mult: float = 0.82 if is_moving else 1.20
	if current < max_stam * 0.20:
		mult *= EXHAUST_REGEN_MULT
	return minf(max_stam, current + regen_rate * mult * dt)

static func is_in_attack_cone(origin: Vector2, aim_dir: Vector2, target_pos: Vector2, target_radius: float, atk_range: float, arc_cos: float) -> bool:
	var to_t: Vector2 = target_pos - origin
	var dist: float = to_t.length()
	if dist > atk_range + target_radius:
		return false
	if dist <= 12.0:
		return true
	return to_t.normalized().dot(aim_dir) >= arc_cos
