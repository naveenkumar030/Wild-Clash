class_name AnimalRegistry
extends RefCounted

# Canonical order for the 8 core animals. Any additional *.tres dropped into
# res://resources/animals/ is auto-discovered and appended alphabetically!
const CORE_ORDER: Array[String] = ["lion", "tiger", "croc", "sheep", "deer", "elephant", "rhino", "eagle"]
const RES_DIR: String = "res://resources/animals/"

static var ORDER: Array[String] = []
static var _cache: Dictionary = {}
static var _loaded: bool = false

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	ORDER.clear()
	_cache.clear()
	for k in CORE_ORDER:
		_load_file("%s%s.tres" % [RES_DIR, k])
	# Auto-discover any extra AnimalAbilityDef .tres files added later.
	var dir := DirAccess.open(RES_DIR)
	if dir != null:
		var extras: Array[String] = []
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".tres"):
				extras.append(fname)
			fname = dir.get_next()
		dir.list_dir_end()
		extras.sort()
		for ef in extras:
			_load_file(RES_DIR + ef)
	if ORDER.is_empty():
		for k in CORE_ORDER:
			_cache[k] = _make_fallback(k)
			ORDER.append(k)

static func _load_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var def: AnimalAbilityDef = load(path) as AnimalAbilityDef
	if def == null or def.id.is_empty() or _cache.has(def.id):
		return
	_cache[def.id] = def
	ORDER.append(def.id)

static func register_def(def: AnimalAbilityDef) -> void:
	_ensure_loaded()
	if def == null or def.id.is_empty():
		return
	_cache[def.id] = def
	if not ORDER.has(def.id):
		ORDER.append(def.id)

static func get_def(animal_k: String) -> AnimalAbilityDef:
	_ensure_loaded()
	if _cache.has(animal_k):
		return _cache[animal_k] as AnimalAbilityDef
	return _cache[ORDER[0]] as AnimalAbilityDef

static func get_all() -> Array[AnimalAbilityDef]:
	_ensure_loaded()
	var out: Array[AnimalAbilityDef] = []
	for k in ORDER:
		out.append(_cache[k] as AnimalAbilityDef)
	return out

static func has_id(animal_k: String) -> bool:
	_ensure_loaded()
	return _cache.has(animal_k)

static func get_order() -> Array[String]:
	_ensure_loaded()
	return ORDER

static func _make_fallback(k: String) -> AnimalAbilityDef:
	var d := AnimalAbilityDef.new()
	d.id = k
	d.display_name = k.capitalize()
	return d
