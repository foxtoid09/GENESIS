shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin_tex : source_color, repeat_enable;
uniform sampler2D stone_tex : source_color, repeat_enable;
uniform sampler2D stone_n : hint_normal, repeat_enable;
uniform sampler2D flake : repeat_enable;
uniform float shed = 0.;
void fragment(){
	vec2 uv=UV2*1.84;
	vec3 skin=texture(skin_tex,UV*2.4).rgb*vec3(.93,.79,.74);
	ALBEDO = skin;
	NORMAL_MAP = vec3(.5,.5,1.);
	float mask = 0.;
	if (shed < 1.) {
		float grain=texture(flake,uv*.84).r*.77+texture(flake,uv*2.7).r*.23;
		float line=.5+.47*shed;
		mask=smoothstep(line-.054,line+.041,grain)*(1.-smoothstep(.78,1.,shed));
		vec3 rock=texture(stone_tex,uv).rgb;
		float crack=texture(flake,uv*2.63).g;
		float cavity=smoothstep(.01,.195,crack);
		vec3 ash=vec3(.127,.149,.17)*(.34+dot(rock,vec3(.85)))*(.19+.81*cavity);
		ALBEDO=mix(skin,ash,mask);
		NORMAL_MAP=texture(stone_n,uv).rgb;
		NORMAL_MAP_DEPTH=mask*1.24;
	}
	ROUGHNESS=mix(.82,.99,mask);
	RIM=.23;
	RIM_TINT=.67;
}
