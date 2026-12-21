class_name SaveSystem
extends RefCounted
## Versioned, atomic local JSON save/load manager with backup recovery and corruption safety.

const SAVE_DIR := "user://saves/"
const SAVE_VERSION := 1


static func _slot_path(slot_name: String) -> String:
	return SAVE_DIR.path_join(slot_name + ".json")


static func has_save(slot_name: String = "slot_0") -> bool:
	return FileAccess.file_exists(_slot_path(slot_name)) or FileAccess.file_exists(_slot_path("autosave"))


static func get_latest_available_slot() -> String:
	if FileAccess.file_exists(_slot_path("slot_0")):
		return "slot_0"
	if FileAccess.file_exists(_slot_path("autosave")):
		return "autosave"
	return ""


static func save_game(tree: SceneTree, slot_name: String = "slot_0") -> bool:
	if not tree:
		return false
	var player := tree.get_first_node_in_group("player") as PlayerController
	var world := tree.get_first_node_in_group("world_root") as OvergrowthWorld
	if not player:
		return false

	var npc_rels := {}
	for n in tree.get_nodes_in_group("npcs"):
		if n is NpcController:
			npc_rels[n.npc_id] = n.relationship

	var payload := {
		"version": SAVE_VERSION,
		"timestamp": Time.get_unix_time_from_system(),
		"player": {
			"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw": player.rotation.y,
			"pitch": player._pitch,
			"flashlight": player.flashlight.visible,
		},
		"stats": player.stats.serialize() if player.stats else {},
		"inventory": player.inventory.serialize() if player.inventory else {},
		"weapons": player.weapon_vm.serialize() if player.weapon_vm else {},
		"quests": QuestManager.serialize(),
		"gamestate": {
			"discovered_logs": GameState.discovered_logs.duplicate(),
			"collected_pickups": GameState.collected_pickups.duplicate(),
			"opened_containers": GameState.opened_containers.duplicate(),
			"discovered_locations": GameState.discovered_locations.duplicate(),
			"dead_enemies": GameState.dead_enemies.duplicate(),
			"world_flags": GameState.world_flags.duplicate(true),
		},
		"npcs": npc_rels,
		"airlock_open": world.airlock_door.is_open if (world and world.airlock_door) else false,
	}

	var abs_dir := ProjectSettings.globalize_path(SAVE_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var final_path := _slot_path(slot_name)
	var tmp_path := final_path + ".tmp"
	var bak_path := final_path + ".bak"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

	if FileAccess.file_exists(final_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(final_path), ProjectSettings.globalize_path(bak_path))
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(final_path))
	return err == OK


static func save_autosave(tree: SceneTree) -> bool:
	return save_game(tree, "autosave")


static func load_game_data(slot_name: String = "slot_0") -> Dictionary:
	for candidate in [_slot_path(slot_name), _slot_path(slot_name) + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var txt := FileAccess.get_file_as_string(candidate)
		if txt.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			var d := parsed as Dictionary
			if int(d.get("version", 0)) == SAVE_VERSION and d.has("player"):
				return d
	return {}


static func apply_loaded_state(tree: SceneTree, data: Dictionary) -> bool:
	if not tree or data.is_empty():
		return false
	var gs: Dictionary = data.get("gamestate", {})
	GameState.discovered_logs.assign(gs.get("discovered_logs", []))
	GameState.collected_pickups.assign(gs.get("collected_pickups", []))
	GameState.opened_containers.assign(gs.get("opened_containers", []))
	GameState.discovered_locations.assign(gs.get("discovered_locations", []))
	GameState.dead_enemies.assign(gs.get("dead_enemies", []))
	GameState.world_flags = (gs.get("world_flags", {}) as Dictionary).duplicate(true)

	QuestManager.deserialize(data.get("quests", {}))

	var player := tree.get_first_node_in_group("player") as PlayerController
	if player:
		var pd: Dictionary = data.get("player", {})
		var arr: Array = pd.get("pos", [0.0, 0.05, 1.5])
		if arr.size() == 3:
			player.global_position = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		player.rotation.y = float(pd.get("yaw", 0.0))
		player._pitch = float(pd.get("pitch", 0.0))
		player.head.rotation.x = player._pitch
		player.flashlight.visible = bool(pd.get("flashlight", false))
		if player.stats:
			player.stats.deserialize(data.get("stats", {}))
		if player.inventory:
			player.inventory.deserialize(data.get("inventory", {}))
		if player.weapon_vm:
			player.weapon_vm.deserialize(data.get("weapons", {}))

	var npc_rels: Dictionary = data.get("npcs", {})
	for n in tree.get_nodes_in_group("npcs"):
		if n is NpcController and npc_rels.has(n.npc_id):
			n.relationship = int(npc_rels[n.npc_id])

	var world := tree.get_first_node_in_group("world_root") as OvergrowthWorld
	if world and world.airlock_door and bool(data.get("airlock_open", false)):
		world.airlock_door.set_open(true)

	# Sync collected pickups, containers, and dead enemies cleanly
	for p in tree.get_nodes_in_group("persistent_world"):
		if p.has_method("sync_from_gamestate"):
			p.call("sync_from_gamestate")
	return true
