shader_type canvas_item;
render_mode unshaded;
void vertex() {
    UV.y = 1.0 - UV.y;
    UV.x = (clamp(UV.x, 0.02, 0.98) + floor(INSTANCE_CUSTOM.r * 10.0 + 0.5)) * 0.1;
}
