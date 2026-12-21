class_name SettingsMenu
extends Control
## Categorized industrial settings screen with genuine Display, Graphics, Retro, Audio, Controls, Gameplay & Accessibility rows + display rollback.

signal closed

const CATEGORIES: Array[String] = [
	"DISPLAY", "GRAPHICS", "RETRO EFFECTS", "AUDIO", "CONTROLS", "GAMEPLAY", "ACCESSIBILITY"
]

@onready var cat_title: Label = $Shell/Margin/VBox/Header/CatTitle
@onready var cat_list: VBoxContainer = $Shell/Margin/VBox/Body/CatList
@onready var rows_box: VBoxContainer = $Shell/Margin/VBox/Body/Scroll/RowsBox
@onready var confirm_dialog: ConfirmDialog = $ConfirmDialog

var _active_cat: int = 0
var _cat_items: Array[NavMenuItem] = []
var _snapshot: Dictionary = {}
var _pre_display_snapshot: Dictionary = {}
var _awaiting_rebind_action: String = ""
var _rebind_btn_ref: Button = null
var _rollback_timer: float = 0.0
var _awaiting_display_confirm: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GenesisTheme.get_theme()
	_build_categories()
	if confirm_dialog:
		confirm_dialog.confirmed.connect(_on_display_confirmed)
		confirm_dialog.cancelled.connect(_on_display_reverted)
	sync_from_settings()


func _build_categories() -> void:
	for ch in cat_list.get_children():
		ch.queue_free()
	_cat_items.clear()
	for idx in range(CATEGORIES.size()):
		var item := NavMenuItem.new()
		item.text = CATEGORIES[idx]
		item.highlight_width = 255.0
		item.custom_minimum_size = Vector2(255.0, 56.0)
		item.font_size = 20
		item.text_inset_x = 22.0
		var i := idx
		item.pressed.connect(func() -> void:
			_select_category(i)
		)
		cat_list.add_child(item)
		_cat_items.append(item)


func sync_from_settings() -> void:
	_snapshot = SettingsManager.create_snapshot()
	_select_category(_active_cat)


func _select_category(idx: int) -> void:
	_active_cat = clampi(idx, 0, CATEGORIES.size() - 1)
	cat_title.text = CATEGORIES[_active_cat]
	for i in range(_cat_items.size()):
		_cat_items[i].set_selected(i == _active_cat, true)
	_rebuild_rows()


func _rebuild_rows() -> void:
	_awaiting_rebind_action = ""
	_rebind_btn_ref = null
	for ch in rows_box.get_children():
		ch.queue_free()

	match CATEGORIES[_active_cat]:
		"DISPLAY":
			_add_option_row("Resolution", ["1280x720", "1600x900", "1920x1080", "2560x1440"], SettingsManager.resolution_index, func(v: int) -> void: SettingsManager.resolution_index = v)
			_add_toggle_row("Fullscreen Mode", SettingsManager.fullscreen, func(b: bool) -> void: SettingsManager.fullscreen = b)
			_add_toggle_row("V-Sync", SettingsManager.vsync_enabled, func(b: bool) -> void: SettingsManager.vsync_enabled = b)
			var cap_idx := 1 if SettingsManager.fps_cap == 60 else (2 if SettingsManager.fps_cap == 120 else 0)
			_add_option_row("Frame Rate Limit", ["Unlimited", "60 FPS", "120 FPS"], cap_idx, func(v: int) -> void:
				SettingsManager.fps_cap = 0 if v == 0 else (60 if v == 1 else 120)
				SettingsManager.apply_all(false)
			)
			_add_slider_row("Brightness", 0.75, 1.35, 0.05, SettingsManager.brightness, "%.2f", func(v: float) -> void:
				SettingsManager.brightness = v; SettingsManager.apply_all(false))
			_add_slider_row("UI Scale", 0.85, 1.25, 0.05, SettingsManager.ui_scale, "%.2fx", func(v: float) -> void:
				SettingsManager.ui_scale = v; SettingsManager.apply_all(false))
			_add_toggle_row("Static Menu Backdrop (Low-End Fallback)", SettingsManager.menu_static_bg, func(b: bool) -> void:
				SettingsManager.menu_static_bg = b; SettingsManager.apply_all(false))

		"GRAPHICS":
			_add_preset_row()
			_add_slider_row("Internal Render Scale", 35.0, 100.0, 5.0, SettingsManager.render_scale * 100.0, "%d%%", func(v: float) -> void:
				SettingsManager.render_scale = v / 100.0; SettingsManager.apply_all(false))
			_add_option_row("Shadow Quality", ["Off", "Medium", "High"], SettingsManager.shadow_quality, func(v: int) -> void:
				SettingsManager.shadow_quality = v; SettingsManager.apply_all(false))
			_add_toggle_row("Ambient Occlusion (SSAO)", SettingsManager.ssao_enabled, func(b: bool) -> void:
				SettingsManager.ssao_enabled = b; SettingsManager.apply_all(false))
			_add_toggle_row("Global Illumination (SSIL)", SettingsManager.ssil_enabled, func(b: bool) -> void:
				SettingsManager.ssil_enabled = b; SettingsManager.apply_all(false))
			_add_option_row("Fog Quality", ["Off", "Distance", "Volumetric"], SettingsManager.fog_quality, func(v: int) -> void:
				SettingsManager.fog_quality = v; SettingsManager.apply_all(false))
			_add_slider_row("Vegetation Density", 30.0, 100.0, 10.0, SettingsManager.vegetation_density * 100.0, "%d%%", func(v: float) -> void:
				SettingsManager.vegetation_density = v / 100.0; SettingsManager.apply_all(false))
			_add_slider_row("View Distance", 120.0, 300.0, 20.0, SettingsManager.view_distance, "%d m", func(v: float) -> void:
				SettingsManager.view_distance = v; SettingsManager.apply_all(false))
			_add_option_row("Water Quality", ["Fast", "High (Depth + Refraction)"], SettingsManager.water_quality, func(v: int) -> void:
				SettingsManager.water_quality = v; SettingsManager.apply_all(false))
			_add_toggle_row("Bloom", SettingsManager.bloom_enabled, func(b: bool) -> void:
				SettingsManager.bloom_enabled = b; SettingsManager.apply_all(false))
			_add_option_row("Anti-Aliasing (MSAA)", ["Off", "2x MSAA", "4x MSAA"], SettingsManager.msaa_mode, func(v: int) -> void:
				SettingsManager.msaa_mode = v; SettingsManager.apply_all(false))

		"RETRO EFFECTS":
			_add_toggle_row("Retro Post-Process Master", SettingsManager.retro_enabled, func(b: bool) -> void:
				SettingsManager.retro_enabled = b; SettingsManager.apply_all(false))
			_add_slider_row("Pixel Grid Scale", 1.0, 3.0, 0.5, SettingsManager.pixel_grid_scale, "%.1fx", func(v: float) -> void:
				SettingsManager.pixel_grid_scale = v; SettingsManager.apply_all(false))
			_add_toggle_row("Ordered Bayer Dithering", SettingsManager.dither_enabled, func(b: bool) -> void:
				SettingsManager.dither_enabled = b; SettingsManager.apply_all(false))
			_add_toggle_row("PSX Vertex Snapping", SettingsManager.vertex_snap_enabled, func(b: bool) -> void:
				SettingsManager.vertex_snap_enabled = b; SettingsManager.apply_all(false))
			_add_toggle_row("PS1 Affine Texture Warp", SettingsManager.affine_enabled, func(b: bool) -> void:
				SettingsManager.affine_enabled = b; SettingsManager.apply_all(false))
			_add_toggle_row("Nearest Texture Filtering", SettingsManager.texture_filter_nearest, func(b: bool) -> void:
				SettingsManager.texture_filter_nearest = b; SettingsManager.apply_all(false))
			_add_toggle_row("Subtle Film Grain", SettingsManager.film_grain_enabled, func(b: bool) -> void:
				SettingsManager.film_grain_enabled = b; SettingsManager.apply_all(false))

		"AUDIO":
			_add_slider_row("Master Volume", -40.0, 6.0, 1.0, SettingsManager.master_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.master_volume_db = v; SettingsManager.apply_all(false))
			_add_slider_row("Music Volume", -40.0, 6.0, 1.0, SettingsManager.music_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.music_volume_db = v; SettingsManager.apply_all(false))
			_add_slider_row("Sound Effects Volume", -40.0, 6.0, 1.0, SettingsManager.sfx_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.sfx_volume_db = v; SettingsManager.apply_all(false))
			_add_slider_row("Ambient Volume", -40.0, 6.0, 1.0, SettingsManager.ambient_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.ambient_volume_db = v; SettingsManager.apply_all(false))
			_add_slider_row("Dialogue Volume", -40.0, 6.0, 1.0, SettingsManager.dialogue_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.dialogue_volume_db = v; SettingsManager.apply_all(false))
			_add_slider_row("UI Volume", -40.0, 6.0, 1.0, SettingsManager.ui_volume_db, "%d dB", func(v: float) -> void:
				SettingsManager.ui_volume_db = v; SettingsManager.apply_all(false))

		"CONTROLS":
			_add_slider_row("Mouse Sensitivity", 0.6, 6.0, 0.2, SettingsManager.mouse_sensitivity * 1000.0, "%.1f", func(v: float) -> void:
				SettingsManager.mouse_sensitivity = v / 1000.0; SettingsManager.apply_all(false))
			_add_toggle_row("Invert Y-Axis", SettingsManager.invert_y, func(b: bool) -> void:
				SettingsManager.invert_y = b; SettingsManager.apply_all(false))
			_add_toggle_row("Sprint Behavior (On = Toggle, Off = Hold)", SettingsManager.sprint_toggle, func(b: bool) -> void:
				SettingsManager.sprint_toggle = b; SettingsManager.apply_all(false))
			_add_toggle_row("Crouch Behavior (On = Toggle, Off = Hold)", SettingsManager.crouch_toggle, func(b: bool) -> void:
				SettingsManager.crouch_toggle = b; SettingsManager.apply_all(false))
			for act in SettingsManager.REBINDABLE_ACTIONS:
				_add_rebind_row(act)

		"GAMEPLAY":
			_add_slider_row("Field of View", 60.0, 105.0, 1.0, SettingsManager.fov, "%d deg", func(v: float) -> void:
				SettingsManager.fov = v; SettingsManager.apply_all(false))
			_add_toggle_row("Camera Head-Bob", SettingsManager.camera_bob_enabled, func(b: bool) -> void:
				SettingsManager.camera_bob_enabled = b; SettingsManager.apply_all(false))
			_add_slider_row("Camera Shake Intensity", 0.0, 150.0, 10.0, SettingsManager.camera_shake_scale * 100.0, "%d%%", func(v: float) -> void:
				SettingsManager.camera_shake_scale = v / 100.0; SettingsManager.apply_all(false))
			_add_toggle_row("Contextual Tutorial Hints", SettingsManager.tutorials_enabled, func(b: bool) -> void:
				SettingsManager.tutorials_enabled = b; SettingsManager.apply_all(false))
			_add_slider_row("HUD Opacity", 40.0, 100.0, 5.0, SettingsManager.hud_opacity * 100.0, "%d%%", func(v: float) -> void:
				SettingsManager.hud_opacity = v / 100.0; SettingsManager.apply_all(false))

		"ACCESSIBILITY":
			_add_option_row("Subtitle Size", ["Small", "Normal", "Large"], SettingsManager.subtitle_size, func(v: int) -> void:
				SettingsManager.subtitle_size = v; SettingsManager.apply_all(false))
			_add_slider_row("Subtitle Background Opacity", 0.0, 100.0, 10.0, SettingsManager.subtitle_bg_opacity * 100.0, "%d%%", func(v: float) -> void:
				SettingsManager.subtitle_bg_opacity = v / 100.0; SettingsManager.apply_all(false))
			_add_toggle_row("Reduced UI & Menu Motion", SettingsManager.reduced_motion, func(b: bool) -> void:
				SettingsManager.reduced_motion = b; SettingsManager.apply_all(false))
			_add_toggle_row("Reduced Flashing Effects", SettingsManager.reduced_flashing, func(b: bool) -> void:
				SettingsManager.reduced_flashing = b; SettingsManager.apply_all(false))
			_add_toggle_row("High-Contrast Interface", SettingsManager.high_contrast_ui, func(b: bool) -> void:
				SettingsManager.high_contrast_ui = b; SettingsManager.apply_all(false))
			_add_toggle_row("Color-Independent Status Labels", SettingsManager.color_independent_hud, func(b: bool) -> void:
				SettingsManager.color_independent_hud = b; SettingsManager.apply_all(false))


func _make_row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 40)
	row.add_theme_constant_override("separation", 16)
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.text = label_text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	row.add_child(lbl)
	rows_box.add_child(row)
	return row


func _add_toggle_row(label_text: String, val: bool, cb: Callable) -> void:
	var row := _make_row(label_text)
	var btn := CheckButton.new()
	btn.button_pressed = val
	btn.text = "ON" if val else "OFF"
	btn.toggled.connect(func(p: bool) -> void:
		btn.text = "ON" if p else "OFF"
		GenesisTheme.play_ui_sfx(get_tree(), "select")
		cb.call(p)
	)
	row.add_child(btn)


func _add_option_row(label_text: String, choices: Array[String], selected: int, cb: Callable) -> void:
	var row := _make_row(label_text)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(240, 36)
	for c in choices:
		opt.add_item(c)
	opt.selected = clampi(selected, 0, choices.size() - 1)
	opt.item_selected.connect(func(idx: int) -> void:
		GenesisTheme.play_ui_sfx(get_tree(), "select")
		cb.call(idx)
	)
	row.add_child(opt)


func _add_slider_row(label_text: String, mn: float, mx: float, step_v: float, val: float, fmt: String, cb: Callable) -> void:
	var row := _make_row(label_text)
	var sl := HSlider.new()
	sl.custom_minimum_size = Vector2(240, 24)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.min_value = mn
	sl.max_value = mx
	sl.step = step_v
	sl.value = val
	var v_lbl := Label.new()
	v_lbl.custom_minimum_size = Vector2(88, 0)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.text = fmt % ([int(val)] if "%d" in fmt else [val])
	sl.value_changed.connect(func(nv: float) -> void:
		v_lbl.text = fmt % ([int(nv)] if "%d" in fmt else [nv])
		cb.call(nv)
	)
	row.add_child(sl)
	row.add_child(v_lbl)


func _add_preset_row() -> void:
	var row := _make_row("Graphics Preset")
	for p in ["Low", "Medium", "High"]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(90, 36)
		var pname := str(p)
		b.text = pname.to_upper()
		b.pressed.connect(func() -> void:
			GenesisTheme.play_ui_sfx(get_tree(), "select")
			SettingsManager.apply_preset(pname)
			_rebuild_rows()
		)
		row.add_child(b)


func _add_rebind_row(action: String) -> void:
	var row := _make_row("Key: " + action.capitalize().replace("_", " "))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(180, 36)
	btn.text = SettingsManager.get_action_key_label(action)
	btn.pressed.connect(func() -> void:
		_awaiting_rebind_action = action
		_rebind_btn_ref = btn
		btn.text = "PRESS KEY..."
	)
	row.add_child(btn)


func _input(event: InputEvent) -> void:
	if not visible or _awaiting_rebind_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.physical_keycode != KEY_ESCAPE:
			var code := int(kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode)
			SettingsManager.rebind_action(_awaiting_rebind_action, code)
		if _rebind_btn_ref:
			_rebind_btn_ref.text = SettingsManager.get_action_key_label(_awaiting_rebind_action)
		_awaiting_rebind_action = ""
		_rebind_btn_ref = null
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _awaiting_display_confirm:
		_rollback_timer -= delta
		if _rollback_timer <= 0.0:
			_on_display_reverted()


func _on_apply_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	var display_changed := (
		SettingsManager.resolution_index != int(_snapshot.get("resolution_index", -1))
		or SettingsManager.fullscreen != bool(_snapshot.get("fullscreen", false))
	)
	if display_changed:
		_pre_display_snapshot = _snapshot.duplicate(true)
		SettingsManager.apply_all(true)
		_awaiting_display_confirm = true
		_rollback_timer = 10.0
		confirm_dialog.ask("KEEP DISPLAY SETTINGS?", "Confirm the new resolution/display mode. Reverting automatically in 10s if unconfirmed.", "KEEP CHANGES")
	else:
		SettingsManager.apply_all(true)
		SettingsManager.save_settings()
		_snapshot = SettingsManager.create_snapshot()


func _on_display_confirmed() -> void:
	_awaiting_display_confirm = false
	SettingsManager.save_settings()
	_snapshot = SettingsManager.create_snapshot()


func _on_display_reverted() -> void:
	if not _awaiting_display_confirm:
		return
	_awaiting_display_confirm = false
	if confirm_dialog:
		confirm_dialog.visible = false
	SettingsManager.restore_snapshot(_pre_display_snapshot)
	_snapshot = SettingsManager.create_snapshot()
	_rebuild_rows()


func _on_revert_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	SettingsManager.restore_snapshot(_snapshot)
	_rebuild_rows()


func _on_reset_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "select")
	SettingsManager.reset_defaults()
	_rebuild_rows()


func _on_back_pressed() -> void:
	GenesisTheme.play_ui_sfx(get_tree(), "back")
	SettingsManager.save_settings()
	visible = false
	closed.emit()
