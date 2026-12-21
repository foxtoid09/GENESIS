extends Node
## Automated headless verification suite for Milestone 1.
## Run: godot_console --headless --path . res://tests/TestRunner.tscn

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
	print("=== GENESIS Milestone 1 Verification ===")

	_assert(SettingsManager != null, "SettingsManager autoload active")
	_assert(GameState != null, "GameState autoload active")

	# 1. Verify MainMenu instantiates
	var menu_res: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	_assert(menu_res != null, "MainMenu.tscn loads")
	if menu_res:
		var menu := menu_res.instantiate()
		get_tree().root.add_child(menu)
		_assert(menu.has_node("CenterPanel"), "MainMenu has CenterPanel")
		_assert(menu.has_node("SettingsMenu"), "MainMenu has SettingsMenu")
		menu.queue_free()

	# 2. Verify MainGame & OvergrowthWorld instantiate
	var game_res: PackedScene = load("res://scenes/world/MainGame.tscn")
	_assert(game_res != null, "MainGame.tscn loads")
	if game_res:
		var game := game_res.instantiate()
		get_tree().root.add_child(game)
		await get_tree().process_frame

		var world := game.get_node_or_null("SubViewport/OvergrowthWorld")
		_assert(world != null, "OvergrowthWorld present in SubViewport")
		if world:
			var player := world.get_node_or_null("Player")
			_assert(player != null and player is PlayerController, "PlayerController instantiated")
			var terrain := world.get_node_or_null("OvergrowthExterior/TerrainMesh") as MeshInstance3D
			_assert(terrain != null and terrain.mesh != null, "Procedural Overgrowth terrain mesh generated")
			var terrain_col := world.get_node_or_null("OvergrowthExterior/TerrainBody/CollisionShape3D") as CollisionShape3D
			_assert(terrain_col != null and terrain_col.shape != null, "Overgrowth terrain collision shape built")
			var props := world.get_node_or_null("OvergrowthExterior/Props")
			_assert(props != null and props.get_child_count() > 20, "Overgrowth props populated (%d)" % (props.get_child_count() if props else 0))

			var door := world.get_node_or_null("ContainmentChamber/SlidingBlastDoor") as SlidingBlastDoor
			_assert(door != null and not door.is_open, "SlidingBlastDoor starts closed")
			var sw := world.get_node_or_null("ContainmentChamber/AirlockSwitch/Interactable") as Interactable
			_assert(sw != null and sw.can_interact(), "AirlockSwitch interactable ready")
			if sw and door:
				sw.trigger_interact(player)
				_assert(door.is_open, "AirlockSwitch opens SlidingBlastDoor")

			var term_int := world.get_node_or_null("ContainmentChamber/DataTerminal/Interactable") as Interactable
			_assert(term_int != null, "DataTerminal interactable present")
			if term_int:
				term_int.trigger_interact(player)
				_assert(GameState.discovered_logs.has("vault04_boot"), "DataTerminal records recovery log")
				if game.hud:
					game.hud.close_log()

			# 3. Verify mouse look input propagates through MainGame -> SubViewport -> PlayerController
			if DisplayServer.get_name() != "headless":
				var yaw_before := (player as Node3D).rotation.y
				var pitch_before := (player as PlayerController).head.rotation.x
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				var motion := InputEventMouseMotion.new()
				motion.relative = Vector2(120.0, -80.0)
				Input.parse_input_event(motion)
				await get_tree().process_frame
				var yaw_after := (player as Node3D).rotation.y
				var pitch_after := (player as PlayerController).head.rotation.x
				_assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Mouse mode is CAPTURED")
				_assert(not is_equal_approx(yaw_before, yaw_after), "Mouse X rotates player yaw")
				_assert(not is_equal_approx(pitch_before, pitch_after), "Mouse Y rotates camera pitch")
			else:
				print("SKIP (headless): mouse capture requires windowed DisplayServer")

			# 4. Verify flashlight input propagates through MainGame -> SubViewport -> PlayerController
			var lamp_before := (player as PlayerController).flashlight.visible
			var f_key := InputEventAction.new()
			f_key.action = "flashlight"
			f_key.pressed = true
			Input.parse_input_event(f_key)
			await get_tree().process_frame
			_assert((player as PlayerController).flashlight.visible != lamp_before, "Flashlight key toggles suit lamp")

		game.queue_free()
		await get_tree().process_frame

	print("=== Completed with %d failure(s) ===" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
