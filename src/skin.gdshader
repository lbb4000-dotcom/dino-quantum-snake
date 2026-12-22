shader_type canvas_item;
render_mode unshaded;
uniform vec4 dye : source_color;
uniform bool flip;
void vertex(){
	if(flip){ UV.y=1.0-UV.y; }
}
void fragment(){
	vec3 p=COLOR.rgb;
	float weight=smoothstep(.04,.31,p.r-max(p.g,p.b));
	COLOR.rgb=mix(p,dye.rgb*p.r+vec3(p.g*.22),weight);
}
