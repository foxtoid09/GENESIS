class_name NavMenuItem
extends Control
## Reference-accurate left-aligned navigation option with sharp teal left bar and fading charcoal highlight.

signal pressed
signal hovered(item: NavMenuItem)

@export var text: String = "OPTION":
	set(v):
		text = v
		if _label:
			_label.text = v

@export var disabled: bool = false:
	set(v):
		disabled = v
		_refresh_visual(true)

@export var text_inset_x: float = 36.0
@export var highlight_width: float = 570.0
@export var font_size: int = 32

var _highlight_rect: TextureRect
var _teal_bar: ColorRect
var _label: Label
var _is_active: bool = false
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	custom_minimum_size = Vector2(highlight_width, 81.0)

	# Smooth horizontal fade highlight (translucent charcoal left -> transparent right)
	_highlight_rect = TextureRect.new()
	_highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_rect.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_highlight_rect.offset_right = highlight_width
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.24, 0.31, 0.27, 0.78), Color(0.20, 0.27, 0.23, 0.58), Color(0.16, 0.22, 0.19, 0.12)])
	grad.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	gtex.width = 128
	_highlight_rect.texture = gtex
	_highlight_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_highlight_rect.modulate.a = 0.0
	add_child(_highlight_rect)

	# Crisp vertical Genesis teal bar on left edge
	_teal_bar = ColorRect.new()
	_teal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teal_bar.color = GenesisTheme.COL_TEAL
	_teal_bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_teal_bar.offset_right = 6.0
	_teal_bar.modulate.a = 0.0
	add_child(_teal_bar)

	# Clean left-aligned uppercase typography
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.text = text
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = text_inset_x
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ui_f := GenesisTheme.get_font_ui()
	if ui_f:
		_label.add_theme_font_override("font", ui_f)
	_label.add_theme_font_size_override("font_size", font_size)
	add_child(_label)

	mouse_entered.connect(_on_focus_or_hover)
	mouse_exited.connect(_on_unhover)
	focus_entered.connect(_on_focus_or_hover)
	focus_exited.connect(_on_unhover)
	_refresh_visual(true)


func set_selected(sel: bool, instant: bool = false) -> void:
	if disabled:
		_is_active = false
	else:
		_is_active = sel
	_refresh_visual(instant)


func _on_focus_or_hover() -> void:
	if disabled:
		return
	if not _is_active:
		GenesisTheme.play_ui_sfx(get_tree(), "hover")
	set_selected(true)
	hovered.emit(self)


func _on_unhover() -> void:
	if not has_focus():
		set_selected(false)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		GenesisTheme.play_ui_sfx(get_tree(), "select")
		pressed.emit()
		accept_event()
	elif (event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE))) and has_focus():
		GenesisTheme.play_ui_sfx(get_tree(), "select")
		pressed.emit()
		accept_event()


func _refresh_visual(instant: bool = false) -> void:
	if not is_inside_tree() or not _label:
		return
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	var target_alpha := 1.0 if (_is_active and not disabled) else 0.0
	var target_col := Color(0.42, 0.49, 0.45, 0.45) if disabled else (
		Color("#EBF2EC") if _is_active else Color(0.80, 0.85, 0.81, 0.78)
	)
	var dur := 0.0 if (instant or SettingsManager.reduced_motion) else 0.14
	if _tween and _tween.is_valid():
		_tween.kill()
	if dur <= 0.0:
		_highlight_rect.modulate.a = target_alpha
		_teal_bar.modulate.a = target_alpha
		_label.add_theme_color_override("font_color", target_col)
		return
	var ui_f := GenesisTheme.get_font_display() if _is_active else GenesisTheme.get_font_ui()
	if ui_f:
		_label.add_theme_font_override("font", ui_f)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_highlight_rect, "modulate:a", target_alpha, dur)
	_tween.tween_property(_teal_bar, "modulate:a", target_alpha, dur)
	_label.add_theme_color_override("font_color", target_col)
