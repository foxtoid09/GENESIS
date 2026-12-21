shader_type canvas_item;

uniform bool dither_enabled = true;
uniform float color_levels : hint_range(8.0, 64.0) = 38.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 0.36;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.22;
uniform float pixel_grid_scale : hint_range(1.0, 4.0) = 1.0;

float bayer4x4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int index = x + y * 4;
	float m[16] = float[16](
		0.0,  8.0,  2.0, 10.0,
		12.0, 4.0, 14.0,  6.0,
		3.0, 11.0,  1.0,  9.0,
		15.0, 7.0, 13.0,  5.0
	);
	return (m[index] / 16.0) - 0.5;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;

	// Subtle contrast punch so shadows stay grounded rather than muddy grey
	col = clamp((col - 0.5) * 1.06 + 0.5, 0.0, 1.0);

	if (dither_enabled) {
		vec2 dither_pos = floor(FRAGCOORD.xy / max(1.0, pixel_grid_scale));
		float threshold = bayer4x4(dither_pos) * dither_strength / color_levels;
		col = floor((col + threshold) * color_levels + 0.5) / color_levels;
	}

	vec2 centered = UV - vec2(0.5);
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 2.0;
	col *= clamp(vig, 0.5, 1.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
}
