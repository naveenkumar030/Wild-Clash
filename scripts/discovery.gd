class_name Discovery
extends RefCounted

var evos: Dictionary = {}
var muts: Dictionary = {}

func load_data() -> void:
	if not FileAccess.file_exists(GameData.DISCOVERY_PATH):
		return
	var file: FileAccess = FileAccess.open(GameData.DISCOVERY_PATH, FileAccess.READ)
	if file == null:
		return
	var raw: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		if parsed.get("evos") is Dictionary:
			evos = parsed["evos"].duplicate()
		if parsed.get("muts") is Dictionary:
			muts = parsed["muts"].duplicate()

func save_data() -> void:
	var file: FileAccess = FileAccess.open(GameData.DISCOVERY_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"evos": evos, "muts": muts}))
	file.close()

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
