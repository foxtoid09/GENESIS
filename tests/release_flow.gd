extends Node
## Exercise real scene changes without retaining a reference to a freed menu.
var rendered: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not "--save-profile=qa" in OS.get_cmdline_user_args():
		get_tree().quit(2)
		return
	call_deferred("_run")


func _wait(t: float = .35) -> void:
	await get_tree().create_timer(t).timeout


func _shot(id: String) -> void:
	if rendered:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://release_"+id+".png")
	print("RELEASE ",id)


func _press(key: Key) -> void:
	for state: bool in [true,false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = state
		Input.parse_input_event(e)
		await get_tree().process_frame
	await _wait()


func _click(button: BaseButton) -> void:
	assert(button.is_visible_in_tree() and not button.disabled)
	var pos: Vector2 = button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = pos
	get_viewport().push_input(move,true)
	for state: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = state
		get_viewport().push_input(click,true)
		await get_tree().process_frame
	await _wait()


func _run() -> void:
	assert(GenesisSave.save_dir()=="user://saves/qa_test/")
	GenesisSave.clear_qa_saves()
	get_tree().current_scene = null
	GameState.return_to_main_menu()
	await get_tree().scene_changed
	await _wait(1.1)
	var menu: Node = get_tree().current_scene
	assert(not menu.buttons.has("Continue"))
	await _shot("title")
	await _click(menu.buttons.Settings)
	var settings: Control = menu.get_node("SettingsMenu")
	assert(settings.visible and settings.inputs.size()==9)
	settings.inputs.fov.value = 81
	settings.inputs.master_volume_db.value = 85
	settings.inputs.music_volume_db.value = 0
	settings.inputs.dialogue_volume_db.value = 81
	settings.inputs.sfx_volume_db.value = 61
	settings.inputs.mouse_sensitivity.value = 1.35
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	assert(SettingsManager.ambient_volume_db == SettingsManager.sfx_volume_db)
	settings.inputs.music_volume_db.value = 51
	var settings_inverted: bool = not SettingsManager.invert_y
	await _click(settings.inputs.invert_y)
	await _click(settings.inputs.vsync_enabled)
	var was_full: bool = SettingsManager.fullscreen
	await _click(settings.inputs.fullscreen)
	assert(SettingsManager.fullscreen != was_full)
	await _click(settings.inputs.fullscreen)
	assert(SettingsManager.fullscreen == was_full)
	assert(SettingsManager._settings_path() == "user://qa_settings.cfg")
	await _shot("settings")
	await _click(settings.back)
	SettingsManager.fov = 65
	SettingsManager.load_settings()
	assert(SettingsManager.fov == 81 and not settings.visible)
	await _click(menu.buttons["New Awakening"])
	await get_tree().scene_changed
	await _wait(.5)
	var game: Node = get_tree().current_scene
	assert(game.playing)
	await _press(KEY_SPACE)
	var body: Node = game.body
	assert(body.active and body.wants_capture() and body.camera.fov == 81)
	assert(SettingsManager.invert_y == settings_inverted)
	assert(is_equal_approx(SettingsManager.mouse_sensitivity,.0022*1.35))
	body.position = body.trail._floor(0,-12)+Vector3.UP*.05
	await _wait(.6)
	assert(body.explored and body.score.last == "sun")
	await _press(KEY_ESCAPE)
	var pause: Node = body.pause_menu
	assert(get_tree().paused and pause.visible and not body.wants_capture())
	if rendered:
		assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _shot("pause")
	var buttons: Array[Node] = pause.main_box.find_children("*","Button",true,false)
	await _click(buttons[3])
	assert(pause.settings.visible and not body.wants_capture())
	pause.settings.inputs.fov.value = 72
	await _shot("pause_settings")
	await _press(KEY_ESCAPE)
	assert(not pause.settings.visible and get_tree().paused and body.camera.fov == 72)
	await _click(buttons[1])
	assert(pause._mode=="save")
	await _click(pause.slot_buttons[1])
	assert(GenesisSave.has_exact_save("slot_0"))
	await _shot("saved")
	await _press(KEY_ESCAPE)
	await _click(buttons[0])
	assert(not get_tree().paused and body.wants_capture())
	assert(body._can_capture_mouse() == (rendered and not "--no-focus" in OS.get_cmdline_user_args()))
	body.clock.seconds = 899.95
	await _wait()
	assert(body.score.last=="evening")
	var detail: Node = game.valley.bank_detail
	for name_id: String in ["arch","steps","flowers","sky","river"]:
		var p: Vector3 = detail.arch if name_id=="arch" else detail.steps
		if name_id=="flowers":
			p = body.trail._floor(-6,-17)
		var at: Vector3 = p + Vector3.UP * (1.5 if name_id=="arch" else .4)
		var from: Vector3 = p + Vector3(0,0,6 if name_id=="arch" else -4)
		if name_id in ["sky","river"]:
			body.clock.seconds = 1100
			from = Vector3(0,0,-19)
			at = Vector3(0,75 if name_id=="sky" else 3,-42)
		body.position = body.trail._floor(from.x,from.z)+Vector3.UP*.08
		body.velocity = Vector3.ZERO
		var delta: Vector3 = at-body.camera.global_position
		body.rotation.y = atan2(-delta.x,-delta.z)
		body._pitch = atan2(delta.y,Vector2(delta.x,delta.z).length())
		body.head.rotation.x = body._pitch
		await _wait(.5)
		await _shot(name_id)
	await _press(KEY_ESCAPE)
	await _click(buttons[2])
	await _click(pause.slot_buttons[1])
	assert(body.wants_capture() and not get_tree().paused and body.clock.seconds < 10 and body.camera.fov==72)
	await _press(KEY_ESCAPE)
	await _click(buttons[5])
	await _wait(1.15)
	menu = get_tree().current_scene
	assert(menu.buttons.has("Continue"))
	await _shot("continue")
	await _click(menu.buttons["Load Game"])
	await _shot("load")
	await _click(menu.slots.slot_buttons[1])
	await get_tree().scene_changed
	await _wait(.8)
	assert(get_tree().current_scene.body.explored and not get_tree().current_scene.playing)
	GameState.return_to_main_menu()
	await get_tree().scene_changed
	await _wait(1)
	menu = get_tree().current_scene
	await _click(menu.buttons.Continue)
	await get_tree().scene_changed
	await _wait(.8)
	assert(get_tree().current_scene.body.wants_capture() and get_tree().current_scene.body.active and get_tree().current_scene.body.explored)
	GenesisSave.clear_qa_saves()
	print("RELEASE FLOW PASS")
	get_tree().quit()
