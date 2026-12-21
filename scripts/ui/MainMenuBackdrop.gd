class_name MainMenuBackdrop
extends Node3D
## Dedicated, lightweight cinematic 3D Overgrowth vista composed specifically for the Main Menu.

var _camera: Camera3D
var _ring_node: Node3D
var _base_cam_pos := Vector3(-6.0, 14.0, 12.0)
var _look_target := Vector3(16.0, 20.0, -120.0)
var _time: float = 0.0


func _ready() -> void:
	_setup_environment()
	_build_layered_ridges()
	_place_halo_focal_point()
	_build_forest_silhouettes()
	_build_ambient_dust()

	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.far = 340.0
	_camera.position = _base_cam_pos
	add_child(_camera)
	_camera.look_at(_look_target, Vector3.UP)


func _setup_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky_retro.gdshader")
	sky_mat.set_shader_parameter("sky_top_color", Color(0.08, 0.11, 0.10))
	sky_mat.set_shader_parameter("sky_horizon_color", Color(0.32, 0.39, 0.36))
	sky_mat.set_shader_parameter("cloud_color", Color(0.38, 0.44, 0.41))
	sky_mat.set_shader_parameter("sun_glow_color", Color(0.58, 0.68, 0.62))
	sky_mat.set_shader_parameter("cloud_density", 0.38)
	sky_mat.set_shader_parameter("cloud_speed", 0.008)
	sky_mat.set_shader_parameter("star_intensity", 0.0)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.23, 0.21)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.24, 0.30, 0.27)
	env.fog_density = 0.0068
	env.fog_aerial_perspective = 0.55

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18.0, -52.0, 0.0)
	sun.light_color = Color(0.80, 0.87, 0.82)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)


func _ridge_height(x: float, z: float) -> float:
	var slope_far := maxf(0.0, (-z - 70.0) * 0.34)
	var peaks := sin(x * 0.042 + 0.3) * 14.0 * clampf((-z - 50.0) / 80.0, 0.0, 1.0)
	var mid_hump := cos(x * 0.065 - z * 0.03) * 5.2
	return -8.5 + slope_far + peaks + mid_hump


func _build_layered_ridges() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 72
	var nz := 64
	for iz in range(nz):
		var z0 := 25.0 - (iz / float(nz)) * 255.0
		var z1 := 25.0 - ((iz + 1) / float(nz)) * 255.0
		for ix in range(nx):
			var x0 := -120.0 + (ix / float(nx)) * 290.0
			var x1 := -120.0 + ((ix + 1) / float(nx)) * 290.0
			var p00 := Vector3(x0, _ridge_height(x0, z0), z0)
			var p10 := Vector3(x1, _ridge_height(x1, z0), z0)
			var p01 := Vector3(x0, _ridge_height(x0, z1), z1)
			var p11 := Vector3(x1, _ridge_height(x1, z1), z1)
			st.set_uv(Vector2(x0 * 0.04, z0 * 0.04)); st.add_vertex(p00)
			st.set_uv(Vector2(x0 * 0.04, z1 * 0.04)); st.add_vertex(p01)
			st.set_uv(Vector2(x1 * 0.04, z0 * 0.04)); st.add_vertex(p10)
			st.set_uv(Vector2(x1 * 0.04, z0 * 0.04)); st.add_vertex(p10)
			st.set_uv(Vector2(x0 * 0.04, z1 * 0.04)); st.add_vertex(p01)
			st.set_uv(Vector2(x1 * 0.04, z1 * 0.04)); st.add_vertex(p11)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.065, 0.088, 0.072)
	mat.roughness = 0.98
	mat.metallic = 0.0
	mi.material_override = mat
	add_child(mi)


func _place_halo_focal_point() -> void:
	# Distant elevated Halo centered in the rightmost third (~74-78% screen X) matching reference blueprint
	var halo_pos := Vector3(60.0, -3.5, -138.0)
	var spire_sc := load("res://assets/models/megastructure_spire.glb") as PackedScene
	if spire_sc:
		var spire := spire_sc.instantiate()
		spire.position = halo_pos
		spire.scale = Vector3.ONE * 1.15
		spire.rotation_degrees.y = -12.0
		add_child(spire)

	var ring_sc := load("res://assets/models/megastructure_inner_ring.glb") as PackedScene
	if ring_sc:
		_ring_node = ring_sc.instantiate()
		_ring_node.position = halo_pos + Vector3(0.0, 52.8, 0.0)
		_ring_node.scale = Vector3.ONE * 1.15
		_ring_node.rotation_degrees.y = -12.0
		add_child(_ring_node)

	# Subtle Genesis-teal rim accent near base of Halo spires
	var lgt := OmniLight3D.new()
	lgt.position = halo_pos + Vector3(0.0, 26.0, 14.0)
	lgt.light_color = Color(0.47, 0.79, 0.71)
	lgt.light_energy = 1.65
	lgt.omni_range = 48.0
	add_child(lgt)

	var cliff_sc := load("res://assets/models/cliff_ledge.glb") as PackedScene
	if cliff_sc:
		for spec in [[Vector3(32.0, -4.0, -108.0), 0.3, 2.8], [Vector3(64.0, 0.0, -116.0), -0.6, 3.2]]:
			var cl := cliff_sc.instantiate()
			cl.position = spec[0]
			cl.rotation.y = spec[1]
			cl.scale = Vector3.ONE * spec[2]
			add_child(cl)


func _build_forest_silhouettes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4017
	var spruce_sc := load("res://assets/models/tree_spruce_mature.glb") as PackedScene
	var pine_sc := load("res://assets/models/tree_pine_leaning.glb") as PackedScene
	var xforms_a: Array[Transform3D] = []
	var xforms_b: Array[Transform3D] = []

	for _i in range(175):
		var tx := rng.randf_range(-28.0, 72.0)
		var tz := rng.randf_range(-95.0, -8.0)
		# Keep Halo torso/ring silhouette clear while framing lower pines across bottom & foreground
		var dist_halo := Vector2(tx - 60.0, tz + 138.0).length()
		if dist_halo < 16.0 and tz < -95.0:
			continue
		var ty := _ridge_height(tx, tz) - 0.15
		var sc := rng.randf_range(0.95, 1.85)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(tx, ty, tz))
		if rng.randf() < 0.65:
			xforms_a.append(xf)
		else:
			xforms_b.append(xf)

	_bake_multimesh(spruce_sc, xforms_a)
	_bake_multimesh(pine_sc, xforms_b)


func _bake_multimesh(sc: PackedScene, xforms: Array[Transform3D]) -> void:
	if not sc or xforms.is_empty():
		return
	var temp := sc.instantiate()
	for child in temp.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] * mi.transform)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)
	temp.queue_free()


func _build_ambient_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.position = Vector3(12.0, 14.0, -28.0)
	dust.amount = 36
	dust.lifetime = 11.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 10.0, 22.0)
	pm.gravity = Vector3(0.04, 0.02, 0.0)
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.25
	dust.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.78, 0.70, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mat
	dust.draw_pass_1 = qm
	add_child(dust)


func _process(delta: float) -> void:
	_time += delta
	if _ring_node and not SettingsManager.reduced_motion:
		_ring_node.rotate_z(delta * 0.045)
	if _camera and not SettingsManager.reduced_motion:
		_camera.position = _base_cam_pos + Vector3(sin(_time * 0.14) * 0.35, cos(_time * 0.11) * 0.16, 0.0)
		_camera.look_at(_look_target, Vector3.UP)
