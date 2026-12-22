shader_type canvas_item;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap;
uniform float reveal = 1.;
uniform float sweep = 2.;
uniform float dissolve = 0.;
uniform float center = .5;
uniform float span = .5;
void fragment(){
	vec2 p = FRAGCOORD.xy;
	vec3 stone = texture(mineral,p*.004).rgb;
	float grit = texture(mineral,p*.037).r;
	float x = (SCREEN_UV.x-center)/span+.5;
	float field = clamp(.45*stone.r+.35*grit+.2*x,0.,1.);
	float ink = smoothstep(field-.08,field+.04,reveal*1.18-.1);
	ink *= 1.-smoothstep(field-.05,field+.05,dissolve*1.2-.1);
	float flash = 1.-smoothstep(.0,.22,abs(sweep-x+.03*stone.g));
	vec3 slate = vec3(.16,.18,.19)+.21*grit+.06*stone.g;
	vec3 gold = mix(slate,vec3(1.,.94,.78),smoothstep(-.12,.08,sweep-x));
	gold += flash*vec3(.55,.32,.08)*(.4+stone.g);
	COLOR = vec4(gold,COLOR.a*ink);
}
