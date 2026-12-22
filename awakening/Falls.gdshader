shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable,filter_linear_mipmap;
varying float phase;
void vertex(){
	phase=MODEL_MATRIX[3].x*3.1;
	VERTEX.x+=sin(VERTEX.y*.93+phase+TIME*1.4)*.12;
	VERTEX.z+=sin(VERTEX.y*1.3+phase+TIME*2.)*.17;
}
void fragment(){
	vec2 p = UV;
	float t = TIME*.38+phase;
	float flow = p.y*.64+p.y*p.y*.36;
	vec2 q = vec2(p.x*.41,flow*1.24-t);
	float a = texture(noise_map,q*vec2(.92,.35)).r;
	float b = texture(noise_map,q*vec2(1.7,.81)+vec2(a*.072,t*.21)).b;
	float c = texture(noise_map,q*vec2(2.7,1.69)+vec2(b*.067,t*.26)).r;
	float spray = clamp(.72*a+.64*b+.4*c-.37,0.,1.);
	float edge = min(p.x,1.-p.x)+.14*(b-.48);
	float mask = smoothstep(.005,.28,edge)*smoothstep(0.,.06,p.y)*smoothstep(0.,.14,1.-p.y);
	ALBEDO = mix(vec3(.064,.13,.15),vec3(.62,.72,.74),spray);
	EMISSION=ALBEDO*.19;
	ALPHA=mask*(.25+.56*spray);
}
