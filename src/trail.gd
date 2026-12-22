class_name Trail
extends RefCounted

enum EnemyClass { NORMAL, SHIELDED, MINER, SCOUT }
var enemy_class := EnemyClass.NORMAL
var mine_cd := 0
const CAP := 96
const THRESHOLD := [0,65,180,360,620,980]
var level := 1
var girth := 0.80
var gap := 14.4
var hit_radius := 12.8

func thickness(value: float) -> void:
	girth = value
	gap = 18.0*girth
	hit_radius = 16.0*girth

func grow(amount: int, player: bool) -> void:
	mass += amount
	# Keep space in the path ring for the larger gap on the next level.
	var target := mini(CAP if player else 44,mini(mass,maxi(29 if player else 0,15+level*7+floori(mass*0.015))))
	count = mini(target,count+maxi(1,amount)) if tail_grace>0 else target
const MASK := 4095
var path := PackedVector2Array()
var uniform_step: float = 0.0
var spans := PackedFloat32Array()
var body := PackedVector2Array()
var cursor: int = 0
var count: int = 0
var angle: float = 0.0
var tail_grace := 0.0
var trap_ratio: float = 0.0
var trapped := false
var burn := 0
var grace: float = 0.0
var mass: int = 0:
	set(value):
		mass = clampi(value,0,THRESHOLD[2]-1) if enemy_class==EnemyClass.SCOUT else maxi(0,value)
		level = 1
		while level<6 and mass>=THRESHOLD[level]:
			level += 1
		thickness(0.80+(level-1)*0.32)
var role: int = 0
var evade: float = 0.0
var target_id: int = -1
var target_timer: int = 0
var escape_ticks: int = 0
var hit: bool = false

func _init() -> void:
	path.resize(MASK + 1)
	spans.resize(MASK + 1)
	body.resize(CAP)

func reset(origin: Vector2, heading: float, length: int, step_size: float = 4.0) -> void:
	enemy_class = EnemyClass.NORMAL
	mine_cd = 0
	uniform_step = step_size
	cursor = 0
	angle = heading
	count = length
	mass = length
	evade = 0.0
	hit = false
	target_id = -1
	target_timer = 0
	escape_ticks = 0
	grace = 1.5
	tail_grace = 0
	burn = 0
	trap_ratio = 0.0
	trapped = false
	var backwards: Vector2 = -Vector2.from_angle(heading)
	for i: int in mini(MASK+1,ceili(CAP*47.0 / step_size)+2):
		path[-i & MASK] = origin + backwards * (i * step_size)
	spans.fill(step_size)
	for i: int in CAP:
		body[i] = origin + backwards * (i * gap)

# A straight neck and a spiral keep the whole history within 886 px of the head.
# Populate the same distance ring that movement samples, including room for growth.
func coil(origin: Vector2, low: Vector2, high: Vector2) -> void:
	var back := -Vector2.from_angle(angle)
	var side := Vector2(-back.y,back.x)
	var turn := 0.0
	var radius := 410.0
	var prev := origin
	uniform_step = 0.0
	path.fill(origin)
	spans.fill(0.0)
	body[0] = origin
	var next_link := 1
	var length := 0.0
	for k: int in range(1,401):
		var point := origin+back*(12.0*k)
		if k>20:
			turn += 12.0/radius
			radius = 410.0-14.0*turn
			point = origin+back*(240.0+radius*sin(turn))+side*(410.0-radius*cos(turn))
		point = point.clamp(low,high)
		var step := prev.distance_to(point)
		path[-k & MASK] = point
		spans[(1-k) & MASK] = step
		while next_link<CAP and next_link*gap<=length+step:
			body[next_link] = prev.lerp(point,(next_link*gap-length)/step).clamp(low,high)
			next_link += 1
		length += step
		prev = point
	assert(next_link==CAP)

# Walk the ring once, interpolating at equal arc lengths, even during boost.
func advance(heading: float, distance: float) -> void:
	if distance <= 0.001 or not is_finite(distance):
		return
	angle = heading
	cursor = (cursor + 1) & MASK
	body[0] += Vector2.from_angle(angle) * distance
	path[cursor] = body[0]
	spans[cursor] = distance
	# Constant-speed bots can index samples by distance directly.
	if distance == uniform_step and distance * MASK > CAP * gap:
		var step_per_link: float = gap / distance
		for i: int in range(1,mini(CAP,count+3)):
			var f: float = step_per_link*i
			var idx: int = (cursor-int(f)) & MASK
			body[i] = path[idx].lerp(path[(idx-1)&MASK],f-int(f))
		return
	uniform_step = 0.0
	var j: int = cursor
	var steps: int = 0
	var left: float = 0.0
	# Precompute one spare segment so growth never duplicates the tip.
	for i: int in range(1, mini(CAP, count + 6)):
		left += gap
		while steps < MASK and left > spans[j]:
			steps += 1
			left -= spans[j]
			j = (j - 1) & MASK
		if steps >= MASK or spans[j] <= 0.000001:
			# Extend along the last good tangent instead of wrapping to the head.
			var back: Vector2 = -Vector2.from_angle(angle) if i == 1 else (body[i-1]-body[i-2]).normalized()
			for k: int in range(i, mini(CAP, count + 6)):
				body[k] = body[k-1] + back * gap
			return
		body[i] = path[j].lerp(path[(j - 1) & MASK], left / spans[j])
