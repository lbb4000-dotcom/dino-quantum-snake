shader_type canvas_item;
render_mode unshaded, blend_add;
void vertex() {
	UV.y = 1.0 - UV.y;
}
