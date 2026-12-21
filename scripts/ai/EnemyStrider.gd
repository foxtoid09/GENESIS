class_name EnemyStrider
extends EnemyBase
## Bio-engineered quadruped stalking The Overgrowth (curious until provoked, fast lunge attacks).


func _ready() -> void:
	display_name = "The Strider"
	max_health = 70.0
	move_speed = 2.9
	chase_speed = 5.4
	sight_range = 19.0
	attack_range = 2.2
	attack_damage = 14.0
	telegraph_duration = 0.40
	xp_reward = 35
	is_neutral_until_provoked = true
	drops = [{"item_id": "bio_sample", "qty": 1}, {"item_id": "ration_pack", "qty": 1}]
	super._ready()


func _build_body() -> void:
	var col_sh := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.46
	cap.height = 1.25
	col_sh.shape = cap
	col_sh.position.y = 0.65
	add_child(col_sh)

	var sc := load("res://assets/models/enemy_strider.glb") as PackedScene
	if sc:
		var inst := sc.instantiate()
		inst.rotation_degrees.y = 180.0
		_visual_root.add_child(inst)


func _animate_body(delta: float) -> void:
	super._animate_body(delta)
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.3:
		_visual_root.rotation.x = sin(_anim_phase * 2.0) * 0.08
	elif state == State.TELEGRAPH:
		_visual_root.rotation.x = 0.22
	else:
		_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.0, delta * 8.0)
