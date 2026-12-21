class_name CampfireNode
extends Node3D
## Safe-zone campfire & field rest station restoring player vitals and triggering checkpoint autosave.

signal rested(campfire_node: CampfireNode)

@export var display_name: String = "Haven Hearth Campfire"

var _flame_light: OmniLight3D
var _t: float = 0.0


func _ready() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.28, 0.27, 0.26)
	stone_mat.roughness = 0.92
	for i in range(6):
		var ang := i * TAU / 6.0
		var r := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.16, 0.20)
		bm.material = stone_mat
		r.mesh = bm
		r.position = Vector3(cos(ang) * 0.42, 0.08, sin(ang) * 0.42)
		r.rotation.y = ang
		add_child(r)

	var ember := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.36, 0.18, 0.36)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.95, 0.48, 0.14)
	emat.emission_enabled = true
	emat.emission = Color(1.0, 0.45, 0.12)
	emat.emission_energy_multiplier = 2.0
	em.material = emat
	ember.mesh = em
	ember.position.y = 0.12
	add_child(ember)

	_flame_light = OmniLight3D.new()
	_flame_light.position = Vector3(0, 0.55, 0)
	_flame_light.light_color = Color(1.0, 0.58, 0.22)
	_flame_light.light_energy = 1.9
	_flame_light.omni_range = 8.5
	add_child(_flame_light)

	var inter := Interactable.new()
	inter.prompt_text = "[E] Rest at Campfire (Recover & Save)"
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.15
	col.shape = sph
	col.position.y = 0.4
	inter.add_child(col)
	add_child(inter)
	inter.interacted.connect(_on_interacted)


func _process(delta: float) -> void:
	_t += delta
	if _flame_light:
		_flame_light.light_energy = 1.75 + sin(_t * 9.0) * 0.22 + cos(_t * 17.0) * 0.12


func _on_interacted(actor: Node3D) -> void:
	var stats := actor.get_node_or_null("PlayerStats") as PlayerStats
	if stats:
		stats.heal_full()
	rested.emit(self)
	GameState.record_toast("Rested at %s — Vitals stabilized." % display_name)
	SaveSystem.save_autosave(get_tree())
