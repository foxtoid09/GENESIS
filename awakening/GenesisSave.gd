class_name GenesisSave
extends RefCounted
## Isolated JSON save/load system for Awakening Milestone 4.
## Player saves live in user://saves/player/; QA test runners strictly use user://saves/qa_test/.

const SAVE_VERSION := 7
const SLOTS: Array[String] = ["autosave", "slot_0", "slot_1", "slot_2"]

static var _profile_override: String = ""


static func set_profile(profile: String) -> void:
	_profile_override = profile


static func get_profile() -> String:
	if _profile_override != "":
		return _profile_override
	for arg: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg == "--save-profile=qa" or arg == "--save-profile=qa_test" or arg == "--opening-qa":
			return "qa_test"
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene:
		var sp: String = tree.current_scene.scene_file_path
		if sp.contains("/tests/") or sp.contains("Runner"):
			return "qa_test"
	return "player"


static func save_dir() -> String:
	return "user://saves/%s/" % get_profile()


static func slot_path(slot_name: String) -> String:
	return save_dir().path_join(slot_name + ".json")


static func clear_qa_saves() -> void:
	if get_profile() != "qa_test":
		return
	var abs_dir: String = ProjectSettings.globalize_path(save_dir())
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var da := DirAccess.open(abs_dir)
	if not da:
		return
	da.list_dir_begin()
	var fname: String = da.get_next()
	while fname != "":
		if not da.current_is_dir():
			da.remove(fname)
		fname = da.get_next()
	da.list_dir_end()


static func has_exact_save(slot_name: String) -> bool:
	return FileAccess.file_exists(slot_path(slot_name))


static func get_latest_slot() -> String:
	var best_slot: String = ""
	var best_ts: float = -1.0
	for s: String in SLOTS:
		var meta: Dictionary = get_slot_metadata(s)
		if not meta.is_empty():
			var ts: float = float(meta.get("timestamp", 0.0))
			if ts > best_ts:
				best_ts = ts
				best_slot = s
	return best_slot


static func get_slot_metadata(slot_name: String) -> Dictionary:
	var data: Dictionary = load_data(slot_name)
	if data.is_empty():
		return {}
	var flags: Dictionary = data.get("flags", {})
	var milestone: String = "Awakening"
	if bool(flags.get("haven_founded", false)):
		milestone = "Haven Founded"
	elif bool(flags.get("first_night_survived", false)):
		milestone = "Ready for the Statue"
	elif bool(flags.get("shelter_built", false)):
		milestone = "Shelter Built"
	elif bool(flags.get("cave_clue_inspected", false)):
		milestone = "Cave Clue Found"
	elif bool(flags.get("statue_inspected", false)):
		milestone = "The Stone Figure"
	elif bool(flags.get("explored", false)):
		milestone = "The Valley"
	return {
		"slot": slot_name,
		"timestamp": float(data.get("timestamp", 0.0)),
		"day": int(flags.get("day_count", 1)),
		"milestone": milestone,
	}


static func format_timestamp(unix_ts: float) -> String:
	if unix_ts <= 0.0:
		return ""
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(unix_ts))
	return "%04d-%02d-%02d  %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]


static func save_game(root: Node, slot_name: String = "autosave") -> bool:
	if not root:
		return false
	var player: Node = root.get_node_or_null("Body")
	if not player or not player.active or player.haven.busy():
		return false

	var structures: Array[Dictionary] = []
	for cf: Node3D in player.campfires:
		if is_instance_valid(cf):
			structures.append({
				"kind": "campfire",
				"pos": [cf.global_position.x, cf.global_position.y, cf.global_position.z],
				"rot_y": cf.rotation.y,
				"lit": cf.is_lit,
			})
	for sh: Node3D in player.shelters:
		if is_instance_valid(sh):
			structures.append({
				"kind": "shelter",
				"pos": [sh.global_position.x, sh.global_position.y, sh.global_position.z],
				"rot_y": sh.rotation.y,
				"lit": false,
			})

	var felled_trees: Array[int] = []
	for i: int in player.trail.choppables.size():
		if player.trail.choppables[i].is_felled:
			felled_trees.append(i)

	var collected_pickups: Array[int] = []
	for i: int in player.trail.pickups.size():
		if not player.trail.pickups[i].enabled:
			collected_pickups.append(i)

	var loose_logs: Array[Array] = []
	for log_node: Node3D in player.trail.spawned_logs:
		if is_instance_valid(log_node) and log_node.visible:
			loose_logs.append([log_node.global_position.x, log_node.global_position.y, log_node.global_position.z])

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"discovered_recipes": player.hud.craft_panel.discovered_recipes.duplicate(),
		"timestamp": Time.get_unix_time_from_system(),
		"player": {
			"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw": player.rotation.y,
			"pitch": player._pitch,
			"health": player.stats.health,
			"stamina": player.stats.stamina,
			"hunger": player.stats.hunger,
			"hydration": player.stats.hydration,
		},
		"haven": player.haven.snapshot(),
		"flags": {
			"haven_founded": player.haven.haven_founded,
			"explored": player.explored,
			"statue_inspected": player.statue_inspected,
			"cave_clue_inspected": player.cave_clue_inspected,
			"crafting_unlocked": player.crafting_unlocked,
			"first_tool_crafted": player.first_tool_crafted,
			"shelter_built": player.shelter_built,
			"first_night_survived": player.first_night_survived,
			"day_count": player.day_count,
			"day_seconds": player.clock.seconds,
			"controls": player.hud.hint_state(),
			"played_voices": player.narrator.played_voices.duplicate(),
		},
		"inventory": player.inventory.serialize(),
		"structures": structures,
		"felled_trees": felled_trees,
		"collected_pickups": collected_pickups,
		"loose_logs": loose_logs,
	}

	var dir_path: String = save_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var final_p: String = slot_path(slot_name)
	var tmp_p: String = final_p + ".tmp"
	var bak_p: String = final_p + ".bak"

	var f := FileAccess.open(tmp_p, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.flush()
	f.close()

	var abs_final: String = ProjectSettings.globalize_path(final_p)
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_p)
	var abs_bak: String = ProjectSettings.globalize_path(bak_p)
	if FileAccess.file_exists(final_p):
		if FileAccess.file_exists(bak_p):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_final, abs_bak)
	return DirAccess.rename_absolute(abs_tmp, abs_final) == OK


static func load_data(slot_name: String) -> Dictionary:
	for candidate: String in [slot_path(slot_name), slot_path(slot_name) + ".bak"]:
		if FileAccess.file_exists(candidate):
			var f := FileAccess.open(candidate, FileAccess.READ)
			if f:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				if parsed is Dictionary:
					return parsed as Dictionary
	return {}


static func apply_loaded_state(root: Node, data: Dictionary) -> bool:
	if not root or data.is_empty():
		return false
	var player: Node = root.get_node_or_null("Body")
	if not player:
		return false

	# Ensure cutscene is finished cleanly if loaded mid-opening
	if root.has_method("finish") and root.playing:
		root.finish()

	var pdata: Dictionary = data.get("player", {})
	var pos_arr: Array = pdata.get("pos", [])
	if pos_arr.size() == 3:
		player.global_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	player.velocity = Vector3.ZERO
	player.rotation.y = float(pdata.get("yaw", 0.0))
	player._pitch = float(pdata.get("pitch", 0.0))
	player.head.rotation.x = player._pitch
	player.stats.health = clampf(float(pdata.get("health", 100.0)), 1.0, player.stats.max_health)
	player.stats.stamina = clampf(float(pdata.get("stamina", 100.0)), 0.0, player.stats.max_stamina)
	player.stats.hunger = clampf(float(pdata.get("hunger", 100.0)), 0.0, player.stats.config.max_hunger)
	player.stats.hydration = clampf(float(pdata.get("hydration", 100.0)), 0.0, player.stats.config.max_hydration)
	player.stats.stats_changed.emit()

	var flags: Dictionary = data.get("flags", {})
	player.explored = bool(flags.get("explored", true))
	player.statue_inspected = bool(flags.get("statue_inspected", false))
	player.cave_clue_inspected = bool(flags.get("cave_clue_inspected", false))
	player.crafting_unlocked = bool(flags.get("crafting_unlocked", false))
	player.first_tool_crafted = bool(flags.get("first_tool_crafted", false))
	player.shelter_built = bool(flags.get("shelter_built", false))
	player.first_night_survived = bool(flags.get("first_night_survived", false))
	player.day_count = int(flags.get("day_count", 1))
	player.clock.restore(flags)
	player.narrator.reset()
	for v_id: Variant in flags.get("played_voices", []):
		player.narrator.played_voices.append(str(v_id))

	player._cancel_placement()
	player.feedback.reset()
	player.head.position = Vector3.UP * player.eye_height
	player.narrator.load_wait = 2.5
	player.hud.craft_panel.discovered_recipes.assign(data.get("discovered_recipes", []))
	player.inspection = -1
	player.camera.fov = SettingsManager.fov
	player.hud.reset()
	player.hud.restore_hints(flags)
	player.score.reset()
	player.inventory.deserialize(data.get("inventory", {}))
	if player.inventory.has_item("revival_poultice"):
		player.hud.equipment("Revival Poultice")
	elif player.inventory.has_item("wood_vessel"):
		player.hud.equipment("Wood Vessel")
	elif player.tool_rig.is_equipped():
		player.hud.equipment("Stone Hatchet",true)

	# Restore pickups & choppable trees & loose logs
	var col_set := {}
	for idx_v: Variant in data.get("collected_pickups", []):
		col_set[int(idx_v)] = true
	for i: int in player.trail.pickups.size():
		var target: Interactable = player.trail.pickups[i]
		var taken: bool = col_set.has(i)
		target.enabled = not taken
		target.collision_layer = 0 if taken else 2
		target.get_parent().visible = not taken

	player.trail.reset_dynamic_world()
	for idx_v: Variant in data.get("felled_trees", []):
		var ti: int = int(idx_v)
		if ti >= 0 and ti < player.trail.choppables.size():
			player.trail.choppables[ti].set_felled_immediately()

	for log_arr: Variant in data.get("loose_logs", []):
		if log_arr is Array and (log_arr as Array).size() == 3:
			var lp := Vector3(float(log_arr[0]), float(log_arr[1]), float(log_arr[2]))
			player.trail.spawn_wood_log(lp)

	# Restore placed campfires and shelters
	player.clear_structures()
	for st_dict: Variant in data.get("structures", []):
		if not st_dict is Dictionary:
			continue
		var sd: Dictionary = st_dict
		var sp_arr: Array = sd.get("pos", [])
		if sp_arr.size() != 3:
			continue
		var spos := Vector3(float(sp_arr[0]), float(sp_arr[1]), float(sp_arr[2]))
		var syaw: float = float(sd.get("rot_y", 0.0))
		var skind: String = str(sd.get("kind", ""))
		if skind == "campfire":
			var cf: Node3D = player.spawn_campfire_at(spos, syaw)
			if bool(sd.get("lit", false)):
				cf.ignite_silent()
		elif skind == "shelter":
			player.spawn_shelter_at(spos, syaw)

	player.haven.restore(data.get("haven", {}), bool(flags.get("haven_founded", false)))
	player.haven.cold_tick(0.0)
	player.sync_cursor()
	root.valley.update_atmosphere(player.dusk_progress,player.morning_tint)
	root.valley.update_lod(player.global_position)
	return true
