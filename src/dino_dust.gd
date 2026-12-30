class_name DinoDust
extends Node2D
## v2.9.3 DEF-18c: fixed-pool footfall dust and tiny torn grass bits.
## Every array is allocated once with the node. A landing only overwrites scalar slots; hot-loop
## draw calls use value types and never create nodes, arrays, dictionaries, strings or textures.

const POOL_SIZE := 64
const LIFETIME_MIN := 0.46
const LIFETIME_SPAN := 0.34
const GRAVITY := 24.0
const DUST_RADIUS := 2.45

var px := PackedFloat32Array()
var py := PackedFloat32Array()
var vx := PackedFloat32Array()
var vy := PackedFloat32Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var size := PackedFloat32Array()
var angle := PackedFloat32Array()
var spin := PackedFloat32Array()
var kind := PackedInt32Array() # 0 warm dust motes, 1 pale dry grass sliver
var live := PackedByteArray()
var next_slot := 0
var alive_count := 0
var rng_state := 0x293D1A57
var drawn_count := 0

func _init() -> void:
	px.resize(POOL_SIZE); py.resize(POOL_SIZE); vx.resize(POOL_SIZE); vy.resize(POOL_SIZE)
	age.resize(POOL_SIZE); life.resize(POOL_SIZE); size.resize(POOL_SIZE)
	angle.resize(POOL_SIZE); spin.resize(POOL_SIZE); kind.resize(POOL_SIZE); live.resize(POOL_SIZE)
	px.fill(0.0); py.fill(0.0); vx.fill(0.0); vy.fill(0.0); age.fill(0.0); life.fill(0.0)
	size.fill(0.0); angle.fill(0.0); spin.fill(0.0); kind.fill(0); live.fill(0)
	name = "DinoDust"
	z_index = -30
	show_behind_parent = false

func _random01() -> float:
	# Numerical Recipes LCG: deterministic, integer-only state, no RandomNumberGenerator object.
	rng_state = (rng_state * 1664525 + 1013904223) & 0xffffffff
	return float(rng_state) / 4294967296.0

func clear() -> void:
	live.fill(0)
	alive_count = 0
	queue_redraw()

func emit_step(at_x: float, at_y: float, facing: int, species: int, foot_side: int) -> int:
	## Called exactly on a heavy paw's support beat. Returns 2 or 3 new live motes.
	var count: int = 2 + (int(_random01() * 2.0) & 1)
	var dir: float = -float(facing)
	# Dust is kicked a little behind the moving foot; herbivores also tear tiny dry grass bits.
	var foot: float = float(foot_side) * 5.0
	for k: int in count:
		var slot: int = next_slot
		next_slot = (next_slot + 1) % POOL_SIZE
		if live[slot] == 0:
			alive_count += 1
		live[slot] = 1
		age[slot] = 0.0
		life[slot] = LIFETIME_MIN + LIFETIME_SPAN * _random01()
		px[slot] = at_x + dir * foot * 0.55 + (_random01() - 0.5) * 13.0
		py[slot] = at_y + 0.5 + (_random01() - 0.35) * 3.0
		vx[slot] = dir * (5.0 + 15.0 * _random01()) + (_random01() - 0.5) * 8.0
		vy[slot] = -(6.0 + 15.0 * _random01())
		angle[slot] = _random01() * TAU
		spin[slot] = (_random01() - 0.5) * 5.5
		var grass: bool = species >= 5 and k == count - 1 and _random01() < 0.72
		kind[slot] = 1 if grass else 0
		size[slot] = (1.05 + 0.75 * _random01()) if grass else (1.1 + 1.35 * _random01())
	queue_redraw()
	return count

func advance(delta: float) -> void:
	if alive_count <= 0:
		return
	for k: int in POOL_SIZE:
		if live[k] == 0:
			continue
		var new_age: float = age[k] + delta
		if new_age >= life[k]:
			live[k] = 0
			alive_count -= 1
			continue
		age[k] = new_age
		px[k] += vx[k] * delta
		py[k] += vy[k] * delta
		vy[k] += GRAVITY * delta
		vx[k] *= 1.0 - 0.55 * delta
		angle[k] += spin[k] * delta
	queue_redraw()

func _draw() -> void:
	# Emit the SAME number of canvas commands for every slot on every redraw, including dormant
	# slots and dust-only slots (zero-alpha spare strokes). A variable command count makes
	# RenderingServer reallocate its draw-command buffer between frames, showing up as transient
	# static-memory drift in the 120-frame zero-allocation gate even though no GDScript object is
	# born. Fixed 4 * 64 commands reuse one warm arena forever: 0 bytes, 0 objects.
	drawn_count = 0
	for k: int in POOL_SIZE:
		var is_live: bool = live[k] != 0
		if is_live:
			drawn_count += 1
		var fade: float = (1.0 - age[k] / life[k]) if is_live else 0.0
		var p := Vector2(px[k], py[k])
		var dust_alpha: float = (0.48 if kind[k] == 0 else 0.0) * fade
		var grass_alpha: float = (0.58 if kind[k] == 1 else 0.0) * fade
		# Warm sunlit dust: main mote + soft bright upper-left glint.
		draw_circle(p,size[k] * (0.72 + 0.50 * fade),Color(0.86,0.76,0.58,dust_alpha))
		draw_circle(p + Vector2(-0.45,-0.55),size[k] * 0.46 * (0.65 + 0.35 * fade),Color(1.0,0.92,0.74,dust_alpha * 0.84))
		# Torn blade of dry meadow grass tumbling just above the footfall.
		var tangent := Vector2(cos(angle[k]),sin(angle[k])) * size[k] * 2.3
		draw_line(p - tangent,p + tangent,Color(0.76,0.80,0.42,grass_alpha),1.25,true)
		draw_circle(p,size[k] * 0.55,Color(0.89,0.80,0.46,grass_alpha * 0.72))
