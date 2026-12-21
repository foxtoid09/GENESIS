class_name GenesisTheme
extends RefCounted
## Shared GENESIS industrial retro-futuristic design system palette, typography, and Theme builder.

const COL_OBSIDIAN := Color("#101713")
const COL_OBSIDIAN_PANEL := Color(0.063, 0.090, 0.075, 0.94)
const COL_CHARCOAL := Color("#29352F")
const COL_BORDER := Color("#3B4B43")
const COL_BONE := Color("#D6DED5")
const COL_MUTED := Color("#8B9B92")
const COL_TEAL := Color("#79C9B5")
const COL_AMBER := Color("#D6A35C")
const COL_RED := Color("#B74E49")

const FONT_DISPLAY_PATH := "res://assets/fonts/Barlow-Bold.ttf"
const FONT_CONDENSED_PATH := "res://assets/fonts/BarlowCondensed-Bold.ttf"
const FONT_CONDENSED_SEMI_PATH := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
const FONT_UI_PATH := "res://assets/fonts/IBMPlexSans.ttf"
const FONT_MONO_PATH := "res://assets/fonts/IBMPlexMono-Regular.ttf"

static var _cached_theme: Theme = null
static var _ui_audio_player: AudioStreamPlayer = null


static func get_font_display() -> Font:
	return load(FONT_DISPLAY_PATH) as Font


static func get_font_condensed() -> Font:
	return load(FONT_CONDENSED_SEMI_PATH) as Font


static func get_font_ui() -> Font:
	return load(FONT_UI_PATH) as Font


static func get_font_mono() -> Font:
	return load(FONT_MONO_PATH) as Font


static func make_flat_box(bg: Color, border_col: Color = COL_BORDER, border_w: int = 1, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_right = 0
	sb.corner_radius_bottom_left = 0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func get_theme() -> Theme:
	if _cached_theme:
		return _cached_theme
	var t := Theme.new()
	var ui_font := get_font_ui()
	if ui_font:
		t.default_font = ui_font
	t.default_font_size = 18

	# Sharp Obsidian Panel
	t.set_stylebox("panel", "PanelContainer", make_flat_box(COL_OBSIDIAN_PANEL, COL_BORDER, 1, 18, 16))
	t.set_stylebox("panel", "TabContainer", make_flat_box(Color(0.055, 0.080, 0.068, 0.90), COL_BORDER, 1, 16, 14))
	t.set_stylebox("tab_selected", "TabContainer", make_flat_box(COL_CHARCOAL, COL_TEAL, 1, 18, 8))
	t.set_stylebox("tab_unselected", "TabContainer", make_flat_box(Color(0.08, 0.11, 0.095, 0.85), COL_BORDER, 1, 18, 8))
	t.set_stylebox("tab_hovered", "TabContainer", make_flat_box(Color(0.14, 0.19, 0.165, 0.9), COL_TEAL, 1, 18, 8))

	# Buttons (sharp rectangular industrial)
	t.set_stylebox("normal", "Button", make_flat_box(Color(0.10, 0.14, 0.12, 0.88), COL_BORDER, 1, 16, 8))
	t.set_stylebox("hover", "Button", make_flat_box(COL_CHARCOAL, COL_TEAL, 1, 16, 8))
	t.set_stylebox("focus", "Button", make_flat_box(COL_CHARCOAL, COL_TEAL, 1, 16, 8))
	t.set_stylebox("pressed", "Button", make_flat_box(Color(0.18, 0.25, 0.22, 1.0), COL_TEAL, 2, 16, 8))
	t.set_stylebox("disabled", "Button", make_flat_box(Color(0.06, 0.08, 0.07, 0.55), Color(0.20, 0.25, 0.22, 0.5), 1, 16, 8))

	t.set_color("font_color", "Button", COL_BONE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", COL_TEAL)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.52, 0.48, 0.55))

	# Labels
	t.set_color("font_color", "Label", COL_BONE)

	# ItemList
	t.set_stylebox("panel", "ItemList", make_flat_box(Color(0.05, 0.072, 0.060, 0.92), COL_BORDER, 1, 8, 8))
	t.set_stylebox("selected", "ItemList", make_flat_box(COL_CHARCOAL, COL_TEAL, 1, 8, 6))
	t.set_stylebox("selected_focus", "ItemList", make_flat_box(COL_CHARCOAL, COL_TEAL, 1, 8, 6))
	t.set_color("font_color", "ItemList", COL_BONE)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_flat_box(Color(0.06, 0.08, 0.07, 0.9), COL_BORDER, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_flat_box(COL_TEAL, COL_TEAL, 0, 0, 0))

	# HSlider
	t.set_stylebox("slider", "HSlider", make_flat_box(COL_CHARCOAL, COL_BORDER, 1, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", make_flat_box(COL_TEAL, COL_TEAL, 0, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_flat_box(COL_BONE, COL_TEAL, 0, 0, 4))

	_cached_theme = t
	return t


static func play_ui_sfx(tree: SceneTree, sfx_kind: String) -> void:
	if not tree or not tree.root:
		return
	if not _ui_audio_player or not is_instance_valid(_ui_audio_player):
		_ui_audio_player = AudioStreamPlayer.new()
		_ui_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
		if AudioServer.get_bus_index("UI") >= 0:
			_ui_audio_player.bus = "UI"
		tree.root.add_child(_ui_audio_player)
	var path := "res://assets/audio/ui_select.wav"
	match sfx_kind:
		"hover":
			path = "res://assets/audio/ui_hover.wav"
		"back":
			path = "res://assets/audio/ui_back.wav"
	var st := load(path) as AudioStream
	if st:
		_ui_audio_player.stream = st
		_ui_audio_player.pitch_scale = 1.0
		_ui_audio_player.play()
