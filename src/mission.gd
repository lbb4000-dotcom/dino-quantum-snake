class_name Mission
extends RefCounted

enum Phase { GATHER, SIREN, FIGHT, BURST, WON, LOST }
enum Attack { WAIT, WARN, STRIKE }
const NEED: Array[int] = [260,340,440,560,700]
const ARMOR: Array[int] = [5,6,7,8,9]
const HUNT_KILLS := [9,8,12,10,15]
const HUNT_LEVEL := [3,4,4,5,5]
const WAR_LEVEL := [3,4,4,5,5]
const RING_GOALS := [2,2,3,3,4]
const RING_LEVEL := [3,4,4,5,5]
const ESCORT_GOALS := [2,2,2,3,3]
const GUARD_NEED := [180,240,310,390,480]
const GUARD_ARMOR := [4,5,5,6,6]
const CONVOY_CARS := [5,6,6,7,8]
const STAGES := ["Охота","Перехват Конвоя","Квантовое Кольцо","Спасение и Сопровождение","Засада Стража","Босс сектора"]
const TASK_HINTS := [
	"Откусывай хвосты врагам — они станут короче.",
	"Отрубай вагоны конвоя с хвоста до конца таймера.",
	"Обвей змей кольцом и замкни лазерную сеть.",
	"Веди вылупившихся малышей к зелёному порталу.",
	"Сбей броню Стража и не дай ему взломать эфир.",
	"Сбей броню босса — и динозавр биома свободен."
]
const LIMIT_SECONDS := [150,180,160,180,180,240]
var stage: int
const TURRET_CAP := 4
var turret_count := 0
var turret_pos := PackedVector2Array()
var turret_angle := PackedFloat32Array()
var turret_state := PackedByteArray()
var turret_timer := PackedInt32Array()
var titan_mode := false
var convoy_left := 0
var convoy_total := 0
var convoy_alive := PackedByteArray()
var convoy_hit_cd := 0
var convoy_timer := 9000
var convoy_angle := 0.0
var fight_ticks := 0
var shrink_ticks := 0
const SHRINK := (ArenaPowers.WORLD-2.0*ArenaPowers.EDGE)*0.075
var escort_waiting := false
var escort_pos := Vector2.ZERO
var portal_pos := Vector2.ZERO
var escort_delay := 0
var escort_done := 0
var escort_carrying := false
var start_armor: int
var rage := false
var boss_trail := Trail.new()
var speed_factor := 1.0
var goal_level: int
var portal_energy := 0
const HUNT_NAMES := ["ВРАГИ","ХВОСТЫ","ВРАГИ","ХВОСТЫ","ВРАГИ"]
const FEATURES := ["Оазис · ×2 заряд","Гейзер · ожог","Лёд · разгон +45%","Катушка · турбо","Реактор · заряд / жар"]
var eggs_needed := 2
var steering := 1.0

func hunted(sim: ArenaPowers) -> int:
	return sim.tail_cuts if sector==1 or sector==3 else sim.kills

var next_egg_ticks := 0
var first_egg := Vector2.ZERO

var final_ticks := 0
var impact_ticks := 0
const HEARTS := 4
var max_lives := HEARTS

func prepare_wave(sim: ArenaPowers) -> void:
	portal_energy = mini(required,sim.score)

func place_convoy() -> void:
	var axis := Vector2.from_angle(convoy_angle)
	angle = convoy_angle+PI*0.5
	boss_trail.angle = angle
	for j: int in boss_trail.count+1:
		boss_trail.body[j] = ArenaPowers.CENTER+axis*1100
		axis = axis.rotated(-boss_trail.gap/1100.0)
	boss = boss_trail.body[0]

func convoy(sim: ArenaPowers) -> void:
	convoy_angle += (4.8+sector*0.35)*(1.0+0.08*convoy_count())/1100.0
	place_convoy()
	convoy_hit_cd = maxi(0,convoy_hit_cd-1)
	convoy_timer -= 1
	var hero := sim.trails[0]
	var p := hero.body[0]
	var radius := hero.hit_radius+boss_trail.hit_radius+14
	if not sim.mega_ticks and hero.grace<=0 and p.distance_squared_to(boss)<=radius*radius:
		mark_hurt(ArenaPowers.Cause.BOSS)
	if not convoy_hit_cd:
		radius = hero.hit_radius+(80 if sim.mega_ticks else 34)
		for c: int in convoy_total:
			var car := boss_trail.body[6+c*4]
			if convoy_alive[c] and p.distance_squared_to(car)<=radius*radius:
				convoy_alive[c] = 0
				convoy_left -= 1
				convoy_hit_cd = 20
				sim.scatter(sim.crystal,car,95,12,1)
				sim.scatter(sim.coins,car,85,8,1)
				sim.bounty(12,4)
				sim.burst(car,24,true,true)
				sim.sound_mask |= (1<<ArenaPowers.Sound.CUT)|(1<<ArenaPowers.Sound.BOOM)
				sim.trigger_drive()
				sim.trigger_hitstop(3,0.16,0.045)
				impact_ticks = 60
				break
	if not convoy_left:
		phase = Phase.WON
		sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
	elif convoy_timer<=0:
		phase = Phase.LOST
		sim.cause = ArenaPowers.Cause.ESCAPED
		sim.loss_ticks = 96

func drop_escort() -> void:
	escort_carrying = false
	escort_waiting = true
	escort_pos = escort_pos.clamp(Vector2.ONE*770,Vector2.ONE*(ArenaPowers.WORLD-770))

func escort(sim: ArenaPowers) -> void:
	var hero := sim.trails[0]
	var p := hero.body[0]
	if escort_waiting:
		if not hero.hit and p.distance_squared_to(escort_pos)<=95*95:
			escort_carrying = true
			escort_waiting = false
	elif escort_carrying:
		if hero.hit:
			drop_escort()
			return
		escort_pos = escort_pos.lerp(hero.body[mini(hero.count-1,6)],0.14)
		if p.distance_squared_to(portal_pos)<=115*115:
			escort_done += 1
			escort_carrying = false
			escort_delay = 120
			next_egg_ticks = escort_delay
			sim.charge(20)
			sim.bounty(0,6)
			sim.burst(portal_pos,26,false,true)
			sim.sound_mask |= 1<<ArenaPowers.Sound.EGG
			sim.trigger_drive()
			sim.trigger_hitstop(3,0.14,0.04)
			if escort_done>=ESCORT_GOALS[sector]:
				phase = Phase.WON
				sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
	elif sim.eggs>escort_done:
		escort_carrying = true
		escort_pos = sim.event_pos
		first_egg = sim.event_pos
		var dir := p.direction_to(ArenaPowers.CENTER) if p!=ArenaPowers.CENTER else Vector2.RIGHT
		portal_pos = sim.safe_target(p,p+dir*1050,1050,520)
		if hero.hit:
			drop_escort()
	else:
		escort_delay = maxi(0,escort_delay-1)
		next_egg_ticks = escort_delay
		if not escort_delay:
			egg_hunt(sim)

func egg_hunt(sim: ArenaPowers) -> void:
	if sim.event==ArenaPowers.Event.EGG:
		return
	sim.start_event(ArenaPowers.Event.EGG)
	# Even at peak storm shrink the entire interaction circle stays reachable.
	var low := Vector2.ONE*770
	var high := Vector2.ONE*(ArenaPowers.WORLD-770)
	var player := sim.trails[0].body[0]
	var candidate := sim.event_pos.clamp(low,high)
	if candidate.distance_squared_to(player)<300*300 or (sim.eggs and candidate.distance_squared_to(first_egg)<400*400):
		var anchor := player.clamp(low,high)
		var dx := 560.0 if player.x<ArenaPowers.CENTER.x else -560.0
		var dy := 560.0 if player.y<ArenaPowers.CENTER.y else -560.0
		candidate = anchor+Vector2(dx,0)
		if sim.eggs and candidate.distance_squared_to(first_egg)<400*400:
			candidate = anchor+Vector2(0,dy)
	if not sim.clear_ground(candidate,130):
		for j: int in 24:
			candidate = ArenaPowers.CENTER+Vector2.from_angle(j*TAU/24)*1100
			if candidate.distance_squared_to(player)>=90000 and candidate.distance_squared_to(first_egg)>=160000 and sim.clear_ground(candidate,130):
				break
	sim.event_pos = candidate

func stars(elapsed: int, eggs: int) -> int:
	if phase!=Phase.WON:
		return 0
	if lives>=3 or eggs>0 or elapsed<=LIMIT_SECONDS[stage]*60:
		return 3
	return 2 if lives>=2 else 1

func number() -> int:
	return sector*6+stage

func boss_fight() -> bool:
	return stage>=4

func convoy_count() -> int:
	return convoy_total-convoy_left

func goal_title(j: int) -> String:
	if j==1:
		return "УР."
	match stage:
		0: return HUNT_NAMES[sector]
		1: return "ВАГОНЫ"
		2: return "КОЛЬЦА"
		3: return "МАЛЫШИ"
		4: return "ДО СТРАЖА"
	return "ДО БОССА"

func goal_need(j: int) -> int:
	if j==1:
		return goal_level
	match stage:
		0: return scaled(HUNT_KILLS[sector])
		1: return convoy_total
		2: return scaled(RING_GOALS[sector])
		3: return ESCORT_GOALS[sector]
		4: return required
	return required

func goal_amount(sim: ArenaPowers, j: int) -> int:
	if j==1:
		return sim.trails[0].level
	match stage:
		0: return hunted(sim)
		1: return convoy_count()
		2: return sim.encircles
		3: return escort_done
	return portal_energy

const BIOME: Array[String] = ["Квантовые Джунгли","Лавовый Каньон","Ледяной Хребет","Долина Бурь","Цитадель Техно-Гения Леонида"]
const BOSS: Array[String] = ["Техно-Раптор","Магма-Спинозавр","Крио-Мозазавр","Грозовой Птера-Мех","МЕГА-ТЕХНО-РЕКС"]
const RESCUE: Array[String] = ["Велоцираптор","Спинозавр","Мозазавр","Птеранодон","Тираннозавр"]
const TINT: Array[Color] = [Color("ffbf30"),Color("ff642a"),Color("71ecff"),Color("cf87ff"),Color("2affbb")]
const ZONES := 36
const RADIUS := 108.0
const TARGET := 1
const MINE := 2
const RAM := 3

class Actors:
	var pool: ObjectPool
	var xy := PackedVector2Array()
	var vel := PackedVector2Array()
	var left := PackedInt32Array()
	func _init(n: int) -> void:
		pool = ObjectPool.new(n)
		xy.resize(n)
		vel.resize(n)
		left.resize(n)
	func add(p: Vector2, v: Vector2, duration: int) -> int:
		var k: int = pool.acquire()
		if k>=0:
			xy[k] = p
			vel[k] = v
			left[k] = duration
		return k
	func clear() -> void:
		for i: int in left.size():
			if pool.used[i]:
				pool.release(i)

var sector: int
var phase: int = Phase.GATHER
var lives: int = HEARTS
var required: int
var armor: int
var siren: int = 0
var boss := Vector2.ZERO
var angle: float = 0.0
var attack: int = Attack.WAIT
var timer: int = 0
var pattern: int = 1
var immunity: int = 0
var stun: int = 0
var slow: int = 0
var turbo: int = 0
var speed: float = 1.0
var zones := SpatialHashGrid.new(ZONES)
var ring_cd := PackedInt32Array()
var mines := SpatialHashGrid.new(3)
var mine_cd := PackedInt32Array([0,0,0])
var mine_count: int = 0
var ice := Actors.new(24)
var lava := Actors.new(16)
var swarm := Actors.new(8)
var last_hit: int = 0
var hurt: bool = false
var hurt_cause := ArenaPowers.Cause.BOSS
var warned: int = 0

func _init(index: int, task: int = 5, titan: bool = false) -> void:
	sector = index
	titan_mode = titan
	eggs_needed = 3 if index>=3 else 2
	stage = task
	setup_turrets()
	convoy_total = scaled(CONVOY_CARS[index])
	convoy_left = convoy_total
	escort_done = 0
	escort_carrying = false
	match stage:
		0:
			goal_level = HUNT_LEVEL[index]
			starting(NEED[index],0,index)
		1:
			goal_level = 0
			starting(0,0,index)
		2:
			goal_level = RING_LEVEL[index]
			starting(0,0,index)
		3:
			goal_level = 0
			starting(0,0,index)
		4:
			goal_level = WAR_LEVEL[index]
			starting(GUARD_NEED[index],GUARD_ARMOR[index],index)
		_:
			goal_level = WAR_LEVEL[index]
			starting(NEED[index],ARMOR[index],index)

static func titan_value(base: int) -> int:
	return ceili(base*1.35)

func scaled(base: int) -> int:
	return titan_value(base) if titan_mode else base

func attack_pause(base: int) -> int:
	return maxi(1,roundi(base*0.85)) if titan_mode else base

func starting(need: int, plates: int, index: int) -> void:
	required = scaled(need) if stage==5 else need
	if titan_mode and plates>0:
		plates += 2
	start_armor = plates
	armor = start_armor
	boss_trail.count = 18 if stage==4 or stage<4 else 24+sector*3
	convoy_alive.resize(maxi(6,convoy_total))
	if stage==1:
		convoy_timer = LIMIT_SECONDS[1]*60
		for c: int in convoy_total:
			convoy_alive[c] = 1
		boss_trail.count = mini(Trail.CAP-1,10+convoy_total*4)
		boss_trail.thickness(1.8)
		place_convoy()
	ring_cd.resize(ZONES)
	for i: int in ZONES:
		var x: int = i%6
		var y: int = floori(i/6.0)
		zones.insert(i,Vector2(350+x*680+(y%2)*92,325+y*680+(x%2)*99))

func zone_state(i: int, tick: int) -> int:
	if sector==1:
		var t: int = (tick+47*i)%336
		return 1 if t<84 else (2 if t<174 else 0)
	if sector==4:
		var phase_tick := (tick+67*i)%402
		return 2 if phase_tick<210 else (1 if phase_tick<282 else 3)
	if sector==3 and ring_cd[i]>tick:
		return 0
	return 2

func mark_hurt(reason: int) -> void:
	if not hurt:
		hurt_cause = reason
	hurt = true

func terrain(sim: ArenaPowers) -> void:
	slow = maxi(0,slow-1)
	turbo = maxi(0,turbo-1)
	speed = 0.6 if slow else 1.0
	hurt = false
	sim.bonus_zone = false
	steering = 1.0
	if sector==1:
		for i: int in range(1,sim.actors):
			var bot := sim.trails[i]
			bot.burn = maxi(0,bot.burn-1)
			if not bot.burn:
				var z := zones.nearest(bot.body[0],RADIUS)
				if z>=0 and zone_state(z,sim.tick)==2:
					bot.burn = 90
					if bot.level==1:
						bot.hit = true
					else:
						bot.mass = maxi(15,Trail.THRESHOLD[bot.level-2])
						bot.grow(0,false)
	var k: int = zones.nearest(sim.trails[0].body[0],RADIUS)
	if k>=0 and sector==4 and zone_state(k,sim.tick)==3:
		mark_hurt(ArenaPowers.Cause.REACTOR)
	if k<0 or zone_state(k,sim.tick)!=2:
		return
	match sector:
		0,4:
			sim.bonus_zone = true
			if sector==0:
				sim.crystal.pull(sim.trails[0].body[0],180,4)
		1:
			mark_hurt(ArenaPowers.Cause.GEYSER)
		2:
			speed *= 1.45
			steering = 0.88
		3:
			turbo = 150
			ring_cd[k] = sim.tick+360
			sim.charge(12)
			var origin := sim.trails[0].body[0]
			for i: int in range(1,sim.actors):
				var bot := sim.trails[i]
				var delta := bot.body[0]-origin
				if delta.length_squared()<48400:
					bot.angle = delta.angle()
					bot.advance(bot.angle,96)

func fixed_point(p: Vector2) -> Vector2:
	return p.clamp(Vector2(90,90),Vector2(4006,4006))

func mine_position(head: Vector2, index: int, sim: ArenaPowers) -> Vector2:
	var axis := (boss-head).normalized()
	if axis==Vector2.ZERO:
		axis = (ArenaPowers.CENTER-head).normalized()
	if axis==Vector2.ZERO:
		axis = Vector2.RIGHT
	var radius := 290.0+index*63
	var offset := 0.53 if index==0 else (-0.53 if index==1 else 0.16)
	for j: int in 8:
		var candidate := head+axis.rotated(offset+j*PI/4)*radius
		if fixed_point(candidate)==candidate and sim.clear_ground(candidate,65):
			return candidate
	return sim.safe_target(head,head+head.direction_to(ArenaPowers.CENTER)*radius,radius,90)

func enter_boss(sim: ArenaPowers) -> void:
	phase = Phase.FIGHT
	sim.sound_mask |= 1 << ArenaPowers.Sound.BOSS_WARN
	var head: Vector2 = sim.trails[0].body[0]
	var axis: Vector2 = (ArenaPowers.CENTER-head).normalized()
	if axis == Vector2.ZERO:
		axis = Vector2.RIGHT
	boss = head+axis*690
	angle = (-axis).angle()
	boss_trail.reset(boss,angle,boss_trail.count)
	boss_trail.thickness(2.0 if stage==4 else 2.0+sector*0.15)
	for j: int in boss_trail.count+1:
		boss_trail.body[j] = boss+axis*j*boss_trail.gap
	sim.radio.say(RadioFeed.Cue.ELITE if stage==4 else RadioFeed.Cue.BOSS)
	mine_count = 3 if sector>=3 else 2
	mines.clear()
	for i: int in mine_count:
		mines.insert(i,mine_position(head,i,sim))
	attack = Attack.WAIT
	timer = attack_pause(62)

func mine_delay() -> int:
	return 240 if sector==4 else 480

func warning_length() -> int:
	return 50 if sector==2 else 56

func begin_warning(p: Vector2) -> void:
	angle = (p-boss).angle()
	pattern = clampi(start_armor+1-armor,1,4) if sector==4 and stage==5 else 1
	attack = Attack.WARN
	timer = warning_length()
	warned += 1

func charges() -> bool:
	return stage==4 or (stage==5 and (sector==0 or sector==1 or sector==4))

func fires() -> bool:
	return stage==5 and (sector==2 or (sector==4 and pattern>=3))

func drones() -> bool:
	return stage==5 and (sector==3 or (sector==4 and pattern>=4))

func strike() -> void:
	attack = Attack.STRIKE
	timer = 52 if charges() else 24
	if fires():
		for i: int in range(-3,4):
			ice.add(boss,Vector2.from_angle(angle+i*0.175)*13.5,170)
	if drones():
		for i: int in 4:
			var dir := Vector2.from_angle(angle+(i-1.5)*0.65)
			swarm.add(boss+dir*90,dir*6.8,360)

func glide(to: Vector2) -> void:
	var v := fixed_point(to)-boss
	if v.length_squared()<0.00001:
		return
	boss_trail.body[0] = boss
	boss_trail.advance(v.angle(),v.length())
	boss = boss_trail.body[0]

func push_away(head: Vector2) -> void:
	var away := (boss-head).normalized()
	glide(boss+(away if away!=Vector2.ZERO else -Vector2.from_angle(angle))*100)

func clear_spawn(p: Vector2) -> bool:
	if boss.distance_squared_to(p)<=90000:
		return false
	for i: int in range(1,boss_trail.count+1):
		if boss_trail.body[i].distance_squared_to(p)<=67600:
			return false
	for i: int in 8:
		if swarm.pool.used[i] and swarm.xy[i].distance_squared_to(p)<=67600:
			return false
	return true

func damage(sim: ArenaPowers, reason: int) -> bool:
	if reason==MINE and boss.distance_squared_to(sim.trails[0].body[0])>720*720:
		return false
	if sim.mega_ticks and sim.boss_hit_this_mega:
		if reason==RAM:
			push_away(sim.trails[0].body[0])
		return false
	if immunity>0 or phase!=Phase.FIGHT:
		return false
	if sim.mega_ticks:
		sim.boss_hit_this_mega = true
	armor -= 1
	var fx_slot: int = (sim.fx_head + sim.fx_count) % ArenaPowers.FX_QUEUE_CAP
	if sim.fx_count < ArenaPowers.FX_QUEUE_CAP:
		sim.fx_count += 1
	else:
		sim.fx_head = (sim.fx_head + 1) % ArenaPowers.FX_QUEUE_CAP
	sim.fx_pos[fx_slot] = boss
	sim.fx_kind[fx_slot] = ArenaPowers.FloatText.ARMOR_HIT
	sim.bounty(10,5)
	sim.trigger_drive()
	sim.trigger_hitstop(3,0.16,0.045)
	sim.radio.say(RadioFeed.Cue.HIT)
	if armor*2<=start_armor and not rage:
		rage = true
		if stage==5:
			shrink_ticks = 150
		if stage>=4:
			var hero_pos: Vector2 = sim.trails[0].body[0]
			var first := -1
			var second := -1
			var first_dist := INF
			var second_dist := INF
			for i: int in range(1,sim.actors):
				if sim.trails[i].role!=0:
					continue
				var dist: float = sim.trails[i].body[0].distance_squared_to(hero_pos)
				if dist<first_dist:
					second = first
					second_dist = first_dist
					first = i
					first_dist = dist
				elif dist<second_dist:
					second = i
					second_dist = dist
			if first>=0:
				sim.trails[first].escape_ticks = 0
				sim.hunt_ticks[first] = 0
			if second>=0:
				sim.trails[second].escape_ticks = 0
				sim.hunt_ticks[second] = 0
		speed_factor = 1.24
		sim.radio.say(RadioFeed.Cue.RAGE)
	immunity = 120
	stun = 42
	impact_ticks = 90
	last_hit = reason
	attack = Attack.WAIT
	timer = attack_pause(48 if rage else 78)
	sim.impact = true
	sim.sound_mask |= 1<<ArenaPowers.Sound.HIT
	sim.scatter(sim.crystal,boss,112,14,1)
	sim.scatter(sim.coins,boss,100,10,1)
	push_away(sim.trails[0].body[0])
	if armor<=0:
		phase = Phase.BURST
		final_ticks = 84
		sim.run_coins += 20 if stage==4 else 50+sector*10
		sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
	return true

func advance_boss(sim: ArenaPowers) -> void:
	var head: Vector2 = sim.trails[0].body[0]
	immunity = maxi(0,immunity-1)
	if stun:
		stun -= 1
		return
	timer -= 1
	match attack:
		Attack.WAIT:
			var delta: Vector2 = head-boss
			angle = delta.angle()
			var steering := 0.38 if delta.length_squared()>550*550 else 1.25
			if delta.length_squared()<240*240:
				steering = 1.98
			var heading := rotate_toward(boss_trail.angle,angle+steering,0.055)
			glide(boss+Vector2.from_angle(heading)*(7.2 if steering<1 else 4.8)*(1.0+sector*0.06)*speed_factor)
			if timer<=0:
				begin_warning(head)
		Attack.WARN:
			if timer<=0:
				strike()
		Attack.STRIKE:
			if charges():
				glide(boss+Vector2.from_angle(angle)*(24.0 if sector==4 and pattern==4 else 18.5)*speed_factor)
				if (sector==1 or (sector==4 and pattern>=2)) and timer%6==0:
					lava.add(fixed_point(boss_trail.body[boss_trail.count]),Vector2.ZERO,300)
			if timer<=0:
				attack = Attack.WAIT
				timer = attack_pause(38 if rage else 62)

func contacts(sim: ArenaPowers) -> void:
	var p: Vector2 = sim.trails[0].body[0]
	var dist: float = boss.distance_squared_to(p)
	var radius := sim.trails[0].hit_radius+boss_trail.hit_radius
	if sim.mega_ticks and dist<=(radius+58)*(radius+58):
		damage(sim,RAM)
		return
	var mine: int = mines.nearest(boss,56)
	if mine>=0 and mine_cd[mine]==0 and damage(sim,MINE):
		mines.remove(mine)
		mine_cd[mine] = mine_delay()
		return
	if attack==Attack.STRIKE or (not charges() and attack==Attack.WAIT):
		var n: int = sim.hulls.query(boss,66)
		for j: int in n:
			var k: int = sim.hulls.nearby[j]
			if k>=2 and k<Trail.CAP and boss.distance_squared_to(sim.hulls.point[k])<dist and damage(sim,TARGET):
				return
	if not sim.mega_ticks and stun==0:
		if dist<=(radius+20)*(radius+20):
			mark_hurt(ArenaPowers.Cause.BOSS)
		for i: int in range(1,boss_trail.count+1):
			if boss_trail.body[i].distance_squared_to(p)<=radius*radius:
				mark_hurt(ArenaPowers.Cause.BOSS)
				break

func hazards(sim: ArenaPowers) -> void:
	var p: Vector2 = sim.trails[0].body[0]
	for k: int in mine_count:
		if not mine_cd[k] and mines.point[k].distance_squared_to(p)>920*920:
			mines.relocate(k,mine_position(p,k,sim))
		if mine_cd[k]>0:
			mine_cd[k] -= 1
			if mine_cd[k]==0:
				mines.insert(k,mine_position(p,k,sim))
	for i: int in 24:
		if not ice.pool.used[i]:
			continue
		var from: Vector2 = ice.xy[i]
		ice.xy[i] += ice.vel[i]
		ice.left[i] -= 1
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p,from,ice.xy[i])
		if closest.distance_squared_to(p)<=32*32:
			if not sim.mega_ticks and sim.trails[0].grace<=0:
				if slow:
					mark_hurt(ArenaPowers.Cause.ICE)
				else:
					slow = 210
			ice.pool.release(i)
		elif ice.left[i]<=0:
			ice.pool.release(i)
	for i: int in 16:
		if lava.pool.used[i]:
			lava.left[i] -= 1
			if lava.left[i]<=0:
				lava.pool.release(i)
			elif lava.xy[i].distance_squared_to(p)<62*62:
				mark_hurt(ArenaPowers.Cause.LAVA)
	for i: int in 8:
		if not swarm.pool.used[i]:
			continue
		var dir: Vector2 = (p-swarm.xy[i]).normalized()
		swarm.vel[i] = swarm.vel[i].lerp(dir*6.8,0.085)
		swarm.xy[i] += swarm.vel[i]
		swarm.left[i] -= 1
		var idx := -1
		var n: int = sim.hulls.query(swarm.xy[i],32)
		for j: int in n:
			var k: int = sim.hulls.nearby[j]
			if k<Trail.CAP:
				idx = k if idx<0 else mini(idx,k)
		if idx>=0:
			if idx==0 and not sim.mega_ticks:
				mark_hurt(ArenaPowers.Cause.DRONE)
			else:
				sim.scatter(sim.crystal,swarm.xy[i],30,2,1)
				sim.burst(swarm.xy[i],10,true)
				sim.charge(4)
				sim.sound_mask |= 1<<ArenaPowers.Sound.BOOM
			swarm.pool.release(i)
		elif swarm.left[i]<=0:
			swarm.pool.release(i)

func finale(sim: ArenaPowers) -> void:
	if stage==5:
		sim.edge = lerpf(ArenaPowers.EDGE,sim.edge,float(final_ticks-1)/final_ticks)
	final_ticks -= 1
	impact_ticks = maxi(0,impact_ticks-1)
	var j := mini(boss_trail.count,floori((84-final_ticks)*boss_trail.count/82.0))
	if final_ticks%2==0:
		sim.burst(boss_trail.body[j],11,true)
	if not final_ticks:
		phase = Phase.WON

func setup_turrets() -> void:
	turret_pos.resize(TURRET_CAP)
	turret_angle.resize(TURRET_CAP)
	turret_state.resize(TURRET_CAP)
	turret_timer.resize(TURRET_CAP)
	if sector==4:
		turret_count = 4 if stage>=4 else 3
	elif sector>0 and stage>=3:
		turret_count = 2
	if titan_mode and (stage>=2 or turret_count>0):
		turret_count = 2 if sector==0 else mini(4,turret_count+1)
	for t: int in turret_count:
		var theta := TAU*t/turret_count
		turret_pos[t] = ArenaPowers.CENTER+Vector2.from_angle(theta)*910
		turret_angle[t] = theta+PI
		turret_state[t] = 1
		turret_timer[t] = 125 if titan_mode else 150

func ram_touches(p: Vector2) -> bool:
	if phase!=Phase.FIGHT or attack!=Attack.STRIKE or not charges():
		return false
	for j: int in boss_trail.count+1:
		if p.distance_squared_to(boss_trail.body[j])<=4624:
			return true
	return false

func turrets(sim: ArenaPowers) -> void:
	var hero := sim.trails[0]
	var p := hero.body[0]
	for t: int in turret_count:
		if not turret_state[t]:
			continue
		var base := turret_pos[t]
		var delta := p-base
		if (sim.mega_ticks and delta.length_squared()<=4624) or ram_touches(base):
			turret_state[t] = 0
			sim.burst(base,24,true,true)
			sim.scatter(sim.coins,base,85,8,1)
			sim.scatter(sim.crystal,base,90,8,1)
			sim.battle_money += 15
			sim.charge(15,true)
			var fx_slot: int = (sim.fx_head + sim.fx_count) % ArenaPowers.FX_QUEUE_CAP
			if sim.fx_count < ArenaPowers.FX_QUEUE_CAP:
				sim.fx_count += 1
			else:
				sim.fx_head = (sim.fx_head + 1) % ArenaPowers.FX_QUEUE_CAP
			sim.fx_pos[fx_slot] = base
			sim.fx_kind[fx_slot] = ArenaPowers.FloatText.TURRET
			sim.sound_mask |= (1<<ArenaPowers.Sound.SHATTER)|(1<<ArenaPowers.Sound.BOOM)
			sim.trigger_drive()
			sim.trigger_hitstop(3,0.15,0.04)
			continue
		match turret_state[t]:
			1:
				turret_angle[t] = rotate_toward(turret_angle[t],delta.angle(),0.055)
				turret_timer[t] = maxi(0,turret_timer[t]-1)
				if not turret_timer[t] and delta.length_squared()<902500:
					turret_state[t] = 2
					turret_timer[t] = 55
			2:
				if turret_timer[t]>35:
					turret_angle[t] = rotate_toward(turret_angle[t],delta.angle(),0.026)
				turret_timer[t] -= 1
				if not turret_timer[t]:
					turret_state[t] = 3
					turret_timer[t] = 28
					sim.sound_mask |= 1<<ArenaPowers.Sound.LASER
			3:
				turret_timer[t] -= 1
				if not turret_timer[t]:
					turret_state[t] = 1
					turret_timer[t] = 125 if titan_mode else 150
		if turret_state[t]==3 and not sim.mega_ticks and hero.grace<=0:
			var end := base+Vector2.from_angle(turret_angle[t])*780
			var nearest := Geometry2D.get_closest_point_to_segment(p,base,end)
			var r := hero.hit_radius+14
			if nearest.distance_squared_to(p)<=r*r:
				mark_hurt(ArenaPowers.Cause.LASER)

func begin_siren(sim: ArenaPowers) -> void:
	next_egg_ticks = 0
	sim.radio.say(RadioFeed.Cue.ALERT)
	phase = Phase.SIREN
	siren = 120
	sim.sound_mask |= (1<<ArenaPowers.Sound.SIREN)|(1<<ArenaPowers.Sound.GLITCH)

func update(sim: ArenaPowers, defer_escort: bool = false) -> void:
	impact_ticks = maxi(0,impact_ticks-1)
	if phase==Phase.GATHER:
		prepare_wave(sim)
		if stage==0:
			if not hurt and sim.trails[0].level>=goal_level and hunted(sim)>=scaled(HUNT_KILLS[sector]):
				phase = Phase.WON
				sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
		elif stage==1:
			convoy(sim)
		elif stage==2:
			if sim.encircles>=scaled(RING_GOALS[sector]) and sim.trails[0].level>=goal_level:
				phase = Phase.WON
				sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
		elif stage==3 and not defer_escort:
			escort(sim)
		elif stage>=4 and portal_energy>=required and sim.trails[0].level>=goal_level:
			begin_siren(sim)
	elif phase==Phase.SIREN:
		siren -= 1
		if not siren:
			enter_boss(sim)
	elif phase==Phase.FIGHT:
		fight_ticks += 1
		if stage==4 and fight_ticks==360:
			sim.start_intrusion(true)
		if stage==5 and rage:
			shrink_ticks = maxi(0,shrink_ticks-1)
			sim.edge = move_toward(sim.edge,ArenaPowers.EDGE+SHRINK,SHRINK/300)
		advance_boss(sim)
		hazards(sim)
		contacts(sim)
	if turret_count and phase<Phase.BURST:
		turrets(sim)
	if hurt and phase<Phase.BURST and not sim.mega_ticks and sim.trails[0].grace<=0:
		if sim.modules[ArenaPowers.Module.SHIELD]:
			sim.modules[ArenaPowers.Module.SHIELD] = 0
			sim.trails[0].grace = 1.1+sim.bonus.guard
			if sim.bonus.wave:
				sim.deck.wave(sim,self,sim.bonus.wave,true)
			sim.sound_mask |= 1<<ArenaPowers.Sound.SHIELD
		else:
			sim.trails[0].hit = true
