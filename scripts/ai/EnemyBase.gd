class_name EnemyBase
extends CharacterBody3D
## Reusable finite-state-machine enemy base with sight occlusion, sound investigation, navigation, and telegraphed attacks.

signal enemy_died(enemy_id: String, enemy_node: EnemyBase)

enum State { IDLE, PATROL, INVESTIGATE, PURSUIT, TELEGRAPH, ATTACK, STAGGER, RETREAT, DEAD }

@export var enemy_id: String = ""
@export var display_name: String = "Hostile Entity"
@export var max_health: float = 65.0
@export var move_speed: float = 3.2
@export var chase_speed: float = 4.6
@export var sight_range: float = 18.0
@export var sight_fov_deg: float = 115.0
@export var attack_range: float = 2.1
@export var attack_damage: float = 14.0
@export var telegraph_duration: float = 0.45
@export var attack_cooldown: float = 1.05
@export var xp_reward: int = 30
@export var patrol_radius: float = 7.0
@export var drops: Array[Dictionary] = [{"item_id": "scrap_metal", "qty": 1}]
@export var is_neutral_until_provoked: bool = false

var state: State = State.PATROL
var health: float = 65.0
var _spawn_pos: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _investigate_pos: Vector3 = Vector3.ZERO
var _player_ref: Node3D = null
var _state_timer: float = 0.0
var _attack_cd_timer: float = 0.0
var _anim_phase: float = 0.0
var _provoked: bool = false

var _visual_root: Node3D
var _nav_agent: NavigationAgent3D
var _sfx_player: AudioStreamPlayer3D

var _sfx_hit: AudioStream = preload("res://assets/audio/enemy_hit.wav")
var _sfx_alert: AudioStream = preload("res://assets/audio/enemy_alert.wav")


func sync_from_gamestate() -> void:
	if enemy_id != "" and GameState.dead_enemies.has(enemy_id):
		queue_free()


func _ready() -> void:
	add_to_group("persistent_world")
	if enemy_id != "" and GameState.dead_enemies.has(enemy_id):
		queue_free()
		return
	collision_layer = 4
	collision_mask = 5 # Collides with World (1) + Enemies/Player (4/1)
	add_to_group("enemies")
	add_to_group("noise_listeners")
	health = max_health
	_spawn_pos = global_position
	_patrol_target = _spawn_pos

	_visual_root = Node3D.new()
	add_child(_visual_root)

	_nav_agent = NavigationAgent3D.new()
	_nav_agent.path_desired_distance = 0.8
	_nav_agent.target_desired_distance = 1.1
	add_child(_nav_agent)

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.max_distance = 28.0
	add_child(_sfx_player)

	_build_body()
	_pick_new_patrol()


func _build_body() -> void:
	pass


func get_state_name() -> String:
	return State.keys()[state]


func on_world_noise(noise_pos: Vector3, radius: float, source: Node) -> void:
	if state == State.DEAD or not source or not source.is_in_group("player"):
		return
	var dist := global_position.distance_to(noise_pos)
	if dist <= radius + 4.0:
		if state in [State.IDLE, State.PATROL]:
			_investigate_pos = noise_pos
			state = State.INVESTIGATE
			_state_timer = 4.5


func _physics_process(delta: float) -> void:
	if state == State.DEAD or GameState.is_paused:
		return

	if not is_on_floor():
		velocity.y -= 15.0 * delta

	if _attack_cd_timer > 0.0:
		_attack_cd_timer = maxf(0.0, _attack_cd_timer - delta)

	if not _player_ref:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			_player_ref = players[0] as Node3D

	var sees_player := _can_see_player()
	if sees_player and (not is_neutral_until_provoked or _provoked):
		if state in [State.IDLE, State.PATROL, State.INVESTIGATE]:
			_enter_pursuit()

	match state:
		State.IDLE:
			velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_pick_new_patrol()
				state = State.PATROL

		State.PATROL:
			_steer_toward(_patrol_target, move_speed, delta)
			if global_position.distance_to(_patrol_target) < 1.3 or _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = randf_range(1.2, 2.6)
			else:
				_state_timer -= delta

		State.INVESTIGATE:
			_steer_toward(_investigate_pos, move_speed * 1.15, delta)
			_state_timer -= delta
			if global_position.distance_to(_investigate_pos) < 1.6 or _state_timer <= 0.0:
				state = State.IDLE
				_state_timer = 1.8

		State.PURSUIT:
			if not _player_ref:
				state = State.PATROL
			else:
				var d := global_position.distance_to(_player_ref.global_position)
				if d > sight_range * 1.65 and not sees_player:
					_investigate_pos = _player_ref.global_position
					state = State.INVESTIGATE
					_state_timer = 3.5
				elif d <= attack_range and _attack_cd_timer <= 0.0 and sees_player:
					state = State.TELEGRAPH
					_state_timer = telegraph_duration
					velocity.x = 0.0
					velocity.z = 0.0
					_on_telegraph_start()
				else:
					_steer_toward(_player_ref.global_position, chase_speed, delta)

		State.TELEGRAPH:
			velocity.x = lerpf(velocity.x, 0.0, delta * 12.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 12.0)
			if _player_ref:
				_face_target(_player_ref.global_position, delta * 8.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.ATTACK
				_perform_attack()
				_attack_cd_timer = attack_cooldown
				_state_timer = 0.25

		State.ATTACK:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.PURSUIT

		State.STAGGER:
			velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.PURSUIT

		State.RETREAT:
			if _player_ref:
				var away := global_position + (global_position - _player_ref.global_position).normalized() * 6.0
				_steer_toward(away, chase_speed, delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.PATROL

	move_and_slide()
	_animate_body(delta)


func _steer_toward(target: Vector3, spd: float, delta: float) -> void:
	var next_pt := target
	if _nav_agent and NavigationServer3D.map_get_iteration_id(_nav_agent.get_navigation_map()) > 0:
		_nav_agent.target_position = target
		if not _nav_agent.is_navigation_finished():
			next_pt = _nav_agent.get_next_path_position()
	var dir := next_pt - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
		velocity.x = lerpf(velocity.x, dir.x * spd, clampf(delta * 7.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * spd, clampf(delta * 7.0, 0.0, 1.0))
		_face_target(next_pt, delta * 6.5)


func _face_target(target: Vector3, weight: float) -> void:
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if flat.length_squared() > 0.005:
		var target_yaw := atan2(-flat.x, -flat.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _can_see_player() -> bool:
	if not _player_ref:
		return false
	var to_p := (_player_ref.global_position + Vector3(0, 1.1, 0)) - (global_position + Vector3(0, 1.1, 0))
	var dist := to_p.length()
	if dist > sight_range:
		return false
	if dist > 2.2:
		var fwd := -global_transform.basis.z
		var cos_half := cos(deg_to_rad(sight_fov_deg * 0.5))
		if fwd.dot(to_p.normalized()) < cos_half:
			return false
	# Line-of-sight wall occlusion (collision_mask = 1 ignores entities, tests world walls & terrain)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.15, 0), _player_ref.global_position + Vector3(0, 1.15, 0))
	q.collision_mask = 1
	q.exclude = [self.get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty() or hit.get("collider", null) == _player_ref


func _enter_pursuit() -> void:
	state = State.PURSUIT
	_sfx_player.stream = _sfx_alert
	_sfx_player.play()


func _on_telegraph_start() -> void:
	_visual_root.scale = Vector3(1.12, 0.92, 1.12)


func _perform_attack() -> void:
	_visual_root.scale = Vector3.ONE
	if not _player_ref:
		return
	if global_position.distance_to(_player_ref.global_position) <= attack_range + 0.65:
		var stats := _player_ref.get_node_or_null("PlayerStats") as PlayerStats
		if stats:
			stats.take_damage(attack_damage, enemy_id)


func _animate_body(delta: float) -> void:
	_anim_phase += delta * (4.0 + Vector2(velocity.x, velocity.z).length() * 1.4)
	_visual_root.position.y = sin(_anim_phase) * 0.04 if Vector2(velocity.x, velocity.z).length() > 0.3 else 0.0
	_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, clampf(delta * 8.0, 0.0, 1.0))


func take_damage(amount: float, damage_type: String = "kinetic", _hit_pos: Vector3 = Vector3.ZERO, _hit_norm: Vector3 = Vector3.UP) -> void:
	if state == State.DEAD:
		return
	_provoked = true
	health -= amount
	_sfx_player.stream = _sfx_hit
	_sfx_player.pitch_scale = randf_range(0.88, 1.12)
	_sfx_player.play()
	_visual_root.scale = Vector3(0.92, 1.14, 0.92)

	if health <= 0.0:
		_die()
		return

	if damage_type == "electrical" or state != State.STAGGER and amount >= 22.0:
		state = State.STAGGER
		_state_timer = 1.1 if (damage_type == "electrical") else 0.35
	elif state in [State.IDLE, State.PATROL, State.INVESTIGATE]:
		_enter_pursuit()


func _die() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	if enemy_id != "" and not GameState.dead_enemies.has(enemy_id):
		GameState.dead_enemies.append(enemy_id)
	_spawn_loot_and_xp()
	enemy_died.emit(enemy_id, self)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.9, 0.12, 0.9), 0.32)
	tw.finished.connect(queue_free)


func _spawn_loot_and_xp() -> void:
	if _player_ref:
		var stats := _player_ref.get_node_or_null("PlayerStats") as PlayerStats
		if stats:
			stats.grant_xp(xp_reward)
	if drops.is_empty():
		return
	var pick := drops[randi() % drops.size()]
	var pickup := ItemPickup.new()
	pickup.item_id = str(pick.get("item_id", "scrap_metal"))
	pickup.quantity = int(pick.get("qty", 1))
	var drop_pos := global_position + Vector3(0.0, 0.35, 0.0)
	if get_parent():
		get_parent().add_child(pickup)
		pickup.global_position = drop_pos


func _pick_new_patrol() -> void:
	var ang := randf_range(0.0, TAU)
	var dist := randf_range(1.5, patrol_radius)
	_patrol_target = _spawn_pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	_state_timer = 5.0
