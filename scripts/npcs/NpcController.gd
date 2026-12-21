class_name NpcController
extends CharacterBody3D
## Reusable Settler/Faction NPC with Sculta character rig, patrol routine, relationship memory, and dialogue/trade hooks.

signal talk_requested(npc: NpcController)

@export var npc_id: String = "npc_elias"
@export var display_name: String = "Elias"
@export var role_title: String = "Haven Leader"
@export var faction_name: String = "The Settlers"
@export var coat_tint: Color = Color(0.28, 0.36, 0.30)
@export var trade_stock: Array[Dictionary] = []
@export var patrol_offsets: Array[Vector3] = []

var relationship: int = 0
var _spawn_pos: Vector3 = Vector3.ZERO
var _patrol_idx: int = 0
var _pause_timer: float = 2.0
var _player_ref: Node3D = null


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

	var sc := load("res://assets/models/npc_settler.glb") as PackedScene
	if sc:
		var inst := sc.instantiate()
		inst.rotation_degrees.y = 180.0
		for ch in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			if mi and mi.name.to_lower().contains("coat"):
				var mat := StandardMaterial3D.new()
				mat.albedo_color = coat_tint
				mat.roughness = 0.78
				mi.material_override = mat
		add_child(inst)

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


func _physics_process(delta: float) -> void:
	if GameState.is_paused:
		return
	if not is_on_floor():
		velocity.y -= 15.0 * delta

	if not _player_ref:
		var ps := get_tree().get_nodes_in_group("player")
		if not ps.is_empty():
			_player_ref = ps[0] as Node3D

	if _player_ref and global_position.distance_to(_player_ref.global_position) < 4.2:
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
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
