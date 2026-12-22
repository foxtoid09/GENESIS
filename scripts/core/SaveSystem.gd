class_name SaveSystem
extends RefCounted
## Versioned, atomic local JSON save/load manager with metadata inspection, multi-slot support, and backup recovery.

const SAVE_DIR := "user://saves/"
const QA_SAVE_DIR := "user://saves/qa_test/"
const SAVE_VERSION := 2
const SLOT_IDS: Array[String] = ["autosave", "slot_0", "slot_1", "slot_2"]


static func get_save_dir() -> String:
	for arg: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg == "--save-profile=qa" or arg == "--save-profile=qa_test":
			return QA_SAVE_DIR
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene and (tree.current_scene.scene_file_path.contains("/tests/") or tree.current_scene.scene_file_path.contains("Runner")):
		return QA_SAVE_DIR
	return "user://saves/player/"


static func _slot_path(slot_name: String) -> String:
	return get_save_dir().path_join(slot_name + ".json")


static func has_save(slot_name: String = "slot_0") -> bool:
	return FileAccess.file_exists(_slot_path(slot_name)) or FileAccess.file_exists(_slot_path("autosave"))


static func has_exact_save(slot_name: String) -> bool:
	return FileAccess.file_exists(_slot_path(slot_name))


static func get_latest_available_slot() -> String:
	var best_slot := ""
	var best_ts := -1.0
	for s in SLOT_IDS:
		var meta := get_slot_metadata(s)
		if not meta.is_empty():
			var ts := float(meta.get("timestamp", 0.0))
			if ts > best_ts:
				best_ts = ts
				best_slot = s
	return best_slot


static func get_slot_metadata(slot_name: String) -> Dictionary:
	var d := load_game_data(slot_name)
	if d.is_empty():
		return {}
	var quest_str := "Awakening"
	var q: Dictionary = d.get("quests", {})
	var tracked := str(q.get("tracked", ""))
	if tracked != "":
		var qd := QuestManager.get_def(tracked)
		if qd:
			quest_str = qd.title
	elif not (q.get("completed", []) as Array).is_empty():
		quest_str = "Chapter I Complete"
	return {
		"slot": slot_name,
		"timestamp": float(d.get("timestamp", 0.0)),
		"playtime_sec": float(d.get("playtime_sec", 0.0)),
		"region": str(d.get("region", "Sector 04 / Overgrowth")),
		"quest": quest_str,
	}


static func delete_save(slot_name: String) -> bool:
	var ok := false
	for p in [_slot_path(slot_name), _slot_path(slot_name) + ".bak"]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(abs_p)
			ok = true
	return ok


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

	var region := "Containment Sector 04" if player._is_inside_facility() else (
		"Haven Settlement" if GameState.discovered_locations.has("loc_haven") and player.global_position.distance_to(Vector3(18.5, 0.0, -51.0)) < 16.0 else "The Overgrowth"
	)

	if world and not player._is_inside_facility() and WorldAtlas.region(Vector2(player.global_position.x, player.global_position.z)) != 0:
		region = WorldAtlas.REGIONS[WorldAtlas.region(Vector2(player.global_position.x, player.global_position.z))]

	var payload := {
		"version": SAVE_VERSION,
		"timestamp": Time.get_unix_time_from_system(),
		"playtime_sec": GameState.session_playtime_sec,
		"region": region,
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
		"science": world.lab.serialize() if world else {},
		"npcs": npc_rels,
		"airlock_open": world.airlock_door.is_open if (world and world.airlock_door) else false,
	}

	var abs_dir := ProjectSettings.globalize_path(get_save_dir())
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
			if int(d.get("version", 0)) in [1,SAVE_VERSION] and d.has("player"):
				return d
	return {}


static func apply_loaded_state(tree: SceneTree, data: Dictionary) -> bool:
	if not tree or data.is_empty():
		return false
	GameState.session_playtime_sec = float(data.get("playtime_sec", 0.0))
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
	if world and player:
		world.stream.prepare(player.global_position)
		world.lab.restore(data.get("science",{}))
	if world and world.airlock_door and bool(data.get("airlock_open", false)):
		world.airlock_door.set_open(true)

	for p in tree.get_nodes_in_group("persistent_world"):
		if p.has_method("sync_from_gamestate"):
			p.call("sync_from_gamestate")
	return true
