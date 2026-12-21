class_name NpcController
extends CharacterBody3D
## Reusable Settler/Faction NPC with skeletal AnimationTree state machine, patrol routine, relationship memory, and dialogue/trade hooks.

signal talk_requested(npc: NpcController)

@export var npc_id: String = "npc_elias"
@export var display_name: String = "Elias"
@export var role_title: String = "Haven Leader"
@export var faction_name: String = "The Settlers"
@export var coat_tint: Color = Color(0.28, 0.36, 0.30)
@export var model_path: String = "res://assets/models/npc_settler.glb"
@export var model_yaw_offset_deg: float = 180.0
@export var trade_stock: Array[Dictionary] = []
@export var patrol_offsets: Array[Vector3] = []

var relationship: int = 0
var is_talking: bool = false

var _spawn_pos: Vector3 = Vector3.ZERO
var _patrol_idx: int = 0
var _pause_timer: float = 2.0
var _idle_look_timer: float = 5.5
var _player_ref: Node3D = null
var _visual_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _state_playback: AnimationNodeStateMachinePlayback = null
var _cur_state: String = ""


func _ready() -> void:
	add_to_group("npcs")
	collision_layer = 1
	collision_mask = 1
	_spawn_pos = global_position

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	col.shape = cap
	col.position.y = 0.86
	add_child(col)

	var sc := load(model_path) as PackedScene
	if sc:
		var inst := sc.instantiate() as Node3D
		inst.rotation_degrees.y = model_yaw_offset_deg
		if model_path.ends_with("npc_settler.glb"):
			for ch in inst.find_children("*", "MeshInstance3D", true, false):
				var mi := ch as MeshInstance3D
				if mi and mi.name.to_lower().contains("coat"):
					var mat := StandardMaterial3D.new()
					mat.albedo_color = coat_tint
					mat.roughness = 0.78
					mi.material_override = mat
		add_child(inst)
		_visual_root = inst
		_setup_animation_tree(inst)

	var inter := Interactable.new()
	inter.prompt_text = "[E] Talk to %s (%s)" % [display_name, role_title]
	var icol := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.85
	icol.shape = sph
	icol.position.y = 1.1
	inter.add_child(icol)
	add_child(inter)
	inter.interacted.connect(func(_actor: Node3D) -> void:
		talk_requested.emit(self)
	)


func _setup_animation_tree(inst: Node3D) -> void:
	_anim_player = _find_anim_player(inst)
	if not _anim_player:
		return
	var anims := _anim_player.get_animation_list()
	if anims.is_empty():
		return

	var sm := AnimationNodeStateMachine.new()
	var added: Array[String] = []
	for an in anims:
		var clip := _anim_player.get_animation(an)
		if clip:
			clip.loop_mode = Animation.LOOP_LINEAR
		var node_anim := AnimationNodeAnimation.new()
		node_anim.animation = an
		sm.add_node(an, node_anim)
		added.append(an)

	var start_clip := "idle_breathing" if added.has("idle_breathing") else added[0]
	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", start_clip, start_tr)

	for a in added:
		for b in added:
			if a != b:
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = 0.24
				sm.add_transition(a, b, tr)

	_anim_tree = AnimationTree.new()
	_anim_tree.tree_root = sm
	add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.active = true
	_state_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _state_playback:
		_state_playback.travel(start_clip)
	_cur_state = start_clip


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var f := _find_anim_player(ch)
		if f:
			return f
	return null


func _set_anim_state(target: String) -> void:
	if not _anim_player or not _anim_player.has_animation(target) or target == _cur_state:
		return
	_cur_state = target
	if _state_playback:
		_state_playback.travel(target)
	else:
		_anim_player.play(target, 0.24)


func _physics_process(delta: float) -> void:
	if GameState.is_paused:
		return
	if not is_on_floor():
		velocity.y -= 15.0 * delta

	if not _player_ref:
		var ps := get_tree().get_nodes_in_group("player")
		if not ps.is_empty():
			_player_ref = ps[0] as Node3D

	if is_talking or (_player_ref and global_position.distance_to(_player_ref.global_position) < 4.2):
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		if _player_ref:
			var flat := _player_ref.global_position - global_position
			flat.y = 0.0
			if flat.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), clampf(delta * 5.0, 0.0, 1.0))
	elif not patrol_offsets.is_empty():
		if _pause_timer > 0.0:
			_pause_timer -= delta
			velocity.x = lerpf(velocity.x, 0.0, delta * 6.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 6.0)
		else:
			var target := _spawn_pos + patrol_offsets[_patrol_idx]
			var flat := target - global_position
			flat.y = 0.0
			if flat.length() < 0.6:
				_patrol_idx = (_patrol_idx + 1) % patrol_offsets.size()
				_pause_timer = 3.2
			else:
				var dir := flat.normalized()
				velocity.x = dir.x * 1.45
				velocity.z = dir.z * 1.45
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 5.0, 0.0, 1.0))

	move_and_slide()
	_update_animation_state(delta)


func _update_animation_state(delta: float) -> void:
	if not _anim_player:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_talking and _anim_player.has_animation("talk_gesture"):
		_set_anim_state("talk_gesture")
	elif horiz_speed > 0.25 and _anim_player.has_animation("walk"):
		_set_anim_state("walk")
	else:
		_idle_look_timer -= delta
		if _idle_look_timer <= 0.0 and _anim_player.has_animation("idle_look"):
			_set_anim_state("idle_look")
			if _idle_look_timer <= -3.2:
				_idle_look_timer = 6.5
		else:
			_set_anim_state("idle_breathing")
