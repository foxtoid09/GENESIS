shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D tex_moss : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_moss_n : hint_normal, filter_linear, repeat_enable;
uniform sampler2D tex_soil : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_soil_n : hint_normal, filter_linear, repeat_enable;
uniform sampler2D tex_gravel : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_gravel_n : hint_normal, filter_linear, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_rock_n : hint_normal, filter_linear, repeat_enable;
uniform sampler2D tex_detail_n : hint_normal, filter_linear, repeat_enable;

uniform float uv_scale_ground = 0.22;
uniform float uv_scale_rock = 0.16;
uniform float detail_uv_scale = 0.85;
uniform float parallax_depth : hint_range(0.0, 0.05) = 0.015;
uniform float cloud_shadow_strength : hint_range(0.0, 0.5) = 0.22;
uniform float vertex_snap_res : hint_range(0.0, 320.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

vec2 rotated_uv(vec2 uv) {
	return vec2(uv.x * 0.866 - uv.y * 0.5, uv.x * 0.5 + uv.y * 0.866) * 0.43;
}

vec4 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = abs(wn);
	w = pow(w, vec3(4.0));
	w /= max(0.001, w.x + w.y + w.z);
	return texture(tex, wp.zy * sc) * w.x
		+ texture(tex, wp.xz * sc) * w.y
		+ texture(tex, wp.xy * sc) * w.z;
}

vec4 sample_triplanar_n(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = abs(wn);
	w = pow(w, vec3(4.0));
	w /= max(0.001, w.x + w.y + w.z);
	return texture(tex, wp.zy * sc) * w.x
		+ texture(tex, wp.xz * sc) * w.y
		+ texture(tex, wp.xy * sc) * w.z;
}

float cloud_shadow_factor(vec2 xz) {
	vec2 p = xz * 0.022 + vec2(TIME * 0.012, TIME * 0.005);
	float c = sin(p.x + cos(p.y * 1.3)) * cos(p.y - sin(p.x * 0.8));
	return 1.0 - smoothstep(0.18, 0.72, c) * cloud_shadow_strength;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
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
	vec3 wn = normalize(v_world_norm);
	// Lightweight 2-tap height parallax offset using moss normal height approximation
	vec2 uv_g = v_world_pos.xz * uv_scale_ground;
	if (parallax_depth > 0.001) {
		vec3 view_dir = normalize(VIEW);
		float h_approx = texture(tex_detail_n, v_world_pos.xz * detail_uv_scale).b;
		uv_g += view_dir.xy * (1.0 - h_approx) * parallax_depth;
	}
	vec2 uv_g2 = rotated_uv(uv_g);

	float w_trail = clamp(COLOR.r, 0.0, 1.0);
	float w_soil = clamp(COLOR.g, 0.0, 1.0);
	float w_mud = clamp(COLOR.b, 0.0, 1.0);
	float w_slope = clamp((1.0 - wn.y - 0.14) * 3.2, 0.0, 1.0);
	float w_high_rock = clamp((v_world_pos.y - 6.5) * 0.14, 0.0, 0.55);

	// Macro world-space variation to break up large-scale color uniformity
	float macro = 0.88 + 0.22 * sin(v_world_pos.x * 0.075 + cos(v_world_pos.z * 0.065));

	vec3 c_moss = mix(texture(tex_moss, uv_g).rgb, texture(tex_moss, uv_g2).rgb, 0.42) * macro;
	vec3 n_moss = mix(texture(tex_moss_n, uv_g).rgb, texture(tex_moss_n, uv_g2).rgb, 0.42);

	vec2 uv_s = uv_g * 1.15;
	vec2 uv_s2 = rotated_uv(uv_s);
	vec3 c_soil = mix(texture(tex_soil, uv_s).rgb, texture(tex_soil, uv_s2).rgb, 0.42);
	vec3 n_soil = mix(texture(tex_soil_n, uv_s).rgb, texture(tex_soil_n, uv_s2).rgb, 0.42);

	vec2 uv_gr = uv_g * 1.35;
	vec2 uv_gr2 = rotated_uv(uv_gr);
	vec3 c_grav = mix(texture(tex_gravel, uv_gr).rgb, texture(tex_gravel, uv_gr2).rgb, 0.42);
	vec3 n_grav = mix(texture(tex_gravel_n, uv_gr).rgb, texture(tex_gravel_n, uv_gr2).rgb, 0.42);

	vec3 c_rock = sample_triplanar(tex_rock, v_world_pos, wn, uv_scale_rock).rgb;
	vec3 n_rock = sample_triplanar_n(tex_rock_n, v_world_pos, wn, uv_scale_rock).rgb;

	// Procedural moss accumulation on flatter high rock ledges
	float moss_acc = clamp((wn.y - 0.72) * 2.5, 0.0, 0.55) * (1.0 - w_trail);
	c_rock = mix(c_rock, c_moss * 0.9, moss_acc * 0.5);

	vec3 col = mix(c_moss, c_soil, w_soil);
	vec3 nrm = mix(n_moss, n_soil, w_soil);

	col = mix(col, c_grav, clamp(w_trail + w_mud * 0.9, 0.0, 1.0));
	nrm = mix(nrm, n_grav, clamp(w_trail + w_mud * 0.9, 0.0, 1.0));
	col *= mix(1.0, 0.66, w_mud);

	float rock_blend = clamp(w_slope + w_high_rock * (1.0 - w_trail), 0.0, 1.0);
	col = mix(col, c_rock, rock_blend);
	nrm = mix(nrm, n_rock, rock_blend);

	// Detail normal blend + subtle drifting cloud shadows
	vec3 det_n = texture(tex_detail_n, v_world_pos.xz * detail_uv_scale).rgb;
	nrm = normalize(mix(nrm, det_n, 0.25));
	col *= cloud_shadow_factor(v_world_pos.xz);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = mix(0.92, 0.58, w_mud * (1.0 - rock_blend));
	METALLIC = 0.02;
}
