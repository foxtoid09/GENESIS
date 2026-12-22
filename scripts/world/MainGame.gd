extends Control
## Root gameplay scene hosting the retro SubViewport, post-processing shader, HUD, and Pause menu.

@onready var sub_viewport: SubViewport = $SubViewport
@onready var screen_display: TextureRect = $ScreenDisplay
@onready var hud: HudController = $GameplayHUD
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var debug_overlay: DebugOverlay = $DebugOverlay
@onready var world: OvergrowthWorld = $SubViewport/OvergrowthWorld


func _ready() -> void:
	SettingsManager.settings_changed.connect(_apply_retro_pipeline)
	get_viewport().size_changed.connect(_apply_retro_pipeline)
	_apply_retro_pipeline()

	var player: PlayerController = world.player
	if player and hud:
		hud.bind_player(player.stats, player.inventory)
		hud.add_to_group("field_hud")
		hud.journal_panel.bind_science(world.lab)
		if player.weapon_vm:
			player.weapon_vm.weapon_state_changed.connect(hud.set_weapon_status)
		player.interactable_focused.connect(hud.show_prompt)
		player.interactable_unfocused.connect(hud.hide_prompt)
		player.echo_pulse_requested.connect(_on_player_echo_pulse)
		player.surface_changed.connect(func(is_interior: bool) -> void:
			hud.set_zone_label(is_interior)
			if not is_interior:
				hud.show_context_hint("[E] Gather flint and reeds  ·  [J] Journal → Science  ·  [Q] Echo  ·  [Tab] Inventory", 4.5)
		)
		hud.respawn_clicked.connect(_on_respawn_clicked)
		for npc in get_tree().get_nodes_in_group("npcs"):
			if npc is NpcController:
				npc.talk_requested.connect(hud.open_dialogue)

	if GameState.pending_load_slot != "":
		var data := SaveSystem.load_game_data(GameState.pending_load_slot)
		GameState.pending_load_slot = ""
		if not data.is_empty():
			SaveSystem.apply_loaded_state(get_tree(), data)
	elif QuestManager.active_quests.is_empty() and QuestManager.completed_quests.is_empty():
		QuestManager.reset_for_new_game()

	if pause_menu:
		pause_menu.hide_menu()
	if debug_overlay:
		debug_overlay.setup(sub_viewport, screen_display, world)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and debug_overlay:
		match event.keycode:
			KEY_F3:
				debug_overlay.toggle_overlay()
				get_viewport().set_input_as_handled()
				return
			KEY_F4:
				if debug_overlay.visible:
					debug_overlay.cycle_draw_mode()
					get_viewport().set_input_as_handled()
					return
			KEY_F6:
				if debug_overlay.visible:
					debug_overlay.toggle_bypass_retro()
					get_viewport().set_input_as_handled()
					return
			KEY_F7:
				if debug_overlay.visible:
					debug_overlay.toggle_bypass_water()
					get_viewport().set_input_as_handled()
					return
			KEY_F8:
				if debug_overlay.visible:
					debug_overlay.toggle_bypass_fog()
					get_viewport().set_input_as_handled()
					return
			KEY_F9:
				if debug_overlay.visible:
					debug_overlay.toggle_ai_debug()
					get_viewport().set_input_as_handled()
					return

	if world.lab.placement.preview and (event.is_action_pressed("pause") or event.is_action_pressed("journal") or event.is_action_pressed("inventory")):
		world.lab.placement.cancel()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		if not GameState.is_paused and hud:
			hud.toggle_inventory()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("journal"):
		if not GameState.is_paused and hud:
			hud.toggle_journal()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("pause"):
		if hud and hud.close_top_modal():
			get_viewport().set_input_as_handled()
			return
		GameState.set_paused(not GameState.is_paused)
		if pause_menu:
			if GameState.is_paused:
				pause_menu.show_menu()
			else:
				pause_menu.hide_menu()
		get_viewport().set_input_as_handled()
		return

	if GameState.is_paused or (hud and hud.is_any_modal_open()):
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return

	if sub_viewport:
		sub_viewport.push_input(event)


func _apply_retro_pipeline() -> void:
	var win_size := Vector2(DisplayServer.window_get_size()) if DisplayServer.get_name() != "headless" else Vector2(1280.0, 720.0)
	if win_size.x < 320.0 or win_size.y < 180.0:
		win_size = Vector2(1280.0, 720.0)
	var scale := SettingsManager.render_scale
	sub_viewport.size = Vector2i(
		maxi(320, int(round(win_size.x * scale))),
		maxi(180, int(round(win_size.y * scale)))
	)
	var msaa := Viewport.MSAA_DISABLED
	if SettingsManager.msaa_mode == 1:
		msaa = Viewport.MSAA_2X
	elif SettingsManager.msaa_mode == 2:
		msaa = Viewport.MSAA_4X
	sub_viewport.msaa_3d = msaa
	var mat := screen_display.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("retro_enabled", SettingsManager.retro_enabled)
		mat.set_shader_parameter("dither_enabled", SettingsManager.dither_enabled)
		mat.set_shader_parameter("film_grain_strength", 0.018 if SettingsManager.film_grain_enabled else 0.0)
		mat.set_shader_parameter("pixel_grid_scale", SettingsManager.pixel_grid_scale)
	screen_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if (SettingsManager.texture_filter_nearest and SettingsManager.retro_enabled) else CanvasItem.TEXTURE_FILTER_LINEAR


func _on_player_echo_pulse() -> void:
	if not world or not world.player:
		return
	var ppos := world.player.global_position
	var nearest: EchoNode = null
	var best_d := 8.5
	for e in get_tree().get_nodes_in_group("echo_nodes"):
		if e is EchoNode:
			var d := ppos.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				nearest = e
	if nearest:
		nearest.activate(world.player)
	else:
		GameState.record_toast("No Genesis Echo anomaly in range.")


func _on_respawn_clicked() -> void:
	if not world or not world.player:
		return
	var auto_slot := SaveSystem.get_latest_available_slot()
	if auto_slot != "":
		var data := SaveSystem.load_game_data(auto_slot)
		if not data.is_empty():
			SaveSystem.apply_loaded_state(get_tree(), data)
			if world.player.stats:
				world.player.stats.respawn()
			return
	world.player.global_position = Vector3(1.5, 0.1, 2.5)
	if world.player.stats:
		world.player.stats.respawn()
