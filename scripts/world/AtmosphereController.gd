class_name AtmosphereController
extends Node
## Controls retro sky shader, ACES tone mapping, CSM shadows, SSIL/SSAO, and volumetric/distance fog.

enum TimePreset { GOLDEN, DAY, MIST, NIGHT }

@export var current_preset: TimePreset = TimePreset.GOLDEN

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _sky_mat: ShaderMaterial
var _god_rays: Node3D = null
var _water_mesh: MeshInstance3D = null


func set_god_rays(node: Node3D) -> void:
	_god_rays = node
	if _god_rays:
		_god_rays.visible = current_preset != TimePreset.NIGHT


func setup(world_env: WorldEnvironment, sun: DirectionalLight3D, water_mesh: MeshInstance3D = null) -> void:
	_world_env = world_env
	_sun = sun
	_water_mesh = water_mesh
	if _world_env and _world_env.environment and _world_env.environment.sky:
		_sky_mat = _world_env.environment.sky.sky_material as ShaderMaterial
	if _world_env and _world_env.environment:
		_world_env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	if _sun:
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		_sun.directional_shadow_blend_splits = true
		_sun.light_angular_distance = 0.85
	apply_preset(current_preset)
	SettingsManager.settings_changed.connect(_apply_quality_settings)
	_apply_quality_settings()


func apply_preset(preset: TimePreset) -> void:
	current_preset = preset
	if _god_rays:
		_god_rays.visible = preset != TimePreset.NIGHT
	if not _world_env or not _world_env.environment:
		return
	var env := _world_env.environment

	match preset:
		TimePreset.GOLDEN:
			if _sky_mat:
				_sky_mat.set_shader_parameter("sky_top_color", Color(0.11, 0.23, 0.34))
				_sky_mat.set_shader_parameter("sky_horizon_color", Color(0.68, 0.62, 0.48))
				_sky_mat.set_shader_parameter("cloud_color", Color(0.94, 0.82, 0.64))
				_sky_mat.set_shader_parameter("sun_glow_color", Color(1.0, 0.78, 0.45))
				_sky_mat.set_shader_parameter("cloud_density", 0.54)
				_sky_mat.set_shader_parameter("star_intensity", 0.0)
			if _sun:
				_sun.rotation_degrees = Vector3(-24.0, -40.0, 0.0)
				_sun.light_color = Color(1.0, 0.84, 0.58)
				_sun.light_energy = 2.15
			env.ambient_light_energy = 0.36
			env.fog_light_color = Color(0.50, 0.54, 0.46)
			env.fog_density = 0.0044
			env.fog_sun_scatter = 0.35
			env.volumetric_fog_albedo = Color(0.54, 0.58, 0.50)
			env.volumetric_fog_density = 0.007

		TimePreset.DAY:
			if _sky_mat:
				_sky_mat.set_shader_parameter("sky_top_color", Color(0.18, 0.36, 0.48))
				_sky_mat.set_shader_parameter("sky_horizon_color", Color(0.58, 0.68, 0.66))
				_sky_mat.set_shader_parameter("cloud_color", Color(0.86, 0.90, 0.88))
				_sky_mat.set_shader_parameter("sun_glow_color", Color(1.0, 0.95, 0.82))
				_sky_mat.set_shader_parameter("cloud_density", 0.48)
				_sky_mat.set_shader_parameter("star_intensity", 0.0)
			if _sun:
				_sun.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
				_sun.light_color = Color(0.98, 0.96, 0.88)
				_sun.light_energy = 2.2
			env.ambient_light_energy = 0.42
			env.fog_light_color = Color(0.48, 0.58, 0.55)
			env.fog_density = 0.0040
			env.fog_sun_scatter = 0.25
			env.volumetric_fog_density = 0.005

		TimePreset.MIST:
			if _sky_mat:
				_sky_mat.set_shader_parameter("sky_top_color", Color(0.24, 0.31, 0.33))
				_sky_mat.set_shader_parameter("sky_horizon_color", Color(0.46, 0.54, 0.51))
				_sky_mat.set_shader_parameter("cloud_color", Color(0.62, 0.68, 0.66))
				_sky_mat.set_shader_parameter("cloud_density", 0.72)
				_sky_mat.set_shader_parameter("star_intensity", 0.0)
			if _sun:
				_sun.rotation_degrees = Vector3(-34.0, -25.0, 0.0)
				_sun.light_color = Color(0.82, 0.88, 0.86)
				_sun.light_energy = 1.25
			env.ambient_light_energy = 0.46
			env.fog_light_color = Color(0.40, 0.48, 0.45)
			env.fog_density = 0.0090
			env.fog_sun_scatter = 0.20
			env.volumetric_fog_density = 0.014

		TimePreset.NIGHT:
			if _sky_mat:
				_sky_mat.set_shader_parameter("sky_top_color", Color(0.02, 0.04, 0.08))
				_sky_mat.set_shader_parameter("sky_horizon_color", Color(0.07, 0.12, 0.16))
				_sky_mat.set_shader_parameter("cloud_color", Color(0.12, 0.18, 0.24))
				_sky_mat.set_shader_parameter("sun_glow_color", Color(0.55, 0.70, 0.90))
				_sky_mat.set_shader_parameter("cloud_density", 0.36)
				_sky_mat.set_shader_parameter("star_intensity", 0.95)
			if _sun:
				_sun.rotation_degrees = Vector3(-32.0, 125.0, 0.0)
				_sun.light_color = Color(0.42, 0.56, 0.82)
				_sun.light_energy = 0.48
			env.ambient_light_energy = 0.16
			env.fog_light_color = Color(0.07, 0.11, 0.15)
			env.fog_density = 0.0052
			env.fog_sun_scatter = 0.10
			env.volumetric_fog_albedo = Color(0.08, 0.13, 0.18)
			env.volumetric_fog_density = 0.008

	_sync_water_reflection(preset)


func _sync_water_reflection(preset: TimePreset) -> void:
	if not _water_mesh:
		return
	var wmat := _water_mesh.material_override as ShaderMaterial
	if not wmat:
		return
	var reflect := Color(0.46, 0.56, 0.52, 1.0)
	match preset:
		TimePreset.GOLDEN:
			reflect = Color(0.36, 0.48, 0.50, 1.0)
		TimePreset.DAY:
			reflect = Color(0.32, 0.50, 0.56, 1.0)
		TimePreset.MIST:
			reflect = Color(0.38, 0.46, 0.44, 1.0)
		TimePreset.NIGHT:
			reflect = Color(0.06, 0.10, 0.15, 1.0)
	wmat.set_shader_parameter("sky_reflect_color", reflect)
	wmat.set_shader_parameter("high_quality", SettingsManager.water_quality >= 1)


func _apply_quality_settings() -> void:
	if not _world_env or not _world_env.environment:
		return
	var env := _world_env.environment
	env.glow_enabled = SettingsManager.bloom_enabled and (not SettingsManager.reduced_flashing)
	env.adjustment_enabled = true
	env.adjustment_brightness = SettingsManager.brightness
	env.ssao_enabled = SettingsManager.ssao_enabled
	env.ssil_enabled = SettingsManager.ssil_enabled
	env.volumetric_fog_enabled = SettingsManager.fog_quality >= 2
	env.fog_enabled = SettingsManager.fog_quality >= 1
	if _sun:
		_sun.shadow_enabled = SettingsManager.shadow_quality >= 1
		_sun.directional_shadow_max_distance = 72.0 if SettingsManager.shadow_quality == 1 else 135.0
	_sync_water_reflection(current_preset)
