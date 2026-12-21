class_name SlidingBlastDoor
extends Node3D
## Heavy containment airlock door that slides vertically when triggered.

signal state_changed(is_open: bool)

@export var slide_distance: float = 2.65
@export var duration: float = 1.25

@onready var door_mover: Node3D = $DoorMover
@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D
@onready var status_light: OmniLight3D = $StatusLight

var is_open: bool = false
var _is_moving: bool = false
var _closed_y: float = 0.0
var _door_sfx: AudioStream = preload("res://assets/audio/door_airlock.wav")


func _ready() -> void:
	_closed_y = door_mover.position.y
	audio_player.stream = _door_sfx
	_update_light()


func toggle() -> void:
	if _is_moving:
		return
	set_open(not is_open)


func set_open(open_target: bool) -> void:
	if _is_moving or is_open == open_target:
		return
	is_open = open_target
	_is_moving = true
	audio_player.play()
	_update_light()

	var target_y := _closed_y + (slide_distance if is_open else 0.0)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(door_mover, "position:y", target_y, duration)
	tween.finished.connect(func() -> void:
		_is_moving = false
		state_changed.emit(is_open)
	)


func _update_light() -> void:
	if status_light:
		status_light.light_color = Color(0.22, 0.92, 0.78) if is_open else Color(1.0, 0.56, 0.18)
