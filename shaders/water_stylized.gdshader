shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D water_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec4 shallow_color : source_color = vec4(0.04, 0.19, 0.16, 0.34);
uniform vec4 deep_color : source_color = vec4(0.015, 0.09, 0.11, 0.88);
uniform vec4 sky_reflect_color : source_color = vec4(0.28, 0.40, 0.42, 1.0);
uniform vec4 foam_color : source_color = vec4(0.72, 0.80, 0.75, 0.55);
uniform float flow_speed = 0.28;
uniform float normal_scale = 0.18;
uniform float refraction_strength = 0.006;
uniform float depth_fade_dist = 0.95;
uniform bool high_quality = true;
uniform bool debug_disable_effects = false;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * flow_speed * 2.2;
	VERTEX.y += sin(v_world_pos.x * 1.4 + t * 1.6) * 0.008 + cos(v_world_pos.z * 1.7 - t * 1.3) * 0.007;
}

void fragment() {
	if (debug_disable_effects) {
		ALBEDO = deep_color.rgb;
		ALPHA = 0.75;
		ROUGHNESS = 0.15;
		METALLIC = 0.0;
	} else {
		float t = TIME * flow_speed;
		vec2 w_uv = v_world_pos.xz * normal_scale;
		vec2 uv1 = w_uv + vec2(-t * 0.26, t * 0.08);
		vec2 uv2 = w_uv * 1.65 + vec2(-t * 0.15, -t * 0.11);

		vec3 n1 = texture(water_normal_tex, uv1).rgb;
		vec3 n2 = texture(water_normal_tex, uv2).rgb;
		vec3 n_tex = normalize(mix(n1, n2, 0.5));
		vec3 n_tangent = n_tex * 2.0 - 1.0;

		float water_depth = 0.45;
		float edge_fade = 1.0;
		vec3 refracted_bg = vec3(0.08, 0.14, 0.12);

		if (high_quality) {
			float raw_depth = texture(depth_tex, SCREEN_UV).r;
			vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
			if (abs(upos.w) > 0.00001) {
				vec3 pixel_pos = upos.xyz / upos.w;
				water_depth = max(0.0, VERTEX.z - pixel_pos.z);
			}
			edge_fade = smoothstep(0.0, 0.18, water_depth);
			vec2 refr_uv = clamp(SCREEN_UV + n_tangent.xy * refraction_strength * edge_fade, vec2(0.002), vec2(0.998));
			refracted_bg = texture(screen_tex, refr_uv).rgb;
		}

		float depth_t = clamp(water_depth / depth_fade_dist, 0.0, 1.0);
		float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);

		vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, depth_t);
		vec3 body_col = high_quality
			? mix(refracted_bg * vec3(0.66, 0.80, 0.75), water_tint, clamp(0.26 + depth_t * 0.64, 0.24, 0.90))
			: water_tint;

		vec3 col = mix(body_col, sky_reflect_color.rgb, clamp(fresnel * 0.24, 0.0, 0.28));

		// Soft shoreline foam band where water meets mud/rock banks
		float foam_wave = sin(v_world_pos.x * 2.4 - t * 4.5 + cos(v_world_pos.z * 2.0)) * 0.014;
		float foam = (1.0 - smoothstep(0.004, 0.058 + foam_wave, water_depth)) * edge_fade;
		col = mix(col, foam_color.rgb, clamp(foam * 0.36, 0.0, 0.42));

		ALBEDO = col;
		NORMAL_MAP = n_tex;
		NORMAL_MAP_DEPTH = 0.72;
		ALPHA = clamp(edge_fade * mix(shallow_color.a, deep_color.a, depth_t) + foam * 0.20, 0.0, 0.92);
		ROUGHNESS = 0.16;
		METALLIC = 0.0;
		SPECULAR = 0.38;
	}
}
