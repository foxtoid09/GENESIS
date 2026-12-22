extends CanvasLayer
## Minimal parchment-styled Pause Menu with Save/Load slots, New Awakening, and Quit.

signal resumed
signal save_slot_selected(slot_name: String)
signal load_slot_selected(slot_name: String)
signal new_awakening_requested
signal quit_requested

const PAPER := Color("f1e7cd")
const PARCHMENT_BG := Color("ebe0c3f5")
const PARCHMENT_CARD := Color("e0d1adf0")
const BORDER := Color("6e5a3e")
const INK := Color("282018")
const INK_MUTED := Color("5c4b37")

const Motion := preload("res://awakening/MenuMotion.gd")
var settings := preload("res://awakening/ValleySettings.gd").new()
var title_mode: bool = false
var closing: bool = false
var curtain := ColorRect.new()
var root := Control.new()
var backdrop := ColorRect.new()
var panel := Panel.new()
var main_box := Control.new()
var slots_box := Control.new()
var title_lbl: Label
var slots_title_lbl: Label
var slot_buttons: Array[Button] = []
var _mode: String = "main" # "main", "save", "load"


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	backdrop.color = Color(0.05, 0.06, 0.05, 0.58)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)

	var style := StyleBoxFlat.new()
	style.bg_color = PARCHMENT_BG
	style.border_color = BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.shadow_size = 28
	style.shadow_color = Color(0, 0, 0, 0.45)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.size = Vector2(630, 544)
	panel.position = root.size * .5 - panel.size * .5

	main_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(main_box)
	slots_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slots_box.hide()
	panel.add_child(slots_box)

	title_lbl = _make_label(main_box, "P A U S E D", 24, Vector2(44, 34), Vector2(542, 36), INK_MUTED)
	_make_rule(main_box, Vector2(44, 78), 542)

	var entries: Array[Array] = [
		["Resume", func() -> void: resumed.emit()],
		["Save Game", func() -> void: _open_slots("save")],
		["Load Game", func() -> void: _open_slots("load")],
		["Settings", _open_settings],
		["New Awakening", _depart.bind(true)],
		["Main Menu", _depart.bind(false)],
	]
	for i: int in entries.size():
		var btn := _make_btn(main_box, str(entries[i][0]), Vector2(44, 104 + i * 65), Vector2(542, 52))
		var cb: Callable = entries[i][1]
		btn.pressed.connect(cb)

	slots_title_lbl = _make_label(slots_box, "S A V E   G A M E", 24, Vector2(44, 34), Vector2(542, 36), INK_MUTED)
	_make_rule(slots_box, Vector2(44, 78), 542)

	var slots_vbox := VBoxContainer.new()
	slots_vbox.position = Vector2(44, 102)
	slots_vbox.size = Vector2(542, 296)
	slots_vbox.add_theme_constant_override("separation", 14)
	slots_box.add_child(slots_vbox)

	for i: int in 4:
		var btn := _make_btn(slots_vbox, "", Vector2.ZERO, Vector2(542, 62))
		btn.custom_minimum_size = Vector2(542, 62)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 20)
		btn.clip_text = true
		var slot_idx: int = i
		btn.pressed.connect(func() -> void: _on_slot_pressed(slot_idx))
		slot_buttons.append(btn)

	var back_btn := _make_btn(slots_box, "Back", Vector2(44, 418), Vector2(160, 46))
	back_btn.pressed.connect(_back)
	root.add_child(settings)
	settings.closed.connect(_show_main)
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.color = Color.BLACK
	curtain.hide()


func _depart(restart: bool) -> void:
	if curtain.visible:
		return
	await Motion.fade(curtain,true,.28).finished
	if restart:
		new_awakening_requested.emit()
	else:
		quit_requested.emit()


func _make_label(parent: Control, text: String, sz: int, pos: Vector2, ext: Vector2, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.size = ext
	lbl.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)
	return lbl


func _make_rule(parent: Control, pos: Vector2, width: float) -> void:
	var r := ColorRect.new()
	r.color = Color("6e5a3e66")
	r.position = pos
	r.size = Vector2(width, 2)
	parent.add_child(r)


func _make_btn(parent: Control, text: String, pos: Vector2, ext: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = ext
	btn.add_theme_font_override("font", preload("res://assets/fonts/IBMPlexSans.ttf"))
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", INK)
	btn.add_theme_color_override("font_hover_color", PAPER)
	btn.add_theme_color_override("font_focus_color", PAPER)
	btn.add_theme_color_override("font_disabled_color", Color("8a7b63"))
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = PARCHMENT_CARD
	n_sb.border_color = Color("8f7a58")
	n_sb.set_border_width_all(1)
	n_sb.set_corner_radius_all(2)
	n_sb.content_margin_left = 18
	var h_sb := StyleBoxFlat.new()
	h_sb.bg_color = Color("5b6e42")
	h_sb.border_color = Color("43532f")
	h_sb.set_border_width_all(1)
	h_sb.set_corner_radius_all(2)
	h_sb.content_margin_left = 18
	var d_sb := n_sb.duplicate() as StyleBoxFlat
	d_sb.bg_color = Color("d8cbb088")
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	parent.add_child(btn)
	Motion.wire(btn)
	return btn


func _input(event: InputEvent) -> void:
	if visible and not closing and not curtain.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	if settings.visible:
		settings.close()
	elif _mode == "main" or title_mode:
		resumed.emit()
	else:
		_show_main()


func open_menu() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	closing = false
	curtain.hide()
	show()
	root.modulate.a = 0
	Motion.fade(root,true)
	Motion.play(root,"open")
	if not title_mode:
		_show_main()


func close_menu() -> void:
	closing = true
	Motion.play(root,"close")
	Motion.fade(root,false,.12).finished.connect(func() -> void:
		if closing:
			hide())


func _open_settings() -> void:
	Motion.fade(panel,false)
	settings.open()


func _show_main() -> void:
	_mode = "main"
	Motion.fade(panel,true)
	Motion.fade(main_box,true)
	Motion.fade(slots_box,false,.1)


func _open_slots(mode: String) -> void:
	_mode = mode
	slots_title_lbl.text = "S A V E   G A M E" if mode == "save" else "L O A D   G A M E"
	Motion.fade(main_box,false,.1)
	Motion.fade(slots_box,true)
	_refresh_slots()


func _refresh_slots() -> void:
	var slot_list: Array[String] = GenesisSave.SLOTS
	for i: int in slot_list.size():
		var sname: String = slot_list[i]
		var btn: Button = slot_buttons[i]
		var label_prefix: String = "Autosave" if sname == "autosave" else "Save %d" % i
		var meta: Dictionary = GenesisSave.get_slot_metadata(sname)
		if meta.is_empty():
			btn.text = "  %s  —  Empty" % label_prefix
		else:
			var ts_str: String = GenesisSave.format_timestamp(float(meta["timestamp"]))
			btn.text = "  %s  —  Day %d · %s  (%s)" % [label_prefix, int(meta["day"]), str(meta["milestone"]), ts_str]
		if _mode == "save":
			btn.visible = sname != "autosave"
			btn.disabled = false
		else:
			btn.visible = true
			btn.disabled = meta.is_empty()


func _on_slot_pressed(idx: int) -> void:
	var sname: String = GenesisSave.SLOTS[idx]
	if _mode == "save":
		save_slot_selected.emit(sname)
		_refresh_slots()
	elif _mode == "load":
		load_slot_selected.emit(sname)
