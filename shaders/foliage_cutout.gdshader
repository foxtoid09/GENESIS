shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float wind_strength : hint_range(0.0, 0.3) = 0.07;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.8;

void vertex() {
	// Gentle breeze sway anchored at blade roots (UV.y == 1.0 at bottom)
	float sway_mask = clamp(1.0 - UV.y, 0.0, 1.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = TIME * wind_speed + world_pos.x * 0.65 + world_pos.z * 0.55;
	VERTEX.x += sin(phase) * wind_strength * sway_mask;
	VERTEX.z += cos(phase * 0.8) * wind_strength * 0.6 * sway_mask;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_tint;
	if (tex.a < alpha_scissor) {
		discard;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
