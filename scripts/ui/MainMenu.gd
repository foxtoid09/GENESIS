extends Control
## Main Menu with live 3D atmospheric background preview and Settings integration.

@onready var menu_panel: Control = $CenterPanel
@onready var continue_btn: Button = $CenterPanel/Margin/VBox/ContinueBtn
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var camera_pivot: Node3D = $BgViewportContainer/BgViewport/BackdropWorld/CameraPivot


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	settings_menu.visible = false
	if continue_btn:
		continue_btn.visible = SaveSystem.get_latest_available_slot() != ""
	settings_menu.closed.connect(func() -> void:
		menu_panel.visible = true
	)


func _process(delta: float) -> void:
	if camera_pivot:
		camera_pivot.rotate_y(delta * 0.14)


func _on_continue_pressed() -> void:
	var slot := SaveSystem.get_latest_available_slot()
	if slot != "":
		GameState.pending_load_slot = slot
		get_tree().paused = false
		GameState.is_paused = false
		get_tree().change_scene_to_file(GameState.WORLD_SCENE_PATH)


func _on_start_pressed() -> void:
	QuestManager.reset_for_new_game()
	GameState.start_new_game()


func _on_settings_pressed() -> void:
	menu_panel.visible = false
	settings_menu.sync_from_settings()
	settings_menu.visible = true


func _on_quit_pressed() -> void:
	get_tree().quit()
