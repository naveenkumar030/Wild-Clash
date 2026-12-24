class_name BRMapDef
extends Resource

@export_group("Identity")
@export var id: String = "forest"
@export var display_name: String = "Whispering Forest"
@export var subtitle: String = "Lush woods, clear streams & hidden groves."
@export var world_size: float = 4000.0

@export_group("Palette")
@export var ocean_color: Color = Color("#133a44")
@export var base_ground_color: Color = Color("#2f6e3b")
@export var alt_ground_color: Color = Color("#377c43")
@export var border_color: Color = Color("#ffd54f")
@export var liquid_kind: String = "water" # "water" | "lava"
@export var liquid_bank_color: Color = Color("#c7ae73")
@export var liquid_color: Color = Color("#2485a8")
@export var liquid_inner_color: Color = Color("#3ab4d6")
@export var patch_kind: String = "mud" # "mud" | "quicksand" | "ice" | "ash"
@export var patch_color: Color = Color(0.42, 0.28, 0.14, 0.72)
@export var bush_outer_color: Color = Color(0.11, 0.36, 0.16, 1.0)
@export var bush_inner_color: Color = Color(0.20, 0.58, 0.26, 1.0)
@export var tree_style: String = "oak" # "oak" | "cactus" | "pine" | "palm" | "spire"
@export var tree_color: Color = Color("#267234")
@export var tree_highlight_color: Color = Color("#50b048")
@export var rock_color: Color = Color("#5e6d73")
@export var rock_highlight_color: Color = Color("#8fa0a6")
@export var hidden_roof_color: Color = Color(0.14, 0.32, 0.18, 0.94)
@export var hidden_floor_color: Color = Color(0.26, 0.22, 0.16, 1.0)
@export var storm_color: Color = Color(0.50, 0.12, 0.66, 0.34)
@export var storm_edge_color: Color = Color("#ff5af2")

@export_group("Layout Density")
@export var lake_count: int = 5
@export var river_count: int = 1
@export var patch_count: int = 14
@export var bush_count: int = 86
@export var obstacle_count: int = 115
@export var poi_count: int = 6
@export var hidden_count: int = 4
@export var loot_count: int = 180
@export var crate_count: int = 24
@export var geyser_count: int = 10
@export var campfire_count: int = 8
@export var barrel_count: int = 16
@export var berry_count: int = 18

@export_group("POIs & Weather")
@export var poi_names: PackedStringArray = PackedStringArray(["Oak Camp", "Moss Shrine", "Ranger Lodge", "Twin Bridges", "Amber Glade", "Hollow Clearing"])
@export var hidden_names: PackedStringArray = PackedStringArray(["Hollow Grove", "Elder Den", "Moss Vault", "Whisper Cave"])
@export var weather_pool: PackedStringArray = PackedStringArray(["clear", "rain", "fog"])
@export var use_grass_texture: bool = true
@export var initial_zone_padding: float = 120.0
