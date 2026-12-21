shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 ray_color : source_color = vec4(1.0, 0.86, 0.58, 1.0);
uniform float ray_intensity : hint_range(0.0, 0.3) = 0.065;

void fragment() {
	// Soft Fresnel lateral falloff so cylinder silhouette edges vanish completely
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	// Vertical smooth fade at top & bottom of shaft
	float v_fade = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.50, UV.y);

	// Soft depth fade against terrain/objects
	float raw_d = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_d, 1.0);
	vec4 view_p = INV_PROJECTION_MATRIX * ndc;
	view_p.xyz /= max(0.0001, view_p.w);
	float depth_diff = max(0.0, (-view_p.z) - (-VERTEX.z));
	float soft_d = smoothstep(0.0, 2.2, depth_diff);

	float alpha = fresnel * v_fade * soft_d * ray_intensity;
	ALBEDO = ray_color.rgb * alpha;
	ALPHA = alpha;
}
