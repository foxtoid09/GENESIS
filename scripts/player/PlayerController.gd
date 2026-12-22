class_name PlayerController
extends CharacterBody3D
## First-person character controller with walk, sprint, crouch, jump, flashlight, and interaction ray.

signal interactable_focused(prompt: String)
signal interactable_unfocused
signal surface_changed(is_interior: bool)
signal echo_pulse_requested
signal respawn_requested

@export var walk_speed: float = 4.8
@export var sprint_speed: float = 7.8
@export var crouch_speed: float = 2.6
@export var jump_velocity: float = 5.4
@export var gravity: float = 16.0
@export var accel_ground: float = 14.0
@export var accel_air: float = 4.5
var brake_ground: float = 0.0
@export var standing_height: float = 1.8
@export var crouch_height: float = 1.1
@export var standing_eye_y: float = 1.58
@export var crouch_eye_y: float = 0.92
@export var interior_threshold_z: float = -14.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = get_node_or_null("Head/Camera3D/Flashlight")
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_ray: RayCast3D = get_node_or_null("CeilingRay")
@onready var stats: PlayerStats = $PlayerStats
@onready var inventory: InventoryComponent = $Inventory
@onready var mantle_low_ray: RayCast3D = get_node_or_null("MantleLowRay")
@onready var mantle_high_ray: RayCast3D = get_node_or_null("MantleHighRay")
@onready var weapon_vm: WeaponViewModel = get_node_or_null("Head/Camera3D/WeaponViewModel")
@onready var footstep_player: AudioStreamPlayer = $FootstepPlayer
@onready var click_player: AudioStreamPlayer = get_node_or_null("ClickPlayer")

var mobility_enabled: bool = true
var sprinting: bool = false
var jump_cost: float = 8.0
var _pitch: float = 0.0
var _is_crouching: bool = false
var _is_sprint_toggled: bool = false
var _coyote_timer: float = 0.0
var _step_distance: float = 0.0
var _bob_phase: float = 0.0
var _current_target: Interactable = null
var _was_interior: bool = true
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _is_mantling: bool = false
var _damage_shake: float = 0.0
var _sprint_noise_timer: float = 0.0

var _step_metal: AudioStream = preload("res://assets/audio/step_metal.wav")
var _step_earth: AudioStream = preload("res://assets/audio/step_earth.wav")
var _click_sfx: AudioStream = preload("res://assets/audio/flashlight_click.wav")


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	flashlight.visible = false
	click_player.stream = _click_sfx
	if AudioServer.get_bus_index("SFX") >= 0:
		footstep_player.bus = "SFX"
		click_player.bus = "SFX"
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()
	if stats:
		stats.damaged.connect(func(_amt: float, _src: String) -> void:
			_damage_shake = 0.14
		)
	if weapon_vm:
		weapon_vm.bind(inventory, stats, camera)
		weapon_vm.recoil_applied.connect(func(kick: float) -> void:
			_pitch = clampf(_pitch + kick, deg_to_rad(-86.0), deg_to_rad(86.0))
			head.rotation.x = _pitch
		)


func _can_capture_mouse() -> bool:
	return not GameState.is_paused and not get_tree().paused


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and is_inside_tree() and _can_capture_mouse():
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings_changed() -> void:
	if camera:
		camera.fov = SettingsManager.fov
		camera.far = SettingsManager.view_distance


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_paused or (stats and stats.is_dead):
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = SettingsManager.mouse_sensitivity
		rotate_y(-event.relative.x * sens)
		var y_sign := 1.0 if SettingsManager.invert_y else -1.0
		_pitch = clampf(_pitch + event.relative.y * sens * y_sign, deg_to_rad(-86.0), deg_to_rad(86.0))
		head.rotation.x = _pitch
	elif event.is_action_pressed("crouch") and SettingsManager.crouch_toggle:
		if _is_crouching:
			if not ceiling_ray.is_colliding():
				_is_crouching = false
		else:
			_is_crouching = true
	elif event.is_action_pressed("sprint") and SettingsManager.sprint_toggle:
		_is_sprint_toggled = not _is_sprint_toggled
	elif event.is_action_pressed("flashlight"):
		if not flashlight.visible and stats and stats.suit_energy < 1.0:
			return
		flashlight.visible = not flashlight.visible
		click_player.pitch_scale = randf_range(0.95, 1.06)
		click_player.play()
	elif event.is_action_pressed("interact"):
		if _current_target and _current_target.can_interact():
			_current_target.trigger_interact(self)
	elif event.is_action_pressed("echo_pulse"):
		echo_pulse_requested.emit()
	elif event.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if weapon_vm:
			weapon_vm.try_attack()
	elif event.is_action_pressed("reload"):
		if weapon_vm:
			weapon_vm.try_reload()
	else:
		for h_idx in range(4):
			if event.is_action_pressed("hotbar_%d" % (h_idx + 1)):
				if inventory:
					inventory.activate_hotbar(h_idx, stats)
				break


func _physics_process(delta: float) -> void:
	if GameState.is_paused or (stats and stats.is_dead):
		return

	if _is_mantling:
		_update_interaction_ray()
		return

	_handle_crouch(delta)
	_handle_movement(delta)
	var bounds: Vector2 = WorldAtlas.ORIGIN - Vector2.ONE * WorldAtlas.LIMIT * WorldAtlas.SIZE
	var span: float = (WorldAtlas.LIMIT * 2 + 1) * WorldAtlas.SIZE
	global_position.x = clampf(global_position.x, bounds.x + 1, bounds.x + span - 1)
	global_position.z = clampf(global_position.z, bounds.y + 1, bounds.y + span - 1)
	_update_interaction_ray()
	_update_interior_state()

	var is_sprinting_now := Input.is_action_pressed("sprint") and Input.get_vector("move_left", "move_right", "move_forward", "move_back").y < -0.1 and Vector2(velocity.x, velocity.z).length() > walk_speed + 0.3
	if weapon_vm:
		weapon_vm.update_movement_sway(Vector2(velocity.x, velocity.z).length(), is_sprinting_now)
	if stats:
		stats.tick(delta, is_sprinting_now, flashlight.visible)
		if flashlight.visible and stats.suit_energy <= 0.2:
			flashlight.visible = false
	if is_sprinting_now:
		_sprint_noise_timer += delta
		if _sprint_noise_timer >= 0.45:
			_sprint_noise_timer = 0.0
			get_tree().call_group("noise_listeners", "on_world_noise", global_position, 11.0, self)


func _handle_crouch(delta: float) -> void:
	if not SettingsManager.crouch_toggle:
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
		if not _was_on_floor and _last_air_vy < -11.5:
			var fall_dmg := (absf(_last_air_vy) - 11.5) * 5.2
			if stats:
				stats.take_damage(fall_dmg, "fall")
			_play_footstep()
		_was_on_floor = true
		_last_air_vy = 0.0
		_coyote_timer = 0.12
	else:
		_was_on_floor = false
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= gravity * delta
		_last_air_vy = minf(_last_air_vy, velocity.y)

	if mobility_enabled and Input.is_action_just_pressed("jump") and not _is_crouching:
		if _try_mantle():
			return
		if _coyote_timer > 0.0 and (not stats or stats.consume_stamina(jump_cost)):
			velocity.y = jump_velocity
			_coyote_timer = 0.0

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var move_dir := (right * input_vec.x + forward * -input_vec.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()

	var spd_mult := stats.get_speed_multiplier() if stats else 1.0
	var target_speed := walk_speed * spd_mult
	var sprint_active := _is_sprint_toggled if SettingsManager.sprint_toggle else Input.is_action_pressed("sprint")
	if input_vec.y >= -0.1:
		_is_sprint_toggled = false
		sprint_active = false
	sprinting = false
	if _is_crouching:
		target_speed = crouch_speed * spd_mult
	elif mobility_enabled and sprint_active and (not stats or stats.can_sprint()):
		sprinting = true
		target_speed = sprint_speed * spd_mult

	var target_vel := move_dir * target_speed
	var accel := accel_ground if is_on_floor() else accel_air
	if is_on_floor() and brake_ground > 0.0 and move_dir.is_zero_approx():
		accel = brake_ground
	velocity.x = lerpf(velocity.x, target_vel.x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel.z, clampf(accel * delta, 0.0, 1.0))

	_move_body(delta)

	# Head bob, damage micro-kick & footsteps
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var target_cam_pos := Vector3.ZERO
	if _damage_shake > 0.0:
		_damage_shake = maxf(0.0, _damage_shake - delta)
		var sh_sc := SettingsManager.camera_shake_scale * (0.35 if SettingsManager.reduced_motion else 1.0)
		target_cam_pos += Vector3(randf_range(-0.04, 0.04) * sh_sc, randf_range(-0.03, 0.03) * sh_sc, 0.0)
	if is_on_floor() and horiz_speed > 0.4:
		if SettingsManager.camera_bob_enabled:
			_bob_phase += delta * horiz_speed * 1.9
			target_cam_pos += _bob_offset(horiz_speed)
		camera.position = camera.position.lerp(target_cam_pos, clampf(delta * 16.0, 0.0, 1.0))
		_step_distance += horiz_speed * delta
		var stride := 2.15 if target_speed > walk_speed * spd_mult + 0.5 else 1.75
		if _step_distance >= stride:
			_step_distance = 0.0
			_play_footstep()
	else:
		camera.position = camera.position.lerp(target_cam_pos, clampf(delta * 10.0, 0.0, 1.0))
		_step_distance = 1.2


func _move_body(_dt: float) -> void:
	move_and_slide()


func _bob_offset(_speed: float) -> Vector3:
	return Vector3(cos(_bob_phase * .5) * .014, sin(_bob_phase) * .028, 0)


func _try_mantle() -> bool:
	if is_on_floor() or not mantle_low_ray or not mantle_high_ray:
		return false
	if not mantle_low_ray.is_colliding() or mantle_high_ray.is_colliding():
		return false
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back").y >= 0.0:
		return false
	_is_mantling = true
	var dest := global_position + (-global_transform.basis.z * 0.55) + Vector3(0.0, 1.05, 0.0)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", dest, 0.20)
	tw.finished.connect(func() -> void:
		_is_mantling = false
		velocity.y = 0.0
	)
	return true


func _play_footstep() -> void:
	var inside := _is_inside_facility()
	footstep_player.stream = _step_metal if inside else _step_earth
	footstep_player.pitch_scale = randf_range(0.92, 1.08)
	footstep_player.volume_db = -8.0 if _is_crouching else -3.0
	footstep_player.play()


func _is_inside_facility() -> bool:
	return global_position.z > interior_threshold_z and global_position.z < 7.0 and absf(global_position.x) < 8.5


func _update_interior_state() -> void:
	var inside := _is_inside_facility()
	if inside != _was_interior:
		_was_interior = inside
		surface_changed.emit(inside)


func _interaction_target() -> Interactable:
	if interaction_ray.is_colliding():
		var collider := interaction_ray.get_collider() as Interactable
		if collider and collider.can_interact():
			return collider
	return null


func _update_interaction_ray() -> void:
	var hit: Interactable = _interaction_target()
	if hit != _current_target:
		_current_target = hit
		if _current_target:
			interactable_focused.emit(_current_target.get_prompt())
		else:
			interactable_unfocused.emit()
	elif _current_target:
		# Keep prompt updated in case toggle label changed
		interactable_focused.emit(_current_target.get_prompt())
