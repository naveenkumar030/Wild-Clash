class_name Discovery
extends RefCounted

var evos: Dictionary = {}
var muts: Dictionary = {}

func load_data() -> void:
	var parsed: Dictionary = GameData.load_json_with_backup(GameData.DISCOVERY_PATH)
	if parsed.is_empty():
		return
	if parsed.get("evos") is Dictionary:
		evos = parsed["evos"].duplicate()
	if parsed.get("muts") is Dictionary:
		muts = parsed["muts"].duplicate()

func save_data() -> void:
	GameData.save_json_atomic(GameData.DISCOVERY_PATH, {"evos": evos, "muts": muts})

func register_evo(animal_key: String, stage: int) -> bool:
	var key: String = "%s_%d" % [animal_key, stage]
	if evos.has(key) and bool(evos[key]):
		return false
	evos[key] = true
	save_data()
	return true

func register_mut(mut_id: String) -> bool:
	if mut_id.is_empty():
		return false
	if muts.has(mut_id) and bool(muts[mut_id]):
		return false
	muts[mut_id] = true
	save_data()
	return true
