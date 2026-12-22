shader_type canvas_item;
render_mode unshaded;
uniform float charge : hint_range(0,1);
void fragment(){
	vec2 v = UV-vec2(0.5);
	float d = length(v);
	float a = fract(atan(v.x,-v.y)/6.2831853+1.0);
	float alpha = smoothstep(0.426,0.435,d)*(1.0-smoothstep(0.479,0.49,d));
	COLOR = vec4(COLOR.rgb, COLOR.a*alpha*(a<charge?1.0:0.14));
}
