shader_type spatial;
render_mode cull_disabled, unshaded;
uniform float night = 0.;
uniform sampler2D wave_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wave_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform bool cascade = false;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p = world.xz;
	vec2 a = texture(wave_a,p*.135+TIME*vec2(.034,.023)).xy*2.-1.;
	vec2 b = texture(wave_b,mat2(vec2(.7,.714),vec2(-.714,.7))*p*.226+TIME*vec2(-.016,.046)).xy*2.-1.;
	vec2 ripples = a*.28+b*.13;
	vec3 n = normalize(vec3(ripples.x,1.,ripples.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD-world);
	vec3 ray = reflect(-v,n);
	float facing = max(0.,dot(n,v));
	float fresnel = .035+.965*pow(1.-facing,5.);
	float cam_dist = length(CAMERA_POSITION_WORLD-world);
	float thickness = 0.65;
	float absorption = 0.305;
	vec3 bed = vec3(.08,.15,.12);
	if (cam_dist < 42.0) {
		float depth = textureLod(depth_tex,SCREEN_UV,0.).r;
		vec4 back = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
		if (abs(back.w) > 0.0001) {
			thickness = max(0.,VERTEX.z-back.z/back.w);
		}
		absorption = 1.-exp(-.56*thickness);
		bed = textureLod(scene,clamp(SCREEN_UV+ripples*.012*absorption,vec2(.002),vec2(.998)),0.).rgb;
	}
	vec3 water = mix(vec3(.049,.195,.131),vec3(.009,.062,.073),absorption);
	vec3 transmission = mix(bed*vec3(.67,.91,.77),water,.46+.54*absorption);
	// Project a reflected ray back into the opaque cliff and forest.
	vec3 sky = mix(vec3(.56,.69,.78),vec3(.27,.46,.62),smoothstep(.12,.8,ray.y));
	vec3 reflection = sky;
	if (cam_dist < 52.0 && ray.y < 0.55) {
		vec3 target = world+ray*max(4.,36.+p.y*.17);
		vec4 clip = PROJECTION_MATRIX*VIEW_MATRIX*vec4(target,1.);
		vec2 uv = clip.xy/clip.w*.5+.5;
		// Soften only reflected pixels instead of building a full screen mip chain.
		vec2 tap = vec2(1.25, .75) / VIEWPORT_SIZE;
		vec3 cliff = (textureLod(scene, uv - tap, 0.).rgb + textureLod(scene, uv + tap, 0.).rgb) * .5;
		reflection = mix(cliff,sky,smoothstep(.31,.55,ray.y));
	}
	float foam = (1.-smoothstep(.07,.68,thickness)) * smoothstep(-.12,.2,a.x+b.y*.52);
	float shine = pow(max(dot(ray,normalize(vec3(-.46,.4,-.8))),0.),150.);
	// Reflection, transmission and highlights already encode the lighting.
	vec3 surface = mix(transmission,reflection,min(.72,fresnel*.86));
	surface += vec3(.48,.58,.54)*foam*.62 + vec3(.51,.42,.26)*shine;
	ALBEDO = (surface + vec3(.005,.019,.023)) * mix(vec3(1.),vec3(.41,.52,.69),night);
	float cover = 1.;
	if (cascade) {
		vec2 border = min(UV, 1. - UV);
		float breakup = clamp(.055 * (a.y + b.x), -.05, .07);
		cover = smoothstep(0., .18 + breakup, border.x) * smoothstep(0., .19 - breakup, border.y);
		cover *= smoothstep(.0, .24, thickness);
		cover *= smoothstep(-.02, .28, world.y);
	}
	ALPHA = .98 * cover;
}
