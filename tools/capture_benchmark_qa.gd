extends Node

func _ready() -> void:
	call_deferred("_run")

func _snap(vp: Viewport, out_path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := vp.get_texture().get_image()
	if img:
		img.save_png(out_path)
		print("Saved benchmark studio shot -> " + out_path.get_file())

func _run() -> void:
	var tree := get_tree()
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var out_dir := "C:/Users/alein/.gemini/antigravity/scratch/GENESIS/tools/screenshots/benchmark"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var insp_sc := load("res://tools/AssetInspector.tscn") as PackedScene
	var insp := insp_sc.instantiate() as AssetInspector
	tree.root.add_child(insp)
	await tree.process_frame
	await tree.process_frame

	var vp := tree.root.get_viewport()

	# 1. LYRA — Front, 3/4, Side, Face Closeup, Wireframe, Walk Animation Frame
	insp.load_asset_index(0)
	insp.set_camera_view(0.0, -4.0, 2.83, 0.89)
	await _snap(vp, out_dir + "/bench_lyra_front.png")

	insp.set_camera_view(35.0, -10.0, 2.83, 0.92)
	await _snap(vp, out_dir + "/bench_lyra_3q.png")

	insp.set_camera_view(90.0, -4.0, 2.83, 0.90)
	await _snap(vp, out_dir + "/bench_lyra_side.png")

	insp.set_camera_view(18.0, -2.0, 0.72, 1.54)
	await _snap(vp, out_dir + "/bench_lyra_face_closeup.png")

	insp.wire_btn.button_pressed = true
	insp.set_camera_view(35.0, -10.0, 2.83, 0.92)
	await _snap(vp, out_dir + "/bench_lyra_wireframe.png")
	insp.wire_btn.button_pressed = false

	insp._play_anim("walk")
	insp._on_slider_scrubbed(0.25)
	insp._on_play_toggled()
	insp.set_camera_view(50.0, -8.0, 2.83, 0.88)
	await _snap(vp, out_dir + "/bench_lyra_walk_pose.png")

	# 2. GENESIS SERVICE PISTOL — Idle 3/4 & Side
	insp.load_asset_index(1)
	insp._play_anim("idle")
	insp.set_camera_view(132.0, -14.0, 0.36, 0.02)
	await _snap(vp, out_dir + "/bench_pistol_3q.png")

	insp.set_camera_view(90.0, -2.0, 0.34, 0.01)
	await _snap(vp, out_dir + "/bench_pistol_side.png")

	# 3. FIRST-PERSON ARMS + PISTOL — First-Person View & 3/4 Grip Closeup
	insp.load_asset_index(2)
	insp._play_anim("pistol_idle")
	insp.set_camera_target(Vector3(0.08, -0.08, -0.35), 0.0, 0.0, 0.35)
	await _snap(vp, out_dir + "/bench_fp_arms_eye.png")

	insp.set_camera_target(Vector3(0.14, -0.14, -0.36), 55.0, -20.0, 0.48)
	await _snap(vp, out_dir + "/bench_fp_arms_grip_closeup.png")

	insp.queue_free()
	await tree.process_frame

	# 4. LIVE IN-GAME BENCHMARK SCREENSHOTS (Overgrowth daylight, Chamber 04, Lyra Haven & Dialogue, Reload pose)
	var game_res := load("res://scenes/world/MainGame.tscn") as PackedScene
	var game := game_res.instantiate() as Control
	tree.root.add_child(game)
	for _f in range(8):
		await tree.process_frame

	var world := game.get_node("SubViewport/OvergrowthWorld") as OvergrowthWorld
	var player := world.player
	var hud := game.get_node("GameplayHUD") as HudController
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.set_paused(false)
	var pause_menu := game.get_node_or_null("PauseMenu") as Control
	if pause_menu != null:
		pause_menu.visible = false
	var confirm_dialog := game.get_node_or_null("PauseMenu/ConfirmDialog") as Control
	if confirm_dialog != null:
		confirm_dialog.visible = false

	player.inventory.add_item("pistol_service", 1)
	player.inventory.add_item("ammo_9mm", 24)
	player.inventory.equip_weapon("pistol_service")
	# Wait for equip animation to settle into pistol_idle
	for _f in range(32):
		await tree.process_frame

	# 4a. FP Arms + Pistol in Containment Chamber 04 lighting
	player.global_position = Vector3(0.4, 0.05, 1.2)
	player.rotation.y = deg_to_rad(-18.0)
	player.head.rotation.x = deg_to_rad(-4.0)
	await _snap(vp, out_dir + "/bench_ingame_fp_pistol_chamber.png")

	# 4b. FP Arms + Pistol outdoors in Overgrowth trail lighting + Halo skyline
	world.airlock_door.set_open(true)
	player.global_position = Vector3(1.5, world._terrain_height(1.5, -21.0) + 0.15, -21.0)
	player.rotation.y = deg_to_rad(-8.0)
	player.head.rotation.x = deg_to_rad(3.0)
	await _snap(vp, out_dir + "/bench_ingame_fp_pistol_overgrowth.png")

	# 4c. FP Arms + Pistol mid-reload animation demonstration
	player.weapon_vm._mags["pistol_service"] = 8
	player.weapon_vm.try_reload()
	for _f in range(14):
		await tree.process_frame
	await _snap(vp, out_dir + "/bench_ingame_fp_pistol_reload.png")
	for _f in range(55):
		await tree.process_frame

	# 4d. Lyra in Haven Settlement (environmental lighting) + Dialogue talking animation
	var lyra: NpcController = null
	for n in tree.get_nodes_in_group("npcs"):
		if n is NpcController and n.npc_id == "npc_lyra":
			lyra = n as NpcController
			break
	if lyra:
		var lp := lyra.global_position
		player.global_position = lp + Vector3(0.45, 0.0, 1.55)
		var look_dir := (lp - player.global_position)
		player.rotation.y = atan2(-look_dir.x, -look_dir.z)
		player.head.rotation.x = deg_to_rad(-3.0)
		player.weapon_vm.visible = false
		# Let Lyra turn cleanly to face player & enter relaxed idle_breathing
		for _f in range(30):
			await tree.process_frame
		await _snap(vp, out_dir + "/bench_ingame_lyra_haven.png")

		hud.open_dialogue(lyra)
		for _f in range(18):
			await tree.process_frame
		await _snap(vp, out_dir + "/bench_ingame_lyra_dialogue.png")
		hud.dialogue_ui.close_dialogue()

	game.queue_free()
	tree.quit(0)
