shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.1;
uniform vec4 emission_color : source_color = vec4(0.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform float vertex_snap_res : hint_range(0.0, 320.0) = 0.0;
uniform bool use_vertex_color = false;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (vertex_snap_res > 1.0) {
		vec4 snapped = clip;
		snapped.xyz = clip.xyz / clip.w;
		vec2 grid = vec2(vertex_snap_res, vertex_snap_res * 0.75);
		snapped.xy = floor(grid * snapped.xy + 0.5) / grid;
		snapped.xyz *= clip.w;
		clip = snapped;
	}
	POSITION = clip;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_tex, uv) * albedo_tint;
	if (use_vertex_color) {
		tex.rgb *= COLOR.rgb;
	}
	ALBEDO = tex.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	EMISSION = emission_color.rgb * emission_energy;
}
