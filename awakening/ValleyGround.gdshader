shader_type spatial;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 p = pos.xz;
	vec3 grass = texture(moss,p*.154).rgb;
	vec3 soil = texture(dirt,p*.29).rgb;
	float bank = abs(p.y+33.+3.*sin(p.x*.145));
	float trail = abs(bank - 12.4 + .66*sin(p.x*.65)+.18*sin(p.x*1.71));
	float broken = smoothstep(.07,.49,soil.r+.3*grass.g);
	float worn = 1.-smoothstep(.16,1.46,trail-.27*broken);
	float valley_mask = (1.-smoothstep(25.,36.,abs(p.x))) * (1.-smoothstep(3.,5.,pos.y));
	float path = valley_mask*clamp(worn*.72 + .36*broken + .41*(1.-smoothstep(.1,1.25,pos.y)),0.,1.);
	ALBEDO = mix(grass*vec3(.54,.405,.245),soil*vec3(1.08,1.04,.96),path);
	ROUGHNESS = .96;
}
