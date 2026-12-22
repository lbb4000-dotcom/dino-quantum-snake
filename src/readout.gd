class_name Readout
extends Node2D

# The atlas and draw command stay fixed. Only instance data changes.
var digits := MultiMesh.new()
var compact: bool
var shown: int = -1
var value: int = -1

func _init(n: int, factor: float, tint: Color, trim_zeroes: bool = false) -> void:
	compact = trim_zeroes
	scale = Vector2.ONE * factor
	modulate = tint
	var quad := QuadMesh.new()
	quad.size = Vector2(26,36)
	digits.transform_format = MultiMesh.TRANSFORM_2D
	digits.use_custom_data = true
	digits.mesh = quad
	digits.instance_count = n
	var layer := MultiMeshInstance2D.new()
	layer.texture = preload("res://assets/arena/digits.svg")
	layer.multimesh = digits
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/digits.gdshader")
	layer.material = mat
	add_child(layer)
	for i: int in n:
		digits.set_instance_transform_2d(i,Transform2D(0.0,Vector2(i*26,0)))
	show_number(0)

func show_number(number: int) -> void:
	if value == number:
		return
	value = number
	var rest: int = number
	var count: int = digits.instance_count
	if compact:
		count = 1
		while rest >= 10 and count < digits.instance_count:
			count += 1
			@warning_ignore("integer_division")
			rest = rest / 10
		rest = number
	if shown!=count:
		shown = count
		RenderingServer.multimesh_set_visible_instances(digits.get_rid(),count)
	for i: int in range(count-1, -1, -1):
		RenderingServer.multimesh_instance_set_custom_data(digits.get_rid(),i,Color((rest % 10)*0.1,0,0,1))
		@warning_ignore("integer_division")
		rest = rest / 10
