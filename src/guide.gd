extends "res://src/screen.gd"
func open() -> void:
	guide_page = 0
	show()
	queue_redraw()

func _draw() -> void:
	draw_rect(get_viewport_rect(),INK)
	draw_set_transform(origin,0,Vector2.ONE*factor)
	manual()
