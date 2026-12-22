extends Node3D
## Lightweight bare-hand primitive tool viewmodel for Awakening Milestone 3.

signal strike_peak

var _holder := Node3D.new()
var _arm: Node3D = null
var _hatchet: Node3D = null
var _rig: Skeleton3D = null
var _equipped: bool = false
var _swing_t: float = -1.0
var _strike_sent: bool = false
var _equip_dip: float = 0.0
var _sway_t: float = 0.0

var _freeze: float = 0
const SWING_DURATION := 0.40
const STRIKE_TIME := 0.192


func _ready() -> void:
	add_child(_holder)
	_holder.position = Vector3(.19, -.165, -.40)

	var arm_scene := preload("res://awakening/Forearm.glb")
	_arm = arm_scene.instantiate() as Node3D
	_holder.add_child(_arm)
	# The wrist is the pivot. The mesh already extends back along +Z.
	_arm.rotation = Vector3(.12, .31, .04)

	var mat := ShaderMaterial.new()
	mat.shader = preload("res://awakening/Crust.gdshader")
	mat.set_shader_parameter("skin_tex", preload("res://assets/textures/forest_soil.png"))
	mat.set_shader_parameter("stone_tex", preload("res://awakening/rock_face_diff_1k.jpg"))
	mat.set_shader_parameter("stone_n", preload("res://awakening/rock_face_nor_gl_1k.jpg"))
	mat.set_shader_parameter("flake", preload("res://awakening/mineral.png"))
	mat.set_shader_parameter("shed", 1.0)
	for obj: Node in _arm.find_children("*", "MeshInstance3D", true, false):
		var mi := obj as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_hatchet = preload("res://assets/models/stone_hatchet.glb").instantiate() as Node3D
	var skels := _arm.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_rig = skels[0] as Skeleton3D
		_pose_grip()
		var sock := BoneAttachment3D.new()
		sock.bone_name = "Palm_R"
		_rig.add_child(sock)
		sock.add_child(_hatchet)
		_hatchet.position = Vector3(.012, .042, -.029)
		_hatchet.rotation = Vector3(.76, -.045, .07)
	else:
		_holder.add_child(_hatchet)
		_hatchet.position = Vector3(-0.02, -0.01, -0.07)
	_hatchet.scale = Vector3.ONE * 0.94
	for obj: Node in _hatchet.find_children("*", "MeshInstance3D", true, false):
		(obj as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	visible = false


func _pose_grip() -> void:
	if not _rig:
		return
	for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
		var prox: int = _rig.find_bone(finger + "_Proximal_R")
		if prox < 0:
			continue
		var is_thumb: bool = finger == "Thumb"
		# Local +Z curls the fingers across this palm. Bend the thumb over them.
		var axis: Vector3 = Vector3.LEFT if is_thumb else Vector3.BACK
		var bone: int = prox
		for k: int in (2 if is_thumb else 3):
			var angle: float = .64 if is_thumb else [1.03, 1.02, .72][k]
			var rest: Quaternion = _rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			_rig.set_bone_pose_rotation(bone, rest * Quaternion(axis, angle))
			bone = _rig.get_bone_children(bone)[0]


func set_equipped(on: bool) -> void:
	if _equipped == on:
		return
	_freeze = 0.0
	_equipped = on
	visible = on
	_swing_t = -1.0
	_strike_sent = false
	if on:
		_equip_dip = 0.22


func is_equipped() -> bool:
	return _equipped


func is_swinging() -> bool:
	return _swing_t >= 0.0


func try_swing() -> bool:
	if not _equipped or _swing_t >= 0.0:
		return false
	_swing_t = 0.0
	_strike_sent = false
	return true


func hitstop() -> void:
	# Only the striking arm stops. Keep look, movement and the clock responsive.
	if is_swinging():
		_freeze = .04


func update_motion(dt: float, horiz_speed: float, sprinting: bool) -> void:
	if not _equipped:
		return
	if _equip_dip > 0.0:
		_equip_dip = maxf(0.0, _equip_dip - dt * 1.1)

	var bob_rate: float = 10.5 if sprinting else (6.5 if horiz_speed > 0.4 else 1.8)
	var bob_amp: float = 0.014 if sprinting else (0.008 if horiz_speed > 0.4 else 0.003)
	_sway_t += dt * bob_rate

	var base_pos := Vector3(.19, -.165 - _equip_dip * .45, -.40)
	base_pos += Vector3(cos(_sway_t * 0.5) * bob_amp, sin(_sway_t) * bob_amp, 0.0)
	var swing_pos := Vector3.ZERO
	var swing_rot := Vector3.ZERO

	if _swing_t >= 0.0:
		var held: float = minf(dt,_freeze)
		_freeze -= held
		_swing_t += dt - held
		if not _strike_sent and _swing_t >= STRIKE_TIME:
			_strike_sent = true
			strike_peak.emit()
		var p: float = clampf(_swing_t / SWING_DURATION, 0.0, 1.0)
		if p < 0.30:
			# Quick wind-up back and up
			var w: float = smoothstep(0.0, 0.30, p)
			swing_pos = Vector3(0.04 * w, 0.06 * w, 0.06 * w)
			swing_rot = Vector3(.55, -.16, -.24) * w
		elif p < 0.52:
			# Crisp diagonal forward chop
			var w: float = smoothstep(0.30, 0.52, p)
			swing_pos = Vector3(.04, .06, .06).lerp(Vector3(-.055, -.058, -.085), w)
			swing_rot = Vector3(.55, -.16, -.24).lerp(Vector3(-.17, .04, .12), w)
		else:
			# Smooth recovery back to ready pose
			var w: float = 1.0 - smoothstep(0.52, 1.0, p)
			swing_pos = Vector3(-.055, -.058, -.085) * w
			swing_rot = Vector3(-.17, .04, .12) * w
		if _swing_t >= SWING_DURATION:
			_swing_t = -1.0

	_holder.position = base_pos + swing_pos
	_holder.rotation = swing_rot + Vector3(-_equip_dip * 0.6, 0.0, 0.0)
