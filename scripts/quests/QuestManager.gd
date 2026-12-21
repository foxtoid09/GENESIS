extends Node
## Autoload managing Chapter Quests, objectives, completions, rewards, and persistent journal state.

signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String, title: String)

var _defs: Dictionary = {}
var active_quests: Dictionary = {} # quest_id -> {"objectives": Array[Dictionary]}
var completed_quests: Array[String] = []
var tracked_quest_id: String = ""

var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.stream = load("res://assets/audio/quest_complete.wav")
	add_child(_sfx_player)
	_register_chapter1_quests()


func reset_for_new_game() -> void:
	active_quests.clear()
	completed_quests.clear()
	tracked_quest_id = ""
	start_quest("q01_awakening")


func _register_chapter1_quests() -> void:
	_defs.clear()
	_reg("q01_awakening", "Sequence A/B: Containment Breach", "Inspect Terminal 04, restore Auxiliary Airlock Power in the alcove, and escape Vault 04.", false, 60, [{"item_id": "ration_pack", "qty": 1}], "q02_into_overgrowth", [
		{"id": "term", "desc": "Inspect Containment Terminal 04", "type": "interact", "target": "vault04_boot", "required": 1, "current": 0, "optional": false},
		{"id": "fuse", "desc": "Recover Auxiliary Power Fuse from observation alcove", "type": "collect", "target": "vault_power_fuse", "required": 1, "current": 0, "optional": false},
		{"id": "door", "desc": "Open Vault 04 Airlock Door", "type": "interact", "target": "airlock_open", "required": 1, "current": 0, "optional": false},
	])

	_reg("q02_into_overgrowth", "Sequence C/D: Echoes in the Ruins", "Locate the Overgrowth Relay Ruins across the bridge and trigger an Echo ([Q]/[E]) to recover the Cipher Core.", false, 80, [{"item_id": "medkit_basic", "qty": 1}], "q03_find_haven", [
		{"id": "ruins", "desc": "Reach the Overgrowth Monolith Ruins", "type": "location", "target": "loc_monolith_ruins", "required": 1, "current": 0, "optional": false},
		{"id": "echo", "desc": "Activate the Relay Echo Reconstruction", "type": "interact", "target": "echo_relay_01", "required": 1, "current": 0, "optional": false},
		{"id": "core", "desc": "Unlock the Relay Cache & take Echo Cipher Core", "type": "collect", "target": "echo_cipher_core", "required": 1, "current": 0, "optional": false},
	])

	_reg("q03_find_haven", "Sequence E: Sanctuary at Haven", "Follow the lantern-lit eastern trail beyond the Observation Pad to reach Haven settlement and speak with Elias.", false, 70, [{"item_id": "ammo_9mm", "qty": 8}], "q04_sleeping_giant", [
		{"id": "haven_loc", "desc": "Discover Haven Settlement", "type": "location", "target": "loc_haven", "required": 1, "current": 0, "optional": false},
		{"id": "talk_elias", "desc": "Speak with Elias in Haven", "type": "talk", "target": "npc_elias", "required": 1, "current": 0, "optional": false},
		{"id": "talk_lyra", "desc": "Speak with Lyra about The Halo (Optional)", "type": "talk", "target": "npc_lyra", "required": 1, "current": 0, "optional": true},
	])

	_reg("q04_sleeping_giant", "Sequence F: The Sleeping Giant", "Ascend to the northern Halo Observation Station, bypass its Sentinel defenders, and access the Genesis Operator Terminal.", false, 120, [{"item_id": "genesis_fragment", "qty": 2}], "q05_halo_horizon", [
		{"id": "obs_loc", "desc": "Reach Halo Observation Station", "type": "location", "target": "loc_halo_station", "required": 1, "current": 0, "optional": false},
		{"id": "obs_term", "desc": "Access the Genesis Operator Terminal", "type": "interact", "target": "halo_operator_term", "required": 1, "current": 0, "optional": false},
	])

	_reg("q05_halo_horizon", "Chapter II Lead: Investigate the Halo", "Identity G-017 confirmed. Prepare supplies at Haven and prepare to breach the Halo approach.", false, 0, [], "", [
		{"id": "prep", "desc": "Investigate the Halo Megastructure (Next Chapter)", "type": "location", "target": "chapter_end_placeholder", "required": 1, "current": 0, "optional": false},
	])

	_reg("q_side_nara", "Nara's Bio-Survey", "Collect 2 Bio-Synthetic Samples from Overgrowth flora caches or Striders and return them to Nara in Haven.", true, 65, [{"item_id": "medkit_basic", "qty": 2}, {"item_id": "water_purified", "qty": 1}], "", [
		{"id": "samples", "desc": "Gather Bio-Synthetic Samples (0/2)", "type": "collect", "target": "bio_sample", "required": 2, "current": 0, "optional": false},
		{"id": "turnin_nara", "desc": "Deliver samples to Nara in Haven", "type": "talk", "target": "npc_nara", "required": 1, "current": 0, "optional": false},
	])


func _reg(qid: String, title: String, desc: String, opt: bool, xp: int, items: Array[Dictionary], next_id: String, objs: Array[Dictionary]) -> void:
	var d := QuestDef.new()
	d.id = qid
	d.title = title
	d.description = desc
	d.is_optional = opt
	d.reward_xp = xp
	d.reward_items = items
	d.next_quest_id = next_id
	d.objectives = objs
	_defs[qid] = d


func start_quest(qid: String) -> void:
	if not _defs.has(qid) or active_quests.has(qid) or completed_quests.has(qid):
		return
	var d := _defs[qid] as QuestDef
	var obj_copy: Array[Dictionary] = []
	for o in d.objectives:
		obj_copy.append(o.duplicate())
	active_quests[qid] = {"objectives": obj_copy}
	if tracked_quest_id == "" or not d.is_optional:
		tracked_quest_id = qid
	quest_updated.emit(qid)


func report_event(ev_type: String, target: String, amount: int = 1) -> void:
	for qid in active_quests.keys():
		var objs: Array = active_quests[qid]["objectives"]
		var dirty := false
		var all_required_done := true
		for o in objs:
			if str(o["type"]) == ev_type and str(o["target"]) == target:
				if ev_type == "collect":
					o["current"] = mini(int(o["required"]), maxi(int(o["current"]), amount))
				else:
					o["current"] = mini(int(o["required"]), int(o["current"]) + amount)
				dirty = true
			if not bool(o.get("optional", false)) and int(o["current"]) < int(o["required"]):
				all_required_done = false
		if dirty:
			quest_updated.emit(qid)
		if all_required_done:
			_complete_quest(qid)


func get_def(qid: String) -> QuestDef:
	return _defs.get(qid, null) as QuestDef


func _complete_quest(qid: String) -> void:
	if not active_quests.has(qid):
		return
	var d := _defs.get(qid, null) as QuestDef
	active_quests.erase(qid)
	completed_quests.append(qid)
	if _sfx_player and not is_inside_tree() == false:
		_sfx_player.play()

	var player := get_tree().get_first_node_in_group("player")
	if player and d:
		var stats := player.get_node_or_null("PlayerStats") as PlayerStats
		var inv := player.get_node_or_null("Inventory") as InventoryComponent
		if stats:
			stats.grant_xp(d.reward_xp)
		if inv:
			for rw in d.reward_items:
				inv.add_item(str(rw["item_id"]), int(rw["qty"]))

	if d:
		quest_completed.emit(qid, d.title)
		GameState.record_toast("QUEST COMPLETE: %s (+%d XP)" % [d.title, d.reward_xp])
		if d.next_quest_id != "":
			start_quest(d.next_quest_id)
	if tracked_quest_id == qid:
		tracked_quest_id = active_quests.keys()[0] if not active_quests.is_empty() else ""
	quest_updated.emit(qid)


func get_active_objective_text() -> String:
	var qid := tracked_quest_id
	if qid == "" or not active_quests.has(qid):
		if active_quests.is_empty():
			return ""
		qid = str(active_quests.keys()[0])
	var objs: Array = active_quests[qid]["objectives"]
	for o in objs:
		if not bool(o.get("optional", false)) and int(o["current"]) < int(o["required"]):
			return str(o["desc"])
	return str(objs[0]["desc"]) if not objs.is_empty() else ""


func serialize() -> Dictionary:
	return {
		"active": active_quests.duplicate(true),
		"completed": completed_quests.duplicate(),
		"tracked": tracked_quest_id,
	}


func deserialize(data: Dictionary) -> void:
	active_quests = (data.get("active", {}) as Dictionary).duplicate(true)
	completed_quests.assign(data.get("completed", []))
	tracked_quest_id = str(data.get("tracked", ""))
	if active_quests.is_empty() and completed_quests.is_empty():
		start_quest("q01_awakening")
	quest_updated.emit(tracked_quest_id)
