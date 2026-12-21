shader_type canvas_item;

uniform bool retro_enabled = true;
uniform bool dither_enabled = true;
uniform float color_levels : hint_range(8.0, 64.0) = 40.0;
uniform float dither_strength : hint_range(0.0, 1.5) = 0.32;
uniform float film_grain_strength : hint_range(0.0, 0.15) = 0.018;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.20;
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

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	if (!retro_enabled) {
		COLOR = tex;
	} else {
		col = clamp((col - 0.5) * 1.06 + 0.5, 0.0, 1.0);

		if (dither_enabled) {
			vec2 dither_pos = floor(FRAGCOORD.xy / max(1.0, pixel_grid_scale));
			float threshold = bayer4x4(dither_pos) * dither_strength / color_levels;
			col = floor((col + threshold) * color_levels + 0.5) / color_levels;
		}

		if (film_grain_strength > 0.001) {
			float grain = (hash12(FRAGCOORD.xy + vec2(fract(TIME * 17.0) * 100.0)) - 0.5) * film_grain_strength;
			col += grain;
		}

		vec2 centered = UV - vec2(0.5);
		float vig = 1.0 - dot(centered, centered) * vignette_strength * 2.0;
		col *= clamp(vig, 0.5, 1.0);

		COLOR = vec4(clamp(col, 0.0, 1.0), tex.a);
	}
}
