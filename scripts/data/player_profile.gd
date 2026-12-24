class_name PlayerProfile
extends RefCounted

# Persistent Battle Royale player progression:
# - Account XP & Levels (with coin/box milestone rewards)
# - Competitive Rating (RP) & Rank Tiers (Bronze -> Apex Legend)
# - Lifetime stats & recent match history
# - Date-seeded Daily Missions (3 quests/day, claimable rewards)
# - 12 Lifetime Achievements (progress, unlock, claimable rewards)
# - Unlocked/equipped Skins, Trails & Titles
# Saved atomically with .tmp/.bak backup via GameData helpers.

const SAVE_PATH: String = "user://wild_clash_profile_v1.json"

const RANK_TIERS: Array[Dictionary] = [
	{"name": "BRONZE",   "min_rp": 0,    "col": Color("#cd8b55")},
	{"name": "SILVER",   "min_rp": 1000, "col": Color("#cfd8dc")},
	{"name": "GOLD",     "min_rp": 1250, "col": Color("#ffd54f")},
	{"name": "PLATINUM", "min_rp": 1550, "col": Color("#5ee7ff")},
	{"name": "DIAMOND",  "min_rp": 1900, "col": Color("#a894ff")},
	{"name": "APEX",     "min_rp": 2300, "col": Color("#ff70e0")},
]

const MISSION_POOL: Array[Dictionary] = [
	{"id": "ko_3",      "stat": "kills",         "target": 3,   "label": "Score 3 KOs in Battle Royale",      "coins": 120, "xp": 140, "crate": "normal"},
	{"id": "dmg_300",   "stat": "damage_dealt",  "target": 300, "label": "Deal 300 damage in Battle Royale",  "coins": 100, "xp": 120, "crate": ""},
	{"id": "matches_2", "stat": "matches",       "target": 2,   "label": "Play 2 Battle Royale matches",      "coins": 110, "xp": 130, "crate": ""},
	{"id": "top10_1",   "stat": "top10",         "target": 1,   "label": "Finish Top 10 in any mode",         "coins": 140, "xp": 160, "crate": "normal"},
	{"id": "crates_2",  "stat": "crates_broken", "target": 2,   "label": "Break 2 Supply Crates",             "coins": 90,  "xp": 110, "crate": ""},
	{"id": "evo_1",     "stat": "evolutions",    "target": 1,   "label": "Evolve an animal to Stage 2+",      "coins": 100, "xp": 120, "crate": ""},
	{"id": "team_1",    "stat": "team_matches",  "target": 1,   "label": "Play 1 Duo or Squad match",         "coins": 130, "xp": 150, "crate": "normal"},
	{"id": "hidden_1",  "stat": "hidden_found",  "target": 1,   "label": "Discover 1 Hidden Location",        "coins": 150, "xp": 160, "crate": ""},
	{"id": "surv_120",  "stat": "survival_sec",  "target": 120, "label": "Survive 120 seconds total",         "coins": 95,  "xp": 115, "crate": ""},
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_drop",  "title": "First Drop",      "desc": "Finish 1 Battle Royale match",        "stat": "matches",       "target": 1,    "coins": 100, "xp": 100, "crate": "normal"},
	{"id": "first_blood", "title": "First Blood",     "desc": "Score your first BR KO",              "stat": "kills",         "target": 1,    "coins": 100, "xp": 100, "crate": ""},
	{"id": "predator_10", "title": "Alpha Hunter",    "desc": "Score 10 lifetime BR KOs",            "stat": "kills",         "target": 10,   "coins": 220, "xp": 240, "crate": "epic"},
	{"id": "predator_50", "title": "Apex Predator",   "desc": "Score 50 lifetime BR KOs",            "stat": "kills",         "target": 50,   "coins": 550, "xp": 500, "crate": "legendary"},
	{"id": "survivor_3",  "title": "Storm Runner",    "desc": "Finish Top 5 three times",            "stat": "top5",          "target": 3,    "coins": 200, "xp": 220, "crate": "epic"},
	{"id": "first_win",   "title": "Victory Royale",  "desc": "Win your first BR match",             "stat": "wins",          "target": 1,    "coins": 300, "xp": 300, "crate": "epic"},
	{"id": "wins_5",      "title": "Grand Champion",  "desc": "Win 5 Battle Royale matches",         "stat": "wins",          "target": 5,    "coins": 750, "xp": 650, "crate": "legendary"},
	{"id": "pack_win",    "title": "Pack Captain",    "desc": "Win a Duo or Squad match",            "stat": "team_wins",     "target": 1,    "coins": 280, "xp": 260, "crate": "epic"},
	{"id": "crate_5",     "title": "Supply Raider",   "desc": "Break 5 supply crates",               "stat": "crates_broken", "target": 5,    "coins": 160, "xp": 160, "crate": "normal"},
	{"id": "explorer_3",  "title": "Secret Seeker",   "desc": "Discover 3 hidden locations",         "stat": "hidden_found",  "target": 3,    "coins": 220, "xp": 200, "crate": "epic"},
	{"id": "evo_5",       "title": "Apex Evolution",  "desc": "Trigger 5 in-match evolutions",       "stat": "evolutions",    "target": 5,    "coins": 180, "xp": 180, "crate": "normal"},
	{"id": "biomes_5",    "title": "World Explorer",  "desc": "Play across all 5 unique biomes",     "stat": "biomes_played", "target": 5,    "coins": 350, "xp": 320, "crate": "legendary"},
]

const SEEDED_RIVALS: Array[Array] = [
	["ApexFang", 2380, 14, 118],
	["StormWing", 2140, 11, 96],
	["GoldMane", 1980, 9, 84],
	["IronHorn", 1810, 7, 72],
	["RiverJaw", 1670, 6, 61],
	["NovaWing", 1560, 5, 55],
	["KodaSlam", 1450, 4, 47],
	["VeloDeer", 1360, 3, 39],
	["EmberCat", 1290, 3, 34],
	["JadeFang", 1210, 2, 27],
	["RiftRhino", 1140, 2, 22],
	["MossRunner", 1070, 1, 16],
	["ZenRam", 1015, 1, 11],
	["OakBite", 960, 0, 7],
]

var xp: int = 0
var level: int = 1
var rating: int = 1000
var stats: Dictionary = {}
var biomes_seen: Array[String] = []
var history: Array[Dictionary] = [] # newest first, max 10
var daily_date: String = ""
var daily_missions: Array[Dictionary] = [] # [{id, label, stat, target, progress, claimed, coins, xp, crate}]
var claimed_achievements: Dictionary = {}

var unlocked_skins: Array[String] = ["classic"]
var equipped_skins: Dictionary = {} # animal_id -> skin_id
var unlocked_trails: Array[String] = ["biome"]
var equipped_trail: String = "biome"
var equipped_title: String = "wildling"

func _init() -> void:
	_reset_defaults()

func _reset_defaults() -> void:
	xp = 0
	level = 1
	rating = 1000
	stats = {
		"matches": 0, "wins": 0, "top5": 0, "top10": 0, "kills": 0,
		"best_kills": 0, "damage_dealt": 0, "crates_broken": 0,
		"hidden_found": 0, "evolutions": 0, "survival_sec": 0,
		"solo_wins": 0, "duo_wins": 0, "squad_wins": 0,
		"team_matches": 0, "team_wins": 0, "biomes_played": 0,
	}
	biomes_seen = []
	history = []
	claimed_achievements = {}
	unlocked_skins = ["classic"]
	equipped_skins = {}
	unlocked_trails = ["biome"]
	equipped_trail = "biome"
	equipped_title = "wildling"
	ensure_daily_missions()

static func xp_for_next_level(lv: int) -> int:
	return 180 + (lv - 1) * 90

func get_level_progress() -> Dictionary:
	var req: int = xp_for_next_level(level)
	return {"level": level, "xp": xp, "req": req, "ratio": clampf(float(xp) / maxf(1.0, float(req)), 0.0, 1.0)}

func get_rank_info() -> Dictionary:
	var best: Dictionary = RANK_TIERS[0]
	for t in RANK_TIERS:
		if rating >= int(t["min_rp"]):
			best = t
	return {"name": str(best["name"]), "rp": rating, "color": best["col"]}

func get_skin_for(animal_id: String) -> String:
	var sid: String = str(equipped_skins.get(animal_id, "classic"))
	return sid if unlocked_skins.has(sid) else "classic"

func equip_skin(animal_id: String, skin_id: String, apply_all: bool = false) -> bool:
	if not SkinRegistry.has_skin(skin_id) or not unlocked_skins.has(skin_id):
		return false
	if apply_all:
		for ak in AnimalRegistry.ORDER:
			equipped_skins[ak] = skin_id
	else:
		equipped_skins[animal_id] = skin_id
	save_data()
	return true

func buy_skin(skin_id: String, campaign: CampaignData) -> Dictionary:
	if not SkinRegistry.has_skin(skin_id):
		return {"ok": false, "reason": "Unknown skin"}
	if unlocked_skins.has(skin_id):
		return {"ok": true, "reason": "Already owned"}
	var sd: Dictionary = SkinRegistry.get_skin(skin_id)
	var cost: int = int(sd["cost"])
	var req_lv: int = int(sd["req_level"])
	var req_w: int = int(sd["req_wins"])
	if level < req_lv:
		return {"ok": false, "reason": "Requires Level %d" % req_lv}
	if int(stats.get("wins", 0)) < req_w:
		return {"ok": false, "reason": "Requires %d BR Win(s)" % req_w}
	if campaign == null or campaign.coins < cost:
		return {"ok": false, "reason": "Need %d Coins" % cost}
	campaign.coins -= cost
	campaign.save_data()
	unlocked_skins.append(skin_id)
	save_data()
	return {"ok": true, "reason": "Unlocked " + str(sd["name"])}

func buy_or_equip_trail(trail_id: String, campaign: CampaignData) -> Dictionary:
	if not SkinRegistry.TRAILS.has(trail_id):
		return {"ok": false, "reason": "Unknown trail"}
	if unlocked_trails.has(trail_id):
		equipped_trail = trail_id
		save_data()
		return {"ok": true, "reason": "Equipped"}
	var td: Dictionary = SkinRegistry.get_trail(trail_id)
	var cost: int = int(td["cost"])
	if campaign == null or campaign.coins < cost:
		return {"ok": false, "reason": "Need %d Coins" % cost}
	campaign.coins -= cost
	campaign.save_data()
	unlocked_trails.append(trail_id)
	equipped_trail = trail_id
	save_data()
	return {"ok": true, "reason": "Unlocked " + str(td["name"])}

func is_title_unlocked(title_id: String) -> bool:
	match title_id:
		"wildling": return true
		"hunter": return int(stats.get("kills", 0)) >= 10
		"storm_runner": return int(stats.get("top5", 0)) >= 3
		"squad_lead": return int(stats.get("team_wins", 0)) >= 1
		"apex_pred": return level >= 8
		"champion": return int(stats.get("wins", 0)) >= 5
		_: return false

func equip_title(title_id: String) -> bool:
	if not is_title_unlocked(title_id):
		return false
	equipped_title = title_id
	save_data()
	return true

func _today_key() -> String:
	var d: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]

func ensure_daily_missions() -> void:
	var today: String = _today_key()
	if daily_date == today and daily_missions.size() == 3:
		return
	daily_date = today
	daily_missions.clear()
	var seed_val: int = today.hash()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[Dictionary] = MISSION_POOL.duplicate()
	for _i in 3:
		if pool.is_empty():
			break
		var pick: int = rng.randi() % pool.size()
		var m: Dictionary = pool[pick]
		pool.remove_at(pick)
		daily_missions.append({
			"id": str(m["id"]),
			"label": str(m["label"]),
			"stat": str(m["stat"]),
			"target": int(m["target"]),
			"progress": 0,
			"claimed": false,
			"coins": int(m["coins"]),
			"xp": int(m["xp"]),
			"crate": str(m["crate"]),
		})

func add_xp(amount: int, campaign: CampaignData = null) -> int:
	var gained_levels: int = 0
	xp += maxi(0, amount)
	while xp >= xp_for_next_level(level):
		xp -= xp_for_next_level(level)
		level += 1
		gained_levels += 1
		if campaign != null:
			campaign.coins += 100 + level * 15
			if level % 3 == 0:
				campaign.crates["epic"] = int(campaign.crates.get("epic", 0)) + 1
			elif level % 2 == 0:
				campaign.crates["normal"] = int(campaign.crates.get("normal", 0)) + 1
	return gained_levels

func record_br_match(res: Dictionary, campaign: CampaignData = null) -> Dictionary:
	ensure_daily_missions()
	var placement: int = maxi(1, int(res.get("placement", 50)))
	var total_p: int = maxi(2, int(res.get("total_players", 50)))
	var kills: int = maxi(0, int(res.get("kills", 0)))
	var dmg: int = maxi(0, int(res.get("damage_dealt", 0)))
	var crates: int = maxi(0, int(res.get("crates_broken", 0)))
	var hidden: int = maxi(0, int(res.get("hidden_found", 0)))
	var evos: int = maxi(0, int(res.get("evolutions", 0)))
	var surv: int = maxi(0, int(round(float(res.get("duration", 0.0)))))
	var q_size: int = int(res.get("queue_size", BRTypes.QUEUE_SOLO))
	var map_id: String = str(res.get("map_id", "forest"))
	var animal: String = str(res.get("animal", "lion"))
	var won: bool = (placement == 1)

	# Lifetime stats deltas
	var deltas: Dictionary = {
		"matches": 1,
		"wins": 1 if won else 0,
		"top5": 1 if placement <= 5 else 0,
		"top10": 1 if placement <= 10 else 0,
		"kills": kills,
		"damage_dealt": dmg,
		"crates_broken": crates,
		"hidden_found": hidden,
		"evolutions": evos,
		"survival_sec": surv,
		"solo_wins": 1 if (won and q_size == 1) else 0,
		"duo_wins": 1 if (won and q_size == 2) else 0,
		"squad_wins": 1 if (won and q_size == 4) else 0,
		"team_matches": 1 if q_size > 1 else 0,
		"team_wins": 1 if (won and q_size > 1) else 0,
	}
	for k in deltas.keys():
		stats[k] = int(stats.get(k, 0)) + int(deltas[k])
	stats["best_kills"] = maxi(int(stats.get("best_kills", 0)), kills)
	if not biomes_seen.has(map_id):
		biomes_seen.append(map_id)
	stats["biomes_played"] = biomes_seen.size()

	# Daily mission progress updates
	var newly_ready_missions: int = 0
	for m in daily_missions:
		if bool(m["claimed"]):
			continue
		var sk: String = str(m["stat"])
		var prev_p: int = int(m["progress"])
		var tgt: int = int(m["target"])
		var next_p: int = mini(tgt, prev_p + int(deltas.get(sk, 0)))
		m["progress"] = next_p
		if prev_p < tgt and next_p >= tgt:
			newly_ready_missions += 1

	# Match XP, Coins & Competitive Rating (RP)
	var place_frac: float = clampf(1.0 - float(placement - 1) / float(maxi(1, total_p - 1)), 0.0, 1.0)
	var gain_xp: int = 35 + int(round(place_frac * 120.0)) + kills * 28 + evos * 18 + (85 if won else 0)
	var gain_coins: int = 25 + int(round(place_frac * 95.0)) + kills * 22 + crates * 10 + (120 if won else 0)
	var rp_delta: int = int(round((place_frac - 0.35) * 44.0)) + kills * 7 + (22 if won else 0)
	if rating + rp_delta < 800:
		rp_delta = 800 - rating
	rating += rp_delta

	var bonus_box: String = ""
	if campaign != null:
		campaign.coins += gain_coins
		if won:
			campaign.crates["epic"] = int(campaign.crates.get("epic", 0)) + 1
			bonus_box = "EPIC BOX"
		elif placement <= 5:
			campaign.crates["normal"] = int(campaign.crates.get("normal", 0)) + 1
			bonus_box = "NORMAL BOX"
	var lv_ups: int = add_xp(gain_xp, campaign)
	if campaign != null:
		campaign.save_data()

	# Save match history (newest first, max 10)
	history.insert(0, {
		"date": _today_key(),
		"queue": BRTypes.queue_label(q_size),
		"map": map_id,
		"animal": animal,
		"placement": placement,
		"kills": kills,
		"xp": gain_xp,
		"coins": gain_coins,
		"rp": rp_delta,
	})
	while history.size() > 10:
		history.pop_back()

	save_data()
	return {
		"xp_gained": gain_xp,
		"coins_gained": gain_coins,
		"rp_delta": rp_delta,
		"new_rp": rating,
		"rank": str(get_rank_info()["name"]),
		"level_ups": lv_ups,
		"new_level": level,
		"box": bonus_box,
		"missions_ready": newly_ready_missions,
		"claimable_total": count_claimable(),
	}

func count_claimable() -> int:
	ensure_daily_missions()
	var c: int = 0
	for m in daily_missions:
		if not bool(m["claimed"]) and int(m["progress"]) >= int(m["target"]):
			c += 1
	for a in ACHIEVEMENTS:
		var aid: String = str(a["id"])
		if not claimed_achievements.has(aid) and int(stats.get(str(a["stat"]), 0)) >= int(a["target"]):
			c += 1
	return c

func claim_mission(mission_id: String, campaign: CampaignData) -> Dictionary:
	ensure_daily_missions()
	for m in daily_missions:
		if str(m["id"]) != mission_id:
			continue
		if bool(m["claimed"]) or int(m["progress"]) < int(m["target"]):
			return {"ok": false}
		m["claimed"] = true
		return _grant_reward(int(m["coins"]), int(m["xp"]), str(m["crate"]), campaign)
	return {"ok": false}

func claim_achievement(ach_id: String, campaign: CampaignData) -> Dictionary:
	if claimed_achievements.has(ach_id):
		return {"ok": false}
	for a in ACHIEVEMENTS:
		if str(a["id"]) != ach_id:
			continue
		if int(stats.get(str(a["stat"]), 0)) < int(a["target"]):
			return {"ok": false}
		claimed_achievements[ach_id] = true
		return _grant_reward(int(a["coins"]), int(a["xp"]), str(a["crate"]), campaign)
	return {"ok": false}

func _grant_reward(coins_add: int, xp_add: int, crate_k: String, campaign: CampaignData) -> Dictionary:
	if campaign != null:
		campaign.coins += coins_add
		if not crate_k.is_empty():
			campaign.crates[crate_k] = int(campaign.crates.get(crate_k, 0)) + 1
	var lv_ups: int = add_xp(xp_add, campaign)
	if campaign != null:
		campaign.save_data()
	save_data()
	return {"ok": true, "coins": coins_add, "xp": xp_add, "crate": crate_k, "level_ups": lv_ups}

func build_local_leaderboard(metric: String, player_name: String, player_animal: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append({
		"name": player_name,
		"animal": player_animal,
		"title": str(SkinRegistry.get_title(equipped_title)["label"]),
		"rating": rating,
		"wins": int(stats.get("wins", 0)),
		"kills": int(stats.get("kills", 0)),
		"is_self": true,
	})
	var animals: Array[String] = AnimalRegistry.ORDER
	for i in SEEDED_RIVALS.size():
		var sr: Array = SEEDED_RIVALS[i]
		rows.append({
			"name": str(sr[0]),
			"animal": animals[i % animals.size()],
			"title": "WILD RIVAL",
			"rating": int(sr[1]),
			"wins": int(sr[2]),
			"kills": int(sr[3]),
			"is_self": false,
		})
	var key: String = metric if metric in ["rating", "wins", "kills"] else "rating"
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a[key]) > int(b[key])
	)
	return rows

func to_dict() -> Dictionary:
	return {
		"xp": xp,
		"level": level,
		"rating": rating,
		"stats": stats,
		"biomes_seen": biomes_seen,
		"history": history,
		"daily_date": daily_date,
		"daily_missions": daily_missions,
		"claimed_achievements": claimed_achievements,
		"unlocked_skins": unlocked_skins,
		"equipped_skins": equipped_skins,
		"unlocked_trails": unlocked_trails,
		"equipped_trail": equipped_trail,
		"equipped_title": equipped_title,
	}

func load_data() -> void:
	_reset_defaults()
	var data: Dictionary = GameData.load_json_with_backup(SAVE_PATH)
	if data.is_empty():
		return
	xp = maxi(0, int(data.get("xp", 0)))
	level = maxi(1, int(data.get("level", 1)))
	rating = maxi(800, int(data.get("rating", 1000)))
	var st = data.get("stats", {})
	if st is Dictionary:
		for k in st.keys():
			stats[str(k)] = int(st[k])
	var bs = data.get("biomes_seen", [])
	if bs is Array:
		biomes_seen.clear()
		for b in bs:
			biomes_seen.append(str(b))
	var hs = data.get("history", [])
	if hs is Array:
		history.clear()
		for h in hs:
			if h is Dictionary:
				history.append(h)
	daily_date = str(data.get("daily_date", ""))
	var dm = data.get("daily_missions", [])
	if dm is Array:
		daily_missions.clear()
		for m in dm:
			if m is Dictionary:
				daily_missions.append(m)
	var ca = data.get("claimed_achievements", {})
	if ca is Dictionary:
		claimed_achievements = ca.duplicate()
	var us = data.get("unlocked_skins", ["classic"])
	if us is Array:
		unlocked_skins.clear()
		for s in us:
			var ss: String = str(s)
			if SkinRegistry.has_skin(ss) and not unlocked_skins.has(ss):
				unlocked_skins.append(ss)
	if not unlocked_skins.has("classic"):
		unlocked_skins.insert(0, "classic")
	var es = data.get("equipped_skins", {})
	if es is Dictionary:
		equipped_skins = es.duplicate()
	var ut = data.get("unlocked_trails", ["biome"])
	if ut is Array:
		unlocked_trails.clear()
		for tr in ut:
			var ts: String = str(tr)
			if SkinRegistry.TRAILS.has(ts) and not unlocked_trails.has(ts):
				unlocked_trails.append(ts)
	if not unlocked_trails.has("biome"):
		unlocked_trails.insert(0, "biome")
	equipped_trail = str(data.get("equipped_trail", "biome"))
	equipped_title = str(data.get("equipped_title", "wildling"))
	ensure_daily_missions()

func save_data() -> void:
	GameData.save_json_atomic(SAVE_PATH, to_dict())
