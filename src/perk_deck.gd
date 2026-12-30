class_name PerkDeck
extends RefCounted

const NAMES := ["Огненный След","Шоковая Аура","Квантовый Пылесос","Бронебойный Хвост","Энерго-Вампир","Орбитальный Щит"]
const A := ["Оставляй искры на 2 с.","Раз в 3 с молния бьёт","Лут сам летит к тебе.","За победы и удары по боссу","Победа над змеёй","Шар вокруг головы"]
const B := ["Замедляй и сбивай добычу!","добычу или дрона.","Сбор ещё на 5,3 звена","+40% монет и +30% заряда","восстанавливает весь рывок.","сбивает дронов и лёд."]
var perk_tiers_offered := 0
var active := false
var guard_ticks := 0
var mask := 0
var choices := PackedInt32Array([-1,-1,-1])
var tier := 0
var high := 0
var orbit := Vector2.ZERO
var bolt := Vector2.ZERO
var zap := 0
var pulse := 0
var wave_center := Vector2.ZERO
var wave_size := 0
var buddy := Vector2.ZERO
var fire := Mission.Actors.new(16)
var mines := Mission.Actors.new(6)
var mine_cd := 0
var slows := PackedInt32Array()
var kills := PackedByteArray()
var next_zap := 0
var collected := 0
var salvage := -1

func _init() -> void:
	slows.resize(15)
	kills.resize(15)

func offer(level: int, rng: RandomNumberGenerator) -> bool:
	high = maxi(high,level)
	if active:
		return true
	for j: int in 2:
		if high>=3+2*j and not perk_tiers_offered&(1<<j):
			perk_tiers_offered |= 1<<j
			tier = 3+2*j
			guard_ticks = 21
			var excluded := mask
			for i: int in 3:
				var k := rng.randi_range(0,5)
				while excluded&(1<<k):
					k = (k+1)%6
				choices[i] = k
				excluded |= 1<<k
			active = true
			return true
	return false

func pick(i: int,tick: int) -> bool:
	if guard_ticks>0 or not active or i<0 or i>2:
		return false
	mask |= 1<<choices[i]
	if choices[i]==1:
		next_zap = tick+180
	active = false
	return true

func intercept(s: ArenaPowers,m: Mission,center: Vector2,radius: float,blade: bool = false,one: bool = false) -> bool:
	if not m:
		return false
	var hit := false
	var axis := Vector2.from_angle(s.trails[0].angle)
	for k: int in 32:
		var list := m.swarm if k<8 else m.ice
		var idx := k if k<8 else k-8
		if not list.pool.used[idx]:
			continue
		var delta := list.xy[idx]-center
		if blade:
			if delta.dot(axis)<0 or delta.dot(axis)>radius or absf(delta.cross(axis))>36:
				continue
		elif delta.length_squared()>radius*radius:
			continue
		s.burst(list.xy[idx],6,true)
		list.pool.release(idx)
		hit = true
		if one:
			break
	return hit

func wave(s: ArenaPowers,m: Mission,size: int,repel: bool) -> void:
	pulse = 24
	wave_size = size
	wave_center = s.trails[0].body[0]
	intercept(s,m,wave_center,size)
	if repel:
		for i: int in range(1,s.actors):
			var t := s.trails[i]
			var delta := t.body[0]-wave_center
			if delta.length_squared()<size*size:
				t.angle = delta.angle()
				t.body[0] += Vector2.from_angle(t.angle)*64
				t.escape_ticks = 32
				t.evade = 0

func strike(s: ArenaPowers,m: Mission,radius: float) -> void:
	var p := s.trails[0].body[0]
	var best := radius*radius
	var target := -1
	if m:
		for i: int in 8:
			if m.swarm.pool.used[i]:
				var dist := p.distance_squared_to(m.swarm.xy[i])
				if dist<=best:
					best = dist
					target = i+16
	for i: int in range(1,s.actors):
		if not s.is_active(i):
			continue
		if s.trails[i].level+s.bonus.gap>s.trails[0].level or kills[i]:
			continue
		var dist := p.distance_squared_to(s.trails[i].body[0])
		if dist<=best:
			best = dist
			target = i
	if target<0:
		return
	if target>=16:
		bolt = m.swarm.xy[target-16]
		m.swarm.pool.release(target-16)
	else:
		bolt = s.trails[target].body[0]
		kills[target] = 1
	zap = 16
	s.burst(bolt,8,true)

func traps(s: ArenaPowers,pool: Mission.Actors,blast: bool) -> void:
	var radius := s.bonus.mine_radius if blast else 38
	for j: int in pool.left.size():
		if not pool.pool.used[j]:
			continue
		pool.left[j] -= 1
		for i: int in range(1,s.actors):
			if not s.is_active(i):
				continue
			if s.trails[i].body[0].distance_squared_to(pool.xy[j])<=radius*radius:
				slows[i] = 90
				if blast or s.trails[i].level+s.bonus.gap<=s.trails[0].level:
					kills[i] = 1
				s.burst(pool.xy[j],10,true)
				pool.left[j] = 0
				break
		if pool.left[j]<=0:
			pool.pool.release(j)

func update(s: ArenaPowers,m: Mission,dash: bool) -> void:
	var t := s.trails[0]
	var p := t.body[0]
	var b := s.bonus
	var tail := t.body[t.count-1]
	var powered := dash or s.mega_ticks>0
	zap = maxi(0,zap-1)
	pulse = maxi(0,pulse-1)
	if b.reach and powered:
		intercept(s,m,p,b.reach,true)
	if b.period and s.tick%b.period==0:
		s.attach(ArenaPowers.Module.SHIELD)
	if b.slots[2]==6 and dash:
		s.burst(tail,2,true)
	if b.mine_radius:
		mine_cd = maxi(0,mine_cd-1)
		traps(s,mines,true)
		if dash and not mine_cd:
			mines.add(tail,Vector2.ZERO,420)
			mine_cd = 72
	if mask&1:
		traps(s,fire,false)
		if s.tick%8==0:
			fire.add(tail,Vector2.ZERO,120)
	if mask&2 and s.tick>=next_zap:
		strike(s,m,220)
		next_zap = s.tick+180
	if mask&32:
		orbit = p+Vector2.from_angle(s.tick*0.095)*72
		intercept(s,m,orbit,36)
	if b.role<0:
		return
	buddy = p+Vector2(-56,-83+10*sin(s.tick*0.064)).rotated(t.angle)
	match b.role:
		0:
			s.crystal.pull(p,180,22)
			s.coins.pull(p,180,22)
			s.capsules.pull(p,180,22)
		1:
			if s.tick%1680==0 and not intercept(s,m,p,330,false,true):
				s.attach(ArenaPowers.Module.SHIELD)
		2:
			if s.tick%300==0:
				strike(s,m,390)
		3:
			if s.tick%600==0:
				wave(s,m,360,false)
				s.burst(p,26,true)
				s.crystal.pull(p,360,330)
				s.coins.pull(p,360,330)
				s.capsules.pull(p,360,330)
