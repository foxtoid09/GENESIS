shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_linear;
void fragment() {
	vec2 d = (UV - vec2(.5,.37))*vec2(1.45,1.);
	float edge = smoothstep(.15,.66,length(d));
	vec2 r = SCREEN_PIXEL_SIZE * (1.+3.*edge);
	vec3 blur = texture(frame,SCREEN_UV + r).rgb + texture(frame,SCREEN_UV - r).rgb
		+ texture(frame,SCREEN_UV + vec2(-r.x,r.y)).rgb + texture(frame,SCREEN_UV + vec2(r.x,-r.y)).rgb;
	COLOR = vec4(.25*blur*(1.-edge*.48),COLOR.a*edge);
}
