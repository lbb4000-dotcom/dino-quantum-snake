class_name ArenaPowers
extends RefCounted

enum Cause { WALL, SNAKE, GEYSER, LAVA, ICE, DRONE, BOSS, REACTOR, ESCAPED, OBSTACLE, MINE, LASER }
const CAUSES := ["Удар о стену","Столкновение со змеёй","Ожог от гейзера","Ожог от лавы","Ледяной залп","Атака дрона","Удар Стража / Босса","Перегрев реактора","Конвой ушёл в портал","Удар о преграду","Подрыв на мине","Лазер турели"]

const PROFILE = preload("res://src/bonus_profile.gd")
enum Module { PLASMA, SHIELD, MAGNET, VORTEX }
enum Event { NONE, SHOWER, EGG, HUNT, FEVER }
enum Sound { GEM, COIN, MODULE, DASH, MEGA, SHIELD, BOOM, EGG, UI, SIREN, HIT, WIN, CUT, RING, GLITCH, OVERDRIVE, LASER, SHATTER, FANFARE, STAR_POP, FIREWORK, LEVEL_UP, CHEST_OPEN, BOSS_WARN, ROAR, SPLASH, MUNCH }
# Floating combat text kinds. Producers only write into the preallocated ring below.
enum FloatText { TAIL_CUT, HEAD_EAT, RING, ARMOR_HIT, BARRIER, TURRET, COURIER, TREASURE, LEVEL_UP, ELIMINATED }
const FLOAT_KINDS := 10
const FX_QUEUE_CAP := 32
const DT := 1.0 / 60.0
const AGENTS := 15
const GEMS := 500
const LIMIT := 600
const WORLD := SpatialHashGrid.WORLD
const CENTER := Vector2(WORLD * 0.5, WORLD * 0.5)
const EDGE := 32.0
const NAMES: Array[String] = ["ТЫ","ИСКРА","МАНГО","ГРОМ","РЫСЬ","ЧИП","АТЛАС","БЛИК","ГЕККО","ТИТАН","НИТРО","ЛАЙМ","ТОР","ФАКЕЛ","КИВИ"]
const COLORS: Array[Color] = [Color("ff5137"),Color("ffcf33"),Color("4cff91"),Color("35bdff")]
var bonus: PROFILE
var deck: PerkDeck
var cause := -1
var hitstop_req := 0
var shake_req := 0.0
var zoom_punch_req := 0.0
var overdrive := 1
var overdrive_ticks := 0
var drive_mult: float:
	get: return 1.0+(overdrive-1)*0.125
var glitch_ticks := 0
var intrusion_done := false
var courier_ticks := 0
var courier_pos := Vector2.ZERO
var courier_vel := Vector2.ZERO
var overload_ticks := 0
var charge_part := 0.0
var point_part := 0.0
var battle_money := 0
var rng := RandomNumberGenerator.new()
var radio := RadioFeed.new()
var goals: RunGoals
const OBSTACLE_CAP := 24
var obs_count := 0
var obs_pos := PackedVector2Array()
var obs_rad := PackedFloat32Array()
var obs_kind := PackedByteArray()
var obs_alive := PackedByteArray()
var obs_cd := PackedInt32Array()
var obs_cells := PackedByteArray()
var enemy_mines := Mission.Actors.new(12)
var edge: float = EDGE
var head_eats := 0
var eggs := 0
var pickups := 0
var coins_taken := 0
var activations := 0
var boss_hit_this_mega := false
var actors: int = AGENTS
var bonus_zone: bool = false
var trails: Array[Trail] = []
var crystal := LootField.new(LIMIT)
var coins := LootField.new(128)
var capsules := LootField.new(24)
var gems: SpatialHashGrid = crystal.grid
var inventory: ObjectPool = crystal.pool
var hulls := SpatialHashGrid.new(AGENTS * Trail.CAP)
var modules := PackedInt32Array([0,0,0,0])
const MEGA_LENGTH := 330
var mega_cooldown: int = 0
var tip: int = -1
var tip_ticks: int = 0
var treasure_ticks: int = 0
var tail_cuts := 0
var encircles := 0
var tail_vibe := false
var cut_ticks := 0
var ring_ticks := 0
var impact: bool = false
var mega_charge: int = 0
var mega_ticks: int = 0
var run_coins: int = 0
var score: int = 0
var combo: int = 0
var combo_time: int = 0
var kills: int = 0
var sound_mask: int = 0
var event: int = Event.NONE
var event_pos := CENTER
var event_ticks: int = 0
var event_delay: int = 0
var event_age: int = 0
var target_bot: int = -1
var egg_progress: int = 0
var wrapped: bool = false
var cache_pos := CENTER
var cache_ticks: int = 0
var piles := PackedVector2Array()
var expiry := PackedInt32Array()
var pile_cursor: int = 0
var tick: int = 0
# Fixed ring buffer of pending floating-text events: two preallocated packed arrays and a count.
# Writing an event never creates a Dictionary, Array, String or Node.
var fx_pos := PackedVector2Array()
var fx_kind := PackedByteArray()
var fx_head: int = 0
var fx_count: int = 0
var base_count: int = GEMS

func _init() -> void:
	fx_pos.resize(FX_QUEUE_CAP)
	fx_kind.resize(FX_QUEUE_CAP)

func fx_emit(kind: int, pos: Vector2) -> void:
	if fx_pos.size() != FX_QUEUE_CAP or fx_kind.size() != FX_QUEUE_CAP:
		return
	if fx_count >= FX_QUEUE_CAP:
		# Queue overflow: overwrite the oldest pending event.
		fx_head = (fx_head + 1) % FX_QUEUE_CAP
		fx_count -= 1
	var slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
	fx_pos[slot] = pos
	fx_kind[slot] = clampi(kind, 0, FLOAT_KINDS - 1)
	fx_count += 1

# ArenaFX calls this after draining the ring; count drops to zero without freeing anything.
func fx_clear() -> void:
	fx_head = 0
	fx_count = 0
var ranks := PackedInt32Array([0,1,2,3,4])

# Obstacles are static and spaced apart. Each 64 px cell stores one
# candidate (index + 1), including a margin for the largest head.
func obstacle(offset: Vector2, kind: int) -> void:
	var k := obs_count
	obs_count += 1
	var p := CENTER+offset
	obs_pos[k] = p
	obs_alive[k] = 1
	obs_kind[k] = kind
	obs_rad[k] = 46.0 if kind==5 else 54.0
	for y: int in range(int(p.y-104)>>6,(int(p.y+104)>>6)+1):
		for x: int in range(int(p.x-104)>>6,(int(p.x+104)>>6)+1):
			obs_cells[y*64+x] = k+1

# Tournament bots may be eliminated without rebuilding the trail arrays.
func is_active(index: int) -> bool:
	return true

func layout_obstacles(biome: int) -> void:
	obs_cells.resize(4096)
	obs_pos.resize(OBSTACLE_CAP)
	obs_kind.resize(OBSTACLE_CAP)
	obs_alive.resize(OBSTACLE_CAP)
	obs_rad.resize(OBSTACLE_CAP)
	obs_cd.resize(OBSTACLE_CAP)
	for i: int in 4:
		var turn := i*PI*0.5
		match biome:
			-1: obstacle(Vector2(1300,1300).rotated(turn),0)
			0:
				obstacle(Vector2(1020,1390).rotated(turn),0)
				obstacle(Vector2(1390,1020).rotated(turn),0)
			2:
				obstacle(Vector2.from_angle(turn+0.54)*1480,2)
				obstacle(Vector2.from_angle(turn+1.03)*1480,2)
			3:
				obstacle(Vector2(1380,0).rotated(turn),3)
				obstacle(Vector2(1380,1380).rotated(turn),3)
	if biome==1 or biome==4:
		for side: int in [-1,1]:
			for j: int in range(-2,3):
				var offset := Vector2(1390,j*475)
				if biome==1:
					offset = offset.rotated(PI/4)
				elif absi(j)==1:
					offset.x += 330
				obstacle(offset*side,biome)
	var barriers := 4 if biome<0 else (8 if biome==4 else 6)
	for i: int in barriers:
		var axis := Vector2.from_angle((i+0.5)*TAU/barriers)
		obstacle(axis*690,5)

func nearby_obstacle(p: Vector2) -> int:
	if p.x<0 or p.x>=WORLD or p.y<0 or p.y>=WORLD:
		return -1
	var k := obs_cells[(int(p.y)>>6)*64+(int(p.x)>>6)]-1
	return k if k>=0 and obs_alive[k] else -1

# Include dormant barriers for long-lived objectives and respawns.
func clear_ground(p: Vector2, margin: float) -> bool:
	for k: int in obs_count:
		var r := obs_rad[k]+margin
		if p.distance_squared_to(obs_pos[k])<r*r:
			return false
	return true

func safe_target(p: Vector2, candidate: Vector2, distance: float, limit: float) -> Vector2:
	var high := WORLD-limit
	var axis := p.direction_to(CENTER) if p!=CENTER else Vector2.RIGHT
	for i: int in 33:
		if candidate.x>limit and candidate.y>limit and candidate.x<high and candidate.y<high and clear_ground(candidate,130):
			return candidate
		candidate = p+axis.rotated(i*TAU/32)*distance
	return CENTER

func random_point() -> Vector2:
	return Vector2(rng.randf_range(70,WORLD-70),rng.randf_range(70,WORLD-70))

func attach(kind: int) -> void:
	pickups += 1
	var active: int = 0
	var shortest: int = -1
	for i: int in 4:
		if modules[i] > 0:
			active += 1
			if shortest < 0 or modules[i] < modules[shortest]:
				shortest = i
	if active == 3 and modules[kind] == 0:
		modules[shortest] = 0
	modules[kind] = 720 if kind == Module.SHIELD else 600
	tip = kind
	tip_ticks = 108
	sound_mask |= 1 << Sound.MODULE

func trigger_hitstop(ticks: int, shake_amp: float, punch: float) -> void:
	hitstop_req = maxi(hitstop_req,ticks)
	shake_req = maxf(shake_req,shake_amp)
	zoom_punch_req = maxf(zoom_punch_req,punch)

func trigger_drive() -> void:
	if overdrive<5:
		overdrive += 1
		sound_mask |= 1<<Sound.OVERDRIVE
	overdrive_ticks = 300

func start_intrusion(courier: bool) -> void:
	if intrusion_done:
		return
	intrusion_done = true
	glitch_ticks = 42
	sound_mask |= 1<<Sound.GLITCH
	radio.broadcast(RadioFeed.Cue.COURIER if courier else RadioFeed.Cue.OVERLOAD)
	if courier:
		courier_ticks = 720
		var p := trails[0].body[0]
		var dir := p.direction_to(CENTER) if p!=CENTER else Vector2.RIGHT
		courier_pos = p+dir*520
		courier_vel = dir.orthogonal()*310
	else:
		overload_ticks = 480

func bounty(amount: int, value: int) -> void:
	battle_money += roundi(value*(1.4 if deck.mask&8 else 1.0))
	charge(roundi(amount*(1.3 if deck.mask&8 else 1.0)))

func charge(amount: int, during_mega: bool = false) -> void:
	if (mega_ticks and not during_mega) or mega_cooldown:
		return
	charge_part += amount*bonus.charge*drive_mult*(2 if bonus_zone else 1)
	var units := floori(charge_part+0.00001)
	charge_part -= units
	mega_charge = mini(100,mega_charge + units)

func activate() -> bool:
	if mega_cooldown or mega_charge < 100 or mega_ticks > 0:
		return false
	activations += 1
	boss_hit_this_mega = false
	mega_ticks = MEGA_LENGTH+(90 if bonus.mega_wave else 0)
	mega_charge = 0
	sound_mask |= 1 << Sound.MEGA
	return true

func scatter(field: LootField, p: Vector2, radius: float, n: int, kind: int) -> void:
	for i: int in n:
		field.reward(p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(6,radius),kind)

func richest() -> void:
	var best: int = 0
	cache_ticks = 0
	for i: int in piles.size():
		if expiry[i] <= tick:
			continue
		var amount: int = 0
		var n: int = gems.query(piles[i],190)
		for j: int in n:
			if crystal.kind[gems.nearby[j]]:
				amount += 3
		amount += coins.grid.query(piles[i],190)
		if amount > best:
			best = amount
			cache_pos = piles[i]
			cache_ticks = expiry[i]-tick

func drop(s: Trail, multiplier: int) -> void:
	piles[pile_cursor] = s.body[s.count>>1]
	expiry[pile_cursor] = tick+1200
	pile_cursor = (pile_cursor+1)%piles.size()
	var stride: int = maxi(1,ceili(s.count/15.0))
	for j: int in range(0,s.count,stride):
		scatter(crystal,s.body[j],29,1,1)
		if j % (stride*2) == 0:
			scatter(coins,s.body[j],38,1,multiplier)
	if rng.randf() < 0.35:
		capsules.reward(s.body[0],rng.randi_range(0,3))

func start_event(which: int) -> void:
	event = which
	radio.say(RadioFeed.Cue.RAIN+which-1)
	event_age = 0
	event_delay = rng.randi_range(2700,3600)
	event_ticks = 600 if which == Event.FEVER else 1500
	event_pos = (trails[0].body[0]+Vector2.from_angle(rng.randf()*TAU)*460).clamp(Vector2(220,220),Vector2(WORLD-220,WORLD-220))
	if which==Event.EGG:
		event_pos = safe_target(trails[0].body[0],event_pos,460,220)
	egg_progress = 0
	wrapped = false
	target_bot = -1
	match which:
		Event.SHOWER:
			scatter(crystal,event_pos,235,42,1)
			scatter(coins,event_pos,185,18,1)
		Event.HUNT:
			target_bot = 1
			for i: int in range(2,actors):
				if is_active(i) and (not is_active(target_bot) or trails[i].mass > trails[target_bot].mass):
					target_bot = i
			event_pos = trails[target_bot].body[0]
		Event.FEVER:
			event_pos = trails[0].body[0]

func encircled(s: Trail) -> bool:
	# Unwrap successive angles. Reversing along the same arc cancels.
	var total: float = 0.0
	var prev: Vector2 = s.body[0]-event_pos
	for i: int in range(1,s.count):
		var cur: Vector2 = s.body[i]-event_pos
		if cur.length_squared()>22500 or cur.length_squared()<144 or prev.length_squared()<144:
			break
		total += prev.angle_to(cur)
		if absf(total) >= 1.5*PI-0.001:
			return true
		prev = cur
	return false

# DEF-20: which egg dinosaur a cracked Golden Egg may rescue, or -1 for no new species.
# ArenaPowers has no campaign context; Simulation overrides this using mission/biome/max season.
func egg_rescue_candidate() -> int:
	return -1

func events(free_play: bool = true) -> void:
	if free_play:
		event_delay -= 1
	if free_play and event_delay <= 0:
		start_event(Event.EGG if goals and goals.job==4 else rng.randi_range(1,4))
	if event == Event.NONE:
		return
	event_age += 1
	var hero: Trail = trails[0]
	if event == Event.EGG:
		if hero.body[0].distance_squared_to(event_pos) <= 14400:
			wrapped = encircled(hero)
			egg_progress += 2 if wrapped else 1
			if egg_progress >= 150:
				scatter(coins,event_pos,115,22,1)
				capsules.reward(event_pos,rng.randi_range(0,3))
				charge(25)
				treasure_ticks = 108
				eggs += 1
				# Inline ring write: no GDScript method call at the producer, so even the first event allocates nothing.
				var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
				if fx_count < FX_QUEUE_CAP:
					fx_count += 1
				else:
					fx_head = (fx_head + 1) % FX_QUEUE_CAP
				fx_pos[fx_slot] = event_pos
				fx_kind[fx_slot] = FloatText.TREASURE
				trigger_drive()
				deck.salvage = -1
				var candidate: int = egg_rescue_candidate()
				if candidate >= 5 and candidate < 10 and not ((bonus.rescued | deck.collected) & (1 << candidate)):
					deck.collected |= 1 << candidate
					deck.salvage = candidate
				radio.say(RadioFeed.Cue.OPEN)
				sound_mask |= 1 << Sound.EGG
				event_ticks = 0
		else:
			wrapped = false
	elif event == Event.HUNT:
		if target_bot<0 or not is_active(target_bot):
			event = Event.NONE
			target_bot = -1
			return
		event_pos = trails[target_bot].body[0]
	elif event == Event.FEVER:
		event_pos = hero.body[0]
		if event_age % 15 == 1:
			scatter(crystal,event_pos+Vector2.from_angle(hero.angle)*180,150,2,0)
	event_ticks -= 1
	if event_ticks <= 0:
		event = Event.NONE
		target_bot = -1

func pickup_special(p: Vector2) -> void:
	var capsule: int = capsules.grid.nearest(p,42)
	if capsules.take(capsule):
		attach(capsules.kind[capsule])
	var extra := bonus.magnet+(95 if deck.mask&4 else 0)
	if mega_ticks > 0 or modules[Module.MAGNET] or extra:
		var radius: float = extra+(420 if mega_ticks > 0 else (260 if modules[Module.MAGNET] else 36))
		var speed: float = 21 if mega_ticks > 0 else 13
		crystal.pull(p,radius,speed)
		coins.pull(p,radius,speed)
	var coin: int = coins.grid.nearest(p,40)
	if coins.take(coin):
		run_coins += coins.kind[coin]
		coins_taken += coins.kind[coin]
		sound_mask |= 1 << Sound.COIN

func rank_top() -> void:
	ranks.fill(-1)
	for i: int in actors:
		if not is_active(i):
			continue
		for j: int in 5:
			if ranks[j] < 0 or trails[i].mass > trails[ranks[j]].mass:
				for k: int in range(4,j,-1):
					ranks[k] = ranks[k-1]
				ranks[j] = i
				break
