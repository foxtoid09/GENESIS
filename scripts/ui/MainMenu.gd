extends Control
## Reference-accurate atmospheric GENESIS Main Menu with dedicated 3D Overgrowth vista, intro reveal, audio, and sub-screens.

@onready var bg_container: SubViewportContainer = $BgViewportContainer
@onready var bg_viewport: SubViewport = $BgViewportContainer/BgViewport
@onready var static_fallback: TextureRect = $StaticFallback
@onready var foreground: Control = $Foreground
@onready var title_logo: HBoxContainer = $Foreground/TitleLogo
@onready var tagline: Label = $Foreground/Tagline
@onready var nav_stack: VBoxContainer = $Foreground/NavStack
@onready var continue_item: NavMenuItem = $Foreground/NavStack/ContinueItem
@onready var new_game_item: NavMenuItem = $Foreground/NavStack/NewGameItem
@onready var fade_curtain: ColorRect = $FadeCurtain

@onready var credits_panel: Control = $CreditsPanel
@onready var save_load_panel: SaveLoadPanel = $SaveLoadPanel
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var confirm_dialog: ConfirmDialog = $ConfirmDialog
@onready var ambience_player: AudioStreamPlayer = $AmbiencePlayer

var _intro_tween: Tween = null
var _pending_confirm: Callable = Callable()


func _ready() -> void:
	theme = GenesisTheme.get_theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var has_any_save := SaveSystem.get_latest_available_slot() != ""
	continue_item.disabled = not has_any_save

	settings_menu.visible = false
	save_load_panel.visible = false
	credits_panel.visible = false
	confirm_dialog.visible = false

	settings_menu.closed.connect(_on_subscreen_closed)
	save_load_panel.closed.connect(_on_subscreen_closed)
	save_load_panel.slot_loaded.connect(_on_slot_loaded)
	confirm_dialog.confirmed.connect(func() -> void:
		if _pending_confirm.is_valid():
			_pending_confirm.call()
	)

	SettingsManager.settings_changed.connect(_sync_backdrop_mode)
	_sync_backdrop_mode()
	_setup_audio()
	_focus_default_item()
	_play_intro_reveal()


func _sync_backdrop_mode() -> void:
	var use_static := SettingsManager.menu_static_bg and FileAccess.file_exists("res://assets/textures/menu_fallback.png")
	bg_container.visible = not use_static
	static_fallback.visible = use_static
	if use_static:
		static_fallback.texture = load("res://assets/textures/menu_fallback.png") as Texture2D


func _setup_audio() -> void:
	var st := load("res://assets/audio/menu_ambience.wav") as AudioStream
	if st and ambience_player:
		ambience_player.stream = st
		if AudioServer.get_bus_index("Ambient") >= 0:
			ambience_player.bus = "Ambient"
		ambience_player.finished.connect(ambience_player.play)
		ambience_player.play()


func _focus_default_item() -> void:
	var first := new_game_item if continue_item.disabled else continue_item
	for ch in nav_stack.get_children():
		if ch is NavMenuItem:
			ch.set_selected(ch == first, true)
	if first:
		first.grab_focus()


func _play_intro_reveal() -> void:
	if SettingsManager.reduced_motion:
		fade_curtain.visible = false
		return
	fade_curtain.visible = true
	fade_curtain.color.a = 1.0
	title_logo.modulate.a = 0.0
	tagline.modulate.a = 0.0
	nav_stack.modulate.a = 0.0

	_intro_tween = create_tween()
	_intro_tween.tween_property(fade_curtain, "color:a", 0.0, 0.55)
	_intro_tween.parallel().tween_property(title_logo, "modulate:a", 1.0, 0.45).set_delay(0.10)
	_intro_tween.parallel().tween_property(tagline, "modulate:a", 1.0, 0.40).set_delay(0.22)
	_intro_tween.parallel().tween_property(nav_stack, "modulate:a", 1.0, 0.40).set_delay(0.30)
	_intro_tween.finished.connect(func() -> void:
		fade_curtain.visible = false
	)


func skip_intro_instant() -> void:
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
	fade_curtain.visible = false
	title_logo.modulate.a = 1.0
	tagline.modulate.a = 1.0
	nav_stack.modulate.a = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if fade_curtain.visible and (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		skip_intro_instant()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if credits_panel.visible:
			_on_credits_close_pressed()
			get_viewport().set_input_as_handled()
		elif save_load_panel.visible:
			save_load_panel.close_panel()
			get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
	var slot := SaveSystem.get_latest_available_slot()
	if slot != "":
		_on_slot_loaded(slot)


func _on_slot_loaded(slot_name: String) -> void:
	GameState.pending_load_slot = slot_name
	get_tree().paused = false
	GameState.is_paused = false
	get_tree().change_scene_to_file(GameState.WORLD_SCENE_PATH)


func _on_new_game_pressed() -> void:
	QuestManager.reset_for_new_game()
	GameState.start_new_game()


func _on_load_game_pressed() -> void:
	foreground.visible = false
	save_load_panel.open_panel(SaveLoadPanel.Mode.LOAD_ONLY)


func _on_settings_pressed() -> void:
	foreground.visible = false
	settings_menu.sync_from_settings()
	settings_menu.visible = true


func _on_credits_pressed() -> void:
	foreground.visible = false
	credits_panel.visible = true


func _on_credits_close_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	credits_panel.visible = false
	_on_subscreen_closed()


func _on_subscreen_closed() -> void:
	foreground.visible = true
	continue_item.disabled = SaveSystem.get_latest_available_slot() == ""
	_focus_default_item()


func _on_exit_pressed() -> void:
	_pending_confirm = func() -> void:
		get_tree().quit()
	confirm_dialog.ask("EXIT GENESIS", "Terminate session and close GENESIS?", "EXIT GAME")
