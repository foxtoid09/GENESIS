extends Node3D
var mask: Node3D = null
var chunks: Array[MeshInstance3D] = []
var rest: Array[Vector3] = []
var chips: Array[MeshInstance3D] = []
var light: OmniLight3D = null
var basalt := StandardMaterial3D.new()
var dust: CPUParticles3D = null
var burst: bool = false
var _built: bool = false


static func grit(parent: Node3D,count: int) -> Array[MeshInstance3D]:
	var pack: Node3D = preload("res://awakening/Schist.glb").instantiate()
	var source: Mesh = pack.find_children("*","MeshInstance3D",true,false)[0].mesh
	pack.free()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b3a48b")
	mat.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	mat.emission_enabled = false
	mat.roughness = 1
	var bits: Array[MeshInstance3D] = []
	for i: int in count:
		var obj := MeshInstance3D.new()
		obj.mesh = source if i%4==0 else preload("res://awakening/basalt_chip.tres")
		obj.material_override = mat
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.scale = Vector3.ONE*(.0042 if i%4==0 else .00071)/obj.mesh.get_aabb().size.length()
		parent.add_child(obj)
		bits.append(obj)
	return bits


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	mask = preload("res://awakening/Carapace.glb").instantiate()
	add_child(mask)
	basalt.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	basalt.normal_enabled = true
	basalt.normal_texture = preload("res://awakening/rock_face_nor_gl_1k.jpg")
	basalt.roughness = 1
	basalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	chunks.clear()
	rest.clear()
	for obj: MeshInstance3D in mask.find_children("*","MeshInstance3D",true,false):
		chunks.append(obj)
		rest.append(obj.position)
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.material_override = basalt
	light = OmniLight3D.new()
	light.position = Vector3(-.033,.052,-.048)
	light.light_color = Color("ede2d0")
	light.omni_range = .22
	add_child(light)
	chips = grit(self,125)
	dust = CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 68
	dust.lifetime = .82
	dust.explosiveness = .86
	dust.direction = Vector3.UP
	dust.spread = 155
	dust.gravity = Vector3(0,-.36,0)
	dust.initial_velocity_min = .035
	dust.initial_velocity_max = .16
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(.08,.045,.012)
	dust.position.z = -.113
	dust.local_coords = true
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE*.051
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(.99,.5)
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color(.61,.58,.55,.31),Color(.55,.53,.51,0)])
	mat.albedo_texture = texture
	puff.material = mat
	dust.mesh = puff
	dust.color_ramp = Gradient.new()
	dust.color_ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	add_child(dust)


func release_resources() -> void:
	visible = false
	if not _built:
		return
	_built = false
	burst = false
	if is_instance_valid(mask):
		mask.queue_free()
	mask = null
	if is_instance_valid(light):
		light.queue_free()
	light = null
	if is_instance_valid(dust):
		dust.emitting = false
		dust.queue_free()
	dust = null
	for chip: MeshInstance3D in chips:
		if is_instance_valid(chip):
			chip.queue_free()
	chips.clear()
	chunks.clear()
	rest.clear()


func show_time(t: float) -> void:
	visible = t<19.22
	if not visible:
		if _built and dust:
			dust.emitting = false
		return
	_ensure_built()
	if t<8:
		burst = false
		dust.emitting = false
	if t>=17.66 and not burst:
		dust.restart()
		dust.emitting = true
		burst = true
	var split: float = smoothstep(17.68,18.04,t)
	light.light_energy = (.009+.033*smoothstep(8,16,t))*(1-split)
	basalt.albedo_color = Color("bfb9ab")*smoothstep(8,11,t)
	for part: MeshInstance3D in chunks:
		var i: int = int(str(part.name).right(2))
		var age: float = maxf(0,t-(15.84 if i==5 else 17.56+.031*((i*7)%10)))
		var origin: Vector3 = rest[chunks.find(part)]
		var side: float = -1 if i<5 else 1
		var gap: float = .00102*smoothstep(8.04,13.85,t)
		var peel: float = smoothstep(13.36+i*.14,17.69,t)
		var drift := Vector3(side*gap,0,0)+origin.normalized()*(.005*peel)
		var rock: float = .052*smoothstep(14.44,15.92,t) if i==5 else .011*peel
		part.position = origin+drift+Vector3(.21*side*age,-4.9*age*age,.09*age)
		part.rotation = Vector3(rock+age*(3.1+cos(i)*1.6),rock*side+age*sin(i)*4,age*(i%5-2))
	for i: int in chips.size():
		var age: float = t-(12.6+fmod(i*1.341,5.14) if i<62 else 17.58+fmod(i*.213,.41))
		chips[i].visible = age>0 and age<.59
		if chips[i].visible:
			var x: float = -.026+.016*sin(i) if i<62 else .093*sin(i)
			chips[i].position = Vector3(x+.065*age*cos(i),.052*cos(i*3.)-(4.9 if i%4==0 else .94)*age*age,-.084+.023*sin(i*4.))
			chips[i].rotation = Vector3(i,age*9,i+13*age)
