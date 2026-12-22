extends Node3D

var rng := RandomNumberGenerator.new()
var cave := StandardMaterial3D.new()
var rock := StandardMaterial3D.new()
var moss := StandardMaterial3D.new()
var earth := StandardMaterial3D.new()
var water := ShaderMaterial.new()
var stones: Array[Mesh] = []
var sky_light := DirectionalLight3D.new()
var env := Environment.new()
var trees: Array[Node3D] = []
var vines: Array[Node3D] = []
var deer_actors: Array[Node3D] = []
var wings: Array[Node3D] = []
var wind := ShaderMaterial.new()


func item(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.position = pos
	parent.add_child(obj)
	return obj


func ground(x: float,z: float) -> float:
	var bank: float = absf(z+33+3*sin(x*.145))
	var rise: float = clampf((bank-6.0)/22.0,0,1)
	var h: float = -1.15+rise*(8.25+sin(x*.24)*sin(z*.27)+.6*cos(x*.31))
	if z> -30:
		var slope: float = -1.32+maxf(0,bank-6.7)*.365
		h = lerpf(h,slope,(1-smoothstep(4,17,absf(x)))*smoothstep(-32,-19,z))
		h -= 1.12*smoothstep(0,6,-z)*(1-smoothstep(6,20,-z))
	h += smoothstep(19,66,absf(x))*(14+6*sin(z*.18))
	h += smoothstep(68,115,-z)*(26+8*sin(x*.22))
	var edge: float = minf(105-absf(x),minf(z+200,10-z))
	return lerpf(WorldAtlas.sample(Vector2(x,z)),h,smoothstep(0,6,edge))


func stone(p: Vector3,s: Vector3,green: bool=false,solid: bool=false) -> void:
	var mesh: Mesh = stones[rng.randi()%stones.size()]
	var bounds: AABB = mesh.get_aabb()
	var obj: MeshInstance3D = item(self,mesh,p,null)
	obj.scale = s*2/bounds.size
	obj.rotation.y = rng.randf_range(-.42,.42)
	obj.position -= obj.basis*bounds.get_center()
	if not green:
		obj.material_override = cave if p.z > -10 else rock
	if solid:
		obj.create_trimesh_collision()


func plant(model: PackedScene, p: Vector3, size: float) -> void:
	if model.resource_path.contains("/tree_"):
		var trunk := StaticBody3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = size*.29
		shape.height = 5
		var collider := CollisionShape3D.new()
		collider.shape = shape
		trunk.add_child(collider)
		trunk.position = p+Vector3.UP*2.3
		add_child(trunk)
	var node: Node3D = model.instantiate()
	node.position = p
	node.scale = Vector3.ONE*size
	node.rotation.y = rng.randf_range(0,TAU)
	if model.resource_path.contains("/tree_") and p.z< -26:
		trees.append(node)
	add_child(node)


func _ready() -> void:
	rng.seed = 556
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("4987b5")
	sky.sky_horizon_color = Color("ffefc6")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aec1d5")
	env.ambient_light_energy = .36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_hdr_threshold = .84
	env.glow_hdr_scale = 1.45
	env.fog_enabled = true
	env.fog_light_color = Color("bad2df")
	env.fog_density = .0022
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = .0012
	env.volumetric_fog_length = 62
	env.volumetric_fog_albedo = Color("fff1d5")
	env.volumetric_fog_anisotropy = .64
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_sky_affect = .22
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.13
	env.adjustment_saturation = .94
	env.fog_sun_scatter = .018
	sky_light.rotation_degrees = Vector3(-28,-143,0)
	sky_light.light_color = Color("ffda98")
	sky_light.light_energy = 3.15
	sky_light.light_volumetric_fog_energy = .86
	sky_light.shadow_enabled = true
	for i: int in 3:
		var shaft := SpotLight3D.new()
		add_child(shaft)
		shaft.position = Vector3(-7+i*1.75,15.4,-9-i*1.74)
		shaft.look_at(Vector3(1+i*1.45,6,-3-i*1.2))
		shaft.light_color = Color("ffdf9b")
		shaft.spot_angle = 2.45+i*.56
		shaft.spot_range = 26
		shaft.spot_angle_attenuation = 1.7
		shaft.light_energy = 3
		shaft.light_volumetric_fog_energy = 1650

	sky_light.directional_shadow_max_distance = 80
	add_child(sky_light)
	rock.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	rock.normal_enabled = true
	rock.normal_texture = preload("res://awakening/rock_face_nor_gl_1k.jpg")
	rock.albedo_color = Color("d0c7bb")
	moss.albedo_texture = preload("res://assets/textures/moss_ground.png")
	earth.albedo_texture = preload("res://assets/textures/moss_ground.png")
	for mat: StandardMaterial3D in [rock,moss,earth]:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.154
		mat.roughness = .94
	var backlight := DirectionalLight3D.new()
	backlight.rotation_degrees = Vector3(-36,72,0)
	backlight.light_color = Color("ffdcaa")
	backlight.light_energy = .23
	backlight.light_volumetric_fog_energy = 0
	add_child(backlight)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in 211:
		for i: int in 211:
			var x: float = i-105
			var z: float = j-200
			st.add_vertex(Vector3(x,ground(x,z),z))
			if i<210 and j<210:
				var a: int = j*211+i
				for idx: int in [a,a+1,a+212,a,a+212,a+211]:
					st.add_index(idx)
	st.generate_normals()
	item(self,st.commit(),Vector3.ZERO,earth).create_trimesh_collision()
	cave = rock.duplicate()
	cave.albedo_color = Color("637f8c")
	cave.uv1_scale = Vector3.ONE*.35
	earth.albedo_color = Color("c3aa88")
	var set_node: Node3D = preload("res://awakening/Schist.glb").instantiate()
	for m: MeshInstance3D in set_node.find_children("*","MeshInstance3D",true,false):
		stones.append(m.mesh)
	set_node.free()
	var base: float = ground(0,0)
	for side: int in [-1,1]:
		for j: int in 5:
			stone(Vector3(side*(5.45+j*.39),base+1,4-j*2),Vector3(4.4,5.6,2.55),false,true)
		stone(Vector3(side*3.7,base+5.4,-1),Vector3(5.1,2.2,4.1),false,true)
		for i: int in 22:
			var p := Vector3(side*rng.randf_range(3.25,5.3),base+rng.randf_range(-.55,-.14),rng.randf_range(-7,-2))
			stone(p,Vector3.ONE*rng.randf_range(.45,1.17),true)
			plant(preload("res://assets/models/fern_clump.glb"),p+Vector3.UP*.28,.64)
	stone(Vector3(0,base+1,5),Vector3(6,5,2),false,true)
	for j: int in 47:
		var x: float = j*2.6-60
		var h: float = 27+6*cos(x*.21)+rng.randf_range(1,6)
		var p := Vector3(x,h*.5,-75-3*cos(x*.31))
		stone(p,Vector3(7,h*.66,8),false,true)
		stone(p+Vector3.UP*h*.56,Vector3(7,2.1,7.7),true)
	for i: int in 310:
		var x: float = rng.randf_range(-77,77)
		var z: float = rng.randf_range(-94,-6)
		var y: float = ground(x,z)
		if y<.5 or (absf(x)<14 and z> -79):
			continue
		plant(preload("res://assets/models/tree_spruce_mature.glb") if i%3 else preload("res://assets/models/tree_birch_split.glb"),Vector3(x,y-.35,z),rng.randf_range(1.02,2.45))
	for p: Vector2 in [Vector2(-8,-12),Vector2(11,-15),Vector2(-20,-31),Vector2(23,-43),Vector2(-31,-55)]:
		plant(preload("res://assets/models/tree_oak_ancient.glb"),Vector3(p.x,ground(p.x,p.y)-.25,p.y),3.12)
	for i: int in 152:
		var x: float = rng.randf_range(-29,29)
		var z: float = rng.randf_range(-64,-7)
		var y: float = ground(x,z)
		if y<.1 or absf(x)<5.6:
			continue
		plant(preload("res://assets/models/shrub_bush.glb") if i%4==0 else preload("res://assets/models/fern_clump.glb"),Vector3(x,y-.08,z),rng.randf_range(.5,1.45))
	for i: int in 100:
		var x: float = rng.randf_range(-28,28)
		var z: float = rng.randf_range(-59,-43)
		if absf(x-4.5)>4 and ground(x,z)>.2:
			plant(preload("res://assets/models/shrub_bush.glb"),Vector3(x,ground(x,z)-.08,z),rng.randf_range(.95,2.42))
	_river()
	_growth()
	for j: int in 9:
		stone(Vector3(j*1.98-3,28.8+sin(j)*.84,-66.6),Vector3(3.4,1.67,2.44),j%2==0)
	_life()
	_horizon()


func _river() -> void:
	water.shader = preload("res://awakening/River.gdshader")
	water.set_shader_parameter("wave_a",preload("res://assets/textures/water_normal.png"))
	water.set_shader_parameter("wave_b",preload("res://assets/textures/detail_noise_n.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(127,26)
	item(self,plane,Vector3(0,0,-33),water)
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://awakening/Falls.gdshader")
	foam.set_shader_parameter("noise_map",preload("res://awakening/mineral.png"))
	for i: int in 8:
		var falls := QuadMesh.new()
		falls.size = Vector2(rng.randf_range(2.65,4.9),29)
		falls.subdivide_depth = 45
		item(self,falls,Vector3(1.2+i*.94,16.7+sin(i)*.23,-61+rng.randf_range(-.36,.36)),foam).rotation.x = -.19
	for i: int in 25:
		var pool := PlaneMesh.new()
		pool.size = Vector2(5.6+sin(i*.7),3.4)
		var z: float = -60+i*.91
		item(self,pool,Vector3(4.6+sin(i*.4),maxf(.06,ground(4,z)+.23),z),water).rotation.x = .42
		for side: int in [-1,1]:
			stone(Vector3(4.6+sin(i*.4)+side*(2.8+.45*sin(i)),ground(4,z),z),Vector3(1.3,.84,1.25),i%3==0)
	for i: int in 18:
		var riffle := QuadMesh.new()
		riffle.size = Vector2(2.6+.42*sin(i),5.6)
		var z: float = -58+i*1.2
		var x: float = 4.6+sin(i*.51)*1.18
		item(self,riffle,Vector3(x,maxf(.1,ground(x,z)+.43),z),foam).rotation.x = -1.09
	_mist(Vector3(4.4,7,-57.7),Vector3(3.8,.28,.86),114,1.2,3.1,5.6,.29)
	_mist(Vector3(4.7,7.2,-57.4),Vector3(3.2,.56,.61),63,3.4,5.1,2.7,.215)
	_mist(Vector3(4.5,18,-60.2),Vector3(4.35,9.8,1.03),98,1.8,3.4,-2.4,.195)
	_mist(Vector3(4.7,.55,-42),Vector3(2.15,.22,.68),55,1.75,1.72,1.36,.158)
	for i: int in 74:
		var x: float = rng.randf_range(-26,26)
		var z: float = -33-3*sin(x*.145)+rng.randf_range(-10,10)
		stone(Vector3(x,ground(x,z),z),Vector3.ONE*rng.randf_range(.31,1.06),i%4==0)


func _mist(at: Vector3,extents: Vector3,count: int,life: float,width: float,speed: float,opacity: float) -> void:
	var spray := CPUParticles3D.new()
	spray.position = at
	spray.amount = count
	spray.lifetime = life
	spray.preprocess = life
	spray.direction = Vector3.UP*signf(speed)
	spray.spread = 54
	spray.initial_velocity_min = absf(speed)*.52
	spray.initial_velocity_max = absf(speed)
	spray.gravity = Vector3(.46,-absf(speed)*.62,.17)
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = extents
	spray.scale_amount_min = .62
	spray.scale_amount_max = 1.36
	spray.scale_amount_curve = Curve.new()
	spray.scale_amount_curve.add_point(Vector2(0,.22))
	spray.scale_amount_curve.add_point(Vector2(1,1))
	spray.color_ramp = Gradient.new()
	spray.color_ramp.offsets = PackedFloat32Array([0,.18,.55,1])
	spray.color_ramp.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color(1,1,1,.61),Color.TRANSPARENT])
	var mist := QuadMesh.new()
	var vapor := StandardMaterial3D.new()
	vapor.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.vertex_color_use_as_albedo = true
	vapor.albedo_color = Color(.91,1,1,opacity)
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5,.5)
	fade.fill_to = Vector2(.96,.5)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	vapor.albedo_texture = fade
	mist.material = vapor
	mist.size = Vector2.ONE*width
	spray.mesh = mist
	add_child(spray)


func _growth() -> void:
	wind.shader = Shader.new()
	wind.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform sampler2D leaf: source_color;
	void vertex(){VERTEX.x+=.072*(1.-UV.y)*sin(TIME*1.76+MODEL_MATRIX[3].x+MODEL_MATRIX[3].z);}
	void fragment(){vec4 c=texture(leaf,UV);ALBEDO=c.rgb*vec3(1.26,.89,.78)*(.91+.23*sin(MODEL_MATRIX[3].x*1.3)); ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=.43; if(!FRONT_FACING){NORMAL=-NORMAL;}}
	"""
	wind.set_shader_parameter("leaf",preload("res://assets/textures/grass_tuft.png"))
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	var blade := QuadMesh.new()
	blade.size = Vector2(.91,.63)
	blade.material = wind
	grass.mesh = blade
	grass.instance_count = 12000
	var count: int = 0
	for i: int in 6000:
		var x: float = rng.randf_range(-19,19)
		var z: float = rng.randf_range(-36,-2.9)
		var h: float = ground(x,z)
		if h<.1 or (absf(x)<.55 and z> -17):
			continue
		for j: int in 2:
			var growth: float = lerpf(.36,1.0,smoothstep(.4,3.4,absf(x)))*(.83+.19*cos(x*4+z))
			grass.set_instance_transform(count,Transform3D(Basis(Vector3.UP,j*1.57+x).scaled(Vector3.ONE*growth),Vector3(x,h+.23*growth,z)))
			count+=1
	grass.visible_instance_count = count
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = grass
	add_child(patch)
	var ivy: ShaderMaterial = wind.duplicate()
	ivy.set_shader_parameter("leaf",preload("res://assets/textures/bough_broadleaf.png"))
	for i: int in 52:
		var x: float = rng.randf_range(-4,4)
		var length: float = rng.randf_range(.45,1.24)+absf(x)*.39
		var z: float = rng.randf_range(-4.6,-2.6)
		var top: float = ground(0,0)+4.05
		if absf(x)<1.65:
			length *= .26
			top += .38
		var stem := Node3D.new()
		add_child(stem)
		stem.position = Vector3(x,top,z)
		vines.append(stem)
		var vine := CylinderMesh.new()
		vine.height = length
		vine.top_radius = .017
		vine.bottom_radius = .009
		item(stem,vine,Vector3(0,-length*.5,0),moss)
		for j: int in int(length*5):
			var leaf := QuadMesh.new()
			leaf.size = Vector2(.45,.52)
			item(stem,leaf,Vector3(0,-j*.2,0),ivy).rotation.z = j*2.1


func form(parent: Node3D,p: Vector3,s: Vector3,c: Color,angle: float=0) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 7
	var mesh: MeshInstance3D = item(parent,ball,p,mat)
	mesh.scale = Vector3(s.x*2,s.y*2,s.z*2)
	mesh.rotation.z = angle
	return mesh


func _life() -> void:
	for x: float in [-5.8,-2.55,7.4]:
		var z: float = -33-3*sin(x*.145)+10.8
		var deer: Node3D = preload("res://awakening/Stag.glb").instantiate()
		add_child(deer)
		deer_actors.append(deer)
		deer.position = Vector3(x,ground(x,z)-.035,z)
		deer.rotation.y = 2.16 if x<0 else -2.22
		deer.scale = Vector3.ONE*.59
		var player: AnimationPlayer = deer.find_children("*","AnimationPlayer",true,false)[0]
		var clip: String = "Eating" if x!=-2.55 else "Idle"
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		player.play(clip)
		player.seek(absf(x)*.28,true)
		player.speed_scale = .41+.027*absf(x)
	for i: int in 28:
		var root := Node3D.new()
		add_child(root)
		wings.append(root)
		var bird: bool = i<9
		for side: int in [-1,1]:
			var hinge := Node3D.new()
			root.add_child(hinge)
			form(hinge,Vector3(side*.22,0,0),Vector3(.26,.028,.092),Color("372c24") if bird else Color("ffc754"))
		if not bird:
			root.scale = Vector3(.119,.125,.28)


func _horizon() -> void:
	var relief := FastNoiseLite.new()
	relief.seed = 429
	relief.frequency = .036
	relief.fractal_octaves = 5
	for layer: int in 3:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var distance: float = 119+layer*69
		for j: int in 12:
			for i: int in 201:
				var x: float = (i-100)*distance*.015
				var f: float = j/11.0
				var ridge: float = .496+layer*.083+.066*sin(x*.041+layer*4)+.111*relief.get_noise_2d(x*.59,layer*43)
				var y: float = distance*(ridge*f+.081*relief.get_noise_2d(x,j*4))
				mesh.add_vertex(Vector3(x,y,-distance*(.78+.36*f+.08*relief.get_noise_2d(x,j))))
				if i<200 and j<11:
					var k: int = j*201+i
					for idx: int in [k,k+201,k+1,k+1,k+201,k+202]:
						mesh.add_index(idx)
		mesh.generate_normals()
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = """shader_type spatial;
		render_mode unshaded,cull_disabled,fog_disabled;
		uniform float tier;
		varying float altitude;
		void vertex(){altitude=VERTEX.y/(-VERTEX.z);}
		void fragment(){
			float veil=1.-smoothstep(.25,.7,altitude);
			float sun=clamp(dot(NORMAL,normalize(vec3(-.7,.31,.5))),0.,1.);
			vec3 ridge=mix(vec3(.16,.231,.29),vec3(.47,.56,.61),tier);
			ALBEDO=mix(ridge+sun*.068,vec3(.586,.665,.713),veil*.43);
		}"""
		mat.set_shader_parameter("tier",layer*.42)
		var mountain: MeshInstance3D = item(self,mesh.commit(),Vector3.ZERO,mat)
		mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in 45:
		var x: float = rng.randf_range(-69,69)
		var z: float = rng.randf_range(-105,-88)
		plant(preload("res://assets/models/tree_spruce_mature.glb"),Vector3(x,ground(x,z)-.8,z),rng.randf_range(2.25,3.65))


func animate(t: float) -> void:
	for stem: Node3D in vines:
		stem.rotation.z = .043*sin(t*1.25+stem.position.x*.61)+.012*cos(t*2.8+stem.position.z)
	for tree: Node3D in trees:
		tree.rotation.z = .012*sin(t*.83+tree.position.x*.21+tree.position.z*.061)

	for i: int in wings.size():
		var node: Node3D = wings[i]
		if i<9:
			node.position = Vector3(fposmod((t-26)*4+i*2.41+47,120)-60,24+i%3+sin(i+t*.64),-35-i*1.65)
			node.scale = Vector3.ONE*1.81
		else:
			node.position = Vector3(5*sin(t*.33+i*4),8.75+.66*sin(t*1.77+i),-5+2*sin(i+t*.71))
		for j: int in 2:
			node.get_child(j).rotation.z = (1-2*j)*(.22+(.39*maxf(0,sin(t*1.15+i)) if i<9 else .78)*sin(t*(6 if i<9 else 25)+i))
