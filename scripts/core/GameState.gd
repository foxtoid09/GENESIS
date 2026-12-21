extends Node
## Minimal global game-state coordinator for scene transitions and pause state.

signal pause_toggled(is_paused: bool)
signal log_discovered(title: String, body: String)

const WORLD_SCENE_PATH := "res://scenes/world/MainGame.tscn"
const MAIN_MENU_PATH := "res://scenes/ui/MainMenu.tscn"

var is_paused: bool = false
var discovered_logs: Array[String] = []


func start_new_game() -> void:
	is_paused = false
	get_tree().paused = false
	discovered_logs.clear()
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


func return_to_main_menu() -> void:
	is_paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_PATH)


func set_paused(paused: bool) -> void:
	is_paused = paused
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	pause_toggled.emit(paused)


func record_log(log_id: String, title: String, body: String) -> void:
	if not discovered_logs.has(log_id):
		discovered_logs.append(log_id)
	log_discovered.emit(title, body)
