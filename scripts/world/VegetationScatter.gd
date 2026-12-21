class_name VegetationScatter
extends Node3D
## Batches trees, ferns, shrubs, grass, wildflowers, and distant impostors into GPU MultiMeshes.

var _foliage_shader: Shader = preload("res://shaders/foliage_cutout.gdshader")
var _tex_grass: Texture2D = preload("res://assets/textures/grass_tuft.png")
var _tex_wildflower: Texture2D = preload("res://assets/textures/grass_wildflower.png")
var _tex_impostor: Texture2D = preload("res://assets/textures/tree_impostor.png")

var _tree_species: Array[PackedScene] = [
	preload("res://assets/models/tree_spruce_mature.glb"),
	preload("res://assets/models/tree_pine_leaning.glb"),
	preload("res://assets/models/tree_pine_young.glb"),
	preload("res://assets/models/tree_oak_ancient.glb"),
	preload("res://assets/models/tree_birch_split.glb"),
	preload("res://assets/models/tree_dead_snag.glb"),
]
var _scene_fern: PackedScene = preload("res://assets/models/fern_clump.glb")
var _scene_shrub: PackedScene = preload("res://assets/models/shrub_bush.glb")

var _density_multimeshes: Array[MultiMesh] = []


func populate(
	height_fn: Callable,
	trail_x_fn: Callable,
	stream_z_fn: Callable,
	water_y: float,
	colliders_parent: Node3D
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612

	# Collect transforms per tree species (0..5) + ferns + shrubs
	var species_xforms: Array[Array] = []
	var species_colors: Array[Array] = []
	for _s in range(_tree_species.size()):
		species_xforms.append([])
		species_colors.append([])

	var fern_xforms: Array[Transform3D] = []
	var fern_colors: Array[Color] = []
	var shrub_xforms: Array[Transform3D] = []
	var shrub_colors: Array[Color] = []

	var grove_centers: Array[Vector2] = [
		Vector2(-10.5, -22.0), Vector2(10.5, -21.0), Vector2(-12.0, -32.0), Vector2(12.5, -33.0),
		Vector2(-11.0, -44.0), Vector2(13.5, -42.0), Vector2(-15.5, -56.0), Vector2(15.0, -56.0),
		Vector2(-6.5, -55.0), Vector2(5.5, -54.0), Vector2(0.0, -68.0), Vector2(-18.0, -70.0),
		Vector2(20.0, -70.0), Vector2(-9.0, -82.0), Vector2(10.0, -84.0), Vector2(24.0, -82.0),
		Vector2(-24.0, -80.0), Vector2(-4.0, -90.0), Vector2(14.0, -92.0),
	]

	for gc: Vector2 in grove_centers:
		var count := rng.randi_range(4, 6)
		for _t in range(count):
			var tx: float = gc.x + rng.randf_range(-5.8, 5.8)
			var tz: float = gc.y + rng.randf_range(-5.8, 5.8)
			if absf(tx - float(trail_x_fn.call(tz))) < 4.5 and tz > -46.0:
				continue
			if Vector2(tx, tz + 42.0).length() < 6.0:
				continue
			if absf(tz - float(stream_z_fn.call(tx))) < 4.8 and tz > -36.0:
				continue
			if Vector2(tx - 9.5, tz + 47.5).length() < 4.5:
				continue
			if Vector2(tx - 18.5, tz + 51.0).length() < 9.0:
				continue
			if Vector2(tx + 10.5, tz + 72.0).length() < 6.8:
				continue

			var ty: float = float(height_fn.call(tx, tz)) - 0.06
			if ty < water_y + 0.35:
				continue
			var idx := 0
			if ty < -0.5 and rng.randf() < 0.52:
				idx = 3 if rng.randf() < 0.55 else 4 # oak / birch
			elif rng.randf() < 0.08:
				idx = 5 # dead snag
			else:
				idx = rng.randi_range(0, 2) # spruce / leaning / young pine

			var sc := rng.randf_range(0.84, 1.32)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(tx, ty, tz))
			var col := Color(rng.randf_range(0.86, 1.08), rng.randf_range(0.88, 1.08), rng.randf_range(0.84, 1.02))
			species_xforms[idx].append(xf)
			species_colors[idx].append(col)

			# Trunk collision only for reachable valley trees
			if tz > -64.0 and absf(tx) < 26.0:
				var body := StaticBody3D.new()
				body.position = Vector3(tx, ty + 2.2, tz)
				var col_s := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.28 * sc
				cyl.height = 4.4
				col_s.shape = cyl
				body.add_child(col_s)
				colliders_parent.add_child(body)

			# Cluster ferns & shrubs under canopy
			for _u in range(rng.randi_range(1, 2)):
				var ux: float = tx + rng.randf_range(-2.6, 2.6)
				var uz: float = tz + rng.randf_range(-2.6, 2.6)
				var uy: float = float(height_fn.call(ux, uz)) - 0.04
				if uy < water_y + 0.15:
					continue
				var usc := rng.randf_range(0.95, 1.55)
				var uxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * usc), Vector3(ux, uy, uz))
				var ucol := Color(rng.randf_range(0.82, 1.06), rng.randf_range(0.85, 1.08), rng.randf_range(0.80, 1.0))
				if rng.randf() < 0.62:
					fern_xforms.append(uxf)
					fern_colors.append(ucol)
				else:
					shrub_xforms.append(uxf)
					shrub_colors.append(ucol)

	# Build MultiMesh per tree species part (Trunk / Branches / FoliageCards)
	for s_idx in range(_tree_species.size()):
		if species_xforms[s_idx].is_empty():
			continue
		_build_scene_multimeshes(_tree_species[s_idx], species_xforms[s_idx], species_colors[s_idx], true, 120.0)

	if not fern_xforms.is_empty():
		_build_scene_multimeshes(_scene_fern, fern_xforms, fern_colors, false, 58.0, true)
	if not shrub_xforms.is_empty():
		_build_scene_multimeshes(_scene_shrub, shrub_xforms, shrub_colors, false, 64.0, true)

	# Distant ridge tree impostor billboards (1 draw call for 180 mountain ridge silhouettes)
	_build_impostor_ridge(height_fn, rng)

	# Grass & Wildflower MultiMeshes
	_build_ground_tufts(height_fn, trail_x_fn, water_y, rng)


func _build_scene_multimeshes(
	scene_res: PackedScene,
	xforms: Array,
	colors: Array,
	cast_shadows: bool,
	vis_end: float,
	track_density: bool = false
) -> void:
	var temp := scene_res.instantiate()
	var meshes := temp.find_children("*", "MeshInstance3D", true, false)
	for m_node in meshes:
		var mi := m_node as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mi.mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			var local_xf: Transform3D = (xforms[i] as Transform3D) * mi.transform
			mm.set_instance_transform(i, local_xf)
			mm.set_instance_color(i, colors[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		if track_density:
			_density_multimeshes.append(mm)
	temp.queue_free()


func _build_impostor_ridge(height_fn: Callable, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 2.4
	var h := 7.6
	for ang in [0.0, deg_to_rad(90.0)]:
		var dx := cos(ang) * hw
		var dz := sin(ang) * hw
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(dx, h, dz))
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(dx, h, dz))
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(-dx, h, -dz))
	st.generate_normals()
	var imp_mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = _foliage_shader
	mat.set_shader_parameter("albedo_tex", _tex_impostor)
	mat.set_shader_parameter("wind_strength", 0.03)
	imp_mesh.surface_set_material(0, mat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = imp_mesh

	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	for _i in range(180):
		var ix := rng.randf_range(-56.0, 56.0)
		var iz := rng.randf_range(-115.0, -68.0)
		var iy: float = float(height_fn.call(ix, iz)) - 0.25
		var sc := rng.randf_range(0.9, 1.55)
		xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(ix, iy, iz)))
		cols.append(Color(rng.randf_range(0.75, 0.95), rng.randf_range(0.80, 1.0), rng.randf_range(0.78, 0.95)))

	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = 42.0
	mmi.visibility_range_begin_margin = 8.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)


func _build_tuft_mesh(tex: Texture2D, h_size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.44
	for ang in [0.0, deg_to_rad(60.0), deg_to_rad(120.0)]:
		var dx := cos(ang) * w
		var dz := sin(ang) * w
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(dx, h_size, dz))
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(dx, h_size, dz))
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(-dx, h_size, -dz))
	st.generate_normals()
	var m := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = _foliage_shader
	mat.set_shader_parameter("albedo_tex", tex)
	m.surface_set_material(0, mat)
	return m


func _build_ground_tufts(height_fn: Callable, trail_x_fn: Callable, water_y: float, rng: RandomNumberGenerator) -> void:
	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.use_colors = true
	grass_mm.mesh = _build_tuft_mesh(_tex_grass, 0.56)

	var flower_mm := MultiMesh.new()
	flower_mm.transform_format = MultiMesh.TRANSFORM_3D
	flower_mm.use_colors = true
	flower_mm.mesh = _build_tuft_mesh(_tex_wildflower, 0.64)

	var gx_list: Array[Transform3D] = []
	var gc_list: Array[Color] = []
	var fx_list: Array[Transform3D] = []
	var fc_list: Array[Color] = []

	for _i in range(2100):
		var gx := rng.randf_range(-32.0, 32.0)
		var gz := rng.randf_range(-74.0, -17.5)
		if absf(gx - float(trail_x_fn.call(gz))) < 1.35 and gz > -44.0 and rng.randf() < 0.8:
			continue
		if Vector2(gx + 10.5, gz + 72.0).length() < 4.6:
			continue
		var gy: float = float(height_fn.call(gx, gz)) - 0.04
		if gy < water_y + 0.08 or gy > 5.0:
			continue
		var sc := rng.randf_range(0.75, 1.45)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc)), Vector3(gx, gy, gz))
		var col := Color(rng.randf_range(0.80, 1.06), rng.randf_range(0.86, 1.08), rng.randf_range(0.78, 0.98))
		if rng.randf() < 0.22 and absf(gx) < 15.0:
			fx_list.append(xf)
			fc_list.append(col)
		else:
			gx_list.append(xf)
			gc_list.append(col)

	grass_mm.instance_count = gx_list.size()
	for i in range(gx_list.size()):
		grass_mm.set_instance_transform(i, gx_list[i])
		grass_mm.set_instance_color(i, gc_list[i])
	var g_mmi := MultiMeshInstance3D.new()
	g_mmi.multimesh = grass_mm
	g_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g_mmi.visibility_range_end = 74.0
	g_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(g_mmi)
	_density_multimeshes.append(grass_mm)

	flower_mm.instance_count = fx_list.size()
	for i in range(fx_list.size()):
		flower_mm.set_instance_transform(i, fx_list[i])
		flower_mm.set_instance_color(i, fc_list[i])
	var f_mmi := MultiMeshInstance3D.new()
	f_mmi.multimesh = flower_mm
	f_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f_mmi.visibility_range_end = 68.0
	f_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(f_mmi)
	_density_multimeshes.append(flower_mm)


func apply_density(density: float) -> void:
	for mm in _density_multimeshes:
		if mm:
			mm.visible_instance_count = int(mm.instance_count * density)
