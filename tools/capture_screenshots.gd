extends Node
## Launches MainMenu and MainGame in a real window to capture verification screenshots.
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

	# 1. MainMenu screenshot
	var menu_res: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_res.instantiate()
	tree.root.add_child(menu)
	for _i in range(6):
		await tree.process_frame
	await _save_shot("01_main_menu")
	menu.queue_free()
	await tree.process_frame

	# 2. MainGame — Inside Containment Chamber 04 looking at Terminal & Airlock
	var game_res: PackedScene = load("res://scenes/world/MainGame.tscn")
	var game := game_res.instantiate()
	tree.root.add_child(game)
	for _i in range(8):
		await tree.process_frame

	var world := game.get_node("SubViewport/OvergrowthWorld") as OvergrowthWorld
	var player := world.player
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Shot 2: Chamber interior (looking toward terminal & closed airlock)
	player.global_position = Vector3(1.2, 0.05, 2.6)
	player.rotation.y = deg_to_rad(14.0)
	player.head.rotation.x = deg_to_rad(-4.0)
	await _save_shot("02_chamber_interior")

	# Shot 3: Open airlock & step into threshold looking at Monolith & Pylon
	world.airlock_door.set_open(true)
	for _i in range(90):
		await tree.process_frame
	player.global_position = Vector3(0.0, 0.05, -7.2)
	player.rotation.y = deg_to_rad(-6.0)
	player.head.rotation.x = deg_to_rad(2.0)
	player._update_interior_state()
	for _i in range(4):
		await tree.process_frame
	await _save_shot("03_overgrowth_threshold")

	# Shot 4: Monolith & Relay Pylon vista
	player.global_position = Vector3(-4.2, world._terrain_height(-4.2, -19.0) + 0.1, -19.0)
	player.rotation.y = deg_to_rad(-26.0)
	player.head.rotation.x = deg_to_rad(5.0)
	for _i in range(4):
		await tree.process_frame
	await _save_shot("04_monolith_vista")

	# Shot 5: Looking back at Vault 04 Bunker Facade & Ruined Arch
	player.global_position = Vector3(-2.6, world._terrain_height(-2.6, -21.5) + 0.1, -21.5)
	player.rotation.y = deg_to_rad(168.0)
	player.head.rotation.x = deg_to_rad(3.0)
	for _i in range(4):
		await tree.process_frame
	await _save_shot("05_bunker_exterior")

	tree.quit(0)
