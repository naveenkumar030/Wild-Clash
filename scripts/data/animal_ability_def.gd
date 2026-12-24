class_name AnimalAbilityDef
extends Resource

@export_group("Identity")
@export var id: String = "lion"
@export var display_name: String = "Lion"
@export var role: String = "predator" # predator | prey | heavy | air
@export var accent_color: Color = Color("#f2a93b")

@export_group("Core Stats (Stage 1)")
@export var max_hp: float = 120.0
@export var max_stamina: float = 100.0
@export var stamina_regen: float = 24.0
@export var base_speed: float = 175.0
@export var attack_damage: float = 18.0
@export var attack_range: float = 68.0
@export var attack_arc_cos: float = 0.25 # cos(half_angle): 0.25 ~ 75 deg half-cone
@export var attack_cd: float = 0.48
@export var attack_stamina_cost: float = 10.0
@export var attack_style: String = "claw" # claw | bite | gore | slam | swoop | headbutt | kick
@export var body_radius: float = 22.0
@export var knockback_resist: float = 0.0
@export var vision_bonus: float = 1.0

@export_group("Strengths & Weaknesses")
@export var strong_against: PackedStringArray = PackedStringArray() # animal IDs or roles (e.g. "prey", "deer")
@export var weak_against: PackedStringArray = PackedStringArray()   # animal IDs or roles (e.g. "heavy", "elephant")

@export_group("Evolution (3 Stages)")
@export var stage_names: PackedStringArray = PackedStringArray(["Lion", "Alpha Lion", "Apex Lion"])
@export var stage_hp_mults: PackedFloat32Array = PackedFloat32Array([1.0, 1.22, 1.48])
@export var stage_dmg_mults: PackedFloat32Array = PackedFloat32Array([1.0, 1.18, 1.40])
@export var stage_spd_mults: PackedFloat32Array = PackedFloat32Array([1.0, 1.05, 1.10])
@export var stage_cd_mults: PackedFloat32Array = PackedFloat32Array([1.0, 0.92, 0.84])
@export var evo_xp_req: PackedFloat32Array = PackedFloat32Array([45.0, 110.0])

@export_group("Unique Active Ability")
@export var ability_id: String = "roar"
@export var ability_name: String = "King's Roar"
@export var ability_desc: String = "Shockwave + frenzy buff."
@export var ability_cd: float = 7.5
@export var ability_stamina_cost: float = 28.0
@export var ability_duration: float = 3.5
@export var ability_range: float = 165.0
@export var ability_power: float = 26.0

@export_group("Dash / Evade")
@export var dash_distance: float = 135.0
@export var dash_cd: float = 3.2
@export var dash_stamina_cost: float = 22.0

@export_group("Passive Trait")
@export var passive_name: String = "Pride Might"
@export var passive_desc: String = "+15% attack damage while above 50% HP."

func get_stage_name(stage: int) -> String:
	var idx: int = clampi(stage, 0, maxi(0, stage_names.size() - 1))
	if stage_names.is_empty():
		return display_name
	return stage_names[idx]

func get_stage_hp(stage: int) -> float:
	var idx: int = clampi(stage, 0, maxi(0, stage_hp_mults.size() - 1))
	var m: float = 1.0 if stage_hp_mults.is_empty() else stage_hp_mults[idx]
	return round(max_hp * m)

func get_stage_dmg_mult(stage: int) -> float:
	var idx: int = clampi(stage, 0, maxi(0, stage_dmg_mults.size() - 1))
	return 1.0 if stage_dmg_mults.is_empty() else stage_dmg_mults[idx]

func get_stage_spd_mult(stage: int) -> float:
	var idx: int = clampi(stage, 0, maxi(0, stage_spd_mults.size() - 1))
	return 1.0 if stage_spd_mults.is_empty() else stage_spd_mults[idx]

func get_stage_cd_mult(stage: int) -> float:
	var idx: int = clampi(stage, 0, maxi(0, stage_cd_mults.size() - 1))
	return 1.0 if stage_cd_mults.is_empty() else stage_cd_mults[idx]

func get_xp_req(next_stage_idx: int) -> float:
	if evo_xp_req.is_empty():
		return 45.0 if next_stage_idx == 0 else 110.0
	return evo_xp_req[clampi(next_stage_idx, 0, evo_xp_req.size() - 1)]
