shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never;
uniform float strength = 0.;
uniform bool stars = false;
varying float pulse;
void vertex(){
	float seed = float(INSTANCE_ID)*3.817;
	vec3 point = MODEL_MATRIX[3].xyz;
	float size = .13 + .045*sin(seed);
	if(stars){
		point += CAMERA_POSITION_WORLD;
		size = .19+.116*cos(seed*1.78);
		pulse = .75 + .18*sin(TIME*1.2+seed);
	}else{
		point += vec3(sin(TIME*.48+seed),.32*cos(TIME*.73+seed*7.),cos(TIME*.36+seed));
		pulse = pow(.5+.5*sin(TIME*1.6+seed),2.);
	}
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(point,1.) + vec4(VERTEX.xy*size,0.,0.));
}
void fragment(){
	float r = length(UV-.5);
	float core = 1.-smoothstep(.065,stars ? .42 : .17,r);
	ALBEDO = stars ? vec3(2.9,3.,3.5) : vec3(3.8,3.35,.59);
	ALPHA = strength*pulse*(core+.24*(1.-smoothstep(.1,.5,r)));
}
