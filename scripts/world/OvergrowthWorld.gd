class_name OvergrowthWorld
extends Node3D
## Constructs Containment Chamber 04 and the Overgrowth Threshold test slice.

const TERRAIN_SIZE := 140.0
const TERRAIN_SUBDIV := 56

@onready var terrain_mesh_inst: MeshInstance3D = $OvergrowthExterior/TerrainMesh
@onready var terrain_col: CollisionShape3D = $OvergrowthExterior/TerrainBody/CollisionShape3D
@onready var props_root: Node3D = $OvergrowthExterior/Props
@onready var airlock_door: SlidingBlastDoor = $ContainmentChamber/SlidingBlastDoor
@onready var airlock_switch: Interactable = $ContainmentChamber/AirlockSwitch/Interactable
@onready var chamber_ambience: AudioStreamPlayer = $ChamberAmbience
@onready var wind_ambience: AudioStreamPlayer = $WindAmbience
@onready var player: PlayerController = $Player

var _psx_shader: Shader = preload("res://shaders/psx_surface.gdshader")
var _tex_moss: Texture2D = preload("res://assets/textures/moss_ground.png")
var _tex_concrete: Texture2D = preload("res://assets/textures/concrete_wall.png")
var _tex_metal: Texture2D = preload("res://assets/textures/metal_floor.png")
var _tex_cyan: Texture2D = preload("res://assets/textures/emissive_cyan.png")
var _tex_amber: Texture2D = preload("res://assets/textures/emissive_amber.png")

var _scene_pod: PackedScene = preload("res://assets/models/stasis_pod.glb")
var _scene_terminal: PackedScene = preload("res://assets/models/terminal_console.glb")
var _scene_monolith: PackedScene = preload("res://assets/models/monolith_pillar.glb")
var _scene_pine: PackedScene = preload("res://assets/models/pine_tree.glb")
var _scene_boulder: PackedScene = preload("res://assets/models/boulder_cluster.glb")
var _scene_pylon: PackedScene = preload("res://assets/models/relay_pylon.glb")
var _scene_crate: PackedScene = preload("res://assets/models/crate_supply.glb")
var _scene_relay_unit: PackedScene = preload("res://assets/models/beacon_relay_unit.glb")

var _psx_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	_build_chamber_interior()
	_build_overgrowth_terrain()
	_populate_overgrowth_props()
	_wire_interactions()
	_setup_audio()
	SettingsManager.settings_changed.connect(_sync_vertex_snap)
	_sync_vertex_snap()


func _make_psx_mat(tex: Texture2D, uv_scale: Vector2, roughness: float = 0.85, metallic: float = 0.08, emissive_col: Color = Color.BLACK, emissive_energy: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _psx_shader
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("roughness_val", roughness)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("emission_color", emissive_col)
	mat.set_shader_parameter("emission_energy", emissive_energy)
	_psx_materials.append(mat)
	return mat


func _sync_vertex_snap() -> void:
	var snap_res := 160.0 if SettingsManager.vertex_snap_enabled else 0.0
	for mat in _psx_materials:
		mat.set_shader_parameter("vertex_snap_res", snap_res)


func _build_chamber_interior() -> void:
	var chamber := $ContainmentChamber
	var wall_mat := _make_psx_mat(_tex_concrete, Vector2(3.0, 2.0), 0.9, 0.05)
	var floor_mat := _make_psx_mat(_tex_metal, Vector2(6.0, 8.0), 0.55, 0.45)
	var cyan_mat := _make_psx_mat(_tex_cyan, Vector2(1.0, 1.0), 0.2, 0.1, Color(0.2, 0.92, 0.82), 2.4)
	var amber_mat := _make_psx_mat(_tex_amber, Vector2(1.0, 1.0), 0.2, 0.1, Color(1.0, 0.56, 0.16), 2.0)

	# Apply crisp retro materials to chamber geometry boxes
	for child in chamber.get_children():
		if child is MeshInstance3D:
			var n := child.name
			if n.contains("Floor") or n.contains("Ceiling"):
				child.material_override = floor_mat
			elif n.contains("StripCyan"):
				child.material_override = cyan_mat
			elif n.contains("StripAmber"):
				child.material_override = amber_mat
			else:
				child.material_override = wall_mat

	# Place Stasis Pod (player wakes up beside it)
	var pod := _scene_pod.instantiate()
	pod.position = Vector3(0.0, 0.0, 3.6)
	chamber.add_child(pod)

	# Place Supply Crates inside chamber
	var crate1 := _scene_crate.instantiate()
	crate1.position = Vector3(-3.3, 0.0, 2.2)
	crate1.rotation.y = deg_to_rad(18.0)
	chamber.add_child(crate1)

	var crate2 := _scene_crate.instantiate()
	crate2.position = Vector3(-3.4, 0.0, 1.2)
	crate2.rotation.y = deg_to_rad(-8.0)
	chamber.add_child(crate2)

	# Place Terminal mesh onto DataTerminal node
	var term_node := $ContainmentChamber/DataTerminal
	var term_mesh := _scene_terminal.instantiate()
	term_node.add_child(term_mesh)

	var switch_box := $ContainmentChamber/AirlockSwitch/SwitchBox as MeshInstance3D
	if switch_box:
		switch_box.material_override = amber_mat
	var ext_switch_box := $ContainmentChamber/AirlockSwitchExt/SwitchBox as MeshInstance3D
	if ext_switch_box:
		ext_switch_box.material_override = amber_mat


func _terrain_height(x: float, z: float) -> float:
	# Flat apron right outside the airlock (z around -6..-14, |x| < 5)
	var dist_from_exit := Vector2(x, z + 8.0).length()
	var flatten := clampf((dist_from_exit - 4.5) / 8.0, 0.0, 1.0)
	# Gentle rolling hills + bowl ridge beyond z < -45
	var h := sin(x * 0.075) * 1.4 + cos(z * 0.065) * 1.5 + sin((x + z) * 0.14) * 0.55
	var ridge := maxf(0.0, (-z - 38.0) * 0.16) + maxf(0.0, (absf(x) - 36.0) * 0.18)
	return (h + ridge) * flatten - 0.04


func _build_overgrowth_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_SUBDIV)
	var z_center := -TERRAIN_SIZE * 0.5 - 5.5

	for gz in range(TERRAIN_SUBDIV):
		for gx in range(TERRAIN_SUBDIV):
			var x0 := -half + gx * step
			var x1 := x0 + step
			var z0 := z_center - half + gz * step
			var z1 := z0 + step

			var p00 := Vector3(x0, _terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, _terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, _terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, _terrain_height(x1, z1), z1)

			var uv00 := Vector2(gx, gz)
			var uv10 := Vector2(gx + 1, gz)
			var uv01 := Vector2(gx, gz + 1)
			var uv11 := Vector2(gx + 1, gz + 1)

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var mesh := st.commit()
	terrain_mesh_inst.mesh = mesh
	terrain_mesh_inst.material_override = _make_psx_mat(_tex_moss, Vector2(0.55, 0.55), 0.94, 0.02)
	terrain_col.shape = mesh.create_trimesh_shape()


func _populate_overgrowth_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604

	# Landmark 1: Genesis Monolith directly visible along the vista path
	_spawn_prop(_scene_monolith, Vector3(0.0, 0.0, -26.0), 0.0, Vector3.ONE * 1.15, Vector3(1.8, 5.5, 1.8))

	# Landmark 2: Distant Relay Pylon towering above the treeline
	_spawn_prop(_scene_pylon, Vector3(18.0, 0.0, -56.0), deg_to_rad(-22.0), Vector3.ONE * 1.25, Vector3(2.4, 14.0, 2.4))

	# Secondary Monolith tilted slightly in ruins
	var ruined_mono := _spawn_prop(_scene_monolith, Vector3(-16.0, 0.0, -34.0), deg_to_rad(32.0), Vector3.ONE * 0.9, Vector3(1.5, 4.5, 1.5))
	ruined_mono.rotation.z = deg_to_rad(9.0)

	# Exterior Supply Crates & Sculta Relay Unit near Vault 04 exit
	_spawn_prop(_scene_crate, Vector3(3.4, 0.0, -10.5), deg_to_rad(-25.0), Vector3.ONE, Vector3(1.0, 0.8, 0.8))
	_spawn_prop(_scene_relay_unit, Vector3(-2.6, 0.0, -11.8), deg_to_rad(15.0), Vector3.ONE, Vector3(0.85, 1.5, 0.85))

	# Pine forest ring framing the clearing
	for i in range(44):
		var px := rng.randf_range(-46.0, 46.0)
		var pz := rng.randf_range(-62.0, -10.0)
		# Keep immediate airlock exit and central sightline open
		if absf(px) < 5.5 and pz > -30.0:
			continue
		if Vector2(px - 18.0, pz + 56.0).length() < 5.0:
			continue
		var s := rng.randf_range(0.85, 1.45)
		_spawn_prop(_scene_pine, Vector3(px, 0.0, pz), rng.randf_range(0.0, TAU), Vector3.ONE * s, Vector3(0.7 * s, 4.5 * s, 0.7 * s))

	# Mossy boulder clusters
	for j in range(18):
		var bx := rng.randf_range(-38.0, 38.0)
		var bz := rng.randf_range(-52.0, -11.0)
		if absf(bx) < 3.5 and pz_clear(bz):
			continue
		var bs := rng.randf_range(0.8, 1.6)
		_spawn_prop(_scene_boulder, Vector3(bx, 0.0, bz), rng.randf_range(0.0, TAU), Vector3.ONE * bs, Vector3(1.9 * bs, 1.1 * bs, 1.7 * bs))


func pz_clear(bz: float) -> bool:
	return bz > -20.0


func _spawn_prop(scene_res: PackedScene, pos_xz: Vector3, rot_y: float, sc: Vector3, box_size: Vector3) -> Node3D:
	var y := _terrain_height(pos_xz.x, pos_xz.z) - 0.08
	var node := Node3D.new()
	node.position = Vector3(pos_xz.x, y, pos_xz.z)
	node.rotation.y = rot_y

	var visual := scene_res.instantiate()
	visual.scale = sc
	node.add_child(visual)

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
