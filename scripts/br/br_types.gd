class_name BRTypes
extends RefCounted

const MAX_PLAYERS: int = 50
const WORLD_SIZE: float = 4000.0
const WORLD_HALF: float = 2000.0
const SNAPSHOT_HZ: float = 15.0
const SNAPSHOT_INTERVAL: float = 1.0 / SNAPSHOT_HZ
const INTEREST_RADIUS: float = 960.0
const DEFAULT_PORT: int = 7777
const DUEL_PORT: int = 7780
const DUEL_ROOM_CODE_LEN: int = 6
const ROOM_CODE_ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const DUEL_RECONNECT_GRACE_SEC: float = 12.0
const DUEL_INITIAL_RADIUS: float = 560.0
const DUEL_SPAWN_OFFSET: float = 210.0

# Brisk shrinking storm phases for 1v1 private arena duels
const DUEL_ZONE_PHASES: Array[Array] = [
	[15.0, 14.0, 360.0, 4.0],
	[12.0, 12.0, 180.0, 8.0],
	[10.0, 10.0, 48.0,  16.0],
]

static func generate_room_code(rng: RandomNumberGenerator) -> String:
	var out: String = ""
	var alpha_len: int = ROOM_CODE_ALPHABET.length()
	for _i in DUEL_ROOM_CODE_LEN:
		out += ROOM_CODE_ALPHABET[rng.randi() % alpha_len]
	return out

static func sanitize_room_code(raw: String) -> String:
	var clean: String = raw.strip_edges().to_upper()
	var out: String = ""
	for i in clean.length():
		var ch: String = clean[i]
		if ROOM_CODE_ALPHABET.contains(ch):
			out += ch
		if out.length() >= DUEL_ROOM_CODE_LEN:
			break
	return out

# Team Queue modes
const QUEUE_SOLO: int = 1
const QUEUE_DUO: int = 2
const QUEUE_SQUAD: int = 4

static func queue_label(q_size: int) -> String:
	if q_size == QUEUE_DUO: return "DUO"
	if q_size == QUEUE_SQUAD: return "SQUAD"
	return "SOLO"

# Zero-overhead bit packing for snapshot actor row[16]:
# bits 0..3: armor_tier (0..15) | bits 4..7: skin_idx (0..15) | bits 8..15: team_id (0..255)
static func pack_meta(armor_tier: int, skin_idx: int, team_id: int) -> int:
	return (armor_tier & 0x0F) | ((skin_idx & 0x0F) << 4) | ((team_id & 0xFF) << 8)

static func unpack_armor(meta: int) -> int:
	return meta & 0x0F

static func unpack_skin_idx(meta: int) -> int:
	return (meta >> 4) & 0x0F

static func unpack_team_id(meta: int) -> int:
	return (meta >> 8) & 0xFF

const EVO_XP_REQ: Array[float] = [45.0, 110.0]

# Pickup types
const PICKUP_HEAL: int = 0
const PICKUP_SHIELD: int = 1
const PICKUP_XP: int = 2
const PICKUP_POWER: int = 3
const PICKUP_SPEED: int = 4
const PICKUP_STAMINA: int = 5

const PICKUP_NAMES: Array[String] = ["HEAL", "SHIELD", "XP", "FURY", "HASTE", "ENERGY"]
const PICKUP_COLORS: Array[Color] = [
	Color("#49e368"),
	Color("#4ad8ff"),
	Color("#ffe25a"),
	Color("#ff7c38"),
	Color("#c47dff"),
	Color("#3ef5a8"),
]

# Interactive environmental object kinds
const OBJ_CRATE: int = 0
const OBJ_GEYSER: int = 1
const OBJ_CAMPFIRE: int = 2
const OBJ_BARREL: int = 3
const OBJ_BERRY: int = 4

# Terrain effect constants
const TERRAIN_NORMAL: int = 0
const TERRAIN_WATER: int = 1
const TERRAIN_LAVA: int = 2
const TERRAIN_MUD: int = 3
const TERRAIN_QUICKSAND: int = 4
const TERRAIN_ICE: int = 5
const TERRAIN_ASH: int = 6

const TERRAIN_LABELS: Dictionary = {
	TERRAIN_WATER: "WATER",
	TERRAIN_LAVA: "LAVA!",
	TERRAIN_MUD: "MUD",
	TERRAIN_QUICKSAND: "QUICKSAND",
	TERRAIN_ICE: "ICE",
	TERRAIN_ASH: "ASH",
}

# Dynamic Weather definitions (server-authoritative, synced in snapshot header)
const WEATHER_DEFS: Dictionary = {
	"clear":     {"label": "CLEAR",     "col": Color("#ffe885"), "wind": 0.0,  "stam_mult": 1.0,  "vision_mult": 1.0,  "tint": Color(0, 0, 0, 0)},
	"rain":      {"label": "RAIN",      "col": Color("#6ef5ff"), "wind": 0.0,  "stam_mult": 1.05, "vision_mult": 0.94, "tint": Color(0.08, 0.22, 0.34, 0.12)},
	"monsoon":   {"label": "MONSOON",   "col": Color("#42d8f5"), "wind": 28.0, "stam_mult": 0.96, "vision_mult": 0.88, "tint": Color(0.05, 0.20, 0.28, 0.18)},
	"fog":       {"label": "FOG",       "col": Color("#d0e4e8"), "wind": 0.0,  "stam_mult": 1.0,  "vision_mult": 0.82, "tint": Color(0.75, 0.84, 0.86, 0.16)},
	"sandstorm": {"label": "SANDSTORM", "col": Color("#f5be66"), "wind": 38.0, "stam_mult": 0.88, "vision_mult": 0.84, "tint": Color(0.78, 0.56, 0.22, 0.19)},
	"blizzard":  {"label": "BLIZZARD",  "col": Color("#b8f0ff"), "wind": 42.0, "stam_mult": 0.88, "vision_mult": 0.84, "tint": Color(0.78, 0.90, 1.0, 0.18)},
	"heatwave":  {"label": "HEATWAVE",  "col": Color("#ff9642"), "wind": 0.0,  "stam_mult": 0.84, "vision_mult": 0.98, "tint": Color(0.95, 0.42, 0.10, 0.12)},
	"ashfall":   {"label": "ASHFALL",   "col": Color("#ff7b47"), "wind": 22.0, "stam_mult": 0.92, "vision_mult": 0.88, "tint": Color(0.28, 0.14, 0.12, 0.18)},
}

# Storm zone shrinking phases scaled for 4000x4000 maps: [hold_sec, shrink_sec, target_radius, dps]
const ZONE_PHASES: Array[Array] = [
	[20.0, 18.0, 1420.0, 2.5],
	[16.0, 16.0, 920.0,  5.0],
	[14.0, 15.0, 520.0,  8.5],
	[12.0, 13.0, 220.0,  13.0],
	[10.0, 12.0, 42.0,   20.0],
]

const BOT_NAMES: Array[String] = [
	"ApexFang", "SavannaKid", "ClawRush", "MudStomp", "StormWing", "IronHorn",
	"GrassNinja", "GoldMane", "RapidHoof", "RiverJaw", "WoolTank", "TuskForce",
	"WildPulse", "SunPounce", "DuskPro", "BrambleX", "SkyTalon", "CanyonKing",
	"MossRunner", "OakBite", "DriftWolf", "VeloDeer", "KodaSlam", "ZenRam",
	"FlintClaw", "FrostBeak", "RidgeBack", "SiltSnap", "TerraBull", "EmberCat",
	"GaleStag", "PebbleRam", "JadeFang", "CopperToe", "NovaWing", "RiftRhino",
	"SoloBeast", "LushLeap", "VibeCroc", "DustMane", "PeakLion", "GritTusk",
	"SparkWool", "SwiftAnt", "SablePaw", "RoarByte", "BreezeEl", "TitanPaw",
	"CinderCat", "EchoStag",
]
