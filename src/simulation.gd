class_name Simulation
extends ArenaPowers

const POPULATION := [11,12,13,13,14]
var bot_factor := 1.22
var bot_turn := 5.1
var hunt_ticks := PackedInt32Array()
var spark_dye := Color(0.5,1.0,1.0)
var hurt_vibe := false
var last_cause: String:
	get: return CAUSES[cause] if cause>=0 else ""
var loss_ticks := 0

const SPARKS := 160
var mission: Mission
var titan_mode := false
var spark_limit := SPARKS
var sparks := ObjectPool.new(SPARKS)
var spark_pos := PackedVector2Array()
var velocity := PackedVector2Array()
var ttl := PackedFloat32Array()
var fire := PackedByteArray()
var crashes: int = 0
var energy: float = 1.0
var boosting: bool = false
var exhausted: bool = false
var rebound: int = 0
var cam_center := CENTER
var cam_half := Vector2(740,456)
var kills_by_player := PackedByteArray()
const TRAPS: Array[Vector2] = [Vector2(1440,1640),Vector2(2670,1830),Vector2(2060,2740)]
var trap_ready := PackedInt32Array([0,0,0])

enum TournamentPhase { RUSH, ELIMINATION, FINAL, WON, LOST }
const TOURNAMENT_RUSH_TICKS := 3600
const TOURNAMENT_FINAL_TICKS := 7200
const TOURNAMENT_RUSH_TIME := 60
const TOURNAMENT_CUT_TIME := 120
const TOURNAMENT_PHASE2_EDGE := 1024.0
const TOURNAMENT_FINAL_EDGE := 1408.0
const TOURNAMENT_FINAL_SHRINK := 900
const TOURNAMENT_CHAMPION_SPEED := 1.2
var tournament_mode := false
var arena_biome := 0
var tournament_phase: int = TournamentPhase.RUSH
var tournament_won := false
var arena_champion := -1
var alive: int = AGENTS
var eliminated := PackedByteArray()
var tournament_ring: float = EDGE

func _init(seed_value: int = 6317, population: int = GEMS, sector: int = -1, stage: int = 5, profile: BonusProfile = null, titan: bool = false, tournament: bool = false, biome: int = 0) -> void:
	super._init()
	tournament_mode = tournament
	arena_biome = clampi(biome,0,4)
	bonus = profile if profile else PROFILE.new()
	if bonus.skin>0:
		spark_dye = Color(0.5,1.0,1.0).lerp(GearCatalog.COLORS[bonus.skin],0.36)
	deck = PerkDeck.new()
	goals = RunGoals.new(seed_value)
	titan_mode = titan
	if sector>=0 and not tournament_mode:
		mission = Mission.new(sector,stage,titan)
		actors = POPULATION[sector]
		bot_factor = 1.12+sector*0.075
		bot_turn = 4.7+sector*0.22
		if titan:
			bot_factor *= 1.18
			bot_turn *= 1.18
			mission.max_lives = 3
			mission.lives = mission.max_lives
		if bonus.wave:
			mission.max_lives += 1
			mission.lives = mission.max_lives
		if stage==3:
			goals.next_storm = 2400
	layout_obstacles(arena_biome if tournament_mode else sector)
	eliminated.resize(AGENTS)
	alive = actors
	rng.seed = seed_value
	piles.resize(8)
	expiry.resize(8)
	base_count = clampi(population,0,LIMIT)
	spark_pos.resize(SPARKS)
	velocity.resize(SPARKS)
	ttl.resize(SPARKS)
	fire.resize(SPARKS)
	kills_by_player.resize(AGENTS)
	hunt_ticks.resize(AGENTS)
	for i: int in actors:
		trails.append(Trail.new())
		spawn(i)
	for i: int in base_count:
		var pos: Vector2 = random_point()
		if i < 10:
			pos = CENTER + Vector2(115 + i * 58, sin(i * 0.64) * 55)
		crystal.put(pos)
	for i: int in 16:
		var pos: Vector2 = random_point()
		if i < 4:
			pos = CENTER + Vector2.from_angle(0.52+i*1.56)*272
		capsules.put(pos,i%4)
	for i: int in 45:
		coins.put(random_point(),1)
	event_delay = rng.randi_range(2700,3600)
	if mission:
		start_event(Event.EGG)
		event_ticks = 1500
	rebuild_hulls()
	rank_top()

# DEF-20: each campaign season has exactly one Golden Egg dinosaur (5 + sector), rescued
# alongside its boss reward. Free Arena and Tournament only draw from seasons already reached:
# the biome's own species is preferred, then the earliest unsaved species up to max_egg_season.
func egg_rescue_candidate() -> int:
	var already: int = bonus.rescued | deck.collected
	if mission != null:
		return 5 + clampi(mission.sector,0,4)
	var preferred: int = 5 + arena_biome
	if arena_biome <= bonus.max_egg_season and (already & (1 << preferred)) == 0:
		return preferred
	for j: int in range(5, 6 + clampi(bonus.max_egg_season,0,4)):
		if (already & (1 << j)) == 0:
			return j
	return -1

func is_active(index: int) -> bool:
	return index>=0 and index<actors and (index==0 or eliminated[index]==0)

func tournament_finished() -> bool:
	return tournament_mode and (tournament_phase==TournamentPhase.WON or tournament_phase==TournamentPhase.LOST)

func tournament_wall() -> void:
	if tournament_phase==TournamentPhase.ELIMINATION:
		tournament_ring = EDGE+(TOURNAMENT_PHASE2_EDGE-EDGE)*clampf(float(tick-TOURNAMENT_RUSH_TICKS)/(TOURNAMENT_FINAL_TICKS-TOURNAMENT_RUSH_TICKS),0.0,1.0)
	elif tournament_phase==TournamentPhase.FINAL:
		tournament_ring = minf(TOURNAMENT_FINAL_EDGE,tournament_ring+(TOURNAMENT_FINAL_EDGE-TOURNAMENT_PHASE2_EDGE)/float(TOURNAMENT_FINAL_SHRINK))
	else:
		return
	edge = maxf(EDGE,tournament_ring)

func promote_champion() -> void:
	var best := -1
	for i: int in range(1,actors):
		if eliminated[i]:
			continue
		if best<0 or trails[i].mass>trails[best].mass:
			best = i
	arena_champion = best
	if best<0:
		return
	var champion: Trail = trails[best]
	if champion.mass<Trail.THRESHOLD[5]:
		champion.grow(Trail.THRESHOLD[5]-champion.mass,false)
	arena_champion = best

func enter_tournament_final() -> void:
	if tournament_phase==TournamentPhase.FINAL:
		return
	tournament_phase = TournamentPhase.FINAL
	promote_champion()
	sound_mask |= 1<<Sound.BOSS_WARN

func eliminate_bot(index: int) -> void:
	eliminated[index] = 1
	alive = maxi(0,alive-1)
	if arena_champion==index:
		arena_champion = -1

func tournament_update() -> void:
	if not tournament_mode:
		return
	if tournament_phase==TournamentPhase.RUSH and tick>=TOURNAMENT_RUSH_TICKS:
		tournament_phase = TournamentPhase.ELIMINATION
		sound_mask |= 1<<Sound.SIREN
	if tournament_phase==TournamentPhase.ELIMINATION and (tick>=TOURNAMENT_FINAL_TICKS or alive<=3):
		enter_tournament_final()
	if tournament_phase>=TournamentPhase.ELIMINATION and tournament_phase<=TournamentPhase.FINAL:
		tournament_wall()
		if tournament_phase==TournamentPhase.FINAL and (arena_champion<0 or eliminated[arena_champion]):
			promote_champion()

func spawn(i: int) -> void:
	var s: Trail = trails[i]
	if i == 0:
		var retained := bonus.start_mass if tick==0 and not crashes else maxi(15,Trail.THRESHOLD[maxi(0,s.level-2)])
		var spawn_point: Vector2 = CENTER
		var margin := edge+1000.0
		for attempt: int in 128:
			if attempt:
				spawn_point = Vector2(rng.randf_range(margin,WORLD-margin),rng.randf_range(margin,WORLD-margin))
			var boss_clear: bool = not mission or mission.phase!=Mission.Phase.FIGHT or mission.clear_spawn(spawn_point)
			if boss_clear and clear_ground(spawn_point,96) and hulls.nearest(spawn_point,280.0 if mission else 220.0,0,Trail.CAP) < 0:
				break
		if not clear_ground(spawn_point,96):
			spawn_point = CENTER
		var heading := (CENTER-spawn_point).angle() if spawn_point!=CENTER else 0.0
		s.reset(spawn_point,heading,15)
		s.grow(retained-15,true)
		s.coil(spawn_point,Vector2.ONE*(edge+49.0),Vector2.ONE*(WORLD-edge-49.0))
		s.grace = 2.2+bonus.guard
		return
	s.role = (i-1)%3
	var grade := 3+i%2
	if i<=3 or i==9 or i==12:
		grade = 1+i%2
	elif i==6 or i==8 or i==14:
		grade = 5 if i==6 else 6
	hunt_ticks[i] = 0
	if (not mission or mission.sector>=2) and (i==5 or i==10 or (i==13 and mission)):
		grade = 6 if i==5 else 5
	if mission and mission.titan_mode and (i==4 or i==7 or i==11):
		grade = 6 if i==4 else 5
	var kind := class_for(i)
	if kind==Trail.EnemyClass.SCOUT:
		grade = 1+i%2
	elif kind==Trail.EnemyClass.SHIELDED:
		grade = 3+i%2
	var length: int = mini(44,10+grade*5)
	var origin: Vector2 = Vector2.ZERO
	for attempt: int in 96:
		origin = random_point().clamp(Vector2.ONE*(edge+150),Vector2.ONE*(WORLD-edge-150))
		var delta: Vector2 = (origin-cam_center).abs()
		if (delta.x > cam_half.x+50 or delta.y > cam_half.y+50) and clear_ground(origin,90) and hulls.nearest(origin,120,i,Trail.CAP)<0:
			break
		if attempt == 95:
			origin = Vector2(edge+280 if cam_center.x>CENTER.x else WORLD-edge-280,edge+280 if cam_center.y>CENTER.y else WORLD-edge-280)
	if not clear_ground(origin,90):
		origin = Vector2(origin.x,CENTER.y+500)
	# Trailing segments extend away from the visible region.
	s.reset(origin,(cam_center-origin).angle(),length,base_speed(s,kind)*DT)
	s.enemy_class = kind
	if kind==Trail.EnemyClass.MINER:
		s.mine_cd = 210 if titan_mode else 270
	s.mass = maxi(length,Trail.THRESHOLD[grade-1])
	for j: int in length:
		s.body[j] = origin-Vector2.from_angle(s.angle)*j*s.gap

func class_for(i: int) -> Trail.EnemyClass:
	var ring := mission and mission.stage==2
	if i==2 or i==3 or (ring and (i==1 or i==9 or i==12)):
		return Trail.EnemyClass.SCOUT
	if titan_mode:
		if i==4 or i==7 or i==10:
			return Trail.EnemyClass.MINER
		if i==5 or (ring and (i==8 or i==6)) or (not ring and (i==1 or i==9)):
			return Trail.EnemyClass.SHIELDED
	elif not mission or mission.sector>0:
		if i==4 or i==7:
			return Trail.EnemyClass.SHIELDED
		if (not mission or mission.sector>=2) and (i==5 or i==10):
			return Trail.EnemyClass.MINER
	return Trail.EnemyClass.NORMAL

func bot_speed(i: int) -> float:
	return base_speed(trails[i],trails[i].enemy_class)*(TOURNAMENT_CHAMPION_SPEED if i==arena_champion else 1.0)

func base_speed(bot: Trail, kind: int) -> float:
	var speed := 174.0 if bot.role==2 else (226.0 if bot.role==0 else 202.0)
	return speed*bot_factor*(1.08 if kind==Trail.EnemyClass.SCOUT else 1.0)

func hunter_dash(i: int) -> bool:
	var bot := trails[i]
	if bot.role!=0 and i!=arena_champion:
		return false
	var hero := trails[0]
	var reach: float = 220.0 if i==arena_champion else 420.0
	if not hunt_ticks[i] and (i==arena_champion or hero.level<=bot.level+1) and bot.body[0].distance_squared_to(hero.body[0])<reach*reach:
		hunt_ticks[i] = 180
	if not hunt_ticks[i]:
		return false
	hunt_ticks[i] -= 1
	return hunt_ticks[i]>=120

func sensor(p: Vector2, angle: float, i: int) -> bool:
	var ahead: Vector2 = p + Vector2.from_angle(angle)*104.0
	var k := nearby_obstacle(ahead)
	if k>=0 and obs_pos[k].distance_squared_to(ahead)<104*104:
		return true
	return ahead.x<90 or ahead.y<90 or ahead.x>WORLD-90 or ahead.y>WORLD-90 or hulls.nearest(ahead,53.0,i,Trail.CAP)>=0

func avoid(s: Trail, i: int) -> float:
	var p: Vector2 = s.body[0]
	var front: bool = sensor(p,s.angle,i)
	var left: bool = sensor(p,s.angle-0.8,i)
	var right: bool = sensor(p,s.angle+0.8,i)
	if front:
		if left and right:
			return 2.4 if i%2 else -2.4
		return 1.45 if left or (not right and i%2) else -1.45
	if left != right:
		return 0.35 if left else -0.35
	return 0.0

func steer_bot(s: Trail, i: int) -> float:
	if s.trapped:
		return s.angle+(1.6 if i%2 else -1.6)
	var p: Vector2 = s.body[0]
	if minf(minf(p.x, p.y), minf(WORLD - p.x, WORLD - p.y)) < edge+123:
		return (CENTER-p).angle()
	if (tick+i)%4 == 0:
		s.evade = avoid(s,i)
	if s.evade != 0:
		return s.angle+s.evade
	if s.escape_ticks > 0:
		s.escape_ticks -= 1
		return s.angle
	if event == Event.SHOWER and p.distance_squared_to(event_pos) > 40000:
		return (event_pos-p).angle()
	if i==arena_champion:
		var prey: Vector2 = trails[0].body[0]-p+Vector2.from_angle(trails[0].angle)*92.0
		if prey.length_squared()>4.0:
			return prey.angle()
	if s.role == 0:
		var aim: Vector2 = trails[0].body[0]-p
		if aim.length_squared() < 810000 and aim.length_squared()>36000:
			return (aim+Vector2.from_angle(trails[0].angle)*110).angle()
	var target: int = s.target_id
	if target < 0 or not inventory.used[target] or gems.point[target].distance_squared_to(p)>90000 or (tick+i)%10==0:
		target = gems.nearest(p,255.0 if s.role==1 else 195.0)
	if target != s.target_id:
		s.target_id = target
		s.target_timer = 0
	if target != -1:
		var offset: Vector2 = gems.point[target]-p
		s.target_timer += 1
		if s.target_timer >= 72 or (offset.length() < bot_speed(i)/bot_turn*1.3 and absf(angle_difference(s.angle,offset.angle())) > deg_to_rad(70.0)):
			s.target_id = -1
			s.escape_ticks = 59
			return s.angle
		if offset.dot(Vector2.from_angle(s.angle)) < -0.5*offset.length():
			s.target_id = -1
			return s.angle
		return offset.angle()
	return s.angle + 0.012 * sin(tick * 0.025 + i)

func rebuild_hulls() -> void:
	hulls.clear()
	for i: int in actors:
		if i>0 and eliminated[i]:
			continue
		var s: Trail = trails[i]
		var base: int = i*Trail.CAP
		for j: int in s.count:
			var p: Vector2 = s.body[j]
			var key: int = clampi(int(p.y)>>6,0,63)*64+clampi(int(p.x)>>6,0,63)
			hulls.point[base+j] = p
			hulls.link[base+j] = hulls.first[key]
			hulls.first[key] = base+j

func spark_budget(limit: int) -> void:
	spark_limit = limit
	for i: int in SPARKS:
		if SPARKS-sparks.available<=limit:
			break
		if sparks.used[i]:
			sparks.release(i)

func burst(p: Vector2, n: int, hot: bool = false, gold: bool = false) -> void:
	for j: int in n:
		if SPARKS-sparks.available>=spark_limit:
			return
		var k: int = sparks.acquire()
		if k < 0:
			return
		fire[k] = 2 if gold else int(hot)
		spark_pos[k] = p
		velocity[k] = Vector2.from_angle(j * TAU / n) * rng.randf_range(70, 220)
		ttl[k] = 0.32

func collect(i: int) -> void:
	var s: Trail = trails[i]
	var gem: int = gems.nearest(s.body[0],(49.0 if i==0 and mega_ticks else 36.0)*s.girth)
	if not crystal.take(gem):
		return
	var gain: int = 3 if crystal.kind[gem] else 1
	if i==0 and modules[Module.MAGNET]:
		gain *= 2
	s.grow(gain,i==0)
	if i == 0:
		point_part += gain*bonus.points*drive_mult
		var points := floori(point_part+0.00001)
		point_part -= points
		score += points
		combo = mini(combo+1,10) if combo_time else 1
		combo_time = 90
		charge((3 if crystal.kind[gem] else 2))
		burst(gems.point[gem],9)
		sound_mask |= 1 << Sound.GEM
	else:
		s.target_id = -1

func deflect(s: Trail, wall: bool, other: int = -1) -> void:
	var p: Vector2 = s.body[0]
	var normal: Vector2 = CENTER-p if wall else (p-hulls.point[other] if other>=0 else Vector2.ZERO)
	s.angle = s.angle+PI if normal.is_zero_approx() else normal.angle()
	rebound = 18
	if wall:
		s.body[0] = p.clamp(Vector2(edge,edge),Vector2(WORLD-edge,WORLD-edge))

func contact(index: int, s: Trail) -> int:
	var p := s.body[0]
	var radius: float = s.hit_radius+(28 if index==0 and mega_ticks else 0)
	var n := hulls.query(p,radius+39+(bonus.jaws if index==0 else 0))
	var best := -1
	var closest := 100000.0
	for j: int in n:
		var id := hulls.nearby[j]
		@warning_ignore("integer_division")
		var owner: int = id/Trail.CAP
		if owner==index or deck.kills[owner] or id%Trail.CAP>=trails[owner].count:
			continue
		var distance := hulls.point[id].distance_squared_to(p)
		var total := radius+trails[owner].hit_radius
		if index==0 and bonus.jaws>0 and id%Trail.CAP<4 and s.level>=trails[owner].level+bonus.gap and (hulls.point[id]-p).dot(Vector2.from_angle(s.angle))>0:
			total += bonus.jaws
		if distance<=total*total and distance<closest:
			best = id
			closest = distance
	return best

func predator_mine(s: Trail) -> bool:
	if s.grace>0 or s.level<trails[0].level+2:
		return false
	if mission:
		if mission.phase!=Mission.Phase.FIGHT:
			return false
		var mine := mission.mines.nearest(s.body[0],42+s.hit_radius)
		if mine<0:
			return false
		mission.mines.remove(mine)
		mission.mine_cd[mine] = mission.mine_delay()
		return true
	for j: int in TRAPS.size():
		if tick>=trap_ready[j] and s.body[0].distance_squared_to(TRAPS[j])<4900:
			trap_ready[j] = tick+600
			return true
	return false

func cut_drop(v: Trail, seg: int) -> void:
	for j: int in range(seg,v.count):
		scatter(crystal,v.body[j],21,1,1)
		if v!=trails[0] and (j-seg)%2==0:
			scatter(coins,v.body[j],20,1,1)
	v.mass = maxi(seg,floori(float(v.mass)*seg/v.count))
	v.count = seg
	cut_ticks = 72
	sound_mask |= 1<<Sound.CUT
	var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
	if fx_count < FX_QUEUE_CAP:
		fx_count += 1
	else:
		fx_head = (fx_head + 1) % FX_QUEUE_CAP
	fx_pos[fx_slot] = v.body[0]
	fx_kind[fx_slot] = FloatText.TAIL_CUT

func capture(bot: Trail, index: int = -1) -> void:
	bot.trapped = false
	bot.trap_ratio = 0.0
	var hero := trails[0]
	if bot.level>=hero.level or bot.grace>0 or bot.hit:
		return
	var center := bot.body[0]
	var prev := Vector2.ZERO
	var arc := 0.0
	var max_arc := 0.0
	var radius_sq := 490000 if mission and mission.sector==2 else 422500
	for j: int in hero.count:
		var cur := hero.body[j]-center
		var r2 := cur.length_squared()
		if r2>radius_sq or r2<144:
			arc = 0.0
			prev = Vector2.ZERO
			continue
		if prev!=Vector2.ZERO:
			arc += prev.angle_to(cur)
			max_arc = maxf(max_arc,absf(arc))
		prev = cur
	if max_arc>=0.805*PI:
		bot.trapped = true
		bot.trap_ratio = clampf((max_arc-0.805*PI)/((1.333-0.805)*PI),0.0,1.0)
	if max_arc>=1.333*PI:
		bot.hit = true
		if index<0:
			index = trails.find(bot)
		if index>0:
			kills_by_player[index] = 1
		encircles += 1
		ring_ticks = 84
		if bot.enemy_class==Trail.EnemyClass.SCOUT:
			charge(25)
			drop(bot,1)
			battle_money += 4
		else:
			charge(18)
		drop(bot,1)
		sound_mask |= 1<<Sound.RING
		var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
		if fx_count < FX_QUEUE_CAP:
			fx_count += 1
		else:
			fx_head = (fx_head + 1) % FX_QUEUE_CAP
		fx_pos[fx_slot] = center
		fx_kind[fx_slot] = FloatText.RING
		trigger_drive()
		trigger_hitstop(3,0.16,0.045)

func field_hit(reason: int) -> void:
	var hero := trails[0]
	if hero.hit or hero.grace>0 or mega_ticks:
		return
	if modules[Module.SHIELD]:
		modules[Module.SHIELD] = 0
		hero.grace = 1.1+bonus.guard
		sound_mask |= 1<<Sound.SHIELD
		if bonus.wave:
			deck.wave(self,mission,bonus.wave,true)
	else:
		hero.hit = true
		cause = reason
		if mission:
			mission.mark_hurt(reason)

func collide_obstacle(s: Trail, player: bool) -> void:
	var p := s.body[0]
	var k := nearby_obstacle(p)
	if k<0:
		return
	var radius := obs_rad[k]+s.hit_radius
	var delta := p-obs_pos[k]
	if delta.length_squared()>radius*radius:
		return
	if player and obs_kind[k]==5 and (boosting or mega_ticks or s.level>=4):
		obs_alive[k] = 0
		obs_cd[k] = 1800
		scatter(crystal,obs_pos[k],75,7,1)
		scatter(coins,obs_pos[k],60,2,1)
		burst(obs_pos[k],18,false,true)
		charge(6,true)
		sound_mask |= 1<<Sound.SHATTER
		var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
		if fx_count < FX_QUEUE_CAP:
			fx_count += 1
		else:
			fx_head = (fx_head + 1) % FX_QUEUE_CAP
		fx_pos[fx_slot] = obs_pos[k]
		fx_kind[fx_slot] = FloatText.BARRIER
		trigger_drive()
		trigger_hitstop(2,0.10,0.03)
		return
	var dir := Vector2.from_angle(s.angle)
	var normal := delta.normalized() if delta!=Vector2.ZERO else -dir
	s.body[0] = obs_pos[k]+normal*(radius+1)
	s.path[s.cursor] = s.body[0]
	if not player:
		s.angle = normal.angle()
		s.evade = 0
		s.escape_ticks = 16
		return
	var incidence := dir.dot(normal)
	if obs_kind[k]!=5 and absf(incidence)<0.42 and not mega_ticks and s.grace<=0:
		s.angle = (dir.slide(normal)+normal*0.06).angle()
		rebound = 5
	else:
		if obs_kind[k]!=5:
			field_hit(Cause.OBSTACLE)
		s.angle = dir.bounce(normal).angle() if incidence<0 else normal.angle()
		rebound = 14

func restore_barriers() -> void:
	for k: int in obs_count:
		if obs_alive[k]:
			continue
		obs_cd[k] = maxi(0,obs_cd[k]-1)
		if not obs_cd[k]:
			obs_alive[k] = 1
			for i: int in actors:
				if is_active(i) and trails[i].body[0].distance_squared_to(obs_pos[k])<=19600:
					obs_alive[k] = 0
					break

func lay_mine(s: Trail) -> void:
	s.mine_cd = maxi(0,s.mine_cd-1)
	if s.mine_cd or s.escape_ticks or s.trapped or s.tail_grace>0 or s.body[0].distance_squared_to(trails[0].body[0])>1210000:
		return
	var tip := s.body[s.count-1]
	var pos := tip+(tip-s.body[s.count-2]).normalized()*32
	if enemy_mines.add(pos,Vector2.ZERO,420)>=0:
		s.mine_cd = 210 if titan_mode else 270

func tick_mines() -> void:
	var hero := trails[0]
	var r := hero.hit_radius+26
	for k: int in 12:
		if not enemy_mines.pool.used[k]:
			continue
		var p := enemy_mines.xy[k]
		enemy_mines.left[k] -= 1
		if (mega_ticks or hero.grace<=0) and p.distance_squared_to(hero.body[0])<=r*r:
			enemy_mines.pool.release(k)
			burst(p,12,true)
			if mega_ticks:
				charge(4,true)
				sound_mask |= 1<<Sound.SHATTER
			else:
				field_hit(Cause.MINE)
		elif not enemy_mines.left[k]:
			enemy_mines.pool.release(k)

func resolve() -> void:
	var loss := mission.hurt_cause if mission and mission.hurt and trails[0].hit else Cause.SNAKE
	if not mission and trails[0].hit and (cause==Cause.OBSTACLE or cause==Cause.MINE):
		loss = cause
	kills_by_player.fill(0)
	for k: int in range(1,actors):
		if is_active(k) and not deck.kills[k]:
			capture(trails[k],k)
	for i: int in actors:
		if i>0 and not is_active(i):
			continue
		var s: Trail = trails[i]
		var p: Vector2 = s.body[0]
		var wall: bool = p.x < edge or p.y < edge or p.x > WORLD-edge or p.y > WORLD-edge
		var other: int = contact(i,s)
		@warning_ignore("integer_division")
		var owner: int = other / Trail.CAP if other >= 0 else -1
		if deck.kills[i]:
			s.hit = true
			kills_by_player[i] = 1
		if i>0 and s.hit:
			continue
		if i>0 and predator_mine(s):
			s.hit = true
			if trails[0].body[0].distance_squared_to(p)<=480*480:
				kills_by_player[i] = 1
			continue
		var hero := trails[0]
		var seg := other%Trail.CAP
		# Щитоносец спереди: Мега-Сила или Легендарный Клинок пробивают щит, иначе упругий отскок.
		if i==0 and owner>0 and not wall and seg<4 and trails[owner].enemy_class==Trail.EnemyClass.SHIELDED and not trails[owner].hit:
			var shield_bot := trails[owner]
			if mega_ticks or (bonus.gap==0 and hero.level>=shield_bot.level):
				shield_bot.hit = true
				kills_by_player[owner] = 1
				burst(p,10,true)
				sound_mask |= 1<<Sound.SHATTER
				trigger_hitstop(3,0.14,0.04)
			else:
				deflect(hero,false,other)
				burst(p,10,true)
				sound_mask |= 1<<Sound.SHATTER
				if hero.level<shield_bot.level:
					field_hit(Cause.SNAKE)
			continue
		# Щитоносец таранит игрока: равного или мелкого отбрасывает без урона, крупный бьёт.
		if i>0 and owner==0 and not wall and not mega_ticks and seg<4 and s.enemy_class==Trail.EnemyClass.SHIELDED and s.grace<=0:
			if hero.level>=s.level:
				s.angle = (s.body[0]-hero.body[0]).angle()
				s.escape_ticks = 16
				sound_mask |= 1<<Sound.SHATTER
			else:
				field_hit(Cause.SNAKE)
			continue
		# Бот головой врезался в игрока: мелкий гибнет сам, равный гибнет об хвост или отскакивает,
		# крупный бьёт по прежним правилам.
		if i>0 and owner==0 and not wall and not mega_ticks:
			if s.grace>0:
				collect(i)
				continue
			if s.tail_grace>0 or (s.level>hero.level and (hero.grace>0 or hero.hit)):
				continue
			if s.level<hero.level:
				s.hit = true
				kills_by_player[i] = 1
				continue
			if s.level==hero.level:
				if seg>=2 or bonus.gap==0:
					s.hit = true
					kills_by_player[i] = 1
				else:
					s.angle = (p-hero.body[0]).angle()
					s.escape_ticks = 16
					collect(i)
				continue
			if hero.tail_grace>0:
				continue
			if modules[Module.SHIELD]:
				modules[Module.SHIELD] = 0
				hero.grace = 1.1+bonus.guard
				sound_mask |= 1<<Sound.SHIELD
				if bonus.wave:
					deck.wave(self,mission,bonus.wave,true)
			elif seg<6:
				hero.hit = true
				loss = Cause.SNAKE
			else:
				cut_drop(hero,seg)
				hero.tail_grace = 1.0
				tail_vibe = true
			continue
		if i==0 and owner>0 and trails[owner].hit and not wall:
			continue
		# Игрок головой: поедание в лоб, срез хвоста, равный упругий отскок.
		if i==0 and owner>0 and not wall and not mega_ticks:
			var bot := trails[owner]
			if seg<4 and hero.level>=bot.level+bonus.gap:
				bot.hit = true
				kills_by_player[owner] = 1
				s.grow(roundi((8+bot.level*3)*(1.15 if bonus.jaws>0 else 1.0)),true)
				head_eats += 1
				var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
				if fx_count < FX_QUEUE_CAP:
					fx_count += 1
				else:
					fx_head = (fx_head + 1) % FX_QUEUE_CAP
				fx_pos[fx_slot] = p
				fx_kind[fx_slot] = FloatText.HEAD_EAT
				trigger_hitstop(3,0.14,0.04)
				radio.say(RadioFeed.Cue.EAT)
				collect(i)
				continue
			if seg>=2 and hero.level>bot.level:
				if bot.tail_grace>0:
					continue
				cut_drop(bot,seg)
				tail_cuts += 1
				charge(8)
				impact = true
				trigger_drive()
				trigger_hitstop(3,0.14,0.04)
				if seg<5:
					bot.hit = true
					kills_by_player[owner] = 1
				else:
					bot.tail_grace = 0.7
				continue
			if seg<2 and hero.level==bot.level and bonus.gap!=0:
				deflect(hero,false,other)
				burst(p,10,true)
				sound_mask |= 1<<Sound.SHATTER
				bot.angle = (bot.body[0]-p).angle()
				bot.escape_ticks = 16
				collect(i)
				continue
			if hero.grace>0:
				continue
			if modules[Module.SHIELD]:
				modules[Module.SHIELD] = 0
				hero.grace = 1.1+bonus.guard
				if bonus.wave:
					deck.wave(self,mission,bonus.wave,true)
				deflect(hero,false,other)
				sound_mask |= 1 << Sound.SHIELD
			else:
				hero.hit = true
				loss = Cause.SNAKE
			continue
		elif i == 0 and mega_ticks:
			if wall:
				deflect(s,true)
			if owner>0:
				trails[owner].hit = true
				kills_by_player[owner] = 1
		elif wall or (owner >= 0 and s.grace<=0):
			if i==0 and modules[Module.SHIELD] and s.grace<=0:
				modules[Module.SHIELD] = 0
				s.grace = 1.1+bonus.guard
				if bonus.wave:
					deck.wave(self,mission,bonus.wave,true)
				deflect(s,wall,other)
				sound_mask |= 1 << Sound.SHIELD
			elif i==0 and s.grace>0 and wall:
				deflect(s,true)
			else:
				if i==0 and wall and not s.hit:
					loss = Cause.WALL
				s.hit = true
				if owner==0 and (other>=2 or mega_ticks or hero.level>=s.level+bonus.gap):
					kills_by_player[i] = 1
					if s.level>=6 and other>=2:
						radio.say(RadioFeed.Cue.CUT)
				elif owner==0:
					s.hit = false
		if not s.hit:
			collect(i)
	for i: int in range(1,actors):
		if not is_active(i):
			continue
		var victim: Trail = trails[i]
		if not victim.hit:
			continue
		var bounty: bool = target_bot==i
		var d: Vector2 = (victim.body[0]-cam_center).abs()
		if kills_by_player[i] or (d.x<=cam_half.x+200 and d.y<=cam_half.y+200):
			sound_mask |= 1 << Sound.BOOM
		drop(victim,3 if bounty else 1)
		burst(victim.body[0],22,true)
		if kills_by_player[i]:
			kills += 1
			impact = true
			bounty(12,2)
			trigger_drive()
			if deck.mask&16:
				energy = 1.0
				exhausted = false
		if bounty:
			target_bot = -1
			event = Event.NONE
		if tournament_mode and tournament_phase>=TournamentPhase.ELIMINATION:
			if kills_by_player[i]:
				var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
				if fx_count < FX_QUEUE_CAP:
					fx_count += 1
				else:
					fx_head = (fx_head + 1) % FX_QUEUE_CAP
				fx_pos[fx_slot] = victim.body[0]
				fx_kind[fx_slot] = FloatText.ELIMINATED
			eliminate_bot(i)
		else:
			spawn(i)
		deck.slows[i] = 0
	deck.kills.fill(0)
	if tournament_mode and not trails[0].hit and alive<=1:
		tournament_won = true
		tournament_phase = TournamentPhase.WON
		arena_champion = -1
		sound_mask |= (1<<Sound.FANFARE)|(1<<Sound.WIN)
	elif tournament_mode and tournament_phase==TournamentPhase.ELIMINATION and alive<=3:
		enter_tournament_final()
	if trails[0].hit:
		hurt_vibe = true
		overdrive = 1
		overdrive_ticks = 0
		if mission and mission.stage==3:
			if mission.escort_carrying:
				mission.drop_escort()
			elif eggs>mission.escort_done and not mission.escort_waiting:
				mission.escort(self)
		if not mission:
			goals.update(self)
		else:
			record_best()
		crashes += 1
		scatter(crystal,trails[0].body[0],104,9,0)
		radio.say(RadioFeed.Cue.LOSS)
		combo = 0
		combo_time = 0
		modules.fill(0)
		tip_ticks = 0
		cause = loss
		loss_ticks = 96
		energy = 1.0
		rebound = 0
		if tournament_mode:
			alive = maxi(0,alive-1)
			tournament_won = false
			tournament_phase = TournamentPhase.LOST
			arena_champion = -1
		if mission:
			mission.lives -= 1
			if mission.lives==1:
				radio.say(RadioFeed.Cue.LAST)
			mission.slow = 0
			mission.turbo = 0
			if mission.lives<=0:
				trails[0].mass = maxi(15,Trail.THRESHOLD[maxi(0,trails[0].level-2)])
				mission.phase = Mission.Phase.LOST
				return
		if mission:
			# Include opponents that also respawned on this tick.
			rebuild_hulls()
		spawn(0)
	while crystal.count < base_count:
		crystal.put(random_point())
	if capsules.count<16 and tick%90==0:
		capsules.put(random_point(),rng.randi_range(0,3))
	if coins.count<45 and tick%30==0:
		coins.put(random_point(),1)

func record_best() -> void:
	goals.best = maxi(goals.best,trails[0].level)

func activate() -> bool:
	if not super.activate():
		return false
	sound_mask |= 1 << Sound.OVERDRIVE
	if bonus.mega_wave:
		deck.wave(self,mission,bonus.mega_wave,true)
	return true

func advance_courier() -> void:
	courier_vel = courier_vel.rotated(0.012)
	var next := courier_pos+courier_vel*DT
	var low := Vector2.ONE*(edge+64)
	courier_pos = next.clamp(low,Vector2.ONE*WORLD-low)
	if courier_pos.x!=next.x:
		courier_vel.x *= -1
	if courier_pos.y!=next.y:
		courier_vel.y *= -1
	courier_ticks -= 1
	if courier_ticks%24==0:
		coins.reward(courier_pos,1)
	var radius := 92 if mega_ticks else 46
	var n := hulls.query(courier_pos,radius)
	for j: int in n:
		var id := hulls.nearby[j]
		if id<Trail.CAP and hulls.point[id].distance_squared_to(courier_pos)<=radius*radius:
			courier_ticks = 0
			battle_money += 25
			charge(30)
			scatter(coins,courier_pos,85,10,1)
			burst(courier_pos,24,true,true)
			sound_mask |= 1<<Sound.EGG
			var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
			if fx_count < FX_QUEUE_CAP:
				fx_count += 1
			else:
				fx_head = (fx_head + 1) % FX_QUEUE_CAP
			fx_pos[fx_slot] = courier_pos
			fx_kind[fx_slot] = FloatText.COURIER
			trigger_drive()
			trigger_hitstop(3,0.15,0.04)
			break

func step(course: Vector2, dash: bool, use_mega: bool = false) -> void:
	if tournament_finished():
		return
	hitstop_req = 0
	shake_req = 0.0
	zoom_punch_req = 0.0
	overdrive_ticks = maxi(0,overdrive_ticks-1)
	if not overdrive_ticks:
		overdrive = 1
	glitch_ticks = maxi(0,glitch_ticks-1)
	overload_ticks = maxi(0,overload_ticks-1)
	hurt_vibe = false
	impact = false
	tail_vibe = false
	ring_ticks = maxi(0,ring_ticks-1)
	cut_ticks = maxi(0,cut_ticks-1)
	sound_mask = 0
	if mission and mission.phase>=Mission.Phase.WON:
		return
	tick += 1
	if tournament_mode:
		tournament_update()
	var old_level: int = trails[0].level
	var old_crashes: int = crashes
	radio.update()
	if tick==2700 and (not mission or mission.stage==5):
		start_intrusion(rng.randi()%2==0)
	if not mission or mission.stage==3:
		goals.boundary(self)
	if tournament_mode:
		# RunGoals owns weather contracts only; the tournament ring is its own monotonic wall.
		edge = maxf(EDGE,tournament_ring)
	if not treasure_ticks:
		tip_ticks = maxi(0,tip_ticks-1)
	treasure_ticks = maxi(0,treasure_ticks-1)
	loss_ticks = maxi(0,loss_ticks-1)
	combo_time = maxi(0,combo_time-1)
	cache_ticks = maxi(0,cache_ticks-1)
	for k: int in SPARKS:
		if sparks.used[k]:
			ttl[k] -= DT
			if ttl[k] <= 0.0:
				sparks.release(k)
			else:
				spark_pos[k] += velocity[k] * DT
	if mission and mission.phase==Mission.Phase.BURST:
		mission.finale(self)
		return
	events(mission==null)
	if mission:
		mission.terrain(self)
	restore_barriers()
	var hero: Trail = trails[0]
	pickup_special(hero.body[0])
	if use_mega:
		activate()
	if energy >= 0.35:
		exhausted = false
	var plasma: bool = modules[Module.PLASMA]>0
	if overload_ticks and overload_ticks%18==0:
		crystal.reward(hero.body[0]+Vector2.from_angle(hero.angle)*180,1)
	if overdrive>=4 and tick%4==0:
		burst(hero.body[1],2,true,true)
	var free: bool = overload_ticks>0 or (mission!=null and mission.steering<1) or plasma or event == Event.FEVER or (mission!=null and mission.turbo>0)
	if dash and not boosting and (not exhausted or free):
		sound_mask |= 1 << Sound.DASH
	boosting = (dash or (mission!=null and mission.turbo>0)) and (not exhausted or free)
	energy = clampf(energy + (-0.62 if boosting and not free else 0.27) * DT, 0, 1)
	if energy == 0.0:
		exhausted = true
	if hero.level>=6 and tick%3==0:
		burst(hero.body[3],2,true,true)
	if plasma or mega_ticks:
		burst(hero.body[2],2,true)
	for i: int in actors:
		if i>0 and not is_active(i):
			continue
		var s: Trail = trails[i]
		var desired: float = course.angle() if i == 0 else steer_bot(s, i)
		var turn: float = (10.23 if modules[Module.VORTEX] else 6.6) if i==0 else bot_turn
		if i==0:
			turn *= bonus.turn*(mission.steering if mission else 1.0)
		elif s.trapped:
			turn *= 1.8
		elif s.tail_grace>0:
			desired = (s.body[0]-hero.body[0]).angle()
			turn *= 2
		if i == 0 and rebound > 0:
			desired = s.angle
			rebound -= 1
		var heading: float = rotate_toward(s.angle,desired,DT*turn)
		var speed: float = (515.0*bonus.dash if boosting else 236.0)*(1.2 if plasma else 1.0) if i==0 else bot_speed(i)
		if i>0:
			if s.trapped or s.burn:
				speed *= (0.38 if s.enemy_class==Trail.EnemyClass.SCOUT else 0.45) if s.trapped else 0.5
			if not s.trapped and hunter_dash(i):
				speed *= 1.32
			if deck.slows[i]:
				speed *= 0.55
				deck.slows[i] -= 1
			if bonus.cold<1:
				var delta := s.body[0]-hero.body[0]
				if delta.length_squared()<48400 and delta.dot(Vector2.from_angle(hero.angle))>0.6*delta.length():
					speed *= bonus.cold
		if i==0 and overdrive>=4:
			speed *= 1.1
		if mission and i==0:
			speed *= mission.speed
		s.advance(heading,speed*DT)
		s.tail_grace = maxf(0,s.tail_grace-DT)
		s.grace = maxf(0,s.grace-DT)
		collide_obstacle(s,i==0)
	tick_mines()
	for i: int in range(1,actors):
		if is_active(i) and trails[i].enemy_class==Trail.EnemyClass.MINER:
			lay_mine(trails[i])
	rebuild_hulls()
	if courier_ticks and glitch_ticks!=42:
		advance_courier()
	deck.update(self,mission,boosting)
	if mission:
		mission.update(self,true)
		if mission.phase>=Mission.Phase.BURST:
			return
	resolve()
	# Settle damage before accepting a delivery on the same tick.
	if mission and mission.stage==3 and mission.phase==Mission.Phase.GATHER and crashes==old_crashes:
		mission.escort(self)
	if mission and mission.phase==Mission.Phase.GATHER and mission.stage>=4:
		mission.prepare_wave(self)
		if mission.portal_energy>=mission.required and trails[0].level>=mission.goal_level:
			mission.hurt = false
			mission.begin_siren(self)
	if trails[0].level>old_level:
		sound_mask |= 1 << Sound.LEVEL_UP
		var fx_slot: int = (fx_head + fx_count) % FX_QUEUE_CAP
		if fx_count < FX_QUEUE_CAP:
			fx_count += 1
		else:
			fx_head = (fx_head + 1) % FX_QUEUE_CAP
		fx_pos[fx_slot] = trails[0].body[0]
		fx_kind[fx_slot] = FloatText.LEVEL_UP
		burst(trails[0].body[0],12,true,true)
		radio.say(RadioFeed.Cue.GROW if trails[0].level%2==0 else RadioFeed.Cue.HUNT)
	record_best()
	if not mission and old_crashes==crashes:
		goals.update(self)
	if tick%30==0:
		rank_top()
		if modules[Module.VORTEX]:
			richest()
	for i: int in 4:
		modules[i] = maxi(0,modules[i]-1)
	if mega_ticks>0:
		mega_ticks -= 1
		if mega_ticks==0:
			mega_cooldown = 240
	elif mega_cooldown>0:
		mega_cooldown -= 1
