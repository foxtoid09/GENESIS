extends Node3D
## Choppable valley sapling / young tree that falls naturally and drops Wood Logs.

signal felled(tree_node: Node3D, drop_points: Array[Vector3])

var hits_remaining: int = 3
var is_felled: bool = false
var _trunk_body: StaticBody3D = null
var _visual: Node3D = null
var _chop_sfx: AudioStreamPlayer3D = null
var _fall_sfx: AudioStreamPlayer3D = null
var _chips: CPUParticles3D = null


func setup(kind: String, tree_scale: float, rot_y: float, hits: int) -> void:
	hits_remaining = hits
	rotation.y = rot_y
	var model_path: String = "res://assets/models/tree_pine_young.glb" if kind == "pine" else "res://assets/models/tree_birch_split.glb"
	var scene: PackedScene = load(model_path)
	_visual = scene.instantiate() as Node3D
	_visual.scale = Vector3.ONE * tree_scale
	add_child(_visual)

	_trunk_body = StaticBody3D.new()
	_trunk_body.collision_layer = 1
	_trunk_body.collision_mask = 0
	_trunk_body.set_meta("choppable_tree", self)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.26 * tree_scale
	cyl.height = 4.2
	col.shape = cyl
	col.position.y = 2.0
	_trunk_body.add_child(col)
	add_child(_trunk_body)

	_chop_sfx = AudioStreamPlayer3D.new()
	_chop_sfx.stream = preload("res://awakening/chop.wav")
	_chop_sfx.max_distance = 22.0
	add_child(_chop_sfx)
	_chop_sfx.bus = "SFX"

	_fall_sfx = AudioStreamPlayer3D.new()
	_fall_sfx.stream = preload("res://awakening/tree_fall.wav")
	_fall_sfx.max_distance = 28.0
	add_child(_fall_sfx)
	_fall_sfx.bus = "SFX"

	_chips = CPUParticles3D.new()
	_chips.position = Vector3(0.0, 1.05, 0.0)
	_chips.one_shot = true
	_chips.emitting = false
	_chips.amount = 17
	_chips.angular_velocity_min = -640
	_chips.angular_velocity_max = 640
	_chips.scale_amount_min = .48
	_chips.scale_amount_max = 1.3
	_chips.lifetime = 0.48
	_chips.explosiveness = 0.92
	_chips.direction = Vector3.UP
	_chips.spread = 85.0
	_chips.initial_velocity_min = 1.6
	_chips.initial_velocity_max = 3.2
	_chips.gravity = Vector3(0.0, -9.8, 0.0)
	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3(.071,.014,.024)
	var chip_mat := StandardMaterial3D.new()
	chip_mat.albedo_color = Color("d9ad70")
	chip_mat.roughness = 0.92
	chip_mesh.material = chip_mat
	_chips.mesh = chip_mesh
	_chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chips)


func apply_chop(attacker_pos: Vector3, force: int = 1, contact: Vector3 = Vector3.INF) -> void:
	if is_felled:
		return
	hits_remaining -= force
	_chop_sfx.pitch_scale = randf_range(0.92, 1.08)
	_chop_sfx.play()
	if contact.is_finite():
		_chips.global_position = contact
		_chips.direction = (attacker_pos - contact + Vector3.UP*1.9).normalized()
	_chips.restart()
	_chips.emitting = true

	var away: Vector3 = global_position - attacker_pos
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = Vector3.FORWARD
	away = away.normalized()

	if hits_remaining > 0:
		var local_axis: Vector3 = (global_transform.basis.inverse() * away).cross(Vector3.UP).normalized()
		if local_axis.length_squared() < 0.01:
			local_axis = Vector3.RIGHT
		var tw := create_tween()
		tw.tween_property(_visual, "quaternion", Quaternion(local_axis, -0.075), 0.07)
		tw.tween_property(_visual, "quaternion", Quaternion.IDENTITY, 0.14)
		return

	is_felled = true
	_trunk_body.collision_layer = 0
	_fall_sfx.play()

	var fall_axis: Vector3 = (global_transform.basis.inverse() * Vector3.UP).cross(global_transform.basis.inverse() * away).normalized()
	if fall_axis.length_squared() < 0.01:
		fall_axis = Vector3.RIGHT
	var fall_q := Quaternion(fall_axis, deg_to_rad(86.0))
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(_visual, "quaternion", fall_q, 0.95)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual, "position:y", -0.14, 0.15)
	tw.finished.connect(func() -> void:
		var drops: Array[Vector3] = [
			global_position + away * 1.45 + Vector3(0.28, 0.0, -0.18),
			global_position + away * 2.35 + Vector3(-0.24, 0.0, 0.22),
			global_position + away * 3.15 + Vector3(0.14, 0.0, 0.16),
		]
		felled.emit(self, drops)
	)


func set_felled_immediately() -> void:
	is_felled = true
	hits_remaining = 0
	if is_instance_valid(_trunk_body):
		_trunk_body.collision_layer = 0
	if is_instance_valid(_visual):
		_visual.quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(86.0))
		_visual.position.y = -0.14
