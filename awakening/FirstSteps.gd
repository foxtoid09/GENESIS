extends PlayerController

const FieldHudScript := preload("res://awakening/FieldHud.gd")
const ToolRigScript := preload("res://awakening/ToolRig.gd")
const PrimitiveCampfireScript := preload("res://awakening/PrimitiveCampfire.gd")
const LeanToShelterScript := preload("res://awakening/LeanToShelter.gd")
const VoiceNarratorScript := preload("res://awakening/VoiceNarrator.gd")
const PauseMenuScript := preload("res://awakening/AwakeningPauseMenu.gd")

const WATER_Y := 0.0

var hud := FieldHudScript.new()
var trail := preload("res://awakening/DiscoveryTrail.gd").new()
@onready var haven: Node = trail.haven
var narrator := VoiceNarratorScript.new()
var pause_menu := PauseMenuScript.new()
var tool_rig: Node3D = null

var active: bool = false
var explored: bool = false
var exhausted: bool = false
var statue_inspected: bool = false
var cave_clue_inspected: bool = false
var crafting_unlocked: bool = false
var first_tool_crafted: bool = false
var shelter_built: bool = false
var first_night_survived: bool = false
var day_count: int = 1
var clock := preload("res://awakening/ValleyClock.gd").new()
var dusk_progress: float:
	get: return clock.dusk()
var morning_tint: float:
	get: return clock.morning()
var elapsed_walk: float = 0
var feedback := preload("res://awakening/StepFeedback.gd").new()
var eye_height: float = 1.65
var craft_closing: bool = false
var crafting: bool:
	get: return hud.craft_panel.visible and not craft_closing
var control_time: float = 0.0
var grass_time: float = -1.0
var inspection: float = -1

var is_wading: bool = false
var is_swimming: bool = false
var is_underwater: bool = false
var water_depth: float = 0.0

var breath := AudioStreamPlayer.new()
const Motion := preload("res://awakening/MenuMotion.gd")
var score := preload("res://awakening/ValleyScore.gd").new()
var drip_sfx := AudioStreamPlayer.new()
var water_sfx := AudioStreamPlayer.new()
var sleep_sfx := AudioStreamPlayer.new()

var focus_delay: float = 0
var surface: String = ""
var campfires: Array[Node3D] = []
var shelters: Array[Node3D] = []

var _placing_kind: String = ""
var _pending_place_recipe: RecipeDef = null
var _ghost_node: Node3D = null
var _ghost_mat := StandardMaterial3D.new()
var _ghost_pos: Vector3 = Vector3.ZERO
var _ghost_valid: bool = false
var _looking_at_tree: bool = false
var _looking_at_water: bool = false
var _statue_voice_played: bool = false
var _is_resting: bool = false

var _chop_query := PhysicsRayQueryParameters3D.new()
var _ground_query := PhysicsRayQueryParameters3D.new()
var _ripple_pool: Array[Dictionary] = []
var _ripple_idx: int = 0
var _ripple_cd: float = 0.0
var _swim_sfx_cd: float = 0.0
var _swim_bob_t: float = 0.0

var tracks := {
	"stone": preload("res://awakening/step_stone.wav"),
	"grass": preload("res://awakening/step_grass.wav"),
	"water": preload("res://awakening/step_water.wav"),
}
var _sfx_swim: AudioStream = preload("res://awakening/swim_stroke.wav")
var _sfx_submerge: AudioStream = preload("res://awakening/submerge.wav")
var _sfx_resurface: AudioStream = preload("res://awakening/resurface.wav")
var _sfx_drink: AudioStream = preload("res://awakening/water_drink.wav")
var _sfx_night_dawn: AudioStream = preload("res://awakening/night_dawn.wav")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("player")
	add_child(hud)
	add_child(narrator)
	add_child(pause_menu)
	add_child(breath)
	add_child(score)
	add_child(drip_sfx)
	add_child(water_sfx)
	add_child(sleep_sfx)

	breath.stream = preload("res://awakening/breath.wav")
	breath.volume_db = -12
	for sound: AudioStreamPlayer in [footstep_player,breath,drip_sfx,water_sfx,sleep_sfx]:
		sound.bus = "SFX"
	SettingsManager.settings_changed.connect(_on_settings_changed)
	drip_sfx.stream = preload("res://awakening/drip.wav")
	drip_sfx.volume_db = -6
	water_sfx.volume_db = -6
	sleep_sfx.stream = _sfx_night_dawn
	sleep_sfx.volume_db = -5

	tool_rig = ToolRigScript.new()
	camera.add_child(tool_rig)
	tool_rig.strike_peak.connect(_on_hatchet_strike)

	inventory.weapon_equipped.connect(func(wid: String) -> void:
		tool_rig.set_equipped(wid == "stone_hatchet")
	)
	hud.craft_requested.connect(_on_craft_requested)

	pause_menu.resumed.connect(func() -> void: toggle_pause(false))
	pause_menu.save_slot_selected.connect(_on_pause_save)
	pause_menu.load_slot_selected.connect(_on_pause_load)
	pause_menu.new_awakening_requested.connect(_on_new_awakening)
	pause_menu.quit_requested.connect(func() -> void:
		get_tree().paused = false
		GameState.return_to_main_menu()
	)

	interaction_ray.add_exception(self)
	_chop_query.collision_mask = 1
	_chop_query.exclude = [get_rid()]
	_ground_query.collision_mask = 1
	_ground_query.exclude = [get_rid()]

	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	add_child(feedback)
	feedback.setup(self, interaction_ray)
	accel_ground = 24.0
	brake_ground = 34.0
	accel_air = 7.8
	jump_cost = 19
	sprint_speed = 6.1
	stats.config.hunger_decay_per_sec = 0.04
	stats.config.hydration_decay_per_sec = 0.05
	stats.config.stamina_regen_delay = 1.1
	stats.config.stamina_regen_per_sec = 15
	stats.config.sprint_stamina_cost_per_sec = 18
	stats.damaged.connect(func(_amount: float, _source: String) -> void:
		hud.hp_time = 4
		hud.suggest("berries")
		_damage_shake = .13
	)
	stats.died.connect(_respawn.call_deferred)
	get_parent().add_child.call_deferred(trail)
	trail.player = self
	trail.valley = get_node("../Valley")
	_init_ripple_pool.call_deferred()


func _init_ripple_pool() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.29
	torus.rings = 14
	torus.ring_segments = 4
	for _i: int in 4:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.76, 0.88, 0.85, 0.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		get_parent().add_child(ring)
		_ripple_pool.append({"node": ring, "mat": mat, "age": 99.0})


func _spawn_ripple(pos: Vector3) -> void:
	if _ripple_pool.is_empty():
		return
	var entry: Dictionary = _ripple_pool[_ripple_idx]
	_ripple_idx = (_ripple_idx + 1) % _ripple_pool.size()
	var ring: MeshInstance3D = entry["node"]
	ring.global_position = Vector3(pos.x, WATER_Y + 0.025, pos.z)
	ring.scale = Vector3(0.45, 0.25, 0.45)
	ring.visible = true
	entry["age"] = 0.0


func _update_ripples(dt: float) -> void:
	for entry: Dictionary in _ripple_pool:
		var age: float = float(entry["age"])
		var ring: MeshInstance3D = entry["node"]
		if not ring.visible:
			continue
		age += dt
		entry["age"] = age
		if age >= 0.85:
			ring.visible = false
			continue
		var t: float = age / 0.85
		var sc: float = lerpf(0.45, 2.35, t)
		ring.scale = Vector3(sc, 0.25, sc)
		var mat: StandardMaterial3D = entry["mat"]
		mat.albedo_color.a = (1.0 - t) * 0.42


func _respawn() -> void:
	stats.respawn()
	position = Vector3(0, trail.valley.ground(0, -2) + .1, -2)
	velocity = Vector3.ZERO
	_last_air_vy = 0


func suspend() -> void:
	active = false
	haven.restore({}, false)
	_cancel_placement()
	get_tree().paused = false
	pause_menu.hide()
	head.position = Vector3.ZERO
	head.rotation = Vector3.ZERO
	hud.hide()
	hud.reset()
	narrator.reset()
	footstep_player.stop()
	score.reset()
	breath.stop()
	drip_sfx.stop()
	water_sfx.stop()
	sleep_sfx.stop()
	trail.visible = false
	inspection = -1
	control_time = 0
	grass_time = -1
	hud.clear_hints()
	feedback.reset()
	statue_inspected = false
	cave_clue_inspected = false
	crafting_unlocked = false
	first_tool_crafted = false
	shelter_built = false
	first_night_survived = false
	_statue_voice_played = false
	_is_resting = false
	day_count = 1
	clock.reset(false)
	explored = false
	elapsed_walk = 0.0
	exhausted = false
	if trail.is_inside_tree():
		for item: Interactable in trail.pickups:
			item.enabled = true
			item.collision_layer = 2
			item.get_parent().show()
		trail.reset_dynamic_world()
	is_wading = false
	is_swimming = false
	if is_underwater:
		is_underwater = false
		if trail.valley:
			trail.valley.set_underwater(false)
	_is_sprint_toggled = false
	_current_target = null
	_last_air_vy = 0
	stats.reset_vitals()
	inventory.clear_all()
	tool_rig.set_equipped(false)
	clear_structures()


func clear_structures() -> void:
	for cf: Node3D in campfires:
		if is_instance_valid(cf):
			cf.queue_free()
	campfires.clear()
	for sh: Node3D in shelters:
		if is_instance_valid(sh):
			sh.queue_free()
	shelters.clear()


func begin_walk() -> void:
	_pitch = camera.rotation.x
	head.rotation.x = _pitch
	eye_height = camera.position.y
	head.position.y = eye_height
	camera.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.fov = SettingsManager.fov
	active = true
	trail.show()
	hud.show()
	_step_distance = 0
	interaction_ray.force_raycast_update()


func is_ui_open() -> bool:
	return crafting or (pause_menu.visible and not pause_menu.closing) or (haven != null and haven.busy())


func handle_escape() -> bool:
	if haven.busy():
		return true
	if pause_menu.visible and not pause_menu.closing:
		toggle_pause(false)
		return true
	if _placing_kind != "":
		_cancel_placement()
		return true
	if crafting:
		_close_crafting()
		return true
	return false


func wants_capture() -> bool:
	return not get_tree().paused and not is_ui_open()


func _can_capture_mouse() -> bool:
	return wants_capture() and not ("--no-focus" in OS.get_cmdline_user_args()) and DisplayServer.get_name() != "headless"


func sync_cursor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _can_capture_mouse():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func toggle_pause(force_state: Variant = null) -> void:
	if not active or _is_resting or haven.busy():
		return
	var next_paused: bool = (not get_tree().paused) if force_state == null else bool(force_state)
	if next_paused:
		Motion.fade(hud.root,false,.1)
		pause_menu.open_menu()
		get_tree().paused = true
	else:
		Motion.fade(hud.root,true,.14)
		pause_menu.close_menu()
		get_tree().paused = false
		sync_cursor()


func _on_pause_save(slot_name: String) -> void:
	if GenesisSave.save_game(get_parent(), slot_name):
		hud.receipt.text = "Saved"
		hud.notice_time = 2.6
		hud.receipt.modulate.a = 0


func _on_pause_load(slot_name: String) -> void:
	var data: Dictionary = GenesisSave.load_data(slot_name)
	if not data.is_empty() and GenesisSave.apply_loaded_state(get_parent(), data):
		toggle_pause(false)
		hud.receipt.text = "Loaded"
		hud.notice_time = 2.6
		hud.receipt.modulate.a = 0


func _on_new_awakening() -> void:
	toggle_pause(false)
	get_parent().replay()


func _open_crafting() -> void:
	if _placing_kind != "":
		_cancel_placement()
	hud.refresh_crafting(inventory, haven.near_fire(), haven.selected == "kael")
	craft_closing = false
	Motion.fade(hud.craft_panel,true)
	Motion.play(self,"open")
	hud.hint.modulate.a = 0
	hud.dot.modulate.a = 0
	hud.thought_time = 0
	hud.thought.modulate.a = 0
	hud.complete("craft")
	sync_cursor()


func _close_crafting() -> void:
	craft_closing = true
	Motion.fade(hud.craft_panel,false,.10)
	Motion.play(self,"close")
	sync_cursor()


func _unhandled_input(event: InputEvent) -> void:
	if not active or get_tree().paused or _is_resting or haven.busy():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5 and explored:
			if GenesisSave.save_game(get_parent(), "slot_0"):
				hud.receipt.text = "Quick Saved"
				hud.notice_time = 2.4
				hud.receipt.modulate.a = 0
			return
		elif event.keycode == KEY_F9 and explored:
			var slot: String = "slot_0" if GenesisSave.has_exact_save("slot_0") else GenesisSave.get_latest_slot()
			if slot != "":
				var data: Dictionary = GenesisSave.load_data(slot)
				if not data.is_empty() and GenesisSave.apply_loaded_state(get_parent(), data):
					hud.receipt.text = "Quick Loaded"
					hud.notice_time = 2.4
					hud.receipt.modulate.a = 0
			return

	if event.is_action_pressed("remember") and not is_ui_open() and inspection < 0:
		if inventory.has_item("revival_poultice"):
			hud.equipment("Revival Poultice")
		elif inventory.has_item("wood_vessel"):
			hud.equipment("Wood Vessel")
		elif tool_rig.is_equipped():
			hud.equipment("Stone Hatchet",true)
		hud.complete("recall")
		hud.remember(_goal())
		return

	if explored and crafting_unlocked and inspection < 0:
		var craft_toggle: bool = event.is_action_pressed("inventory") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C)
		if craft_toggle:
			if crafting:
				_close_crafting()
			elif is_on_floor() or is_wading:
				_open_crafting()
			return

	if crafting:
		if event is InputEventKey and event.pressed and not event.echo:
			var recipes: Array[RecipeDef] = CraftingDatabase.get_primitive_recipes()
			var index: int = event.keycode - KEY_1
			if index >= 0 and index < recipes.size():
				_on_craft_requested(recipes[index])
		return

	if inspection >= 0:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: Vector2 = event.screen_relative * SettingsManager.mouse_sensitivity
		rotate_y(-motion.x)
		_pitch = clampf(_pitch + motion.y * (1 if SettingsManager.invert_y else -1), deg_to_rad(-86), deg_to_rad(86))
		head.rotation.x = _pitch
		return
	if explored and event.is_action_pressed("sprint"):
		super._unhandled_input(event)
	if not explored:
		return

	if _placing_kind != "":
		if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_confirm_placement()
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_placement()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			if (stats.health < stats.max_health or stats.hunger < stats.config.max_hunger) and inventory.use_item_by_id("wild_berries", stats):
				hud.hp_time = 4
				hud.hunger_time = 3.5
				hud.complete("berries")
				hud.receipt.text = "Ate wild berries"
				hud.notice_time = 2.4
		elif event.is_action_pressed("hotbar_1"):
			if tool_rig.is_equipped():
				hud.equipment("Stone Hatchet",true)
			else:
				inventory.equip_weapon("stone_hatchet")
				if tool_rig.is_equipped():
					Motion.play(self,"grip")
					hud.equipment("Stone Hatchet",true)

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and _current_target:
		haven.inspect_alternate(_current_target)
		return
	if event.is_action_pressed("interact"):
		interaction_ray.force_raycast_update()
		_update_interaction_ray()
		if _current_target:
			_current_target.trigger_interact(self)
		elif _looking_at_water:
			_drink_river_water()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		interaction_ray.force_raycast_update()
		_update_interaction_ray()
		if _current_target:
			if _current_target.prompt_text == "E — Apply Revival Poultice":
				haven.inspect_alternate(_current_target)
			else:
				_current_target.trigger_interact(self)
		elif tool_rig.is_equipped() and not exhausted and stats.stamina >= 4.0:
			if tool_rig.try_swing():
				stats.consume_stamina(8.0)


func _drink_river_water() -> void:
	stats.hydration = minf(stats.config.max_hydration, stats.hydration + 32.0)
	stats.stats_changed.emit()
	hud.thirst_time = 3.5
	hud.receipt.text = "+ Drank river water"
	hud.notice_time = 2.6
	hud.receipt.modulate.a = 0
	water_sfx.stream = _sfx_drink
	water_sfx.play()
	_spawn_ripple(global_position - global_transform.basis.z * 1.1)


func collect(id: String, target: Interactable) -> void:
	var double_yield: bool = id == "wild_berries" and haven.selected == "mira" and target.global_position.distance_to(haven.camp) <= 10
	if not inventory.exchange({}, {id: 2 if double_yield else 1}):
		return
	feedback.pickup()
	hud.complete("gather")
	target.enabled = false
	target.collision_layer = 0
	target.get_parent().hide()
	hud.receipt.text = "+ " + ("Flint Stone" if id == "flint" else ItemDatabase.get_item(id).display_name)
	if id == "wild_berries":
		hud.suggest("berries")
		hud.receipt.text += " ×2" if double_yield else ""
	hud.notice_time = 3.8
	hud.receipt.modulate.a = 0
	_check_crafting_unlock()
	if crafting:
		hud.refresh_crafting(inventory, haven.near_fire(), haven.selected == "kael")


func _check_crafting_unlock(from_clue: bool = false) -> void:
	if crafting_unlocked:
		return
	var has_set: bool = inventory.has_item("flint") and inventory.has_item("dry_stick") and inventory.has_item("vine")
	if has_set or from_clue:
		crafting_unlocked = true
		hud.suggest("craft")


func inspect(id: String = "mira") -> void:
	if not active or inspection >= 0 or haven.busy():
		return
	haven.inspecting = id
	if haven.seen.has(id):
		hud.remember("A plant collector with a woven pouch." if id == "mira" else "A carpenter with a well-worn tool.")
		return
	inspection = 0
	_statue_voice_played = false
	hud.thought.text = FieldHudScript.THOUGHT_STATUE
	sprinting = false
	_is_sprint_toggled = false
	hud.notice_time = 0
	score.cue("stone")


func inspect_cave_clue() -> void:
	if not active or inspection >= 0 or haven.busy():
		return
	drip_sfx.play()
	if inventory.exchange({"wood_vessel":1},{"mineral_brine":1}):
		haven.receipt("+ Mineral Brine")
		haven.sound(preload("res://awakening/pour.wav"))
		cave_clue_inspected = true
		_check_crafting_unlock(true)
		haven.autosave()
	elif not cave_clue_inspected:
		cave_clue_inspected = true
		narrator.play_line("cave", hud)
		_check_crafting_unlock(true)
		GenesisSave.save_game(get_parent(), "autosave")
	else:
		hud.remember(_goal())


func _on_craft_requested(recipe: RecipeDef) -> void:
	if haven.busy() or not crafting:
		return
	var hot: bool = haven.near_fire()
	var builder: bool = haven.selected == "kael"
	if not CraftingDatabase.can_craft(recipe, inventory, false, hot, builder):
		return
	if recipe.is_placeable:
		_close_crafting()
		_begin_placement(recipe)
		return
	if CraftingDatabase.craft(recipe, inventory, stats, false, hot, builder):
		Motion.play(self,"made")
		if recipe.output_item_id != "stone_hatchet":
			hud.equipment(recipe.display_name)
			_close_crafting()
			haven.receipt("+ " + recipe.display_name)
			if recipe.output_item_id == "revival_poultice":
				narrator.play_line("choice",hud)
				haven.sound(preload("res://awakening/spark.wav"))
			haven.autosave()
			return
		Motion.play(self,"grip")
		hud.equipment("Stone Hatchet",true)
		first_tool_crafted = true
		_close_crafting()
		hud.thought_time = 0
		hud.suggest("hatchet")
		hud.receipt.text = "+ Stone Hatchet"
		hud.notice_time = 4.6
		hud.receipt.modulate.a = 0
		GenesisSave.save_game(get_parent(), "autosave")


func _begin_placement(recipe: RecipeDef) -> void:
	_cancel_placement()
	_placing_kind = recipe.output_item_id
	_pending_place_recipe = recipe
	if _placing_kind == "timber_rack":
		_ghost_node = preload("res://awakening/TimberRack.gd").new()
		_ghost_node.build(trail,0,true)
	elif _placing_kind == "lean_to_shelter":
		_ghost_node = LeanToShelterScript.new()
	else:
		_ghost_node = PrimitiveCampfireScript.new()
	get_parent().add_child(_ghost_node)
	for m: Node in _ghost_node.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _ghost_mat
	for a: Node in _ghost_node.find_children("*", "Area3D", true, false):
		(a as Area3D).collision_layer = 0
	for sb: Node in _ghost_node.find_children("*", "StaticBody3D", true, false):
		(sb as StaticBody3D).collision_layer = 0


func _cancel_placement() -> void:
	_placing_kind = ""
	_pending_place_recipe = null
	_ghost_valid = false
	if is_instance_valid(_ghost_node):
		_ghost_node.queue_free()
	_ghost_node = null


func _update_placement() -> void:
	if _placing_kind == "" or not is_instance_valid(_ghost_node):
		return
	var dist_ahead: float = 3.25 if _placing_kind == "lean_to_shelter" else 2.65
	var ahead: Vector3 = global_position - global_transform.basis.z * dist_ahead
	_ground_query.from = ahead + Vector3.UP * 2.2
	_ground_query.to = ahead - Vector3.UP * 3.8
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ground_query)
	_ghost_valid = false
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		var hn: Vector3 = hit["normal"]
		_ghost_pos = hp
		_ghost_node.position = hp
		_ghost_node.rotation.y = rotation.y
		var near_statue: bool = hp.distance_squared_to(trail.statue.global_position) < 4.5 or hp.distance_squared_to(haven.actors.kael.home.origin) < 4.5
		if hp.z < -5.2 and hp.y > 0.14 and hn.y > 0.78 and not near_statue:
			_ghost_valid = true
	else:
		_ghost_node.position = ahead
	_ghost_mat.albedo_color = Color(0.45, 0.88, 0.62, 0.56) if _ghost_valid else Color(0.95, 0.34, 0.24, 0.56)


func _confirm_placement() -> void:
	if _placing_kind == "" or not _ghost_valid or not _pending_place_recipe:
		return
	if not inventory.exchange(_pending_place_recipe.ingredients, {}):
		_cancel_placement()
		return
	var kind: String = _placing_kind
	var pos: Vector3 = _ghost_pos
	var yaw: float = rotation.y
	_cancel_placement()
	first_tool_crafted = true
	Motion.play(self,"made")
	if kind == "timber_rack":
		haven.add_rack(pos,yaw)
		hud.receipt.text = "+ Timber Rack"
	elif kind == "lean_to_shelter":
		spawn_shelter_at(pos, yaw)
		shelter_built = true
		narrator.play_line("shelter", hud)
		hud.receipt.text = "+ Lean-To Shelter built"
	else:
		spawn_campfire_at(pos, yaw)
		hud.receipt.text = "+ Campfire placed"
	hud.notice_time = 4.2
	hud.receipt.modulate.a = 0
	if crafting:
		hud.refresh_crafting(inventory, haven.near_fire(), haven.selected == "kael")
	GenesisSave.save_game(get_parent(), "autosave")


func spawn_campfire_at(pos: Vector3, yaw: float = 0.0) -> Node3D:
	var cf: Node3D = PrimitiveCampfireScript.new()
	cf.position = pos
	cf.rotation.y = yaw
	cf.setup(self)
	cf.lit_changed.connect(func(_c: Node3D) -> void:
		narrator.play_line("campfire", hud)
		GenesisSave.save_game(get_parent(), "autosave")
	)
	get_parent().add_child(cf)
	campfires.append(cf)
	return cf


func spawn_shelter_at(pos: Vector3, yaw: float = 0.0) -> Node3D:
	var sh: Node3D = LeanToShelterScript.new()
	sh.position = pos
	sh.rotation.y = yaw
	sh.rest_requested.connect(_on_shelter_rest)
	get_parent().add_child(sh)
	shelters.append(sh)
	return sh


func _has_lit_campfire() -> bool:
	for cf: Node3D in campfires:
		if is_instance_valid(cf) and cf.is_lit:
			return true
	return false


func _on_shelter_rest(_shelter: Node3D) -> void:
	if _is_resting or not active:
		return
	if dusk_progress < 0.38 and not _has_lit_campfire():
		hud.receipt.text = "Rest when dusk falls or a campfire is lit"
		hud.notice_time = 3.2
		hud.receipt.modulate.a = 0
		return
	_rest_until_morning()


func _rest_until_morning() -> void:
	_is_resting = true
	haven.cold_tick(0)
	sprinting = false
	velocity = Vector3.ZERO
	sleep_sfx.play()
	var tw := create_tween()
	tw.tween_property(hud.fade_overlay, "color:a", 1.0, 0.75)
	await tw.finished

	stats.health = stats.max_health
	stats.stamina = stats.max_stamina
	stats.hunger = maxf(68.0, stats.hunger - 5.0)
	stats.hydration = maxf(68.0, stats.hydration - 6.0)
	stats.stats_changed.emit()

	day_count += 1
	first_night_survived = true
	clock.reset(true)
	trail.valley.update_atmosphere(0.0, morning_tint)

	var tw2 := create_tween()
	tw2.tween_property(hud.fade_overlay, "color:a", 0.0, 0.95)
	await tw2.finished
	_is_resting = false
	narrator.play_line("morning", hud)
	GenesisSave.save_game(get_parent(), "autosave")


func _on_hatchet_strike() -> void:
	if not active or haven.busy():
		return
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = -camera.global_transform.basis.z
	_chop_query.from = origin
	_chop_query.to = origin + dir * 2.85
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_chop_query)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		if col and col.has_meta("choppable_tree"):
			var tree: Node3D = col.get_meta("choppable_tree")
			if is_instance_valid(tree):
				if tree.is_felled:
					return
				hud.equipment("Stone Hatchet",true)
				feedback.impact_time = .11
				tool_rig.hitstop()
				hud.complete("hatchet")
				tree.apply_chop(global_position, 2 if haven.selected == "kael" else 1, hit.position)


func _study(dt: float) -> void:
	inspection += dt
	if not _statue_voice_played and inspection >= 0.85:
		_statue_voice_played = true
		narrator.play_line("botany" if haven.inspecting == "mira" else "timber", hud)
	var aim: Vector3 = haven.actors[haven.inspecting].global_position + Vector3.UP * (1.02 if haven.inspecting == "mira" else 1.32) - camera.global_position
	var weight: float = 1 - exp(-dt * 3.1)
	rotation.y = lerp_angle(rotation.y, atan2(-aim.x, -aim.z), weight)
	_pitch = lerpf(_pitch, atan2(aim.y, Vector2(aim.x, aim.z).length()), weight)
	head.rotation.x = _pitch
	var focus: float = smoothstep(0, 1.7, inspection) * (1 - smoothstep(4.6, 6, inspection))
	camera.fov = SettingsManager.fov - focus * (4 if SettingsManager.reduced_motion else 12)
	velocity.x = move_toward(velocity.x, 0, dt * 23)
	velocity.z = move_toward(velocity.z, 0, dt * 23)
	velocity.y -= gravity * dt
	move_and_slide()
	if inspection >= 6:
		inspection = -1
		statue_inspected = true
		hud.suggest("recall")
		haven.seen.append(haven.inspecting)
		GenesisSave.save_game(get_parent(), "autosave")


func _interaction_target() -> Interactable:
	var direct: Interactable = super._interaction_target()
	if direct or not explored or _placing_kind != "":
		return direct
	return feedback.nearby()


func _move_body(dt: float) -> void:
	feedback.try_step(self,dt)
	var airborne: bool = not is_on_floor()
	var vy: float = velocity.y
	move_and_slide()
	if airborne and is_on_floor() and vy < -3.4:
		feedback.landing = .22


func _bob_offset(speed: float) -> Vector3:
	var amplitude: float = smoothstep(.2, 3.15, speed) * lerpf(.013,.024,smoothstep(3.15,6.1,speed))
	if SettingsManager.reduced_motion:
		amplitude *= .22
	return Vector3(cos(_bob_phase*.5)*.62, sin(_bob_phase),0)*amplitude


func _on_grass() -> bool:
	return position.z <= -9.8 or absf(position.x) >= 6.0


func _play_footstep() -> void:
	var in_water: bool = is_wading or is_swimming
	surface = "water" if in_water else ("grass" if _on_grass() else "stone")
	footstep_player.stream = tracks[surface]
	footstep_player.pitch_scale = randf_range(.87, 1.09)
	footstep_player.volume_db = -10 if sprinting else -14
	footstep_player.play()
	if in_water and not is_swimming:
		_spawn_ripple(position)


func _update_water_state(dt: float) -> void:
	var in_river: bool = absf(position.x) < 62.0 and absf(position.z + 33.0) < 12.5
	water_depth = maxf(0.0, WATER_Y - position.y) if in_river else 0.0
	# Separate entry and exit depths prevent ripples and foot bob from toggling modes.
	is_swimming = water_depth > (0.71 if is_swimming else 0.91)
	is_wading = not is_swimming and water_depth > (0.025 if is_wading else 0.075)
	var eye: float = camera.global_position.y - WATER_Y
	var now_underwater: bool = in_river and eye < (0.055 if is_underwater else -0.065)
	if now_underwater != is_underwater:
		is_underwater = now_underwater
		trail.valley.set_underwater(is_underwater)
		water_sfx.stream = _sfx_submerge if is_underwater else _sfx_resurface
		water_sfx.play()
		_spawn_ripple(position)
	if is_wading or is_swimming:
		surface = "water"
		_ripple_cd -= dt
		if _ripple_cd <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.45 and position.y > -1.35:
			_ripple_cd = 0.38
			_spawn_ripple(position)


func _handle_swimming(dt: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward: Vector3 = -camera.global_basis.z if is_underwater else -global_basis.z
	var direction: Vector3 = global_basis.x * input_vec.x - forward * input_vec.y
	var sprint_want: bool = Input.is_action_pressed("sprint") and input_vec.y < -0.1 and stats.can_sprint() and not exhausted
	sprinting = sprint_want
	var speed: float = 4.65 if sprint_want else 3.05
	var target: Vector3 = direction * speed
	var current: float = (1.0 - smoothstep(1.5, 6.8, absf(position.x - 4.6))) * smoothstep(33.0, 41.0, -position.z)
	target.z += current * 0.58
	var response: float = 1.0 - exp(-7.5 * dt)
	velocity.x = lerpf(velocity.x, target.x, response)
	velocity.z = lerpf(velocity.z, target.z, response)

	_swim_bob_t += dt * 2.2
	var float_y: float = WATER_Y - 1.12 + sin(_swim_bob_t) * 0.038
	var stroke: float = Input.get_axis("crouch", "jump")
	if is_zero_approx(stroke) and is_underwater:
		stroke = direction.y
	# A damped spring supports the body. Reduce lift during a deliberate dive.
	var lift: float = (float_y - position.y) * 15.0
	if stroke < 0.0:
		lift *= 1.0 - absf(stroke)
	elif stroke > 0.0:
		stroke *= smoothstep(0.96, 1.46, water_depth)
	velocity.y += (lift + 18.0 * stroke - 7.6 * velocity.y) * dt
	# Ease up the bank before the capsule contacts it. Collision owns the final height.
	if input_vec.length_squared() > 0.01 and stroke >= 0.0:
		var ahead: Vector3 = position + Vector3(direction.x, 0, direction.z) * 0.57
		var rise: float = trail._floor(ahead.x, ahead.z).y - position.y
		if rise > 0.0:
			velocity.y = maxf(velocity.y, minf(rise * 6.0, 1.8))
	_last_air_vy = 0.0
	_was_on_floor = false
	move_and_slide()

	var horiz: float = Vector2(velocity.x, velocity.z).length()
	if horiz > 0.5:
		_swim_sfx_cd -= dt
		if _swim_sfx_cd <= 0.0:
			_swim_sfx_cd = 0.52 if sprint_want else 0.72
			water_sfx.stream = _sfx_swim
			water_sfx.pitch_scale = randf_range(0.92, 1.08)
			water_sfx.play()
			if sprint_want:
				stats.consume_stamina(6.5)


func _check_water_look() -> void:
	_looking_at_water = false
	if _current_target or _looking_at_tree or is_underwater or stats.hydration >= 98.0:
		return
	var dir: Vector3 = -camera.global_transform.basis.z
	if dir.y >= -0.12:
		return
	var origin: Vector3 = camera.global_position
	var t: float = (WATER_Y - origin.y) / dir.y
	if t <= 0.0 or t > 2.75:
		return
	var hit: Vector3 = origin + dir * t
	if absf(hit.x) < 62.0 and absf(hit.z + 33.0) < 12.5:
		_looking_at_water = true


func _stage() -> String:
	if haven.haven_founded:
		return ""
	if haven.stage() in ["choice","resin","heat"]:
		return haven.stage()
	if dusk_progress >= 0.55 and not shelter_built:
		return "nudge_dusk"
	if cave_clue_inspected and not first_tool_crafted:
		return "nudge_tools"
	if haven.stage() == "brine" and statue_inspected:
		return "brine"
	if not statue_inspected:
		return "nudge_bend"
	if not cave_clue_inspected:
		return "nudge_return"
	return ""


func _goal() -> String:
	var next: String = haven.thought()
	if not next.is_empty():
		return next
	match _stage():
		"nudge_bend": return "Something down by the river bend caught my eye."
		"nudge_return": return "How did I break free? I should check the cave where I woke up."
		"nudge_tools": return "I need a stone hatchet and a campfire."
		"nudge_dusk": return "I need a lean-to before nightfall."
	if first_night_survived:
		return "Could the cave water free the person under the roots?"
	if campfires.is_empty():
		return "I should build a campfire."
	if not _has_lit_campfire():
		return "I should light the campfire."
	if not shelter_built:
		return "I need a lean-to before nightfall."
	return "I can rest in the shelter until morning."


func _physics_process(dt: float) -> void:
	if not active or _is_resting:
		return
	trail.react(dt)
	_update_ripples(dt)

	if crafting or (pause_menu.visible and not pause_menu.closing) or haven.dialogue.visible:
		return
	if not haven.busy():
		control_time += dt
		if control_time >= 2.0 and not explored:
			hud.suggest("move")
		if stats.hunger <= 70:
			hud.suggest("berries")
		var before_clock: float = clock.seconds
		day_count += clock.advance(dt)
		if before_clock < clock.DAY and clock.seconds >= clock.DAY:
			score.cue("evening")
	haven.tick(dt)
	if haven.busy():
		feedback.highlight(null,0)
		return
	if position.y < -80:
		_respawn()

	if inspection < 0 and _placing_kind == "" and not haven.chilled:
		narrator.guide(_stage(), dt, hud)
	_update_water_state(dt)
	_looking_at_tree = false
	_looking_at_water = false
	if inspection >= 0:
		_study(dt)
	else:
		var before: Vector3 = position
		mobility_enabled = explored and not exhausted
		var drag: float = 0.78 if is_wading else 1.0
		walk_speed = (3.15 if explored else 1.65) * drag
		sprint_speed = 6.1 * drag
		if is_swimming:
			_handle_swimming(dt)
		else:
			_handle_movement(dt)
		if not explored and position.distance_to(before) > .005 and is_on_floor():
			elapsed_walk += dt
		if not explored and (_on_grass() or elapsed_walk >= 7.5):
			explored = true
			grass_time = 0
			score.cue("sun")
			hud.complete("move")
			hud.suggest("stride")
		if sprinting or (not is_on_floor() and velocity.y > 0 and Input.is_action_just_pressed("jump")):
			hud.complete("stride")
		if grass_time >= 0:
			grass_time += dt
			if grass_time >= 6 and not _current_target and not narrator.is_speaking():
				grass_time = -1
				if not statue_inspected and not cave_clue_inspected and not crafting_unlocked:
					narrator.play_line("awakening", hud)
		var old: Interactable = _current_target
		if explored:
			interaction_ray.force_raycast_update()
			_update_interaction_ray()
			if not _current_target and tool_rig.is_equipped():
				var origin: Vector3 = camera.global_position
				_chop_query.from = origin
				_chop_query.to = origin - camera.global_transform.basis.z * 2.85
				var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_chop_query)
				if not hit.is_empty() and hit["collider"] and hit["collider"].has_meta("choppable_tree"):
					_looking_at_tree = true
			_check_water_look()
		focus_delay = focus_delay + dt if _current_target and _current_target == old else 0
		if _placing_kind != "":
			_update_placement()
		tool_rig.update_motion(dt, Vector2(velocity.x, velocity.z).length(), sprinting)

	head.position = Vector3.UP * eye_height + feedback.offset(dt)
	feedback.highlight(_current_target if inspection < 0 and _placing_kind.is_empty() else null,dt)
	stats.tick(dt, sprinting and inspection < 0 and not is_swimming, false)

	for cf: Node3D in campfires:
		if is_instance_valid(cf) and cf.is_player_warm(position):
			if not sprinting and stats.stamina < stats.max_stamina:
				stats.stamina = minf(stats.max_stamina, stats.stamina + 6.5 * dt)
			if stats.health < stats.max_health:
				stats.health = minf(stats.max_health, stats.health + 2.5 * dt)
				hud.hp_time = 2.0
			break

	if stats.stamina <= 4 and not exhausted:
		stats.consume_stamina(stats.stamina)
		exhausted = true
		_is_sprint_toggled = false
		breath.play()
	elif stats.stamina >= 24:
		exhausted = false

	hud.tick(stats, dt, is_underwater)

	var focus: bool = (_current_target != null or _looking_at_tree or _looking_at_water) and inspection < 0 and _placing_kind == ""
	hud.fade(hud.dot, focus, dt, 7)
	var context: String = ""
	if focus and _current_target:
		if _current_target.has_meta("pickup") or _current_target.prompt_text.contains("Inspect"):
			hud.suggest("gather")
		if focus_delay > .16:
			context = _current_target.prompt_text
			if context == "E — Apply Revival Poultice":
				context += "   ·   RMB  Inspect"
	elif focus and _looking_at_tree:
		context = "Left Click — Chop Sapling"
	elif focus and _looking_at_water:
		context = "E — Drink River Water"
	var speaking: bool = hud.thought_time > 0 or (inspection > .86 and inspection < 5.24)
	hud.fade(hud.thought, speaking, dt, 2.8)
	var blocked: bool = inspection >= 0 or speaking or hud.thought.modulate.a > 0 or hud.memory_time > 0 or hud.memory.modulate.a > 0
	hud.present_hint(dt, context, _placing_kind, blocked)
