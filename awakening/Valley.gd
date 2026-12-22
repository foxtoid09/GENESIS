extends Node3D

var rng := RandomNumberGenerator.new()
var rock := StandardMaterial3D.new()
var moss := StandardMaterial3D.new()
var earth := StandardMaterial3D.new()
var water := ShaderMaterial.new()
var stone_shapes: Array[ArrayMesh] = []
var sky_light := DirectionalLight3D.new()
var env := Environment.new()
var animals: Array[Node3D] = []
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
	var bank: float = absf(z+22+3*sin(x*.145))
	var rise: float = clampf((bank-6.0)/16.0,0,1)
	var h: float = -1.15+rise*(6.25+sin(x*.24)*sin(z*.27)+.6*cos(x*.31))
	h += smoothstep(19,66,absf(x))*(14+6*sin(z*.18))
	h += smoothstep(43,93,-z)*(26+8*sin(x*.22))
	var edge: float = minf(105-absf(x),minf(z+200,10-z))
	return lerpf(WorldAtlas.sample(Vector2(x,z)),h,smoothstep(0,6,edge))


func stone(p: Vector3,s: Vector3,green: bool=false,solid: bool=false) -> void:
	var obj: MeshInstance3D = item(self,stone_shapes[rng.randi()%6],p,moss if green else rock)
	obj.scale = s
	obj.rotation.y = rng.randf_range(-.28,.28)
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
	env.ambient_light_color = Color("b1cdda")
	env.ambient_light_energy = .34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("c4dfde")
	env.fog_density = .00165
	env.fog_sky_affect = .22
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.13
	env.adjustment_saturation = 1.18
	env.fog_sun_scatter = .018
	sky_light.rotation_degrees = Vector3(-52,-114,0)
	sky_light.light_color = Color("fff0c6")
	sky_light.light_energy = 1.21
	sky_light.shadow_enabled = true
	sky_light.directional_shadow_max_distance = 80
	add_child(sky_light)
	rock.albedo_texture = preload("res://assets/textures/cliff_rock.png")
	rock.albedo_color = Color("87827c")
	moss.albedo_texture = preload("res://assets/textures/moss_ground.png")
	earth.albedo_texture = preload("res://assets/textures/moss_ground.png")
	for mat: StandardMaterial3D in [rock,moss,earth]:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.56
		mat.roughness = .94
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
	for k: int in 6:
		var ball := SphereMesh.new()
		ball.radius = 1
		ball.height = 2
		ball.radial_segments = 15
		ball.rings = 9
		var arrays: Array = ball.get_mesh_arrays()
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in pts.size():
			var v: Vector3 = pts[i]
			pts[i] = v.sign()*Vector3(pow(absf(v.x),.72),pow(absf(v.y),.72),pow(absf(v.z),.72))*(1+.10*sin(v.x*7+k)*cos(v.z*6+v.y*7))
		arrays[Mesh.ARRAY_VERTEX] = pts
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		stone_shapes.append(mesh)
	var base: float = ground(0,0)
	for side: int in [-1,1]:
		for j: int in 5:
			stone(Vector3(side*(6.4+j*.38),base+1,4-j*2),Vector3(4.4,5.6,2.55),false,true)
		stone(Vector3(side*3.7,base+5.4,-1),Vector3(5.1,2.2,4.1),false,true)
		for i: int in 22:
			var p := Vector3(side*rng.randf_range(2.68,4.3),base+rng.randf_range(-.42,.23),rng.randf_range(-5,2))
			stone(p,Vector3.ONE*rng.randf_range(.34,1.04),true)
			plant(preload("res://assets/models/fern_clump.glb"),p+Vector3.UP*.38,.8)
	stone(Vector3(0,base+1,5),Vector3(6,5,2),false,true)
	for j: int in 47:
		var x: float = j*2.6-60
		var h: float = 16+4*cos(x*.21)+rng.randf_range(1,6)
		var p := Vector3(x,h*.5,-48-3*cos(x*.31))
		stone(p,Vector3(5,h*.58,6),false,true)
		stone(p+Vector3.UP*h*.56,Vector3(5,1.3,5.7),true)
	for i: int in 310:
		var x: float = rng.randf_range(-77,77)
		var z: float = rng.randf_range(-94,-6)
		var y: float = ground(x,z)
		if y<.5 or (absf(x)<10 and z> -57):
			continue
		plant(preload("res://assets/models/tree_spruce_mature.glb") if i%3 else preload("res://assets/models/tree_birch_split.glb"),Vector3(x,y-.35,z),rng.randf_range(.74,1.82))
	for p: Vector2 in [Vector2(-7,-10),Vector2(10,-14),Vector2(-14,-25),Vector2(16,-31)]:
		plant(preload("res://assets/models/tree_oak_ancient.glb"),Vector3(p.x,ground(p.x,p.y)-.25,p.y),1.4)
	for i: int in 152:
		var x: float = rng.randf_range(-23,23)
		var z: float = rng.randf_range(-37,-4)
		var y: float = ground(x,z)
		if y<.1 or absf(x)<1.8:
			continue
		plant(preload("res://assets/models/shrub_bush.glb") if i%4==0 else preload("res://assets/models/fern_clump.glb"),Vector3(x,y-.08,z),rng.randf_range(.5,1.45))
	_river()
	_growth()
	for j: int in 9:
		stone(Vector3(j*1.47-2,17.8+sin(j)*.64,-40.6),Vector3(2.1,1.15,2.02),j%2==0)
	_life()


func _river() -> void:
	water.shader = Shader.new()
	water.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform sampler2D waves: repeat_enable;
	void fragment(){
	vec3 n=texture(waves,UV*22.+vec2(TIME*.045,TIME*.016)).rgb;
	vec2 p=UV*vec2(140.,380.);
	float d=sin(p.y+sin(p.x*.62+TIME)*1.5+TIME*1.65)+sin(p.y*1.24+sin(p.x*1.8-TIME));
	float streak=smoothstep(1.61,2.,d)*(.16+.13*sin(p.x+TIME));
	ALBEDO=mix(vec3(.006,.047,.048),vec3(.03,.173,.15),n.r+d*.14)+vec3(streak);

	NORMAL_MAP=n; NORMAL_MAP_DEPTH=.45; ROUGHNESS=.44; SPECULAR=.16;
	}"""
	water.set_shader_parameter("waves",preload("res://assets/textures/water_normal.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(127,26)
	item(self,plane,Vector3(0,0,-22),water)
	var foam := ShaderMaterial.new()
	foam.shader = Shader.new()
	foam.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform sampler2D waves: repeat_enable;
	void vertex(){VERTEX.z+=.18*sin(VERTEX.y*2.+TIME*6.);}
	void fragment(){
	float f=texture(waves,vec2(UV.x*2.,UV.y*.43-TIME*.54)).r;
	f+=.19*sin(32.*UV.x+sin(13.*UV.y-TIME*8.))+.14*sin(52.*UV.x+sin(UV.y*21.-TIME*13.));

	ALBEDO=mix(vec3(.045,.16,.19),vec3(1.1,1.2,1.2),f*f);
	EMISSION=ALBEDO*.12; ALPHA=smoothstep(.03,.52,f)*smoothstep(0.,.085,min(UV.y,1.-UV.y))*smoothstep(0.,.2,min(UV.x,1.-UV.x));
	}"""
	foam.set_shader_parameter("waves",preload("res://assets/textures/water_normal.png"))
	for i: int in 8:
		var falls := QuadMesh.new()
		falls.size = Vector2(rng.randf_range(.7,2.1),19)
		falls.subdivide_depth = 25
		item(self,falls,Vector3(1.5+i*.69,10.5+sin(i)*.25,-38+rng.randf_range(-.45,.45)),foam).rotation.x = -.19
	for i: int in 16:
		if i>=9:
			break
		var pool := PlaneMesh.new()
		pool.size = Vector2(5.1,1.9)
		var z: float = -36+i*.91
		item(self,pool,Vector3(4,maxf(.06,ground(4,z)+.23),z),foam).rotation.x = .42
		for side: int in [-1,1]:
			stone(Vector3(4+side*2.7,ground(4,z),z),Vector3(1.3,.84,1.25),i%3==0)
	var spray := CPUParticles3D.new()
	spray.position = Vector3(4,4.5,-35)
	spray.amount = 175
	spray.lifetime = 1.65
	spray.direction = Vector3.UP
	spray.spread = 74
	spray.initial_velocity_min = 1.5
	spray.initial_velocity_max = 4.8
	spray.gravity = Vector3.DOWN*5
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(2.6,.3,.8)
	var mist := QuadMesh.new()
	var vapor := StandardMaterial3D.new()
	vapor.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.albedo_color = Color(.91,1,1,.18)
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5,.5)
	fade.fill_to = Vector2(.96,.5)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	vapor.albedo_texture = fade
	mist.material = vapor
	mist.size = Vector2.ONE*2.45
	spray.mesh = mist
	add_child(spray)
	for i: int in 74:
		var x: float = rng.randf_range(-26,26)
		var z: float = -22-3*sin(x*.145)+rng.randf_range(-6,6)
		stone(Vector3(x,ground(x,z),z),Vector3.ONE*rng.randf_range(.31,1.06),i%4==0)


func _growth() -> void:
	wind.shader = Shader.new()
	wind.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform sampler2D leaf: source_color;
	void vertex(){VERTEX.x+=.072*(1.-UV.y)*sin(TIME*1.76+MODEL_MATRIX[3].x+MODEL_MATRIX[3].z);}
	void fragment(){vec4 c=texture(leaf,UV);ALBEDO=c.rgb; ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=.43; if(!FRONT_FACING){NORMAL=-NORMAL;}}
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
		if h<.1 or (absf(x)<(1.5+absf(z)*.14) and z> -17):
			continue
		for j: int in 2:
			grass.set_instance_transform(count,Transform3D(Basis(Vector3.UP,j*1.57+x),Vector3(x,h+.23,z)))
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
		var top: float = ground(0,0)+4.15
		var vine := CylinderMesh.new()
		vine.height = length
		vine.top_radius = .017
		vine.bottom_radius = .009
		item(self,vine,Vector3(x,top-length*.5,z),moss)
		for j: int in int(length*5):
			var leaf := QuadMesh.new()
			leaf.size = Vector2(.45,.52)
			item(self,leaf,Vector3(x,top-j*.2,z),ivy).rotation.z = j*2.1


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
	for x: float in [-2.2,-4.25,5.3]:
		var z: float = -22-3*sin(x*.145)+10.25
		var deer := Node3D.new()
		add_child(deer)
		deer.position = Vector3(x,ground(x,z)-.06,z)
		deer.rotation.y = .6 if x<0 else 2.6
		var fur := Color("b46a39")
		deer.scale = Vector3.ONE*1.22
		form(deer,Vector3(0,.88,0),Vector3(.73,.35,.245),fur)
		form(deer,Vector3(-.68,1,0),Vector3(.12,.18,.11),Color.BISQUE,.42)
		for side: int in [-1,1]:
			for end: int in [-1,1]:
				var leg: float = end*.46+side*.075
				form(deer,Vector3(leg,.67,side*.14),Vector3(.13,.36,.102),fur,-end*.16)
				form(deer,Vector3(leg,.28,side*.14),Vector3(.044,.34,.045),Color("68402a"),end*.08)
		var neck := Node3D.new()
		deer.add_child(neck)
		neck.position = Vector3(.46,.93,0)
		animals.append(neck)
		form(neck,Vector3(.3,0,0),Vector3(.47,.15,.15),fur)
		form(neck,Vector3(.81,-.08,0),Vector3(.245,.136,.124),fur,-.53)
		form(neck,Vector3(1,-.2,0),Vector3(.063,.06,.075),Color("33261c"))
		for side: int in [-1,1]:
			form(neck,Vector3(.71,.084,side*.096),Vector3(.057,.16,.056),fur,.67)
			form(neck,Vector3(.855,-.035,side*.116),Vector3.ONE*.023,Color.BLACK)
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


func animate(t: float) -> void:
	for i: int in animals.size():
		animals[i].rotation.z = -.88+.075*sin(t*2+i)+1.62*pow(maxf(0,sin(t*.53+i*3)),5)
	for i: int in wings.size():
		var node: Node3D = wings[i]
		if i<9:
			node.position = Vector3(fposmod((t-24)*4+i*1.9+55,120)-60,14+i%3+sin(i+t*.64),-35-i*1.65)
		else:
			node.position = Vector3(5*sin(t*.33+i*4),6.25+.66*sin(t*1.77+i),-5+2*sin(i+t*.71))
		for j: int in 2:
			node.get_child(j).rotation.z = (1-2*j)*(.22+.78*sin(t*(6 if i<9 else 25)+i))
