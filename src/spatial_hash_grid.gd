class_name SpatialHashGrid
extends RefCounted

# Dense hash for a bounded arena. One intrusive chain per 64 px cell.
const SIDE := 64
const SIZE := 64
const WORLD := SIDE * SIZE
var nearby := PackedInt32Array()
var first := PackedInt32Array()
var link := PackedInt32Array()
var point := PackedVector2Array()

func _init(capacity: int) -> void:
	first.resize(SIDE * SIDE)
	link.resize(capacity)
	point.resize(capacity)
	nearby.resize(capacity)
	clear()

func clear() -> void:
	first.fill(-1)

func cell(v: float) -> int:
	return clampi(floori(v / SIZE), 0, SIDE - 1)

func insert(index: int, pos: Vector2) -> void:
	var key: int = cell(pos.y) * SIDE + cell(pos.x)
	point[index] = pos
	link[index] = first[key]
	first[key] = index

func remove(index: int) -> bool:
	if index < 0 or index >= point.size():
		return false
	var old: Vector2 = point[index]
	var key: int = cell(old.y) * SIDE + cell(old.x)
	var i: int = first[key]
	if i == index:
		first[key] = link[i]
	else:
		while i >= 0 and link[i] != index:
			i = link[i]
		if i < 0:
			return false
		link[i] = link[index]
	link[index] = -1
	return true

func relocate(index: int, pos: Vector2) -> void:
	if remove(index):
		insert(index, pos)

# Group ids identify the owner of a whole trail, including its head.
func nearest(pos: Vector2, radius: float, skip_group: int = -1, stride: int = 1) -> int:
	var best: int = -1
	var dist: float = radius * radius
	var left: int = cell(pos.x - radius)
	var right: int = cell(pos.x + radius)
	for y: int in range(cell(pos.y - radius), cell(pos.y + radius) + 1):
		for x: int in range(left, right + 1):
			var i: int = first[y * SIDE + x]
			while i >= 0:
				@warning_ignore("integer_division")
				if skip_group < 0 or i / stride != skip_group:
					var d: float = pos.distance_squared_to(point[i])
					if d <= dist:
						dist = d
						best = i
				i = link[i]
	return best

func query(pos: Vector2, radius: float) -> int:
	var n: int = 0
	var left: int = cell(pos.x-radius)
	var right: int = cell(pos.x+radius)
	for y: int in range(cell(pos.y-radius),cell(pos.y+radius)+1):
		for x: int in range(left,right+1):
			var i: int = first[y*SIDE+x]
			while i >= 0:
				if pos.distance_squared_to(point[i]) <= radius*radius:
					nearby[n] = i
					n += 1
				i = link[i]
	return n
