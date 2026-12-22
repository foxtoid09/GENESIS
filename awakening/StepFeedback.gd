extends Node
## Offset only the view. The capsule and interaction distance stay in world units.
const STEP_HEIGHT := .32
var height_offset: float = 0
var landing: float = 0
var gather_time: float = 0
var impact_time: float = 0
var _pulse: float = 0
var _visual: Node3D
var _base_scale := Vector3.ONE
var _down := KinematicCollision3D.new()
var _sound := AudioStreamPlayer.new()
var _assist := ShapeCast3D.new()
var _line := PhysicsRayQueryParameters3D.new()


func setup(body: CharacterBody3D, ray: RayCast3D) -> void:
	add_child(_sound)
	_sound.bus = "SFX"
	_sound.stream = preload("res://awakening/gather.wav")
	_sound.volume_db = -10
	_sound.max_polyphony = 3
	var sphere := SphereShape3D.new()
	sphere.radius = .155
	_assist.shape = sphere
	_assist.enabled = false
	_assist.target_position = ray.target_position.limit_length(ray.target_position.length() - sphere.radius)
	_assist.collision_mask = 2
	_assist.collide_with_bodies = false
	_assist.collide_with_areas = true
	_assist.max_results = 4
	ray.add_child(_assist)
	_line.collision_mask = 1
	_line.exclude = [body.get_rid()]


func nearby() -> Interactable:
	_assist.force_shapecast_update()
	_line.from = _assist.global_position
	var space: PhysicsDirectSpaceState3D = _assist.get_world_3d().direct_space_state
	var best: Interactable = null
	var nearest: float = INF
	for i: int in _assist.get_collision_count():
		var target := _assist.get_collider(i) as Interactable
		if not target or not target.can_interact():
			continue
		_line.to = _assist.get_collision_point(i)
		var distance: float = _line.from.distance_squared_to(_line.to)
		if distance < nearest and space.intersect_ray(_line).is_empty():
			nearest = distance
			best = target
	return best


func highlight(target: Interactable, dt: float) -> void:
	var item: Node3D = target.get_parent().get_node_or_null("PickupArt") if target and target.enabled and target.has_meta("pickup") else null
	if not is_instance_valid(_visual):
		_visual = null
	if _visual != item:
		if _visual:
			_visual.scale = _base_scale
		_visual = item
		_pulse = 0.0
		if item:
			_base_scale = item.scale
	if item:
		_pulse += dt
		item.scale = _base_scale * (1.0 + smoothstep(0,.15,_pulse)*(.061+.026*sin(_pulse*4.3)))


func pickup() -> void:
	gather_time = .24
	_sound.pitch_scale = randf_range(.93,1.1)
	_sound.play()
	highlight(null,0)


func reset() -> void:
	highlight(null,0)
	_sound.stop()
	height_offset = 0
	landing = 0
	impact_time = 0
	gather_time = 0


func try_step(body: CharacterBody3D, dt: float) -> void:
	if not body.is_on_floor() or not body.is_on_wall() or body.velocity.y > .01:
		return
	var move := Vector3(body.velocity.x,0,body.velocity.z) * dt
	if move.length_squared() < .00001 or move.dot(body.get_wall_normal()) > -.001:
		return
	var up := Vector3.UP * STEP_HEIGHT
	var above: Transform3D = body.global_transform
	if body.test_move(above,up):
		return
	above.origin += up
	# Probe slightly past the lip so the round base finds the tread.
	var reach: Vector3 = move + move.normalized() * .14
	if body.test_move(above,reach):
		return
	above.origin += reach
	if not body.test_move(above,-up,_down) or _down.get_normal().y < cos(body.floor_max_angle):
		return
	var lift: float = STEP_HEIGHT + _down.get_travel().y
	if lift > .015:
		body.position.y += lift
		height_offset -= lift


func offset(dt: float) -> Vector3:
	var scale: float = .2 if SettingsManager.reduced_motion else 1.0
	height_offset = lerpf(height_offset,0,1-exp(-16*dt))
	gather_time = maxf(0,gather_time-dt)
	impact_time = maxf(0,impact_time-dt)
	landing = maxf(0,landing-dt)
	var reach: float = sin(PI*gather_time/.24)
	var thud: float = sin(PI*landing/.22)
	var punch: float = sin(PI*impact_time/.11)*SettingsManager.camera_shake_scale
	return Vector3(.009*punch, height_offset - scale*(.042*reach+.058*thud+.022*punch), -scale*(.044*reach+.026*punch)) * Vector3(scale,1,1)
