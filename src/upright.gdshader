shader_type canvas_item;
render_mode unshaded;
void vertex() {
	UV.y = 1.0 - UV.y;
}
