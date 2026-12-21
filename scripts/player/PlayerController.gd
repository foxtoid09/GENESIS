class_name PlayerController
extends CharacterBody3D
## First-person character controller with walk, sprint, crouch, jump, flashlight, and interaction ray.

signal interactable_focused(prompt: String)
signal interactable_unfocused
signal surface_changed(is_interior: bool)

@export var walk_speed: float = 4.8
@export var sprint_speed: float = 7.8
@export var crouch_speed: float = 2.6
@export var jump_velocity: float = 5.4
@export var gravity: float = 16.0
@export var accel_ground: float = 14.0
@export var accel_air: float = 4.5
@export var standing_height: float = 1.8
@export var crouch_height: float = 1.1
@export var standing_eye_y: float = 1.58
@export var crouch_eye_y: float = 0.92
@export var interior_threshold_z: float = -14.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_ray: RayCast3D = $CeilingRay
@onready var footstep_player: AudioStreamPlayer = $FootstepPlayer
@onready var click_player: AudioStreamPlayer = $ClickPlayer

var _pitch: float = 0.0
var _is_crouching: bool = false
var _coyote_timer: float = 0.0
var _step_distance: float = 0.0
var _bob_phase: float = 0.0
var _current_target: Interactable = null
var _was_interior: bool = true

var _step_metal: AudioStream = preload("res://assets/audio/step_metal.wav")
var _step_earth: AudioStream = preload("res://assets/audio/step_earth.wav")
var _click_sfx: AudioStream = preload("res://assets/audio/flashlight_click.wav")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	flashlight.visible = false
	click_player.stream = _click_sfx
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and not GameState.is_paused:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings_changed() -> void:
	if camera:
		camera.fov = SettingsManager.fov
		camera.far = SettingsManager.view_distance


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_paused:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = SettingsManager.mouse_sensitivity
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * sens, deg_to_rad(-86.0), deg_to_rad(86.0))
		head.rotation.x = _pitch
	elif event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		click_player.pitch_scale = randf_range(0.95, 1.06)
		click_player.play()
	elif event.is_action_pressed("interact"):
		if _current_target and _current_target.can_interact():
			_current_target.trigger_interact(self)


func _physics_process(delta: float) -> void:
	if GameState.is_paused:
		return

	_handle_crouch(delta)
	_handle_movement(delta)
	_update_interaction_ray()
	_update_interior_state()


func _handle_crouch(delta: float) -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch:
		_is_crouching = true
	elif _is_crouching and not ceiling_ray.is_colliding():
		_is_crouching = false

	var cap := collision_shape.shape as CapsuleShape3D
	if cap:
		var target_h := crouch_height if _is_crouching else standing_height
		cap.height = lerpf(cap.height, target_h, clampf(delta * 12.0, 0.0, 1.0))
		collision_shape.position.y = cap.height * 0.5

	var target_eye := crouch_eye_y if _is_crouching else standing_eye_y
	head.position.y = lerpf(head.position.y, target_eye, clampf(delta * 12.0, 0.0, 1.0))


func _handle_movement(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = 0.12
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and _coyote_timer > 0.0 and not _is_crouching:
		velocity.y = jump_velocity
		_coyote_timer = 0.0

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var move_dir := (right * input_vec.x + forward * -input_vec.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	var target_speed := walk_speed
	if _is_crouching:
		target_speed = crouch_speed
	elif Input.is_action_pressed("sprint") and input_vec.y < -0.1:
		target_speed = sprint_speed

	var target_vel := move_dir * target_speed
	var accel := accel_ground if is_on_floor() else accel_air
	velocity.x = lerpf(velocity.x, target_vel.x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, clampf(accel * delta, 0.0, 1.0))

	move_and_slide()

	# Head bob & footsteps
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.4:
		_bob_phase += delta * horiz_speed * 1.9
		camera.position.y = sin(_bob_phase) * 0.032
		camera.position.x = cos(_bob_phase * 0.5) * 0.016
		_step_distance += horiz_speed * delta
		var stride := 2.15 if target_speed > walk_speed + 0.5 else 1.75
		if _step_distance >= stride:
			_step_distance = 0.0
			_play_footstep()
	else:
		camera.position = camera.position.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		_step_distance = 1.2


func _play_footstep() -> void:
	var inside := _is_inside_facility()
	footstep_player.stream = _step_metal if inside else _step_earth
	footstep_player.pitch_scale = randf_range(0.92, 1.08)
	footstep_player.volume_db = -8.0 if _is_crouching else -3.0
	footstep_player.play()


func _is_inside_facility() -> bool:
	return global_position.z > interior_threshold_z


func _update_interior_state() -> void:
	var inside := _is_inside_facility()
	if inside != _was_interior:
		_was_interior = inside
		surface_changed.emit(inside)


func _update_interaction_ray() -> void:
	var hit: Interactable = null
	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider()
		if collider is Interactable and collider.can_interact():
			hit = collider

	if hit != _current_target:
		_current_target = hit
		if _current_target:
			interactable_focused.emit(_current_target.get_prompt())
		else:
			interactable_unfocused.emit()
	elif _current_target:
		# Keep prompt updated in case toggle label changed
		interactable_focused.emit(_current_target.get_prompt())
