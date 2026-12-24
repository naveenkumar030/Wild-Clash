class_name DedicatedDuelServer
extends Node

# Standalone headless dedicated server managing concurrent private 2-player rooms.
# Launch:
#   godot --headless --path . res://scenes/dedicated_server.tscn -- --port=7780

var port: int = BRTypes.DUEL_PORT
var room_manager := RoomManager.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = clampi(int(a.trim_prefix("--port=")), 1024, 65535)

	room_manager.server_log.connect(func(msg: String) -> void: print(msg))
	room_manager.room_state_changed.connect(NetworkManager.send_room_state_to_peers)
	room_manager.match_started_for_room.connect(NetworkManager.send_duel_match_started)
	room_manager.snapshot_for_peer.connect(NetworkManager.send_duel_snapshot)
	room_manager.kill_for_room.connect(NetworkManager.send_duel_kill)
	room_manager.fx_for_room.connect(NetworkManager.send_duel_fx)
	room_manager.dmg_for_room.connect(NetworkManager.send_duel_dmg)
	room_manager.match_over_for_room.connect(NetworkManager.send_duel_match_over)
	room_manager.opponent_status_for_peer.connect(NetworkManager.send_opponent_status)

	NetworkManager.attach_duel_room_manager(room_manager)
	var err: Error = NetworkManager.start_duel_server(port)
	if err != OK:
		push_error("[WildClash DuelServer] Failed to start on UDP port %d (err %d)" % [port, err])
		get_tree().quit(1)

func _physics_process(delta: float) -> void:
	room_manager.step(minf(0.05, delta))
