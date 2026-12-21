shader_type canvas_item;
// Smooth left-to-right dark obsidian gradient overlay keeping left navigation legible over 3D Overgrowth vista.

uniform vec4 obsidian_color : source_color = vec4(0.063, 0.090, 0.075, 1.0);
uniform float left_opacity : hint_range(0.0, 1.0) = 0.96;
uniform float mid_point : hint_range(0.1, 0.9) = 0.34;
uniform float fade_end : hint_range(0.2, 1.0) = 0.72;

void fragment() {
	float x = UV.x;
	float a = 0.0;
	if (x <= mid_point) {
		float t = clamp(x / max(0.001, mid_point), 0.0, 1.0);
		a = mix(left_opacity, left_opacity * 0.52, smoothstep(0.0, 1.0, t));
	} else {
		float t = clamp((x - mid_point) / max(0.001, fade_end - mid_point), 0.0, 1.0);
		a = mix(left_opacity * 0.52, 0.0, smoothstep(0.0, 1.0, t));
	}
	COLOR = vec4(obsidian_color.rgb, a);
}
