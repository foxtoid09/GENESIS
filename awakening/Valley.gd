extends Node3D

var rng := RandomNumberGenerator.new()
var cave := StandardMaterial3D.new()
var rock := StandardMaterial3D.new()
var moss := StandardMaterial3D.new()
var earth := ShaderMaterial.new()
var bank_detail := preload("res://awakening/Riverbank.gd").new()
var water := ShaderMaterial.new()
var cascade_mat: ShaderMaterial
var stones: Array[Mesh] = []
var sky_light := DirectionalLight3D.new()
var backlight := DirectionalLight3D.new()
var sky_mat := ProceduralSkyMaterial.new()
var env := Environment.new()
var shafts: Array[SpotLight3D] = []
var deer_actors: Array[Node3D] = []
var wings: Array[Node3D] = []
var wind := ShaderMaterial.new()
var choppable_spots: Array[Dictionary] = []

var _stone_batches: Dictionary = {}
var _plant_batches: Dictionary = {}
var _vine_stems: Array[Transform3D] = []
var _vine_leaves: Array[Transform3D] = []
var _grass_chunks: Array[MultiMeshInstance3D] = []
var _foliage_shader: Shader = preload("res://awakening/Canopy.gdshader")
var bend: Vector3
var _butterflies_active: bool = true
var _last_dusk_t: float = -1.0
var _last_morning_t: float = -1.0
var _underwater: bool = false
var _saved_fog_color: Color = Color("bad2df")
var _saved_fog_density: float = 0.0022
var _saved_fog_sky: float = 0.22


func item(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.position = pos
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj


func ground(x: float,z: float) -> float:
	var bank: float = absf(z+33+3*sin(x*.145))
	var rise: float = clampf((bank-6.0)/22.0,0,1)
	var h: float = -1.15+rise*(8.25+sin(x*.24)*sin(z*.27)+.6*cos(x*.31))
	if absf(x) < 58.0:
		h -= 0.72 * (1.0 - smoothstep(1.2, 3.6, bank))
	if z> -30:
		var slope: float = -1.32+maxf(0,bank-6.7)*.365
		h = lerpf(h,slope,(1-smoothstep(4,17,absf(x)))*smoothstep(-32,-19,z))
		h -= 1.12*smoothstep(0,6,-z)*(1-smoothstep(6,20,-z))
	h += smoothstep(19,66,absf(x))*(14+6*sin(z*.18))
	h += smoothstep(68,115,-z)*(26+8*sin(x*.22))
	var edge: float = minf(105-absf(x),minf(z+200,10-z))
	return lerpf(WorldAtlas.sample(Vector2(x,z)),h,smoothstep(0,6,edge))


func stone(p: Vector3,s: Vector3,green: bool=false,solid: bool=false) -> void:
	var mesh_idx: int = rng.randi() % stones.size()
	var mesh: Mesh = stones[mesh_idx]
	var bounds: AABB = mesh.get_aabb()
	var sc: Vector3 = s * 2.0 / bounds.size
	var rot_y: float = rng.randf_range(-.42,.42)
	var basis := Basis(Vector3.UP, rot_y).scaled(sc)
	var pos: Vector3 = p - basis * bounds.get_center()
	var xf := Transform3D(basis, pos)
	var mat_key: String = "moss" if green else ("cave" if p.z > -10 else "rock")
	var shadows: bool = s.length() >= 3.5 and p.z > -20.0
	var batch_key: String = "%d_%s_%d" % [mesh_idx, mat_key, 1 if shadows else 0]
	if not _stone_batches.has(batch_key):
		_stone_batches[batch_key] = {"mesh": mesh, "mat_key": mat_key, "shadows": shadows, "xforms": []}
	(_stone_batches[batch_key]["xforms"] as Array).append(xf)

	if solid:
		var body := StaticBody3D.new()
		body.transform = xf
		var col := CollisionShape3D.new()
		col.shape = mesh.create_trimesh_shape()
		body.add_child(col)
		add_child(body)


func plant(model: PackedScene, p: Vector3, size: float) -> void:
	var path: String = model.resource_path
	var is_tree: bool = path.contains("/tree_")
	var rot_y: float = rng.randf_range(0,TAU)
	if is_tree:
		var trunk := StaticBody3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = size*.29
		shape.height = 5
		var collider := CollisionShape3D.new()
		collider.shape = shape
		trunk.add_child(collider)
		trunk.position = p+Vector3.UP*2.3
		add_child(trunk)

	var shadows: bool = is_tree and p.z > -52.0 and absf(p.x) < 40.0
	var vis_end: float = 0.0
	if path.contains("fern_clump"):
		vis_end = 52.0
	elif path.contains("shrub_bush"):
		vis_end = 60.0
	elif p.z <= -68.0:
		vis_end = 190.0
	else:
		vis_end = 135.0
	var batch_key: String = "%s_%d_%d" % [path, 1 if shadows else 0, int(vis_end)]
	if not _plant_batches.has(batch_key):
		_plant_batches[batch_key] = {"scene": model, "shadows": shadows, "vis_end": vis_end, "xforms": [], "colors": []}
	var xf := Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * size), p)
	var col := Color(rng.randf_range(0.88, 1.06), rng.randf_range(0.90, 1.06), rng.randf_range(0.86, 1.02))
	# Preserve the random sequence and leave the resin and carpenter approaches clear.
	if not is_tree and (Vector2(p.x+8.95,p.z+42.5).length() < 3.25 or Vector2(p.x-12,p.z+51).length() < 2.3):
		return
	(_plant_batches[batch_key]["xforms"] as Array).append(xf)
	(_plant_batches[batch_key]["colors"] as Array).append(col)


func _flush_batches() -> void:
	for key: String in _stone_batches:
		var entry: Dictionary = _stone_batches[key]
		var xforms: Array = entry["xforms"]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = entry["mesh"] as Mesh
		mm.instance_count = xforms.size()
		for i: int in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mk: String = entry["mat_key"]
		if mk == "cave":
			mmi.material_override = cave
		elif mk == "rock":
			mmi.material_override = rock
		else:
			mmi.material_override = moss
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(entry["shadows"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_stone_batches.clear()

	for key: String in _plant_batches:
		var entry: Dictionary = _plant_batches[key]
		var xforms: Array = entry["xforms"]
		var colors: Array = entry["colors"]
		if xforms.is_empty():
			continue
		var scene_res: PackedScene = entry["scene"]
		var shadows: bool = bool(entry["shadows"])
		var vis_end: float = float(entry["vis_end"])
		var temp: Node3D = scene_res.instantiate()
		for m_node: Node in temp.find_children("*", "MeshInstance3D", true, false):
			var mi := m_node as MeshInstance3D
			if not mi or not mi.mesh:
				continue
			var rel_xf := _relative_transform(temp, mi)
			var mesh_copy: Mesh = mi.mesh.duplicate()
			var use_colors := false
			for s_idx: int in mesh_copy.get_surface_count():
				var smat := mesh_copy.surface_get_material(s_idx) as StandardMaterial3D
				if smat and smat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and smat.albedo_texture:
					var fmat := ShaderMaterial.new()
					fmat.shader = _foliage_shader
					fmat.set_shader_parameter("albedo_tex", smat.albedo_texture)
					fmat.set_shader_parameter("albedo_tint", smat.albedo_color)
					fmat.set_shader_parameter("alpha_scissor", smat.alpha_scissor_threshold)
					fmat.set_shader_parameter("wind_strength", 0.055 if scene_res.resource_path.contains("/tree_") else 0.08)
					fmat.set_shader_parameter("cloud_shadow_strength", 0.14)
					mesh_copy.surface_set_material(s_idx, fmat)
					use_colors = true
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = use_colors
			mm.mesh = mesh_copy
			mm.instance_count = xforms.size()
			for i: int in xforms.size():
				mm.set_instance_transform(i, (xforms[i] as Transform3D) * rel_xf)
				if use_colors:
					mm.set_instance_color(i, colors[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if vis_end > 0.0:
				mmi.visibility_range_end = vis_end
				mmi.visibility_range_end_margin = 8.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
		temp.free()
	_plant_batches.clear()


func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _ready() -> void:
	rng.seed = 556
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat.sky_top_color = Color("4987b5")
	sky_mat.sky_horizon_color = Color("ffefc6")
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aec1d5")
	env.ambient_light_energy = .36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = SettingsManager.bloom_enabled and not SettingsManager.reduced_flashing
	env.glow_hdr_threshold = .84
	env.glow_hdr_scale = 1.45
	env.fog_enabled = true
	env.fog_light_color = Color("bad2df")
	env.fog_density = .0022
	env.volumetric_fog_enabled = SettingsManager.fog_quality >= 1
	env.volumetric_fog_density = .0012
	env.volumetric_fog_length = 54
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
	sky_light.shadow_enabled = SettingsManager.shadow_quality >= 1
	sky_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if SettingsManager.shadow_quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sky_light.directional_shadow_max_distance = 52.0 if SettingsManager.shadow_quality <= 1 else 88.0
	sky_light.directional_shadow_fade_start = 0.8
	if SettingsManager.shadow_quality <= 1:
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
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
		shaft.shadow_enabled = false
		shafts.append(shaft)

	add_child(sky_light)
	rock.albedo_texture = preload("res://awakening/rock_face_diff_1k.jpg")
	rock.normal_enabled = true
	rock.normal_texture = preload("res://awakening/rock_face_nor_gl_1k.jpg")
	rock.albedo_color = Color("d0c7bb")
	moss.albedo_texture = preload("res://assets/textures/moss_ground.png")
	moss.albedo_color = Color("a7a17c")
	earth.shader = preload("res://awakening/ValleyGround.gdshader")
	earth.set_shader_parameter("moss",moss.albedo_texture)
	earth.set_shader_parameter("dirt",preload("res://assets/textures/forest_soil.png"))
	for mat: StandardMaterial3D in [rock,moss]:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.154
		mat.roughness = .94
	backlight.rotation_degrees = Vector3(-36,72,0)
	backlight.light_color = Color("ffdcaa")
	backlight.light_energy = .23
	backlight.light_volumetric_fog_energy = 0
	backlight.shadow_enabled = false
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
	item(self,st.commit(),Vector3.ZERO,earth,false).create_trimesh_collision()
	cave = rock.duplicate()
	cave.albedo_color = Color("637f8c")
	cave.uv1_scale = Vector3.ONE*.35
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

	# Designate reachable saplings / smaller young trees in the valley for chopping
	var candidate_spots: Array[Vector2] = [
		Vector2(-4.8, -14.2), Vector2(5.4, -15.6), Vector2(-9.2, -18.8), Vector2(8.4, -19.2),
		Vector2(-13.5, -21.5), Vector2(12.2, -21.0), Vector2(-6.5, -23.0), Vector2(4.2, -23.5),
		Vector2(-15.5, -42.5), Vector2(14.5, -44.0), Vector2(-7.8, -45.5), Vector2(6.8, -46.5),
		Vector2(-11.2, -48.0), Vector2(18.0, -48.5), Vector2(-2.6, -47.2), Vector2(1.4, -49.0),
	]
	for idx: int in candidate_spots.size():
		var cp: Vector2 = candidate_spots[idx]
		var cy: float = ground(cp.x, cp.y) - 0.12
		if cy < 0.25:
			continue
		choppable_spots.append({
			"pos": Vector3(cp.x, cy, cp.y),
			"scale": rng.randf_range(0.95, 1.28),
			"rot_y": rng.randf_range(0.0, TAU),
			"hits": 3 if idx % 3 != 0 else 4,
			"kind": "pine" if idx % 2 == 0 else "birch",
		})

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
	add_child(bank_detail)
	bank_detail.build(self)
	_flush_batches()


func _river() -> void:
	water.shader = preload("res://awakening/River.gdshader")
	water.set_shader_parameter("wave_a",preload("res://assets/textures/water_normal.png"))
	water.set_shader_parameter("wave_b",preload("res://assets/textures/detail_noise_n.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(127,26)
	item(self,plane,Vector3(0,0,-33),water,false)

	cascade_mat = water.duplicate() as ShaderMaterial
	cascade_mat.set_shader_parameter("cascade", true)
	cascade_mat.render_priority = 1

	var foam := ShaderMaterial.new()
	foam.shader = preload("res://awakening/Falls.gdshader")
	foam.set_shader_parameter("noise_map",preload("res://awakening/mineral.png"))
	for i: int in 4:
		var falls := QuadMesh.new()
		falls.size = Vector2(rng.randf_range(3.8,5.8),29)
		falls.subdivide_depth = 16
		item(self,falls,Vector3(1.6+i*1.85,16.7+sin(i)*.23,-61+rng.randf_range(-.30,.30)),foam,false).rotation.x = -.19
	for i: int in 7:
		var step_i: int = i * 3 + 1
		var pool := PlaneMesh.new()
		pool.size = Vector2(5.8+sin(step_i*.7), 5.2)
		var z: float = -59.0 + i * 3.1
		item(self,pool,Vector3(4.6+sin(step_i*.4),maxf(.06,ground(4,z)+.23),z),cascade_mat,false).rotation.x = .42
	for i: int in 25:
		var z: float = -60+i*.91
		for side: int in [-1,1]:
			stone(Vector3(4.6+sin(i*.4)+side*(2.8+.45*sin(i)),ground(4,z),z),Vector3(1.3,.84,1.25),i%3==0)
	for i: int in 8:
		var ri: int = i * 2
		var riffle := QuadMesh.new()
		riffle.size = Vector2(2.9+.42*sin(ri),6.2)
		var z: float = -58+ri*1.3
		var x: float = 4.6+sin(ri*.51)*1.18
		item(self,riffle,Vector3(x,maxf(.1,ground(x,z)+.43),z),foam,false).rotation.x = -1.09
	_mist(Vector3(4.4,7,-57.7),Vector3(3.8,.28,.86),36,1.2,3.4,5.6,.32)
	_mist(Vector3(4.7,7.2,-57.4),Vector3(3.2,.56,.61),20,3.2,5.3,2.7,.24)
	_mist(Vector3(4.5,18,-60.2),Vector3(4.35,9.8,1.03),30,1.8,3.6,-2.4,.22)
	_mist(Vector3(4.7,.55,-42),Vector3(2.15,.22,.68),16,1.75,1.85,1.36,.18)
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
	vapor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vapor.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	vapor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vapor.vertex_color_use_as_albedo = true
	vapor.albedo_color = Color(.72,.81,.84,opacity*.82)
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
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)


func _growth() -> void:
	wind.shader = Shader.new()
	wind.shader.code = """shader_type spatial;
	render_mode cull_disabled, specular_disabled;
	uniform sampler2D leaf: source_color;
	varying float tint;
	varying float fade;
	void vertex(){
		vec3 world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		tint=.91+.23*sin(world_pos.x*1.3);
		fade=1.-smoothstep(26.,38.,length(CAMERA_POSITION_WORLD-world_pos));
		VERTEX.x+=.072*(1.-UV.y)*sin(TIME*1.76+world_pos.x+world_pos.z);
	}
	void fragment(){
		vec4 c=texture(leaf,UV);
		ALBEDO=c.rgb*vec3(1.26,.89,.78)*tint;
		ALPHA=c.a*fade;
		ALPHA_SCISSOR_THRESHOLD=.43;
		if(!FRONT_FACING){NORMAL=-NORMAL;}
	}
	"""
	wind.set_shader_parameter("leaf",preload("res://assets/textures/grass_tuft.png"))

	# Split grass into 3x2 spatial MultiMesh chunks for clean frustum & distance culling
	var blade := QuadMesh.new()
	blade.size = Vector2(.91,.63)
	blade.material = wind
	var chunk_xforms: Array[Array] = []
	for _c: int in 6:
		chunk_xforms.append([])
	var density: float = clampf(SettingsManager.vegetation_density, 0.5, 1.0)
	var total_samples: int = int(6000.0 * density)
	for i: int in total_samples:
		var x: float = rng.randf_range(-19,19)
		var z: float = rng.randf_range(-36,-2.9)
		var h: float = ground(x,z)
		if h<.1 or (absf(x)<.55 and z> -17):
			continue
		var cx: int = clampi(int((x + 19.0) / 12.67), 0, 2)
		var cz: int = 0 if z < -19.5 else 1
		var ci: int = cz * 3 + cx
		for j: int in 2:
			var growth: float = lerpf(.36,1.0,smoothstep(.4,3.4,absf(x)))*(.83+.19*cos(x*4+z))
			chunk_xforms[ci].append(Transform3D(Basis(Vector3.UP,j*1.57+x).scaled(Vector3.ONE*growth),Vector3(x,h+.23*growth,z)))

	for ci: int in 6:
		var list: Array = chunk_xforms[ci]
		if list.is_empty():
			continue
		var grass := MultiMesh.new()
		grass.transform_format = MultiMesh.TRANSFORM_3D
		grass.mesh = blade
		grass.instance_count = list.size()
		for k: int in list.size():
			grass.set_instance_transform(k, list[k])
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = grass
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.visibility_range_end = 42.0
		patch.visibility_range_end_margin = 5.0
		patch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(patch)
		_grass_chunks.append(patch)

	# Batch all 52 cave vines (stems + leaves) into 2 MultiMeshes with GPU sway
	var ivy := ShaderMaterial.new()
	ivy.shader = wind.shader
	ivy.set_shader_parameter("leaf",preload("res://assets/textures/bough_broadleaf.png"))
	for i: int in 52:
		var x: float = rng.randf_range(-4,4)
		var length: float = rng.randf_range(.45,1.24)+absf(x)*.39
		var z: float = rng.randf_range(-4.6,-2.6)
		var top: float = ground(0,0)+4.05
		if absf(x)<1.65:
			length *= .26
			top += .38
		var stem_pos := Vector3(x, top - length * 0.5, z)
		_vine_stems.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, length, 1.0)), stem_pos))
		for j: int in int(length*5):
			var leaf_pos := Vector3(x, top - j * 0.2, z)
			_vine_leaves.append(Transform3D(Basis(Vector3.BACK, j * 2.1), leaf_pos))

	if not _vine_stems.is_empty():
		var stem_mesh := CylinderMesh.new()
		stem_mesh.height = 1.0
		stem_mesh.top_radius = .017
		stem_mesh.bottom_radius = .009
		stem_mesh.radial_segments = 6
		stem_mesh.material = moss
		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = stem_mesh
		smm.instance_count = _vine_stems.size()
		for i: int in _vine_stems.size():
			smm.set_instance_transform(i, _vine_stems[i])
		var smmi := MultiMeshInstance3D.new()
		smmi.multimesh = smm
		smmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smmi.visibility_range_end = 36.0
		add_child(smmi)
	_vine_stems.clear()

	if not _vine_leaves.is_empty():
		var leaf_mesh := QuadMesh.new()
		leaf_mesh.size = Vector2(.45,.52)
		leaf_mesh.material = ivy
		var lmm := MultiMesh.new()
		lmm.transform_format = MultiMesh.TRANSFORM_3D
		lmm.mesh = leaf_mesh
		lmm.instance_count = _vine_leaves.size()
		for i: int in _vine_leaves.size():
			lmm.set_instance_transform(i, _vine_leaves[i])
		var lmmi := MultiMeshInstance3D.new()
		lmmi.multimesh = lmm
		lmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lmmi.visibility_range_end = 36.0
		add_child(lmmi)
	_vine_leaves.clear()


func form(parent: Node3D,p: Vector3,s: Vector3,c: Color,angle: float=0) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 6
	var mesh: MeshInstance3D = item(parent,ball,p,mat,false)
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

	var shared_wing := SphereMesh.new()
	shared_wing.radial_segments = 8
	shared_wing.rings = 5
	var bird_mat := StandardMaterial3D.new()
	bird_mat.albedo_color = Color("372c24")
	var bfly_mat := StandardMaterial3D.new()
	bfly_mat.albedo_color = Color("ffc754")

	for i: int in 28:
		var root := Node3D.new()
		add_child(root)
		wings.append(root)
		var bird: bool = i<9
		var wmat: StandardMaterial3D = bird_mat if bird else bfly_mat
		for side: int in [-1,1]:
			var hinge := Node3D.new()
			root.add_child(hinge)
			var wm := item(hinge, shared_wing, Vector3(side*.22,0,0), wmat, false)
			wm.scale = Vector3(.52,.056,.184)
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
		item(self,mesh.commit(),Vector3.ZERO,mat,false)
	for i: int in 45:
		var x: float = rng.randf_range(-69,69)
		var z: float = rng.randf_range(-105,-88)
		plant(preload("res://assets/models/tree_spruce_mature.glb"),Vector3(x,ground(x,z)-.8,z),rng.randf_range(2.25,3.65))


func update_lod(player_pos: Vector3) -> void:
	var near_cave: bool = player_pos.z > -25.0
	for shaft: SpotLight3D in shafts:
		if shaft.visible != near_cave:
			shaft.visible = near_cave
	var near_bend: bool = player_pos.distance_squared_to(bend) < 100.0
	env.volumetric_fog_enabled = (SettingsManager.fog_quality >= 2) or (SettingsManager.fog_quality >= 1 and (near_cave or near_bend) and not _underwater)
	var show_bfly: bool = player_pos.z > -28.0 or near_bend
	if _butterflies_active != show_bfly:
		_butterflies_active = show_bfly
		for i: int in range(9, wings.size()):
			wings[i].visible = show_bfly


func set_underwater(submerged: bool) -> void:
	if _underwater == submerged:
		return
	_underwater = submerged
	if submerged:
		_saved_fog_color = env.fog_light_color
		_saved_fog_density = env.fog_density
		_saved_fog_sky = env.fog_sky_affect
		env.fog_light_color = Color("194f54")
		env.fog_density = 0.088
		env.fog_sky_affect = 0.78
	else:
		env.fog_light_color = _saved_fog_color
		env.fog_density = _saved_fog_density
		env.fog_sky_affect = _saved_fog_sky


func update_atmosphere(dusk_t: float, morning_t: float = 0.0) -> void:
	var t: float = clampf(dusk_t, 0.0, 1.0)
	var m: float = clampf(morning_t, 0.0, 1.0)
	if absf(t - _last_dusk_t) < 0.002 and absf(m - _last_morning_t) < 0.002:
		return
	bank_detail.dusk(t)
	_last_dusk_t = t
	_last_morning_t = m
	var day_pitch: float = lerpf(-28.0, -34.0, m)
	var day_yaw: float = lerpf(-143.0, -132.0, m)
	var day_sun := Color("ffda98").lerp(Color("ffe8c2"), m)
	var day_top := Color("4987b5").lerp(Color("5b9ed1"), m)
	var day_hor := Color("ffefc6").lerp(Color("fff4db"), m)
	var day_fog := Color("bad2df").lerp(Color("cde2ec"), m)
	sky_light.rotation_degrees = Vector3(lerpf(day_pitch, -10.5, t), lerpf(day_yaw, -152.0, t), 0.0)
	sky_light.light_color = day_sun.lerp(Color("ff9248"), t)
	sky_light.light_energy = lerpf(3.15, 2.05, t)
	backlight.light_energy = lerpf(0.23, 0.16, t)
	sky_mat.sky_top_color = day_top.lerp(Color("22385c"), t)
	sky_mat.sky_horizon_color = day_hor.lerp(Color("e68d58"), t)
	env.ambient_light_color = Color("aec1d5").lerp(Color("7b83a4"), t)
	env.ambient_light_energy = lerpf(0.36, 0.24, t)
	_saved_fog_color = day_fog.lerp(Color("c98b6c"), t)
	var night: float = smoothstep(.68,.8,t)
	water.set_shader_parameter("night",night)
	cascade_mat.set_shader_parameter("night",night)
	sky_light.light_color = sky_light.light_color.lerp(Color("a9c6f9"),night)
	sky_light.light_energy *= 1.0 - .72*night
	sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color("091632"),night)
	sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color("415478"),night)
	_saved_fog_color = _saved_fog_color.lerp(Color("334768"),night)
	if not _underwater:
		env.fog_light_color = _saved_fog_color
	env.fog_sun_scatter = lerpf(0.018, 0.22, t)


func animate(t: float, _player_pos: Vector3 = Vector3.ZERO) -> void:
	var limit: int = wings.size() if _butterflies_active else 9
	for i: int in limit:
		var node: Node3D = wings[i]
		if i<9:
			node.position = Vector3(fposmod((t-26)*4+i*2.41+47,120)-60,24+i%3+sin(i+t*.64),-35-i*1.65)
			node.scale = Vector3.ONE*1.81
		elif i >= 23:
			node.position = bend + Vector3(-1.1 + 1.25*sin(t*.62+i*2), 1.38+.57*sin(t*1.4+i), .65+1.05*cos(i*3+t*.74))
		else:
			node.position = Vector3(5*sin(t*.33+i*4),8.75+.66*sin(t*1.77+i),-5+2*sin(i+t*.71))
		for j: int in 2:
			node.get_child(j).rotation.z = (1-2*j)*(.22+(.39*maxf(0,sin(t*1.15+i)) if i<9 else .78)*sin(t*(6 if i<9 else 25)+i))
