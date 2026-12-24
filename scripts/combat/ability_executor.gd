class_name AbilityExecutor
extends RefCounted

# Modular ability dispatcher for Battle Royale & standalone AnimalFighter scenes.
# To add a new animal ability:
#   1. Create resources/animals/<id>.tres with a new ability_id.
#   2. Register a handler in this class (or call register_custom_ability()).

static var _custom_handlers: Dictionary = {} # ability_id -> Callable(ctx: Dictionary)

static func register_custom_ability(ability_id: String, handler: Callable) -> void:
	if not ability_id.is_empty() and handler.is_valid():
		_custom_handlers[ability_id] = handler

static func execute_br_ability(sim: BRSimulation, a: Dictionary, def: AnimalAbilityDef) -> bool:
	var aid: int = int(a["id"])
	var pos: Vector2 = a["pos"] as Vector2
	var dir := Vector2(cos(float(a["aim"])), sin(float(a["aim"])))
	var evo_stage: int = int(a["evo_stage"])
	var pwr_scale: float = float(a["power_mult"]) * def.get_stage_dmg_mult(evo_stage)

	if _custom_handlers.has(def.ability_id):
		(_custom_handlers[def.ability_id] as Callable).call({
			"sim": sim, "actor": a, "def": def, "pos": pos, "dir": dir, "power_scale": pwr_scale,
		})
		return true

	match def.ability_id:
		"roar":
			# Lion: King's Roar — AoE knockback + damage + frenzy buff.
			a["frenzy_t"] = def.ability_duration
			sim.fx_occurred.emit("ring", pos, dir, def.ability_range, "#ffc531", aid, def.id)
			sim.apply_aoe_damage(a, pos, def.ability_range, def.ability_power * pwr_scale, "ROAR", 440.0, 0.9, 0.0)
			return true
		"pounce":
			# Tiger: Shadow Pounce — high-speed ambush lunge.
			a["charge_dir"] = dir
			a["charge_t"] = def.ability_duration
			a["charge_hit"] = {}
			sim.fx_occurred.emit("lunge", pos, dir, def.ability_range, "#ff8b38", aid, def.id)
			return true
		"death_roll":
			# Croc: Death Roll — jaw clamp stun + 25% lifesteal heal.
			var center_hit: Vector2 = pos + dir * 42.0
			sim.fx_occurred.emit("ring", center_hit, dir, def.ability_range * 0.85, "#42e38f", aid, def.id)
			var healed: float = sim.apply_aoe_damage(a, pos + dir * 32.0, def.ability_range * 0.72, def.ability_power * pwr_scale, "DEATH ROLL", -90.0, 0.0, def.ability_duration) * 0.25
			if healed > 0.0:
				a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + healed)
			return true
		"wool_guard":
			# Sheep: Wool Guard — +shield, haste & knockback pulse.
			a["shield"] = minf(float(a["max_shield"]), float(a["shield"]) + def.ability_power * (1.0 + float(evo_stage) * 0.15))
			a["wool_t"] = def.ability_duration
			sim.fx_occurred.emit("shield", pos, dir, def.ability_range, "#fff8e7", aid, def.id)
			sim.apply_aoe_damage(a, pos, def.ability_range, 10.0 * pwr_scale, "WOOL BURST", 390.0, 0.0, 0.0)
			return true
		"fleet_gale":
			# Deer: Fleet Gale — speed burst, dash reset, stamina surge & heal.
			a["haste_t"] = def.ability_duration
			a["dash_cd"] = 0.0
			a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + def.ability_power * (1.0 + float(evo_stage) * 0.20))
			a["stamina"] = minf(float(a["max_stamina"]), float(a["stamina"]) + 35.0)
			sim.fx_occurred.emit("ring", pos, dir, 90.0, "#7cf7ff", aid, def.id)
			return true
		"quake_stomp":
			# Elephant: Earthquake Stomp — massive seismic AoE + slow + knockback.
			sim.fx_occurred.emit("quake", pos, dir, def.ability_range, "#ffd480", aid, def.id)
			sim.apply_aoe_damage(a, pos, def.ability_range, def.ability_power * pwr_scale, "QUAKE", 480.0, def.ability_duration, 0.0)
			return true
		"horn_charge":
			# Rhino: Horn Stampede — unstoppable plowing charge.
			a["charge_dir"] = dir
			a["charge_t"] = def.ability_duration
			a["charge_hit"] = {}
			sim.fx_occurred.emit("lunge", pos, dir, def.ability_range, "#ffe066", aid, def.id)
			return true
		"sky_dive":
			# Eagle: Sky Dive — brief airborne flight over obstacles then slam.
			a["air_start"] = pos
			var target_p: Vector2 = pos + dir * def.ability_range
			target_p.x = clampf(target_p.x, 48.0, BRTypes.WORLD_SIZE - 48.0)
			target_p.y = clampf(target_p.y, 48.0, BRTypes.WORLD_SIZE - 48.0)
			a["air_target"] = sim.world.resolve_obstacle_push(target_p, float(a["radius"]))
			a["air_t"] = def.ability_duration
			sim.fx_occurred.emit("dive", a["air_target"] as Vector2, dir, 130.0, "#7cf7ff", aid, def.id)
			return true
	return false
