class_name OvergrowthWorld
extends Node3D
## Builds the Containment Sector 04 complex, access corridor, and Overgrowth valley landscape.

const TERRAIN_SIZE := 210.0
const TERRAIN_SUBDIV := 96
const WATER_Y := -2.35

@onready var atmosphere: AtmosphereController = $AtmosphereController
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var terrain_mesh_inst: MeshInstance3D = $OvergrowthExterior/TerrainMesh
@onready var terrain_col: CollisionShape3D = $OvergrowthExterior/TerrainBody/CollisionShape3D
@onready var water_mesh_inst: MeshInstance3D = $OvergrowthExterior/WaterMesh
@onready var props_root: Node3D = $OvergrowthExterior/Props
@onready var airlock_door: SlidingBlastDoor = $ContainmentChamber/SlidingBlastDoor
@onready var airlock_switch: Interactable = $ContainmentChamber/AirlockSwitch/Interactable
@onready var corridor_light: OmniLight3D = $ContainmentChamber/CorridorLight
@onready var chamber_ambience: AudioStreamPlayer = $ChamberAmbience
@onready var wind_ambience: AudioStreamPlayer = $WindAmbience
@onready var player: PlayerController = $Player

var _psx_shader: Shader = preload("res://shaders/psx_surface.gdshader")
var _terrain_shader: Shader = preload("res://shaders/terrain_blend.gdshader")
var _water_shader: Shader = preload("res://shaders/water_stylized.gdshader")

var _tex_moss: Texture2D = preload("res://assets/textures/moss_ground.png")
var _tex_moss_n: Texture2D = preload("res://assets/textures/moss_ground_n.png")
var _tex_soil: Texture2D = preload("res://assets/textures/forest_soil.png")
var _tex_soil_n: Texture2D = preload("res://assets/textures/forest_soil_n.png")
var _tex_gravel: Texture2D = preload("res://assets/textures/gravel_mud.png")
var _tex_gravel_n: Texture2D = preload("res://assets/textures/gravel_mud_n.png")
var _tex_rock: Texture2D = preload("res://assets/textures/cliff_rock.png")
var _tex_rock_n: Texture2D = preload("res://assets/textures/cliff_rock_n.png")
var _tex_detail_n: Texture2D = preload("res://assets/textures/detail_noise_n.png")
var _tex_water_n: Texture2D = preload("res://assets/textures/water_normal.png")

var _tex_concrete: Texture2D = preload("res://assets/textures/concrete_wall.png")
var _tex_concrete_n: Texture2D = preload("res://assets/textures/concrete_wall_n.png")
var _tex_concrete_dmg: Texture2D = preload("res://assets/textures/concrete_damaged.png")
var _tex_concrete_dmg_n: Texture2D = preload("res://assets/textures/concrete_damaged_n.png")
var _tex_metal: Texture2D = preload("res://assets/textures/metal_floor.png")
var _tex_metal_n: Texture2D = preload("res://assets/textures/metal_floor_n.png")
var _tex_painted: Texture2D = preload("res://assets/textures/painted_metal.png")
var _tex_painted_n: Texture2D = preload("res://assets/textures/painted_metal_n.png")
var _tex_rusted: Texture2D = preload("res://assets/textures/rusted_hull.png")
var _tex_rusted_n: Texture2D = preload("res://assets/textures/rusted_hull_n.png")
var _tex_stone_path: Texture2D = preload("res://assets/textures/stone_path.png")
var _tex_stone_path_n: Texture2D = preload("res://assets/textures/stone_path_n.png")
var _tex_hazard: Texture2D = preload("res://assets/textures/hazard_stripe.png")
var _tex_warning: Texture2D = preload("res://assets/textures/warning_sign.png")
var _tex_decal_oil: Texture2D = preload("res://assets/textures/decal_oil_scorch.png")
var _tex_decal_moss: Texture2D = preload("res://assets/textures/decal_moss_patch.png")

var _scene_pod: PackedScene = preload("res://assets/models/stasis_pod.glb")
var _scene_terminal: PackedScene = preload("res://assets/models/terminal_console.glb")
var _scene_rib: PackedScene = preload("res://assets/models/facility_rib.glb")
var _scene_pipe: PackedScene = preload("res://assets/models/pipe_assembly.glb")
var _scene_corridor: PackedScene = preload("res://assets/models/corridor_module.glb")
var _scene_stairs: PackedScene = preload("res://assets/models/metal_staircase.glb")
var _scene_railing: PackedScene = preload("res://assets/models/railing_section.glb")
var _scene_shelf: PackedScene = preload("res://assets/models/storage_shelf.glb")
var _scene_chair: PackedScene = preload("res://assets/models/office_chair.glb")
var _scene_generator: PackedScene = preload("res://assets/models/research_generator.glb")
var _scene_obs_win: PackedScene = preload("res://assets/models/observation_window.glb")
var _scene_crate: PackedScene = preload("res://assets/models/crate_supply.glb")
var _scene_relay_unit: PackedScene = preload("res://assets/models/beacon_relay_unit.glb")
var _scene_bridge: PackedScene = preload("res://assets/models/bridge_collapsed.glb")
var _scene_arch: PackedScene = preload("res://assets/models/ruined_arch.glb")
var _scene_monolith: PackedScene = preload("res://assets/models/monolith_pillar.glb")
var _scene_artifact: PackedScene = preload("res://assets/models/ancient_artifact.glb")
var _scene_pylon: PackedScene = preload("res://assets/models/relay_pylon.glb")
var _scene_mega: PackedScene = preload("res://assets/models/megastructure_spire.glb")
var _scene_mega_ring: PackedScene = preload("res://assets/models/megastructure_inner_ring.glb")

var _scene_snag: PackedScene = preload("res://assets/models/tree_dead_snag.glb")
var _scene_log: PackedScene = preload("res://assets/models/fallen_log.glb")
var _scene_roots: PackedScene = preload("res://assets/models/exposed_roots.glb")
var _scene_mush: PackedScene = preload("res://assets/models/mushroom_cluster.glb")
var _scene_boulder_a: PackedScene = preload("res://assets/models/boulder_moss_a.glb")
var _scene_boulder_b: PackedScene = preload("res://assets/models/boulder_moss_b.glb")
var _scene_cliff: PackedScene = preload("res://assets/models/cliff_outcrop.glb")
var _scene_cliff_ledge: PackedScene = preload("res://assets/models/cliff_ledge.glb")
var _scene_crag: PackedScene = preload("res://assets/models/boulder_cluster_crag.glb")

var _psx_materials: Array[ShaderMaterial] = []
var _terrain_mat: ShaderMaterial = null
var _vegetation: VegetationScatter = null
var _mega_ring_node: Node3D = null
var _artifact_node: Node3D = null
var stream := TerrainStream.new()
var lab := FieldLab.new()
var _time_accum: float = 0.0


func _ready() -> void:
	add_to_group("world_root")
	_build_chamber_and_corridor()
	_build_bunker_overlook()
	_build_overgrowth_terrain()
	_build_water_stream()
	atmosphere.setup(world_env, sun_light, water_mesh_inst)
	_build_stone_pathway()
	_populate_overgrowth_props()

	_vegetation = VegetationScatter.new()
	_vegetation.name = "VegetationScatter"
	$OvergrowthExterior.add_child(_vegetation)
	_vegetation.populate(
		Callable(self, "_terrain_height"),
		Callable(self, "_trail_center_x"),
		Callable(self, "_stream_center_z"),
		WATER_Y,
		props_root
	)

	_build_gi_occluders_and_fog_volumes()
	_build_decals()
	_build_ambient_vfx()
	OvergrowthChapterBuilder.populate(self)
	_build_navigation_mesh()
	stream.name = "TerrainStream"
	stream.player = player
	stream.terrain = _terrain_mat
	add_child(stream)
	stream.prepare(player.global_position)
	lab.name = "FieldLab"
	add_child(lab)
	lab.setup(self)
	_wire_interactions()
	_setup_audio()
	SettingsManager.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()


func _build_navigation_mesh() -> void:
	if not terrain_mesh_inst or not terrain_mesh_inst.mesh:
		return
	var nav_reg := NavigationRegion3D.new()
	nav_reg.name = "OvergrowthNavRegion"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 1.75
	nav_mesh.agent_max_climb = 0.75
	nav_mesh.agent_max_slope = 48.0
	nav_mesh.cell_size = 0.5
	nav_mesh.cell_height = 0.25
	nav_reg.navigation_mesh = nav_mesh
	$OvergrowthExterior.add_child(nav_reg)
	var src_geom := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, src_geom, $OvergrowthExterior)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, src_geom)


func _process(delta: float) -> void:
	_time_accum += delta
	if _mega_ring_node:
		_mega_ring_node.rotate_z(delta * 0.14)
	if _artifact_node:
		_artifact_node.position.y = _terrain_height(2.4, -41.5) - 0.04 + sin(_time_accum * 1.4) * 0.04
	if corridor_light:
		var f := sin(_time_accum * 19.0) * sin(_time_accum * 43.0)
		corridor_light.light_energy = 1.15 if f > 0.72 else 1.9


func _make_psx_mat(
	tex: Texture2D,
	uv_scale: Vector2,
	normal_tex: Texture2D = null,
	roughness: float = 0.85,
	metallic: float = 0.08,
	tint: Color = Color.WHITE,
	moss_top: float = 0.0
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _psx_shader
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("albedo_tint", tint)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("roughness_val", roughness)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("moss_top_strength", moss_top)
	if normal_tex:
		mat.set_shader_parameter("normal_tex", normal_tex)
		mat.set_shader_parameter("use_normal_map", true)
	_psx_materials.append(mat)
	return mat


func _on_settings_changed() -> void:
	var snap_res := 160.0 if SettingsManager.vertex_snap_enabled else 0.0
	var aff := 0.55 if SettingsManager.affine_enabled else 0.0
	for mat in _psx_materials:
		mat.set_shader_parameter("vertex_snap_res", snap_res)
		mat.set_shader_parameter("affine_strength", aff)
	if _terrain_mat:
		_terrain_mat.set_shader_parameter("vertex_snap_res", snap_res)
	if _vegetation:
		_vegetation.apply_density(SettingsManager.vegetation_density)


func _add_box_solid(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = pos
	m.rotation_degrees = rot_deg
	m.material_override = mat
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	body.add_child(col)
	m.add_child(body)
	parent.add_child(m)
	return m


func _build_chamber_and_corridor() -> void:
	var chamber := $ContainmentChamber
	var wall_mat := _make_psx_mat(_tex_concrete, Vector2(3.0, 1.5), _tex_concrete_n, 0.9, 0.05)
	var dmg_mat := _make_psx_mat(_tex_concrete_dmg, Vector2(2.0, 1.5), _tex_concrete_dmg_n, 0.92, 0.08)
	var floor_mat := _make_psx_mat(_tex_metal, Vector2(4.0, 5.0), _tex_metal_n, 0.68, 0.30)
	var painted_mat := _make_psx_mat(_tex_painted, Vector2(2.0, 1.5), _tex_painted_n, 0.72, 0.35)
	var hull_mat := _make_psx_mat(_tex_rusted, Vector2(3.0, 1.0), _tex_rusted_n, 0.65, 0.5)
	var hazard_mat := _make_psx_mat(_tex_hazard, Vector2(3.0, 0.4), null, 0.72, 0.25)
	var sign_mat := _make_psx_mat(_tex_warning, Vector2(1.0, 1.0), null, 0.7, 0.2)
	var cable_mat := _make_psx_mat(_tex_rusted, Vector2(1.0, 4.0), _tex_rusted_n, 0.85, 0.1, Color(0.18, 0.2, 0.22))

	for child in chamber.get_children():
		if child is MeshInstance3D:
			var n := child.name
			if n.contains("Floor"):
				child.material_override = floor_mat
			elif n.contains("CeilingDuct") or n.contains("Ceiling"):
				child.material_override = hull_mat
			elif n.contains("BackWall"):
				child.material_override = dmg_mat
			else:
				child.material_override = wall_mat

	_add_box_solid(chamber, Vector3(-4.5, 1.9, 3.5), Vector3(0.3, 3.8, 5.0), wall_mat)
	_add_box_solid(chamber, Vector3(-4.5, 1.9, -3.7), Vector3(0.3, 3.8, 4.6), wall_mat)
	_add_box_solid(chamber, Vector3(-4.5, 0.5, -0.2), Vector3(0.3, 1.0, 2.4), painted_mat)
	_add_box_solid(chamber, Vector3(-4.5, 3.15, -0.2), Vector3(0.3, 1.3, 2.4), wall_mat)

	var win := _scene_obs_win.instantiate()
	win.position = Vector3(-4.5, 1.0, -0.2)
	win.rotation_degrees.y = 90.0
	chamber.add_child(win)
	_add_box_solid(chamber, Vector3(-4.5, 1.75, -0.2), Vector3(0.18, 1.5, 2.4), painted_mat).visible = false

	_add_box_solid(chamber, Vector3(-5.9, -0.1, -0.2), Vector3(2.8, 0.2, 5.4), floor_mat)
	_add_box_solid(chamber, Vector3(-5.9, 3.8, -0.2), Vector3(2.8, 0.2, 5.4), hull_mat)
	_add_box_solid(chamber, Vector3(-7.3, 1.9, -0.2), Vector3(0.3, 3.8, 5.4), dmg_mat)
	_add_box_solid(chamber, Vector3(-5.9, 1.9, 2.5), Vector3(2.8, 3.8, 0.3), painted_mat)
	_add_box_solid(chamber, Vector3(-5.9, 1.9, -2.9), Vector3(2.8, 3.8, 0.3), painted_mat)

	var alc_gen := _scene_generator.instantiate()
	alc_gen.position = Vector3(-6.1, 0.0, -1.2)
	alc_gen.rotation_degrees.y = 90.0
	chamber.add_child(alc_gen)
	var alc_shelf := _scene_shelf.instantiate()
	alc_shelf.position = Vector3(-6.5, 0.0, 1.3)
	alc_shelf.rotation_degrees.y = 90.0
	chamber.add_child(alc_shelf)
	var alc_chair := _scene_chair.instantiate()
	alc_chair.position = Vector3(-5.3, 0.0, 0.3)
	alc_chair.rotation_degrees.y = -55.0
	chamber.add_child(alc_chair)

	for z_pos in [-3.6, 0.2, 3.8]:
		var rib_l := _scene_rib.instantiate()
		rib_l.position = Vector3(-4.26, 0.0, z_pos)
		rib_l.rotation_degrees.y = -90.0
		chamber.add_child(rib_l)

		var rib_r := _scene_rib.instantiate()
		rib_r.position = Vector3(4.26, 0.0, z_pos)
		rib_r.rotation_degrees.y = 90.0
		chamber.add_child(rib_r)

		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(8.5, 0.24, 0.34)
		beam.mesh = bm
		beam.position = Vector3(0.0, 3.68, z_pos)
		beam.material_override = hull_mat
		chamber.add_child(beam)

	var pipe_nw := _scene_pipe.instantiate()
	pipe_nw.position = Vector3(-3.95, 0.0, -5.55)
	chamber.add_child(pipe_nw)
	var pipe_e := _scene_pipe.instantiate()
	pipe_e.position = Vector3(4.15, 0.0, 2.2)
	pipe_e.rotation_degrees.y = -90.0
	chamber.add_child(pipe_e)

	var ch_shelf := _scene_shelf.instantiate()
	ch_shelf.position = Vector3(3.85, 0.0, -1.2)
	ch_shelf.rotation_degrees.y = -90.0
	chamber.add_child(ch_shelf)

	var ch_chair := _scene_chair.instantiate()
	ch_chair.position = Vector3(-1.85, 0.22, -2.55)
	ch_chair.rotation_degrees = Vector3(78.0, 32.0, 14.0)
	chamber.add_child(ch_chair)

	var pod := _scene_pod.instantiate()
	pod.position = Vector3(0.0, 0.0, 3.6)
	chamber.add_child(pod)

	for cr in [
		[Vector3(-0.7, 0.02, 2.5), Vector3(0.12, 0.04, 2.8), 28.0],
		[Vector3(-2.0, 0.02, -0.5), Vector3(0.12, 0.04, 4.4), 18.0],
		[Vector3(0.55, 0.02, -4.0), Vector3(0.10, 0.04, 15.0), -3.0],
	]:
		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = cr[1]
		cab.mesh = cm
		cab.position = cr[0]
		cab.rotation_degrees.y = cr[2]
		cab.material_override = cable_mat
		chamber.add_child(cab)

	var crate1 := _scene_crate.instantiate()
	crate1.position = Vector3(-3.4, 0.0, 3.2)
	crate1.rotation_degrees.y = 18.0
	chamber.add_child(crate1)
	var crate_fallen := _scene_crate.instantiate()
	crate_fallen.position = Vector3(3.35, 0.34, 4.2)
	crate_fallen.rotation_degrees = Vector3(16.0, -38.0, 82.0)
	chamber.add_child(crate_fallen)

	$ContainmentChamber/DataTerminal.add_child(_scene_terminal.instantiate())

	for hz in [-5.7, -13.7]:
		var sill := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(2.45, 0.03, 0.55)
		sill.mesh = sm
		sill.position = Vector3(0.0, 0.015, hz)
		sill.material_override = hazard_mat
		chamber.add_child(sill)

	for px in [-2.05, 2.05]:
		var plaque := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.68, 0.68, 0.04)
		plaque.mesh = pm
		plaque.position = Vector3(px, 1.95, -5.78)
		plaque.material_override = sign_mat
		chamber.add_child(plaque)

	for cz in [-7.25, -9.75, -12.25]:
		var mod := _scene_corridor.instantiate()
		mod.position = Vector3(0.0, 0.0, cz)
		chamber.add_child(mod)

	_add_box_solid(chamber, Vector3(0.0, -0.1, -10.0), Vector3(3.4, 0.2, 8.2), floor_mat)
	_add_box_solid(chamber, Vector3(0.0, 3.25, -10.0), Vector3(3.4, 0.2, 8.2), hull_mat)
	_add_box_solid(chamber, Vector3(-1.55, 1.6, -10.0), Vector3(0.3, 3.2, 8.2), painted_mat)
	_add_box_solid(chamber, Vector3(1.55, 1.6, -10.0), Vector3(0.3, 3.2, 8.2), painted_mat)

	var amber_mat := _make_psx_mat(preload("res://assets/textures/emissive_amber.png"), Vector2(1.0, 1.0), null, 0.3, 0.1)
	amber_mat.set_shader_parameter("emission_color", Color(0.95, 0.52, 0.14))
	amber_mat.set_shader_parameter("emission_energy", 1.3)
	for sw_path in ["ContainmentChamber/AirlockSwitch/SwitchBox", "ContainmentChamber/AirlockSwitchExt/SwitchBox"]:
		var sw_mesh := get_node_or_null(sw_path) as MeshInstance3D
		if sw_mesh:
			sw_mesh.material_override = amber_mat


func _build_bunker_overlook() -> void:
	var bunker := Node3D.new()
	bunker.name = "Vault04Facade"
	$ContainmentChamber.add_child(bunker)

	var concrete_mat := _make_psx_mat(_tex_concrete_dmg, Vector2(2.5, 1.5), _tex_concrete_dmg_n, 0.92, 0.05, Color.WHITE, 0.65)
	var hull_mat := _make_psx_mat(_tex_rusted, Vector2(2.0, 1.0), _tex_rusted_n, 0.7, 0.45, Color.WHITE, 0.35)

	_add_box_solid(bunker, Vector3(-3.3, 1.9, -14.5), Vector3(3.6, 4.2, 1.8), concrete_mat)
	_add_box_solid(bunker, Vector3(3.3, 1.9, -14.5), Vector3(3.6, 4.2, 1.8), concrete_mat)
	_add_box_solid(bunker, Vector3(0.0, 3.65, -14.5), Vector3(10.2, 1.0, 2.2), concrete_mat)
	_add_box_solid(bunker, Vector3(0.0, -0.8, -15.4), Vector3(7.6, 1.6, 3.0), concrete_mat)
	_add_box_solid(bunker, Vector3(-2.1, 1.4, -15.4), Vector3(0.55, 2.9, 1.6), hull_mat, Vector3(0, 0, 14))
	_add_box_solid(bunker, Vector3(2.1, 1.4, -15.4), Vector3(0.55, 2.9, 1.6), hull_mat, Vector3(0, 0, -14))

	for rx in [-2.15, 2.15]:
		var rail := _scene_railing.instantiate()
		rail.position = Vector3(rx, 0.0, -16.75)
		bunker.add_child(rail)

	var stairs := _scene_stairs.instantiate()
	stairs.position = Vector3(0.0, -1.78, -17.95)
	stairs.rotation_degrees.y = 180.0
	bunker.add_child(stairs)

	var ramp_body := StaticBody3D.new()
	ramp_body.position = Vector3(0.0, -0.92, -17.95)
	ramp_body.rotation_degrees.x = 34.5
	var r_col := CollisionShape3D.new()
	var r_sh := BoxShape3D.new()
	r_sh.size = Vector3(1.5, 0.25, 3.0)
	r_col.shape = r_sh
	ramp_body.add_child(r_col)
	bunker.add_child(ramp_body)


func _trail_center_x(z: float) -> float:
	return sin(maxf(0.0, -z - 16.0) * 0.085) * 2.4


func _stream_center_z(x: float) -> float:
	return -27.5 + sin(x * 0.14) * 2.4


func _terrain_height(x: float, z: float) -> float:
	if absf(x) < 7.5 and z > -14.2 and z < 6.8:
		return -0.55

	var trail_x := _trail_center_x(z)
	var dx_trail := absf(x - trail_x)

	var dx_bunk := maxf(0.0, absf(x) - 4.4)
	var dz_bunk := maxf(0.0, maxf(z - 6.8, -17.8 - z))
	var bunker_mask := clampf(Vector2(dx_bunk, dz_bunk).length() / 3.5, 0.0, 1.0)

	var warp_x := x + sin(z * 0.09) * 2.6 + cos(x * 0.05) * 1.4
	var warp_z := z + cos(x * 0.085) * 2.4
	var n_macro := sin(x * 0.065) * 1.4 + cos(z * 0.058) * 1.5
	var n_ridge := absf(sin((x * 0.11 + z * 0.07))) * 1.65
	var n_detail := sin(x * 0.24 - z * 0.19) * 0.35
	var crag := pow(1.0 - absf(sin(warp_x * 0.13 + warp_z * 0.09)), 2.2) * 2.4 + absf(sin(warp_x * 0.27 - warp_z * 0.21)) * 0.85

	var cliff_l_base := maxf(0.0, (-x - 14.5) * 0.48) + pow(maxf(0.0, (-x - 24.0) * 0.16), 1.65)
	var cliff_l := cliff_l_base + (crag * 0.95 + sin(floor(cliff_l_base * 0.38) * 1.7) * 0.65) * clampf(cliff_l_base / 3.5, 0.0, 1.0)
	var cliff_r_base := maxf(0.0, (x - 16.0) * 0.44) + pow(maxf(0.0, (x - 26.0) * 0.15), 1.65)
	var cliff_r := cliff_r_base + (crag * 0.90 + cos(floor(cliff_r_base * 0.35) * 1.9) * 0.65) * clampf(cliff_r_base / 3.5, 0.0, 1.0)

	var sz := _stream_center_z(x)
	var dz_stream := absf(z - sz)

	var trail_flatten := exp(-(dx_trail * dx_trail) / 10.5) if (z < -17.5 and z > -48.0) else 0.0
	var rear_hill := maxf(0.0, (z - 6.8) * 0.55)
	var ridge_dist := maxf(0.0, (-z - 64.0) * 0.42)
	var ridge_horizon := ridge_dist * (0.62 + 0.38 * sin(warp_x * 0.08 + 0.6)) + crag * 1.6 * clampf(ridge_dist / 4.0, 0.0, 1.0)
	var valley_drop := -1.85

	var h := valley_drop + n_macro + n_ridge * (1.0 - trail_flatten * 0.75) + n_detail + cliff_l + cliff_r + rear_hill + ridge_horizon

	# Sculpt a continuous, bank-contained stream channel so water NEVER floats above dipping ground:
	if dz_stream < 7.6 and absf(x) < 25.0:
		var x_fade := 1.0 - smoothstep(18.0, 25.0, absf(x))
		var bank_profile := WATER_Y - 0.92 + 1.50 * smoothstep(0.6, 3.8, dz_stream) # bed -3.27m -> water edge 2.85m -> bank -1.77m
		var channel_t := (1.0 - smoothstep(3.4, 7.6, dz_stream)) * x_fade
		var safe_target := maxf(bank_profile, h) if dz_stream > 3.15 else bank_profile
		h = lerpf(h, safe_target, channel_t)
	var d_haven := Vector2(x - 18.5, z + 51.0).length()
	if d_haven < 13.0:
		var t_haven := 1.0 - smoothstep(7.2, 13.0, d_haven)
		h = lerpf(h, -0.35, t_haven)
	var d_obs := Vector2(x + 10.5, z + 72.0).length()
	if d_obs < 12.0:
		var t_obs := 1.0 - smoothstep(7.0, 12.0, d_obs)
		h = lerpf(h, 2.85, t_obs)
	if z > -22.0 and z < -17.5 and absf(x) < 4.5:
		h = lerpf(-1.68, h, clampf((-18.5 - z) / 3.5, 0.0, 1.0))
	if z > -18.0 and z < 7.5 and absf(x) < 8.5:
		h = lerpf(-0.65, h, bunker_mask)
	# Feather only the outer ridges. Keep chapter landmarks and water unchanged.
	var edge: float = maxf(absf(x), -z - 95)
	var blend: float = smoothstep(54, 105, edge)
	blend = maxf(blend, smoothstep(6.8, 10, z))
	# A saddle alongside the Halo gives the basin a walkable northern exit.
	var pass_weight: float = (1.0 - smoothstep(4, 16, absf(x - 2))) * smoothstep(76, 115, -z)
	h = lerpf(h, 5.0 + sin(z * 0.08), pass_weight)
	return lerpf(h, WorldAtlas.sample(Vector2(x,z)), blend) if blend > 0 else h


func _build_overgrowth_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_SUBDIV)
	var z_center := -TERRAIN_SIZE * 0.5 + 10.0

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
				cols.append(_terrain_splat_weights(p))

			st.set_color(cols[0]); st.set_uv(Vector2(gx, gz)); st.add_vertex(pts[0])
			st.set_color(cols[1]); st.set_uv(Vector2(gx + 1, gz)); st.add_vertex(pts[1])
			st.set_color(cols[3]); st.set_uv(Vector2(gx + 1, gz + 1)); st.add_vertex(pts[3])

			st.set_color(cols[0]); st.set_uv(Vector2(gx, gz)); st.add_vertex(pts[0])
			st.set_color(cols[3]); st.set_uv(Vector2(gx + 1, gz + 1)); st.add_vertex(pts[3])
			st.set_color(cols[2]); st.set_uv(Vector2(gx, gz + 1)); st.add_vertex(pts[2])

	st.generate_normals()
	var mesh := st.commit()
	terrain_mesh_inst.mesh = mesh

	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = _terrain_shader
	_terrain_mat.set_shader_parameter("tex_moss", _tex_moss)
	_terrain_mat.set_shader_parameter("tex_moss_n", _tex_moss_n)
	_terrain_mat.set_shader_parameter("tex_soil", _tex_soil)
	_terrain_mat.set_shader_parameter("tex_soil_n", _tex_soil_n)
	_terrain_mat.set_shader_parameter("tex_gravel", _tex_gravel)
	_terrain_mat.set_shader_parameter("tex_gravel_n", _tex_gravel_n)
	_terrain_mat.set_shader_parameter("tex_rock", _tex_rock)
	_terrain_mat.set_shader_parameter("tex_rock_n", _tex_rock_n)
	_terrain_mat.set_shader_parameter("tex_detail_n", _tex_detail_n)
	terrain_mesh_inst.material_override = _terrain_mat
	terrain_col.shape = mesh.create_trimesh_shape()


func _terrain_splat_weights(p: Vector3) -> Color:
	var trail_dx := absf(p.x - _trail_center_x(p.z))
	var r_trail := clampf(1.0 - (trail_dx / 3.2), 0.0, 1.0) if (p.z < -17.5 and p.z > -48.0) else 0.0
	var g_soil := clampf((absf(p.x) - 7.5) / 8.0, 0.0, 0.85)
	var dz_stream := absf(p.z - _stream_center_z(p.x))
	var b_mud := clampf(1.0 - (dz_stream / 4.2), 0.0, 1.0) if (p.z < -20.0 and p.z > -36.0) else 0.0
	return Color(r_trail, g_soil, b_mud, 1.0)


func _build_water_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_x := 44
	var segs_z := 8
	var half_w := 3.10
	for ix in range(segs_x):
		var x0 := -21.0 + (ix / float(segs_x)) * 42.0
		var x1 := -21.0 + ((ix + 1) / float(segs_x)) * 42.0
		var zc0 := _stream_center_z(x0)
		var zc1 := _stream_center_z(x1)
		for iz in range(segs_z):
			var f0 := -1.0 + 2.0 * (iz / float(segs_z))
			var f1 := -1.0 + 2.0 * ((iz + 1) / float(segs_z))
			var p00 := Vector3(x0, WATER_Y, zc0 + f0 * half_w)
			var p01 := Vector3(x0, WATER_Y, zc0 + f1 * half_w)
			var p10 := Vector3(x1, WATER_Y, zc1 + f0 * half_w)
			var p11 := Vector3(x1, WATER_Y, zc1 + f1 * half_w)
			st.set_uv(Vector2(p00.x * 0.18, p00.z * 0.18)); st.add_vertex(p00)
			st.set_uv(Vector2(p10.x * 0.18, p10.z * 0.18)); st.add_vertex(p10)
			st.set_uv(Vector2(p11.x * 0.18, p11.z * 0.18)); st.add_vertex(p11)
			st.set_uv(Vector2(p00.x * 0.18, p00.z * 0.18)); st.add_vertex(p00)
			st.set_uv(Vector2(p11.x * 0.18, p11.z * 0.18)); st.add_vertex(p11)
			st.set_uv(Vector2(p01.x * 0.18, p01.z * 0.18)); st.add_vertex(p01)
	st.generate_normals()
	water_mesh_inst.mesh = st.commit()
	var wmat := ShaderMaterial.new()
	wmat.shader = _water_shader
	wmat.set_shader_parameter("water_normal_tex", _tex_water_n)
	water_mesh_inst.material_override = wmat
	water_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_stone_pathway() -> void:
	var slab_mat := _make_psx_mat(_tex_stone_path, Vector2(1.0, 1.0), _tex_stone_path_n, 0.88, 0.05, Color.WHITE, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9002
	for i in range(15):
		var pz := -19.2 - i * 1.45
		if pz < -25.6 and pz > -29.4:
			continue
		var px := _trail_center_x(pz) + rng.randf_range(-0.3, 0.3)
		var py := _terrain_height(px, pz) + 0.02
		if py < WATER_Y + 0.22:
			continue
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(1.4, 2.0), 0.10, rng.randf_range(1.0, 1.35))
		slab.mesh = bm
		slab.position = Vector3(px, py, pz)
		slab.rotation = Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.04, 0.04))
		slab.material_override = slab_mat
		props_root.add_child(slab)


func _populate_overgrowth_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612

	_spawn_prop(_scene_relay_unit, Vector3(-2.6, 0.0, -21.5), deg_to_rad(24.0), Vector3.ONE, Vector3(0.85, 1.5, 0.85))
	_spawn_prop(_scene_crate, Vector3(3.0, 0.0, -20.5), deg_to_rad(-28.0), Vector3.ONE, Vector3(1.0, 0.8, 0.8))

	var bx_bridge := _trail_center_x(-27.5)
	var bridge_node := Node3D.new()
	bridge_node.position = Vector3(bx_bridge, WATER_Y + 0.28, -27.5)
	bridge_node.rotation_degrees.y = -6.0
	bridge_node.add_child(_scene_bridge.instantiate())
	var b_body := StaticBody3D.new()
	var b_col := CollisionShape3D.new()
	var b_sh := BoxShape3D.new()
	b_sh.size = Vector3(1.75, 0.28, 3.8)
	b_col.shape = b_sh
	b_col.position.y = 0.18
	b_body.add_child(b_col)
	bridge_node.add_child(b_body)
	props_root.add_child(bridge_node)

	var ax := _trail_center_x(-33.5)
	_spawn_prop(_scene_arch, Vector3(ax, 0.0, -33.5), deg_to_rad(-8.0), Vector3.ONE, Vector3(5.6, 4.2, 1.3), false)
	_spawn_box_collider(Vector3(ax - 2.2, 0.0, -33.5), Vector3(1.1, 4.0, 1.3))
	_spawn_box_collider(Vector3(ax + 2.2, 0.0, -33.5), Vector3(1.1, 4.0, 1.3))

	_spawn_prop(_scene_monolith, Vector3(0.0, 0.0, -42.0), deg_to_rad(14.0), Vector3.ONE * 1.15, Vector3(2.2, 5.8, 2.2))
	_artifact_node = _spawn_prop(_scene_artifact, Vector3(2.4, 0.0, -41.5), deg_to_rad(-25.0), Vector3.ONE, Vector3(0.9, 1.4, 0.9))

	var camp_y := _terrain_height(9.5, -47.5)
	var concrete_mat := _make_psx_mat(_tex_concrete_dmg, Vector2(1.5, 1.5), _tex_concrete_dmg_n, 0.92, 0.05, Color.WHITE, 0.65)
	var pad := _add_box_solid(props_root, Vector3(9.5, camp_y - 0.3, -47.5), Vector3(4.6, 0.9, 4.2), concrete_mat)
	pad.name = "ObservationPad"
	_spawn_prop(_scene_generator, Vector3(10.7, 0.0, -46.4), deg_to_rad(-120.0), Vector3.ONE, Vector3(1.8, 1.4, 1.1))
	_spawn_prop(_scene_terminal, Vector3(8.4, 0.0, -47.8), deg_to_rad(28.0), Vector3.ONE, Vector3(0.9, 1.4, 0.7))
	_spawn_prop(_scene_chair, Vector3(8.6, 0.0, -46.8), deg_to_rad(165.0), Vector3.ONE, Vector3(0.6, 0.9, 0.6))
	_spawn_prop(_scene_railing, Vector3(9.5, 0.0, -49.4), 0.0, Vector3.ONE, Vector3(2.4, 1.0, 0.2))

	_spawn_prop(_scene_pylon, Vector3(20.0, 0.0, -64.0), deg_to_rad(-24.0), Vector3.ONE * 1.25, Vector3(2.4, 15.0, 2.4))

	var mega_pos := Vector3(-16.0, _terrain_height(-16.0, -112.0) - 2.0, -112.0)
	var mega := _scene_mega.instantiate()
	mega.position = mega_pos
	mega.rotation_degrees.y = 14.0
	props_root.add_child(mega)

	_mega_ring_node = _scene_mega_ring.instantiate()
	_mega_ring_node.position = mega_pos + Vector3(0.0, 46.0, 0.0)
	_mega_ring_node.rotation_degrees.y = 14.0
	props_root.add_child(_mega_ring_node)

	for cs in [
		Vector3(-18.5, 0.0, -22.0), Vector3(-22.0, 0.0, -36.0), Vector3(-20.0, 0.0, -52.0),
		Vector3(19.0, 0.0, -24.0), Vector3(23.0, 0.0, -40.0), Vector3(26.5, 0.0, -56.0),
		Vector3(-18.0, 0.0, -72.0), Vector3(15.0, 0.0, -78.0), Vector3(-26.0, 0.0, -84.0),
	]:
		var sc := rng.randf_range(1.15, 1.75)
		_spawn_prop(_scene_cliff, cs, rng.randf_range(0.0, TAU), Vector3.ONE * sc, Vector3(5.0 * sc, 4.0 * sc, 4.0 * sc))

	for cl_spec in [
		[Vector3(14.8, 0.0, -25.0), -0.45, 1.15],
		[Vector3(17.2, 0.0, -34.0), -0.85, 1.30],
		[Vector3(26.2, 0.0, -49.5), -0.55, 1.40],
		[Vector3(-15.5, 0.0, -28.0), 0.70, 1.20],
		[Vector3(-17.8, 0.0, -42.0), 0.95, 1.35],
		[mega_pos + Vector3(-8.5, 0.0, 6.0), 0.40, 1.65],
		[mega_pos + Vector3(8.5, 0.0, 4.5), -0.35, 1.60],
	]:
		var cpos: Vector3 = cl_spec[0]
		var crot: float = cl_spec[1]
		var csc: float = cl_spec[2]
		_spawn_prop(_scene_cliff_ledge, cpos, crot, Vector3.ONE * csc, Vector3(4.2 * csc, 3.6 * csc, 3.4 * csc))

	for snag_pos in [Vector3(-9.2, 0.0, -34.2), Vector3(7.2, 0.0, -38.5), Vector3(-11.5, 0.0, -60.0)]:
		_spawn_prop(_scene_snag, snag_pos, rng.randf_range(0.0, TAU), Vector3.ONE * rng.randf_range(0.95, 1.25), Vector3(0.5, 4.0, 0.5))

	for log_pos in [Vector3(5.6, 0.0, -24.5), Vector3(-6.2, 0.0, -40.5)]:
		_spawn_prop(_scene_log, log_pos, rng.randf_range(0.3, 1.9), Vector3.ONE, Vector3(4.0, 0.6, 0.6))
		_spawn_prop(_scene_mush, log_pos + Vector3(0.5, 0.0, 0.4), rng.randf_range(0.0, TAU), Vector3.ONE * 1.4, Vector3.ZERO, false)

	for root_pos in [Vector3(-4.8, 0.0, -23.0), Vector3(4.9, 0.0, -32.0)]:
		_spawn_prop(_scene_roots, root_pos, rng.randf_range(0.0, TAU), Vector3.ONE, Vector3.ZERO, false)

	for bp in [
		Vector3(-5.2, 0.0, -21.8), Vector3(5.8, 0.0, -22.8), Vector3(-5.6, 0.0, -28.0),
		Vector3(5.4, 0.0, -28.2), Vector3(-6.4, 0.0, -37.0), Vector3(6.8, 0.0, -35.5),
		Vector3(4.6, 0.0, -45.0), Vector3(-7.2, 0.0, -48.5),
	]:
		var b_scene := _scene_crag if rng.randf() < 0.72 else _scene_boulder_a
		var bs := rng.randf_range(0.75, 1.08)
		_spawn_prop(b_scene, bp, rng.randf_range(0.0, TAU), Vector3.ONE * bs, Vector3(1.8 * bs, 1.1 * bs, 1.6 * bs))


func _build_gi_occluders_and_fog_volumes() -> void:
	# 1. Native ReflectionProbes for metallic floors, water, and ancient alloy
	var int_probe := ReflectionProbe.new()
	int_probe.position = Vector3(-1.0, 1.8, -3.5)
	int_probe.size = Vector3(14.0, 5.2, 22.0)
	int_probe.interior = true
	int_probe.intensity = 0.75
	int_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	int_probe.ambient_color = Color(0.14, 0.19, 0.20)
	int_probe.ambient_color_energy = 0.72
	$ContainmentChamber.add_child(int_probe)

	var ext_probe := ReflectionProbe.new()
	ext_probe.position = Vector3(0.0, 4.0, -34.0)
	ext_probe.size = Vector3(72.0, 26.0, 72.0)
	ext_probe.interior = false
	ext_probe.intensity = 0.75
	$OvergrowthExterior.add_child(ext_probe)

	# 2. Native OccluderInstance3D around Chamber 04 to cull exterior trees while indoors
	var occ := OccluderInstance3D.new()
	var box_occ := BoxOccluder3D.new()
	box_occ.size = Vector3(10.0, 4.2, 0.8)
	occ.occluder = box_occ
	occ.position = Vector3(0.0, 2.0, 6.2)
	$ContainmentChamber.add_child(occ)

	# 3. Localized FogVolumes (stream ground mist & sunken clearing mist)
	for fv_spec in [
		[Vector3(0.0, WATER_Y + 0.55, -27.5), Vector3(28.0, 1.8, 9.0), 0.14],
		[Vector3(-7.0, -0.8, -40.0), Vector3(14.0, 2.2, 14.0), 0.10],
	]:
		var fv := FogVolume.new()
		fv.position = fv_spec[0]
		fv.size = fv_spec[1]
		var fm := FogMaterial.new()
		fm.density = fv_spec[2]
		fm.albedo = Color(0.62, 0.70, 0.66)
		fm.edge_fade = 0.45
		fv.material = fm
		$OvergrowthExterior.add_child(fv)


func _build_decals() -> void:
	# Native Godot 4 Decals for oil/scorch grime & moss weathering
	var decal_specs := [
		[$ContainmentChamber, Vector3(-5.9, 0.15, -1.2), Vector3(2.8, 0.5, 2.4), _tex_decal_oil, 0.78],
		[$ContainmentChamber, Vector3(3.3, 0.15, 4.1), Vector3(2.2, 0.5, 2.2), _tex_decal_oil, 0.68],
		[$ContainmentChamber, Vector3(-2.7, 0.15, -3.2), Vector3(1.8, 0.5, 1.8), _tex_decal_oil, 0.55],
		[$ContainmentChamber, Vector3(0.0, 0.15, -15.4), Vector3(4.2, 0.8, 3.0), _tex_decal_moss, 0.72],
		[$OvergrowthExterior, Vector3(9.5, _terrain_height(9.5, -47.5) + 0.25, -47.5), Vector3(4.4, 1.2, 4.0), _tex_decal_moss, 0.80],
	]
	for ds in decal_specs:
		var dec := Decal.new()
		dec.position = ds[1]
		dec.size = ds[2]
		dec.texture_albedo = ds[3]
		dec.albedo_mix = ds[4]
		dec.modulate = Color(1.0, 1.0, 1.0, 0.85)
		ds[0].add_child(dec)


func _build_ambient_vfx() -> void:
	# 1. Depth-faded golden pollen & dust motes across the valley
	var pollen := GPUParticles3D.new()
	pollen.position = Vector3(0.0, 0.2, -34.0)
	pollen.amount = 140
	pollen.lifetime = 8.0
	pollen.visibility_aabb = AABB(Vector3(-26, -5, -26), Vector3(52, 14, 52))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24.0, 4.2, 24.0)
	pm.direction = Vector3(0.4, 0.12, 0.2)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.65
	pm.gravity = Vector3(0.0, -0.02, 0.0)
	pollen.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.95, 0.90, 0.68, 0.58)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.proximity_fade_enabled = true
	pmat.proximity_fade_distance = 0.6
	qm.material = pmat
	pollen.draw_pass_1 = qm
	$OvergrowthExterior.add_child(pollen)

	# 2. Drifting autumn/forest leaves under canopies
	var leaves := GPUParticles3D.new()
	leaves.position = Vector3(0.0, 5.2, -32.0)
	leaves.amount = 48
	leaves.lifetime = 7.5
	leaves.visibility_aabb = AABB(Vector3(-24, -8, -24), Vector3(48, 12, 48))
	var lm := ParticleProcessMaterial.new()
	lm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lm.emission_box_extents = Vector3(20.0, 1.5, 20.0)
	lm.direction = Vector3(0.5, -0.4, 0.25)
	lm.spread = 45.0
	lm.initial_velocity_min = 0.35
	lm.initial_velocity_max = 0.85
	lm.gravity = Vector3(0.0, -0.25, 0.0)
	lm.angular_velocity_min = -45.0
	lm.angular_velocity_max = 45.0
	leaves.process_material = lm
	var lqm := QuadMesh.new()
	lqm.size = Vector2(0.11, 0.07)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.55, 0.58, 0.28, 0.82)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lmat.proximity_fade_enabled = true
	lmat.proximity_fade_distance = 0.4
	lqm.material = lmat
	leaves.draw_pass_1 = lqm
	$OvergrowthExterior.add_child(leaves)

	# 3. Chamber 04 broken pipe steam puff (depth-faded)
	var steam := GPUParticles3D.new()
	steam.position = Vector3(-3.95, 1.9, -5.35)
	steam.amount = 28
	steam.lifetime = 2.2
	var sm := ParticleProcessMaterial.new()
	sm.direction = Vector3(0.7, 0.2, 0.4)
	sm.spread = 22.0
	sm.initial_velocity_min = 0.55
	sm.initial_velocity_max = 1.05
	sm.gravity = Vector3(0.0, 0.15, 0.0)
	steam.process_material = sm
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.45, 0.45)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.74, 0.82, 0.82, 0.16)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.proximity_fade_enabled = true
	smat.proximity_fade_distance = 0.8
	sqm.material = smat
	steam.draw_pass_1 = sqm
	$ContainmentChamber.add_child(steam)

	# 4. Soft Fresnel-faded canopy god-ray sunbeam shafts in the clearing
	var ray_root := Node3D.new()
	ray_root.name = "GodRays"
	$OvergrowthExterior.add_child(ray_root)
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = preload("res://shaders/godray_soft.gdshader")
	ray_mat.set_shader_parameter("ray_color", Color(1.0, 0.86, 0.58))
	ray_mat.set_shader_parameter("ray_intensity", 0.075)

	for ray_pos in [Vector3(-2.5, 4.5, -24.0), Vector3(3.0, 4.8, -36.0), Vector3(-1.5, 5.2, -43.0)]:
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6
		cm.bottom_radius = 3.8
		cm.height = 16.0
		cm.radial_segments = 14
		cyl.mesh = cm
		cyl.position = ray_pos
		cyl.rotation_degrees = Vector3(24.0, 0.0, -32.0)
		cyl.material_override = ray_mat
		cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray_root.add_child(cyl)
	atmosphere.set_god_rays(ray_root)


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
	var y := _terrain_height(pos_xz.x, pos_xz.z) - 0.06
	var node := Node3D.new()
	node.position = Vector3(pos_xz.x, y, pos_xz.z)
	node.rotation.y = rot_y

	var visual := scene_res.instantiate()
	visual.scale = sc
	if not with_collider and box_size == Vector3.ZERO:
		for child in visual.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 56.0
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
	var toggle_airlock := func(actor: Node3D) -> void:
		if not airlock_door:
			return
		var inv: InventoryComponent = actor.get_node_or_null("Inventory") as InventoryComponent if actor else null
		if not airlock_door.is_open and not bool(GameState.get_flag("airlock_powered", false)):
			if inv and inv.has_item("vault_power_fuse", 1):
				inv.remove_item("vault_power_fuse", 1)
				GameState.set_flag("airlock_powered", true)
				GameState.record_toast("Auxiliary Power Fuse installed — Airlock Override active!")
			else:
				GameState.record_toast("AIRLOCK UNPOWERED: Recover the Auxiliary Power Fuse in the observation alcove.")
				return
		airlock_door.toggle()
		if airlock_door.is_open:
			QuestManager.report_event("interact", "airlock_open", 1)
		var label := "[E] Close Airlock" if airlock_door.is_open else "[E] Open Airlock"
		if airlock_switch:
			airlock_switch.prompt_text = label
		if ext_switch:
			ext_switch.prompt_text = label

	if player and player.inventory:
		player.inventory.inventory_changed.connect(func() -> void:
			if player.inventory.has_item("vault_power_fuse", 1):
				QuestManager.report_event("collect", "vault_power_fuse", 1)
			if player.inventory.has_item("echo_cipher_core", 1):
				QuestManager.report_event("collect", "echo_cipher_core", 1)
			var bio_cnt := player.inventory.get_count("bio_sample")
			if bio_cnt > 0:
				QuestManager.report_event("collect", "bio_sample", bio_cnt)
		)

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
				"RESONANCE DETECTED: PROJECT GENESIS SUB-NODE 04.\nPOWER ROUTING: INCOMPLETE.\nBEYOND THE TREELINE, THE ATMOSPHERIC RING CONTINUES ITS SLOW CYCLE."
			)
		)


func _setup_audio() -> void:
	chamber_ambience.stream = preload("res://assets/audio/ambience_chamber.wav")
	wind_ambience.stream = preload("res://assets/audio/ambience_wind.wav")
	if AudioServer.get_bus_index("Ambient") >= 0:
		chamber_ambience.bus = "Ambient"
		wind_ambience.bus = "Ambient"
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
