extends Node
## Captures all 8 required visual-overhaul viewpoints and logs real Godot Performance telemetry.
## Run: godot_console --path . res://tools/ScreenshotRunner.tscn

const OUT_DIR := "res://tools/screenshots/"


func _ready() -> void:
	call_deferred("_run_capture")


func _save_shot(shot_name: String) -> void:
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	if img:
		var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
		DirAccess.make_dir_recursive_absolute(abs_dir)
		var out_path := abs_dir.path_join(shot_name + ".png")
		img.save_png(out_path)
		print("Saved screenshot: ", out_path)


func _run_capture() -> void:
	var tree := get_tree()
	DisplayServer.window_set_size(Vector2i(1280, 720))

	# MainMenu verification shot
	var menu_res: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_res.instantiate()
	tree.root.add_child(menu)
	for _i in range(6):
		await tree.process_frame
	await _save_shot("00_main_menu")
	menu.queue_free()
	await tree.process_frame

	var game_res: PackedScene = load("res://scenes/world/MainGame.tscn")
	var game := game_res.instantiate()
	tree.root.add_child(game)
	for _i in range(10):
		await tree.process_frame

	var world := game.get_node("SubViewport/OvergrowthWorld") as OvergrowthWorld
	var player := world.player
	GameState.set_paused(false)
	if game.pause_menu:
		game.pause_menu.hide_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# 1. Containment Chamber (looking across stasis bay, observation window, terminal, and hatch)
	player.global_position = Vector3(2.4, 0.05, 3.2)
	player.rotation.y = deg_to_rad(32.0)
	player.head.rotation.x = deg_to_rad(-5.0)
	await _save_shot("01_containment_chamber")

	# 2. Interior Corridor (looking down pressurized corridor toward outer blast airlock)
	player.global_position = Vector3(0.0, 0.05, -6.2)
	player.rotation.y = deg_to_rad(0.0)
	player.head.rotation.x = deg_to_rad(-3.0)
	await _save_shot("02_interior_corridor")

	# 3. Exit into The Overgrowth (install fuse + open airlock from bunker deck reveal)
	player.inventory.add_item("vault_power_fuse", 1)
	world.airlock_switch.trigger_interact(player)
	for _i in range(95):
		await tree.process_frame
	player.global_position = Vector3(0.0, 0.05, -14.6)
	player.rotation.y = deg_to_rad(-4.0)
	player.head.rotation.x = deg_to_rad(2.0)
	player._update_interior_state()
	await _save_shot("03_overgrowth_exit")

	# 4. Forest Trail & Collapsed Stream Bridge
	player.global_position = Vector3(-1.2, world._terrain_height(-1.2, -23.0) + 0.1, -23.0)
	player.rotation.y = deg_to_rad(-12.0)
	player.head.rotation.x = deg_to_rad(-4.0)
	player._update_interior_state()
	await _save_shot("04_forest_trail")

	# 5. Distant View of Megastructure & Monolith Clearing
	player.global_position = Vector3(4.5, world._terrain_height(4.5, -34.0) + 0.1, -34.0)
	player.rotation.y = deg_to_rad(14.0)
	player.head.rotation.x = deg_to_rad(7.0)
	await _save_shot("05_megastructure_distant")

	# 6. Close-up of Ancient Architecture (Monolith & Artifact + Ruined Arch)
	player.global_position = Vector3(3.6, world._terrain_height(3.6, -36.5) + 0.1, -36.5)
	player.rotation.y = deg_to_rad(30.0)
	player.head.rotation.x = deg_to_rad(5.0)
	await _save_shot("06_ancient_arch_closeup")

	# 7. Elevated Landscape Viewpoint (from Observation Campsite looking over valley & bunker)
	player.global_position = Vector3(9.4, world._terrain_height(9.4, -47.2) + 0.35, -47.2)
	player.rotation.y = deg_to_rad(148.0)
	player.head.rotation.x = deg_to_rad(-6.0)
	await _save_shot("07_elevated_viewpoint")

	# Measure real continuous outdoor performance (CPU & GPU ms + DrawCalls) over 60 frames
	var sub_vp := game.get_node("SubViewport") as SubViewport
	var vp_rid := sub_vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	player.global_position = Vector3(0.0, world._terrain_height(0.0, -22.0) + 0.1, -22.0)
	player.rotation.y = deg_to_rad(-4.0)
	player.head.rotation.x = deg_to_rad(2.0)

	for preset_label in ["Medium", "High"]:
		SettingsManager.apply_preset(preset_label)
		for _warm in range(8):
			await tree.process_frame
		var t_start := Time.get_ticks_usec()
		var cpu_sum := 0.0
		var gpu_sum := 0.0
		for _f in range(45):
			await tree.process_frame
			cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		var elapsed_s := maxf(0.001, (Time.get_ticks_usec() - t_start) / 1000000.0)
		var measured_fps := 45.0 / elapsed_s
		print(
			"PERF_", preset_label.to_upper(), ": MeasuredFPS=", snapped(measured_fps, 0.1),
			" AvgFrameMs=", snapped((elapsed_s / 45.0) * 1000.0, 0.01),
			" CPU_ms=", snapped(cpu_sum / 45.0, 0.01),
			" GPU_ms=", snapped(gpu_sum / 45.0, 0.01),
			" DrawCalls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			" Objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			" Primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		)
	SettingsManager.apply_preset("Medium")

	# 9. Water Shoreline Close-Up (Golden hour reflections, depth gradient, foam)
	world.atmosphere.apply_preset(AtmosphereController.TimePreset.GOLDEN)
	player.global_position = Vector3(3.4, world._terrain_height(3.4, -24.4) + 0.15, -24.4)
	player.rotation.y = deg_to_rad(36.0)
	player.head.rotation.x = deg_to_rad(-24.0)
	await _save_shot("09_water_shoreline")

	# 10. Water Bridge Oblique Angle (Side shoreline looking west across bridge)
	player.global_position = Vector3(6.2, world._terrain_height(6.2, -26.8) + 0.35, -26.8)
	player.rotation.y = deg_to_rad(78.0)
	player.head.rotation.x = deg_to_rad(-16.0)
	await _save_shot("10_water_bridge_angle")

	# 11. Water Moving Camera Temporal Check (pan & stride across bank)
	for _m in range(14):
		player.global_position += Vector3(-0.09, 0.0, -0.02)
		player.global_position.y = world._terrain_height(player.global_position.x, player.global_position.z) + 0.3
		player.rotation.y += deg_to_rad(2.2)
		player.head.rotation.x = deg_to_rad(-15.0)
		await tree.process_frame
	await _save_shot("11_water_moving_cam")

	# 12. Retro Off Comparison Shot (High preset, retro_enabled=false)
	SettingsManager.retro_enabled = false
	SettingsManager.apply_preset("High")
	player.global_position = Vector3(0.0, 0.05, -14.6)
	player.rotation.y = deg_to_rad(-4.0)
	player.head.rotation.x = deg_to_rad(2.0)
	await _save_shot("12_no_retro_check")
	SettingsManager.retro_enabled = true
	SettingsManager.apply_preset("Medium")

	# 13. First-Person Equipment & Combat Check (Service Pistol held near Ruins)
	player.inventory.add_item("pistol_service", 1)
	player.inventory.add_item("ammo_9mm", 12)
	player.inventory.equip_weapon("pistol_service")
	player.global_position = Vector3(2.8, world._terrain_height(2.8, -36.5) + 0.1, -36.5)
	player.rotation.y = deg_to_rad(18.0)
	player.head.rotation.x = deg_to_rad(2.0)
	await _save_shot("13_weapon_combat")

	# 14. Signature Echo Reconstruction (Monolith Relay Ruins)
	for e in tree.get_nodes_in_group("echo_nodes"):
		if e is EchoNode:
			(e as EchoNode).activate(player)
	if game.hud:
		game.hud.close_log()
	player.global_position = Vector3(3.4, world._terrain_height(3.4, -36.5) + 0.1, -36.5)
	player.rotation.y = deg_to_rad(26.0)
	player.head.rotation.x = deg_to_rad(6.0)
	for _e in range(25):
		await tree.process_frame
	await _save_shot("14_echo_reconstruction")

	# 15. Haven Settlement & Settler NPCs
	player.global_position = Vector3(13.8, world._terrain_height(13.8, -50.8) + 0.2, -50.8)
	player.rotation.y = deg_to_rad(-92.0)
	player.head.rotation.x = deg_to_rad(-4.0)
	for _h in range(10):
		await tree.process_frame
	await _save_shot("15_haven_settlement")

	# 16. Halo Observation Station & Sentinel Defenders
	player.global_position = Vector3(-8.5, world._terrain_height(-8.5, -67.5) + 0.3, -67.5)
	player.rotation.y = deg_to_rad(18.0)
	player.head.rotation.x = deg_to_rad(4.0)
	for _s in range(10):
		await tree.process_frame
	await _save_shot("16_halo_station_ending")

	# 8. Nighttime Environment (unobstructed view past ruined arch, pause menu cleared)
	GameState.set_paused(false)
	if game.pause_menu:
		game.pause_menu.hide_menu()
	world.atmosphere.apply_preset(AtmosphereController.TimePreset.NIGHT)
	player.global_position = Vector3(3.4, world._terrain_height(3.4, -36.5) + 0.1, -36.5)
	player.rotation.y = deg_to_rad(14.0)
	player.head.rotation.x = deg_to_rad(6.0)
	for _i in range(6):
		await tree.process_frame
	await _save_shot("08_night_environment")

	tree.quit(0)
