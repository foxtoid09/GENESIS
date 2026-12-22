extends Control
signal closed
const Motion := preload("res://awakening/MenuMotion.gd")
const PAPER := Color("f4eedb")
const GOLD := Color("d8bc81")
const FONT := preload("res://assets/fonts/IBMPlexSans.ttf")
var inputs: Dictionary = {}
var readings: Dictionary = {}
var syncing: bool = false
var back := Button.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color("08161088")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("13251ff5")
	paper.border_color = Color("b6ac8860")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(6)
	paper.set_content_margin_all(44)
	panel.add_theme_stylebox_override("panel",paper)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",10)
	panel.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	_text(top,"Settings",44)
	back.text = "Back"
	back.flat = true
	back.custom_minimum_size.x = 110
	back.add_theme_font_override("font",FONT)
	back.add_theme_font_size_override("font_size",26)
	top.add_child(back)
	Motion.wire(back)
	back.pressed.connect(close)
	_text(rows,"A U D I O",21,GOLD)
	_slider(rows,"Master","master_volume_db",0,100,1)
	_slider(rows,"Music","music_volume_db",0,100,1)
	_slider(rows,"Ambience / SFX","sfx_volume_db",0,100,1)
	_slider(rows,"Voice","dialogue_volume_db",0,100,1)
	_text(rows,"C O N T R O L S",21,GOLD)
	_slider(rows,"Mouse sensitivity","mouse_sensitivity",.25,3.0,.05)
	_toggle(rows,"Invert Y","invert_y")
	_text(rows,"D I S P L A Y",21,GOLD)
	_toggle(rows,"Fullscreen","fullscreen")
	_toggle(rows,"VSync","vsync_enabled")
	_slider(rows,"Field of view","fov",65,95,1)
	panel.custom_minimum_size = Vector2(860,0)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	panel.grow_vertical = GROW_DIRECTION_BOTH
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	hide()


func _text(parent: Control, caption: String, size_px: int, color: Color = PAPER) -> Label:
	var lbl := Label.new()
	parent.add_child(lbl)
	lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size.y = 49
	lbl.text = caption
	lbl.add_theme_font_override("font",FONT)
	lbl.add_theme_font_size_override("font_size",size_px)
	lbl.add_theme_color_override("font_color",color)
	return lbl


func _row(rows: VBoxContainer, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	rows.add_child(row)
	_text(row,caption,26)
	return row


func _toggle(rows: VBoxContainer, caption: String, key: String) -> void:
	var toggle := CheckButton.new()
	_row(rows, caption).add_child(toggle)
	inputs[key] = toggle
	toggle.add_theme_font_override("font",FONT)
	toggle.add_theme_font_size_override("font_size",24)
	toggle.add_theme_color_override("font_color",GOLD)
	toggle.add_theme_color_override("font_pressed_color",PAPER)
	toggle.add_theme_constant_override("h_separation",18)
	Motion.wire(toggle)
	toggle.toggled.connect(func(value: bool) -> void:
		toggle.text = "On" if value else "Off"
		if not syncing:
			SettingsManager.set(key,value)
			SettingsManager.apply_all(key == "fullscreen")
			SettingsManager.save_settings())


func _slider(rows: VBoxContainer, caption: String, key: String, low: float, high: float, step: float) -> void:
	var row: HBoxContainer = _row(rows, caption)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size.x = 370
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	for style: String in ["slider","grabber_area","grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("43574c") if style == "slider" else GOLD
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		track.set_corner_radius_all(3)
		slider.add_theme_stylebox_override(style,track)
	row.add_child(slider)
	inputs[key] = slider
	var number: Label = _text(row,"",23,GOLD)
	number.size_flags_horizontal = SIZE_SHRINK_END
	number.custom_minimum_size.x = 94
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readings[key] = number
	slider.value_changed.connect(_change.bind(key))
	slider.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			SettingsManager.save_settings())


func _change(value: float, key: String) -> void:
	var stored: float = value
	if key.ends_with("_db"):
		readings[key].text = "%d%%" % roundi(value)
		stored = -60.0 if value == 0 else linear_to_db(value / 100)
	elif key == "mouse_sensitivity":
		readings[key].text = "%.2f×" % value
		stored *= .0022
	else:
		readings[key].text = "%d°" % roundi(value)
	if syncing:
		return
	SettingsManager.set(key,stored)
	if key == "sfx_volume_db":
		SettingsManager.ambient_volume_db = stored
		SettingsManager.ui_volume_db = stored
	if key.ends_with("_db"):
		SettingsManager.apply_audio()
	else:
		SettingsManager.settings_changed.emit()


func open() -> void:
	syncing = true
	for key: String in inputs:
		var value: Variant = SettingsManager.get(key)
		if inputs[key] is CheckButton:
			inputs[key].button_pressed = value
			inputs[key].text = "On" if value else "Off"
		else:
			if key.ends_with("_db"):
				value = db_to_linear(value) * 100
			elif key == "mouse_sensitivity":
				value /= .0022
			inputs[key].value = value
			_change(inputs[key].value,key)
	syncing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Motion.fade(self,true)
	Motion.play(self,"open")
	back.grab_focus()


func close() -> void:
	SettingsManager.save_settings()
	Motion.play(self,"close")
	Motion.fade(self,false,.12)
	closed.emit()
