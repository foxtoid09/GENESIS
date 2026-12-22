shader_type spatial;
render_mode cull_disabled;
uniform sampler2D rock : source_color,repeat_enable;
uniform sampler2D moss : source_color,repeat_enable;
uniform sampler2D cracks : repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 uv=vec2(p.x+p.z*.57,p.y+p.z*.22);
	vec3 mineral=texture(rock,uv*.58).rgb;
	vec3 mask=texture(cracks,uv*.71).rgb;
	float cover=smoothstep(.56,.76,mask.r+.23*n.y+.09*sin(p.y*7.));
	vec3 base=vec3(.33,.325,.295)*(.63+mineral.r*1.5);
	float seams=mix(.49,1.,smoothstep(.0,.064,mask.g));
	ALBEDO=mix(base*seams,texture(moss,uv*1.56).rgb*vec3(.65,.62,.48),cover);
	ROUGHNESS=.98;
}
