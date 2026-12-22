extends Node3D
## Grounded primitive timber-and-bough Lean-To Shelter with rest-until-morning interaction.

signal rest_requested(shelter: Node3D)

var _interactable: Interactable = null


func _ready() -> void:
	var model: Node3D = preload("res://assets/models/lean_to_shelter.glb").instantiate() as Node3D
	add_child(model)
	for m: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.name == "RoofThatch":
			var thatch := StandardMaterial3D.new()
			thatch.albedo_texture = preload("res://assets/textures/bough_pine.png")
			thatch.albedo_color = Color(0.80, 0.88, 0.72)
			thatch.roughness = 0.90
			thatch.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			thatch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			thatch.alpha_scissor_threshold = 0.42
			thatch.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = thatch

	# Lightweight collision for back sloping roof and side posts (front opening stays accessible)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	var roof_col := CollisionShape3D.new()
	var roof_box := BoxShape3D.new()
	roof_box.size = Vector3(2.35, 0.14, 2.25)
	roof_col.shape = roof_box
	roof_col.position = Vector3(0.0, 0.80, -0.10)
	roof_col.rotation.x = deg_to_rad(39.0)
	body.add_child(roof_col)

	for sx: float in [-1.10, 1.10]:
		var post_col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.08
		cyl.height = 1.55
		post_col.shape = cyl
		post_col.position = Vector3(sx, 0.78, 0.78)
		body.add_child(post_col)

	_interactable = Interactable.new()
	_interactable.prompt_text = "E  ·  Rest until Morning"
	var ic := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.95
	ic.shape = sph
	ic.position = Vector3(0.0, 0.55, 0.35)
	_interactable.add_child(ic)
	add_child(_interactable)
	_interactable.interacted.connect(func(_actor: Node3D) -> void:
		rest_requested.emit(self)
	)
