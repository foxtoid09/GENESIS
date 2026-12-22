extends Node
## Comprehensive E2E verification suite covering Milestone 1 + Batches A-F (Movement, Stats, Inventory, Crafting, Combat, AI, NPCs, Quests, Echo, Save/Load).
## Run: godot_console --path . res://tests/TestRunner.tscn

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		_failures += 1
	else:
		print("PASS: " + msg)


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("=== GENESIS Chapter 1 Full Verification ===")

	_assert(SettingsManager != null, "SettingsManager autoload active")
	_assert(GameState != null, "GameState autoload active")
	_assert(QuestManager != null, "QuestManager autoload active")
	QuestManager.reset_for_new_game()

	# 1. MainMenu & Continue button presence
	var menu_res: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	_assert(menu_res != null, "MainMenu.tscn loads")
	if menu_res:
		var menu := menu_res.instantiate()
		get_tree().root.add_child(menu)
		_assert(menu.has_node("Foreground/TitleLogo"), "MainMenu has Foreground/TitleLogo")
		_assert(menu.has_node("Foreground/NavStack"), "MainMenu has Foreground/NavStack")
		_assert(menu.has_node("SettingsMenu"), "MainMenu has SettingsMenu")
		menu.queue_free()

	# 2. MainGame & OvergrowthWorld instantiate
	var game_res: PackedScene = load("res://scenes/world/MainGame.tscn")
	_assert(game_res != null, "MainGame.tscn loads")
	if game_res:
		var game := game_res.instantiate()
		get_tree().root.add_child(game)
		await get_tree().process_frame
		await get_tree().process_frame

		var world := game.get_node_or_null("SubViewport/OvergrowthWorld") as OvergrowthWorld
		_assert(world != null, "OvergrowthWorld present in SubViewport")
		if world:
			var player := world.player
			_assert(player != null and player is PlayerController, "PlayerController instantiated")
			_assert(player.stats != null and player.inventory != null, "PlayerStats & InventoryComponent composed")
			_assert(player.weapon_vm != null, "WeaponViewModel attached")

			var terrain := world.get_node_or_null("OvergrowthExterior/TerrainMesh") as MeshInstance3D
			_assert(terrain != null and terrain.mesh != null, "Procedural Overgrowth terrain mesh generated")
			var terrain_col := world.get_node_or_null("OvergrowthExterior/TerrainBody/CollisionShape3D") as CollisionShape3D
			_assert(terrain_col != null and terrain_col.shape != null, "Overgrowth terrain collision shape built")

			# Sequence A: Terminal 04 boot & MIRA contact
			var term_int := world.get_node_or_null("ContainmentChamber/DataTerminal/Interactable") as Interactable
			_assert(term_int != null, "DataTerminal interactable present")
			if term_int:
				term_int.trigger_interact(player)
				_assert(GameState.discovered_logs.has("vault04_boot"), "DataTerminal records Awakening log (G-017)")
				if game.hud:
					game.hud.close_log()

			# Sequence B: Fuse puzzle & Airlock Door
			var door := world.get_node_or_null("ContainmentChamber/SlidingBlastDoor") as SlidingBlastDoor
			var sw := world.get_node_or_null("ContainmentChamber/AirlockSwitch/Interactable") as Interactable
			_assert(door != null and not door.is_open, "SlidingBlastDoor starts closed")
			if sw and door:
				sw.trigger_interact(player)
				_assert(not door.is_open, "Airlock requires Auxiliary Power Fuse before opening")
				player.inventory.add_item("vault_power_fuse", 1)
				sw.trigger_interact(player)
				_assert(door.is_open, "Airlock opens after installing Auxiliary Power Fuse")

			# Batch A & C: Inventory atomic checks & Crafting
			var inv := player.inventory
			inv.add_item("scrap_metal", 3)
			inv.add_item("elec_parts", 2)
			inv.add_item("bio_sample", 2)
			_assert(inv.get_count("scrap_metal") == 3, "Inventory tracks item counts accurately")
			_assert(not inv.remove_item("scrap_metal", 10), "Inventory atomic remove prevents underflow/partial loss")
			_assert(inv.get_count("scrap_metal") == 3, "Failed atomic remove preserves full quantity")
			var craft_r := CraftingDatabase.get_all()[0] # medkit_basic
			_assert(CraftingDatabase.craft(craft_r, inv, player.stats, false), "Field crafting creates Field Medkit")
			_assert(inv.has_item("medkit_basic", 1), "Crafted Field Medkit added to inventory")

			# Batch A: Survival Stats & Consumable usage
			player.stats.take_damage(30.0, "test")
			_assert(is_equal_approx(player.stats.health, 70.0), "PlayerStats takes damage cleanly")
			inv.use_item_by_id("medkit_basic", player.stats)
			_assert(player.stats.health > 99.0, "Using Field Medkit restores player health")

			# Batch B: Weapons & Enemy AI combat + electrical stun
			inv.add_item("baton_shock", 1)
			inv.add_item("pistol_service", 1)
			inv.add_item("ammo_9mm", 12)
			inv.equip_weapon("pistol_service")
			_assert(player.weapon_vm.visible and inv.equipped_weapon_id == "pistol_service", "Equipping Service Pistol shows WeaponViewModel")
			var enemies := get_tree().get_nodes_in_group("enemies")
			_assert(enemies.size() >= 4, "Enemy encounters populated (%d)" % enemies.size())
			var sent: EnemySentinel = null
			for e in enemies:
				if e is EnemySentinel:
					sent = e
					break
			_assert(sent != null, "Sentinel Drone enemy spawned")
			if sent:
				var hp0 := sent.health
				sent.take_damage(30.0, "electrical")
				_assert(sent.health < hp0 and sent.state == EnemyBase.State.STAGGER, "Electrical attack damages & stuns Sentinel Drone")

			# Batch D: Haven NPCs & Dialogue/Quests
			var npcs := get_tree().get_nodes_in_group("npcs")
			_assert(npcs.size() == 4, "All 4 Haven NPCs spawned (Elias, Lyra, Silas, Nara)")
			var campfire := world.get_node_or_null("OvergrowthExterior/HavenSettlement/CampfireNode")
			_assert(world.get_node_or_null("OvergrowthExterior/HavenSettlement") != null, "Haven Settlement built")

			# Batch E: Echo Activation & Relay Cache Unlock & Story Completion
			var echoes := get_tree().get_nodes_in_group("echo_nodes")
			_assert(echoes.size() >= 1, "Overgrowth Echo node present")
			if not echoes.is_empty():
				var echo := echoes[0] as EchoNode
				_assert(echo.activate(player), "Echo Reconstruction activates with suit energy")
				if game.hud:
					game.hud.close_log()
				_assert(bool(GameState.get_flag("echo_relay_01_solved", false)), "Echo sets unlock flag for Relay Cache")

			# Progress through Chapter Quests A-F cleanly
			var cache := world.find_child("*LootContainer*", true, false)
			player.inventory.add_item("echo_cipher_core", 1)
			QuestManager.report_event("location", "loc_monolith_ruins", 1)
			QuestManager.report_event("location", "loc_haven", 1)
			QuestManager.report_event("talk", "npc_elias", 1)
			QuestManager.report_event("location", "loc_halo_station", 1)
			QuestManager.report_event("interact", "halo_operator_term", 1)
			_assert(QuestManager.completed_quests.has("q04_sleeping_giant"), "Chapter 1 Sleeping Giant quest completes on Operator Terminal")
			_assert(QuestManager.active_quests.has("q05_halo_horizon"), "Next Chapter objective (Investigate the Halo) issued")

			# Batch F: Save & Load Roundtrip
			player.global_position = Vector3(18.5, 0.5, -51.0)
			_assert(SaveSystem.save_game(get_tree(), "test_slot"), "SaveSystem writes versioned save JSON")
			player.global_position = Vector3(0.0, 0.5, 0.0)
			var loaded := SaveSystem.load_game_data("test_slot")
			_assert(not loaded.is_empty() and SaveSystem.apply_loaded_state(get_tree(), loaded), "SaveSystem loads & restores state")
			_assert(player.global_position.distance_to(Vector3(18.5, 0.5, -51.0)) < 0.1, "Player position accurately restored from save")

			# Batch A: Windowed Mouse Look & Flashlight checks
			if DisplayServer.get_name() != "headless":
				var yaw_before := player.rotation.y
				var pitch_before := player.head.rotation.x
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(120.0, -80.0)
				Input.parse_input_event(motion)
				await get_tree().process_frame
				_assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Mouse mode is CAPTURED")
				_assert(not is_equal_approx(yaw_before, player.rotation.y), "Mouse X rotates player yaw")
				_assert(not is_equal_approx(pitch_before, player.head.rotation.x), "Mouse Y rotates camera pitch")
			else:
				print("SKIP (headless): mouse capture requires windowed DisplayServer")

			var lamp_before := player.flashlight.visible
			var f_key := InputEventAction.new()
			f_key.action = "flashlight"
			f_key.pressed = true
			Input.parse_input_event(f_key)
			await get_tree().process_frame
			_assert(player.flashlight.visible != lamp_before, "Flashlight key toggles suit lamp")

			# Benchmark Rig, Skeletal Animation & Weapon Socket Validation
			var lyra_npc: NpcController = null
			for n in get_tree().get_nodes_in_group("npcs"):
				if n is NpcController and n.npc_id == "npc_lyra":
					lyra_npc = n as NpcController
					break
			_assert(lyra_npc != null and lyra_npc.model_path.ends_with("npc_lyra.glb"), "Lyra uses dedicated benchmark npc_lyra.glb")
			var lyra_skel := lyra_npc.find_child("*Skeleton3D*", true, false) as Skeleton3D if lyra_npc else null
			_assert(lyra_skel != null and lyra_skel.get_bone_count() >= 18, "Lyra humanoid Skeleton3D imported (>=18 bones)")
			var lyra_ap := lyra_npc.find_child("*AnimationPlayer*", true, false) as AnimationPlayer if lyra_npc else null
			_assert(lyra_ap != null and lyra_ap.has_animation("idle_breathing") and lyra_ap.has_animation("walk") and lyra_ap.has_animation("talk_gesture"), "Lyra animations imported (idle_breathing, walk, talk_gesture)")

			var vm := player.weapon_vm
			_assert(vm != null and vm._arm_skel != null and vm._arm_skel.find_bone("WeaponSocket.R") >= 0, "FP Arms rigged with WeaponSocket.R")
			_assert(vm._arm_anim != null and vm._arm_anim.has_animation("pistol_idle") and vm._arm_anim.has_animation("pistol_fire") and vm._arm_anim.has_animation("pistol_reload"), "FP Arms pistol animation clips present")
			player.inventory.equip_weapon("pistol_service")
			await get_tree().process_frame
			_assert(vm._weapon_socket != null and vm._weapon_socket.get_child_count() > 0, "Service Pistol mounts inside WeaponSocket.R")
			_assert(vm._weapon_anim != null and vm._weapon_anim.has_animation("fire") and vm._weapon_anim.has_animation("reload"), "Service Pistol mechanical slide/mag animations active")

		game.queue_free()
		await get_tree().process_frame

	# Allow the dummy audio driver to release queued WAV playbacks after teardown.
	if DisplayServer.get_name() == "headless":
		QuestManager._sfx_player.stop()
		await get_tree().create_timer(0.25, true, false, true).timeout

	print("=== Completed with %d failure(s) ===" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
