shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.9;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.1;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform float moss_top_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vertex_snap_res : hint_range(0.0, 320.0) = 0.0;
uniform float affine_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool use_vertex_color = false;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec2 v_affine_uv;
varying float v_clip_w;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_clip_w = max(0.001, clip.w);
	v_affine_uv = UV * v_clip_w;
	if (vertex_snap_res > 1.0) {
		vec4 snapped = clip;
		snapped.xyz = clip.xyz / clip.w;
		vec2 grid = vec2(vertex_snap_res, vertex_snap_res * 0.75);
		snapped.xy = floor(grid * snapped.xy + 0.5) / grid;
		snapped.xyz *= clip.w;
		clip = snapped;
	}
	POSITION = clip;
}

void fragment() {
	vec2 persp_uv = UV;
	vec2 aff_uv = v_affine_uv / v_clip_w;
	// Blend between clean perspective UVs and linear screen-space-like affine warp
	vec2 uv = mix(persp_uv, aff_uv + (dFdx(v_affine_uv) + dFdy(v_affine_uv)) * 0.04, affine_strength) * uv_scale;

	vec4 tex = texture(albedo_tex, uv) * albedo_tint;
	if (use_vertex_color) {
		tex.rgb *= COLOR.rgb;
	}

	// Procedural moss accumulation on upward-facing exterior surfaces for seamless rock/ruin grounding
	if (moss_top_strength > 0.01) {
		float up = clamp((normalize(v_world_norm).y - 0.45) * 2.2, 0.0, 1.0);
		float patch_n = 0.5 + 0.5 * sin(v_world_pos.x * 1.8 + cos(v_world_pos.z * 1.6));
		float m = up * patch_n * moss_top_strength;
		tex.rgb = mix(tex.rgb, vec3(0.16, 0.28, 0.13), m);
	}

	ALBEDO = tex.rgb;
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	ROUGHNESS = clamp(roughness_val + 0.1 * sin(v_world_pos.x * 0.7 + v_world_pos.z * 0.9), 0.1, 0.98);
	METALLIC = metallic_val;
	EMISSION = emission_color.rgb * emission_energy;
}
