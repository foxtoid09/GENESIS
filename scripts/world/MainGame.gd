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
		player.interactable_focused.connect(hud.show_prompt)
		player.interactable_unfocused.connect(hud.hide_prompt)
		player.surface_changed.connect(func(is_interior: bool) -> void:
			hud.set_zone_label(is_interior)
			if not is_interior:
				hud.show_context_hint("Explore the Overgrowth · [E] Inspect ancient structures", 4.5)
		)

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

	if event.is_action_pressed("pause"):
		if hud and hud.is_log_open():
			hud.close_log()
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

	if GameState.is_paused or (hud and hud.is_log_open()):
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return

	if sub_viewport:
		sub_viewport.push_input(event)


func _apply_retro_pipeline() -> void:
	var win_size := Vector2(get_viewport().get_visible_rect().size)
	if win_size.x < 320.0 or win_size.y < 180.0:
		win_size = Vector2(1280.0, 720.0)
	var scale := SettingsManager.render_scale
	sub_viewport.size = Vector2i(
		maxi(320, int(round(win_size.x * scale))),
		maxi(180, int(round(win_size.y * scale)))
	)
	var mat := screen_display.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("retro_enabled", SettingsManager.retro_enabled)
		mat.set_shader_parameter("dither_enabled", SettingsManager.dither_enabled)
		mat.set_shader_parameter("film_grain_strength", 0.018 if SettingsManager.film_grain_enabled else 0.0)
		mat.set_shader_parameter("pixel_grid_scale", 1.0)
	screen_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if (SettingsManager.texture_filter_nearest and SettingsManager.retro_enabled) else CanvasItem.TEXTURE_FILTER_LINEAR
