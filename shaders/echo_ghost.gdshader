shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 echo_color : source_color = vec4(0.22, 0.94, 0.88, 0.55);
uniform float pulse_speed = 2.6;
uniform float alpha_scale = 1.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float scan = 0.72 + 0.28 * sin(FRAGCOORD.y * 0.45 - TIME * pulse_speed * 4.0);
	ALBEDO = echo_color.rgb * (0.45 + fresnel * 0.95) * scan;
	ALPHA = clamp((0.18 + fresnel * 0.58) * echo_color.a * alpha_scale, 0.0, 0.85);
}
