extends Node3D

const ChoppableTreeScript := preload("res://awakening/ChoppableTree.gd")

var player: PlayerController
var valley: Node3D
var statue: Node3D
var statue_light := SpotLight3D.new()
var drip := AudioStreamPlayer3D.new()
var cave_clue: Node3D = null
var cave_clue_target: Interactable = null
var pickups: Array[Interactable] = []
var herd: Array[Dictionary] = []
var choppables: Array[Node3D] = []
var spawned_logs: Array[Node3D] = []

var bark: Material = FieldModels.material(FieldModels.BARK, Color("d7b17c"))
var stem: Material = FieldModels.material(FieldModels.BARK, Color("839444"))
var stone: Material = FieldModels.material(FieldModels.ROCK, Color("b2b9b8"))
var mineral_mat: ShaderMaterial = null

var _drip_drop: MeshInstance3D = null
var _drip_ring: MeshInstance3D = null
var _drip_ring_mat: StandardMaterial3D = null
var _drip_floor_y: float = 0.0
var _drip_t: float = 0.0
var _deer_check_accum: float = 0.0


func _ready() -> void:
	for mat: StandardMaterial3D in [bark, stem, stone]:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = .082

	mineral_mat = ShaderMaterial.new()
	mineral_mat.shader = preload("res://awakening/Petrified.gdshader")
	mineral_mat.set_shader_parameter("rock", preload("res://awakening/rock_face_diff_1k.jpg"))
	mineral_mat.set_shader_parameter("moss", preload("res://assets/textures/moss_ground.png"))
	mineral_mat.set_shader_parameter("cracks", preload("res://awakening/mineral.png"))

	for deer: Node3D in valley.deer_actors:
		var anim: AnimationPlayer = deer.find_children("*", "AnimationPlayer", true, false)[0]
		for clip: String in ["Idle", "Walk"]:
			anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		herd.append({"node": deer, "anim": anim, "state": 0, "timer": 0.0, "speed": 0.0, "tilt": Vector2.ZERO, "sign": signf(deer.position.x)})

	for spot: Vector3 in [
		Vector3(.46, 0, -6.7), Vector3(-.62, 1, -9), Vector3(1.23, 2, -11.5), Vector3(-1.26, 3, -14),
		Vector3(.32, 0, -17.3), Vector3(2.1, 1, -20), Vector3(4.4, 2, -21), Vector3(6.9, 3, -23.4),
		Vector3(9, 0, -24), Vector3(12, 1, -23), Vector3(17, 2, -24), Vector3(19, 3, -25),
		Vector3(-3.8, 1, -19), Vector3(-6.4, 2, -18), Vector3(-8.5, 0, -18.4), Vector3(-12, 3, -19),
		Vector3(-16, 1, -18.3), Vector3(2.4, 3, -44.5), Vector3(-4.2, 0, -43), Vector3(11, 2, -47),
		# Additional sticks, flint, and vines so Hatchet + Campfire are comfortable to gather
		Vector3(-2.1, 1, -12.6), Vector3(3.4, 1, -15.8), Vector3(-5.8, 1, -22.4), Vector3(7.2, 1, -43.2),
		Vector3(-7.4, 0, -24.2), Vector3(5.6, 3, -17.4),
	]:
		_pickup(spot, ["flint", "dry_stick", "wild_berries", "vine"][int(spot.y)])

	_figure()
	_cave_clue()
	_spawn_choppables()


func _floor(x: float, z: float) -> Vector3:
	var a: float = floorf(x)
	var b: float = floorf(z)
	var u: float = x - a
	var v: float = z - b
	var h: float = valley.ground(a, b) * (1 - maxf(u, v)) + valley.ground(a + 1, b + 1) * minf(u, v)
	h += absf(u - v) * (valley.ground(a + 1, b) if u > v else valley.ground(a, b + 1))
	return Vector3(x, h, z)


func _area(root: Node3D, height: float, radius: float, text: String) -> Interactable:
	var target := Interactable.new()
	target.prompt_text = text
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(height, radius * 2)
	col.shape = capsule
	target.position.y = height * .5
	target.add_child(col)
	root.add_child(target)
	return target


func _pickup(p: Vector3, id: String) -> void:
	var root := Node3D.new()
	root.name = id + str(pickups.size())
	root.position = _floor(p.x, p.z)
	add_child(root)
	var title: String = "Flint Stone" if id == "flint" else ItemDatabase.get_item(id).display_name
	var target: Interactable = _area(root, .62 if id == "wild_berries" else .28, .33, "E  ·  " + title)
	target.interacted.connect(func(_actor: Node3D) -> void: player.collect(id, target))
	pickups.append(target)
	if id == "flint":
		for i: int in 3:
			var mesh: Mesh = valley.stones[i]
			var part: MeshInstance3D = valley.item(root, mesh, Vector3.ZERO, stone, false)
			part.scale = Vector3(.28, .22, .24) * (1 - .22 * i) / mesh.get_aabb().size
			part.rotation = Vector3(.34, i * 1.9, .63)
			part.position = Vector3(.147 * i - .14, .09, .095 * sin(i * 4)) - part.basis * mesh.get_aabb().get_center()
	elif id == "dry_stick":
		for i: int in 3:
			var start := Vector3(-.34, .094, i * .093 - .11)
			var end := Vector3(.36, .08, .14 - i * .12)
			FieldModels.beam(root, start, end, .032, bark, .014).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			FieldModels.beam(root, start.lerp(end, .64), end + Vector3(-.12, .09, .18), .015, bark, .007).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif id == "vine":
		for i: int in 18:
			var a: float = float(i) * .96
			var b: float = a + .96
			FieldModels.beam(root, Vector3(.23 * cos(a), .07 + .008 * i, .17 * sin(a)), Vector3(.23 * cos(b), .078 + .008 * i, .17 * sin(b)), .021, stem).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_leaves(root, Vector3(.2, .13, .03), .21)
	else:
		var bush: Node3D = FieldModels.LEAF.instantiate()
		bush.scale = Vector3.ONE * .91
		for m: Node in bush.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bush)
		for j: int in 5:
			var tip := Vector3(.218 * cos(j * 1.8), .43 + .11 * sin(j * 3.68), .21 * sin(j * 1.8))
			FieldModels.beam(root, Vector3.ZERO, tip, .012, stem).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_leaves(root, tip - Vector3.UP * .087, .14)
			for i: int in 4:
				valley.form(root, tip + Vector3(.044 * cos(i * 2.5), i * .022, .048 * sin(i * 2.5)), Vector3.ONE * .039, Color("c83946") if i % 2 else Color("852338"))


func _leaves(parent: Node3D, p: Vector3, size: float) -> void:
	for i: int in 3:
		var leaf := QuadMesh.new()
		leaf.size = Vector2.ONE * size
		var sprig: MeshInstance3D = valley.item(parent, leaf, p, valley.wind, false)
		sprig.rotation = Vector3(-.66, i * 1.86, .82 * i)


func _figure() -> void:
	statue = Node3D.new()
	statue.position = _floor(15.1, -25.4)
	statue.rotation.y = -1.09
	add_child(statue)
	var figure: Node3D = preload("res://assets/models/npc_nara.glb").instantiate()
	statue.add_child(figure)
	var rig: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var pose: Dictionary = {"upperarm_r": Vector3(-86, -22, -17), "lowerarm_r": Vector3(-39, -17, -8), "hand_r": Vector3(-12, 0, 29), "head": Vector3(-9, -17, 7), "upperarm_l": Vector3(-21, 0, 23), "lowerarm_l": Vector3(-20, 0, 0)}
	for bone: String in pose:
		var index: int = rig.find_bone(bone)
		if index >= 0:
			rig.set_bone_pose_rotation(index, Quaternion.from_euler(pose[bone] * (PI / 180)))
	for obj: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		obj.material_override = mineral_mat
	for j: int in 2:
		var last := Vector3(.18, .08, .06)
		for i: int in 22:
			var p := Vector3(.165 * cos(i * .48 + j), .06 + i * .045, .16 * sin(i * .48 + j))
			FieldModels.beam(statue, last, p, .013, stem).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i % 4 == 1:
				_leaves(statue, p, .19)
			last = p
	var tree: Node3D = preload("res://assets/models/tree_oak_ancient.glb").instantiate()
	tree.position = _floor(16.8, -26.1) - Vector3.UP * .24
	tree.scale = Vector3.ONE * 2.1
	add_child(tree)
	for k: int in 7:
		var fern: Node3D = FieldModels.LEAF.instantiate()
		fern.scale = Vector3.ONE * (.72 + k * .1)
		fern.position = Vector3(.95 * cos(k * 2), -.05, .46 * sin(k * 2) - .23)
		for m: Node in fern.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		statue.add_child(fern)
	var roots: Node3D = preload("res://assets/models/exposed_roots.glb").instantiate()
	roots.position = Vector3(0, -.1, -.86)
	statue.add_child(roots)
	statue.add_child(statue_light)
	statue_light.position = Vector3(-3.8, 7.3, 4.1)
	statue_light.look_at(statue.global_position + Vector3.UP * 0.85)
	statue_light.light_color = Color("ffe5b0")
	statue_light.spot_range = 13.5
	statue_light.spot_angle = 11
	statue_light.spot_angle_attenuation = 2.0
	statue_light.light_energy = 5.2
	statue_light.light_volumetric_fog_energy = 165.0
	statue_light.shadow_enabled = false
	valley.bend = statue.position
	var target: Interactable = _area(statue, 1.83, .45, "E  ·  Inspect")
	target.interacted.connect(func(_actor: Node3D) -> void: player.inspect())
	_solid(statue, Vector3(0, .85, 0), .31, 1.74)
	_solid(tree, Vector3(0, 1, 0), .39, 3.8)


func _cave_clue() -> void:
	cave_clue = Node3D.new()
	var origin: Vector3 = _floor(0.55, 0.35)
	cave_clue.position = origin
	_drip_floor_y = 0.08
	add_child(cave_clue)
	cave_clue.add_child(drip)
	drip.stream = preload("res://awakening/drip.wav")
	drip.unit_size = 4.5
	drip.max_distance = 17.0
	drip.position.y = 0.55

	# Broken remnants of the player's own petrified shell
	var carapace: Node3D = preload("res://awakening/Carapace.glb").instantiate()
	var shard_meshes: Array[Mesh] = []
	for m: Node in carapace.find_children("*", "MeshInstance3D", true, false):
		shard_meshes.append((m as MeshInstance3D).mesh)
	carapace.free()

	for i: int in mini(5, shard_meshes.size()):
		var ang: float = i * TAU / 5.0 + 0.35
		var rad: float = 0.34 if i > 0 else 0.0
		var shard := MeshInstance3D.new()
		shard.mesh = shard_meshes[i]
		shard.material_override = mineral_mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = Vector3(cos(ang) * rad, 0.045, sin(ang) * rad)
		shard.rotation = Vector3(0.95 if i > 0 else 1.25, ang + 0.7, 0.28 * i)
		shard.scale = Vector3.ONE * (1.2 if i == 0 else 1.55)
		cave_clue.add_child(shard)

	# Small visibly eroding central stone piece with wet mineral sheen
	var wet_mat := StandardMaterial3D.new()
	wet_mat.albedo_color = Color("5f736d")
	wet_mat.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	wet_mat.roughness = 0.14
	wet_mat.metallic = 0.08
	wet_mat.emission_enabled = true
	wet_mat.emission = Color("99bdb2")
	wet_mat.emission_energy_multiplier = 0.08
	var core_stone := MeshInstance3D.new()
	core_stone.mesh = valley.stones[0]
	core_stone.material_override = wet_mat
	core_stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_stone.scale = Vector3(0.26, 0.11, 0.24) / core_stone.mesh.get_aabb().size
	core_stone.position = Vector3(0.0, 0.055, 0.0) - core_stone.basis * core_stone.mesh.get_aabb().get_center()
	cave_clue.add_child(core_stone)

	# Mineral drip falling from cave ceiling + sunlit glow
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color("d8f3eb")
	drop_mat.emission_enabled = true
	drop_mat.emission = Color("ffe8ad")
	drop_mat.emission_energy_multiplier = 2.6
	drop_mat.roughness = 0.08
	var drop_mesh := SphereMesh.new()
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 5
	drop_mesh.radius = 0.022
	drop_mesh.height = 0.068
	_drip_drop = MeshInstance3D.new()
	_drip_drop.mesh = drop_mesh
	_drip_drop.material_override = drop_mat
	_drip_drop.position = Vector3(0.0, 4.1, 0.0)
	_drip_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cave_clue.add_child(_drip_drop)

	# Delicate expanding wet splash ring on the eroding stone
	_drip_ring_mat = StandardMaterial3D.new()
	_drip_ring_mat.albedo_color = Color(0.88, 0.95, 0.90, 0.0)
	_drip_ring_mat.emission_enabled = true
	_drip_ring_mat.emission = Color("ffe8b0")
	_drip_ring_mat.emission_energy_multiplier = 0.9
	_drip_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.038
	ring_mesh.outer_radius = 0.044
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 4
	_drip_ring = MeshInstance3D.new()
	_drip_ring.mesh = ring_mesh
	_drip_ring.material_override = _drip_ring_mat
	_drip_ring.position = Vector3(0.0, 0.105, 0.0)
	_drip_ring.scale = Vector3(1.0, 0.18, 1.0)
	_drip_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cave_clue.add_child(_drip_ring)

	cave_clue_target = _area(cave_clue, 0.72, 0.55, "E  ·  Inspect Mineral Drip")
	cave_clue_target.interacted.connect(func(_actor: Node3D) -> void: player.inspect_cave_clue())


func _spawn_choppables() -> void:
	for spot: Dictionary in valley.choppable_spots:
		var tree: Node3D = ChoppableTreeScript.new()
		tree.position = spot["pos"]
		add_child(tree)
		tree.setup(spot["kind"], float(spot["scale"]), float(spot["rot_y"]), int(spot["hits"]))
		tree.felled.connect(_on_tree_felled)
		choppables.append(tree)


func _on_tree_felled(_tree_node: Node3D, drop_points: Array[Vector3]) -> void:
	for dp: Vector3 in drop_points:
		spawn_wood_log(_floor(dp.x, dp.z))


func spawn_wood_log(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = world_pos
	root.rotation.y = randf_range(0.0, TAU)
	add_child(root)
	var log_art: Node3D = preload("res://assets/models/wood_log.glb").instantiate() as Node3D
	for m: Node in log_art.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(log_art)
	var target: Interactable = _area(root, 0.34, 0.42, "E  ·  Wood Log")
	target.interacted.connect(func(_actor: Node3D) -> void: player.collect("wood_log", target))
	spawned_logs.append(root)


func reset_dynamic_world() -> void:
	for log_node: Node3D in spawned_logs:
		if is_instance_valid(log_node):
			log_node.queue_free()
	spawned_logs.clear()
	for tree: Node3D in choppables:
		if is_instance_valid(tree):
			tree.queue_free()
	choppables.clear()
	_spawn_choppables()


func _solid(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	col.shape = cyl
	body.position = pos
	parent.add_child(body)
	body.add_child(col)


func react(dt: float) -> void:
	# Animate mineral drip only when near or inside the cave
	if _drip_drop and player.position.z > -18.0:
		if _drip_t < 1.62 and _drip_t + dt >= 1.62 and player.explored:
			drip.volume_db = -8.0 if player.statue_inspected and not player.cave_clue_inspected else -14.0
			drip.play()
		_drip_t = fmod(_drip_t + dt, 2.2)
		if _drip_t < 0.72:
			var hang: float = _drip_t / 0.72
			_drip_drop.visible = true
			_drip_drop.position.y = 4.1 - hang * 0.08
			_drip_drop.scale = Vector3(1.0 - 0.15 * hang, 0.8 + 0.55 * hang, 1.0 - 0.15 * hang)
		elif _drip_t < 1.62:
			var fall: float = (_drip_t - 0.72) / 0.90
			_drip_drop.visible = true
			_drip_drop.position.y = lerpf(4.02, _drip_floor_y, fall * fall)
			_drip_drop.scale = Vector3(0.85, 1.35, 0.85)
		else:
			_drip_drop.visible = false
			var splash: float = (_drip_t - 1.62) / 0.58
			var sc: float = 0.6 + splash * 1.9
			_drip_ring.scale = Vector3(sc, 0.18, sc)
			_drip_ring_mat.albedo_color.a = (1.0 - splash) * 0.36

	_deer_check_accum += dt
	var do_proximity: bool = _deer_check_accum >= 0.2
	if do_proximity:
		_deer_check_accum = 0.0
		if statue_light:
			statue_light.visible = player.position.distance_squared_to(statue.position) <= 324.0

	for animal: Dictionary in herd:
		_step_deer(animal, dt, do_proximity)


func _step_deer(animal: Dictionary, dt: float, check: bool) -> void:
	var deer: Node3D = animal.node
	var anim: AnimationPlayer = animal.anim
	var pos: Vector3 = deer.position
	var offset: Vector3 = player.position - pos
	if animal.state == 0 and check and offset.length_squared() < 64.0:
		animal.state = 1
		animal.timer = 1.32
		anim.play("Idle", .28)
		anim.speed_scale = 1.0

	var heading: float = deer.rotation.y
	var pace: float = 0.0
	animal.timer -= dt
	if animal.state == 1:
		heading = atan2(offset.x, offset.z)
		if offset.length_squared() > 100.0:
			animal.state = 0
		elif animal.timer <= 0.0 and offset.length_squared() < 32.49:
			animal.state = 2
			animal.timer = 4.3
			animal.sign = -signf(offset.x) if absf(offset.x) > .7 else signf(pos.x)
			if absf(pos.x) > 29:
				animal.sign = -signf(pos.x)
		elif absf(angle_difference(deer.rotation.y, heading)) > 0.13:
			pace = 0.67

	if animal.state == 2:
		var lead: float = pos.x + animal.sign * 2.35
		var bank: float = -20.6 - 3.0 * sin(lead * .145)
		if lead > 10 and lead < 20:
			bank = maxf(bank, -21.7)
		heading = atan2(lead - pos.x, bank - pos.z)
		pace = 3.6 * smoothstep(0.0, 0.65, animal.timer)
		if animal.timer <= 0.0:
			animal.state = 0

	var turn: float = angle_difference(deer.rotation.y, heading)
	pace *= lerpf(1.0, 0.39, smoothstep(0.3, 2.3, absf(turn)))
	animal.speed = move_toward(animal.speed, pace, dt * 7.8)
	if animal.speed > 0.025:
		# Stag faces local +Z. Turn only while stepping and never strafe.
		var weight: float = minf(1.0 - exp(-6.5 * dt), 2.65 * dt / maxf(.001, absf(turn)))
		deer.rotation.y = lerp_angle(deer.rotation.y, heading, weight)
		var ahead: Vector3 = pos + Vector3(sin(deer.rotation.y), 0, cos(deer.rotation.y)) * animal.speed * dt
		deer.position = _floor(ahead.x, ahead.z) - Vector3.UP * .035
		if anim.current_animation != "Walk":
			anim.play("Walk", .17)
		anim.speed_scale = pos.distance_to(deer.position) / (dt * 1.86)
	elif anim.current_animation == "Walk":
		anim.play("Idle", .26)
		anim.speed_scale = .87

	if check:
		var fwd := Vector2(sin(deer.rotation.y), cos(deer.rotation.y)) * .5
		var side := Vector2(fwd.y, -fwd.x)
		var p := Vector2(deer.position.x, deer.position.z)
		animal.tilt = Vector2(-_grade(p, fwd), _grade(p, side)) * .72
	var ease: float = 1.0 - exp(-5.0 * dt)
	deer.rotation.x = lerpf(deer.rotation.x, animal.tilt.x, ease)
	deer.rotation.z = lerpf(deer.rotation.z, animal.tilt.y, ease)


func _grade(p: Vector2, axis: Vector2) -> float:
	return clampf(atan(valley.ground(p.x + axis.x, p.y + axis.y) - valley.ground(p.x - axis.x, p.y - axis.y)), -.46, .46)
