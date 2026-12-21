shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D water_normal_tex : hint_normal, filter_linear, repeat_enable;

uniform vec4 shallow_color : source_color = vec4(0.11, 0.27, 0.25, 0.66);
uniform vec4 deep_color : source_color = vec4(0.04, 0.12, 0.14, 0.92);
uniform vec4 foam_color : source_color = vec4(0.76, 0.84, 0.78, 0.85);
uniform float flow_speed = 0.35;
uniform float normal_scale = 2.8;
uniform float refraction_strength = 0.011;
uniform float depth_fade_dist = 0.90;

void vertex() {
	float t = TIME * flow_speed * 2.5;
	VERTEX.y += sin(VERTEX.x * 2.0 + t * 1.8) * 0.012 + cos(VERTEX.z * 2.4 - t * 1.4) * 0.010;
}

void fragment() {
	float t = TIME * flow_speed;
	// Flow-map directional UV advection along stream (+X) + layered counter normal
	vec2 uv1 = UV * normal_scale + vec2(-t * 0.45, t * 0.12);
	vec2 uv2 = UV * (normal_scale * 1.75) + vec2(-t * 0.25, -t * 0.16);
	vec3 n1 = texture(water_normal_tex, uv1).rgb;
	vec3 n2 = texture(water_normal_tex, uv2).rgb;
	vec3 blended_n = normalize(mix(n1, n2, 0.5) * 2.0 - 1.0);

	// Real depth difference via scene depth texture
	float scene_raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene_ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene_raw_depth, 1.0);
	vec4 scene_view = INV_PROJECTION_MATRIX * scene_ndc;
	scene_view.xyz /= max(0.0001, scene_view.w);
	float water_depth = max(0.0, (-scene_view.z) - (-VERTEX.z));

	float depth_t = clamp(water_depth / depth_fade_dist, 0.0, 1.0);
	float edge_fade = smoothstep(0.0, 0.14, water_depth);

	// Screen-space refraction distorted by surface normal
	vec2 refr_uv = clamp(SCREEN_UV + blended_n.xy * refraction_strength * edge_fade, vec2(0.002), vec2(0.998));
	vec3 bg_col = texture(screen_tex, refr_uv).rgb;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	vec3 water_col = mix(shallow_color.rgb, deep_color.rgb, depth_t);
	vec3 col = mix(bg_col * vec3(0.75, 0.88, 0.84), water_col, clamp(depth_t * 0.78 + fresnel * 0.42, 0.15, 0.94));

	// Shoreline animated foam where water meets mud/rock banks
	float foam_wave = sin(UV.x * 16.0 - t * 6.0) * 0.04;
	float foam = (1.0 - smoothstep(0.02, 0.22 + foam_wave, water_depth)) * edge_fade;
	col = mix(col, foam_color.rgb, clamp(foam * 0.75, 0.0, 0.85));

	ALBEDO = col;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.65;
	ALPHA = clamp(edge_fade * mix(shallow_color.a, deep_color.a, depth_t) + foam * 0.4, 0.0, 0.96);
	ROUGHNESS = 0.10;
	METALLIC = 0.18;
}
