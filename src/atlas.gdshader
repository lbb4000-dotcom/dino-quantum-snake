shader_type canvas_item;
render_mode unshaded;
void vertex() {
	UV.y = 1.0 - UV.y;
	UV.x = (clamp(UV.x,0.01,0.99)+floor(INSTANCE_CUSTOM.r*3.0+0.5))*0.25;
}
