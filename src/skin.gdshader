shader_type canvas_item;
render_mode unshaded;
uniform vec4 dye : source_color;
uniform bool flip;
// Detailed painted artwork opts in: only red lacquer plates pass the gate, so warm gold
// (where R barely exceeds G) and ivory/cyan highlights stay intact. Flat arena art keeps
// the original broad response because this uniform defaults to false.
uniform bool preserve_warm = false;
void vertex(){
	if(flip){ UV.y=1.0-UV.y; }
}
void fragment(){
	vec3 p=COLOR.rgb;
	float weight;
	if(preserve_warm){
		weight=smoothstep(.19,.36,p.r-max(p.g,p.b));
	}else{
		weight=smoothstep(.04,.31,p.r-max(p.g,p.b));
	}
	COLOR.rgb=mix(p,dye.rgb*p.r+vec3(p.g*.22),weight);
}
