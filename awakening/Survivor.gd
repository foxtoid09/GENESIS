extends Node3D
## A single rig stays in the world from discovery through camp life.

var rig: Skeleton3D
var anim: AnimationPlayer
var crust: Array[ShaderMaterial] = []
var home: Transform3D
var model: Node3D
var mira: bool
var rest_hip: Vector3
var target: Interactable
var dust := CPUParticles3D.new()
var chips := CPUParticles3D.new()
var camp_active: bool = false
var glance_yaw: float = 0
var glance_pitch: float = 0
var warming: float = 0
var work: float = 0
var prop: Node3D
var faces: Array[MeshInstance3D] = []


func setup(id: String, base: Node3D, trail: Node) -> void:
	mira = id == "mira"
	transform = base.transform
	home = transform
	model = (preload("res://assets/models/npc_nara.glb") if mira else preload("res://assets/models/npc_silas.glb")).instantiate()
	add_child(model)
	rig = model.find_children("*", "Skeleton3D", true, false)[0]
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	rest_hip = rig.get_bone_rest(rig.find_bone("pelvis")).origin
	for clip: String in ["walk", "idle_look", "idle_breathing", "talk_gesture"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 31
		faces.append(mesh)
		for i: int in mesh.mesh.get_surface_count():
			var mat: ShaderMaterial = trail.mineral_mat.duplicate()
			var original: StandardMaterial3D = mesh.get_active_material(i)
			mat.set_shader_parameter("garment", original.albedo_texture)
			mat.set_shader_parameter("tint", original.albedo_color)
			crust.append(mat)
	var bone := BoneAttachment3D.new()
	bone.bone_name = "hand_r" if mira else "pelvis"
	rig.add_child(bone)
	if mira:
		prop = Node3D.new()
		bone.add_child(prop)
		var weave: StandardMaterial3D = trail.bark.duplicate()
		weave.albedo_color = Color("b48854")
		weave.uv1_scale = Vector3(5, 4, 1)
		FieldModels.beam(prop, Vector3(0,-.19,0), Vector3(0,-.075,0), .088, weave, .105)
		FieldModels.beam(prop, Vector3(0,-.075,0), Vector3.ZERO, .105, weave, .041)
		for i: int in 4:
			var y: float = -.17 + i * .03
			FieldModels.beam(prop, Vector3(0,y,0), Vector3(0,y+.009,0), .095+i*.004, trail.stem)
	else:
		prop = preload("res://assets/models/stone_hatchet.glb").instantiate()
		bone.add_child(prop)
		prop.position = Vector3(.19, -.28, .075)
		prop.rotation.x = 1.44
		prop.scale = Vector3.ONE*.86
	for m: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 12
		m.set_meta("stone", trail.mineral_mat)
	_particles(dust, true, trail)
	_particles(chips, false, trail)
	target = trail._area(self, 1.31 if mira else 1.78, .46, "E  ·  Inspect")
	reset()


func _particles(p: CPUParticles3D, soft: bool, trail: Node) -> void:
	add_child(p)
	p.emitting = false
	p.amount = 98 if soft else 32
	p.lifetime = 1.65 if soft else .72
	p.local_coords = false
	p.position.y = .78
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(.2, .56, .13)
	p.direction = Vector3.UP
	p.spread = 138
	p.initial_velocity_min = .08
	p.initial_velocity_max = .38 if soft else .78
	p.gravity = Vector3(0,-.38 if soft else -6.8,0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if soft:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE*.108
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = true
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(.5,.5)
		tex.fill_to = Vector2(1,.5)
		tex.gradient = Gradient.new()
		tex.gradient.colors = PackedColorArray([Color(.76,.71,.63,.31), Color(.7,.66,.6,0)])
		mat.albedo_texture = tex
		quad.material = mat
		p.mesh = quad
		p.color_ramp = Gradient.new()
		p.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
		p.scale_amount_max = 2.2
	else:
		p.mesh = trail.valley.stones[0]
		p.scale_amount_min = .012 / p.mesh.get_aabb().size.length()
		p.scale_amount_max = p.scale_amount_min*4
		p.angular_velocity_max = 360
		p.material_override = trail.stone


func _stone(on: bool) -> void:
	var idx: int = 0
	for mesh: MeshInstance3D in faces:
		for i: int in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, crust[idx] if on else null)
			idx += 1
	for m: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		m.material_override = m.get_meta("stone") if on else null


func reset() -> void:
	camp_active = false
	relax()
	anim.stop()
	rig.reset_bone_poses()
	transform = home
	target.enabled = true
	target.collision_layer = 2
	_stone(true)
	pose(0, 0)


func pose(t: float, player_yaw: float) -> void:
	var shed: float = smoothstep(2.0, 9.5, t)
	for mat: ShaderMaterial in crust:
		mat.set_shader_parameter("shed",shed)
	dust.emitting = t > 3 and t < 9.6
	chips.emitting = t > 4 and t < 9
	var drop: float = smoothstep(7.4,8.3,t)
	var stand: float = smoothstep(12.2,14.7,t)
	var bend: float = (1.0 - stand) * (1.0 if mira else drop)
	var step: float = (1.0 - drop) if not mira else 0.0
	var breath: float = sin(smoothstep(8.6,10.3,t)*PI)
	var turn: float = smoothstep(12.0,15.0,t)
	rotation.y = lerp_angle(home.basis.get_euler().y,player_yaw,turn)
	var down: float = bend*(.42 + .054*drop)
	rig.set_bone_pose_position(rig.find_bone("pelvis"), rest_hip - Vector3.UP*(down+.035*step))
	_rotate("thigh_l", -83*bend-22*step,0,9*bend)
	_rotate("calf_l", 82*bend+12*step)
	_rotate("thigh_r", 12*bend+15*step,0,-7*bend)
	_rotate("calf_r", 81*bend+14*step)
	_rotate("foot_r", -21*bend)
	_rotate("spine_01", bend*18 - breath*9)
	_rotate("upperarm_r", -57*bend-24*step,0,6*bend)
	_rotate("lowerarm_r", -49*bend-14*step, 11*bend, 23*bend)
	_rotate("upperarm_l", -8*bend+18*step,0,14*bend)
	_rotate("lowerarm_l", -23*bend-10*step)
	var glance: float = 40*smoothstep(9,10.6,t)-76*smoothstep(10.6,12.3,t)+36*turn
	_rotate("head", 12*bend-18*breath-2*turn, glance, -5*bend)
	if mira:
		prop.global_basis = Basis.IDENTITY
	if t >= 9.5 and faces[0].get_surface_override_material(0) != null:
		_stone(false)


func _rotate(bone: String, x: float, y: float = 0, z: float = 0) -> void:
	rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion.from_euler(Vector3(x,y,z)*PI/180.0))


func awaken(clip: String) -> void:
	_stone(false)
	target.enabled = false
	target.collision_layer = 0
	dust.emitting = false
	chips.emitting = false
	rig.reset_bone_poses()
	anim.play(clip, .28)


func relax() -> void:
	warming = 0
	work = 0
	glance_yaw = 0
	glance_pitch = 0


func camp_pose(dt: float, time: float, fire: bool, looking: bool, eye: Vector3, speaking: bool) -> void:
	camp_active = true
	process_priority = 5
	var direction: Vector3 = to_local(eye) - Vector3.UP*1.57
	var yaw: float = clampf(atan2(direction.x,direction.z),-.68,.68)
	var pitch: float = clampf(atan2(-direction.y,Vector2(direction.x,direction.z).length()),-.35,.36)
	var weight: float = 1-exp(-5*dt)
	glance_yaw = lerpf(glance_yaw,yaw if looking else .25*sin(time*.47),weight)
	glance_pitch = lerpf(glance_pitch,pitch if looking else .25*maxf(work,warming),weight)
	warming = lerpf(warming,1 if fire and not looking else 0,weight)
	var phase: float = fmod(time,22)
	var task: float = smoothstep(5,7,phase)*(1-smoothstep(12,14,phase))
	work = lerpf(work,0 if fire or looking else task,weight)
	var clip: String = "talk_gesture" if speaking else ("idle_breathing" if fire or work>.1 else "idle_look")
	if anim.current_animation != clip:
		anim.play(clip,.55)


func _process(_dt: float) -> void:
	if not camp_active:
		return
	# Layer the look and arm poses after the breathing animation has advanced.
	_rotate("head",rad_to_deg(glance_pitch),rad_to_deg(glance_yaw))
	if maxf(warming,work) < .01:
		return
	var beat: float = sin(anim.current_animation_position*3.2)
	_rotate("spine_01",warming*8+work*(24 if mira else 11))
	for side: String in ["l","r"]:
		var sign_side: float = -1 if side == "l" else 1
		_rotate("upperarm_"+side,-54*warming-work*(25+beat*sign_side*8),0,sign_side*7)
		_rotate("lowerarm_"+side,-warming*(22+beat*4)-work*(29 if mira else 63),sign_side*10)
