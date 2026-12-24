class_name ServerLeaderboard
extends RefCounted

# Persistent authoritative server leaderboard shared with connected clients over ENet RPCs.
const SAVE_PATH: String = "user://wild_clash_server_lb_v1.json"
const MAX_ENTRIES: int = 100

var entries: Dictionary = {} # clean_name -> {name, animal, rating, wins, kills, matches}

func load_data() -> void:
	entries.clear()
	var data: Dictionary = GameData.load_json_with_backup(SAVE_PATH)
	var rows = data.get("entries", {})
	if rows is Dictionary:
		for k in rows.keys():
			if rows[k] is Dictionary:
				entries[str(k)] = (rows[k] as Dictionary).duplicate()

func save_data() -> void:
	GameData.save_json_atomic(SAVE_PATH, {"entries": entries})

func record_player_result(p_name: String, animal: String, placement: int, total_players: int, kills: int) -> void:
	var clean: String = p_name.strip_edges().left(16)
	if clean.is_empty():
		return
	var e: Dictionary = entries.get(clean, {
		"name": clean, "animal": animal, "rating": 1000, "wins": 0, "kills": 0, "matches": 0,
	})
	var won: bool = (placement == 1)
	var place_frac: float = clampf(1.0 - float(placement - 1) / float(maxi(1, total_players - 1)), 0.0, 1.0)
	var rp_delta: int = int(round((place_frac - 0.35) * 44.0)) + kills * 7 + (22 if won else 0)
	e["animal"] = animal
	e["rating"] = maxi(800, int(e["rating"]) + rp_delta)
	e["wins"] = int(e["wins"]) + (1 if won else 0)
	e["kills"] = int(e["kills"]) + kills
	e["matches"] = int(e["matches"]) + 1
	entries[clean] = e
	if entries.size() > MAX_ENTRIES:
		_trim()
	save_data()

func _trim() -> void:
	var sorted: Array[Dictionary] = get_top("rating", MAX_ENTRIES + 20)
	entries.clear()
	for i in mini(MAX_ENTRIES, sorted.size()):
		entries[str(sorted[i]["name"])] = sorted[i]

func get_top(metric: String = "rating", limit: int = 25) -> Array[Dictionary]:
	var key: String = metric if metric in ["rating", "wins", "kills"] else "rating"
	var out: Array[Dictionary] = []
	for k in entries.keys():
		var e: Dictionary = (entries[k] as Dictionary).duplicate()
		e["is_self"] = false
		e["title"] = "ONLINE"
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a[key]) > int(b[key])
	)
	if out.size() > limit:
		out.resize(limit)
	return out
