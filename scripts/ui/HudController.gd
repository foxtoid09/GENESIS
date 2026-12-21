class_name HudController
extends CanvasLayer
## Minimal atmospheric HUD: crosshair, interaction prompt, zone indicator, and lore reader.

@onready var prompt_label: Label = $Root/PromptPanel/PromptLabel
@onready var prompt_panel: PanelContainer = $Root/PromptPanel
@onready var zone_label: Label = $Root/TopLeft/ZoneLabel
@onready var controls_hint: Label = $Root/TopLeft/ControlsHint
@onready var log_panel: PanelContainer = $Root/LogPanel
@onready var log_title_label: Label = $Root/LogPanel/Margin/VBox/LogTitle
@onready var log_body_label: Label = $Root/LogPanel/Margin/VBox/LogBody


func _ready() -> void:
	prompt_panel.visible = false
	log_panel.visible = false
	set_zone_label(true)
	GameState.log_discovered.connect(_on_log_discovered)


func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_panel.visible = true


func hide_prompt() -> void:
	prompt_panel.visible = false


func set_zone_label(is_interior: bool) -> void:
	if is_interior:
		zone_label.text = "SECTOR 04 // CONTAINMENT CHAMBER"
	else:
		zone_label.text = "THE OVERGROWTH // THRESHOLD"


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
