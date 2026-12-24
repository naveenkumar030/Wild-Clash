class_name SkinRegistry
extends RefCounted

# Modular catalog of animal skins, movement trails, and player titles.
# Skins apply live color modulation, aura rings, and sparkle VFX in AnimalRenderer
# across menus, lobbies, previews, and online 50-player Battle Royale matches.

const SKIN_ORDER: Array[String] = [
	"classic",
	"emerald_spirit",
	"frost_fang",
	"obsidian_ember",
	"gold_sovereign",
	"cosmic_apex",
]

const SKINS: Dictionary = {
	"classic": {
		"id": "classic", "name": "Classic Wild", "rarity": "common",
		"cost": 0, "req_level": 1, "req_wins": 0,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"aura": Color(0.0, 0.0, 0.0, 0.0),
		"accent": Color("#c9e6d6"),
		"desc": "Original wild coloration.",
	},
	"emerald_spirit": {
		"id": "emerald_spirit", "name": "Emerald Spirit", "rarity": "rare",
		"cost": 250, "req_level": 2, "req_wins": 0,
		"tint": Color(0.76, 1.08, 0.84, 1.0),
		"aura": Color(0.28, 0.94, 0.56, 0.42),
		"accent": Color("#49e368"),
		"desc": "Jade sheen with forest spirit aura.",
	},
	"frost_fang": {
		"id": "frost_fang", "name": "Frost Fang", "rarity": "rare",
		"cost": 400, "req_level": 3, "req_wins": 0,
		"tint": Color(0.78, 0.94, 1.15, 1.0),
		"aura": Color(0.45, 0.90, 1.0, 0.48),
		"accent": Color("#6ef5ff"),
		"desc": "Glacial tint with icy shimmer halo.",
	},
	"obsidian_ember": {
		"id": "obsidian_ember", "name": "Obsidian Ember", "rarity": "epic",
		"cost": 650, "req_level": 5, "req_wins": 0,
		"tint": Color(1.12, 0.72, 0.62, 1.0),
		"aura": Color(1.0, 0.36, 0.14, 0.52),
		"accent": Color("#ff6b35"),
		"desc": "Volcanic ember glow & molten rim.",
	},
	"gold_sovereign": {
		"id": "gold_sovereign", "name": "Golden Sovereign", "rarity": "legendary",
		"cost": 1000, "req_level": 8, "req_wins": 1,
		"tint": Color(1.14, 1.02, 0.68, 1.0),
		"aura": Color(1.0, 0.84, 0.24, 0.58),
		"accent": Color("#ffd53d"),
		"desc": "Royal gilt coat with crown sparkles.",
	},
	"cosmic_apex": {
		"id": "cosmic_apex", "name": "Cosmic Apex", "rarity": "legendary",
		"cost": 1500, "req_level": 12, "req_wins": 3,
		"tint": Color(0.95, 0.78, 1.18, 1.0),
		"aura": Color(0.78, 0.38, 1.0, 0.62),
		"accent": Color("#c87dff"),
		"desc": "Nebula astral glow for true legends.",
	},
}

const TRAIL_ORDER: Array[String] = ["biome", "gold_dust", "frost_mist", "ember_spark", "neon_rift"]

const TRAILS: Dictionary = {
	"biome":       {"id": "biome",       "name": "Biome Natural", "cost": 0,   "color": Color(0.84, 0.80, 0.65, 0.45)},
	"gold_dust":   {"id": "gold_dust",   "name": "Gold Stardust", "cost": 200, "color": Color(1.0, 0.86, 0.30, 0.65)},
	"frost_mist":  {"id": "frost_mist",  "name": "Frost Mist",    "cost": 250, "color": Color(0.62, 0.94, 1.0, 0.65)},
	"ember_spark": {"id": "ember_spark", "name": "Ember Sparks",  "cost": 350, "color": Color(1.0, 0.48, 0.16, 0.68)},
	"neon_rift":   {"id": "neon_rift",   "name": "Neon Rift",     "cost": 500, "color": Color(0.76, 0.42, 1.0, 0.70)},
}

const TITLE_ORDER: Array[String] = ["wildling", "hunter", "storm_runner", "squad_lead", "apex_pred", "champion"]

const TITLES: Dictionary = {
	"wildling":     {"id": "wildling",     "label": "WILDLING",       "req_desc": "Starter title"},
	"hunter":       {"id": "hunter",       "label": "ALPHA HUNTER",   "req_desc": "Score 10 BR KOs"},
	"storm_runner": {"id": "storm_runner", "label": "STORM RUNNER",   "req_desc": "Reach Top 5 three times"},
	"squad_lead":   {"id": "squad_lead",   "label": "PACK CAPTAIN",   "req_desc": "Win a Duo or Squad match"},
	"apex_pred":    {"id": "apex_pred",    "label": "APEX PREDATOR",  "req_desc": "Reach Player Level 8"},
	"champion":     {"id": "champion",     "label": "GRAND CHAMPION", "req_desc": "Win 5 Battle Royale matches"},
}

static func has_skin(skin_id: String) -> bool:
	return SKINS.has(skin_id)

static func get_skin(skin_id: String) -> Dictionary:
	return SKINS.get(skin_id, SKINS["classic"])

static func get_skin_by_idx(idx: int) -> Dictionary:
	return SKINS[SKIN_ORDER[clampi(idx, 0, SKIN_ORDER.size() - 1)]]

static func skin_to_idx(skin_id: String) -> int:
	var i: int = SKIN_ORDER.find(skin_id)
	return i if i >= 0 else 0

static func idx_to_skin_id(idx: int) -> String:
	return SKIN_ORDER[clampi(idx, 0, SKIN_ORDER.size() - 1)]

static func get_trail(trail_id: String) -> Dictionary:
	return TRAILS.get(trail_id, TRAILS["biome"])

static func get_title(title_id: String) -> Dictionary:
	return TITLES.get(title_id, TITLES["wildling"])
