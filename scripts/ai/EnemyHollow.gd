class_name EnemyHollow
extends EnemyBase
## Dormant damaged biological reconstruction found in Vault 04 & ruins; wakes to noise/proximity.


func _ready() -> void:
	display_name = "The Hollow"
	max_health = 55.0
	move_speed = 1.9
	chase_speed = 3.85
	sight_range = 14.0
	attack_range = 1.95
	attack_damage = 16.0
	telegraph_duration = 0.50
	xp_reward = 30
	drops = [{"item_id": "scrap_metal", "qty": 2}, {"item_id": "ammo_9mm", "qty": 4}]
	super._ready()
	state = State.IDLE
	_state_timer = 10.0


func _build_body() -> void:
	var col_sh := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	col_sh.shape = cap
	col_sh.position.y = 0.86
	add_child(col_sh)

	var sc := load("res://assets/models/enemy_hollow.glb") as PackedScene
	if sc:
		var inst := sc.instantiate()
		inst.rotation_degrees.y = 180.0
		_visual_root.add_child(inst)


func _animate_body(delta: float) -> void:
	super._animate_body(delta)
	if Vector2(velocity.x, velocity.z).length() > 0.25:
		_visual_root.rotation.z = sin(_anim_phase * 2.2) * 0.09
	else:
		_visual_root.rotation.z = lerpf(_visual_root.rotation.z, 0.0, delta * 5.0)
