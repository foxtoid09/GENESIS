extends Node3D
## Grounded primitive campfire: stone ring + sticks, sparkable with E, flickering light, embers & warmth.

signal lit_changed(campfire: Node3D)

var is_lit: bool = false
var _light: OmniLight3D = null
var _embers: CPUParticles3D = null
var _smoke: CPUParticles3D = null
var _ember_core: MeshInstance3D = null
var _ember_mat: StandardMaterial3D = null
var _interactable: Interactable = null
var _spark_sfx: AudioStreamPlayer3D = null
var _loop_sfx: AudioStreamPlayer3D = null
var _t: float = 0.0
var _player_ref: Node3D = null


func setup(player: Node3D) -> void:
	_player_ref = player


func _ready() -> void:
	var stone_mat: StandardMaterial3D = FieldModels.material(FieldModels.ROCK, Color("7e7971"))
	var wood_mat: StandardMaterial3D = FieldModels.material(FieldModels.BARK, Color("9e7852"))

	# Stone ring
	for i: int in 8:
		var ang: float = i * TAU / 8.0
		var st := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radial_segments = 7
		sm.rings = 4
		sm.radius = 0.12
		sm.height = 0.16
		st.mesh = sm
		st.material_override = stone_mat
		st.position = Vector3(cos(ang) * 0.44, 0.05, sin(ang) * 0.44)
		st.scale = Vector3(1.15, 0.72, 0.95)
		st.rotation.y = ang + i * 0.4
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(st)

	# Crossed sticks teepee
	for i: int in 6:
		var ang: float = i * TAU / 6.0 + 0.2
		var base := Vector3(cos(ang) * 0.32, 0.04, sin(ang) * 0.32)
		var tip := Vector3(-cos(ang) * 0.08, 0.34 + 0.03 * sin(i), -sin(ang) * 0.08)
		var b := FieldModels.beam(self, base, tip, 0.038, wood_mat, 0.022)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Ember & kindling core
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_color = Color("36271b")
	_ember_mat.roughness = 0.94
	var em := SphereMesh.new()
	em.radial_segments = 8
	em.rings = 4
	em.radius = 0.17
	em.height = 0.11
	_ember_core = MeshInstance3D.new()
	_ember_core.mesh = em
	_ember_core.material_override = _ember_mat
	_ember_core.position.y = 0.06
	_ember_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ember_core)

	# Tight-radius dynamic point light (disabled until lit and culled at distance)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 0.46, 0.0)
	_light.light_color = Color("ff933f")
	_light.light_energy = 0.0
	_light.omni_range = 6.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)

	# Capped rising embers
	_embers = CPUParticles3D.new()
	_embers.position = Vector3(0.0, 0.18, 0.0)
	_embers.amount = 12
	_embers.lifetime = 1.45
	_embers.emitting = false
	_embers.direction = Vector3.UP
	_embers.spread = 22.0
	_embers.initial_velocity_min = 0.55
	_embers.initial_velocity_max = 1.15
	_embers.gravity = Vector3(0.12, 0.15, 0.06)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.16
	var e_mesh := QuadMesh.new()
	e_mesh.size = Vector2(0.032, 0.032)
	var e_mat := StandardMaterial3D.new()
	e_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	e_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	e_mat.albedo_color = Color("ff9f40")
	e_mesh.material = e_mat
	_embers.mesh = e_mesh
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_embers)

	# Capped soft smoke
	_smoke = CPUParticles3D.new()
	_smoke.position = Vector3(0.0, 0.42, 0.0)
	_smoke.amount = 8
	_smoke.lifetime = 2.6
	_smoke.emitting = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 16.0
	_smoke.initial_velocity_min = 0.38
	_smoke.initial_velocity_max = 0.65
	_smoke.gravity = Vector3(0.16, 0.08, 0.08)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.6
	var s_mesh := QuadMesh.new()
	s_mesh.size = Vector2(0.36, 0.36)
	var s_mat := StandardMaterial3D.new()
	s_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s_mat.vertex_color_use_as_albedo = true
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.95, 0.5)
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color(0.65, 0.62, 0.58, 0.24), Color(0.65, 0.62, 0.58, 0.0)])
	s_mat.albedo_texture = grad
	s_mesh.material = s_mat
	_smoke.mesh = s_mesh
	_smoke.color_ramp = Gradient.new()
	_smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	_smoke.color_ramp.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.TRANSPARENT])
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)

	_spark_sfx = AudioStreamPlayer3D.new()
	_spark_sfx.stream = preload("res://awakening/spark.wav")
	_spark_sfx.max_distance = 16.0
	add_child(_spark_sfx)
	_spark_sfx.bus = "SFX"

	_loop_sfx = AudioStreamPlayer3D.new()
	_loop_sfx.stream = preload("res://awakening/fire_loop.wav")
	_loop_sfx.max_distance = 15.0
	_loop_sfx.unit_size = 2.4
	_loop_sfx.volume_db = -4.0
	_loop_sfx.finished.connect(func() -> void:
		if is_lit:
			_loop_sfx.play()
	)
	add_child(_loop_sfx)
	_loop_sfx.bus = "SFX"

	_interactable = Interactable.new()
	_interactable.prompt_text = "E  ·  Light Campfire"
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.72
	col.shape = sph
	col.position.y = 0.28
	_interactable.add_child(col)
	add_child(_interactable)
	_interactable.interacted.connect(func(_actor: Node3D) -> void: ignite())


func ignite() -> void:
	if is_lit:
		return
	ignite_silent()
	_spark_sfx.play()
	lit_changed.emit(self)


func ignite_silent() -> void:
	if is_lit:
		return
	is_lit = true
	_interactable.enabled = false
	_interactable.collision_layer = 0
	_ember_mat.albedo_color = Color("f06c28")
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color("ff6c1e")
	_ember_mat.emission_energy_multiplier = 2.2
	_light.visible = true
	_embers.emitting = true
	_smoke.emitting = true
	_loop_sfx.play()


func is_player_warm(player_pos: Vector3) -> bool:
	return is_lit and player_pos.distance_squared_to(global_position) <= 16.0


func _process(dt: float) -> void:
	if not is_lit:
		return
	_t += dt
	var dist_sq: float = _player_ref.global_position.distance_squared_to(global_position) if is_instance_valid(_player_ref) else 0.0
	var show_light: bool = dist_sq <= 324.0 # 18m
	if _light.visible != show_light:
		_light.visible = show_light
	if show_light:
		var fade: float = 1.0 - smoothstep(196.0, 324.0, dist_sq)
		_light.light_energy = (2.15 + sin(_t * 8.5) * 0.25 + cos(_t * 15.0) * 0.14) * fade

	var show_fx: bool = dist_sq <= 576.0 # 24m
	if _embers.emitting != show_fx:
		_embers.emitting = show_fx
		_smoke.emitting = show_fx
		_embers.visible = show_fx
		_smoke.visible = show_fx
