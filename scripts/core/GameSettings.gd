extends Node
## Manages persistent player settings across Display, Graphics, Retro Effects, Audio, Controls, Gameplay, and Accessibility.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 3

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

const REBINDABLE_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"sprint", "crouch", "jump", "interact", "flashlight",
	"reload", "echo_pulse", "inventory", "remember"
]

# DISPLAY
var resolution_index: int = 0
var fullscreen: bool = false
var vsync_enabled: bool = true
var fps_cap: int = 0 # 0=Unlimited, 60, 120
var brightness: float = 1.0
var ui_scale: float = 1.0
var menu_static_bg: bool = false

# GRAPHICS
var render_scale: float = 0.70
var shadow_quality: int = 1 # 0=Off, 1=Medium, 2=High
var ssao_enabled: bool = true
var ssil_enabled: bool = false
var fog_quality: int = 1    # 0=Off, 1=Distance, 2=Volumetric
var vegetation_density: float = 0.85
var view_distance: float = 220.0
var water_quality: int = 1  # 0=Fast, 1=High
var bloom_enabled: bool = true
var msaa_mode: int = 0      # 0=Off, 1=2x, 2=4x

# RETRO EFFECTS
var retro_enabled: bool = true
var pixel_grid_scale: float = 1.0
var dither_enabled: bool = true
var vertex_snap_enabled: bool = false
var affine_enabled: bool = false
var texture_filter_nearest: bool = true
var film_grain_enabled: bool = true

# AUDIO (dB)
var master_volume_db: float = -4.0
var music_volume_db: float = -6.0
var sfx_volume_db: float = -2.0
var ambient_volume_db: float = -4.0
var dialogue_volume_db: float = 0.0
var ui_volume_db: float = -3.0

# CONTROLS
var mouse_sensitivity: float = 0.0022
var invert_y: bool = false
var sprint_toggle: bool = false
var crouch_toggle: bool = false
var keybindings: Dictionary = {}

# GAMEPLAY
var fov: float = 65.0
var camera_bob_enabled: bool = true
var camera_shake_scale: float = 1.0
var tutorials_enabled: bool = true
var hud_opacity: float = 0.92

# ACCESSIBILITY
var subtitle_size: int = 1 # 0=Small, 1=Normal, 2=Large
var subtitle_bg_opacity: float = 0.72
var reduced_motion: bool = false
var reduced_flashing: bool = false
var high_contrast_ui: bool = false
var color_independent_hud: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	load_settings()
	fov = clampf(fov,65,95)
	apply_all(fullscreen and not "--no-focus" in OS.get_cmdline_user_args())
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)


func _ensure_audio_buses() -> void:
	for bname in ["Music", "SFX", "Ambient", "Dialogue", "UI"]:
		if AudioServer.get_bus_index(bname) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")


func reset_defaults() -> void:
	resolution_index = 0
	fullscreen = false
	vsync_enabled = true
	fps_cap = 0
	brightness = 1.0
	ui_scale = 1.0
	menu_static_bg = false
	apply_preset("Medium")
	retro_enabled = true
	pixel_grid_scale = 1.0
	dither_enabled = true
	vertex_snap_enabled = false
	affine_enabled = false
	texture_filter_nearest = true
	film_grain_enabled = true
	master_volume_db = -4.0
	music_volume_db = -6.0
	sfx_volume_db = -2.0
	ambient_volume_db = -4.0
	dialogue_volume_db = 0.0
	ui_volume_db = -3.0
	mouse_sensitivity = 0.0022
	invert_y = false
	sprint_toggle = false
	crouch_toggle = false
	keybindings.clear()
	fov = 65.0
	camera_bob_enabled = true
	camera_shake_scale = 1.0
	tutorials_enabled = true
	hud_opacity = 0.92
	subtitle_size = 1
	subtitle_bg_opacity = 0.72
	reduced_motion = false
	reduced_flashing = false
	high_contrast_ui = false
	color_independent_hud = false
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
			msaa_mode = 0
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
			msaa_mode = 0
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
			msaa_mode = 1
			view_distance = 260.0
			vegetation_density = 1.0
	apply_all()


func apply_audio() -> void:
	_set_bus_vol("Master", master_volume_db)
	_set_bus_vol("Music", music_volume_db)
	_set_bus_vol("SFX", sfx_volume_db)
	_set_bus_vol("Ambient", ambient_volume_db)
	_set_bus_vol("Dialogue", dialogue_volume_db)
	_set_bus_vol("UI", ui_volume_db)


func apply_all(apply_window_geometry: bool = true) -> void:
	apply_audio()
	Engine.max_fps = fps_cap
	if get_tree() and get_tree().root:
		get_tree().root.content_scale_factor = ui_scale

	if apply_window_geometry and DisplayServer.get_name() != "headless" and not "--no-focus" in OS.get_cmdline_user_args():
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
		if not fullscreen:
			var res := RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
			DisplayServer.window_set_size(res)

	var vsync_mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)
	_apply_keybindings()
	settings_changed.emit()


func _set_bus_vol(bname: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bname)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)
		AudioServer.set_bus_mute(idx, db <= -39.5)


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


func create_snapshot() -> Dictionary:
	return {
		"resolution_index": resolution_index, "fullscreen": fullscreen, "vsync_enabled": vsync_enabled,
		"fps_cap": fps_cap, "brightness": brightness, "ui_scale": ui_scale, "menu_static_bg": menu_static_bg,
		"render_scale": render_scale, "shadow_quality": shadow_quality, "ssao_enabled": ssao_enabled,
		"ssil_enabled": ssil_enabled, "fog_quality": fog_quality, "vegetation_density": vegetation_density,
		"view_distance": view_distance, "water_quality": water_quality, "bloom_enabled": bloom_enabled, "msaa_mode": msaa_mode,
		"retro_enabled": retro_enabled, "pixel_grid_scale": pixel_grid_scale, "dither_enabled": dither_enabled,
		"vertex_snap_enabled": vertex_snap_enabled, "affine_enabled": affine_enabled,
		"texture_filter_nearest": texture_filter_nearest, "film_grain_enabled": film_grain_enabled,
		"master_volume_db": master_volume_db, "music_volume_db": music_volume_db, "sfx_volume_db": sfx_volume_db,
		"ambient_volume_db": ambient_volume_db, "dialogue_volume_db": dialogue_volume_db, "ui_volume_db": ui_volume_db,
		"mouse_sensitivity": mouse_sensitivity, "invert_y": invert_y, "sprint_toggle": sprint_toggle,
		"crouch_toggle": crouch_toggle, "keybindings": keybindings.duplicate(),
		"fov": fov, "camera_bob_enabled": camera_bob_enabled, "camera_shake_scale": camera_shake_scale,
		"tutorials_enabled": tutorials_enabled, "hud_opacity": hud_opacity,
		"subtitle_size": subtitle_size, "subtitle_bg_opacity": subtitle_bg_opacity,
		"reduced_motion": reduced_motion, "reduced_flashing": reduced_flashing,
		"high_contrast_ui": high_contrast_ui, "color_independent_hud": color_independent_hud,
	}


func restore_snapshot(d: Dictionary) -> void:
	for k in d.keys():
		if k in self:
			set(k, d[k].duplicate() if d[k] is Dictionary else d[k])
	apply_all()


func _settings_path() -> String:
	return "user://qa_settings.cfg" if GenesisSave.get_profile() == "qa_test" else SETTINGS_PATH


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	var snap := create_snapshot()
	for k in snap.keys():
		cfg.set_value("settings", str(k), snap[k])
	cfg.save(_settings_path())


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_settings_path()) != OK:
		return
	var snap := create_snapshot()
	for k in snap.keys():
		if cfg.has_section_key("settings", str(k)):
			var val: Variant = cfg.get_value("settings", str(k), snap[k])
			if k in self:
				set(k, val)
