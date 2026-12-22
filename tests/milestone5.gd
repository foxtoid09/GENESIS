extends Node
const Walker := preload("res://awakening/FirstSteps.gd")
const OUT_DIR := "user://haven5/"

var player: Walker
var game: Node3D
var haven: Node


func _ready() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		print("M5_SHOT ", id, " (headless skip)")
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
		DirAccess.make_dir_recursive_absolute(abs_dir)
		img.save_png(abs_dir.path_join(id + ".png"))
	print("M5_SHOT ", id)


func _aim(at: Vector3, from: Vector3) -> void:
	player.position = player.trail._floor(from.x, from.z) + Vector3.UP * 0.065
	player.velocity = Vector3.ZERO
	var v: Vector3 = at - player.camera.global_position
	player.rotation.y = atan2(-v.x, -v.z)
	player._pitch = atan2(v.y, Vector2(v.x, v.z).length())
	player.head.rotation.x = player._pitch
	await _wait(0.32)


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


func _save(slot: String) -> void:
	assert(GenesisSave.get_profile() == "qa_test")
	var ok: bool = GenesisSave.save_game(game,slot)
	assert(ok)


func _load_slot(slot: String) -> void:
	var ok: bool = GenesisSave.apply_loaded_state(game, GenesisSave.load_data(slot))
	assert(ok)
	await _wait(.16)


func _focus(id: String) -> void:
	var actor: Node3D = haven.actors[id]
	await _aim(actor.position + Vector3.UP * (1.0 if id=="mira" else 1.25), actor.position + actor.basis.z * 2.12)
	assert(player._current_target == actor.target)


func _run() -> void:
	GenesisSave.set_profile("qa_test")
	assert(GenesisSave.save_dir() == "user://saves/qa_test/")
	GenesisSave.clear_qa_saves()
	if "--no-focus" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	game = preload("res://awakening/Awakening.tscn").instantiate()
	get_tree().root.add_child(game)
	player = game.get_node("Body")
	await _wait(.3)
	game.finish()
	haven = player.haven
	player.explored = true
	player.crafting_unlocked = true
	player.first_tool_crafted = true
	player.clock.seconds = 1060.0
	player.stats.stamina = 40
	await _aim(Vector3(0,3,-36),Vector3(0,0,-18))
	await _wait(.85)
	assert(haven.chilled and player.hud.chill.visible and player.stats.stamina < 50)
	assert(player.narrator.played_voices.is_empty())
	await _shot("chill")
	player.narrator.tick(20,player.hud,player._goal(),true,player._exposed())
	assert(player.narrator.played_voices.has("exposed"))
	assert(player.hud.thought.text.contains("cold"))
	var camp: Vector3 = player.trail._floor(-3,-19)
	var fire: Node3D = player.spawn_campfire_at(camp)
	await _wait(.15)
	assert(haven.chilled)
	fire.ignite_silent()
	await _wait(.12)
	assert(not haven.chilled and player.stats.recovery_scale==1.0)
	var shelter: Node3D = player.spawn_shelter_at(player.trail._floor(-6,-16))
	player.shelter_built = true
	player.position = shelter.position + Vector3(0,.2,1.85)
	await _wait(.15)
	assert(not haven.chilled and not haven.near_fire())
	print("CHECK chill and both sources of warmth")
	player.clock.reset(true)
	for id: String in ["mira","kael"]:
		await _focus(id)
		await _press(KEY_E)
		await _wait(1.9)
		await _shot(id+"_stone")
		await _wait(4.3)
		assert(haven.seen.has(id))
	player.inventory.add_item("flint")
	player.inventory.add_item("wood_log",5)
	player.inventory.add_item("vine",2)
	await _press(KEY_C)
	Bench.experiment(player.hud, {"wood_log":1,"flint":1})
	assert(player.inventory.has_item("wood_vessel"))
	_save("slot_0")
	await _load_slot("slot_0")
	assert(player.inventory.has_item("wood_vessel"))
	player.inventory.add_item("flint")
	await _press(KEY_C)
	var known: Button = player.hud.craft_panel.designs.carve_vessel
	assert(known.visible)
	known.pressed.emit()
	assert(player.inventory.get_count("wood_vessel") == 2)
	assert(player.hud.craft_panel.discovered_recipes.count("carve_vessel") == 1)
	await _load_slot("slot_0")
	var drip: Vector3 = player.trail.cave_clue_target.global_position
	await _aim(drip,drip+Vector3(0,0,-1.55))
	await _press(KEY_E)
	assert(player.inventory.has_item("mineral_brine") and not player.inventory.has_item("wood_vessel"))
	var amber: Vector3 = haven.resin_target.global_position
	await _aim(amber,amber+Vector3(0,0,1.8))
	await _shot("resin")
	assert(player._current_target == haven.resin_target)
	await _press(KEY_E)
	assert(not haven.harvested)
	player.inventory.add_item("stone_hatchet")
	await _press(KEY_E)
	assert(haven.harvested and player.inventory.has_item("ancient_resin"))
	haven._harvest(player)
	assert(player.inventory.get_count("ancient_resin")==1)
	_save("slot_0")
	await _load_slot("slot_0")
	assert(haven.harvested and not haven.resin_target.enabled)
	await _press(KEY_C)
	Bench.experiment(player.hud, {"mineral_brine":1,"ancient_resin":1})
	assert(not player.inventory.has_item("revival_poultice"))
	assert(player.hud.craft_panel.feedback.text.contains("heat"))
	assert(player.inventory.has_item("ancient_resin") and player.inventory.has_item("mineral_brine"))
	await _press(KEY_C)
	await _aim(camp,camp+Vector3(0,0,1.8))
	await _press(KEY_C)
	await _wait(.12)
	assert(player.hud.craft_panel.hot and player.hud.craft_panel.designs.carve_vessel.visible)
	player.hud.craft_panel.items.mineral_brine.pressed.emit()
	player.hud.craft_panel.items.ancient_resin.pressed.emit()
	await _shot("craft")
	player.hud.craft_panel.combine.pressed.emit()
	assert(player.inventory.get_count("revival_poultice")==1)
	assert(not player.inventory.has_item("mineral_brine") and not player.inventory.has_item("ancient_resin"))
	_save("slot_1")
	print("CHECK single catalyst and fire gate")
	for id: String in ["mira","kael"]:
		await _load_slot("slot_1")
		assert(player.hud.craft_panel.discovered_recipes.has("heat_resin"))
		assert(player.hud.craft_panel.discovered_recipes.has("carve_vessel"))
		await _focus(id)
		assert(player._current_target.prompt_text.contains("Apply"))
		await _press(KEY_H)
		assert(player.hud.memory.text.contains("one of them"))
		await _press(KEY_E)
		assert(haven.selected == id and not player.inventory.has_item("revival_poultice"))
		assert(not GenesisSave.save_game(game,"slot_1"))
		for stamp: float in [5.6,9.4,15.8]:
			await _wait(stamp-haven.revival)
			await _shot(id+str(roundi(stamp)))
		await _wait(3.1)
		assert(haven.dialogue.visible and player.narrator.played_voices.has(id))
		if DisplayServer.get_name() != "headless":
			assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
		assert(player.hud.portrait.visible and player.camera.fov < 55)
		await _shot(id+"_talk")
		for beat: int in 4:
			var idx: int = 1 if id=="kael" and beat<2 else 0
			var button: Button = haven.dialogue.choices_box.get_child(idx)
			if DisplayServer.get_name() == "headless":
				button.pressed.emit()
			else:
				var center: Vector2 = button.get_global_rect().get_center()
				var motion := InputEventMouseMotion.new()
				motion.position = center
				get_viewport().push_input(motion,true)
				for down: bool in [true,false]:
					var click := InputEventMouseButton.new()
					click.position = center
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = down
					get_viewport().push_input(click,true)
					await get_tree().process_frame
			await _wait(.11)
		assert(haven.haven_founded and not haven.busy())
		assert(player.score.last=="home")
		if DisplayServer.get_name() != "headless" and not "--no-focus" in OS.get_cmdline_user_args():
			assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		var actor: Node3D = haven.actors[id]
		var other: Node3D = haven.actors["kael" if id=="mira" else "mira"]
		assert(other.target.enabled and not actor.target.enabled)
		await _wait(1.2)
		await _shot(id+"_found")
		assert(actor.position.distance_to(actor.home.origin) > .7)
		await _load_slot("autosave")
		assert(haven.selected == id and haven.haven_founded)
		# Accelerate only the long walk, using the normal fixed timestep.
		for frame: int in 3000:
			if haven.path.is_empty():
				break
			haven._travel(1.0/60)
		assert(actor.position.distance_to(haven.camp)<.1 and actor.anim.current_animation=="idle_look")
		await _aim(actor.position+Vector3.UP*1.1,actor.position+Vector3(1,0,2.6))
		await _shot(id+"_camp")
		await _aim(actor.position+Vector3.UP*1.2,actor.position+Vector3(0,0,1.75))
		assert(player._current_target == haven.talk)
		await _press(KEY_E)
		await _wait(.42)
		assert(haven.greeting>0 and player.hud.memory.text.contains(id.capitalize()))
		await _shot(id+"_greet")
		haven.greeting = 0
		player.clock.seconds = 1110
		await _aim(actor.position+Vector3.UP,actor.position+Vector3(-3,0,3.5))
		await _wait(.85)
		assert(actor.warming > .8)
		await _shot(id+"_warm")
		player.clock.reset(true)
		if id=="mira":
			haven.gathering = 74.96
			await _wait(.16)
			assert(player.inventory.get_count("wild_berries")==2)
			var bush: Interactable = player.trail.pickups[27]
			player.collect("wild_berries",bush)
			assert(player.inventory.get_count("wild_berries")==4)
			await _press(KEY_C)
			Bench.experiment(player.hud, {"wood_log":2,"vine":1})
			assert(player._placing_kind=="")
			await _press(KEY_C)
		else:
			var tree: Node3D = player.trail.choppables[0]
			await _aim(tree.position+Vector3.UP,tree.position+Vector3(0,0,1.8))
			var hits: int = tree.hits_remaining
			player._on_hatchet_strike()
			assert(tree.hits_remaining==hits-2)
			await _aim(player.trail._floor(1,-18),Vector3(1,0,-15))
			await _press(KEY_C)
			Bench.experiment(player.hud, {"wood_log":2,"vine":1})
			await _wait(.25)
			assert(player._placing_kind=="timber_rack" and player._ghost_valid)
			await _press(KEY_E)
			haven.racks[0].transfer(false)
			assert(haven.racks[0].count==1)
			await _shot("rack")
		_save("slot_2")
		await _load_slot("slot_2")
		assert(haven.selected==id and haven.harvested and other.target.enabled and not actor.target.enabled)
		assert(actor.position.distance_to(haven.camp)<.1 and haven.haven_founded)
		assert(haven.talk.enabled and haven.talk.prompt_text.contains("Talk"))
		assert(not player.inventory.has_item("revival_poultice") and not haven.resin_target.enabled)
		if id=="kael":
			assert(haven.racks.size()==1 and haven.racks[0].count==1)
			var logs: int = player.inventory.get_count("wood_log")
			haven.racks[0].transfer(true)
			assert(haven.racks[0].count == 0 and player.inventory.get_count("wood_log")==logs+1)
		print("CHECK ",id," persistence and specialist")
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
		print("MILESTONE5_PERF: FPS=%.1f CPU=%.2fms GPU=%.2fms DrawCalls=%d Primitives=%d" % [fps, cpu_sum / frames, gpu_sum / frames, dc, prims])

		if "--check-budget" in OS.get_cmdline_user_args():
			assert(fps >= 100.0 and dc <= 241)
	GenesisSave.clear_qa_saves()
	game.queue_free()
	await get_tree().process_frame
	await _wait(1.0)
	print("MILESTONE5 PASS")
	get_tree().quit()
