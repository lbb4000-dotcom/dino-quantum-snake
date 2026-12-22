class_name LootField
extends RefCounted

# Stable grid IDs, compact mesh rows. The last row fills each removed hole.
var recycle_row: int = 0
var pool: ObjectPool
var grid: SpatialHashGrid
var row_id := PackedInt32Array()
var row_of := PackedInt32Array()
var kind := PackedInt32Array()
var queued := PackedByteArray()
var updates := PackedInt32Array()
var pending: int = 0
var count: int = 0
var last_drawn: int = 0

func _init(capacity: int) -> void:
	pool = ObjectPool.new(capacity)
	last_drawn = capacity
	grid = SpatialHashGrid.new(capacity)
	row_id.resize(capacity)
	row_of.resize(capacity)
	kind.resize(capacity)
	queued.resize(capacity)
	updates.resize(capacity)


func mark(row: int) -> void:
	if not queued[row]:
		queued[row] = 1
		updates[pending] = row
		pending += 1

func put(p: Vector2, value: int = 0) -> int:
	var id: int = pool.acquire()
	if id < 0:
		return -1
	grid.insert(id,p.clamp(Vector2(50,50),Vector2(4046,4046)))
	kind[id] = value
	row_of[id] = count
	row_id[count] = id
	mark(count)
	count += 1
	return id

# Reserve room for new rewards even on a saturated map.
func reward(p: Vector2, value: int) -> int:
	if count == row_id.size():
		take(row_id[recycle_row])
		recycle_row = (recycle_row+1)%row_id.size()
	return put(p,value)

func take(id: int) -> bool:
	if id < 0 or not pool.used[id] or not grid.remove(id):
		return false
	var row: int = row_of[id]
	count -= 1
	if row < count:
		var moved: int = row_id[count]
		row_id[row] = moved
		row_of[moved] = row
		mark(row)
	return pool.release(id)

# Collect before moving so a relocated item cannot be visited twice.


func pull(center: Vector2, radius: float, speed: float) -> void:
	var n: int = grid.query(center,radius)
	for j: int in n:
		var id: int = grid.nearby[j]
		grid.relocate(id,grid.point[id].move_toward(center,speed))
		mark(row_of[id])
