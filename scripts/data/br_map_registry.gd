class_name BRMapRegistry
extends RefCounted

const CORE_ORDER: Array[String] = ["forest", "desert", "snow", "jungle", "volcanic"]
const RES_DIR: String = "res://resources/maps/"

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
		var fallback := BRMapDef.new()
		_cache[fallback.id] = fallback
		ORDER.append(fallback.id)

static func _load_file(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var def: BRMapDef = load(path) as BRMapDef
	if def == null or def.id.is_empty() or _cache.has(def.id):
		return
	_cache[def.id] = def
	ORDER.append(def.id)

static func get_def(map_id: String) -> BRMapDef:
	_ensure_loaded()
	if _cache.has(map_id):
		return _cache[map_id] as BRMapDef
	return _cache[ORDER[0]] as BRMapDef

static func get_all() -> Array[BRMapDef]:
	_ensure_loaded()
	var out: Array[BRMapDef] = []
	for k in ORDER:
		out.append(_cache[k] as BRMapDef)
	return out

static func has_id(map_id: String) -> bool:
	_ensure_loaded()
	return _cache.has(map_id)

static func get_order() -> Array[String]:
	_ensure_loaded()
	return ORDER
