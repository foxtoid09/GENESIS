class_name HudController
extends CanvasLayer
## Minimal atmospheric HUD with contextual fading tutorials, zone indicator, and lore reader.

@onready var crosshair: ColorRect = $Root/Crosshair
@onready var prompt_label: Label = $Root/PromptPanel/PromptLabel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var zone_label: Label = $Root/ZoneLabel
@onready var hint_panel: PanelContainer = $Root/ContextHintPanel
@onready var hint_label: Label = $Root/ContextHintPanel/HintLabel
@onready var log_panel: PanelContainer = $Root/LogPanel
@onready var log_title_label: Label = $Root/LogPanel/Margin/VBox/LogTitle
@onready var log_body_label: Label = $Root/LogPanel/Margin/VBox/LogBody

var _hint_timer: float = 8.0
var _zone_tween: Tween = null


func _ready() -> void:
	prompt_panel.visible = false
	log_panel.visible = false
	set_zone_label(true)
	GameState.log_discovered.connect(_on_log_discovered)


func _process(delta: float) -> void:
	if _hint_timer > 0.0 and hint_panel.visible:
		_hint_timer -= delta
		if _hint_timer <= 1.2:
			hint_panel.modulate.a = maxf(0.0, _hint_timer / 1.2)
		if _hint_timer <= 0.0:
			hint_panel.visible = false


func show_context_hint(text: String, duration: float = 5.5) -> void:
	hint_label.text = text
	hint_panel.modulate.a = 1.0
	hint_panel.visible = true
	_hint_timer = duration


func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_panel.visible = true
	crosshair.color = Color(0.24, 0.94, 0.80, 1.0)
	crosshair.size = Vector2(6.0, 6.0)
	crosshair.offset_left = -3.0
	crosshair.offset_top = -3.0
	crosshair.offset_right = 3.0
	crosshair.offset_bottom = 3.0


func hide_prompt() -> void:
	prompt_panel.visible = false
	crosshair.color = Color(0.86, 0.94, 0.91, 0.75)
	crosshair.offset_left = -2.0
	crosshair.offset_top = -2.0
	crosshair.offset_right = 2.0
	crosshair.offset_bottom = 2.0


func set_zone_label(is_interior: bool) -> void:
	zone_label.text = "SECTOR 04 // CONTAINMENT CHAMBER" if is_interior else "THE OVERGROWTH"
	if _zone_tween and _zone_tween.is_valid():
		_zone_tween.kill()
	zone_label.modulate.a = 1.0
	_zone_tween = create_tween()
	_zone_tween.tween_interval(3.0)
	_zone_tween.tween_property(zone_label, "modulate:a", 0.55, 1.4)


func is_log_open() -> bool:
	return log_panel.visible


func close_log() -> void:
	log_panel.visible = false
	if not GameState.is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_log_discovered(title: String, body: String) -> void:
	log_title_label.text = title
	log_body_label.text = body
	log_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_close_log_pressed() -> void:
	close_log()
