class_name PauseMenu
extends CanvasLayer
## In-game pause menu with Resume, Settings, and Return to Title.

@onready var main_panel: Control = $MainPanel
@onready var settings_menu: SettingsMenu = $SettingsMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings_menu.visible = false
	settings_menu.closed.connect(func() -> void:
		main_panel.visible = true
	)


func show_menu() -> void:
	visible = true
	main_panel.visible = true
	settings_menu.visible = false


func hide_menu() -> void:
	visible = false
	settings_menu.visible = false


func _on_resume_pressed() -> void:
	hide_menu()
	GameState.set_paused(false)


func _on_settings_pressed() -> void:
	main_panel.visible = false
	settings_menu.sync_from_settings()
	settings_menu.visible = true


func _on_main_menu_pressed() -> void:
	GameState.return_to_main_menu()
