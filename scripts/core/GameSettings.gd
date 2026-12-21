extends Node
## Manages persistent player settings (display, retro pipeline, graphics quality, controls, audio).

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 2

const REBINDABLE_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"sprint", "crouch", "jump", "interact", "flashlight",
	"reload", "echo_pulse", "inventory", "journal"
]

var mouse_sensitivity: float = 0.0022
var fov: float = 78.0
var master_volume_db: float = -4.0
var camera_bob_enabled: bool = true
var keybindings: Dictionary = {}

# Retro & Graphics settings
var retro_enabled: bool = true
var render_scale: float = 0.70
var texture_filter_nearest: bool = true
var dither_enabled: bool = true
var vertex_snap_enabled: bool = false
var affine_enabled: bool = false
var film_grain_enabled: bool = true
var bloom_enabled: bool = true
var ssao_enabled: bool = true
var ssil_enabled: bool = false
var shadow_quality: int = 1 # 0=Off, 1=Medium, 2=High
var fog_quality: int = 1    # 0=Off, 1=Distance, 2=Volumetric
var water_quality: int = 1  # 0=Fast, 1=High
var view_distance: float = 220.0
var vegetation_density: float = 0.85
var fullscreen: bool = false
var vsync_enabled: bool = true


func _ready() -> void:
	load_settings()
	apply_all()


func apply_preset(preset_name: String) -> void:
	match preset_name:
		"Low":
			render_scale = 0.55
			bloom_enabled = false
			ssao_enabled = false
			ssil_enabled = false
			shadow_quality = 1
			fog_quality = 1
			water_quality = 0
			view_distance = 160.0
			vegetation_density = 0.55
		"Medium":
			render_scale = 0.70
			bloom_enabled = true
			ssao_enabled = true
			ssil_enabled = false
			shadow_quality = 1
			fog_quality = 1
			water_quality = 1
			view_distance = 220.0
			vegetation_density = 0.85
		"High":
			render_scale = 0.85
			bloom_enabled = true
			ssao_enabled = true
			ssil_enabled = true
			shadow_quality = 2
			fog_quality = 2
			water_quality = 1
			view_distance = 260.0
			vegetation_density = 1.0
	apply_all()


func apply_all() -> void:
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, master_volume_db)

	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)

	var vsync_mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)
	_apply_keybindings()
	settings_changed.emit()


func _apply_keybindings() -> void:
	for action in REBINDABLE_ACTIONS:
		if not keybindings.has(action):
			continue
		var code := int(keybindings[action])
		if code <= 0:
			continue
		InputMap.action_erase_events(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = code as Key
		InputMap.action_add_event(action, ev)


func rebind_action(action: String, physical_keycode: int) -> void:
	if not REBINDABLE_ACTIONS.has(action) or physical_keycode <= 0:
		return
	keybindings[action] = physical_keycode
	_apply_keybindings()
	settings_changed.emit()


func get_action_key_label(action: String) -> String:
	var events := InputMap.action_get_events(action)
	for ev in events:
		if ev is InputEventKey:
			var kc: Key = (ev as InputEventKey).physical_keycode
			if kc == 0:
				kc = (ev as InputEventKey).keycode
			return OS.get_keycode_string(kc)
	return "?"


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "camera_bob_enabled", camera_bob_enabled)
	cfg.set_value("controls", "keybindings", keybindings)
	cfg.set_value("camera", "fov", fov)
	cfg.set_value("audio", "master_volume_db", master_volume_db)
	cfg.set_value("graphics", "retro_enabled", retro_enabled)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "texture_filter_nearest", texture_filter_nearest)
	cfg.set_value("graphics", "dither_enabled", dither_enabled)
	cfg.set_value("graphics", "vertex_snap_enabled", vertex_snap_enabled)
	cfg.set_value("graphics", "affine_enabled", affine_enabled)
	cfg.set_value("graphics", "film_grain_enabled", film_grain_enabled)
	cfg.set_value("graphics", "bloom_enabled", bloom_enabled)
	cfg.set_value("graphics", "ssao_enabled", ssao_enabled)
	cfg.set_value("graphics", "ssil_enabled", ssil_enabled)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "fog_quality", fog_quality)
	cfg.set_value("graphics", "water_quality", water_quality)
	cfg.set_value("graphics", "view_distance", view_distance)
	cfg.set_value("graphics", "vegetation_density", vegetation_density)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.0005, 0.01)
	camera_bob_enabled = bool(cfg.get_value("controls", "camera_bob_enabled", camera_bob_enabled))
	var saved_keys: Variant = cfg.get_value("controls", "keybindings", {})
	if saved_keys is Dictionary:
		keybindings = (saved_keys as Dictionary).duplicate()
	fov = clampf(float(cfg.get_value("camera", "fov", fov)), 60.0, 110.0)
	master_volume_db = clampf(float(cfg.get_value("audio", "master_volume_db", master_volume_db)), -40.0, 6.0)
	retro_enabled = bool(cfg.get_value("graphics", "retro_enabled", retro_enabled))
	render_scale = clampf(float(cfg.get_value("graphics", "render_scale", render_scale)), 0.35, 1.0)
	texture_filter_nearest = bool(cfg.get_value("graphics", "texture_filter_nearest", texture_filter_nearest))
	dither_enabled = bool(cfg.get_value("graphics", "dither_enabled", dither_enabled))
	vertex_snap_enabled = bool(cfg.get_value("graphics", "vertex_snap_enabled", vertex_snap_enabled))
	affine_enabled = bool(cfg.get_value("graphics", "affine_enabled", affine_enabled))
	film_grain_enabled = bool(cfg.get_value("graphics", "film_grain_enabled", film_grain_enabled))
	bloom_enabled = bool(cfg.get_value("graphics", "bloom_enabled", bloom_enabled))
	ssao_enabled = bool(cfg.get_value("graphics", "ssao_enabled", ssao_enabled))
	ssil_enabled = bool(cfg.get_value("graphics", "ssil_enabled", ssil_enabled))
	shadow_quality = clampi(int(cfg.get_value("graphics", "shadow_quality", shadow_quality)), 0, 2)
	fog_quality = clampi(int(cfg.get_value("graphics", "fog_quality", fog_quality)), 0, 2)
	water_quality = clampi(int(cfg.get_value("graphics", "water_quality", water_quality)), 0, 1)
	view_distance = clampf(float(cfg.get_value("graphics", "view_distance", view_distance)), 120.0, 320.0)
	vegetation_density = clampf(float(cfg.get_value("graphics", "vegetation_density", vegetation_density)), 0.3, 1.0)
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", fullscreen))
	vsync_enabled = bool(cfg.get_value("graphics", "vsync_enabled", vsync_enabled))
