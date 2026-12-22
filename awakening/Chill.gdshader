shader_type canvas_item;
void fragment(){
	vec2 p = abs(UV*2.-1.);
	float edge = smoothstep(.52,1.22,length(p*vec2(.94,1.)));
	COLOR = vec4(.18,.39,.62,edge*.37*COLOR.a);
}
