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

uniform float uv_scale_ground = 0.22;
uniform float uv_scale_rock = 0.16;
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
	vec2 uv_g = v_world_pos.xz * uv_scale_ground;
	vec2 uv_g2 = rotated_uv(uv_g);
	vec3 wn = normalize(v_world_norm);

	float w_trail = clamp(COLOR.r, 0.0, 1.0);
	float w_soil = clamp(COLOR.g, 0.0, 1.0);
	float w_mud = clamp(COLOR.b, 0.0, 1.0);
	float w_slope = clamp((1.0 - wn.y - 0.14) * 3.2, 0.0, 1.0);

	vec3 c_moss = mix(texture(tex_moss, uv_g).rgb, texture(tex_moss, uv_g2).rgb, 0.42);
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

	vec3 col = mix(c_moss, c_soil, w_soil);
	vec3 nrm = mix(n_moss, n_soil, w_soil);

	col = mix(col, c_grav, clamp(w_trail + w_mud * 0.9, 0.0, 1.0));
	nrm = mix(nrm, n_grav, clamp(w_trail + w_mud * 0.9, 0.0, 1.0));

	col *= mix(1.0, 0.68, w_mud);

	col = mix(col, c_rock, w_slope);
	nrm = mix(nrm, n_rock, w_slope);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = mix(0.92, 0.62, w_mud * (1.0 - w_slope));
	METALLIC = 0.02;
}
