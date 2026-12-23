class_name GameData
extends RefCounted

const W: float = 440.0
const H: float = 700.0
const TOP_BAR_H: float = 36.0
const L: int = 5
const LW: float = 88.0 # W / L
const TOP: float = 78.0
const BOT: float = 622.0 # H - 78.0
const R: float = 24.0
const MAX_HP: int = 20

const SWAP_CD: float = 4.5
const TELEGRAPH_TIME: float = 2.2
const MUTATE_STRUGGLE_DUR: float = 2.8
const ABSORB_DUR: float = 6.5
const STAMPEDE_TIME: float = 90.0
const DISCOVERY_PATH: String = "user://wild_clash_discovery_v1.json"
const SETTINGS_PATH: String = "user://wild_clash_settings.cfg"

const MUT_META: Array[Dictionary] = [
	{"id": "amphibious", "name": "Amphibious"},
	{"id": "thickHide",  "name": "Thick Hide"},
	{"id": "camo",       "name": "Camo Coat"},
	{"id": "thorny",     "name": "Thorny"},
	{"id": "frenzied",   "name": "Frenzied"},
]

const AI_DIFFS: Dictionary = {
	"chill": {"label": "Chill", "cd_min": 1.9,  "cd_max": 2.7,  "chaos_min": 1.2,  "chaos_max": 1.7,  "swap_bias": 30.0, "smart_focus": 0.45},
	"smart": {"label": "Smart", "cd_min": 1.35, "cd_max": 1.95, "chaos_min": 0.8,  "chaos_max": 1.15, "swap_bias": 16.0, "smart_focus": 0.88},
	"apex":  {"label": "Apex",  "cd_min": 0.95, "cd_max": 1.4,  "chaos_min": 0.58, "chaos_max": 0.88, "swap_bias": 10.0, "smart_focus": 1.0},
}
const AI_DIFF_KEYS: Array[String] = ["chill", "smart", "apex"]

const MODES: Dictionary = {
	"standard": {
		"label": "Standard", "cd": 1.5, "gold_rate": 0.07, "wild_mut_rate": 0.025,
		"xp_mult": 1.0, "sit_min": 10.0, "sit_max": 13.0, "max_active": 1, "situations": true,
		"adapt_min_exp": 3.0, "adapt_chance": 0.035, "mut_team_cd": 20.0,
		"desc": "Slow Evo (4/9 XP) • Ultra-rare Muts (2.5% Wild, 3.5%/s Spark)",
	},
	"classic": {
		"label": "Classic", "cd": 1.5, "gold_rate": 0.07, "wild_mut_rate": 0.025,
		"xp_mult": 1.0, "sit_min": 99.0, "sit_max": 99.0, "max_active": 0, "situations": false,
		"adapt_min_exp": 99.0, "adapt_chance": 0.0, "mut_team_cd": 99.0,
		"desc": "Pure grassland duel • Slow Evo & ultra-rare 2.5% Wild Muts",
	},
	"chaos": {
		"label": "Chaos", "cd": 1.05, "gold_rate": 0.14, "wild_mut_rate": 0.06,
		"xp_mult": 1.35, "sit_min": 6.0, "sit_max": 8.0, "max_active": 2, "situations": true,
		"adapt_min_exp": 2.0, "adapt_chance": 0.09, "mut_team_cd": 10.0,
		"desc": "1.35x Evo XP • 6% Wild Muts • 9%/s Situation Sparks • Fast CD",
	},
}
const MODE_KEYS: Array[String] = ["standard", "classic", "chaos"]

const GRAVITY: float = 520.0
const SPRING_SCALE_K: float = 190.0
const SPRING_SCALE_DAMP: float = 15.0
const SPRING_X_K: float = 42.0
const SPRING_X_DAMP: float = 7.5
const SPRING_ROT_K: float = 55.0
const SPRING_ROT_DAMP: float = 8.0
const CAM_SPRING_K: float = 280.0
const CAM_SPRING_DAMP: float = 16.0
const DUST_WIND_ACCEL: float = 54.0
const FLOOD_SWIRL_ACCEL: float = 20.0

const ANIMALS: Dictionary = {
	"lion":     {"name": "Lion",     "p": 4.0, "hp": 12, "s": 46.0,  "c": Color("#f2a93b"), "role": "predator", "flying": false, "mass": 1.9, "restitution": 0.34},
	"tiger":    {"name": "Tiger",    "p": 3.0, "hp": 10, "s": 82.0,  "c": Color("#f57c22"), "role": "predator", "flying": false, "mass": 1.5, "restitution": 0.42},
	"croc":     {"name": "Croc",     "p": 4.0, "hp": 15, "s": 36.0,  "c": Color("#4f9d4a"), "role": "predator", "flying": false, "mass": 2.6, "restitution": 0.16},
	"sheep":    {"name": "Sheep",    "p": 1.0, "hp": 6,  "s": 54.0,  "c": Color("#f7f4eb"), "role": "prey",     "eat_time": 1.8, "flying": false, "mass": 0.85, "restitution": 0.52},
	"deer":     {"name": "Deer",     "p": 2.0, "hp": 7,  "s": 96.0,  "c": Color("#b87c4b"), "role": "prey",     "eat_time": 2.5, "flying": false, "mass": 1.0, "restitution": 0.48},
	"elephant": {"name": "Elephant", "p": 7.0, "hp": 22, "s": 30.0,  "c": Color("#9aa7b8"), "role": "heavy",    "flying": false, "mass": 4.5, "restitution": 0.14},
	"rhino":    {"name": "Rhino",    "p": 5.0, "hp": 16, "s": 48.0,  "c": Color("#8d8478"), "role": "heavy",    "flying": false, "mass": 3.2, "restitution": 0.28},
	"eagle":    {"name": "Eagle",    "p": 2.0, "hp": 7,  "s": 112.0, "c": Color("#7a4a2b"), "role": "air",      "flying": true,  "mass": 0.7, "restitution": 0.55},
}
const ANIMAL_KEYS: Array[String] = ["lion", "tiger", "croc", "sheep", "deer", "elephant", "rhino", "eagle"]

const EVO_REQ: Dictionary = {
	"lion":     [4.0, 9.0],
	"tiger":    [4.0, 9.0],
	"croc":     [4.0, 9.0],
	"sheep":    [4.0, 9.0],
	"deer":     [4.0, 9.0],
	"elephant": [4.0, 9.0],
	"rhino":    [4.0, 9.0],
	"eagle":    [4.0, 9.0],
}

const EVO_TITLES: Dictionary = {
	"lion":     ["LION", "ALPHA LION!", "APEX LION!"],
	"tiger":    ["TIGER", "ALPHA TIGER!", "APEX TIGER!"],
	"croc":     ["CROC", "ALPHA CROC!", "APEX CROC!"],
	"sheep":    ["SHEEP", "RAM!", "WAR RAM!"],
	"deer":     ["DEER", "GREAT STAG!", "ELDER STAG!"],
	"elephant": ["ELEPHANT", "MAMMOTH!", "ELDER MAMMOTH!"],
	"rhino":    ["RHINO", "IRONCLAD!", "JUGGERNAUT!"],
	"eagle":    ["EAGLE", "STORM EAGLE!", "TEMPEST EAGLE!"],
}

const SITUATIONS: Dictionary = {
	"flood":   {"id": "flood",   "name": "FLASH FLOOD",   "dur": 11.0, "hint": "Croc dominates • Forges Amphibious", "color": Color("#3bb4e8"), "bg": Color(0.118, 0.510, 0.765, 0.34), "mut": "amphibious"},
	"dust":    {"id": "dust",    "name": "DUST STORM",    "dur": 9.0,  "hint": "Wind drag • Forges Camo",           "color": Color("#e6b15c"), "bg": Color(0.729, 0.518, 0.227, 0.28), "mut": "camo"},
	"grass":   {"id": "grass",   "name": "TALL GRASS",    "dur": 11.0, "hint": "Ambush cover • Forges Camo",        "color": Color("#2e9e56"), "bg": Color(0.078, 0.353, 0.165, 0.36), "mut": "camo"},
	"grazing": {"id": "grazing", "name": "GRAZING PATCH", "dur": 12.0, "hint": "Heals prey & boosts Evo XP!",       "color": Color("#9ee856"), "bg": Color(0.608, 0.863, 0.255, 0.24), "mut": ""},
	"mud":     {"id": "mud",     "name": "MUDDY BOG",     "dur": 11.0, "hint": "Slows ground • Forges Amphibious",  "color": Color("#9c7248"), "bg": Color(0.329, 0.212, 0.110, 0.40), "mut": "amphibious"},
	"wild":    {"id": "wild",    "name": "WILD PREY",     "dur": 10.0, "hint": "Neutral prey bounty in valley!",    "color": Color("#ffce54"), "bg": Color(1.000, 0.808, 0.329, 0.16), "mut": ""},
	"drought": {"id": "drought", "name": "DROUGHT",       "dur": 10.0, "hint": "Heat drain • Forges Thick Hide",    "color": Color("#ff9642"), "bg": Color(0.922, 0.510, 0.176, 0.22), "mut": "thickHide"},
}
const SIT_KEYS: Array[String] = ["flood", "dust", "grass", "grazing", "mud", "wild", "drought"]

const MUT_LABEL: Dictionary = {
	"amphibious": "AMPHIBIOUS!",
	"thickHide":  "THICK HIDE!",
	"camo":       "CAMO COAT!",
}
const MUT_COLOR: Dictionary = {
	"amphibious": Color("#2ff5d4"),
	"thickHide":  Color("#ff9838"),
	"camo":       Color("#b6ff5e"),
}
const MUT_FLASH_COLOR: Dictionary = {
	"amphibious": Color("#2ff5d4"),
	"thickHide":  Color("#ffaa38"),
	"camo":       Color("#a870ff"),
}
const MUT_BADGE_COLOR: Dictionary = {
	"amphibious": Color("#2adbf0"),
	"thickHide":  Color("#d49a4c"),
	"camo":       Color("#6be348"),
	"thorny":     Color("#b34dff"),
	"frenzied":   Color("#ff5136"),
}

const GUIDE_ANIMALS: Array[Dictionary] = [
	{"k": "lion",     "title": "Lion",      "stats": "PWR 4 • HP 12 • SPD 46",  "desc": "Roar aura boosts lane allies (+25% -> +40% -> +55% & atk spd). Lion -> Alpha Lion -> Apex Lion."},
	{"k": "tiger",    "title": "Tiger",     "stats": "PWR 3 • HP 10 • SPD 82",  "desc": "First-hit ambush lunge. Tiger -> Alpha Tiger -> Apex Tiger (ambush resets on meal/KO!)."},
	{"k": "croc",     "title": "Crocodile", "stats": "PWR 4 • HP 15 • SPD 36",  "desc": "Heavy push resist & eats prey faster. Croc -> Alpha Croc -> Apex Croc (KB immune)."},
	{"k": "sheep",    "title": "Sheep",     "stats": "PWR 1 • HP 6 • SPD 54",   "desc": "-0.45s CD refund. Graze/cross midline: Sheep -> Ram -> War Ram (cannot be eaten!)."},
	{"k": "deer",     "title": "Deer",      "stats": "PWR 2 • HP 7 • SPD 96",   "desc": "Fast runner. Graze/cross midline: Deer -> Great Stag -> Elder Stag (bonus vs predators!)."},
	{"k": "elephant", "title": "Elephant",  "stats": "PWR 7 • HP 22 • SPD 30",  "desc": "Massive tank. Tank hits/KOs: Elephant -> Tusked Mammoth -> Elder Mammoth (stomp slow)."},
	{"k": "rhino",    "title": "Rhino",     "stats": "PWR 5 • HP 16 • SPD 48",  "desc": "Charge knockback & stun. Rhino -> Ironclad Rhino -> Juggernaut (periodic recharge)."},
	{"k": "eagle",    "title": "Eagle",     "stats": "PWR 2 • HP 7 • SPD 112",  "desc": "Flies over hazards, debuffs front enemy & interrupts feasts. Eagle -> Storm -> Tempest Eagle."},
]

const GUIDE_SITUATIONS: Array[Dictionary] = [
	{"id": "flood",   "title": "Flash Flood",         "stats": "1-2 lanes • 11s", "desc": "Moving water slows ground units; Croc dominates.", "mut": "Forges: Amphibious"},
	{"id": "dust",    "title": "Dust Storm",          "stats": "All lanes • 9s",  "desc": "Sweeping wind drag across valley.", "mut": "Forges: Camo"},
	{"id": "grass",   "title": "Tall Grass Ambush",   "stats": "2 lanes • 11s",   "desc": "Mid-lane cover boosts ambush strikes & hides feasting.", "mut": "Forges: Camo"},
	{"id": "grazing", "title": "Lush Grazing Patch",  "stats": "1-2 lanes • 12s", "desc": "Heals Sheep/Deer & fills their Evo XP to become Ram / Great Stag!", "mut": ""},
	{"id": "mud",     "title": "Muddy Bog",           "stats": "1-2 lanes • 11s", "desc": "Heavy slow on ground units; Croc thrives.", "mut": "Forges: Amphibious"},
	{"id": "wild",    "title": "Wild Prey Migration", "stats": "1-2 lanes • 10s", "desc": "Spawns neutral wild Sheep/Deer. Feed predators for XP & trait buffs!", "mut": ""},
	{"id": "drought", "title": "Drought Heatwave",    "stats": "All lanes • 10s", "desc": "Minor heat drain on unadapted ground units.", "mut": "Forges: Thick Hide"},
]

static func format_clock(sec: float) -> String:
	var s: int = maxi(0, int(floor(sec)))
	var m: int = s / 60
	var r: int = s % 60
	return "%d:%02d" % [m, r]

static func _read_json_dict(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var raw: String = file.get_as_text()
	file.close()
	if raw.strip_edges().is_empty():
		return null
	var json := JSON.new()
	if json.parse(raw) != OK:
		return null
	if json.data is Dictionary:
		return json.data
	return null

static func load_json_with_backup(path: String) -> Dictionary:
	var main_data: Variant = _read_json_dict(path)
	if main_data is Dictionary:
		return main_data
	if FileAccess.file_exists(path):
		push_warning("Save file corrupt or unreadable, trying backup: %s" % path)
	var bak_path: String = path + ".bak"
	var bak_data: Variant = _read_json_dict(bak_path)
	if bak_data is Dictionary:
		push_warning("Recovered save from backup: %s" % bak_path)
		return bak_data
	return {}

static func save_json_atomic(path: String, data: Dictionary) -> bool:
	var json_text: String = JSON.stringify(data)
	var expected_bytes: int = json_text.to_utf8_buffer().size()
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"
	var bak_tmp_path: String = bak_path + ".tmp"

	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("Failed to open temp save for writing: %s (error %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	file.store_string(json_text)
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK:
		push_warning("Failed writing temp save: %s (error %d)" % [tmp_path, write_err])
		return false

	var check_file: FileAccess = FileAccess.open(tmp_path, FileAccess.READ)
	if check_file == null or check_file.get_length() != expected_bytes:
		if check_file != null:
			check_file.close()
		push_warning("Temp save verification failed: %s" % tmp_path)
		return false
	check_file.close()

	var abs_path: String = ProjectSettings.globalize_path(path)
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)
	var abs_bak_tmp: String = ProjectSettings.globalize_path(bak_tmp_path)

	var main_valid: bool = _read_json_dict(path) is Dictionary
	var backup_ok: bool = false
	# Only back up an existing main save if it parses cleanly, so a corrupt main
	# file never overwrites a good backup.
	if main_valid:
		var copy_err: Error = DirAccess.copy_absolute(abs_path, abs_bak_tmp)
		if copy_err == OK:
			var bak_ren_err: Error = DirAccess.rename_absolute(abs_bak_tmp, abs_bak)
			if bak_ren_err == OK:
				backup_ok = true
			else:
				push_warning("Failed to rotate backup save: %s (error %d)" % [bak_path, bak_ren_err])
				DirAccess.remove_absolute(abs_bak_tmp)
		else:
			push_warning("Failed to copy backup save: %s (error %d)" % [bak_tmp_path, copy_err])

	var ren_err: Error = DirAccess.rename_absolute(abs_tmp, abs_path)
	if ren_err != OK and (backup_ok or not main_valid) and FileAccess.file_exists(path):
		# Fallback for filesystems where rename refuses to replace an existing target.
		var rm_err: Error = DirAccess.remove_absolute(abs_path)
		if rm_err == OK:
			ren_err = DirAccess.rename_absolute(abs_tmp, abs_path)
	if ren_err != OK:
		push_warning("Atomic rename failed for %s (error %d)" % [path, ren_err])
		return false
	return true
