shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float wind_strength : hint_range(0.0, 0.35) = 0.09;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.6;
uniform float cloud_shadow_strength : hint_range(0.0, 0.4) = 0.20;

varying float shadow;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The cloud field is much wider than a branch. Interpolate it across leaf cards.
	vec2 cp = wp.xz * 0.022 + vec2(TIME * 0.012, TIME * 0.005);
	float cloud = sin(cp.x + cos(cp.y * 1.3)) * cos(cp.y - sin(cp.x * 0.8));
	shadow = 1.0 - smoothstep(0.18, 0.72, cloud) * cloud_shadow_strength;
	// World-space wind gust wave + local high-frequency flutter anchored by UV.y
	float sway_mask = clamp(1.0 - UV.y, 0.0, 1.0);
	float gust = sin(TIME * wind_speed * 0.7 + wp.x * 0.12 + wp.z * 0.09);
	float flutter = sin(TIME * wind_speed * 2.1 + wp.x * 1.4 + wp.z * 1.2) * 0.35;
	float disp = (gust + flutter) * wind_strength * sway_mask;
	VERTEX.x += disp;
	VERTEX.z += disp * 0.55;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_tint * vec4(COLOR.rgb, 1.0);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ALBEDO = tex.rgb * shadow;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	BACKLIGHT = tex.rgb * 0.28;
}
