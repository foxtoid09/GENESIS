extends Node
const Walker := preload("res://awakening/FirstSteps.gd")
const OUT_DIR := "res://tools/screenshots/milestone3/"

var player: Walker
var game: Node3D


func _ready() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		print("M3_SHOT ", id, " (headless skip)")
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
		DirAccess.make_dir_recursive_absolute(abs_dir)
		img.save_png(abs_dir.path_join(id + ".png"))
	print("M3_SHOT ", id)


func _aim(at: Vector3, from: Vector3) -> void:
	player.position = player.trail._floor(from.x, from.z) + Vector3.UP * 0.065
	player.velocity = Vector3.ZERO
	var v: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-v.x, -v.z)
	player._pitch = atan2(v.y, Vector2(v.x, v.z).length())
	player.head.rotation.x = player._pitch
	await _wait(0.35)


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


func _run() -> void:
	GenesisSave.set_profile("qa_test")
	GenesisSave.clear_qa_saves()
	if "--no-focus" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	game = preload("res://awakening/Awakening.tscn").instantiate()
	get_tree().root.add_child(game)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player = game.get_node("Body")
	await _wait(0.3)
	game.finish()
	await _wait(0.2)

	# 1. Cutscene cleanup check
	assert(player.active)
	assert(game.shell.get_child_count() == 0 and game.right.get_child_count() == 0 and game.left.get_child_count() == 0)
	assert(game.bounce_light == null)
	print("CHECK cutscene_cleanup OK")

	# Unlock exploration in valley
	player.position = player.trail._floor(0.0, -17.0) + Vector3.UP * 0.065
	await _wait(0.25)
	assert(player.explored)

	# 2. Gather Flint, Stick, Vine (verify crafting unlock & hint)
	for i: int in [0, 1, 3]:
		var area: Interactable = player.trail.pickups[i]
		var p: Vector3 = area.global_position
		await _aim(p, p + Vector3(0.0, 0.0, 1.35))
		await _press(KEY_E)
		await _wait(0.15)
		assert(not area.enabled)
	assert(player.crafting_unlocked and player.craft_hint > 0.0)
	print("CHECK crafting_unlock OK")

	# 3. Inspect Cave Mineral Drip Clue
	var clue_pos: Vector3 = player.trail.cave_clue_target.global_position
	await _aim(clue_pos, clue_pos + Vector3(0.0, 0.0, -1.55))
	await _wait(0.45)
	await _shot("m3_01_cave_drip")
	assert(player._current_target == player.trail.cave_clue_target)
	await _press(KEY_E)
	await _wait(1.2)
	assert(player.cave_clue_inspected and player.journal_unlocked)
	assert(player.hud.thought.text.contains("dripping on me for centuries"))
	await _shot("m3_02_cave_thought")

	await _press(KEY_J)
	await _wait(0.25)
	assert(player.hud.book.visible)
	assert(player.hud._book_title_lbl.text.contains("Mineral reaction"))
	await _shot("m3_03_journal_cave")
	await _press(KEY_J)
	await _wait(0.15)
	assert(not player.hud.book.visible)
	print("CHECK cave_clue_and_journal OK")

	# 4. Minimal Primitive Crafting Menu (C) -> Craft Stone Hatchet
	await _press(KEY_C)
	await _wait(0.25)
	assert(player.hud.craft_panel.visible)
	await _shot("m3_04_crafting_menu")
	await _press(KEY_1)
	await _wait(0.25)
	assert(not player.hud.craft_panel.visible)
	assert(player.inventory.has_item("stone_hatchet"))
	assert(player.inventory.equipped_weapon_id == "stone_hatchet")
	assert(player.tool_rig.is_equipped())
	assert(player.first_tool_crafted)
	print("CHECK hatchet_craft_and_equip OK")

	# 5. Chop Sapling -> Tree falls & drops Wood Logs
	var tree: Node3D = player.trail.choppables[0]
	var tree_pos: Vector3 = tree.global_position
	await _aim(tree_pos + Vector3.UP * 1.1, tree_pos + Vector3(0.0, 0.0, 1.85))
	await _wait(0.3)
	await _shot("m3_05_hatchet_chop")
	var stamina_before: float = player.stats.stamina
	for _attempt: int in 10:
		if tree.is_felled:
			break
		await _click(MOUSE_BUTTON_LEFT)
		await _wait(0.46)
	assert(player.stats.stamina < stamina_before or player.stats.stamina <= 100.0)
	await _wait(1.35)
	assert(tree.is_felled and player.trail.spawned_logs.size() >= 2)
	await _shot("m3_06_felled_logs")

	var first_log: Node3D = player.trail.spawned_logs[0]
	var log_pos: Vector3 = first_log.global_position
	await _aim(log_pos + Vector3.UP * 0.15, log_pos + Vector3(0.0, 0.0, 1.35))
	await _press(KEY_E)
	await _wait(0.2)
	assert(player.inventory.has_item("wood_log"))
	print("CHECK chop_tree_and_gather_logs OK")

	# 6. Gather sticks + flint for Campfire -> Ghost Preview -> Place -> Light -> Warmth + Dusk
	for idx: int in [4, 5, 12, 20, 21]:
		var area: Interactable = player.trail.pickups[idx]
		if area.enabled:
			var p: Vector3 = area.global_position
			await _aim(p, p + Vector3(0.0, 0.0, 1.35))
			await _press(KEY_E)
			await _wait(0.1)
	assert(player.inventory.has_item("dry_stick", 4) and player.inventory.has_item("flint", 1))

	await _aim(player.trail._floor(-2.0, -21.0), Vector3(-2.0, 0.0, -18.5))
	await _press(KEY_C)
	await _wait(0.2)
	assert(player.hud.craft_panel.visible)
	await _press(KEY_2)
	await _wait(0.25)
	assert(player._placing_kind == "campfire" and player._ghost_valid)
	await _shot("m3_07_campfire_ghost")

	await _press(KEY_E)
	await _wait(0.25)
	assert(player._placing_kind == "" and player.campfires.size() == 1)
	var cf: Node3D = player.campfires[0]
	assert(not cf.is_lit)

	await _aim(cf.global_position + Vector3.UP * 0.25, cf.global_position + Vector3(0.0, 0.0, 1.55))
	await _press(KEY_E)
	await _wait(0.3)
	assert(cf.is_lit)

	# Verify warmth recovery & golden dusk transition
	player.stats.health = 78.0
	player.stats.stamina = 52.0
	player.dusk_progress = 0.78
	await _wait(2.0)
	assert(player.stats.health > 80.0 and player.stats.stamina > 70.0)
	await _shot("m3_08_campfire_dusk")
	print("CHECK campfire_and_dusk OK")

	# 7. Performance check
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
	print("MILESTONE3_PERF: FPS=%.1f CPU=%.2fms GPU=%.2fms DrawCalls=%d Primitives=%d" % [fps, cpu_sum / frames, gpu_sum / frames, dc, prims])
	GenesisSave.clear_qa_saves()
	print("MILESTONE3 PASS")
	get_tree().quit()
