extends Control
## Root gameplay scene hosting the retro SubViewport, post-processing shader, HUD, and Pause menu.

@onready var sub_viewport: SubViewport = $ViewportContainer/SubViewport
@onready var viewport_container: SubViewportContainer = $ViewportContainer
@onready var hud: HudController = $GameplayHUD
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var world: OvergrowthWorld = $ViewportContainer/SubViewport/OvergrowthWorld


func _ready() -> void:
	SettingsManager.settings_changed.connect(_apply_retro_pipeline)
	get_viewport().size_changed.connect(_apply_retro_pipeline)
	_apply_retro_pipeline()

	var player: PlayerController = world.player
	if player and hud:
		player.interactable_focused.connect(hud.show_prompt)
		player.interactable_unfocused.connect(hud.hide_prompt)
		player.surface_changed.connect(hud.set_zone_label)

	if pause_menu:
		pause_menu.hide_menu()


func _unhandled_input(event: InputEvent) -> void:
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


func _apply_retro_pipeline() -> void:
	var win_size := Vector2(get_viewport().get_visible_rect().size)
	if win_size.x < 320.0 or win_size.y < 180.0:
		win_size = Vector2(1280.0, 720.0)
	var scale := SettingsManager.render_scale
	sub_viewport.size = Vector2i(
		maxi(320, int(round(win_size.x * scale))),
		maxi(180, int(round(win_size.y * scale)))
	)
	var mat := viewport_container.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("dither_enabled", SettingsManager.dither_enabled)
		mat.set_shader_parameter("pixel_grid_scale", 1.0 if scale >= 0.9 else 2.0)
