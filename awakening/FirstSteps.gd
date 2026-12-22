extends PlayerController

const FieldHudScript := preload("res://awakening/FieldHud.gd")
const ToolRigScript := preload("res://awakening/ToolRig.gd")
const PrimitiveCampfireScript := preload("res://awakening/PrimitiveCampfire.gd")

var hud := FieldHudScript.new()
var trail := preload("res://awakening/DiscoveryTrail.gd").new()
var tool_rig: Node3D = null
var active: bool = false
var explored: bool = false
var exhausted: bool = false
var journal_unlocked: bool = false
var statue_inspected: bool = false
var cave_clue_inspected: bool = false
var crafting_unlocked: bool = false
var first_tool_crafted: bool = false
var dusk_progress: float = 0.0
var elapsed_walk: float = 0
var move_hint: float = 0
var inspection: float = -1
var journal_hint: float = 0
var craft_hint: float = 0
var breath := AudioStreamPlayer.new()
var chord := AudioStreamPlayer.new()
var drip_sfx := AudioStreamPlayer.new()
var focus_delay: float = 0
var surface: String = ""
var campfires: Array[Node3D] = []

var _placing_campfire: bool = false
var _pending_place_recipe: RecipeDef = null
var _ghost_campfire: Node3D = null
var _ghost_mat := StandardMaterial3D.new()
var _ghost_pos: Vector3 = Vector3.ZERO
var _ghost_valid: bool = false
var _looking_at_tree: bool = false

var _chop_query := PhysicsRayQueryParameters3D.new()
var _ground_query := PhysicsRayQueryParameters3D.new()

var tracks := {
	"stone": preload("res://awakening/step_stone.wav"),
	"grass": preload("res://awakening/step_grass.wav"),
	"water": preload("res://awakening/step_water.wav"),
}


func _ready() -> void:
	add_to_group("player")
	add_child(hud)
	add_child(breath)
	add_child(chord)
	add_child(drip_sfx)
	breath.stream = preload("res://awakening/breath.wav")
	breath.volume_db = -12
	chord.stream = preload("res://awakening/remembrance.wav")
	chord.volume_db = -10
	drip_sfx.stream = preload("res://awakening/drip.wav")
	drip_sfx.volume_db = -6

	tool_rig = ToolRigScript.new()
	camera.add_child(tool_rig)
	tool_rig.strike_peak.connect(_on_hatchet_strike)

	inventory.weapon_equipped.connect(func(wid: String) -> void:
		tool_rig.set_equipped(wid == "stone_hatchet")
	)
	hud.craft_requested.connect(_on_craft_requested)

	interaction_ray.add_exception(self)
	_chop_query.collision_mask = 1
	_chop_query.exclude = [get_rid()]
	_ground_query.collision_mask = 1
	_ground_query.exclude = [get_rid()]

	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	jump_cost = 19
	sprint_speed = 6.1
	stats.config.hunger_decay_per_sec = 0
	stats.config.hydration_decay_per_sec = 0
	stats.config.stamina_regen_delay = 1.1
	stats.config.stamina_regen_per_sec = 15
	stats.config.sprint_stamina_cost_per_sec = 18
	stats.damaged.connect(func(_amount: float, _source: String) -> void:
		hud.hp_time = 4
		if inventory.has_item("wild_berries"):
			hud.receipt.text = "B  ·  Eat wild berries"
			hud.notice_time = 3.4
		_damage_shake = .13
	)
	stats.died.connect(_respawn.call_deferred)
	get_parent().add_child.call_deferred(trail)
	trail.player = self
	trail.valley = get_node("../Valley")


func _respawn() -> void:
	stats.respawn()
	position = Vector3(0, trail.valley.ground(0, -2) + .1, -2)
	velocity = Vector3.ZERO
	_last_air_vy = 0


func suspend() -> void:
	active = false
	_cancel_campfire_placement()
	head.position = Vector3.ZERO
	head.rotation = Vector3.ZERO
	hud.hide()
	hud.reset()
	footstep_player.stop()
	chord.stop()
	breath.stop()
	drip_sfx.stop()
	trail.visible = false
	inspection = -1
	move_hint = 0
	journal_hint = 0
	craft_hint = 0
	statue_inspected = false
	cave_clue_inspected = false
	journal_unlocked = false
	crafting_unlocked = false
	first_tool_crafted = false
	dusk_progress = 0.0
	_is_sprint_toggled = false
	_current_target = null
	_last_air_vy = 0
	inventory.clear_all()
	tool_rig.set_equipped(false)
	for cf: Node3D in campfires:
		if is_instance_valid(cf):
			cf.queue_free()
	campfires.clear()


func begin_walk() -> void:
	_pitch = camera.rotation.x
	head.rotation.x = _pitch
	head.position.y = camera.position.y
	camera.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	active = true
	trail.show()
	hud.show()
	_step_distance = 0
	interaction_ray.force_raycast_update()


func is_ui_open() -> bool:
	return hud.book.visible or hud.craft_panel.visible


func close_book() -> bool:
	if not hud.book.visible:
		return false
	hud.book.hide()
	return true


func handle_escape() -> bool:
	if _placing_campfire:
		_cancel_campfire_placement()
		return true
	if hud.craft_panel.visible:
		_close_crafting()
		return true
	return close_book()


func _open_crafting() -> void:
	if hud.book.visible:
		hud.book.hide()
	if _placing_campfire:
		_cancel_campfire_placement()
	hud.refresh_crafting(inventory)
	hud.craft_panel.show()
	hud.hint.modulate.a = 0
	hud.action.modulate.a = 0
	hud.dot.modulate.a = 0
	hud.thought_time = 0
	hud.thought.modulate.a = 0
	craft_hint = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_crafting() -> void:
	hud.craft_panel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return

	if event.is_action_pressed("journal") and journal_unlocked and (hud.book.visible or (is_on_floor() and not hud.craft_panel.visible)):
		if hud.book.visible:
			hud.book.hide()
		else:
			if _placing_campfire:
				_cancel_campfire_placement()
			hud.book.show()
			hud.hint.modulate.a = 0
			hud.action.modulate.a = 0
			hud.dot.modulate.a = 0
			hud.receipt.modulate.a = 0
			focus_delay = 0
			journal_hint = 0
		return

	if hud.book.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_LEFT, KEY_A]:
				hud.turn_page(-1)
			elif event.keycode in [KEY_RIGHT, KEY_D]:
				hud.turn_page(1)
		return

	if explored and crafting_unlocked and inspection < 0:
		var craft_toggle: bool = event.is_action_pressed("inventory") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C)
		if craft_toggle:
			if hud.craft_panel.visible:
				_close_crafting()
			elif is_on_floor():
				_open_crafting()
			return

	if hud.craft_panel.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var recipes: Array[RecipeDef] = CraftingDatabase.get_primitive_recipes()
			if event.keycode == KEY_1 and recipes.size() >= 1:
				_on_craft_requested(recipes[0])
			elif event.keycode == KEY_2 and recipes.size() >= 2:
				_on_craft_requested(recipes[1])
		return

	if inspection >= 0:
		return

	if event is InputEventMouseMotion or (explored and event.is_action_pressed("sprint")):
		super._unhandled_input(event)
	if not explored:
		return

	if _placing_campfire:
		if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_confirm_campfire_placement()
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_campfire_placement()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			if stats.health < stats.max_health and inventory.use_item_by_id("wild_berries", stats):
				hud.hp_time = 4
				hud.receipt.text = "Ate wild berries"
				hud.notice_time = 2
		elif event.is_action_pressed("hotbar_1"):
			inventory.activate_hotbar(0, stats)

	if event.is_action_pressed("interact"):
		interaction_ray.force_raycast_update()
		_update_interaction_ray()
		if _current_target:
			_current_target.trigger_interact(self)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		interaction_ray.force_raycast_update()
		_update_interaction_ray()
		if _current_target:
			_current_target.trigger_interact(self)
		elif tool_rig.is_equipped() and not exhausted and stats.stamina >= 4.0:
			if tool_rig.try_swing():
				stats.consume_stamina(8.0)


func collect(id: String, target: Interactable) -> void:
	if not inventory.exchange({}, {id: 1}):
		return
	target.enabled = false
	target.collision_layer = 0
	target.get_parent().hide()
	hud.receipt.text = "+ " + ("Flint Stone" if id == "flint" else ItemDatabase.get_item(id).display_name)
	if id == "wild_berries":
		hud.receipt.text += "     ·     B  Eat when hurt"
	hud.notice_time = 3.8
	hud.receipt.modulate.a = 0
	_check_crafting_unlock()
	if hud.craft_panel.visible:
		hud.refresh_crafting(inventory)


func _check_crafting_unlock(from_clue: bool = false) -> void:
	if crafting_unlocked:
		return
	var has_set: bool = inventory.has_item("flint") and inventory.has_item("dry_stick") and inventory.has_item("vine")
	if has_set or from_clue:
		crafting_unlocked = true
		craft_hint = 5.5


func inspect() -> void:
	if not active or inspection >= 0:
		return
	if statue_inspected:
		hud.unlock_journal_entry("statue")
		hud.book.show()
		return
	inspection = 0
	hud.thought.text = FieldHudScript.THOUGHT_STATUE
	sprinting = false
	_is_sprint_toggled = false
	move_hint = 0
	hud.notice_time = 0
	chord.play()


func inspect_cave_clue() -> void:
	if not active or inspection >= 0:
		return
	drip_sfx.play()
	if not cave_clue_inspected:
		cave_clue_inspected = true
		journal_unlocked = true
		hud.unlock_journal_entry("cave")
		hud.show_thought(FieldHudScript.THOUGHT_CAVE, 5.4)
		journal_hint = 6.2
		_check_crafting_unlock(true)
	else:
		hud.unlock_journal_entry("cave")
		hud.book.show()


func _on_craft_requested(recipe: RecipeDef) -> void:
	if not CraftingDatabase.can_craft(recipe, inventory, false):
		return
	if recipe.is_placeable:
		_close_crafting()
		_begin_campfire_placement(recipe)
		return
	if CraftingDatabase.craft(recipe, inventory, stats, false):
		first_tool_crafted = true
		_close_crafting()
		hud.thought_time = 0
		hud.receipt.text = "+ Stone Hatchet     ·     1  Equip  ·  LMB  Chop"
		hud.notice_time = 4.6
		hud.receipt.modulate.a = 0


func _begin_campfire_placement(recipe: RecipeDef) -> void:
	_cancel_campfire_placement()
	_placing_campfire = true
	_pending_place_recipe = recipe
	_ghost_campfire = PrimitiveCampfireScript.new()
	get_parent().add_child(_ghost_campfire)
	for m: Node in _ghost_campfire.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _ghost_mat
	for a: Node in _ghost_campfire.find_children("*", "Area3D", true, false):
		(a as Area3D).collision_layer = 0
	hud.place_hint.show()


func _cancel_campfire_placement() -> void:
	_placing_campfire = false
	_pending_place_recipe = null
	_ghost_valid = false
	if is_instance_valid(_ghost_campfire):
		_ghost_campfire.queue_free()
	_ghost_campfire = null
	hud.place_hint.hide()


func _update_campfire_placement() -> void:
	if not _placing_campfire or not is_instance_valid(_ghost_campfire):
		return
	var ahead: Vector3 = global_position - global_transform.basis.z * 2.65
	_ground_query.from = ahead + Vector3.UP * 2.2
	_ground_query.to = ahead - Vector3.UP * 3.8
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ground_query)
	_ghost_valid = false
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		var hn: Vector3 = hit["normal"]
		_ghost_pos = hp
		_ghost_campfire.position = hp
		var near_statue: bool = hp.distance_squared_to(trail.statue.global_position) < 3.5
		if hp.z < -5.2 and hp.y > 0.14 and hn.y > 0.86 and not near_statue:
			_ghost_valid = true
	else:
		_ghost_campfire.position = ahead
	_ghost_mat.albedo_color = Color(0.45, 0.88, 0.62, 0.56) if _ghost_valid else Color(0.95, 0.34, 0.24, 0.56)


func _confirm_campfire_placement() -> void:
	if not _placing_campfire or not _ghost_valid or not _pending_place_recipe:
		return
	if not inventory.exchange(_pending_place_recipe.ingredients, {}):
		_cancel_campfire_placement()
		return
	var cf: Node3D = PrimitiveCampfireScript.new()
	cf.position = _ghost_pos
	cf.setup(self)
	get_parent().add_child(cf)
	campfires.append(cf)
	first_tool_crafted = true
	_cancel_campfire_placement()
	hud.receipt.text = "+ Campfire placed     ·     E  Light"
	hud.notice_time = 4.0
	hud.receipt.modulate.a = 0
	if hud.craft_panel.visible:
		hud.refresh_crafting(inventory)


func _on_hatchet_strike() -> void:
	if not active:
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
				tree.apply_chop(global_position)
				_damage_shake = 0.04


func _study(dt: float) -> void:
	inspection += dt
	var aim: Vector3 = trail.statue.global_position + Vector3.UP * 1.32 - camera.global_position
	var weight: float = 1 - exp(-dt * 3.1)
	rotation.y = lerp_angle(rotation.y, atan2(-aim.x, -aim.z), weight)
	_pitch = lerpf(_pitch, atan2(aim.y, Vector2(aim.x, aim.z).length()), weight)
	head.rotation.x = _pitch
	var focus: float = smoothstep(0, 1.7, inspection) * (1 - smoothstep(4.6, 6, inspection))
	camera.fov = 65 - focus * (4 if SettingsManager.reduced_motion else 12)
	velocity.x = move_toward(velocity.x, 0, dt * 23)
	velocity.z = move_toward(velocity.z, 0, dt * 23)
	velocity.y -= gravity * dt
	move_and_slide()
	if inspection >= 6:
		inspection = -1
		statue_inspected = true
		journal_unlocked = true
		hud.unlock_journal_entry("statue")
		journal_hint = 5.5


func _play_footstep() -> void:
	var stream: bool = absf(position.x) < 63 and absf(position.z + 33) < 13 and position.y < .04
	surface = "water" if stream else ("stone" if position.z > -5.6 and absf(position.x) < 6 else "grass")
	footstep_player.stream = tracks[surface]
	footstep_player.pitch_scale = randf_range(.87, 1.09)
	footstep_player.volume_db = -10 if sprinting else -14
	footstep_player.play()


func _physics_process(dt: float) -> void:
	if not active:
		return
	trail.react(dt)

	# Natural slow progression toward golden sunset/dusk after crafting first tool
	var target_dusk: float = 0.80 if first_tool_crafted else 0.18
	var dusk_rate: float = 0.032 if first_tool_crafted else 0.0022
	dusk_progress = move_toward(dusk_progress, target_dusk, dt * dusk_rate)

	if is_ui_open():
		return
	if position.y < -80:
		_respawn()

	_looking_at_tree = false
	if inspection >= 0:
		_study(dt)
	else:
		var before: Vector3 = position
		mobility_enabled = explored and not exhausted
		walk_speed = 3.15 if explored else 1.84
		_handle_movement(dt)
		if position.distance_to(before) > .005 and is_on_floor():
			elapsed_walk += dt
		if not explored and position.z < -7 and (position.z <= -16 or elapsed_walk >= 16):
			explored = true
			move_hint = 5
		if sprinting or (not is_on_floor() and velocity.y > 0):
			move_hint = minf(move_hint, .95)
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
		focus_delay = focus_delay + dt if _current_target and _current_target == old else 0
		if _placing_campfire:
			_update_campfire_placement()
		tool_rig.update_motion(dt, Vector2(velocity.x, velocity.z).length(), sprinting)

	stats.tick(dt, sprinting and inspection < 0, false)

	# Warmth recovery near any lit campfire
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

	move_hint -= dt
	journal_hint -= dt
	craft_hint -= dt
	hud.tick(stats, dt)

	var focus: bool = (_current_target != null or _looking_at_tree) and inspection < 0 and journal_hint <= 0 and not _placing_campfire
	hud.fade(hud.dot, focus, dt, 7)
	if _current_target:
		hud.action.text = _current_target.prompt_text
	elif _looking_at_tree:
		hud.action.text = "LMB  ·  Chop Sapling"
	var show_action: bool = (_current_target != null and focus_delay > .56) or _looking_at_tree
	hud.fade(hud.action, focus and show_action and move_hint <= 0 and hud.notice_time <= 0 and hud.thought_time <= 0, dt, 4)

	var show_thought: bool = hud.thought_time > 0 or (inspection > .86 and inspection < 5.24)
	hud.fade(hud.thought, show_thought, dt, 1.55)

	if journal_hint > 0 and hud.thought_time <= 0:
		hud.hint.text = "J  —  Field Journal"
	elif craft_hint > 0 and hud.thought_time <= 0:
		hud.hint.text = "C  —  Craft"
	else:
		hud.hint.text = "Shift to sprint  ·  Space to jump"
	var show_hint: bool = (move_hint > 0 and hud.notice_time <= 0) or (journal_hint > 0 and hud.thought_time <= 0) or (craft_hint > 0 and hud.thought_time <= 0)
	hud.fade(hud.hint, show_hint and not _placing_campfire, dt, 1.8)
