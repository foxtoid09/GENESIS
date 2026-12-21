extends Node
## Multi-resolution UI QA capture suite verifying Main Menu (720p/1080p/1440p), Settings, Save/Load, Pause, HUD, Inventory, Dialogue, Journal & Terminal.

var _out_dir: String


func _ready() -> void:
	_out_dir = ProjectSettings.globalize_path("res://tools/screenshots/")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _snap(filename: String) -> void:
	var tree := get_tree()
	for _i in range(4):
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
		print("Saved UI QA screenshot: ", filename)


func _run() -> void:
	var tree := get_tree()

	# 1. MainMenu at 720p, 1080p, 1440p
	var menu_res := load("res://scenes/ui/MainMenu.tscn") as PackedScene
	for spec in [[Vector2i(1280, 720), "ui_main_menu_720p.png"], [Vector2i(1920, 1080), "ui_main_menu_1080p.png"], [Vector2i(2560, 1440), "ui_main_menu_1440p.png"]]:
		DisplayServer.window_set_size(spec[0])
		var menu := menu_res.instantiate()
		tree.root.add_child(menu)
		for _f in range(5):
			await tree.process_frame
		if menu.has_method("skip_intro_instant"):
			menu.skip_intro_instant()
		var cont := menu.get_node_or_null("Foreground/NavStack/ContinueItem") as NavMenuItem
		if cont:
			cont.disabled = false
			cont.set_selected(true, true)
		await _snap(spec[1])
		menu.queue_free()
		await tree.process_frame

	# 2. Settings & Load Game overlays at 1080p
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var m2 := menu_res.instantiate()
	tree.root.add_child(m2)
	for _f in range(4):
		await tree.process_frame
	if m2.has_method("skip_intro_instant"):
		m2.skip_intro_instant()
	m2._on_settings_pressed()
	await _snap("ui_settings_screen.png")
	m2.settings_menu._on_back_pressed()
	m2._on_load_game_pressed()
	await _snap("ui_load_game_screen.png")
	m2.queue_free()
	await tree.process_frame

	# 3. Gameplay HUD, Inventory (3D icons), Dialogue, Journal, Terminal & Pause at 1080p
	var game_res := load("res://scenes/world/MainGame.tscn") as PackedScene
	var game := game_res.instantiate() as Control
	tree.root.add_child(game)
	for _f in range(8):
		await tree.process_frame

	var world := game.get_node("SubViewport/OvergrowthWorld") as OvergrowthWorld
	var player := world.player
	var hud := game.get_node("GameplayHUD") as HudController
	var pause_menu := game.get_node("PauseMenu") as PauseMenu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	player.inventory.add_item("baton_shock", 1)
	player.inventory.add_item("pistol_service", 1)
	player.inventory.add_item("scattergun_ind", 1)
	player.inventory.add_item("medkit_basic", 2)
	player.inventory.add_item("ration_pack", 2)
	player.inventory.add_item("water_purified", 2)
	player.inventory.add_item("ammo_9mm", 18)
	player.inventory.add_item("genesis_fragment", 2)
	player.inventory.equip_weapon("pistol_service")
	player.stats.take_damage(25.0, "qa")
	player.stats.consume_stamina(22.0)

	world.airlock_door.set_open(true)
	player.global_position = Vector3(1.5, world._terrain_height(1.5, -21.0) + 0.15, -21.0)
	player.rotation.y = deg_to_rad(-8.0)
	player.head.rotation.x = deg_to_rad(3.0)
	await _snap("ui_gameplay_hud.png")

	# Inventory with 3D icons
	hud.toggle_inventory()
	await _snap("ui_inventory_3d_icons.png")
	hud.toggle_inventory()

	# Journal
	hud.toggle_journal()
	await _snap("ui_journal_screen.png")
	hud.toggle_journal()

	# Terminal log
	GameState.record_log("qa_term", "GENESIS BIOLOGICAL RECONSTRUCTION FACILITY", "SUBJECT: G-017\nSTATUS: CONSCIOUS\nMEMORY INTEGRITY: 4%\nRECONSTRUCTION: COMPLETE\nELAPSED TIME: 347 YEARS")
	await _snap("ui_terminal_log.png")
	hud.close_log()

	# Haven NPC Dialogue strip
	player.global_position = Vector3(16.0, world._terrain_height(16.0, -49.5) + 0.15, -49.5)
	player.rotation.y = deg_to_rad(-95.0)
	var elias: NpcController = null
	for n in tree.get_nodes_in_group("npcs"):
		if n is NpcController and n.npc_id == "npc_elias":
			elias = n
			break
	if elias:
		hud.open_dialogue(elias)
		await _snap("ui_dialogue_screen.png")
		hud.dialogue_ui.close_dialogue()

	# Pause menu over live gameplay
	GameState.set_paused(true)
	pause_menu.show_menu()
	await _snap("ui_pause_menu.png")

	GameState.set_paused(false)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	game.queue_free()
	tree.quit(0)
