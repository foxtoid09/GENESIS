shader_type canvas_item;
void fragment(){
	float shade = .78 * (1.0-smoothstep(.12,.60,UV.x));
	shade += .17 * smoothstep(.35,.73,length(UV-.5));
	COLOR = vec4(.014,.057,.046,shade);
}
