class_name ItemIconGenerator
extends RefCounted
## Renders standardized isometric studio item thumbnails from actual Sculta 3D models & item geometries.

static var _cache: Dictionary = {}
static var _warmed: bool = false
static var _warming: bool = false
static var _pending_callbacks: Array[Callable] = []


static func get_icon(tree: SceneTree, item_id: String) -> Texture2D:
	if _cache.has(item_id):
		return _cache[item_id] as Texture2D
	if tree and tree.root and not _warming:
		warm_all_async(tree)
	return _make_fallback_badge(item_id)


static func is_cached(item_id: String) -> bool:
	return _cache.has(item_id)


static func warm_all_async(tree: SceneTree, on_done: Callable = Callable()) -> void:
	# The headless dummy renderer cannot read viewport textures.
	if _warmed or DisplayServer.get_name() == "headless":
		if on_done.is_valid():
			on_done.call()
		return
	if on_done.is_valid():
		_pending_callbacks.append(on_done)
	if _warming or not tree or not tree.root:
		return
	_warming = true

	var ids := ItemDatabase.get_all_ids()
	var viewports: Array[SubViewport] = []
	var vp_ids: Array[String] = []

	for item_id in ids:
		if _cache.has(item_id):
			continue
		var vp := _build_item_studio_viewport(item_id)
		tree.root.add_child(vp)
		viewports.append(vp)
		vp_ids.append(item_id)

	if not viewports.is_empty():
		await tree.process_frame
		await tree.process_frame
		for idx in range(viewports.size()):
			var vp := viewports[idx]
			var iid := vp_ids[idx]
			if is_instance_valid(vp):
				var tex_vp := vp.get_texture()
				if tex_vp:
					var img := tex_vp.get_image()
					if img and not img.is_empty():
						_cache[iid] = ImageTexture.create_from_image(img)
				vp.queue_free()

	_warmed = true
	_warming = false
	var cbs := _pending_callbacks.duplicate()
	_pending_callbacks.clear()
	for cb in cbs:
		if cb.is_valid():
			cb.call()


static func _build_item_studio_viewport(item_id: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.own_world_3d = true

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.095, 0.132, 0.114, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.50, 0.46)
	env.ambient_light_energy = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-36.0, -34.0, 0.0)
	key.light_energy = 2.1
	key.light_color = Color(0.96, 0.99, 0.97)
	vp.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-16.0, 128.0, 0.0)
	fill.light_energy = 1.25
	fill.light_color = Color(0.76, 0.89, 0.85)
	vp.add_child(fill)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.1, 0.85, -0.9)
	rim.light_color = GenesisTheme.COL_TEAL
	rim.light_energy = 1.65
	vp.add_child(rim)

	var subject := _create_item_mesh(item_id)
	vp.add_child(subject)
	_center_and_fit(subject, 0.68)

	var cam := Camera3D.new()
	cam.fov = 33.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.64, 0.38, 0.84), Vector3.ZERO, Vector3.UP)
	return vp


static func _make_fallback_badge(item_id: String) -> Texture2D:
	var def := ItemDatabase.get_item(item_id)
	var col := def.badge_color if def else GenesisTheme.COL_TEAL
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.095, 0.132, 0.114, 1.0))
	for y in range(18, 46):
		for x in range(18, 46):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _center_and_fit(subject: Node3D, target_span: float) -> void:
	var box := _compute_merged_aabb(subject, Transform3D.IDENTITY)
	if box.size.length_squared() < 0.0001:
		return
	var max_dim := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var s := target_span / maxf(0.05, max_dim)
	var center := box.get_center()
	subject.scale = Vector3.ONE * s
	subject.position = -center * s


static func _compute_merged_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	var merged := AABB()
	var has_box := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var local_box := mi.mesh.get_aabb()
			var world_box := xform * local_box
			merged = world_box
			has_box = true
	for ch in node.get_children():
		var child_box := _compute_merged_aabb(ch, xform)
		if child_box.size.length_squared() > 0.00001:
			merged = merged.merge(child_box) if has_box else child_box
			has_box = true
	return merged if has_box else AABB()


static func _create_item_mesh(item_id: String) -> Node3D:
	var root := Node3D.new()
	var def := ItemDatabase.get_item(item_id)
	var mpath := ""
	match item_id:
		"baton_shock":
			mpath = "res://assets/models/weapon_shock_baton.glb"
		"pistol_service":
			mpath = "res://assets/models/weapon_service_pistol.glb"
		"scattergun_ind":
			mpath = "res://assets/models/weapon_scattergun.glb"
		"genesis_fragment", "echo_cipher_core":
			mpath = "res://assets/models/ancient_artifact.glb"
		"scrap_metal":
			mpath = "res://assets/models/crate_supply.glb"
		"vault_power_fuse", "battery_cell":
			mpath = "res://assets/models/beacon_relay_unit.glb"

	if mpath != "":
		var sc := load(mpath) as PackedScene
		if sc:
			var inst := sc.instantiate()
			if item_id in ["scattergun_ind", "pistol_service"]:
				inst.rotation_degrees = Vector3(10.0, -52.0, 0.0)
			elif item_id == "baton_shock":
				inst.rotation_degrees = Vector3(8.0, -38.0, 36.0)
			elif item_id in ["genesis_fragment", "echo_cipher_core"]:
				inst.rotation_degrees = Vector3(14.0, 26.0, 0.0)
			else:
				inst.rotation_degrees = Vector3(12.0, -32.0, 0.0)
			root.add_child(inst)
			return root

	var base_col := def.badge_color if def else GenesisTheme.COL_TEAL
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_col
	mat.roughness = 0.38
	mat.metallic = 0.25

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = GenesisTheme.COL_BONE
	accent_mat.roughness = 0.45
	accent_mat.metallic = 0.1

	if item_id in ["water_purified", "water_murky"]:
		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11
		cyl.bottom_radius = 0.12
		cyl.height = 0.36
		cyl.material = mat
		body.mesh = cyl
		root.add_child(body)

		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.065
		cm.bottom_radius = 0.075
		cm.height = 0.08
		cm.material = accent_mat
		cap.mesh = cm
		cap.position.y = 0.21
		root.add_child(cap)
		return root

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 0.26, 0.24) if not item_id.begins_with("ammo_") else Vector3(0.28, 0.22, 0.18)
	bm.material = mat
	mi.mesh = bm
	root.add_child(mi)

	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(bm.size.x + 0.012, 0.06, bm.size.z + 0.012)
	sm.material = accent_mat
	stripe.mesh = sm
	stripe.position.y = 0.02
	root.add_child(stripe)
	return root
