class_name AtmosphereController
extends Node
## Controls retro sky shader, sun/moon lighting, volumetric/distance fog, and time-of-day presets.

enum TimePreset { GOLDEN, DAY, MIST, NIGHT }

@export var current_preset: TimePreset = TimePreset.GOLDEN

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _sky_mat: ShaderMaterial


func setup(world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	_world_env = world_env
	_sun = sun
	if _world_env and _world_env.environment and _world_env.environment.sky:
		_sky_mat = _world_env.environment.sky.sky_material as ShaderMaterial
	apply_preset(current_preset)
	SettingsManager.settings_changed.connect(_apply_quality_settings)
	_apply_quality_settings()


func apply_preset(preset: TimePreset) -> void:
	current_preset = preset
	if not _world_env or not _world_env.environment:
		return
	var env := _world_env.environment

	match preset:
		TimePreset.GOLDEN:
			if _sky_mat:
				_sky_mat.set_shader_parameter("sky_top_color", Color(0.12, 0.24, 0.34))
				_sky_mat.set_shader_parameter("sky_horizon_color", Color(0.66, 0.62, 0.50))
				_sky_mat.set_shader_parameter("cloud_color", Color(0.92, 0.82, 0.66))
				_sky_mat.set_shader_parameter("sun_glow_color", Color(1.0, 0.78, 0.45))
				_sky_mat.set_shader_parameter("cloud_density", 0.54)
				_sky_mat.set_shader_parameter("star_intensity", 0.0)
			if _sun:
				_sun.rotation_degrees = Vector3(-24.0, -40.0, 0.0)
				_sun.light_color = Color(1.0, 0.84, 0.60)
				_sun.light_energy = 2.05
			env.ambient_light_energy = 0.38
			env.fog_light_color = Color(0.50, 0.54, 0.46)
			env.fog_density = 0.0046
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
				_sun.light_energy = 2.15
			env.ambient_light_energy = 0.44
			env.fog_light_color = Color(0.48, 0.58, 0.55)
			env.fog_density = 0.0042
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
			env.ambient_light_energy = 0.48
			env.fog_light_color = Color(0.40, 0.48, 0.45)
			env.fog_density = 0.0095
			env.volumetric_fog_density = 0.015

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
				_sun.light_energy = 0.46
			env.ambient_light_energy = 0.16
			env.fog_light_color = Color(0.07, 0.11, 0.15)
			env.fog_density = 0.0055
			env.volumetric_fog_albedo = Color(0.08, 0.13, 0.18)
			env.volumetric_fog_density = 0.008


func _apply_quality_settings() -> void:
	if not _world_env or not _world_env.environment:
		return
	var env := _world_env.environment
	env.glow_enabled = SettingsManager.bloom_enabled
	env.ssao_enabled = SettingsManager.ssao_enabled
	env.volumetric_fog_enabled = SettingsManager.fog_quality >= 2
	env.fog_enabled = SettingsManager.fog_quality >= 1
	if _sun:
		_sun.shadow_enabled = SettingsManager.shadow_quality >= 1
		_sun.directional_shadow_max_distance = 65.0 if SettingsManager.shadow_quality == 1 else 135.0
