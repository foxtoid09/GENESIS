class_name PauseMenu
extends CanvasLayer
## In-game pause menu reusing Main Menu typography, left alignment, selection indicator, and progress-loss confirmations.

@onready var main_panel: Control = $MainPanel
@onready var nav_stack: VBoxContainer = $MainPanel/NavStack
@onready var resume_item: NavMenuItem = $MainPanel/NavStack/ResumeItem
@onready var load_item: NavMenuItem = $MainPanel/NavStack/LoadItem
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var save_load_panel: SaveLoadPanel = $SaveLoadPanel
@onready var confirm_dialog: ConfirmDialog = $ConfirmDialog

var _pending_confirm: Callable = Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main_panel.theme = GenesisTheme.get_theme()
	settings_menu.visible = false
	save_load_panel.visible = false
	confirm_dialog.visible = false

	settings_menu.closed.connect(_on_sub_closed)
	save_load_panel.closed.connect(_on_sub_closed)
	save_load_panel.slot_loaded.connect(_on_slot_loaded)
	confirm_dialog.confirmed.connect(func() -> void:
		if _pending_confirm.is_valid():
			_pending_confirm.call()
	)


func show_menu() -> void:
	visible = true
	main_panel.visible = true
	settings_menu.visible = false
	save_load_panel.visible = false
	confirm_dialog.visible = false
	load_item.disabled = SaveSystem.get_latest_available_slot() == ""
	for ch in nav_stack.get_children():
		if ch is NavMenuItem:
			ch.set_selected(ch == resume_item, true)
	resume_item.grab_focus()


func hide_menu() -> void:
	visible = false
	settings_menu.visible = false
	save_load_panel.visible = false
	confirm_dialog.visible = false


func _on_sub_closed() -> void:
	show_menu()


func _on_resume_pressed() -> void:
	hide_menu()
	GameState.set_paused(false)


func _on_save_pressed() -> void:
	main_panel.visible = false
	save_load_panel.open_panel(SaveLoadPanel.Mode.SAVE_AND_LOAD)


func _on_load_pressed() -> void:
	main_panel.visible = false
	save_load_panel.open_panel(SaveLoadPanel.Mode.LOAD_ONLY)


func _on_slot_loaded(slot_name: String) -> void:
	var data := SaveSystem.load_game_data(slot_name)
	if not data.is_empty():
		SaveSystem.apply_loaded_state(get_tree(), data)
		hide_menu()
		GameState.set_paused(false)
		GameState.record_toast("Loaded Archive: " + slot_name.to_upper())


func _on_settings_pressed() -> void:
	main_panel.visible = false
	settings_menu.sync_from_settings()
	settings_menu.visible = true


func _on_main_menu_pressed() -> void:
	_pending_confirm = func() -> void:
		GameState.return_to_main_menu()
	confirm_dialog.ask("RETURN TO MAIN MENU", "Unsaved progress since your last checkpoint will be lost. Return to title screen?", "RETURN")


func _on_exit_pressed() -> void:
	_pending_confirm = func() -> void:
		get_tree().quit()
	confirm_dialog.ask("EXIT GAME", "Unsaved progress since your last checkpoint will be lost. Quit GENESIS?", "EXIT GAME")
