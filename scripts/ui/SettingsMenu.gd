class_name SettingsMenu
extends Control
## Reusable settings panel for sensitivity, FOV, volume, retro rendering, graphics presets, and display.

signal closed

@onready var sens_slider: HSlider = $Panel/Margin/VBox/Grid/SensSlider
@onready var sens_val: Label = $Panel/Margin/VBox/Grid/SensVal
@onready var fov_slider: HSlider = $Panel/Margin/VBox/Grid/FovSlider
@onready var fov_val: Label = $Panel/Margin/VBox/Grid/FovVal
@onready var vol_slider: HSlider = $Panel/Margin/VBox/Grid/VolSlider
@onready var vol_val: Label = $Panel/Margin/VBox/Grid/VolVal
@onready var scale_slider: HSlider = $Panel/Margin/VBox/Grid/ScaleSlider
@onready var scale_val: Label = $Panel/Margin/VBox/Grid/ScaleVal
@onready var dist_slider: HSlider = $Panel/Margin/VBox/Grid/DistSlider
@onready var dist_val: Label = $Panel/Margin/VBox/Grid/DistVal
@onready var veg_slider: HSlider = $Panel/Margin/VBox/Grid/VegSlider
@onready var veg_val: Label = $Panel/Margin/VBox/Grid/VegVal

@onready var dither_check: CheckButton = $Panel/Margin/VBox/Toggles/DitherCheck
@onready var snap_check: CheckButton = $Panel/Margin/VBox/Toggles/SnapCheck
@onready var affine_check: CheckButton = $Panel/Margin/VBox/Toggles/AffineCheck
@onready var grain_check: CheckButton = $Panel/Margin/VBox/Toggles/GrainCheck
@onready var filter_check: CheckButton = $Panel/Margin/VBox/Toggles/FilterCheck
@onready var bloom_check: CheckButton = $Panel/Margin/VBox/Toggles/BloomCheck
@onready var ssao_check: CheckButton = $Panel/Margin/VBox/Toggles/SsaoCheck
@onready var ssil_check: CheckButton = $Panel/Margin/VBox/Toggles/SsilCheck
@onready var shadow_check: CheckButton = $Panel/Margin/VBox/Toggles/ShadowCheck
@onready var fog_check: CheckButton = $Panel/Margin/VBox/Toggles/FogCheck
@onready var retro_check: CheckButton = $Panel/Margin/VBox/Toggles/RetroCheck
@onready var water_check: CheckButton = $Panel/Margin/VBox/Toggles/WaterCheck
@onready var fullscreen_check: CheckButton = $Panel/Margin/VBox/Toggles/FullscreenCheck
@onready var vsync_check: CheckButton = $Panel/Margin/VBox/Toggles/VsyncCheck
@onready var bob_check: CheckButton = $Panel/Margin/VBox/Toggles/BobCheck
@onready var action_option: OptionButton = $Panel/Margin/VBox/RebindRow/ActionOption
@onready var rebind_btn: Button = $Panel/Margin/VBox/RebindRow/RebindBtn

var _awaiting_rebind: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	action_option.clear()
	for a in SettingsManager.REBINDABLE_ACTIONS:
		action_option.add_item(a.capitalize().replace("_", " "))
	sync_from_settings()


func sync_from_settings() -> void:
	sens_slider.set_value_no_signal(SettingsManager.mouse_sensitivity * 1000.0)
	fov_slider.set_value_no_signal(SettingsManager.fov)
	vol_slider.set_value_no_signal(SettingsManager.master_volume_db)
	scale_slider.set_value_no_signal(SettingsManager.render_scale * 100.0)
	dist_slider.set_value_no_signal(SettingsManager.view_distance)
	veg_slider.set_value_no_signal(SettingsManager.vegetation_density * 100.0)

	dither_check.set_pressed_no_signal(SettingsManager.dither_enabled)
	snap_check.set_pressed_no_signal(SettingsManager.vertex_snap_enabled)
	affine_check.set_pressed_no_signal(SettingsManager.affine_enabled)
	grain_check.set_pressed_no_signal(SettingsManager.film_grain_enabled)
	filter_check.set_pressed_no_signal(SettingsManager.texture_filter_nearest)
	bloom_check.set_pressed_no_signal(SettingsManager.bloom_enabled)
	ssao_check.set_pressed_no_signal(SettingsManager.ssao_enabled)
	ssil_check.set_pressed_no_signal(SettingsManager.ssil_enabled)
	shadow_check.set_pressed_no_signal(SettingsManager.shadow_quality >= 1)
	fog_check.set_pressed_no_signal(SettingsManager.fog_quality >= 2)
	retro_check.set_pressed_no_signal(SettingsManager.retro_enabled)
	water_check.set_pressed_no_signal(SettingsManager.water_quality >= 1)
	fullscreen_check.set_pressed_no_signal(SettingsManager.fullscreen)
	vsync_check.set_pressed_no_signal(SettingsManager.vsync_enabled)
	bob_check.set_pressed_no_signal(SettingsManager.camera_bob_enabled)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_val.text = "%.1f" % sens_slider.value
	fov_val.text = "%d deg" % int(fov_slider.value)
	vol_val.text = "%d dB" % int(vol_slider.value)
	scale_val.text = "%d%%" % int(scale_slider.value)
	dist_val.text = "%d m" % int(dist_slider.value)
	veg_val.text = "%d%%" % int(veg_slider.value)
	if not _awaiting_rebind and action_option.item_count > 0:
		var act := SettingsManager.REBINDABLE_ACTIONS[clampi(action_option.selected, 0, SettingsManager.REBINDABLE_ACTIONS.size() - 1)]
		rebind_btn.text = "KEY: " + SettingsManager.get_action_key_label(act)


func _on_preset_low() -> void:
	SettingsManager.apply_preset("Low")
	sync_from_settings()


func _on_preset_med() -> void:
	SettingsManager.apply_preset("Medium")
	sync_from_settings()


func _on_preset_high() -> void:
	SettingsManager.apply_preset("High")
	sync_from_settings()


func _on_sens_changed(v: float) -> void:
	SettingsManager.mouse_sensitivity = v / 1000.0
	_refresh_labels()
	SettingsManager.apply_all()


func _on_fov_changed(v: float) -> void:
	SettingsManager.fov = v
	_refresh_labels()
	SettingsManager.apply_all()


func _on_vol_changed(v: float) -> void:
	SettingsManager.master_volume_db = v
	_refresh_labels()
	SettingsManager.apply_all()


func _on_scale_changed(v: float) -> void:
	SettingsManager.render_scale = v / 100.0
	_refresh_labels()
	SettingsManager.apply_all()


func _on_dist_changed(v: float) -> void:
	SettingsManager.view_distance = v
	_refresh_labels()
	SettingsManager.apply_all()


func _on_veg_changed(v: float) -> void:
	SettingsManager.vegetation_density = v / 100.0
	_refresh_labels()
	SettingsManager.apply_all()


func _on_dither_toggled(pressed: bool) -> void:
	SettingsManager.dither_enabled = pressed
	SettingsManager.apply_all()


func _on_snap_toggled(pressed: bool) -> void:
	SettingsManager.vertex_snap_enabled = pressed
	SettingsManager.apply_all()


func _on_affine_toggled(pressed: bool) -> void:
	SettingsManager.affine_enabled = pressed
	SettingsManager.apply_all()


func _on_grain_toggled(pressed: bool) -> void:
	SettingsManager.film_grain_enabled = pressed
	SettingsManager.apply_all()


func _on_filter_toggled(pressed: bool) -> void:
	SettingsManager.texture_filter_nearest = pressed
	SettingsManager.apply_all()


func _on_bloom_toggled(pressed: bool) -> void:
	SettingsManager.bloom_enabled = pressed
	SettingsManager.apply_all()


func _on_ssao_toggled(pressed: bool) -> void:
	SettingsManager.ssao_enabled = pressed
	SettingsManager.apply_all()


func _on_ssil_toggled(pressed: bool) -> void:
	SettingsManager.ssil_enabled = pressed
	SettingsManager.apply_all()


func _on_shadow_toggled(pressed: bool) -> void:
	SettingsManager.shadow_quality = 2 if pressed else 0
	SettingsManager.apply_all()


func _on_fog_toggled(pressed: bool) -> void:
	SettingsManager.fog_quality = 2 if pressed else 1
	SettingsManager.apply_all()


func _on_retro_toggled(pressed: bool) -> void:
	SettingsManager.retro_enabled = pressed
	SettingsManager.apply_all()


func _on_water_toggled(pressed: bool) -> void:
	SettingsManager.water_quality = 1 if pressed else 0
	SettingsManager.apply_all()


func _on_fullscreen_toggled(pressed: bool) -> void:
	SettingsManager.fullscreen = pressed
	SettingsManager.apply_all()


func _on_vsync_toggled(pressed: bool) -> void:
	SettingsManager.vsync_enabled = pressed
	SettingsManager.apply_all()


func _on_bob_toggled(pressed: bool) -> void:
	SettingsManager.camera_bob_enabled = pressed
	SettingsManager.apply_all()


func _on_rebind_action_selected(_idx: int) -> void:
	_awaiting_rebind = false
	_refresh_labels()


func _on_rebind_pressed() -> void:
	_awaiting_rebind = true
	rebind_btn.text = "PRESS A KEY..."


func _input(event: InputEvent) -> void:
	if not _awaiting_rebind or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.physical_keycode == KEY_ESCAPE:
			_awaiting_rebind = false
			_refresh_labels()
			get_viewport().set_input_as_handled()
			return
		var act := SettingsManager.REBINDABLE_ACTIONS[clampi(action_option.selected, 0, SettingsManager.REBINDABLE_ACTIONS.size() - 1)]
		var code := int(kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode)
		SettingsManager.rebind_action(act, code)
		_awaiting_rebind = false
		_refresh_labels()
		get_viewport().set_input_as_handled()


func _on_back_pressed() -> void:
	_awaiting_rebind = false
	SettingsManager.save_settings()
	visible = false
	closed.emit()
