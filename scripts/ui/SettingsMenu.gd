class_name SettingsMenu
extends Control
## Reusable settings panel for sensitivity, FOV, volume, render scale, dithering, vertex snap, and display.

signal closed

@onready var sens_slider: HSlider = $Panel/Margin/VBox/Grid/SensSlider
@onready var sens_val: Label = $Panel/Margin/VBox/Grid/SensVal
@onready var fov_slider: HSlider = $Panel/Margin/VBox/Grid/FovSlider
@onready var fov_val: Label = $Panel/Margin/VBox/Grid/FovVal
@onready var vol_slider: HSlider = $Panel/Margin/VBox/Grid/VolSlider
@onready var vol_val: Label = $Panel/Margin/VBox/Grid/VolVal
@onready var scale_slider: HSlider = $Panel/Margin/VBox/Grid/ScaleSlider
@onready var scale_val: Label = $Panel/Margin/VBox/Grid/ScaleVal
@onready var dither_check: CheckButton = $Panel/Margin/VBox/Toggles/DitherCheck
@onready var snap_check: CheckButton = $Panel/Margin/VBox/Toggles/SnapCheck
@onready var fullscreen_check: CheckButton = $Panel/Margin/VBox/Toggles/FullscreenCheck
@onready var vsync_check: CheckButton = $Panel/Margin/VBox/Toggles/VsyncCheck


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sync_from_settings()


func sync_from_settings() -> void:
	sens_slider.set_value_no_signal(SettingsManager.mouse_sensitivity * 1000.0)
	fov_slider.set_value_no_signal(SettingsManager.fov)
	vol_slider.set_value_no_signal(SettingsManager.master_volume_db)
	scale_slider.set_value_no_signal(SettingsManager.render_scale * 100.0)
	dither_check.set_pressed_no_signal(SettingsManager.dither_enabled)
	snap_check.set_pressed_no_signal(SettingsManager.vertex_snap_enabled)
	fullscreen_check.set_pressed_no_signal(SettingsManager.fullscreen)
	vsync_check.set_pressed_no_signal(SettingsManager.vsync_enabled)
	_refresh_labels()


func _refresh_labels() -> void:
	sens_val.text = "%.1f" % sens_slider.value
	fov_val.text = "%d deg" % int(fov_slider.value)
	vol_val.text = "%d dB" % int(vol_slider.value)
	scale_val.text = "%d%%" % int(scale_slider.value)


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


func _on_dither_toggled(pressed: bool) -> void:
	SettingsManager.dither_enabled = pressed
	SettingsManager.apply_all()


func _on_snap_toggled(pressed: bool) -> void:
	SettingsManager.vertex_snap_enabled = pressed
	SettingsManager.apply_all()


func _on_fullscreen_toggled(pressed: bool) -> void:
	SettingsManager.fullscreen = pressed
	SettingsManager.apply_all()


func _on_vsync_toggled(pressed: bool) -> void:
	SettingsManager.vsync_enabled = pressed
	SettingsManager.apply_all()


func _on_back_pressed() -> void:
	SettingsManager.save_settings()
	visible = false
	closed.emit()
