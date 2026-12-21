shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.30, 0.28, 0.82);
uniform vec4 deep_color : source_color = vec4(0.05, 0.12, 0.14, 0.94);
uniform float wave_speed = 0.65;
uniform float ripple_scale = 5.5;

void vertex() {
	float t = TIME * wave_speed;
	VERTEX.y += sin(VERTEX.x * 2.1 + t * 2.2) * 0.012 + cos(VERTEX.z * 2.4 - t * 1.8) * 0.010;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 uv1 = UV * ripple_scale + vec2(t * 0.22, t * 0.34);
	vec2 uv2 = UV * (ripple_scale * 1.8) + vec2(-t * 0.26, t * 0.18);
	float r1 = sin(uv1.x * 6.2831 + cos(uv1.y * 6.2831)) * 0.5 + 0.5;
	float r2 = cos(uv2.y * 6.2831 + sin(uv2.x * 6.2831)) * 0.5 + 0.5;
	float ripple = (r1 + r2) * 0.5;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple * 0.45 + fresnel * 0.65, 0.0, 1.0));
	col += vec3(0.12, 0.16, 0.14) * smoothstep(0.76, 0.96, ripple);

	ALBEDO = col;
	ALPHA = mix(shallow_color.a, deep_color.a, 0.5 - fresnel * 0.3);
	ROUGHNESS = 0.16;
	METALLIC = 0.14;
}
