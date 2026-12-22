extends Node
const Walker := preload("res://awakening/FirstSteps.gd")
const OUT_DIR := "res://tools/screenshots/milestone3/"

var player: Walker
var game: Node3D
var strike_checked: bool = false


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
		var abs_dir: String = ProjectSettings.globalize_path("user://polish/" if "--polish" in OS.get_cmdline_user_args() else OUT_DIR)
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


const Bench := preload("res://tests/bench.gd")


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
	assert(player.crafting_unlocked and player.hud.pending.has("craft"))
	await _wait(.3)
	assert(player.hud.active_hint == "craft")
	await _shot("craft_ready")
	print("CHECK crafting_unlock OK")

	# 3. Inspect Cave Mineral Drip Clue
	var clue_pos: Vector3 = player.trail.cave_clue_target.global_position
	await _aim(clue_pos, clue_pos + Vector3(0.0, 0.0, -1.55))
	await _wait(0.45)
	await _shot("m3_01_cave_drip")
	assert(player._current_target == player.trail.cave_clue_target)
	await _press(KEY_E)
	await _wait(1.2)
	assert(player.cave_clue_inspected and player.crafting_unlocked)
	assert(player.hud.thought_time <= 0 and player.narrator.pending == "dissolved")
	await _shot("m3_02_cave_thought")

	await _press(KEY_H)
	await _wait(0.4)
	assert(not player.is_ui_open() and player.hud.memory.visible)
	assert(player.hud.memory.text.contains("water"))
	await _shot("m3_03_remember_tools")
	await _wait(4.1)
	assert(player.hud.memory.modulate.a < 0.01)
	print("CHECK cave_clue_and_remember OK")

	# 4. Minimal Primitive Crafting Menu (C) -> Craft Stone Hatchet
	await _press(KEY_C)
	await _wait(0.25)
	assert(player.hud.craft_panel.visible)
	var bench: Node = player.hud.craft_panel
	assert(bench.empty.visible and bench.discovered_recipes.is_empty())
	await _press(KEY_1)
	assert(player.crafting and not player.inventory.has_item("stone_hatchet"))
	Bench.experiment(player.hud, {"flint":1,"dry_stick":1})
	assert(bench.feedback.text.contains("bind") and player.inventory.has_item("flint"))
	assert(player.inventory.has_item("dry_stick") and bench.discovered_recipes.is_empty())
	await _shot("m3_04_crafting_menu")
	bench.slots[1].pressed.emit()
	bench.slots[0].pressed.emit()
	assert(bench.stacks.is_empty())
	assert(CraftingDatabase.experiment_feedback({"wood_log":1},false).contains("sharp edge"))
	assert(CraftingDatabase.experiment_feedback({"wood_log":1,"dry_stick":1},false).contains("lash"))
	assert(CraftingDatabase.experiment_feedback({"vine":1,"flint":1},false).contains("don't seem"))
	Bench.experiment(player.hud, {"flint":1,"dry_stick":1,"vine":1})
	await _wait(0.25)
	assert(not player.hud.craft_panel.visible)
	assert(bench.discovered_recipes.has("craft_stone_hatchet") and player.hud.receipt.text.begins_with("Discovered"))
	assert(player.inventory.has_item("stone_hatchet"))
	assert(player.inventory.equipped_weapon_id == "stone_hatchet")
	assert(player.tool_rig.is_equipped())
	assert(player.first_tool_crafted and player.dusk_progress == 0)
	assert("craft" in player.hud.learned and player.hud.active_hint == "hatchet")
	player.inventory.equip_weapon("")
	await _press(KEY_1)
	assert(player.tool_rig.is_equipped())
	print("CHECK hatchet_craft_and_equip OK")

	# 5. Chop Sapling -> Tree falls & drops Wood Logs
	var tree: Node3D = player.trail.choppables[0]
	var tree_pos: Vector3 = tree.global_position
	await _aim(tree_pos + Vector3.UP * 1.1, tree_pos + Vector3(0.0, 0.0, 1.85))
	await _wait(0.3)
	await _shot("m3_05_hatchet_chop")
	var stamina_before: float = player.stats.stamina
	var hits_before: int = tree.hits_remaining
	assert(not "hatchet" in player.hud.learned)
	# Check the actual impact tick even if screenshot encoding delays the next frame.
	player.tool_rig.strike_peak.connect(func() -> void:
		assert(player.tool_rig._swing_t >= .19)
		assert(is_equal_approx(player.tool_rig._freeze, .04))
		assert("hatchet" in player.hud.learned and player.feedback.impact_time > 0)
		assert(tree.hits_remaining == hits_before - 1)
		strike_checked = true
	, CONNECT_ONE_SHOT)
	for _attempt: int in 10:
		if tree.is_felled:
			break
		await _click(MOUSE_BUTTON_LEFT)
		if _attempt == 0:
			for tick: int in 24:
				if strike_checked:
					break
				await get_tree().physics_frame
			assert(strike_checked)
			await _shot("impact")
			await _wait(.09)
			await _shot("chips")
			await _wait(.27)
		else:
			await _wait(0.46)
	assert(player.stats.stamina < stamina_before)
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
	Bench.experiment(player.hud, {"flint":1,"dry_stick":4})
	await _wait(0.25)
	assert(player._placing_kind == "campfire" and player._ghost_valid)
	assert(player.hud.active_hint == "place")
	assert(not bench.discovered_recipes.has("craft_campfire"))
	await _press(KEY_ESCAPE)
	assert(player._placing_kind == "" and player.inventory.has_item("dry_stick",4))
	await _press(KEY_C)
	await _wait(.22)
	assert(bench.designs.craft_stone_hatchet.visible and not bench.designs.craft_campfire.visible)
	Bench.experiment(player.hud, {"flint":1,"dry_stick":4})
	await _wait(.25)
	await _shot("m3_07_campfire_ghost")

	await _press(KEY_E)
	await _wait(0.25)
	assert(player._placing_kind == "" and player.campfires.size() == 1)
	assert(player.hud.active_hint != "place")
	var cf: Node3D = player.campfires[0]
	assert(not cf.is_lit and bench.discovered_recipes.has("craft_campfire"))

	await _aim(cf.global_position + Vector3.UP * 0.25, cf.global_position + Vector3(0.0, 0.0, 1.55))
	await _press(KEY_E)
	await _wait(0.3)
	assert(cf.is_lit)

	# Verify warmth recovery & golden dusk transition
	player.stats.health = 78.0
	player.stats.stamina = 52.0
	player.clock.seconds = 1046.25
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
	await _shot("river")
	for _warm: int in 30:
		await get_tree().process_frame
	var t0: int = Time.get_ticks_usec()
	var cpu_sum: float = 0.0
	var gpu_sum: float = 0.0
	var frames: int = 180
	for _f: int in frames:
		await get_tree().process_frame
		cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
	var elapsed_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	var fps: float = float(frames) / elapsed_s
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("MILESTONE3_PERF: FPS=%.1f CPU=%.2fms GPU=%.2fms DrawCalls=%d Primitives=%d" % [fps, cpu_sum / frames, gpu_sum / frames, dc, prims])
	game.queue_free()
	await _wait(.4)
	GenesisSave.clear_qa_saves()
	print("MILESTONE3 PASS")
	get_tree().quit()
