class_name FieldPlacement
extends Node3D

var lab: FieldLab
var preview: Node3D
var kind: String = ""
var yaw: float = 0
var snapped: bool = true
var tint := StandardMaterial3D.new()
var hint: Label


static func size_for(id: String) -> Vector3:
	match id:
		"shelter","cistern": return Vector3(2.96,2.62,2.6)
		"kiln": return Vector3(1.42,1.35,1.42)
		"plot": return Vector3(1.56,0.55,1.56)
	return Vector3(1.4,0.55,1.4)


func begin(id: String) -> void:
	cancel()
	kind = id
	yaw = lab.world.player.rotation.y
	preview = FieldModels.build(id)
	add_child(preview)
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh: Node in preview.find_children("*","MeshInstance3D",true,false):
		(mesh as MeshInstance3D).material_override = tint
	for light: Node in preview.find_children("*","Light3D",true,false):
		(light as Light3D).visible = false
	hint = Label.new()
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.position = Vector2(320,814)
	hint.size = Vector2(1280,64)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font",GenesisTheme.get_font_condensed())
	hint.add_theme_font_size_override("font_size",24)
	hint.add_theme_stylebox_override("normal",GenesisTheme.make_flat_box(Color("101713ed")))
	get_tree().get_first_node_in_group("field_hud").add_child(hint)


func cancel() -> void:
	if is_instance_valid(hint):
		hint.queue_free()
	if is_instance_valid(preview):
		preview.queue_free()
	preview = null
	kind = ""


func _ground(p: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.2,p-Vector3.UP*4.0,1,[lab.world.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func validate() -> String:
	var player: PlayerController = lab.world.player
	var p: Vector3 = player.global_position-player.global_basis.z*3.25
	if snapped:
		p.x = snappedf(p.x,0.5)
		p.z = snappedf(p.z,0.5)
	preview.position = p
	preview.rotation.y = yaw
	var hit: Dictionary = _ground(p)
	if hit.is_empty() or player._is_inside_facility() or not lab.active.has(WorldAtlas.cell(p)):
		return "Find open ground"
	var terrain_body: CollisionObject3D = hit.collider
	if terrain_body != lab.world.terrain_col.get_parent() and terrain_body.get_parent() not in lab.world.stream.tiles.values():
		return "Requires soil"
	p = hit.position
	preview.position = p
	if absf(p.x)<25 and absf(p.z-lab.world._stream_center_z(p.x))<3.5:
		return "Too close to stream"
	if absf(p.x-18.5)<7 and absf(p.z+51)<7:
		return "Haven commons reserved"
	var size: Vector3 = size_for(kind)
	for i: float in [-0.46,0.46]:
		for j: float in [-0.46,0.46]:
			var foot: Dictionary = _ground(p+preview.basis*Vector3(i*size.x,0,j*size.z))
			if foot.is_empty() or absf(foot.position.y-p.y)>0.38 or foot.collider!=terrain_body:
				return "Uneven or obstructed footprint"
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(preview.basis,p+Vector3.UP*(size.y*0.5+0.04))
	query.collision_mask = 3
	query.collide_with_areas = true
	query.exclude = [terrain_body.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return "Clear the footprint"
	return lab.missing(lab.book[kind])


func confirm() -> bool:
	if not preview or validate()!="" or not lab.inv.exchange(lab.book[kind].inputs,{}):
		return false
	lab.install(kind,preview.position,yaw)
	GameState.record_toast("Built "+lab.book[kind].title)
	cancel()
	return true


func _physics_process(_dt: float) -> void:
	if not preview:
		return
	var why: String = validate()
	tint.albedo_color = Color(0.3,0.95,0.71,0.55) if why=="" else Color(1,0.31,0.18,0.6)
	hint.text = "%s   /   %s     [R] Rotate     [G] %s     [Esc] Cancel" % [lab.book[kind].title,"[E] Build" if why=="" else why,"Grid" if snapped else "Free"]


func _input(event: InputEvent) -> void:
	if GameState.is_paused or not event is InputEventKey or not event.pressed or event.echo:
		return
	if preview:
		if event.is_action_pressed("interact"):
			confirm()
		elif event.keycode==KEY_R:
			yaw += PI/4
		elif event.keycode==KEY_G:
			snapped = not snapped
		elif event.keycode in [KEY_ESCAPE,KEY_J,KEY_TAB]:
			cancel()
		else:
			return
	elif event.keycode==KEY_X and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		for id: String in lab.stations:
			if lab.stations[id].target == lab.world.player._current_target:
				GameState.record_toast("Recovered building materials" if lab.dismantle(id) else "Collect any batch first. Keep pack space free.")
				break
	else:
		return
	get_viewport().set_input_as_handled()
