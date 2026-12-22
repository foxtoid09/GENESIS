extends Node
const Walker := preload("res://awakening/FirstSteps.gd")
const OUT_DIR := "res://tools/screenshots/milestone4/"

var player: Walker
var game: Node3D


func _ready() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		print("M4_SHOT ", id, " (headless skip)")
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		var abs_dir: String = ProjectSettings.globalize_path("user://polish/" if "--polish" in OS.get_cmdline_user_args() else OUT_DIR)
		DirAccess.make_dir_recursive_absolute(abs_dir)
		img.save_png(abs_dir.path_join(id + ".png"))
	print("M4_SHOT ", id)


func _aim(at: Vector3, from: Vector3) -> void:
	player.position = player.trail._floor(from.x, from.z) + Vector3.UP * 0.065
	player.velocity = Vector3.ZERO
	var v: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-v.x, -v.z)
	player._pitch = atan2(v.y, Vector2(v.x, v.z).length())
	player.head.rotation.x = player._pitch
	await _wait(0.32)


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	var release: InputEventKey = key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _click(btn: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var rel: InputEventMouseButton = ev.duplicate()
	rel.pressed = false
	Input.parse_input_event(rel)
	await get_tree().process_frame


func _check_pause() -> void:
	await _press(KEY_ESCAPE)
	await _wait(0.15)
	assert(get_tree().paused and player.pause_menu.visible)
	if DisplayServer.get_name() != "headless":
		assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
		player.notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
		assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _press(KEY_ESCAPE)
	assert(not get_tree().paused)
	if DisplayServer.get_name() != "headless" and not ("--no-focus" in OS.get_cmdline_user_args()):
		assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		await _press(KEY_ESCAPE)
		await _wait(.15)
		var resume: Button = player.pause_menu.main_box.find_children("*", "Button", true, false)[0]
		var center: Vector2 = resume.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = center
		get_viewport().push_input(motion, true)
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = center
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			get_viewport().push_input(click, true)
			await get_tree().process_frame
		assert(not get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		if "--check-fullscreen" in OS.get_cmdline_user_args():
			assert(get_window().has_focus())
		print("CHECK Resume + Esc, window mode ", DisplayServer.window_get_mode(), " focused ", get_window().has_focus())
	player._open_crafting()
	player.toggle_pause(true)
	player.toggle_pause(false)
	if DisplayServer.get_name() != "headless":
		assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	player._close_crafting()


func _run() -> void:
	GenesisSave.set_profile("qa_test")
	GenesisSave.clear_qa_saves()
	assert(GenesisSave.get_profile() == "qa_test")
	assert(GenesisSave.save_dir() == "user://saves/qa_test/")

	if "--no-focus" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)

	game = preload("res://awakening/Awakening.tscn").instantiate()
	get_tree().root.add_child(game)

	player = game.get_node("Body")
	await _wait(0.25)
	game.finish()
	await _wait(0.2)
	assert(player.active)

	# Exercise the real timer without waiting minutes between beats.
	var voice: Node = player.narrator
	player.statue_inspected = true
	assert(player._stage() == "nudge_return")
	player.cave_clue_inspected = true
	assert(player._stage() == "nudge_tools")
	player.clock.seconds = 1016.25
	assert(player._stage() == "nudge_dusk")
	player.clock.reset(false)
	player.cave_clue_inspected = false
	player.statue_inspected = false
	voice.guide(player._stage(), 164.0, player.hud)
	assert(not voice.played_voices.has("nudge_bend"))
	voice.guide(player._stage(), 1.1, player.hud)
	assert(voice.played_voices.has("nudge_bend"))
	voice.guide(player._stage(), 75.0, player.hud)
	assert(voice.played_voices.count("nudge_bend") == 1)
	assert(player.hud.thought.text.contains("river bend"))
	if "--polish" in OS.get_cmdline_user_args():
		await _wait(.75)
		await _shot("nudge")

	# 1. Step into valley -> awakening voice line
	player.position = player.trail._floor(0.0, -17.0) + Vector3.UP * 0.065
	await _wait(0.35)
	assert(player.explored)
	assert(player.hud.pending.has("stride"))
	voice.silence()
	player.grass_time = 6.0
	await _wait(.16)
	assert(player.narrator.played_voices.has("awakening"))
	print("CHECK voice_awakening OK")

	if "--polish" in OS.get_cmdline_user_args():
		await _aim(player.trail.statue.global_position + Vector3.UP, Vector3(10.85, 0, -23.18))
		await _shot("beam")

	# 2. Cave clue voice narration
	var clue_pos: Vector3 = player.trail.cave_clue_target.global_position
	await _aim(clue_pos, clue_pos + Vector3(0.0, 0.0, -1.55))
	await _press(KEY_E)
	await _wait(0.35)
	assert(player.cave_clue_inspected and player.narrator.played_voices.has("cave"))
	print("CHECK voice_cave OK")

	# 3. Water Physics: Wading, Swimming, Underwater & Thirst drinking
	player.position = player.trail._floor(0.0, -25.2) + Vector3.UP * 0.065
	await _wait(0.25)
	assert(player.is_wading and player.surface == "water")

	player.position = Vector3(0.0, -1.15, -33.0)
	await _wait(0.3)
	assert(player.is_swimming)

	# Dive camera underwater using Ctrl/crouch
	player.position = Vector3(0.0, -1.78, -33.0)
	Input.action_press("crouch")
	await _wait(0.35)
	assert(player.is_underwater and game.valley._underwater and player.hud.underwater_overlay.color.a > 0.1)
	await _shot("m4_01_underwater")
	Input.action_release("crouch")

	# Pitch into the surface, then swim out continuously up the bank.
	player.rotation.y = PI
	player.head.rotation.x = 0.65
	Input.action_press("move_forward")
	await _wait(.36)
	assert(player.position.y > -1.45 and player.velocity.z > 1.0)
	player.head.rotation.x = 0.0
	await _wait(4.4)
	Input.action_release("move_forward")
	assert(not player.is_swimming and not player.is_wading and player.is_on_floor())
	print("CHECK swim to shore ", player.position)
	for sample: Vector2 in [Vector2(.1,1), Vector2(.04,1), Vector2(.85,1), Vector2(.94,2), Vector2(.8,2), Vector2(.68,1), Vector2(.01,0)]:
		player.position = Vector3(0, -sample.x, -33)
		player._update_water_state(0.0)
		assert(int(player.is_wading) + 2 * int(player.is_swimming) == int(sample.y))
	player.position = Vector3(4.6, -1.1, -38.5)
	player.velocity = Vector3.ZERO
	await _wait(.5)
	assert(player.velocity.z > .15)
	if "--polish" in OS.get_cmdline_user_args():
		player.rotation.y = 0.0
		player.head.rotation.x = .31
		await _shot("rapids")
		await _aim(Vector3(4.6, 1.2, -47), Vector3(0,0,-22))
		await _shot("river")

	# Resurface on shallow bank, verify thirst bar appears below 70% and drinking restores it
	player.stats.hydration = 55.0
	await _aim(Vector3(0.0, 0.0, -28.0), Vector3(0.0, 0.0, -26.2))
	await _wait(0.6)
	assert(player.hud.thirst.modulate.a > 0.2)
	assert(player._looking_at_water)
	await _press(KEY_E)
	await _wait(0.25)
	assert(player.stats.hydration > 80.0)
	print("CHECK water_physics_and_thirst OK")

	# 4. Hunger & Wild Berries
	player.stats.hunger = 58.0
	var berry_area: Interactable = player.trail.pickups[2]
	await _aim(berry_area.global_position, berry_area.global_position + Vector3(0.0, 0.0, 1.35))
	await _press(KEY_E)
	await _wait(0.6)
	assert(player.hud.hunger.modulate.a > 0.2)
	await _press(KEY_B)
	await _wait(0.2)
	assert(player.stats.hunger > 72.0)
	print("CHECK hunger_and_berries OK")

	assert(player._stage() == "nudge_tools")
	# 5. Gather materials, craft Stone Hatchet, chop 2 trees for 4+ Wood Logs
	for idx: int in [0, 1, 3, 4, 5, 7, 9, 11, 12, 16, 20, 21, 22, 23, 24, 25]:
		var area: Interactable = player.trail.pickups[idx]
		if area.enabled:
			var p: Vector3 = area.global_position
			await _aim(p, p + Vector3(0.0, 0.0, 1.35))
			await _press(KEY_E)
			await _wait(0.08)

	await _press(KEY_C)
	await _wait(0.2)
	assert(player.hud.craft_panel.visible)
	await _press(KEY_1) # Craft Stone Hatchet
	await _wait(0.25)
	assert(player.tool_rig.is_equipped())

	for ti: int in 2:
		var tree: Node3D = player.trail.choppables[ti]
		var tpos: Vector3 = tree.global_position
		await _aim(tpos + Vector3.UP * 1.1, tpos + Vector3(0.0, 0.0, 1.8))
		for _a: int in 10:
			if tree.is_felled:
				break
			await _click(MOUSE_BUTTON_LEFT)
			await _wait(0.46)
		await _wait(1.3)
		assert(tree.is_felled)

	for log_node: Node3D in player.trail.spawned_logs:
		if is_instance_valid(log_node) and log_node.visible:
			await _aim(log_node.global_position + Vector3.UP * 0.12, log_node.global_position + Vector3(0.0, 0.0, 1.25))
			await _press(KEY_E)
			await _wait(0.1)
	assert(player.inventory.has_item("wood_log", 4))
	print("CHECK wood_logs_gathered OK")

	# 6. Place & light Campfire, then craft & place Lean-To Shelter
	await _aim(player.trail._floor(-2.5, -19.5), Vector3(-2.5, 0.0, -17.0))
	await _press(KEY_C)
	await _wait(0.2)
	await _shot("m4_02_crafting_shelter")
	await _press(KEY_2)
	await _wait(0.25)
	assert(player._placing_kind == "campfire" and player._ghost_valid)
	await _press(KEY_E)
	await _wait(0.2)
	var cf: Node3D = player.campfires[0]
	await _aim(cf.global_position + Vector3.UP * 0.25, cf.global_position + Vector3(0.0, 0.0, 1.5))
	await _press(KEY_E)
	await _wait(0.25)
	assert(cf.is_lit and player.narrator.played_voices.has("campfire"))

	await _aim(player.trail._floor(-0.8, -19.8), Vector3(-0.8, 0.0, -16.6))
	await _press(KEY_C)
	await _wait(0.2)
	await _press(KEY_3)
	await _wait(0.25)
	assert(player._placing_kind == "lean_to_shelter" and player._ghost_valid)
	await _shot("m4_03_shelter_ghost")
	await _press(KEY_E)
	await _wait(0.25)
	assert(player.shelters.size() == 1 and player.shelter_built and player.narrator.played_voices.has("shelter"))
	player.clock.seconds = 1046.25
	await _wait(0.25)
	await _shot("m4_04_camp_dusk")
	print("CHECK shelter_placed OK")

	# 7. Rest at Lean-To Shelter -> Dawn, Morning Voice and reminder
	var sh: Node3D = player.shelters[0]
	player.stats.health = 72.0
	await _aim(sh.global_position + Vector3.UP * 0.55, sh.global_position + Vector3(0.0, 0.0, 2.1))
	await _press(KEY_E)
	await _wait(2.4)
	assert(player.day_count == 2 and player.first_night_survived)
	assert(player.dusk_progress == 0.0 and player.morning_tint == 1.0)
	assert(player.stats.health == 100.0 and player.stats.stamina == 100.0)
	assert(player.narrator.played_voices.has("morning"))
	await _shot("m4_05_morning_shelter")
	await _press(KEY_H)
	await _wait(0.4)
	assert(not player.is_ui_open() and player.hud.memory.text.contains("river bend"))
	await _shot("m4_06_remember")
	print("CHECK sleep_dawn_and_remember OK")

	await _check_pause()
	if "--check-fullscreen" in OS.get_cmdline_user_args():
		var initial: DisplayServer.WindowMode = DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		await _wait(.8)
		assert(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
		await _check_pause()
		DisplayServer.window_set_mode(initial)
		await _wait(.6)
	# 8. Pause Menu & Isolated Save/Load Slot Round-Trip
	await _press(KEY_ESCAPE)
	await _wait(0.2)
	assert(get_tree().paused and player.pause_menu.visible)
	await _shot("m4_07_pause_menu")
	player.pause_menu._open_slots("save")
	await _wait(0.15)
	await _shot("m4_08_save_slots")
	var saved_pos: Vector3 = player.global_position
	var saved_time: float = player.clock.seconds
	player.hud.complete("stride")
	player.pause_menu._on_slot_pressed(1) # slot_0
	await _wait(0.15)
	assert(GenesisSave.has_exact_save("slot_0"))
	var flags: Dictionary = GenesisSave.load_data("slot_0")["flags"]
	assert(not flags.has("journal_unlocked") and not flags.has("unlocked_entries"))
	var meta: Dictionary = GenesisSave.get_slot_metadata("slot_0")
	assert(int(meta["day"]) == 2 and str(meta["milestone"]) == "Ready for the Statue")

	# Mutate player state, resume, then load slot_0 back
	player.toggle_pause(false)
	player.position = Vector3(-10.0, 2.0, -16.0)
	player.stats.health = 42.0
	player.hud.clear_hints()
	player.clock.seconds = 1170
	player.toggle_pause(true)
	player.pause_menu._open_slots("load")
	player.pause_menu._on_slot_pressed(1)
	await _wait(0.2)
	assert(not get_tree().paused and not player.pause_menu.visible)
	assert(player.global_position.distance_to(saved_pos) < 0.05)
	assert(absf(player.stats.health - 100.0) < 0.1)
	assert(player.day_count == 2 and player.shelters.size() == 1 and player.campfires.size() == 1 and player.campfires[0].is_lit)
	assert(player.narrator.played_voices.has("nudge_bend"))
	assert("stride" in player.hud.learned and absf(player.clock.seconds - saved_time) < .5)
	print("CHECK pause_menu_and_save_load OK")

	# 9. Performance check
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var vp_rid: RID = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp_rid, true)
		player.position = player.trail._floor(0.0, -26.0) + Vector3.UP * 0.065
		player.rotation.y = 0.0
		player._pitch = -0.05
		player.head.rotation.x = -0.05
		for _w: int in 25:
			await get_tree().process_frame
		var t0: int = Time.get_ticks_usec()
		var cpu_sum: float = 0.0
		var gpu_sum: float = 0.0
		var frames: int = 45
		for _f: int in frames:
			await get_tree().process_frame
			cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		var elapsed_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
		var fps: float = float(frames) / elapsed_s
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		print("MILESTONE4_PERF: FPS=%.1f CPU=%.2fms GPU=%.2fms DrawCalls=%d Primitives=%d" % [fps, cpu_sum / frames, gpu_sum / frames, dc, prims])

	game.queue_free()
	await _wait(.5)
	GenesisSave.clear_qa_saves()
	print("MILESTONE4 PASS")
	get_tree().quit()
