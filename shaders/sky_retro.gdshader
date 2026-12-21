shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.12, 0.22, 0.30);
uniform vec3 sky_horizon_color : source_color = vec3(0.56, 0.64, 0.56);
uniform vec3 ground_color : source_color = vec3(0.12, 0.15, 0.13);
uniform vec3 cloud_color : source_color = vec3(0.76, 0.80, 0.74);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.82, 0.55);
uniform float cloud_speed = 0.008;
uniform float cloud_density : hint_range(0.0, 1.0) = 0.52;
uniform float star_intensity : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, -1.0, 1.0);

	vec3 col = mix(sky_horizon_color, sky_top_color, pow(max(0.0, elev), 0.58));
	if (elev < 0.0) {
		col = mix(sky_horizon_color, ground_color, clamp(-elev * 4.0, 0.0, 1.0));
	}

	// Stylized drifting cloud bands above horizon
	if (elev > 0.02) {
		vec2 cloud_uv = dir.xz / (elev + 0.22) * 1.45 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = fbm(cloud_uv);
		float mask = smoothstep(1.0 - cloud_density, 1.0 - cloud_density + 0.24, n);
		mask *= smoothstep(0.02, 0.20, elev);
		// Quantize cloud shade softly for retro sky charm
		float band = floor(mask * 4.0 + 0.5) / 4.0;
		col = mix(col, cloud_color, band * 0.65);
	}

	// Sun disc & warm halo
	float sun_dot = max(0.0, dot(dir, LIGHT0_DIRECTION));
	col += sun_glow_color * pow(sun_dot, 12.0) * 0.35;
	col += sun_glow_color * smoothstep(0.997, 0.9992, sun_dot) * 1.4;

	// Night stars (crisp pinpoint grid)
	if (star_intensity > 0.01 && elev > 0.05) {
		vec2 star_grid = floor(dir.xz / (elev + 0.35) * 320.0);
		float s = hash21(star_grid);
		if (s > 0.994) {
			col += vec3(0.85, 0.92, 1.0) * star_intensity * smoothstep(0.05, 0.28, elev);
		}
	}

	COLOR = col;
}
