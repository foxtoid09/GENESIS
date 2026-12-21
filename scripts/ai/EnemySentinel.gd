class_name EnemySentinel
extends EnemyBase
## Ancient Genesis hovering security drone (ranged energy bolts, stunned by electrical attacks).


func _ready() -> void:
	display_name = "Sentinel Drone"
	max_health = 85.0
	move_speed = 2.6
	chase_speed = 3.5
	sight_range = 24.0
	attack_range = 14.0
	attack_damage = 12.0
	telegraph_duration = 0.55
	attack_cooldown = 1.35
	xp_reward = 45
	drops = [{"item_id": "elec_parts", "qty": 2}, {"item_id": "battery_cell", "qty": 1}]
	super._ready()


func _build_body() -> void:
	var col_sh := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.52
	col_sh.shape = sph
	col_sh.position.y = 1.45
	add_child(col_sh)

	var sc := load("res://assets/models/enemy_sentinel.glb") as PackedScene
	if sc:
		var inst := sc.instantiate()
		inst.rotation_degrees.y = 180.0
		_visual_root.add_child(inst)


func take_damage(amount: float, damage_type: String = "kinetic", hit_pos: Vector3 = Vector3.ZERO, hit_norm: Vector3 = Vector3.UP) -> void:
	var actual := amount * 1.45 if damage_type == "electrical" else amount
	super.take_damage(actual, damage_type, hit_pos, hit_norm)
	if damage_type == "electrical" and state != State.DEAD:
		state = State.STAGGER
		_state_timer = 2.4


func _perform_attack() -> void:
	_visual_root.scale = Vector3.ONE
	if not _player_ref:
		return
	# Energy bolt trace
	var start := global_position + Vector3(0, 1.45, 0)
	var end := _player_ref.global_position + Vector3(0, 1.15, 0)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(start, end)
	q.collision_mask = 1
	q.exclude = [self.get_rid()]
	var hit := space.intersect_ray(q)
	_spawn_beam(start, hit.get("position", end))
	if hit.is_empty() or hit.get("collider", null) == _player_ref:
		var stats := _player_ref.get_node_or_null("PlayerStats") as PlayerStats
		if stats:
			stats.take_damage(attack_damage, enemy_id)


func _spawn_beam(a: Vector3, b: Vector3) -> void:
	var parent := get_tree().current_scene
	if not parent:
		return
	var dist := a.distance_to(b)
	if dist < 0.2:
		return
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, dist)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.98, 0.28, 0.24, 0.95)
	bm.material = mat
	beam.mesh = bm
	parent.add_child(beam)
	beam.global_position = (a + b) * 0.5
	beam.look_at(b, Vector3.UP)
	var tw := beam.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.16)
	tw.finished.connect(beam.queue_free)


func _animate_body(delta: float) -> void:
	_anim_phase += delta * 3.2
	_visual_root.position.y = sin(_anim_phase) * 0.14
	if state == State.STAGGER:
		_visual_root.rotation.z = sin(_anim_phase * 8.0) * 0.25
	else:
		_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, delta * 6.0)
	_visual_root.scale = _visual_root.scale.lerp(Vector3.ONE, clampf(delta * 8.0, 0.0, 1.0))
