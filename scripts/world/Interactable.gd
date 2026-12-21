class_name Interactable
extends Area3D
## Reusable interaction component placed on collision layer 2 for raycast detection.

signal interacted(actor: Node3D)

@export var prompt_text: String = "[E] Interact"
@export var one_shot: bool = false
@export var enabled: bool = true

var _consumed: bool = false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true


func can_interact() -> bool:
	return enabled and not _consumed


func get_prompt() -> String:
	return prompt_text


func trigger_interact(actor: Node3D) -> void:
	if not can_interact():
		return
	if one_shot:
		_consumed = true
	interacted.emit(actor)
