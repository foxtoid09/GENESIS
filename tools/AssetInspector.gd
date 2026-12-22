class_name AssetInspector
extends Control
## Developer-only 3D Asset Inspection Scene: neutral studio lighting, orbit camera, wireframe/albedo debug,
## live polygon/material/texture stats, scale reference bar, and AnimationPlayer playback.

const INSPECT_ASSETS: Array[Dictionary] = [
	{"name": "Lyra", "path": "res://assets/models/npc_lyra.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Genesis Service Pistol", "path": "res://assets/models/weapon_service_pistol.glb", "scale": 1.0, "cam_dist": 0.44, "cam_y": 0.04},
	{"name": "First-Person Arms + Pistol", "path": "res://assets/models/fp_rig_arms.glb", "scale": 1.0, "cam_dist": 0.92, "cam_y": 0.0, "attach_pistol": true, "hide_floor": true},
	{"name": "Legacy Settler NPC (Before)", "path": "res://assets/models/npc_settler.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Archivist", "path": "res://assets/models/npc_archivist.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Scavenger", "path": "res://assets/models/npc_scavenger.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Nara", "path": "res://assets/models/npc_nara.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Silas", "path": "res://assets/models/npc_silas.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
	{"name": "Elias", "path": "res://assets/models/npc_elias.glb", "scale": 1.0, "cam_dist": 2.85, "cam_y": 0.89},
]

@onready var sub_vp: SubViewport = $SubViewportContainer/SubViewport
@onready var model_pivot: Node3D = $SubViewportContainer/SubViewport/StudioRoot/ModelPivot
@onready var cam_pivot: Node3D = $SubViewportContainer/SubViewport/StudioRoot/CameraPivot
@onready var cam: Camera3D = $SubViewportContainer/SubViewport/StudioRoot/CameraPivot/Camera3D
@onready var scale_ref: Node3D = $SubViewportContainer/SubViewport/StudioRoot/ScaleRef
@onready var asset_select: OptionButton = $HudLayer/LeftPanel/Margin/VBox/AssetSelect
@onready var anim_select: OptionButton = $HudLayer/LeftPanel/Margin/VBox/AnimRow/AnimSelect
@onready var play_btn: Button = $HudLayer/LeftPanel/Margin/VBox/AnimRow/PlayBtn
@onready var anim_slider: HSlider = $HudLayer/LeftPanel/Margin/VBox/AnimSlider
@onready var wire_btn: CheckButton = $HudLayer/LeftPanel/Margin/VBox/ModeRow/WireBtn
@onready var unlit_btn: CheckButton = $HudLayer/LeftPanel/Margin/VBox/ModeRow/UnlitBtn
@onready var spin_btn: CheckButton = $HudLayer/LeftPanel/Margin/VBox/ModeRow/SpinBtn
@onready var scale_btn: CheckButton = $HudLayer/LeftPanel/Margin/VBox/ModeRow/ScaleBtn
@onready var stats_lbl: Label = $HudLayer/LeftPanel/Margin/VBox/StatsScroll/StatsLabel

var _current_inst: Node3D = null
var _anim_player: AnimationPlayer = null
var _yaw: float = 0.55
var _pitch: float = -0.18
var _dist: float = 2.35
var _target_y: float = 0.92
var _target_pos: Vector3 = Vector3(0.0, 0.92, 0.0)
var _dragging: bool = false
var _panning: bool = false
var _auto_spin: bool = false
var _playing: bool = true


func _ready() -> void:
	RenderingServer.set_debug_generate_wireframes(true)
	for a in INSPECT_ASSETS:
		asset_select.add_item(str(a["name"]))
	asset_select.item_selected.connect(load_asset_index)
	anim_select.item_selected.connect(_on_anim_selected)
	play_btn.pressed.connect(_on_play_toggled)
	anim_slider.value_changed.connect(_on_slider_scrubbed)
	wire_btn.toggled.connect(_on_debug_draw_changed)
	unlit_btn.toggled.connect(_on_debug_draw_changed)
	spin_btn.toggled.connect(func(v: bool) -> void: _auto_spin = v)
	scale_btn.toggled.connect(func(v: bool) -> void: scale_ref.visible = v)
	load_asset_index(0)


func _process(delta: float) -> void:
	if _auto_spin:
		_yaw += delta * 0.65
	_update_camera()
	if _anim_player and _playing and _anim_player.current_animation != "":
		var cur_len := maxf(0.001, _anim_player.current_animation_length)
		anim_slider.set_value_no_signal(_anim_player.current_animation_position / cur_len)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist = maxf(0.22, _dist * 0.88)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist = minf(6.5, _dist * 1.12)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_yaw -= mm.relative.x * 0.009
			_pitch = clampf(_pitch - mm.relative.y * 0.009, -1.25, 1.1)
		elif _panning:
			_target_y = clampf(_target_y + mm.relative.y * 0.0025 * _dist, -0.5, 2.2)


func set_camera_target(target_pos: Vector3, yaw_deg: float, pitch_deg: float, dist: float) -> void:
	_yaw = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	_dist = dist
	_target_pos = target_pos
	_target_y = target_pos.y
	_update_camera()


func set_camera_view(yaw_deg: float, pitch_deg: float, dist: float, target_y: float) -> void:
	set_camera_target(Vector3(0.0, target_y, 0.0), yaw_deg, pitch_deg, dist)


func _update_camera() -> void:
	if not cam_pivot or not cam:
		return
	cam_pivot.position = Vector3(_target_pos.x, _target_y, _target_pos.z)
	cam_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	cam.position = Vector3(0.0, 0.0, _dist)


func load_asset_index(idx: int) -> void:
	if idx < 0 or idx >= INSPECT_ASSETS.size():
		return
	asset_select.select(idx)
	var cfg := INSPECT_ASSETS[idx]
	var path := str(cfg["path"])
	_dist = float(cfg.get("cam_dist", 2.0))
	_target_y = float(cfg.get("cam_y", 0.8))
	_yaw = deg_to_rad(28.0)
	_pitch = deg_to_rad(-8.0)
	var floor_node := get_node_or_null("SubViewportContainer/SubViewport/StudioRoot/Floor") as Node3D
	if floor_node:
		floor_node.visible = not bool(cfg.get("hide_floor", false))

	for ch in model_pivot.get_children():
		model_pivot.remove_child(ch)
		ch.queue_free()
	_current_inst = null
	_anim_player = null
	anim_select.clear()

	if not ResourceLoader.exists(path):
		stats_lbl.text = "MISSING ASSET:\n%s\nRun asset generation script first." % path
		return

	var sc := load(path) as PackedScene
	if not sc:
		stats_lbl.text = "FAILED TO LOAD:\n%s" % path
		return

	_current_inst = sc.instantiate() as Node3D
	_current_inst.scale = Vector3.ONE * float(cfg.get("scale", 1.0))
	model_pivot.add_child(_current_inst)

	if bool(cfg.get("attach_pistol", false)) and ResourceLoader.exists("res://assets/models/weapon_service_pistol.glb"):
		var skel := _find_first_skeleton(_current_inst)
		var p_sc := load("res://assets/models/weapon_service_pistol.glb") as PackedScene
		if skel and p_sc:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "WeaponSocket.R" if skel.find_bone("WeaponSocket.R") >= 0 else skel.get_bone_name(0)
			skel.add_child(ba)
			var p_inst := p_sc.instantiate()
			ba.add_child(p_inst)

	_anim_player = _find_anim_player(_current_inst)
	if _anim_player:
		var anims := _anim_player.get_animation_list()
		for an in anims:
			anim_select.add_item(an)
		if anims.size() > 0:
			_play_anim(anims[0])
	else:
		anim_select.add_item("(no skeletal clips)")

	_refresh_stats(path)
	_update_camera()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_anim_player(ch)
		if found:
			return found
	return null


func _find_first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found := _find_first_skeleton(ch)
		if found:
			return found
	return null


func _on_anim_selected(idx: int) -> void:
	if not _anim_player:
		return
	var anims := _anim_player.get_animation_list()
	if idx >= 0 and idx < anims.size():
		_play_anim(anims[idx])


func _play_anim(anim_name: String) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	var anims := _anim_player.get_animation_list()
	for i in range(anims.size()):
		if anims[i] == anim_name:
			anim_select.select(i)
			break
	var anim := _anim_player.get_animation(anim_name)
	if anim:
		anim.loop_mode = Animation.LOOP_LINEAR
	_anim_player.play(anim_name)
	_playing = true
	play_btn.text = "PAUSE"


func _on_play_toggled() -> void:
	if not _anim_player:
		return
	_playing = not _playing
	if _playing:
		_anim_player.play()
		play_btn.text = "PAUSE"
	else:
		_anim_player.pause()
		play_btn.text = "PLAY"


func _on_slider_scrubbed(val: float) -> void:
	if not _anim_player or _anim_player.current_animation == "":
		return
	var dur := _anim_player.current_animation_length
	_anim_player.seek(val * dur, true)


func _on_debug_draw_changed(_v: bool) -> void:
	if wire_btn.button_pressed:
		sub_vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
	elif unlit_btn.button_pressed:
		sub_vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	else:
		sub_vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED


func _refresh_stats(path: String) -> void:
	if not _current_inst:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_current_inst, meshes)
	var verts := 0
	var tris := 0
	var mat_names: Array[String] = []
	var tex_info: Array[String] = []
	var seen_tex := {}
	var has_uv := false
	for mi in meshes:
		var m := mi.mesh
		if not m:
			continue
		for s in range(m.get_surface_count()):
			var arr := m.surface_get_arrays(s)
			var va := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var ia := arr[Mesh.ARRAY_INDEX] as PackedInt32Array
			var uva := arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
			verts += va.size()
			tris += (ia.size() / 3) if ia.size() > 0 else (va.size() / 3)
			if uva.size() > 0:
				has_uv = true
			var mat := m.surface_get_material(s)
			if mat:
				var mn := mat.resource_name if mat.resource_name != "" else mat.get_class()
				if not mat_names.has(mn):
					mat_names.append(mn)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					for slot in [
						["Albedo", sm.albedo_texture],
						["Normal", sm.normal_texture],
						["Rough", sm.roughness_texture],
						["Metal", sm.metallic_texture],
						["Emissive", sm.emission_texture],
					]:
						var t := slot[1] as Texture2D
						if t and not seen_tex.has(str(slot[0]) + str(t.get_size())):
							var k := "%s %dx%d" % [slot[0], t.get_width(), t.get_height()]
							seen_tex[str(slot[0]) + str(t.get_size())] = true
							tex_info.append(k)

	var skel := _find_first_skeleton(_current_inst)
	var bones := skel.get_bone_count() if skel else 0
	var anim_cnt := _anim_player.get_animation_list().size() if _anim_player else 0
	stats_lbl.text = (
		"FILE: %s\n" % path.get_file()
		+ "MESHES: %d  |  UVs: %s\n" % [meshes.size(), "YES" if has_uv else "NONE"]
		+ "TRIANGLES: %d  |  VERTS: %d\n" % [tris, verts]
		+ "BONES: %d  |  CLIPS: %d\n\n" % [bones, anim_cnt]
		+ "MATERIALS (%d):\n  %s\n\n" % [mat_names.size(), "\n  ".join(mat_names) if not mat_names.is_empty() else "(none)"]
		+ "TEXTURES (%d):\n  %s" % [tex_info.size(), "\n  ".join(tex_info) if not tex_info.is_empty() else "(vertex/flat only)"]
	)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for ch in node.get_children():
		_collect_meshes(ch, out)
