class_name OvergrowthWorld
extends Node3D
## Constructs detailed Containment Chamber 04, bunker facade, and the Overgrowth valley slice.

const TERRAIN_SIZE := 200.0
const TERRAIN_SUBDIV := 84

@onready var terrain_mesh_inst: MeshInstance3D = $OvergrowthExterior/TerrainMesh
@onready var terrain_col: CollisionShape3D = $OvergrowthExterior/TerrainBody/CollisionShape3D
@onready var props_root: Node3D = $OvergrowthExterior/Props
@onready var grass_multimesh: MultiMeshInstance3D = $OvergrowthExterior/GrassMultiMesh
@onready var airlock_door: SlidingBlastDoor = $ContainmentChamber/SlidingBlastDoor
@onready var airlock_switch: Interactable = $ContainmentChamber/AirlockSwitch/Interactable
@onready var chamber_ambience: AudioStreamPlayer = $ChamberAmbience
@onready var wind_ambience: AudioStreamPlayer = $WindAmbience
@onready var player: PlayerController = $Player

var _psx_shader: Shader = preload("res://shaders/psx_surface.gdshader")
var _foliage_shader: Shader = preload("res://shaders/foliage_cutout.gdshader")

var _tex_moss: Texture2D = preload("res://assets/textures/moss_ground.png")
var _tex_stone_path: Texture2D = preload("res://assets/textures/stone_path.png")
var _tex_concrete: Texture2D = preload("res://assets/textures/concrete_wall.png")
var _tex_concrete_dmg: Texture2D = preload("res://assets/textures/concrete_damaged.png")
var _tex_metal: Texture2D = preload("res://assets/textures/metal_floor.png")
var _tex_rusted: Texture2D = preload("res://assets/textures/rusted_hull.png")
var _tex_hazard: Texture2D = preload("res://assets/textures/hazard_stripe.png")
var _tex_warning: Texture2D = preload("res://assets/textures/warning_sign.png")
var _tex_grass: Texture2D = preload("res://assets/textures/grass_tuft.png")

var _scene_pod: PackedScene = preload("res://assets/models/stasis_pod.glb")
var _scene_terminal: PackedScene = preload("res://assets/models/terminal_console.glb")
var _scene_rib: PackedScene = preload("res://assets/models/facility_rib.glb")
var _scene_pipe: PackedScene = preload("res://assets/models/pipe_assembly.glb")
var _scene_crate: PackedScene = preload("res://assets/models/crate_supply.glb")
var _scene_relay_unit: PackedScene = preload("res://assets/models/beacon_relay_unit.glb")
var _scene_arch: PackedScene = preload("res://assets/models/ruined_arch.glb")
var _scene_monolith: PackedScene = preload("res://assets/models/monolith_pillar.glb")
var _scene_pylon: PackedScene = preload("res://assets/models/relay_pylon.glb")
var _scene_mega: PackedScene = preload("res://assets/models/megastructure_spire.glb")

var _pine_scenes: Array[PackedScene] = [
	preload("res://assets/models/pine_tree_a.glb"),
	preload("res://assets/models/pine_tree_b.glb"),
	preload("res://assets/models/pine_tree_c.glb"),
]
var _scene_snag: PackedScene = preload("res://assets/models/dead_snag.glb")
var _scene_log: PackedScene = preload("res://assets/models/fallen_log.glb")
var _bush_scenes: Array[PackedScene] = [
	preload("res://assets/models/fern_bush_a.glb"),
	preload("res://assets/models/fern_bush_b.glb"),
]
var _scene_boulder_a: PackedScene = preload("res://assets/models/boulder_a.glb")
var _scene_boulder_b: PackedScene = preload("res://assets/models/boulder_b.glb")
var _scene_cliff: PackedScene = preload("res://assets/models/cliff_outcrop.glb")

var _psx_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	_build_chamber_interior()
	_build_bunker_exterior()
	_build_overgrowth_terrain()
	_build_stone_pathway()
	_populate_overgrowth_props()
	_populate_grass_multimesh()
	_wire_interactions()
	_setup_audio()
	SettingsManager.settings_changed.connect(_sync_vertex_snap)
	_sync_vertex_snap()


func _make_psx_mat(
	tex: Texture2D,
	uv_scale: Vector2,
	roughness: float = 0.85,
	metallic: float = 0.08,
	use_vcol: bool = false,
	tint: Color = Color.WHITE
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _psx_shader
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("albedo_tint", tint)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("roughness_val", roughness)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("use_vertex_color", use_vcol)
	_psx_materials.append(mat)
	return mat


func _sync_vertex_snap() -> void:
	var snap_res := 160.0 if SettingsManager.vertex_snap_enabled else 0.0
	for mat in _psx_materials:
		mat.set_shader_parameter("vertex_snap_res", snap_res)


func _build_chamber_interior() -> void:
	var chamber := $ContainmentChamber
	var wall_mat := _make_psx_mat(_tex_concrete, Vector2(3.0, 1.5), 0.9, 0.05)
	var dmg_mat := _make_psx_mat(_tex_concrete_dmg, Vector2(2.0, 1.5), 0.92, 0.08)
	var floor_mat := _make_psx_mat(_tex_metal, Vector2(4.0, 5.0), 0.52, 0.45)
	var hull_mat := _make_psx_mat(_tex_rusted, Vector2(3.0, 1.0), 0.65, 0.5)
	var hazard_mat := _make_psx_mat(_tex_hazard, Vector2(3.0, 0.4), 0.72, 0.25)
	var sign_mat := _make_psx_mat(_tex_warning, Vector2(1.0, 1.0), 0.7, 0.2)
	var cable_mat := _make_psx_mat(_tex_rusted, Vector2(1.0, 4.0), 0.85, 0.1, false, Color(0.18, 0.2, 0.22))

	for child in chamber.get_children():
		if child is MeshInstance3D:
			var n := child.name
			if n.contains("Floor"):
				child.material_override = floor_mat
			elif n.contains("CeilingDuct"):
				child.material_override = hull_mat
			elif n.contains("Ceiling"):
				child.material_override = hull_mat
			elif n.contains("BackWall"):
				child.material_override = dmg_mat
			else:
				child.material_override = wall_mat

	# Structural wall ribs + ceiling cross-beams
	for z_pos in [-3.6, 0.2, 3.8]:
		var rib_l := _scene_rib.instantiate()
		rib_l.position = Vector3(-4.26, 0.0, z_pos)
		rib_l.rotation.y = deg_to_rad(-90.0)
		chamber.add_child(rib_l)

		var rib_r := _scene_rib.instantiate()
		rib_r.position = Vector3(4.26, 0.0, z_pos)
		rib_r.rotation.y = deg_to_rad(90.0)
		chamber.add_child(rib_r)

		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(8.5, 0.24, 0.34)
		beam.mesh = bm
		beam.position = Vector3(0.0, 3.68, z_pos)
		beam.material_override = hull_mat
		chamber.add_child(beam)

	# Industrial pipes along walls & corners
	var pipe_nw := _scene_pipe.instantiate()
	pipe_nw.position = Vector3(-3.95, 0.0, -5.55)
	chamber.add_child(pipe_nw)

	var pipe_e := _scene_pipe.instantiate()
	pipe_e.position = Vector3(4.15, 0.0, 1.9)
	pipe_e.rotation.y = deg_to_rad(-90.0)
	chamber.add_child(pipe_e)

	# Floor threshold hazard strip & lintel warning bar
	var sill := MeshInstance3D.new()
	var sill_m := BoxMesh.new()
	sill_m.size = Vector3(2.45, 0.03, 0.55)
	sill.mesh = sill_m
	sill.position = Vector3(0.0, 0.015, -5.65)
	sill.material_override = hazard_mat
	chamber.add_child(sill)

	# Wall warning plaques flanking the airlock
	for px in [-1.85, 2.55]:
		var plaque := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.68, 0.68, 0.04)
		plaque.mesh = pm
		plaque.position = Vector3(px, 1.95, -5.78)
		plaque.material_override = sign_mat
		chamber.add_child(plaque)

	# Stasis Pod + floor power cables leading to terminal and airlock switch
	var pod := _scene_pod.instantiate()
	pod.position = Vector3(0.0, 0.0, 3.6)
	chamber.add_child(pod)

	var cable_runs := [
		[Vector3(-0.7, 0.02, 2.5), Vector3(0.12, 0.04, 2.8), deg_to_rad(28.0)],
		[Vector3(-2.0, 0.02, -0.5), Vector3(0.12, 0.04, 4.4), deg_to_rad(18.0)],
		[Vector3(0.9, 0.02, -1.2), Vector3(0.10, 0.04, 8.8), deg_to_rad(-9.0)],
	]
	for cr in cable_runs:
		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = cr[1]
		cab.mesh = cm
		cab.position = cr[0]
		cab.rotation.y = cr[2]
		cab.material_override = cable_mat
		chamber.add_child(cab)

	# Supply crates + knocked-over crate in damaged corner
	var crate1 := _scene_crate.instantiate()
	crate1.position = Vector3(-3.4, 0.0, 2.4)
	crate1.rotation.y = deg_to_rad(18.0)
	chamber.add_child(crate1)

	var crate2 := _scene_crate.instantiate()
	crate2.position = Vector3(-3.55, 0.0, 1.45)
	crate2.rotation.y = deg_to_rad(-12.0)
	chamber.add_child(crate2)

	var crate_fallen := _scene_crate.instantiate()
	crate_fallen.position = Vector3(3.35, 0.34, 4.2)
	crate_fallen.rotation = Vector3(deg_to_rad(16.0), deg_to_rad(-38.0), deg_to_rad(82.0))
	chamber.add_child(crate_fallen)

	# DataTerminal mesh + switch accents
	var term_node := $ContainmentChamber/DataTerminal
	term_node.add_child(_scene_terminal.instantiate())

	var amber_mat := _make_psx_mat(preload("res://assets/textures/emissive_amber.png"), Vector2(1.0, 1.0), 0.3, 0.1)
	amber_mat.set_shader_parameter("emission_color", Color(0.95, 0.52, 0.14))
	amber_mat.set_shader_parameter("emission_energy", 1.4)
	for sw_path in ["ContainmentChamber/AirlockSwitch/SwitchBox", "ContainmentChamber/AirlockSwitchExt/SwitchBox"]:
		var sw_mesh := get_node_or_null(sw_path) as MeshInstance3D
		if sw_mesh:
			sw_mesh.material_override = amber_mat


func _build_bunker_exterior() -> void:
	# Gives Vault 04 a grounded concrete bunker entrance embedded into the hillside
	var bunker := Node3D.new()
	bunker.name = "Vault04Facade"
	$ContainmentChamber.add_child(bunker)

	var concrete_mat := _make_psx_mat(_tex_concrete_dmg, Vector2(2.5, 1.5), 0.92, 0.05)
	var hull_mat := _make_psx_mat(_tex_rusted, Vector2(2.0, 1.0), 0.7, 0.45)

	var blocks := [
		[Vector3(-3.6, 1.8, -6.9), Vector3(3.4, 4.0, 1.8), concrete_mat, 0.0],
		[Vector3(3.6, 1.8, -6.9), Vector3(3.4, 4.0, 1.8), concrete_mat, 0.0],
		[Vector3(0.0, 3.65, -6.9), Vector3(10.6, 0.9, 2.2), concrete_mat, 0.0],
		[Vector3(-2.1, 1.4, -7.8), Vector3(0.55, 2.9, 1.6), hull_mat, deg_to_rad(14.0)],
		[Vector3(2.1, 1.4, -7.8), Vector3(0.55, 2.9, 1.6), hull_mat, deg_to_rad(-14.0)],
		[Vector3(0.0, -0.05, -7.2), Vector3(4.6, 0.16, 2.8), concrete_mat, 0.0],
	]
	for b in blocks:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[1]
		m.mesh = bm
		m.position = b[0]
		m.rotation.x = b[3] if b[0].x == 0.0 else 0.0
		m.rotation.z = b[3] if b[0].x != 0.0 else 0.0
		m.material_override = b[2]
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		col.shape = sh
		body.add_child(col)
		m.add_child(body)
		bunker.add_child(m)


func _trail_center_x(z: float) -> float:
	return sin(maxf(0.0, -z - 6.0) * 0.085) * 2.2


func _terrain_height(x: float, z: float) -> float:
	# Keep Containment Chamber 04 interior depressed below metal floor (y = 0.0)
	if absf(x) < 4.9 and z > -5.9 and z < 6.6:
		return -0.35

	# Smooth valley floor along the trail, flanked by dramatic cliffs & distant mountain skyline
	var trail_x := _trail_center_x(z)
	var dx_trail := absf(x - trail_x)

	# Keep Vault 04 bunker apron level
	var dist_bunker := Vector2(x, z + 6.5).length()
	var flatten := clampf((dist_bunker - 4.2) / 6.5, 0.0, 1.0)
	var chamber_mask := clampf((maxf(absf(x) - 4.9, maxf(-5.9 - z, z - 6.6))) / 2.2, 0.0, 1.0)
	if z > -6.0:
		flatten *= chamber_mask

	# Gentle natural ground undulation
	var valley_noise := sin(x * 0.085) * 0.85 + cos(z * 0.07) * 0.95 + sin((x - z) * 0.19) * 0.35

	# Steep canyon cliffs framing left & right sides
	var cliff_l := maxf(0.0, (-x - 13.5) * 0.42) + pow(maxf(0.0, (-x - 22.0) * 0.14), 1.6)
	var cliff_r := maxf(0.0, (x - 15.0) * 0.38) + pow(maxf(0.0, (x - 24.0) * 0.14), 1.6)

	# Keep trail corridor gently carved
	var trail_dip := -0.45 * exp(-(dx_trail * dx_trail) / 14.0)

	# Background ridge behind bunker (z > 4) and mountain skyline beyond z < -62
	var rear_hill := maxf(0.0, (z - 6.6) * 0.48)
	var ridge_horizon := maxf(0.0, (-z - 62.0) * 0.38) * (0.65 + 0.35 * sin(x * 0.09 + 0.8))

	var h := (valley_noise + cliff_l + cliff_r + trail_dip + rear_hill + ridge_horizon) * flatten - 0.05
	if z > -5.9 and z < 7.2 and absf(x) < 6.4:
		h = lerpf(-0.35, h, chamber_mask)
	return h


func _build_overgrowth_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_SUBDIV)
	var z_center := -TERRAIN_SIZE * 0.5 + 12.0

	for gz in range(TERRAIN_SUBDIV):
		for gx in range(TERRAIN_SUBDIV):
			var x0 := -half + gx * step
			var x1 := x0 + step
			var z0 := z_center - half + gz * step
			var z1 := z0 + step

			var pts := [
				Vector3(x0, _terrain_height(x0, z0), z0),
				Vector3(x1, _terrain_height(x1, z0), z0),
				Vector3(x0, _terrain_height(x0, z1), z1),
				Vector3(x1, _terrain_height(x1, z1), z1),
			]
			var cols := []
			for p in pts:
				cols.append(_terrain_vertex_color(p))

			var uv00 := Vector2(gx, gz)
			var uv10 := Vector2(gx + 1, gz)
			var uv01 := Vector2(gx, gz + 1)
			var uv11 := Vector2(gx + 1, gz + 1)

			st.set_color(cols[0]); st.set_uv(uv00); st.add_vertex(pts[0])
			st.set_color(cols[1]); st.set_uv(uv10); st.add_vertex(pts[1])
			st.set_color(cols[3]); st.set_uv(uv11); st.add_vertex(pts[3])

			st.set_color(cols[0]); st.set_uv(uv00); st.add_vertex(pts[0])
			st.set_color(cols[3]); st.set_uv(uv11); st.add_vertex(pts[3])
			st.set_color(cols[2]); st.set_uv(uv01); st.add_vertex(pts[2])

	st.generate_normals()
	var mesh := st.commit()
	terrain_mesh_inst.mesh = mesh
	terrain_mesh_inst.material_override = _make_psx_mat(_tex_moss, Vector2(0.75, 0.75), 0.94, 0.02, true)
	terrain_col.shape = mesh.create_trimesh_shape()


func _terrain_vertex_color(p: Vector3) -> Color:
	var trail_dx := absf(p.x - _trail_center_x(p.z))
	var path_blend := clampf(1.0 - (trail_dx / 4.2), 0.0, 1.0) if p.z < -6.0 and p.z > -36.0 else 0.0
	var rock_blend := clampf((p.y - 2.6) / 5.5, 0.0, 1.0)
	var moss_col := Color(0.86, 0.96, 0.82)
	var dirt_col := Color(0.78, 0.72, 0.62)
	var cliff_col := Color(0.56, 0.60, 0.62)
	return moss_col.lerp(dirt_col, path_blend * 0.65).lerp(cliff_col, rock_blend * 0.75)


func _build_stone_pathway() -> void:
	# Weathered flagstone slabs guiding the player from Vault 04 through the Ruined Arch to the Monolith
	var slab_mat := _make_psx_mat(_tex_stone_path, Vector2(1.0, 1.0), 0.9, 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in range(13):
		var pz := -8.8 - i * 1.45
		var px := _trail_center_x(pz) + rng.randf_range(-0.35, 0.35)
		var py := _terrain_height(px, pz) + 0.02
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(1.4, 2.1), 0.10, rng.randf_range(1.0, 1.35))
		slab.mesh = bm
		slab.position = Vector3(px, py, pz)
		slab.rotation = Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.04, 0.04))
		slab.material_override = slab_mat
		props_root.add_child(slab)


func _populate_overgrowth_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612

	# 1. Story Landmarks & Composition Anchors
	_spawn_prop(_scene_relay_unit, Vector3(-2.6, 0.0, -11.5), deg_to_rad(22.0), Vector3.ONE, Vector3(0.85, 1.5, 0.85))
	_spawn_prop(_scene_crate, Vector3(3.3, 0.0, -9.8), deg_to_rad(-28.0), Vector3.ONE, Vector3(1.0, 0.8, 0.8))

	# Ruined Arch framing the path
	_spawn_prop(_scene_arch, Vector3(_trail_center_x(-16.5), 0.0, -16.5), deg_to_rad(-8.0), Vector3.ONE, Vector3(5.6, 4.2, 1.3), false)
	# Arch side pillar colliders so player walks cleanly through the archway
	_spawn_box_collider(Vector3(_trail_center_x(-16.5) - 2.2, 0.0, -16.5), Vector3(1.1, 4.0, 1.3))
	_spawn_box_collider(Vector3(_trail_center_x(-16.5) + 2.2, 0.0, -16.5), Vector3(1.1, 4.0, 1.3))

	# Central Monolith in the valley clearing
	_spawn_prop(_scene_monolith, Vector3(0.0, 0.0, -28.0), deg_to_rad(12.0), Vector3.ONE * 1.15, Vector3(2.2, 5.8, 2.2))

	# Relay Pylon overlooking the clearing from an eastern rocky knoll
	_spawn_prop(_scene_pylon, Vector3(17.5, 0.0, -58.0), deg_to_rad(-24.0), Vector3.ONE * 1.25, Vector3(2.4, 15.0, 2.4))

	# Colossal Megastructure Silhouette on the distant northwest mountain skyline
	_spawn_prop(_scene_mega, Vector3(-22.0, 0.0, -108.0), deg_to_rad(18.0), Vector3.ONE, Vector3(20.0, 50.0, 8.0), false)

	# 2. Dramatic Cliff Outcrops flanking the valley sides
	var cliff_spots := [
		Vector3(-17.5, 0.0, -14.0), Vector3(-21.0, 0.0, -28.0), Vector3(-19.0, 0.0, -44.0),
		Vector3(18.0, 0.0, -16.0), Vector3(22.0, 0.0, -32.0), Vector3(20.0, 0.0, -49.0),
		Vector3(-12.0, 0.0, -64.0), Vector3(14.0, 0.0, -72.0),
	]
	for cs in cliff_spots:
		var sc := rng.randf_range(1.1, 1.65)
		_spawn_prop(_scene_cliff, cs, rng.randf_range(0.0, TAU), Vector3.ONE * sc, Vector3(5.0 * sc, 4.0 * sc, 4.0 * sc))

	# 3. Curated Forest Groves (dense clusters along valley edges & ridges, keeping sightlines clear)
	var grove_centers: Array[Vector2] = [
		Vector2(-11.0, -14.0), Vector2(-13.5, -24.0), Vector2(-10.5, -36.0), Vector2(-16.0, -50.0),
		Vector2(11.5, -13.0), Vector2(13.5, -25.0), Vector2(11.0, -38.0), Vector2(15.0, -52.0),
		Vector2(-6.5, -48.0), Vector2(6.5, -46.0), Vector2(0.0, -60.0), Vector2(-18.0, -65.0),
		Vector2(20.0, -66.0), Vector2(-8.0, -74.0), Vector2(9.0, -76.0),
		Vector2(-15.0, -86.0), Vector2(12.0, -88.0), Vector2(26.0, -74.0), Vector2(-28.0, -72.0),
	]
	for gc: Vector2 in grove_centers:
		var trees_in_grove := rng.randi_range(3, 5)
		for _t in range(trees_in_grove):
			var tx: float = gc.x + rng.randf_range(-5.5, 5.5)
			var tz: float = gc.y + rng.randf_range(-5.5, 5.5)
			# Keep bunker entrance and central sightline corridor open
			if absf(tx - _trail_center_x(tz)) < 4.6 and tz > -34.0:
				continue
			if Vector2(tx, tz + 28.0).length() < 5.5:
				continue
			var tree_scene := _pine_scenes[rng.randi_range(0, _pine_scenes.size() - 1)]
			var s := rng.randf_range(0.88, 1.42)
			_spawn_prop(tree_scene, Vector3(tx, 0.0, tz), rng.randf_range(0.0, TAU), Vector3.ONE * s, Vector3(0.6 * s, 5.0 * s, 0.6 * s))

			# Undergrowth bushes tucked near tree bases
			if rng.randf() < 0.72:
				var bx: float = tx + rng.randf_range(-2.2, 2.2)
				var bz: float = tz + rng.randf_range(-2.2, 2.2)
				var bush := _bush_scenes[rng.randi_range(0, _bush_scenes.size() - 1)]
				_spawn_prop(bush, Vector3(bx, 0.0, bz), rng.randf_range(0.0, TAU), Vector3.ONE * rng.randf_range(0.9, 1.45), Vector3.ZERO, false)

	# 4. Storytelling Dead Snags, Fallen Logs, & Mossy Boulders
	for snag_pos in [Vector3(-6.2, 0.0, -20.5), Vector3(7.4, 0.0, -31.0), Vector3(-11.0, 0.0, -56.0)]:
		_spawn_prop(_scene_snag, snag_pos, rng.randf_range(0.0, TAU), Vector3.ONE * rng.randf_range(0.95, 1.25), Vector3(0.5, 4.0, 0.5))

	for log_pos in [Vector3(5.6, 0.0, -18.5), Vector3(-5.8, 0.0, -33.5)]:
		_spawn_prop(_scene_log, log_pos, rng.randf_range(0.3, 1.9), Vector3.ONE, Vector3(4.0, 0.6, 0.6))

	var boulder_spots := [
		Vector3(-5.2, 0.0, -11.8), Vector3(5.8, 0.0, -13.2), Vector3(-6.5, 0.0, -25.0),
		Vector3(6.8, 0.0, -23.5), Vector3(4.8, 0.0, -34.0), Vector3(-7.4, 0.0, -40.5),
		Vector3(8.5, 0.0, -44.0), Vector3(-4.4, 0.0, -16.8),
	]
	for bp in boulder_spots:
		var b_scene := _scene_boulder_a if rng.randf() < 0.55 else _scene_boulder_b
		var bs := rng.randf_range(0.75, 1.35)
		_spawn_prop(b_scene, bp, rng.randf_range(0.0, TAU), Vector3.ONE * bs, Vector3(1.8 * bs, 1.1 * bs, 1.6 * bs))
		# Scatter extra bushes around boulders
		var bush := _bush_scenes[rng.randi_range(0, _bush_scenes.size() - 1)]
		_spawn_prop(bush, bp + Vector3(1.3, 0.0, -0.8), rng.randf_range(0.0, TAU), Vector3.ONE * 1.15, Vector3.ZERO, false)


func _populate_grass_multimesh() -> void:
	# Crossed quad grass tuft mesh with wind-sway foliage cutout shader
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.42
	var h := 0.58
	for ang in [0.0, deg_to_rad(60.0), deg_to_rad(120.0)]:
		var dx := cos(ang) * w
		var dz := sin(ang) * w
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(dx, h, dz)
		var p3 := Vector3(-dx, h, -dz)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(p1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(p3)
	st.generate_normals()
	var tuft_mesh := st.commit()

	var f_mat := ShaderMaterial.new()
	f_mat.shader = _foliage_shader
	f_mat.set_shader_parameter("albedo_tex", _tex_grass)
	f_mat.set_shader_parameter("albedo_tint", Color(0.92, 0.96, 0.86))
	tuft_mesh.surface_set_material(0, f_mat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 4404
	var transforms: Array[Transform3D] = []
	for _i in range(1400):
		var gx := rng.randf_range(-28.0, 28.0)
		var gz := rng.randf_range(-62.0, -7.8)
		# Leave stone path center sparsely tufted so slabs stay visible
		if absf(gx - _trail_center_x(gz)) < 1.35 and gz > -29.0 and rng.randf() < 0.78:
			continue
		var gy := _terrain_height(gx, gz) - 0.04
		if gy > 4.2:
			continue
		var sc := rng.randf_range(0.75, 1.45)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
		transforms.append(Transform3D(b, Vector3(gx, gy, gz)))

	mm.instance_count = transforms.size()
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])
	grass_multimesh.multimesh = mm


func _spawn_box_collider(pos_xz: Vector3, size_xyz: Vector3) -> void:
	var y := _terrain_height(pos_xz.x, pos_xz.z) - 0.1
	var body := StaticBody3D.new()
	body.position = Vector3(pos_xz.x, y + size_xyz.y * 0.5, pos_xz.z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size_xyz
	col.shape = shape
	body.add_child(col)
	props_root.add_child(body)


func _spawn_prop(
	scene_res: PackedScene,
	pos_xz: Vector3,
	rot_y: float,
	sc: Vector3,
	box_size: Vector3,
	with_collider: bool = true
) -> Node3D:
	var y := _terrain_height(pos_xz.x, pos_xz.z) - 0.08
	var node := Node3D.new()
	node.position = Vector3(pos_xz.x, y, pos_xz.z)
	node.rotation.y = rot_y

	var visual := scene_res.instantiate()
	visual.scale = sc
	node.add_child(visual)

	if with_collider and box_size.length_squared() > 0.01:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box_size
		col.shape = shape
		col.position.y = box_size.y * 0.5
		body.add_child(col)
		node.add_child(body)

	props_root.add_child(node)
	return node


func _wire_interactions() -> void:
	var ext_switch: Interactable = $ContainmentChamber/AirlockSwitchExt/Interactable
	var toggle_airlock := func(_actor: Node3D) -> void:
		if not airlock_door:
			return
		airlock_door.toggle()
		var label := "[E] Close Airlock" if airlock_door.is_open else "[E] Open Airlock"
		if airlock_switch:
			airlock_switch.prompt_text = label
		if ext_switch:
			ext_switch.prompt_text = label

	if airlock_switch:
		airlock_switch.interacted.connect(toggle_airlock)
	if ext_switch:
		ext_switch.interacted.connect(toggle_airlock)

	var monolith_trigger: Interactable = $OvergrowthExterior/MonolithInspect/Interactable
	if monolith_trigger:
		monolith_trigger.interacted.connect(func(_actor: Node3D) -> void:
			GameState.record_log(
				"overgrowth_monolith_01",
				"GENESIS RELAY // CONDUIT ACTIVE",
				"RESONANCE DETECTED: PROJECT GENESIS SUB-NODE 04.\nPOWER ROUTING: INCOMPLETE.\nBEYOND THE TREELINE, THE ANCIENT RELAY PYLON STILL PULSES."
			)
		)


func _setup_audio() -> void:
	chamber_ambience.stream = preload("res://assets/audio/ambience_chamber.wav")
	wind_ambience.stream = preload("res://assets/audio/ambience_wind.wav")
	chamber_ambience.volume_db = -6.0
	wind_ambience.volume_db = -32.0
	chamber_ambience.finished.connect(chamber_ambience.play)
	wind_ambience.finished.connect(wind_ambience.play)
	chamber_ambience.play()
	wind_ambience.play()

	if player:
		player.surface_changed.connect(_on_player_surface_changed)


func _on_player_surface_changed(is_interior: bool) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(chamber_ambience, "volume_db", -6.0 if is_interior else -28.0, 1.2)
	tw.tween_property(wind_ambience, "volume_db", -32.0 if is_interior else -5.0, 1.2)
