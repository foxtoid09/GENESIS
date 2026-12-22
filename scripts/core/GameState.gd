extends Node
## Minimal global game-state coordinator for scene transitions and pause state.

signal pause_toggled(is_paused: bool)
signal log_discovered(title: String, body: String)
signal toast_posted(text: String)

const WORLD_SCENE_PATH := "res://scenes/world/MainGame.tscn"
const MAIN_MENU_PATH := "res://scenes/ui/MainMenu.tscn"

var is_paused: bool = false
var discovered_logs: Array[String] = []
var collected_pickups: Array[String] = []
var opened_containers: Array[String] = []
var discovered_locations: Array[String] = []
var dead_enemies: Array[String] = []
var world_flags: Dictionary = {}
var near_workbench: bool = false
var pending_load_slot: String = ""
var session_playtime_sec: float = 0.0


func _process(delta: float) -> void:
	if not is_paused and get_tree().current_scene and get_tree().current_scene.name == "MainGame":
		session_playtime_sec += delta


func start_new_game(slot: String = "") -> void:
	is_paused = false
	get_tree().paused = false
	discovered_logs.clear()
	collected_pickups.clear()
	opened_containers.clear()
	discovered_locations.clear()
	dead_enemies.clear()
	world_flags.clear()
	near_workbench = false
	pending_load_slot = slot
	session_playtime_sec = 0.0
	get_tree().change_scene_to_file("res://awakening/Awakening.tscn")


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


func record_toast(text: String) -> void:
	toast_posted.emit(text)


func has_collected_pickup(id: String) -> bool:
	return collected_pickups.has(id)


func mark_pickup_collected(id: String) -> void:
	if id != "" and not collected_pickups.has(id):
		collected_pickups.append(id)


func has_opened_container(id: String) -> bool:
	return opened_containers.has(id)


func mark_container_opened(id: String) -> void:
	if id != "" and not opened_containers.has(id):
		opened_containers.append(id)


func set_flag(flag_name: String, val: Variant = true) -> void:
	world_flags[flag_name] = val


func get_flag(flag_name: String, default_val: Variant = false) -> Variant:
	return world_flags.get(flag_name, default_val)
