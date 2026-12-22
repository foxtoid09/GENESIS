class_name EchoNode
extends Node3D
## Signature GENESIS Echo anomaly revealing temporal hologram reconstructions, silhouettes, and secrets.

signal echo_triggered(echo_id: String)

@export var echo_id: String = "echo_relay_01"
@export var display_name: String = "Overgrowth Relay Echo"
@export var duration_sec: float = 16.0
@export var transcript_title: String = "ECHO // ARCHIVIST RELAY LOG 347Y"
@export_multiline var transcript_body: String = ""
@export var unlock_flag: String = "echo_relay_01_solved"

var is_active: bool = false
var _timer: float = 0.0
var _ghost_root: Node3D
var _ghost_mat: ShaderMaterial
var _echo_light: OmniLight3D
var _sfx: AudioStreamPlayer3D
var _sfx_echo: AudioStream = preload("res://assets/audio/echo_pulse.wav")
var _interactable: Interactable


func _ready() -> void:
	add_to_group("echo_nodes")
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = preload("res://shaders/echo_ghost.gdshader")
	_ghost_mat.set_shader_parameter("alpha_scale", 0.0)

	_ghost_root = Node3D.new()
	_ghost_root.visible = false
	add_child(_ghost_root)
	_build_reconstruction_scene()

	_echo_light = OmniLight3D.new()
	_echo_light.position = Vector3(0.0, 2.2, 0.0)
	_echo_light.light_color = Color(0.24, 0.95, 0.90)
	_echo_light.light_energy = 0.0
	_echo_light.omni_range = 13.0
	add_child(_echo_light)

	_sfx = AudioStreamPlayer3D.new()
	_sfx.stream = _sfx_echo
	_sfx.max_distance = 32.0
	add_child(_sfx)

	# Ambient marker crystal
	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.13
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.24, 0.95, 0.90)
	omat.emission_enabled = true
	omat.emission = Color(0.24, 0.95, 0.90)
	omat.emission_energy_multiplier = 1.6
	sph.material = omat
	orb.mesh = sph
	orb.position.y = 1.15
	add_child(orb)

	_interactable = Interactable.new()
	_interactable.prompt_text = "[E / Q] Resonate with %s" % display_name
	var col := CollisionShape3D.new()
	var sc := SphereShape3D.new()
	sc.radius = 1.4
	col.shape = sc
	col.position.y = 1.2
	_interactable.add_child(col)
	add_child(_interactable)
	_interactable.interacted.connect(func(actor: Node3D) -> void:
		activate(actor)
	)


func _build_reconstruction_scene() -> void:
	# Translucent intact catwalk ramp leading across ruins to the relay cipher pedestal
	var ramp := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 0.16, 6.2)
	ramp.mesh = bm
	ramp.position = Vector3(-1.2, 1.0, -2.8)
	ramp.rotation_degrees.x = -12.0
	ramp.material_override = _ghost_mat
	_ghost_root.add_child(ramp)

	# Two translucent holographic Archivist/Operator silhouettes
	var npc_sc := load("res://assets/models/npc_archivist.glb") as PackedScene
	if npc_sc:
		for spec in [[Vector3(-1.3, 0.05, 0.6), 35.0], [Vector3(1.1, 0.05, 0.4), -45.0]]:
			var g := npc_sc.instantiate()
			g.position = spec[0]
			g.rotation_degrees.y = spec[1]
			for m in g.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi:
					mi.material_override = _ghost_mat
			_ghost_root.add_child(g)

	# Holographic cipher projection slab above monolith
	var holo_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.1
	tm.outer_radius = 1.28
	holo_ring.mesh = tm
	holo_ring.position = Vector3(0.0, 3.8, -1.2)
	holo_ring.rotation_degrees.x = 75.0
	holo_ring.material_override = _ghost_mat
	_ghost_root.add_child(holo_ring)


func activate(actor: Node3D) -> bool:
	var stats := actor.get_node_or_null("PlayerStats") as PlayerStats
	if stats and not stats.consume_suit_energy(12.0):
		GameState.record_toast("Suit Energy too low for Echo Resonance (12 ENG required).")
		return false

	is_active = true
	_timer = duration_sec
	_ghost_root.visible = true
	_sfx.play()

	var first_time := not bool(GameState.get_flag(unlock_flag, false))
	GameState.set_flag(unlock_flag, true)
	if first_time and stats:
		stats.grant_xp(40)
	QuestManager.report_event("interact", echo_id, 1)
	echo_triggered.emit(echo_id)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_echo_light, "light_energy", 2.6, 0.45)
	tw.tween_method(func(v: float) -> void:
		_ghost_mat.set_shader_parameter("alpha_scale", v), 0.0, 1.0, 0.55)

	if transcript_title != "":
		GameState.record_log(echo_id, transcript_title, transcript_body)
	return true


func _process(delta: float) -> void:
	if not is_active:
		return
	_timer -= delta
	if _timer <= 0.0:
		is_active = false
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_echo_light, "light_energy", 0.0, 0.65)
		tw.tween_method(func(v: float) -> void:
			_ghost_mat.set_shader_parameter("alpha_scale", v), 1.0, 0.0, 0.65)
		tw.finished.connect(func() -> void:
			_ghost_root.visible = false
		)
