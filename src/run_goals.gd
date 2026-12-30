class_name RunGoals
extends RefCounted

const JOBS := ["Достигни Ур. 3","Достигни Ур. 5","Победи 3 змей","Съешь 2 в лоб","Открой яйцо","Собери монеты","Найди модули","Комбо ×8","Включи Мега-Силу","Будь первым 15 с","Откуси 3 хвоста","Поймай врага в кольцо"]
const TARGET := [3,5,3,2,1,25,3,8,1,15,3,1]
const CUPS := [0,100,250,450,700,1000,1500]
const RANKS := ["Юный Пилот","Следопыт","Охотник","Капитан","Мастер Арены","Командир Отряда","Легенда Дино-Земли"]
var job := 2
var progress := 0
var done := 0
var order := PackedInt32Array()
var baseline := 0
var crown_ticks := 0
var king := false
var best := 1
var place := 15
var notice := 0
var royal := 0
var bonus := 0
var cups := 0
var settled := false
var shrink := 0.0
var next_storm := 4800
var storm_age := -1

static func rank_for(total: int) -> int:
	for i: int in range(6,0,-1):
		if total>=CUPS[i]:
			return i
	return 0

func _init(seed_value: int) -> void:
	# Pick a different rotation each run, no duplicates within a trio.
	var first := seed_value%12
	for i: int in 12:
		order.append((first+i*7)%12)
	job = order[0]

func boundary(sim: ArenaPowers) -> void:
	if sim.tick==next_storm:
		next_storm += 4800
		storm_age = 0
		sim.radio.say(RadioFeed.Cue.STORM)
		sim.scatter(sim.crystal,ArenaPowers.CENTER,240,40,1)
		sim.scatter(sim.coins,ArenaPowers.CENTER,185,20,1)
		sim.capsules.reward(ArenaPowers.CENTER,1)
	if storm_age>=0:
		storm_age += 1
		shrink = smoothstep(0,300,storm_age)*(1.0-smoothstep(900,1200,storm_age))
		if storm_age>=1200:
			storm_age = -1
			shrink = 0
	sim.edge = ArenaPowers.EDGE+shrink*(ArenaPowers.WORLD-2*ArenaPowers.EDGE)*0.15

func value(sim: ArenaPowers) -> int:
	match job:
		0,1: return sim.trails[0].level
		2: return sim.kills
		3: return sim.head_eats
		4: return sim.eggs
		5: return sim.coins_taken
		6: return sim.pickups
		7: return sim.combo
		8: return sim.activations
		10: return sim.tail_cuts
		11: return sim.encircles
		_: return floori(crown_ticks/60.0)

func update(sim: ArenaPowers) -> void:
	notice = maxi(0,notice-1)
	royal = maxi(0,royal-1)
	best = maxi(best,sim.trails[0].level)
	place = 1
	for i: int in range(1,sim.actors):
		if not sim.is_active(i):
			continue
		if sim.trails[i].mass>sim.trails[0].mass:
			place += 1
	crown_ticks = crown_ticks+1 if place==1 else 0
	if not king and crown_ticks>=1200:
		king = true
		bonus += 40
		cups += 20
		royal = 150
		sim.burst(sim.trails[0].body[0],95,true)
		sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
	progress = maxi(0,value(sim)-baseline)
	if progress>=TARGET[job]:
		done += 1
		notice = 135
		bonus += 25
		cups += 10
		sim.sound_mask |= 1<<ArenaPowers.Sound.WIN
		job = order[done%order.size()]
		progress = 0
		baseline = value(sim) if job in [2,3,4,5,6,8,10,11] else 0
		if job==4 and sim.event!=ArenaPowers.Event.EGG:
			sim.start_event(ArenaPowers.Event.EGG)

func delta(dead: bool, ticks: int) -> int:
	if dead and place>5 and ticks<3600:
		return cups-10
	return cups+(18-2*place if place<=5 else 0)+maxi(0,best-2)*2
