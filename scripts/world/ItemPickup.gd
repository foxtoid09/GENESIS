class_name ItemPickup
extends Node3D
## World-space collectible item or weapon with visual preview, pickup audio, and persistent ID.

signal picked_up(pickup_id: String, item_id: String, qty: int)

@export var pickup_id: String = ""
@export var item_id: String = "scrap_metal"
@export var quantity: int = 1
@export var spin_visual: bool = true

var _interactable: Interactable
var _visual: Node3D
var _sfx: AudioStreamPlayer3D
var _sfx_pickup: AudioStream = preload("res://assets/audio/pickup_item.wav")


func sync_from_gamestate() -> void:
	if pickup_id != "" and GameState.has_collected_pickup(pickup_id):
		queue_free()


func _ready() -> void:
	add_to_group("persistent_world")
	if pickup_id != "" and GameState.has_collected_pickup(pickup_id):
		queue_free()
		return

	var def := ItemDatabase.get_item(item_id)
	var label := def.display_name if def else item_id

	_interactable = Interactable.new()
	_interactable.prompt_text = "[E] Take %s" % label + (" x%d" % quantity if quantity > 1 else "")
	_interactable.one_shot = true
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.65
	col.shape = sph
	_interactable.add_child(col)
	add_child(_interactable)
	_interactable.interacted.connect(_on_interacted)

	_sfx = AudioStreamPlayer3D.new()
	_sfx.stream = _sfx_pickup
	add_child(_sfx)

	_build_visual(def)


func _build_visual(def: ItemDef) -> void:
	_visual = Node3D.new()
	add_child(_visual)
	if def and def.weapon_id != "":
		var mpath := ""
		match def.weapon_id:
			"baton_shock":
				mpath = "res://assets/models/weapon_shock_baton.glb"
			"pistol_service":
				mpath = "res://assets/models/weapon_service_pistol.glb"
			"scattergun_ind":
				mpath = "res://assets/models/weapon_scattergun.glb"
		var sc := load(mpath) as PackedScene
		if sc:
			var inst := sc.instantiate()
			inst.scale = Vector3.ONE * 1.35
			if def.weapon_id == "pistol_service":
				inst.rotation_degrees = Vector3(0.0, 22.0, 90.0)
				inst.position.y = 0.04
			else:
				inst.rotation_degrees.x = -90.0
			_visual.add_child(inst)
			return

	var mesh_i := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.16, 0.22)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = def.badge_color if def else Color(0.5, 0.8, 0.7)
	mat.roughness = 0.45
	mat.metallic = 0.35
	if def and def.rarity >= ItemDef.Rarity.RARE:
		mat.emission_enabled = true
		mat.emission = def.badge_color
		mat.emission_energy_multiplier = 0.85
	bm.material = mat
	mesh_i.mesh = bm
	mesh_i.position.y = 0.12
	_visual.add_child(mesh_i)


func _process(delta: float) -> void:
	if spin_visual and _visual:
		_visual.rotate_y(delta * 1.1)


func _on_interacted(actor: Node3D) -> void:
	var inv := actor.get_node_or_null("Inventory") as InventoryComponent
	if not inv:
		return
	var leftover := inv.add_item(item_id, quantity)
	if leftover >= quantity:
		_interactable._consumed = false
		return

	if pickup_id != "":
		GameState.mark_pickup_collected(pickup_id)
	picked_up.emit(pickup_id, item_id, quantity - leftover)
	_sfx.play()
	if _visual:
		_visual.visible = false
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.finished.connect(queue_free)
