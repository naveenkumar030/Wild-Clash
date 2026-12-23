class_name CampaignData
extends RefCounted

const SAVE_PATH: String = "user://wild_clash_campaign_v1.json"
const MAX_LEVEL: int = 100
const MAX_STARS: int = MAX_LEVEL * 3

# 7 escalating Armor Tiers (0..6) covering Normal -> Epic -> Legendary!
const ARMOR_TIERS: Array[Dictionary] = [
	{"tier": 0, "name": "Wild Hide",       "rarity": "normal",    "hp_mult": 1.00, "pwr_mult": 1.00, "armor": 0, "color": Color("#8da899"), "cost": 0},
	{"tier": 1, "name": "Leather Armor",   "rarity": "normal",    "hp_mult": 1.14, "pwr_mult": 1.10, "armor": 1, "color": Color("#b87b44"), "cost": 80},
	{"tier": 2, "name": "Iron Plate",      "rarity": "normal",    "hp_mult": 1.30, "pwr_mult": 1.22, "armor": 2, "color": Color("#a9b8c7"), "cost": 160},
	{"tier": 3, "name": "Emerald Guard",   "rarity": "epic",      "hp_mult": 1.48, "pwr_mult": 1.36, "armor": 3, "color": Color("#3ae8b0"), "cost": 280},
	{"tier": 4, "name": "Royal Gold",      "rarity": "epic",      "hp_mult": 1.68, "pwr_mult": 1.52, "armor": 4, "color": Color("#ffc531"), "cost": 450},
	{"tier": 5, "name": "Obsidian Plate",  "rarity": "legendary", "hp_mult": 1.92, "pwr_mult": 1.70, "armor": 5, "color": Color("#c45cff"), "cost": 700},
	{"tier": 6, "name": "Celestial Crown", "rarity": "legendary", "hp_mult": 2.20, "pwr_mult": 1.92, "armor": 6, "color": Color("#5ef2ff"), "cost": 1000},
]

const RARITY_COLOR: Dictionary = {
	"normal": Color("#6fd492"),
	"epic": Color("#c45cff"),
	"legendary": Color("#ffc531"),
}

const RARITY_BG: Dictionary = {
	"normal": Color("#173d28"),
	"epic": Color("#2e1647"),
	"legendary": Color("#472e08"),
}

const CRATE_DEFS: Dictionary = {
	"normal":    {"id": "normal",    "name": "NORMAL BOX",    "cost": 100, "color": Color("#52d17c"), "trim": Color("#c8ffd8"), "dark": Color("#144f2a")},
	"epic":      {"id": "epic",      "name": "EPIC BOX",      "cost": 260, "color": Color("#b44dff"), "trim": Color("#f0ccff"), "dark": Color("#3c1361")},
	"legendary": {"id": "legendary", "name": "LEGENDARY BOX", "cost": 550, "color": Color("#ffbe24"), "trim": Color("#fff5b8"), "dark": Color("#6e4300")},
}

const CRATE_KEYS: Array[String] = ["normal", "epic", "legendary"]

# 12 Collectible Gear Items (4 Normal, 4 Epic, 4 Legendary) across 3 slots: armor, weapon, charm
const ITEM_DEFS: Array[Dictionary] = [
	# NORMAL
	{"id": "hide_vest",    "name": "Spiked Vest",   "slot": "armor",  "rarity": "normal",    "armor": 1, "hp_pct": 0.06, "pwr_pct": 0.00, "spd_pct": 0.00, "mass_pct": 0.05, "coin_pct": 0.00, "desc": "+1 Armor, +6% HP"},
	{"id": "bone_fang",    "name": "Bone Fang",     "slot": "weapon", "rarity": "normal",    "armor": 0, "hp_pct": 0.00, "pwr_pct": 0.10, "spd_pct": 0.00, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+10% Power"},
	{"id": "leaf_boots",   "name": "Swift Leaf",    "slot": "charm",  "rarity": "normal",    "armor": 0, "hp_pct": 0.00, "pwr_pct": 0.00, "spd_pct": 0.08, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+8% Speed"},
	{"id": "coin_pouch",   "name": "Hunter Pouch",  "slot": "charm",  "rarity": "normal",    "armor": 0, "hp_pct": 0.00, "pwr_pct": 0.00, "spd_pct": 0.00, "mass_pct": 0.00, "coin_pct": 0.20, "desc": "+20% Coins"},
	# EPIC
	{"id": "iron_aegis",   "name": "Iron Aegis",    "slot": "armor",  "rarity": "epic",      "armor": 2, "hp_pct": 0.14, "pwr_pct": 0.00, "spd_pct": 0.00, "mass_pct": 0.15, "coin_pct": 0.00, "desc": "+2 Armor, +14% HP"},
	{"id": "storm_claw",   "name": "Storm Claw",    "slot": "weapon", "rarity": "epic",      "armor": 0, "hp_pct": 0.00, "pwr_pct": 0.22, "spd_pct": 0.04, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+22% Power, +4% Spd"},
	{"id": "swift_plume",  "name": "Eagle Plume",   "slot": "charm",  "rarity": "epic",      "armor": 0, "hp_pct": 0.04, "pwr_pct": 0.06, "spd_pct": 0.16, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+16% Speed, +6% Pwr"},
	{"id": "blood_idol",   "name": "Frenzy Idol",   "slot": "weapon", "rarity": "epic",      "armor": 0, "hp_pct": 0.12, "pwr_pct": 0.15, "spd_pct": 0.00, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+15% Power, +12% HP"},
	# LEGENDARY
	{"id": "dragon_plate", "name": "Dragon Plate",  "slot": "armor",  "rarity": "legendary", "armor": 3, "hp_pct": 0.26, "pwr_pct": 0.06, "spd_pct": 0.00, "mass_pct": 0.22, "coin_pct": 0.00, "desc": "+3 Armor, +26% HP"},
	{"id": "solar_fang",   "name": "Solar Fang",    "slot": "weapon", "rarity": "legendary", "armor": 0, "hp_pct": 0.08, "pwr_pct": 0.38, "spd_pct": 0.10, "mass_pct": 0.00, "coin_pct": 0.00, "desc": "+38% Power, +10% Spd"},
	{"id": "royal_crown",  "name": "Apex Crown",    "slot": "charm",  "rarity": "legendary", "armor": 2, "hp_pct": 0.18, "pwr_pct": 0.18, "spd_pct": 0.06, "mass_pct": 0.08, "coin_pct": 0.15, "desc": "+2 Arm, +18% HP/Pwr"},
	{"id": "titan_heart",  "name": "Titan Heart",   "slot": "armor",  "rarity": "legendary", "armor": 2, "hp_pct": 0.35, "pwr_pct": 0.10, "spd_pct": 0.00, "mass_pct": 0.40, "coin_pct": 0.00, "desc": "+35% HP, +40% Mass"},
]

const BIOMES: Array[Dictionary] = [
	{"id": "meadow",    "name": "SUNLIT MEADOW",    "start": 1,  "end": 20,  "tint": Color(1.0, 1.0, 1.0, 1.0),       "tag_col": Color("#98f576"), "bg_col": Color("#193819")},
	{"id": "monsoon",   "name": "MONSOON VALLEY",   "start": 21, "end": 40,  "tint": Color(0.82, 0.96, 1.0, 1.0),     "tag_col": Color("#6ef5ff"), "bg_col": Color("#0f3338")},
	{"id": "savanna",   "name": "GOLDEN SAVANNA",   "start": 41, "end": 60,  "tint": Color(1.08, 0.95, 0.72, 1.0),    "tag_col": Color("#ffe066"), "bg_col": Color("#402b0b")},
	{"id": "obsidian",  "name": "OBSIDIAN CANYON",  "start": 61, "end": 80,  "tint": Color(0.95, 0.74, 0.88, 1.0),    "tag_col": Color("#df8aff"), "bg_col": Color("#2d113d")},
	{"id": "celestial", "name": "CELESTIAL SUMMIT", "start": 81, "end": 100, "tint": Color(0.76, 0.90, 1.12, 1.0),    "tag_col": Color("#7cf7ff"), "bg_col": Color("#13254a")},
]

const LEVEL_NAMES_PREFIX: Array[String] = [
	"Sunlit", "Wild", "River", "Iron", "Shadow", "Storm", "Dust", "Emerald", "Golden", "Obsidian",
	"Royal", "Feral", "Thorn", "Rapid", "Apex", "Crimson", "Frost", "Solar", "Titan", "Crown",
]
const LEVEL_NAMES_SUFFIX: Array[String] = [
	"Clash", "Duel", "Pack", "Crossing", "Mire", "Ambush", "Surge", "Gauntlet", "Brawl", "Trial",
	"Stampede", "Ridge", "Basin", "Pass", "Bastion", "Sanctum", "Hunt", "Charge", "Gate", "Warden",
]
const SIT_ROTATION: Array[String] = ["", "grazing", "grass", "wild", "flood", "mud", "dust", "drought"]

static var LEVELS: Array[Dictionary] = []

static func _static_init() -> void:
	_build_levels()

static func _build_levels() -> void:
	if not LEVELS.is_empty():
		return
	for lv in range(1, MAX_LEVEL + 1):
		var biome_idx: int = clampi((lv - 1) / 20, 0, 4)
		var biome_def: Dictionary = BIOMES[biome_idx]
		var is_chapter_boss: bool = (lv % 10 == 0)
		var is_mini_boss: bool = (lv % 5 == 0 and not is_chapter_boss)

		# Smoothly escalating mode & AI difficulty
		var mode_k: String = "classic" if lv <= 3 else ("standard" if (lv <= 28 and not is_chapter_boss) or (lv <= 44 and lv % 2 == 0) else "chaos")
		var ai_k: String = "chill" if lv <= 8 else ("smart" if lv <= 32 else "apex")

		# Smoothly escalating enemy HP (14 -> ~80 with boss spikes!)
		var enemy_hp: int = 14 + int(round(float(lv - 1) * 0.56))
		if is_chapter_boss:
			enemy_hp += 8
		elif is_mini_boss:
			enemy_hp += 4

		# Smoothly escalating enemy Armor Tier (0 -> 6)
		var enemy_tier: int = 0
		if lv >= 93: enemy_tier = 6
		elif lv >= 71: enemy_tier = 5
		elif lv >= 49: enemy_tier = 4
		elif lv >= 31: enemy_tier = 3
		elif lv >= 13: enemy_tier = 2
		elif lv >= 5: enemy_tier = 1
		if is_chapter_boss and lv >= 20 and enemy_tier < 6:
			enemy_tier = mini(6, enemy_tier + (1 if lv % 20 == 0 else 0))

		# Continuous toughness multiplier (0.88x -> 2.02x + boss spike!)
		var stat_mult: float = 0.88 + float(lv - 1) * 0.0115
		if is_chapter_boss:
			stat_mult += 0.09
		elif is_mini_boss:
			stat_mult += 0.04
		stat_mult = round(stat_mult * 100.0) / 100.0

		var gold_bonus: float = round(clampf(float(lv - 1) * 0.0038, 0.0, 0.38) * 1000.0) / 1000.0
		if is_chapter_boss:
			gold_bonus += 0.05

		# Escalating Coin reward
		var coins_r: int = 100 + int(round(float(lv - 1) * 10.5))
		if is_chapter_boss:
			coins_r = int(round(float(coins_r) * 1.45))
		elif is_mini_boss:
			coins_r = int(round(float(coins_r) * 1.22))

		# Guaranteed Credit Box drop on bosses & milestone levels
		var reward_crate: String = ""
		if lv == 100:
			reward_crate = "legendary"
		elif is_chapter_boss:
			reward_crate = "legendary"
		elif is_mini_boss:
			reward_crate = "epic"
		elif lv % 2 == 0 or lv == 1:
			reward_crate = "normal"

		# Free Armor milestone gifts on key early/chapter levels
		var gift_k: String = ""
		var gift_t: int = 0
		match lv:
			1:  gift_k = "lion";     gift_t = 1
			6:  gift_k = "sheep";    gift_t = 1
			12: gift_k = "croc";     gift_t = 2
			20: gift_k = "tiger";    gift_t = 2
			35: gift_k = "rhino";    gift_t = 3
			50: gift_k = "eagle";    gift_t = 3
			65: gift_k = "deer";     gift_t = 4
			80: gift_k = "elephant"; gift_t = 4
			100: gift_k = "lion";    gift_t = 6

		# Biome-themed situation
		var fs: String = ""
		if lv == 1:
			fs = ""
		elif biome_idx == 0:
			fs = ["grazing", "grass", "wild", ""][lv % 4]
		elif biome_idx == 1:
			fs = ["flood", "mud", "grass", "flood"][lv % 4]
		elif biome_idx == 2:
			fs = ["dust", "drought", "wild", "dust"][lv % 4]
		elif biome_idx == 3:
			fs = ["drought", "dust", "mud", "wild"][lv % 4]
		else:
			fs = ["flood", "dust", "drought", "wild"][lv % 4]

		var name_str: String = "%s %s" % [LEVEL_NAMES_PREFIX[(lv * 3 + biome_idx) % LEVEL_NAMES_PREFIX.size()], LEVEL_NAMES_SUFFIX[(lv * 5 + biome_idx * 2) % LEVEL_NAMES_SUFFIX.size()]]
		if lv == 1: name_str = "First Clash"
		elif lv == 20: name_str = "Meadow Overlord"
		elif lv == 40: name_str = "Monsoon Titan"
		elif lv == 60: name_str = "Savanna Emperor"
		elif lv == 80: name_str = "Obsidian Colossus"
		elif lv == 100: name_str = "Celestial Apex"
		elif is_chapter_boss: name_str = "%s Boss" % str(biome_def["name"]).split(" ")[0].capitalize()

		LEVELS.append({
			"id": lv,
			"name": name_str,
			"biome": biome_def["id"],
			"biome_idx": biome_idx,
			"mode": mode_k,
			"ai_diff": ai_k,
			"enemy_hp": enemy_hp,
			"enemy_tier": enemy_tier,
			"enemy_stat_mult": stat_mult,
			"enemy_gold_bonus": gold_bonus,
			"coins": coins_r,
			"forced_sit": fs,
			"gift_animal": gift_k,
			"gift_tier": gift_t,
			"reward_crate": reward_crate,
			"is_mini_boss": is_mini_boss,
			"is_boss": is_chapter_boss,
			"desc": "%s • %s" % [str(GameData.MODES[mode_k]["label"]), str(ARMOR_TIERS[enemy_tier]["name"])],
		})

var unlocked_level: int = 1
var coins: int = 0
var stars: Dictionary = {} # "1" -> 1..3
var animal_tiers: Dictionary = {} # "lion" -> 0..6
var crates: Dictionary = {"normal": 1, "epic": 0, "legendary": 0} # Welcome starter box!
var owned_items: Dictionary = {} # item_id -> rank (1..5)
var equipped: Dictionary = {"armor": "", "weapon": "", "charm": ""}
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	_build_levels()
	for k in GameData.ANIMAL_KEYS:
		animal_tiers[k] = 0

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		unlocked_level = clampi(int(parsed.get("unlocked_level", 1)), 1, MAX_LEVEL)
		coins = maxi(0, int(parsed.get("coins", 0)))
		if parsed.get("stars") is Dictionary:
			stars = parsed["stars"].duplicate()
		if parsed.get("animal_tiers") is Dictionary:
			var saved_t: Dictionary = parsed["animal_tiers"]
			for k in GameData.ANIMAL_KEYS:
				animal_tiers[k] = clampi(int(saved_t.get(k, 0)), 0, ARMOR_TIERS.size() - 1)
		if parsed.get("crates") is Dictionary:
			var sc: Dictionary = parsed["crates"]
			for ck in CRATE_KEYS:
				crates[ck] = maxi(0, int(sc.get(ck, 0)))
		if parsed.get("owned_items") is Dictionary:
			owned_items = parsed["owned_items"].duplicate()
		if parsed.get("equipped") is Dictionary:
			var se: Dictionary = parsed["equipped"]
			for slot_k in ["armor", "weapon", "charm"]:
				var iid: String = str(se.get(slot_k, ""))
				if not iid.is_empty() and owned_items.has(iid):
					equipped[slot_k] = iid

func save_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"unlocked_level": unlocked_level,
		"coins": coins,
		"stars": stars,
		"animal_tiers": animal_tiers,
		"crates": crates,
		"owned_items": owned_items,
		"equipped": equipped,
	}))
	file.close()

func get_level_def(level_id: int) -> Dictionary:
	_build_levels()
	var idx: int = clampi(level_id - 1, 0, LEVELS.size() - 1)
	return LEVELS[idx]

func get_biome_for_level(level_id: int) -> Dictionary:
	return BIOMES[clampi((level_id - 1) / 20, 0, BIOMES.size() - 1)]

func get_stars(level_id: int) -> int:
	return clampi(int(stars.get(str(level_id), 0)), 0, 3)

func total_stars() -> int:
	var total: int = 0
	for k in stars.keys():
		total += clampi(int(stars[k]), 0, 3)
	return total

func total_crates() -> int:
	return int(crates.get("normal", 0)) + int(crates.get("epic", 0)) + int(crates.get("legendary", 0))

func get_tier(animal_k: String) -> int:
	return clampi(int(animal_tiers.get(animal_k, 0)), 0, ARMOR_TIERS.size() - 1)

func get_tier_info(tier: int) -> Dictionary:
	return ARMOR_TIERS[clampi(tier, 0, ARMOR_TIERS.size() - 1)]

func get_upgrade_cost(animal_k: String) -> int:
	var t: int = get_tier(animal_k)
	if t >= ARMOR_TIERS.size() - 1:
		return -1
	return int(ARMOR_TIERS[t + 1]["cost"])

func get_animal_stats(animal_k: String) -> Dictionary:
	var t: int = get_tier(animal_k)
	var ti: Dictionary = get_tier_info(t)
	var base: Dictionary = GameData.ANIMALS[animal_k]
	var eq: Dictionary = get_equipped_bonuses()
	return {
		"tier": t,
		"name": ti["name"],
		"armor": int(ti["armor"]) + int(eq["armor"]),
		"hp_mult": float(ti["hp_mult"]) * (1.0 + float(eq["hp_pct"])),
		"pwr_mult": float(ti["pwr_mult"]) * (1.0 + float(eq["pwr_pct"])),
		"color": ti["color"],
		"max_hp": int(round(float(base["hp"]) * float(ti["hp_mult"]) * (1.0 + float(eq["hp_pct"])))),
		"power": round(float(base["p"]) * float(ti["pwr_mult"]) * (1.0 + float(eq["pwr_pct"])) * 10.0) / 10.0,
	}

func upgrade_animal(animal_k: String) -> bool:
	var cost: int = get_upgrade_cost(animal_k)
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	animal_tiers[animal_k] = get_tier(animal_k) + 1
	save_data()
	return true

func can_afford_any() -> bool:
	for k in GameData.ANIMAL_KEYS:
		var cost: int = get_upgrade_cost(k)
		if cost >= 0 and coins >= cost:
			return true
	return false

# --- Items & Equip System ---
func get_item_def(item_id: String) -> Dictionary:
	for d in ITEM_DEFS:
		if str(d["id"]) == item_id:
			return d
	return {}

func get_item_rank(item_id: String) -> int:
	return clampi(int(owned_items.get(item_id, 0)), 0, 5)

func equip_item(item_id: String) -> bool:
	var def: Dictionary = get_item_def(item_id)
	if def.is_empty() or not owned_items.has(item_id):
		return false
	var slot_k: String = str(def["slot"])
	equipped[slot_k] = "" if str(equipped.get(slot_k, "")) == item_id else item_id
	save_data()
	return true

func get_equipped_bonuses() -> Dictionary:
	var out: Dictionary = {"armor": 0, "hp_pct": 0.0, "pwr_pct": 0.0, "spd_pct": 0.0, "mass_pct": 0.0, "coin_pct": 0.0}
	for slot_k in ["armor", "weapon", "charm"]:
		var iid: String = str(equipped.get(slot_k, ""))
		if iid.is_empty():
			continue
		var def: Dictionary = get_item_def(iid)
		var rank: int = get_item_rank(iid)
		if def.is_empty() or rank <= 0:
			continue
		var r_mult: float = 1.0 + float(rank - 1) * 0.14
		out["armor"] = int(out["armor"]) + int(def["armor"]) + (1 if rank >= 4 and int(def["armor"]) > 0 else 0)
		out["hp_pct"] = float(out["hp_pct"]) + float(def["hp_pct"]) * r_mult
		out["pwr_pct"] = float(out["pwr_pct"]) + float(def["pwr_pct"]) * r_mult
		out["spd_pct"] = float(out["spd_pct"]) + float(def["spd_pct"]) * r_mult
		out["mass_pct"] = float(out["mass_pct"]) + float(def["mass_pct"]) * r_mult
		out["coin_pct"] = float(out["coin_pct"]) + float(def["coin_pct"]) * r_mult
	return out

# --- Credit Box Crate System ---
func buy_crate(crate_type: String) -> bool:
	if not CRATE_DEFS.has(crate_type):
		return false
	var cost: int = int(CRATE_DEFS[crate_type]["cost"])
	if coins < cost:
		return false
	coins -= cost
	crates[crate_type] = int(crates.get(crate_type, 0)) + 1
	save_data()
	return true

func open_crate(crate_type: String, save_to_disk: bool = true) -> Array[Dictionary]:
	var rewards: Array[Dictionary] = []
	if not CRATE_DEFS.has(crate_type):
		return rewards
	var cnt: int = int(crates.get(crate_type, 0))
	if cnt <= 0:
		return rewards
	crates[crate_type] = cnt - 1

	match crate_type:
		"normal":
			var r_item: String = "normal"
			var roll: float = _rng.randf()
			if roll < 0.03: r_item = "legendary"
			elif roll < 0.21: r_item = "epic"
			rewards.append(_roll_item_reward(r_item))
			if _rng.randf() < 0.22:
				var up_r: Dictionary = _roll_armor_upgrade(3)
				if not up_r.is_empty():
					rewards.append(up_r)
				else:
					rewards.append(_grant_coin_reward(_rng.randi_range(40, 75), "normal"))
			else:
				rewards.append(_grant_coin_reward(_rng.randi_range(35, 75), "normal"))
		"epic":
			var r_main: String = "legendary" if _rng.randf() < 0.22 else "epic"
			rewards.append(_roll_item_reward(r_main))
			var up_e: Dictionary = _roll_armor_upgrade(4)
			if not up_e.is_empty():
				rewards.append(up_e)
			else:
				rewards.append(_roll_item_reward("normal"))
			rewards.append(_grant_coin_reward(_rng.randi_range(90, 175), "epic"))
		"legendary":
			rewards.append(_roll_item_reward("legendary"))
			rewards.append(_roll_item_reward("epic" if _rng.randf() < 0.72 else "legendary"))
			var up_l: Dictionary = _roll_armor_upgrade(6)
			if not up_l.is_empty():
				rewards.append(up_l)
			else:
				rewards.append(_roll_item_reward("epic"))
			rewards.append(_grant_coin_reward(_rng.randi_range(190, 340), "legendary"))

	if save_to_disk:
		save_data()
	return rewards

func _roll_item_reward(rarity: String) -> Dictionary:
	var pool: Array[Dictionary] = []
	for d in ITEM_DEFS:
		if str(d["rarity"]) == rarity:
			pool.append(d)
	var pick: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	var iid: String = str(pick["id"])
	var prev_rank: int = get_item_rank(iid)
	if prev_rank == 0:
		owned_items[iid] = 1
		# Auto-equip into empty slot!
		var sl: String = str(pick["slot"])
		if str(equipped.get(sl, "")).is_empty():
			equipped[sl] = iid
		return {
			"kind": "item", "id": iid, "name": pick["name"], "slot": sl,
			"rarity": rarity, "desc": pick["desc"], "badge": "NEW!", "rank": 1,
		}
	elif prev_rank < 5:
		owned_items[iid] = prev_rank + 1
		return {
			"kind": "item", "id": iid, "name": pick["name"], "slot": pick["slot"],
			"rarity": rarity, "desc": pick["desc"], "badge": "RANK %d" % (prev_rank + 1), "rank": prev_rank + 1,
		}
	else:
		var dupe_coins: int = 240 if rarity == "legendary" else (110 if rarity == "epic" else 45)
		coins += dupe_coins
		return {
			"kind": "coins", "amount": dupe_coins, "name": "%d Coins" % dupe_coins,
			"rarity": rarity, "desc": "Maxed %s dupe" % pick["name"], "badge": "BONUS",
		}

func _roll_armor_upgrade(max_cap_tier: int) -> Dictionary:
	var elig: Array[String] = []
	for k in GameData.ANIMAL_KEYS:
		if get_tier(k) < mini(max_cap_tier, ARMOR_TIERS.size() - 1):
			elig.append(k)
	if elig.is_empty():
		return {}
	var ak: String = elig[_rng.randi_range(0, elig.size() - 1)]
	var nt: int = get_tier(ak) + 1
	animal_tiers[ak] = nt
	var ti: Dictionary = get_tier_info(nt)
	return {
		"kind": "armor", "animal_k": ak, "tier": nt,
		"name": "%s Lv %d" % [GameData.ANIMALS[ak]["name"], nt + 1],
		"rarity": str(ti["rarity"]),
		"desc": str(ti["name"]),
		"badge": "ARMOR UP",
	}

func _grant_coin_reward(amt: int, rarity: String) -> Dictionary:
	coins += amt
	return {
		"kind": "coins", "amount": amt, "name": "+%d Coins" % amt,
		"rarity": rarity, "desc": "Spend on Boxes & Armor", "badge": "COINS",
	}

func record_level_result(level_id: int, won: bool, hp_left: int) -> Dictionary:
	var def: Dictionary = get_level_def(level_id)
	var earned_stars: int = 0
	var earned_coins: int = 0
	var newly_unlocked: int = 0
	var gift_msg: String = ""
	var earned_crate: String = ""
	var coin_mult: float = 1.0 + float(get_equipped_bonuses()["coin_pct"])

	if won:
		earned_stars = 3 if hp_left >= 16 else (2 if hp_left >= 10 else 1)
		var prev_stars: int = get_stars(level_id)
		var is_first_clear: bool = (prev_stars == 0)
		if earned_stars > prev_stars:
			stars[str(level_id)] = earned_stars
		var base_coins: int = int(def["coins"])
		var star_bonus: int = maxi(0, earned_stars - prev_stars) * 30
		earned_coins = int(round(float((base_coins if is_first_clear else int(round(base_coins * 0.35))) + star_bonus) * coin_mult))
		coins += earned_coins

		if level_id == unlocked_level and unlocked_level < MAX_LEVEL:
			unlocked_level += 1
			newly_unlocked = unlocked_level

		# Award Credit Box!
		var rc: String = str(def.get("reward_crate", ""))
		if not rc.is_empty():
			if is_first_clear:
				var qty: int = 3 if level_id == 100 else 1
				crates[rc] = int(crates.get(rc, 0)) + qty
				earned_crate = "%dx %s" % [qty, str(CRATE_DEFS[rc]["name"])]
			elif bool(def.get("is_boss", false)):
				crates["normal"] = int(crates.get("normal", 0)) + 1
				earned_crate = "1x %s" % str(CRATE_DEFS["normal"]["name"])
		elif is_first_clear and level_id % 3 == 0:
			crates["normal"] = int(crates.get("normal", 0)) + 1
			earned_crate = "1x NORMAL BOX"

		var gk: String = str(def.get("gift_animal", ""))
		var gt: int = int(def.get("gift_tier", 0))
		if not gk.is_empty() and gt > get_tier(gk):
			animal_tiers[gk] = gt
			var t_name: String = str(get_tier_info(gt)["name"])
			gift_msg = "FREE %s -> %s!" % [GameData.ANIMALS[gk]["name"], t_name]
	else:
		earned_coins = int(round(25.0 * coin_mult))
		coins += earned_coins

	save_data()
	return {
		"won": won,
		"stars": earned_stars,
		"coins": earned_coins,
		"unlocked": newly_unlocked,
		"gift": gift_msg,
		"crate": earned_crate,
	}

static func armor_damage_mult(armor_val: int) -> float:
	if armor_val <= 0:
		return 1.0
	return 1.0 / (1.0 + float(armor_val) * 0.16)
