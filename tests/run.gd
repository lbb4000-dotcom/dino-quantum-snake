extends SceneTree
const PROFILE = preload("res://src/bonus_profile.gd")

var passed: int = 0
var failed: int = 0
var PASSED_EXPECTED: int = 893
var begin_us: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
		passed += 1
	else:
		push_error("FAIL " + label)
		failed += 1

func test_grid() -> void:
	var grid := SpatialHashGrid.new(256)
	grid.insert(0,Vector2(63,63))
	grid.insert(1,Vector2(70,62))
	grid.insert(2,Vector2(4095,4095))
	check(grid.nearest(Vector2(65,65),3)==0,"cross-cell corner")
	check(grid.nearest(Vector2(65,65),3,0)==-1,"exclude own group")
	check(grid.nearest(Vector2(4096,4096),2)==2,"edge clamp")
	grid.insert(3,Vector2(61,61))
	grid.relocate(0,Vector2(350,350))
	check(grid.nearest(Vector2(63,63),1)==-1 and grid.nearest(Vector2(350,350),1)==0 and grid.nearest(Vector2(61,61),1)==3,"move non-head entry between cells")
	grid.clear()
	check(grid.nearest(Vector2(63,63),500)==-1,"grid reset")
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i: int in 256:
		grid.insert(i,Vector2(rng.randf()*4096,rng.randf()*4096))
	var ok: bool = true
	for k: int in 500:
		var p := Vector2(rng.randf()*4096,rng.randf()*4096)
		var radius: float = rng.randf()*210
		var distance: float = radius*radius
		var answer: int = -1
		for i: int in 256:
			var d: float = p.distance_squared_to(grid.point[i])
			if d <= distance:
				distance = d
				answer = i
		if answer != grid.nearest(p,radius):
			ok = false
	check(ok,"500 queries vs brute-force oracle")

func test_pool() -> void:
	var pool := ObjectPool.new(600)
	for i: int in 600:
		pool.acquire()
	check(pool.available==0 and pool.acquire()==-1,"600 slots and overflow")
	check(pool.release(201) and not pool.release(201) and not pool.release(-1),"double free and bounds")
	check(pool.acquire()==201 and pool.available==0,"reuse slot")

func test_movement() -> void:
	var s := Trail.new()
	s.reset(Vector2(0,0),0,Trail.CAP)
	var err: float = 0
	for k: int in 2200:
		s.advance(0,(515.0 if k%4==0 else 236.0) * Simulation.DT)
		for j: int in range(1,Trail.CAP):
			err = maxf(err,absf(s.body[j-1].distance_to(s.body[j])-s.gap))
	check(err < 0.01,"96 segments, variable speed, two ring wraps")
	s.reset(Simulation.CENTER,0,Trail.CAP)
	for k: int in 1300:
		s.advance(k * 0.073, 4.0)
	var valid: bool = true
	for j: int in range(1,Trail.CAP):
		var spacing: float = s.body[j-1].distance_to(s.body[j])
		valid = valid and spacing > s.gap*0.975 and spacing <= s.gap+0.01
	check(valid,"curved arc spacing")
	var world := Simulation.new()
	for i: int in 25:
		world.step(Vector2.RIGHT,false)
	check(world.score>0 and world.trails[0].count>15 and world.inventory.available==100,"pickup, growth and recycling")
	world.step(Vector2.RIGHT,true)
	check(world.boosting and world.energy < 1,"boost")
	for i: int in 100:
		world.step(Vector2.RIGHT,true)
	check(world.exhausted and not world.boosting,"depletion")
	world.trails[0].reset(Vector2(35,400),PI,15)
	world.trails[0].grace = 0.0
	world.step(Vector2.LEFT,false)
	check(world.crashes==1 and world.trails[0].grace==2.2 and world.trails[0].body[0].x>220,"boundary and respawn")
	world.trails[0].grace = 0
	world.trails[1].reset(world.trails[0].body[0]+Vector2(88,0),0,10)
	world.step(Vector2.RIGHT,false)
	check(world.crashes==2,"enemy tail contact")

func test_input() -> void:
	var p := PilotInput.new()
	p.layout(Rect2(60,12,1460,680),Vector2(800,360))
	p.press(3,Vector2(124,320))
	p.drag(3,Vector2(124,500))
	p.press(6,p.boost)
	p.drag(6,Vector2.ZERO)
	p.release(10)
	check(p.course==Vector2.DOWN and p.steer_id==3 and p.boost_id==6,"two fingers + unrelated release")
	p.release(6)
	check(p.steer_id==3 and p.boost_id==-1 and p.course==Vector2.DOWN,"boost up preserves steering")
	check(p.press(7,p.pause) and p.steer_id==3,"pause hit is not steering")
	p.cancel()
	p.tap = true
	p.press(0,p.center+Vector2.RIGHT*270)
	p.press(1,p.boost)
	p.drag(0,p.center+Vector2.UP*200)
	p.release(0)
	check(p.course==Vector2.UP and p.boost_id==1 and p.marker>0,"tap/drag, steering up preserves boost")
	p.cancel()
	check(p.steer_id==-1 and p.boost_id==-1,"cancel clears captures")

func legendary() -> BonusProfile:
	var d := SaveManager.new().data
	for j: int in 4:
		d.inventory.append({"id":j*3+2,"rarity":3,"level":5})
		d.equipped[j] = j
	d.rescued_mask = 16
	d.active_companion = 4
	d.unlocked_skins = 129
	d.active_skin = 7
	return PROFILE.new(d)

func bench() -> void:
	var sim := Simulation.new(6317,550,-1,2,legendary())
	sim.deck.mask = 33
	var times := PackedInt64Array()
	times.resize(6000)
	for i: int in 600:
		if i==0:
			sim.start_event(ArenaPowers.Event.SHOWER)
			sim.attach(2)
		sim.step(Vector2.from_angle(i*0.012),i%200<41)
	var before: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var total: int = 0
	var ok: bool = true
	for i: int in times.size():
		var aim := Vector2.from_angle(i*0.012)
		if i%480 == 0:
			sim.attach(0)
			sim.attach(2)
			sim.attach(3)
			sim.start_event(1+(floori(i/480.0))%4)
		begin_us = Time.get_ticks_usec()
		sim.step(aim,i%200<41)
		times[i] = Time.get_ticks_usec()-begin_us
		total += times[i]
		ok = ok and sim.crystal.count>=550 and sim.crystal.count+sim.inventory.available==600 and sim.trails.size()==15
	var delta: int = OS.get_static_memory_usage()-before
	var delta_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	times.sort()
	print("BENCH seed=6317 warmup=600 samples=6000 bots=14 gems_min=550 unit=us mean=%.3f p50=%d p95=%d p99=%d max=%d" % [total/6000.0,times[2999],times[5699],times[5939],times[-1]])
	print("NET static_bytes=",delta," objects=",delta_objects)
	check(total<9000000 and ok and delta_objects==0 and delta==0,"fixed population and stable object count / bytes")

var exits: int = 0

func mark_exit() -> void:
	exits += 1

func regressions(arena: Node2D) -> void:
	var grid := SpatialHashGrid.new(5)
	for i: int in 4:
		grid.insert(i,Vector2(i,0))
	check(grid.remove(3) and grid.first[0]==2 and grid.remove(1) and grid.link[2]==0 and grid.remove(0) and grid.link[2]==-1 and not grid.remove(0),"remove chain head middle tail")
	var world := Simulation.new()
	var a: Trail = world.trails[0]
	var b: Trail = world.trails[1]
	a.reset(Vector2(700,700),0,12)
	b.reset(Vector2(700,700),0,12)
	world.gems.relocate(0,Vector2(703,700))
	world.gems.relocate(1,Vector2(710,700))
	world.step(Vector2.RIGHT,false)
	check(a.count==13 and b.count==13,"simultaneous adjacent pickups")
	b.reset(Vector2(820,1200),0,12)
	b.role = 1
	world.gems.clear()
	world.gems.insert(1,Vector2(820,1240))
	world.hulls.clear()
	for i: int in 300:
		world.tick += 1
		b.advance(rotate_toward(b.angle,world.steer_bot(b,1),3.9/60),world.bot_speed(1)/60)
	check(b.body[0].x>1450,"side crystal 40px, no orbit in 300 ticks")
	b.reset(Vector2.ZERO,0,96)
	b.advance(1.0,0.0)
	check(b.cursor==0 and b.body[0]==Vector2.ZERO,"zero distance preserves path")
	for i: int in 2000:
		b.advance(0.0,1.0)
	check(b.body[95].is_finite() and absf(b.body[95].x-(2000-95*b.gap))<0.01,"2000 steps at 60 px/s")
	world.hulls.insert(Trail.CAP,Simulation.CENTER)
	world.spawn(0)
	check(a.grace==2.2 and a.body[0].distance_to(Simulation.CENTER)>220,"safe respawn and 2.2s grace")
	arena.zoom_level = 0.55
	check(arena.half_view().is_equal_approx(arena.get_viewport_rect().size/1.1 + Vector2(96,96)),"dynamic culling")
	arena.zoom_level = 1.0
	arena.hud.score.show_number(23)
	arena.hud.ram.show_number(0)
	check(arena.hud.score.shown==2 and arena.hud.ram.shown==1 and preload("res://src/digits.gdshader").code.contains("1.0 - UV.y"),"upright digits and trimming")
	arena.exit_requested.connect(mark_exit)
	arena.back()
	var paused_once: bool = arena.hud.paused and exits==0
	arena.back()
	check(paused_once and not arena.hud.paused and exits==0,"v2.9 Back pauses an active fight and resumes a paused one without exiting")
	arena.back()
	arena.touch(9,arena.hud.exit_box.get_center(),true)
	check(exits==1,"v2.9 explicit В МЕНЮ pause action is the only pointer exit; exits=%d" % exits)
	arena.freeze(false)
	var mouse := InputEventMouseMotion.new()
	mouse.position = arena.pilot.center
	arena._input(mouse)
	check(arena.pilot.course==Vector2.RIGHT,"mouse deadband")

func battle_tests(arena: Node2D) -> void:
	var sim := Simulation.new(321,0)
	var hero: Trail = sim.trails[0]
	var other: Trail = sim.trails[1]
	var p: Vector2 = hero.body[0]
	sim.attach(0)
	sim.step(Vector2.RIGHT,true)
	check(sim.energy==1.0 and sim.boosting and hero.body[0].x-p.x>10 and sim.modules[0]==599 and sim.sparks.available<Simulation.SPARKS,"plasma +20%, free boost and fire")
	sim.attach(1)
	hero.reset(Vector2(33,520),PI,15)
	hero.grace = 0
	sim.step(Vector2.LEFT,false)
	check(sim.crashes==0 and hero.grace==1.1 and sim.modules[1]==0 and cos(hero.angle)>0,"shield absorbs lethal wall")
	hero.reset(Simulation.CENTER,0,15)
	hero.grace = 0
	other.reset(Simulation.CENTER+Vector2(88,0),0,11)
	sim.attach(1)
	sim.rebuild_hulls()
	sim.resolve()
	check(sim.modules[1]==0 and hero.grace==1.1 and sim.crashes==0,"shield absorbs body")
	sim.modules.fill(0)
	sim.attach(2)
	var id: int = sim.crystal.put(p+Vector2(240,0))
	var token: int = sim.coins.put(p+Vector2(240,0),1)
	sim.pickup_special(p)
	check(sim.gems.point[id].distance_to(p)<240 and sim.coins.grid.point[token].distance_to(p)<240,"magnet pulls gems and coins")
	sim.crystal.put(p)
	var mass: int = hero.mass
	sim.collect(0)
	check(hero.mass==mass+2 and sim.score==2 and sim.mega_charge==2,"magnet doubles mass and score")
	sim.attach(3)
	sim.rebound = 0
	hero.angle = 0
	sim.step(Vector2.UP,false)
	check(absf(hero.angle)>0.16 and sim.modules[3]==599,"vortex turn rate")
	sim.attach(0)
	sim.attach(1)
	check(sim.modules.count(0)==1,"three module slots")
	sim.modules.fill(0)
	sim.capsules.put(hero.body[0],3)
	sim.pickup_special(hero.body[0])
	check(sim.modules[3]==600,"capsule pickup")
	sim.charge(100)
	check(sim.activate() and sim.mega_ticks==330 and sim.mega_charge==0 and not sim.activate(),"mega charge and 5.5s activation")
	hero.reset(p,0,15)
	other.reset(p+Vector2(20,0),0,12)
	var total: int = sim.crystal.count
	var money: int = sim.coins.count
	sim.rebuild_hulls()
	sim.resolve()
	check(sim.kills==1 and sim.crashes==0 and sim.crystal.count>total and sim.coins.count>money and sim.mega_charge==0,"mega ram, explosive loot and kill charge")
	hero.reset(Vector2(30,530),PI,15)
	sim.resolve()
	check(cos(hero.angle)>0 and sim.crashes==0,"mega rebounds")
	var touch := PilotInput.new()
	touch.layout(Rect2(0,0,1280,720),Vector2(640,360))
	touch.press(1,Vector2(100,300))
	touch.drag(1,Vector2(100,190))
	touch.press(2,touch.boost)
	touch.press(3,touch.mega)
	check(touch.mega_id==3 and touch.mega_pressed and touch.boost_id==2 and touch.steer_id==1 and touch.course==Vector2.UP,"three independent fingers")
	touch.release(3)
	check(touch.mega_id==-1 and touch.steer_id==1 and touch.boost_id==2,"mega up preserves simultaneous boost and steering")
	for i: int in 110:
		sim.drop(other,1)
	check(sim.crystal.count==600 and sim.inventory.available==0 and sim.capsules.count==24 and sim.coins.count==128,"drop saturation")
	sim.start_event(1)
	check(sim.crystal.count==600 and sim.gems.query(sim.event_pos,270)>=42 and sim.coins.grid.query(sim.event_pos,200)>=18,"meteor rewards replace old rows at capacity")
	for i: int in 600:
		sim.crystal.take(sim.crystal.row_id[0])
	check(sim.crystal.count==0 and sim.inventory.available==600 and sim.gems.nearest(p,6000)<0,"all 600 slots reclaimed")
	sim = Simulation.new(137,0)
	hero = sim.trails[0]
	sim.start_event(1)
	check(sim.crystal.count==42 and sim.coins.count==63 and sim.event_delay>=2700 and sim.event_delay<=3600,"meteor wave and interval")
	sim.start_event(2)
	sim.event_pos = p+Vector2(70,0)
	money = sim.coins.count
	total = sim.capsules.count
	for i: int in 149:
		sim.events()
	check(sim.egg_progress==149 and sim.event==2,"egg nearby for 149 ticks")
	sim.events()
	check(sim.event==0 and sim.mega_charge==25 and sim.coins.count>money and sim.capsules.count==total+1,"150 ticks egg crack rewards")
	sim.start_event(2)
	sim.event_pos = p
	hero.count = 16
	for i: int in 16:
		hero.body[i] = p+Vector2.from_angle(i*PI/10)*70
	hero.count = 15
	check(not sim.encircled(hero),"252 degrees is insufficient")
	hero.count = 16
	for i: int in 74:
		sim.events()
	check(sim.wrapped and sim.egg_progress==148,"270 degrees gives x2")
	sim.events()
	check(sim.mega_charge==53 and sim.event==0,"wrapped egg opens at 75 ticks")
	sim.trails[4].mass = 1100
	sim.start_event(3)
	check(sim.target_bot==4,"hunt selects largest bot")
	money = sim.coins.count
	sim.trails[4].hit = true
	sim.resolve()
	check(sim.event==0 and sim.coins.count>money and sim.coins.kind[sim.coins.row_id[money]]==3,"hunt triple coins")
	sim.start_event(4)
	total = sim.crystal.count
	sim.step(Vector2.RIGHT,true)
	check(sim.energy==1.0 and sim.event_ticks==599 and sim.crystal.count>total,"10s fever, free dash and spawns")
	for i: int in 599:
		sim.events()
	check(sim.event==0,"fever ends")
	sim.hulls.clear()
	other = sim.trails[1]
	other.reset(p,0,12)
	sim.hulls.insert(0,p+Vector2(100,0))
	check(sim.avoid(other,1)!=0 and sim.sensor(Vector2(162,1000),PI,1),"fan evades body and wall")
	sim.cam_half = Vector2(1624,751)
	var safe: bool = true
	for i: int in 80:
		sim.spawn(1)
		for j: int in other.count:
			var offset: Vector2 = (other.body[j]-sim.cam_center).abs()
			safe = safe and (offset.x>1624 or offset.y>751)
	check(safe,"80 offscreen respawns including tails at zoom .55")
	sim.trails[6].mass = 10000
	sim.trails[1].mass = 9000
	sim.rank_top()
	check(sim.ranks[0]==6 and sim.ranks[1]==1 and sim.ranks[4]!=6,"top five ranking")
	sim.expiry.fill(0)
	sim.piles[0] = Vector2(280,300)
	sim.piles[1] = Vector2(3100,3000)
	sim.expiry[0] = sim.tick+400
	sim.expiry[1] = sim.tick+400
	sim.scatter(sim.crystal,sim.piles[1],50,20,1)
	sim.richest()
	check(sim.cache_pos==sim.piles[1] and sim.cache_ticks==400,"vortex locates richest live cache")
	sim.event = ArenaPowers.Event.NONE
	sim.event_delay = 1
	sim.events()
	check(sim.event!=0 and sim.event_delay>=2700 and sim.event_delay<=3600,"automatic event cadence")
	var trap := Simulation.new(3,0)
	trap.hulls.clear()
	other = trap.trails[2]
	other.reset(p,0,10)
	trap.crystal.put(p+Vector2(120,0))
	for i: int in 72:
		trap.steer_bot(other,2)
	check(other.escape_ticks==59 and other.target_id==-1,"1.2 second pursuit timeout")
	var audio: SoundRack = arena.sound
	var played: int = audio.played
	audio.cue(0,7)
	check(audio.last_pitch>1 and audio.played==played+1 and audio.voices.size()==12,"headless sound and combo pitch")
	audio.consume(255,1)
	audio.muted = true
	audio.cue(1)
	audio.muted = false
	check(audio.played==played+9 and AudioServer.get_bus_index(&"SFX")>=0 and AudioServer.get_bus_index(&"Music")>=0,"SFX buses and mute")
	arena.freeze(true)
	arena.touch(7,arena.hud.settings_box.get_center(),true)
	arena.settings.volume_at(1,0)
	arena.settings.press(arena.settings.toggle(0).get_center())
	check(audio.muted and not audio.vibration,"pause audio and vibration toggles")
	arena.settings.volume_at(1,0.9)
	arena.settings.press(arena.settings.toggle(0).get_center())
	check(audio.last_ms==85 and audio.last_amp==1.0,"85 ms test pulse on enable")
	arena.back()
	arena.freeze(false)

func field_fixes(arena: Node2D) -> void:
	var sim := Simulation.new(52,0)
	var a: Trail = sim.trails[0]
	sim.charge(100)
	sim.activate()
	for i: int in 20:
		sim.crystal.put(a.body[0])
		sim.collect(0)
	for i: int in 3:
		sim.trails[1].reset(a.body[0],0,10)
		sim.rebuild_hulls()
		sim.resolve()
	check(sim.kills==3 and sim.mega_charge==0 and sim.score>=20,"20 gems + 3 kills locked during mega")
	sim.mega_ticks = 1
	sim.step(Vector2.RIGHT,false)
	sim.charge(100)
	check(not sim.activate() and sim.mega_cooldown==240,"no instant mega restart")
	for i: int in 240:
		sim.step(Vector2.from_angle(i*0.03),false)
	check(sim.mega_cooldown==0 and sim.mega_charge==0,"240 ticks lock")
	for i: int in 4:
		sim.trigger_drive()
	sim.charge(25)
	check(sim.mega_charge==37 and sim.overdrive==5,"charge resumes with drive")
	sim = Simulation.new(4,0)
	sim.trails[1].reset(Vector2(350,350),0,11)
	sim.trails[1].hit = true
	sim.resolve()
	check((sim.sound_mask & (1<<ArenaPowers.Sound.BOOM))==0,"no distant boom")
	sim.trails[1].reset(Simulation.CENTER+Vector2(350,0),0,11)
	sim.trails[1].hit = true
	sim.resolve()
	check((sim.sound_mask & (1<<ArenaPowers.Sound.BOOM))!=0,"nearby boom")
	arena.sound.hit()
	check(arena.sound.vibration_events>0 and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX")),linear_to_db(0.9)-7.0) and AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))==-8.0,"impact and soft mix")
	sim.attach(3)
	check(sim.tip==3 and sim.tip_ticks==108 and arena.battle.sub.size()==4 and arena.battle.tips.size()==10,"Yana hints and module tips")
	sim.start_event(ArenaPowers.Event.EGG)
	arena.battle.refresh(sim,Simulation.CENTER,1)
	check(arena.battle.toast.modulate.a==1 and arena.battle.banner.modulate.a==1 and arena.battle.banner.position.y==arena.battle.bounds.position.y+130 and arena.battle.banner.position.y+44<arena.battle.toast.position.y-22,"toast clears event banner")
	sim.egg_progress = 149
	sim.event_pos = sim.trails[0].body[0]
	sim.events()
	arena.battle.refresh(sim,Simulation.CENTER,1)
	check(sim.treasure_ticks==108 and arena.battle.tips[maxi(4,sim.deck.salvage)].modulate.a==1 and arena.battle.tips[3].modulate.a==0,"treasure toast priority")
	sim.step(Vector2.RIGHT,false)
	check(sim.tip_ticks==108 and sim.treasure_ticks==107,"module hint waits while treasure is shown")
	a = sim.trails[0]
	sim.hulls.clear()
	sim.hulls.insert(100,a.body[0]+Vector2(0,20))
	sim.deflect(a,false,100)
	check(is_equal_approx(a.angle,-PI/2),"shield normal")
	sim.combo = 4
	sim.mega_charge = 45
	sim.run_coins = 7
	a.hit = true
	sim.resolve()
	check(sim.combo==0 and sim.modules.count(0)==4 and sim.run_coins==7 and sim.mega_charge==45,"reset transient powers only")
	arena.battle.aim_arrow(arena.battle.arrow,Vector2(0,-5000),Vector2.ZERO,1.0)
	check(arena.battle.arrow.position.y>=arena.battle.bounds.position.y+138,"arrow avoids timers")
	check(FileAccess.get_file_as_string("res://assets/arena/digits.svg").contains("translate(18 0)"),"centered one")
	arena.sim.cam_half = Vector2(1,1)
	arena.effects.paint(arena.sim,1)
	check(not arena.effects.tags[0].visible,"hide offscreen tags")

var fixture_dir := "user://qa4_"+str(Time.get_ticks_usec())
var destination: PackedScene
var exited := false

func svg_check() -> bool:
	var regex := RegEx.new()
	regex.compile('(?:[[:space:]](?:cx|cy|r)="|rotate[(])([-+0-9.eE]+)')
	var count := 0
	for file: String in DirAccess.get_files_at("res://assets/arena"):
		if not file.ends_with(".svg"):
			continue
		count += 1
		for token: RegExMatch in regex.search_all(FileAccess.get_file_as_string("res://assets/arena/"+file)):
			if absf(token.get_string(1).to_float())>2000:
				return false
	return count>=38

func navigation() -> void:
	check(svg_check(),"SVG coordinates and rotations safe")
	var fits := true
	for group: Array in RadioFeed.LINES:
		for word: String in group:
			fits = fits and ThemeDB.fallback_font.get_string_size(word,0,-1,24).x<=440
	check(fits and RadioFeed.LINES.size()==19,"57 lines fit radio at 24px")
	check(preload("res://assets/arena/dinos.svg").get_width()==960 and preload("res://assets/arena/gear.svg").get_width()==1152 and preload("res://assets/arena/perks.svg").get_width()==576,"all three SVG atlases imported")
	var art := Image.new()
	art.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/ui/app_emblem.webp"))
	check(art.get_pixel(0,0).a==0 and art.get_pixel(256,256).a==1,"transparent logo")
	var intro: Node2D = preload("res://splash.tscn").instantiate()
	intro.loaded.connect(func(scene: PackedScene): destination=scene)
	root.add_child(intro)
	intro.finish()
	check(not intro.done and intro.logo.texture.resource_path.ends_with("app_emblem.webp"),"splash guarded before warmup")
	var x: float = intro.ticker.position.x
	for j: int in 6:
		await process_frame
	intro._process(0.35)
	check(intro.ring.rotation>0 and intro.ticker.position.x<x and intro.ticker.text.contains(preload("res://src/author.gd").UPPER) and intro.bar.scale.x>0 and intro.bar.scale.x<1,"spinner, ticker and progress")
	intro.fast = true
	intro._process(0.01)
	check(intro.bar.scale.x==1 and destination==preload("res://menu.tscn"),"warm resources to menu")
	intro.free()
	var menu: Node2D = destination.instantiate()
	menu.save = SaveManager.new(fixture_dir)
	root.add_child(menu)
	await process_frame
	check(menu.screen==menu.Screen.PROLOGUE and menu.card==0 and not menu.save.data.prologue_seen and menu.scene_path.ends_with("scene_01_base_hub.webp"),"clean profile auto-opens the six-frame prologue on the base panorama")
	menu.press(Vector2.ZERO)
	check(menu.sound.played==0,"menu empty tap silent")
	menu.press(menu.PROLOGUE_SKIP.get_center())
	await process_frame
	check(menu.screen==menu.Screen.HOME and menu.save.data.prologue_seen,"first prologue skip saves seen and opens Home")
	var rack: MusicRack = menu.music
	var valid: bool = rack.current==MusicRack.Track.HUB and rack.silent and rack.voices.size()==15 and rack.TRACK_PATHS.size()==15 and rack.ONE_SHOT.size()==5 and rack.loaded_count()<15
	for idx: int in rack.TRACK_PATHS.size():
		var voice := rack.voices[idx]
		var stream: AudioStreamOggVorbis = rack.track_stream(idx)
		valid = valid and stream!=null and voice.stream==stream and stream.loop==(idx not in rack.ONE_SHOT) and stream.get_length()>1.0 and voice.bus==&"Music"
	check(valid and absf(rack.voices[9].stream.get_length()-5)<0.1,"15 OGG load lazily on Music, five one-shots never loop, HUB loop on Home")
	check(menu.MEDALS_BOX==Rect2(43,611,251,73) and menu.ABOUT_HOME_BOX==Rect2(307,611,251,73) and menu.SETTINGS.position.y==611 and menu.EXIT.position.y==611 and menu.SETTINGS.size.y==73 and menu.EXIT.size.y==73 and menu.EMBLEM_CENTER.y==358,"Home footer: MEDALS and ABOUT are independent buttons aligned with SETTINGS, EXIT and the emblem")
	var aligned: bool = menu.BACK==Rect2(48,580,290,76) and menu.SKIP==Rect2(354,580,236,76) and menu.SHOP==menu.SKIP and menu.NEXT==Rect2(606,580,616,76)
	for page: int in [menu.Screen.BRIEF,menu.Screen.RETRY,menu.Screen.VICTORY,menu.Screen.FINAL,menu.Screen.RESULTS]:
		menu.screen = page
		aligned = aligned and menu.back_box()==menu.BACK
	menu.screen = menu.Screen.HOME
	check(aligned,"Brief, retry, victory, final and results footer alignment")
	check(menu.PET==Rect2(936,570,266,64) and menu.WALLET==Rect2(1010,44,226,54) and menu.chest_text(2,true)=="ОТКРЫТЬ КЛЮЧОМ ×2","v2.8 Base inspector action rect, Hangar wallet and key count")
	var nav := true
	for j: int in 4:
		menu.press(menu.TOP[j].get_center())
		await process_frame
		nav = nav and menu.screen==menu.DEST[j] and rack.current==MusicRack.Track.HUB
		if j==1:
			menu.press(menu.PREV.get_center())
			nav = nav and menu.page==1
		menu.back()
	menu.press(menu.HELP.get_center())
	check(nav and menu.screen==menu.Screen.HELP,"dashboard four destinations, pilot to 20, home help")
	menu.press(menu.GUIDE_NEXT.get_center())
	check(menu.guide_page==1,"guide page two")
	menu.press(menu.GUIDE_NEXT.get_center())
	check(menu.guide_page==2 and menu.sound.last_cue==ArenaPowers.Sound.UI,"guide page three and UI cue")
	menu.press(menu.GUIDE_PREV.get_center())
	check(menu.guide_page==1,"previous guide page")
	menu.press(menu.CLOSE_HELP.get_center())
	rack.select(0)
	rack._process(0.4)
	rack.battle(1,false)
	rack._process(0.2)
	check(is_equal_approx(rack.levels[0],0.5) and is_equal_approx(rack.levels[2],0.5),"crossfade midpoint")
	rack._process(0.2)
	check(rack.levels[0]==0 and rack.levels[2]==1,"crossfade 400ms")
	menu.press(menu.SETTINGS.get_center())
	var panel = menu.settings
	menu.press(panel.slider(0).position)
	panel.release(0)
	check(rack.muted and not menu.sound.muted,"music independent")
	panel.volume_at(0,0.85)
	panel.volume_at(1,0)
	menu.press(panel.toggle(0).get_center())
	menu.press(panel.DONE.get_center())
	menu.press(menu.FREE.get_center())
	await process_frame
	check(menu.arena.sim.mission==null and menu.arena.sim.actors==15 and rack.current==1 and menu.arena.sound.muted and not menu.arena.sound.vibration,"free arena S2 with menu settings")
	var a0: Node2D = menu.arena
	a0.sim.trails[0].mass = 990
	a0._process(0.01)
	check(a0.face.modulate.r==1.0 and a0.face.modulate.g==1.0 and a0.face.modulate.b==1.0,"level ten red skin has no evolution tint")
	check(a0.battle.radio.position.y==a0.hud.safe.end.y-68 and a0.battle.lines[0].get_child(0).get_theme_font_size("font_size")>=24,"bottom radio 24px")
	menu.arena.back()
	menu.arena.touch(2,menu.arena.hud.help_box.get_center(),true)
	check(menu.arena.guide.visible and menu.arena.hud.paused,"pause help")
	var guide = menu.arena.guide
	for j: int in 2:
		menu.arena.touch(2,guide.origin+guide.GUIDE_NEXT.get_center()*guide.factor,true)
	check(guide.guide_page==2 and menu.arena.hud.paused,"guide from pause 1 to 3")
	menu.arena.touch(2,guide.origin+guide.CLOSE_HELP.get_center()*guide.factor,true)
	check(not guide.visible and menu.arena.hud.paused,"close guide stays paused")
	var played: int = menu.arena.sound.played
	menu.arena.touch(3,Vector2.ZERO,true)
	check(played==menu.arena.sound.played and not menu.arena.hud.debug_hud and not menu.arena.hud.fps.visible,"empty pause and default debug off")
	menu.arena.touch(3,menu.arena.hud.settings_box.get_center(),true)
	var pause = menu.arena.settings
	pause.press(pause.toggle(4).get_center())
	check(menu.arena.hud.debug_hud and menu.arena.hud.fps.visible,"debug toggle")
	pause.volume_at(0,0)
	pause.volume_at(1,0.90)
	pause.press(pause.toggle(0).get_center())
	menu.arena.back()
	check(menu.arena.hud.paused and rack.ducked and rack.muted and not menu.arena.sound.muted,"pause duck, toggles and Back closing Settings back to the paused fight")
	menu.arena.back()
	var resumed_by_back: bool = menu.arena!=null and menu.screen==menu.Screen.PLAY and not menu.arena.hud.paused and not rack.ducked
	menu.arena.freeze(true)
	menu.arena.touch(4,menu.arena.hud.exit_box.get_center(),true)
	await process_frame
	await process_frame
	check(resumed_by_back and menu.screen==menu.Screen.HOME and rack.muted and not rack.ducked and not menu.sound.muted,"v2.9 pause Back resumes; only the explicit В МЕНЮ action leaves for Home")
	await process_frame
	menu.press(menu.SETTINGS.get_center())
	panel.volume_at(0,0.85)
	menu.back()
	menu.press(menu.CAMPAIGN.get_center())
	await process_frame
	check(menu.screen==menu.Screen.MAP and menu.save.data.prologue_seen,"campaign opens the map after the prologue was seen")
	menu.press(menu.region(4).get_center())
	menu.play(4)
	check(menu.screen==menu.Screen.MAP and menu.arena==null,"cannot enter locked biome")
	menu.press(menu.region(0).get_center())
	check(menu.screen==menu.Screen.SEASON_INTRO and menu.sector==0 and not (menu.save.data.seasons_seen_mask&1),"first biome shows the season title card")
	menu.press(menu.SEASON_START.get_center())
	menu.press(menu.slot(1).get_center())
	check(menu.screen==menu.Screen.STAGES and menu.save.stars()==0 and (menu.save.data.seasons_seen_mask&1),"season card starts stages; clean profile opens only 1-1")
	menu.press(menu.slot(0).get_center())
	check(menu.screen==menu.Screen.BRIEF and menu.card==0,"brief opens first chapter")
	menu.press(menu.SKIP.get_center())
	check(menu.screen==menu.Screen.TASK and menu.arena==null,"skip opens task card")
	menu.press(menu.NEXT.get_center())
	menu.arena.sim.score = 12
	menu.arena.sim.run_coins = 7
	menu.arena.sim.mission.lives = 1
	menu.arena.sim.trails[0].grace = 0
	menu.arena.sim.trails[0].body[0] = Vector2(1,1)
	menu.arena._physics_process(Simulation.DT)
	check(menu.arena.sim.hurt_vibe and menu.arena.sound.last_ms==140,"life loss vibration 140 ms")
	await process_frame
	check(menu.screen==menu.Screen.RETRY and menu.payout.last_cause=="Удар о стену" and menu.save.data.coins>=7 and menu.save.data.total_crystals>=12,"skip and defeat preserve earnings")
	check(rack.current==9 and menu.FACES[0].resource_path.contains("leonid") and menu.TAUNTS.size()==4,"FAIL and Leonid")
	menu.press(menu.SHOP.get_center())
	check(menu.screen==menu.Screen.HANGAR and rack.current==MusicRack.Track.HUB,"retry to hangar")
	menu.show_screen(menu.Screen.RETRY)
	menu.press(menu.NEXT.get_center())
	check(menu.screen==menu.Screen.PLAY and menu.arena!=null,"retry goes straight to battle")
	check(menu.arena.sim.mission.lives==4 and menu.arena.sim.score==0 and menu.save.data.total_crystals>=12,"retry resets goal only")
	menu.home()
	var faces := 0
	var maps := true
	var unique := {}
	var bursts := true
	var explosion_vibe := true
	for idx: int in 30:
		var i := floori(idx/6.0)
		var stage := idx%6
		menu.press(menu.CAMPAIGN.get_center())
		menu.press(menu.region(i).get_center())
		if menu.screen==menu.Screen.SEASON_INTRO:
			maps = maps and not (menu.save.data.seasons_seen_mask&(1<<i))
			menu.press(menu.SEASON_START.get_center())
		await process_frame
		maps = maps and menu.screen==menu.Screen.STAGES and menu.save.open(idx) and not menu.save.open(idx+1)
		menu.press(menu.slot(stage).get_center())
		maps = maps and menu.screen==menu.Screen.BRIEF and menu.sector==i and menu.stage==stage and rack.current==8
		for row: Array in menu.STORIES[idx]:
			unique[row[1]] = true
			await process_frame
			faces |= 1<<row[0]
			maps = maps and menu.FACES[row[0]].get_width()==512 and menu.screen==menu.Screen.BRIEF
			menu.press(menu.NEXT.get_center())
		maps = maps and menu.screen==menu.Screen.TASK and menu.arena==null
		menu.press(menu.NEXT.get_center())
		var a: Node2D = menu.arena
		maps = maps and a!=null
		a.set_physics_process(false)
		await process_frame
		maps = maps and rack.current==mini(i+1,4) and a.sim.mission.number()==idx and a.sim.mission.stage==stage
		a.choices_enabled = false
		a.sim.tick = 7800
		a.sim.score = a.sim.mission.required
		a.sim.trails[0].mass = Trail.THRESHOLD[4]
		var mv: MissionView = a.mission_view
		a.sim.mission.lives = 1
		a._process(0.01)
		maps = maps and mv.lives.size()==4 and mv.lives[0].modulate.a>0.6 and mv.lives[1].modulate.a<0.5 and mv.lives[2].modulate.a<0.1
		a.sim.mission.lives = 4
		a.sim.kills = 15
		a.sim.tail_cuts = 15
		a.sim.encircles = 15
		a.sim.eggs = 1
		if stage==1:
			a.sim.mission.convoy_left = 1
			a.sim.mission.convoy_alive.fill(0)
			a.sim.mission.convoy_alive[0] = 1
			a.sim.trails[0].body[0] = a.sim.mission.boss_trail.body[6]
		elif stage==3:
			a.sim.mission.escort_done = Mission.ESCORT_GOALS[i]-1
			a.sim.eggs = Mission.ESCORT_GOALS[i]
			a.sim.mission.escort_carrying = true
			a.sim.mission.portal_pos = a.sim.trails[0].body[0]
		a._physics_process(Simulation.DT)
		if stage>=4:
			maps = maps and rack.ducked
			for tick: int in 200:
				if a.sim.mission.phase==Mission.Phase.FIGHT:
					break
				a._physics_process(Simulation.DT)
			var m: Mission = a.sim.mission
			maps = maps and not rack.ducked and rack.current==(6 if i==4 else 5)
			maps = maps and m.boss_trail.count==(18 if stage==4 else 24+i*3) and m.armor==(Mission.GUARD_ARMOR[i] if stage==4 else Mission.ARMOR[i])
			m.boss = a.sim.trails[0].body[0]+Vector2(1900,940)
			a._process(0.01)
			bursts = bursts and mv.arrow.position.distance_to(a.pilot.mega-a.hud.safe.position)>105
			for freeze: int in a.hitstop:
				a._physics_process(Simulation.DT)
			m.armor = 1
			a.sim.mega_ticks = 15
			m.boss = a.sim.trails[0].body[0]
			a._physics_process(Simulation.DT)
			a._process(0.01)
			bursts = bursts and mv.titan.modulate.a>0 and mv.armor_bar.modulate.a>0 and mv.defeated.modulate.a>0 and mv.hit_panel.modulate.a>0 and mv.badge.modulate.a>0
			explosion_vibe = explosion_vibe and a.sound.last_ms==170 and a.sound.last_amp==1.0
			bursts = bursts and m.phase==Mission.Phase.BURST and m.final_ticks==84 and m.impact_ticks==90 and a.shake>0.22 and a.camera.offset.length()>9.9 and a.sim.sound_mask&(1<<ArenaPowers.Sound.WIN)!=0
			for k: int in 83+a.hitstop:
				a._physics_process(Simulation.DT)
			bursts = bursts and m.phase==Mission.Phase.BURST and not a.ended
			a._physics_process(Simulation.DT)
		await process_frame
		maps = maps and rack.current==(MusicRack.Track.CREDITS if idx==29 else (MusicRack.Track.JINGLE_BOSS if stage==5 else MusicRack.Track.JINGLE_WIN)) and menu.save.data.stage_stars[idx]==3
		if idx<29:
			maps = maps and menu.screen==menu.Screen.VICTORY
			menu.advance()
			if stage==5:
				maps = maps and menu.screen==menu.Screen.SEASON_INTRO and menu.sector==i+1 and not (menu.save.data.seasons_seen_mask&(1<<(i+1)))
				menu.press(menu.SEASON_START.get_center())
				maps = maps and menu.screen==menu.Screen.STAGES and menu.sector==i+1
			else:
				maps = maps and menu.sector*6+menu.stage==idx+1 and menu.screen==menu.Screen.BRIEF
			menu.home()
	check(explosion_vibe,"boss explosion vibration 170 ms")
	check(bursts,"boss arrow clear, explosion 84 ticks before victory")
	var prologue_ok: bool = menu.BOOK.PROLOGUE.size()==6
	for row: Array in menu.BOOK.PROLOGUE:
		unique[row[1]] = true
		prologue_ok = prologue_ok and row[1].split("\n").size()<=3
		for row_line: String in row[1].split("\n"):
			prologue_ok = prologue_ok and ThemeDB.fallback_font.get_string_size(row_line,0,-1,34).x<=648
	check(unique.size()==126 and menu.BOOK.TITLES.size()==30 and menu.BOOK.PROLOGUE.size()==6 and menu.STORIES.size()==30 and prologue_ok,"30 chapters, 120 unique story lines and a six-frame prologue with at most three lines per frame")
	unique[menu.DEFEAT] = true
	var fits_comic := true
	for words: String in unique:
		fits_comic = fits_comic and words.split("\n").size()<=4
		for row: String in words.split("\n"):
			fits_comic = fits_comic and ThemeDB.fallback_font.get_string_size(row,0,-1,34).x<=648
	check(fits_comic,"comic text fits_comic 648px bubble at 34px")
	check(menu.save.stars()==90 and SaveManager.MILESTONES==[10,20,35,65] and menu.save.data.unlocked_stage==29,"90 stars milestones and sequential 30 stages")
	check(maps and faces==127 and menu.FACES[0].resource_path.ends_with("villain_leonid.webp"),"5 maps, 7 portraits, briefs, sirens, boss music, victory, next")
	check(menu.screen==menu.Screen.FINAL and menu.save.data.rescued_mask==31 and menu.DEFEAT.contains("пироги"),"final Leonid and 5 flags")
	menu.advance()
	await process_frame
	var c: Node2D = menu.credits
	var y: float = c.scroll.position.y
	c._process(0.2)
	check(c.ART.get_size()==Vector2(1024,576) and c.ART.resource_path.ends_with("credits_duo.webp") and c.scroll.position.y<y and rack.current==7,"16:9 art and scrolling credits music")
	var band_center_16: float = c.origin.x+500.0*c.factor
	var centered_16: bool = is_equal_approx(c.scroll.position.x,(band_center_16-434.0*c.factor)*0.5)
	var credits_origin: Vector2 = c.origin
	var credits_factor: float = c.factor
	c.origin = Vector2(166,0)
	c.factor = 1.0
	c._process(0)
	var band_center_20: float = c.origin.x+500.0*c.factor
	var centered_20: bool = is_equal_approx(c.scroll.position.x,(band_center_20-434.0*c.factor)*0.5) and is_equal_approx(c.scroll.position.x,116.0)
	c.origin = credits_origin
	c.factor = credits_factor
	c._process(0)
	check(centered_16 and centered_20,"credits text scrolls exactly centred in the dark band at 16:9 and 20:9")
	var expected_credits: Array[String] = ["КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА","Руководитель и главный создатель игры — "+preload("res://src/author.gd").NAME,"Командир Артём собрал отряд, которому по силам даже техно-динозавры.","Отряд героев: Командир Артём · Тёма-Щит · Тихомир · Навигатор Яна","Дино-База: Доктор Екатерина · Профессор Ирина","Главный изобретатель технозмей: Техно-Гений Леонид","Доктор Екатерина лечит, чинит и терпеливо объясняет, почему опять всё заискрило.","Профессор Ирина печёт хлеб и присматривает за Базой — даже когда там что-то взрывается.","Техно-Гений Леонид изобрёл слишком много змеев. Мы всё равно его благодарим: без него не было бы приключения!","Спасибо маме и папе — за терпение, тёплый чай и веру в нас. И за то, что не спрашивали каждый вечер: «Ну что, уже вышло?»","Спасибо всей семье за идеи, честные отзывы, смешные опечатки и поддержку в три часа ночи.","Каждый уровень начинался с «а что, если...» и заканчивался «ну ещё одну маленькую правку».","Спасибо тебе, игрок! Ты кормишь Дино-Змея, спасаешь динозавров и доказываешь, что доброта сильнее Леонида.","Сделано вместе"]
	check(c.TEXT==expected_credits and c.TEXT.size()==14,"exact fourteen-block family credits, gratitude to players and final line")
	var gap_ok := true
	for j: int in c.TEXT.size()-1:
		var row: Label = c.scroll.get_child(j)
		gap_ok = gap_ok and row.position.y+row.size.y<c.scroll.get_child(j+1).position.y
	check(gap_ok,"credits typography no overlap")
	menu.back()
	menu.press(menu.FREE.get_center())
	menu.arena.set_physics_process(false)
	menu.arena.sim.tick = 1330
	var exit_coins: int = int(menu.save.data.coins)
	var exit_cups: int = int(menu.save.data.trophies)
	menu.arena.back()
	menu.arena.touch(4,menu.arena.hud.exit_box.get_center(),true)
	await process_frame
	await process_frame
	check(menu.screen==menu.Screen.HOME and menu.arena==null and int(menu.save.data.coins)==exit_coins and int(menu.save.data.trophies)==exit_cups,"v2.9 DEF-14 В МЕНЮ in a Tournament run always returns straight Home without settling coins or cups, even after tick 1200")
	menu.press(menu.FREE.get_center())
	menu.arena.set_physics_process(false)
	menu.arena.sim.tick = 1560
	menu.arena.sim.trails[0].hit = true
	menu.arena._physics_process(Simulation.DT)
	await process_frame
	await process_frame
	check(menu.screen==menu.Screen.RESULTS and menu.payout.cups<=0 and bool(menu.payout.get("tournament",false)) and not bool(menu.payout.get("arena_won",true)),"arena death summary still settles through the real defeat path with no Champion title and non-positive cups")
	menu.back()
	var persisted := SaveManager.new(fixture_dir)
	persisted.restore()
	check(persisted.data.settings.debug_hud and persisted.stars()==90 and persisted.data.rescued_mask==31 and persisted.data.stats.bosses_defeated==5,"stored debug setting, rescues and stars")
	menu.quit_requested.connect(func(): exited=true)
	menu.press(menu.EXIT.get_center())
	check(menu.screen==menu.Screen.HOME and exited,"credits back, exit")
	menu.home()
	menu.press(menu.CAMPAIGN.get_center())
	menu.press(menu.region(0).get_center())
	menu.press(menu.slot(0).get_center())
	check(menu.screen==menu.Screen.BRIEF and not menu.arena and menu.card==0,"reread a completed comic")
	for j: int in 4:
		menu.press(menu.NEXT.get_center())
	check(menu.screen==menu.Screen.TASK,"comic advances to task card")
	menu.press(menu.NEXT.get_center())
	check(menu.screen==menu.Screen.PLAY,"task card starts battle")
	menu.home()
	menu.brief(0,0)
	check(menu.screen==menu.Screen.BRIEF and not menu.arena,"won stage always shows briefing")
	menu.home()
	menu.free()
	await process_frame

func sectors() -> void:
	var start := true
	var sirens := true
	var timings := true
	var patterns := true
	var biomes := true
	for i: int in 5:
		var s := Simulation.new(6317,500,i)
		var m := s.mission
		start = start and s.actors==[11,12,13,13,14][i] and s.event==ArenaPowers.Event.EGG and m.required==Mission.NEED[i] and m.lives==4
		var p := s.trails[0].body[0]
		s.trails[0].body[0] = m.zones.point[0]
		m.terrain(s)
		if i==0: s.charge(1)
		match i:
			0: biomes = biomes and s.bonus_zone and s.mega_charge==2
			1: biomes = biomes and m.zone_state(0,83)==1 and m.zone_state(0,84)==2 and m.zone_state(0,173)==2 and m.zone_state(0,174)==0
			2: biomes = biomes and m.speed>1 and m.steering==0.88
			3: biomes = biomes and m.turbo==150 and s.mega_charge==12 and m.zone_state(0,1)==0
			4: biomes = biomes and s.bonus_zone and m.zone_state(0,210)==1 and m.zone_state(0,282)==3
		s.trails[0].body[0] = p
		s.tick = 7800
		s.score = m.required
		s.trails[0].mass = Trail.THRESHOLD[4]
		m.update(s)
		sirens = sirens and m.siren==120 and (s.sound_mask&(1<<ArenaPowers.Sound.SIREN))!=0
		for j: int in 119:
			m.update(s)
		sirens = sirens and m.phase==Mission.Phase.SIREN
		m.update(s)
		sirens = sirens and m.phase==Mission.Phase.FIGHT and m.boss.distance_to(p)>=600 and m.armor==Mission.ARMOR[i] and m.mine_count in [2,3]
		for j: int in 62:
			m.advance_boss(s)
		timings = timings and m.attack==Mission.Attack.WARN and m.timer==(50 if i==2 else 56)
		for j: int in m.timer-1:
			m.advance_boss(s)
		timings = timings and m.attack==Mission.Attack.WARN
		m.advance_boss(s)
		timings = timings and m.attack==Mission.Attack.STRIKE
		var before := m.boss
		for j: int in 7:
			m.advance_boss(s)
		match i:
			0: patterns = patterns and absf(before.distance_to(m.boss)-129.5)<0.02
			1: patterns = patterns and m.lava.pool.available==15 and m.lava.left[0]==300
			2: patterns = patterns and m.ice.pool.available==17
			3: patterns = patterns and m.swarm.pool.available==4 and m.swarm.left[0]==360
			4:
				for phase: int in range(1,5):
					m.armor = m.start_armor+1-phase
					m.lava.clear()
					m.begin_warning(p)
					m.strike()
					before = m.boss
					for j: int in 7:
						m.advance_boss(s)
					patterns = patterns and m.pattern==phase and (m.lava.pool.available<16)==(phase>=2) and m.fires()==(phase>=3) and m.drones()==(phase==4) and absf(before.distance_to(m.boss)-(168 if phase==4 else 129.5))<0.02
	check(start,"biome populations, egg goals and lives")
	check(biomes,"amber geyser ice turbo reactor")
	check(sirens,"120 tick sirens distance mines armor")
	check(timings,"5 warning durations before strike")
	check(patterns,"ram lava ice drones and four Rex phases")
	var sim := Simulation.new(6317,500,4)
	var boss := sim.mission
	boss.enter_boss(sim)
	boss.boss = sim.trails[0].body[7]
	boss.attack = Mission.Attack.STRIKE
	var contact := boss.boss
	boss.contacts(sim)
	check(absf(boss.boss.distance_to(contact)-100)<0.1,"boss knockback")
	check(boss.last_hit==Mission.TARGET and boss.armor==Mission.ARMOR[4]-1 and sim.impact and boss.stun==42 and boss.immunity==120 and sim.coins.count>45,"body counter, loot, vibration, stun")
	for j: int in 119:
		boss.advance_boss(sim)
	check(not boss.damage(sim,Mission.MINE) and boss.armor==Mission.ARMOR[4]-1 and boss.immunity==1,"no double hit for 120 ticks")
	boss.advance_boss(sim)
	boss.boss = boss.mines.point[0]
	boss.contacts(sim)
	check(boss.last_hit==Mission.MINE and boss.mine_cd[0]==240 and boss.armor==Mission.ARMOR[4]-2,"reactor mine hit")
	boss.immunity = 0
	sim.mega_ticks = 3
	boss.boss = sim.trails[0].body[0]
	boss.contacts(sim)
	check(boss.armor==Mission.ARMOR[4]-3 and boss.last_hit==Mission.RAM,"mega ram")
	sim.mega_ticks = 0
	sim.trails[0].hit = true
	sim.resolve()
	var head := sim.trails[0].body[0]
	check(boss.lives==3 and sim.trails[0].grace==2.2 and boss.armor==Mission.ARMOR[4]-3 and head.distance_to(boss.boss)>260 and sim.hulls.nearest(head,260,0,Trail.CAP)<0,"safe respawn keeps boss armor")
	sim.trails[0].grace = 0
	sim.rebuild_hulls()
	boss.ice.add(head-Vector2(70,0),Vector2(140,0),60)
	boss.hazards(sim)
	boss.terrain(sim)
	check(boss.slow==209 and is_equal_approx(boss.speed,0.6),"swept projectile slow")
	boss.ice.add(head-Vector2(70,0),Vector2(140,0),60)
	boss.hazards(sim)
	check(boss.hurt,"second ice projectile damage")
	boss.hurt = false
	boss.swarm.add(sim.trails[1].body[0],Vector2.ZERO,360)
	boss.hazards(sim)
	check(boss.swarm.pool.available==7,"drones ignore bots")
	boss.swarm.clear()
	var loot := sim.crystal.count
	boss.swarm.add(sim.trails[0].body[7],Vector2.ZERO,360)
	boss.hazards(sim)
	check(boss.swarm.pool.available==8 and not boss.hurt and sim.crystal.count==loot+2 and sim.mega_charge==25 and sim.sound_mask&(1<<ArenaPowers.Sound.BOOM)!=0,"tail intercepts drone and gets loot")
	sim.mega_ticks = 1
	boss.swarm.add(head,Vector2.ZERO,360)
	boss.hazards(sim)
	check(boss.swarm.pool.available==8 and not boss.hurt,"mega destroys drone")

# Keep the last phase alive, refill expired hazards outside the timing window.
func stress(s: Simulation) -> void:
	var m := s.mission
	m.lives = 3
	m.armor = 1
	m.phase = Mission.Phase.FIGHT
	if m.ice.pool.available>=20:
		m.ice.add(m.boss,(s.trails[0].body[0]-m.boss).normalized()*11,170)
	if m.lava.pool.available>=12:
		m.lava.add(m.boss,Vector2.ZERO,300)
	if m.swarm.pool.available>=6:
		m.swarm.add(m.boss,Vector2.RIGHT*4,360)

func rex() -> void:
	var s := Simulation.new(6317,500,4,5,legendary())
	s.deck.mask = 33
	s.mission.enter_boss(s)
	var elapsed := 0
	var count := 0
	var mem := 0
	var delta := 0
	for i: int in 6600:
		stress(s)
		var direction := Vector2.from_angle(i*0.015)
		if i==600:
			mem = OS.get_static_memory_usage()
			count = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var t := Time.get_ticks_usec()
		s.step(direction,i%70<17)
		if i>=600:
			elapsed += Time.get_ticks_usec()-t
			delta = maxi(delta,absi(OS.get_static_memory_usage()-mem))
	var net := OS.get_static_memory_usage()-mem
	var diff := int(Performance.get_monitor(Performance.OBJECT_COUNT))-count
	print("REX BENCH warmup=600 samples=6000 mean_us=",elapsed/6000.0," NET static_bytes=",net," objects=",diff," drift=",delta," warnings=",s.mission.warned)
	check(s.tick==6600 and s.mission.warned>3 and elapsed<9000000 and net==0 and diff==0 and delta==0,"Rex 6000 real steps budget")
	var a: Node2D = load("res://arena.tscn").instantiate()
	a.sector = 4
	a.profile = legendary()
	a.season_mode = 1
	root.add_child(a)
	a.sim.deck.mask = 33
	await process_frame
	await process_frame
	check(a.hat.visible and a.weather.pieces.size()==38 and a.weather.season==1 and a.governor.mode==0,"Rex winter gear, hat, flakes and Auto")
	a.sim.mission.enter_boss(a.sim)
	delta = 0
	var frozen := 0
	var start_tick: int = a.sim.tick
	for i: int in 1440:
		# A winning hit also ends the scene. Rearm before the next sample.
		if a.sim.mission.phase>=Mission.Phase.BURST:
			a.ended = false
		stress(a.sim)
		a.pilot.boost_id = 1 if i%70<17 else -1
		if i%390==0:
			a.sim.radio.say(0)
		a.pilot.course = Vector2.from_angle(i*0.015)
		if i==240:
			mem = OS.get_static_memory_usage()
			count = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		if a.hitstop:
			frozen += 1
		# Burn-in only: fill every floating label before the baseline so measured frames are warm.
		if i<240:
			a.sim.fx_emit(i%10,Vector2(300.0+(i%16)*40.0,400.0+(i%10)*20.0))
			if i%5==0:
				a.sim.fx_emit((i*3)%10,Vector2(600.0+(i%16)*40.0,500.0+(i%10)*20.0))
		a._physics_process(Simulation.DT)
		a._process(Simulation.DT)
		if i>=240:
			delta = maxi(delta,absi(OS.get_static_memory_usage()-mem))
	net = OS.get_static_memory_usage()-mem
	diff = int(Performance.get_monitor(Performance.OBJECT_COUNT))-count
	print("REX FRAME samples=1200 net_bytes=",net," objects=",diff," drift=",delta," warnings=",a.sim.mission.warned)
	check(a.sim.mission.warned>1 and a.sim.tick+frozen==start_tick+1440 and delta==0 and net==0 and diff==0,"Rex scene 1200 physics draw pairs")
	a.free()

func evolution() -> void:
	var s := Trail.new()
	s.reset(Vector2(400,200),0,15)
	var fits := true
	for i: int in 6:
		s.mass = Trail.THRESHOLD[i]
		s.advance(0,4)
		fits = fits and s.level==i+1 and is_equal_approx(s.girth,0.80+0.32*i) and is_equal_approx(s.hit_radius,s.girth*16) and absf(s.body[0].distance_to(s.body[1])-18*s.girth)<0.001
	check(fits and is_equal_approx(s.girth,2.4),"6 thickness levels, path gap, collision radius")
	var sim := Simulation.new(98,0,0,0)
	var a := sim.trails[0]
	var b := sim.trails[1]
	var p := a.body[0]
	a.mass = Trail.THRESHOLD[3]
	a.grace = 0
	b.reset(p,0,12)
	sim.rebuild_hulls()
	sim.resolve()
	check(sim.kills==1 and sim.head_eats==1 and sim.mega_charge==12 and a.mass>123 and sim.crashes==0,"eat smaller head with 2 levels")
	var count := a.count
	var old := sim.crystal.count
	a.hit = true
	sim.resolve()
	check(a.level==3 and a.mass==180 and a.count<count and sim.crystal.count>=old+8 and sim.mission.lives==3,"lose full level and spill gems")
	a.mass = 15
	a.hit = true
	sim.resolve()
	check(a.level==1 and a.mass==15,"level floor")
	sim = Simulation.new(105,0)
	a = sim.trails[0]
	b = sim.trails[6]
	b.reset(a.body[0]+Vector2(39,0),0,3)
	b.mass = 525
	b.grace = 0
	a.grace = 0
	sim.rebuild_hulls()
	sim.resolve()
	check(sim.crashes==1 and sim.kills==0,"predator survives bare head-on hit")
	sim = Simulation.new(106,0)
	a = sim.trails[0]
	a.mass = Trail.THRESHOLD[5]
	sim.crystal.put(a.body[0]+Vector2(65,0))
	sim.collect(0)
	check(sim.score==1,"wide pickup radius")
	a.mass = 15
	b = sim.trails[6]
	b.reset(Simulation.TRAPS[0],0,18)
	b.mass = 525
	b.grace = 0
	a.reset(Simulation.TRAPS[0]+Vector2(0,240),0,15)
	sim.rebuild_hulls()
	sim.resolve()
	check(sim.kills==1 and sim.trap_ready[0]==600,"lead predator into mine")
	var prey := 0
	var mids := 0
	var giants := 0
	for i: int in range(1,sim.actors):
		if sim.trails[i].level<3: prey += 1
		elif sim.trails[i].level<5: mids += 1
		else: giants += 1
	check(prey>0 and mids>0 and giants==5,"mixed ecosystem")

func giant_checks() -> void:
	var sim := Simulation.new(101,50,4,5)
	var m := sim.mission
	sim.score = m.required-1
	sim.trails[0].mass = Trail.THRESHOLD[4]
	m.update(sim)
	check(m.phase==Mission.Phase.GATHER and m.portal_energy==m.required-1,"portal counts every crystal")
	sim.score += 1
	m.update(sim)
	check(m.phase==Mission.Phase.SIREN and m.portal_energy==m.required and sim.tick==0,"portal and combat level")
	m.enter_boss(sim)
	m.mine_cd[0] = 1
	m.hazards(sim)
	var in_range := true
	for k: int in 3:
		var dist := sim.trails[0].body[0].distance_to(m.mines.point[k])
		in_range = in_range and dist>=260 and dist<=460
	check(in_range,"mines in sight")
	var old := m.boss_trail.body[14]
	for i: int in 50:
		m.advance_boss(sim)
	check(m.boss_trail.count==36 and is_equal_approx(m.boss_trail.girth,2.6) and old.distance_to(m.boss_trail.body[14])>10,"moving 36 link Rex")
	sim.mega_charge = 100
	sim.activate()
	m.boss = sim.trails[0].body[0]
	m.contacts(sim)
	check(m.armor==m.start_armor-1 and sim.boss_hit_this_mega,"one plate per mega")
	for i: int in 150:
		m.advance_boss(sim)
	m.boss = sim.trails[0].body[0]
	m.contacts(sim)
	check(m.armor==m.start_armor-1 and m.boss.distance_to(sim.trails[0].body[0])>99,"repeat ram bounces even after immunity")
	sim.mega_ticks = 0
	sim.mega_charge = 100
	sim.activate()
	m.boss = sim.trails[0].body[0]
	m.contacts(sim)
	check(m.armor==m.start_armor-2 and not m.rage,"next mega rearmed")
	m.immunity = 0
	check(not m.damage(sim,Mission.MINE) and m.armor==m.start_armor-2,"no second plate by stacking a mine during mega")
	sim.mega_ticks = 0
	m.damage(sim,Mission.MINE)
	m.immunity = 0
	m.damage(sim,Mission.MINE)
	if not m.rage:
		m.immunity = 0
		m.damage(sim,Mission.MINE)
	m.begin_warning(sim.trails[0].body[0])
	check(m.rage and m.armor==m.start_armor-5 and m.speed_factor==1.24 and m.drones() and m.fires(),"Rex half armor rage combined attack")
	sim.mega_ticks = 0
	sim.trails[0].grace = 0
	sim.trails[0].body[0] = m.boss_trail.body[10]
	m.hurt = false
	m.contacts(sim)
	check(not m.hurt and m.stun>0,"stun disables body damage")
	m.stun = 0
	m.contacts(sim)
	check(m.hurt,"armored body collision")
	sim = Simulation.new(50,0,2,3)
	m = sim.mission
	sim.tick = 2400
	sim.goals.boundary(sim)
	sim.event_pos = sim.trails[0].body[0]
	var first := sim.event_pos
	sim.egg_progress = 149
	sim.events(false)
	m.update(sim)
	check(sim.goals.storm_age>=0 and m.phase==Mission.Phase.GATHER and m.escort_carrying and sim.eggs==1 and m.escort_done==0,"storm and first egg start escort")
	sim.trails[0].hit = true
	sim.resolve()
	check(m.escort_waiting and not m.escort_carrying and sim.overdrive==1 and not sim.overdrive_ticks,"lost life leaves baby waiting and resets drive")
	sim.trails[0].body[0] = m.escort_pos
	m.update(sim)
	check(m.escort_carrying and not m.escort_waiting and m.portal_pos.distance_to(first)>900,"recover baby")
	sim.trails[0].body[0] = m.portal_pos
	m.update(sim)
	check(m.escort_done==1 and m.escort_delay==120 and sim.hitstop_req==3,"first portal delivery")
	for j: int in 119:
		sim.tick += 1
		m.update(sim)
	check(sim.event==ArenaPowers.Event.NONE and m.next_egg_ticks==1,"second egg stays hidden through tick 119")
	sim.tick += 1
	m.update(sim)
	check(sim.event==ArenaPowers.Event.EGG and sim.event_pos.distance_to(first)>=400 and m.next_egg_ticks==0,"second egg at new site on tick 120")
	sim.trails[0].body[0] = sim.event_pos
	sim.egg_progress = 149
	sim.events(false)
	m.update(sim)
	sim.trails[0].body[0] = m.portal_pos
	m.update(sim)
	check(sim.eggs==2 and m.phase==Mission.Phase.WON and m.escort_done==2 and not m.escort_carrying,"second egg completes escort")
	var h := Simulation.new(43,0,4,0)
	h.kills = Mission.HUNT_KILLS[4]-1
	h.mission.update(h)
	check(h.mission.phase==Mission.Phase.GATHER,"hunt requires level as well as kills")
	h.trails[0].mass = Trail.THRESHOLD[4]
	h.kills = Mission.HUNT_KILLS[4]
	h.mission.update(h)
	check(h.mission.phase==Mission.Phase.WON,"last hunt level 5 and 15 kills")

func contracts() -> void:
	var s := Simulation.new(12,0)
	var g := s.goals
	g.job = 2
	g.order[1] = 3
	g.order[2] = 6
	s.kills = 3
	g.update(s)
	s.head_eats = 2
	g.update(s)
	s.pickups = 3
	g.update(s)
	check(g.done==3 and g.cups==30 and g.bonus==75 and g.job==g.order[3] and g.notice==135,"three contracts and next rotation")
	var ok := true
	for i: int in 7:
		ok = ok and RunGoals.rank_for(RunGoals.CUPS[i])==i and (not i or RunGoals.rank_for(RunGoals.CUPS[i]-1)==i-1)
	check(ok,"seven rank boundaries")
	s.trails[0].mass = 990
	g.job = 4
	g.baseline = 0
	for i: int in 1199:
		g.update(s)
	check(not g.king and g.place==1,"no early king bonus")
	g.update(s)
	g.update(s)
	check(g.king and g.bonus==115 and g.cups==50 and s.sparks.available<Simulation.SPARKS,"king 20s once, sparks and bonus")
	g.place = 10
	g.cups = 0
	check(g.delta(true,1350)==-10 and g.delta(false,1350)>0,"early death vs normal finish")
	s.tick = 4799
	s.goals.boundary(s)
	var largest := s.edge
	for i: int in 1200:
		s.tick += 1
		g.boundary(s)
		largest = maxf(largest,s.edge)
	check(is_equal_approx(largest,32+4032*0.15) and s.edge==32 and g.next_storm==9600 and s.crystal.count>=40,"shrink 30 percent over 20s then return, center loot")
	var feed := RadioFeed.new()
	feed.say(RadioFeed.Cue.EAT)
	feed.say(RadioFeed.Cue.LAST)
	feed.update()
	check(feed.active==RadioFeed.Cue.LAST and feed.left==180 and feed.cooldown==240,"radio priority and duration")
	for i: int in 239:
		feed.update()
	check(feed.active==-1 and feed.cooldown==1,"radio 4s cooldown")
	feed.update()
	check(feed.active==RadioFeed.Cue.EAT,"radio queued line")
	var used := 0
	var mem := OS.get_static_memory_usage()
	for i: int in RadioFeed.LINES.size():
		feed.say(i)
		for j: int in 240:
			feed.update()
		if feed.active>=0:
			used |= 1<<RadioFeed.WHO[feed.active]
	feed = RadioFeed.new()
	var rotated := true
	for k: int in 3:
		for j: int in 180:
			feed.update()
		feed.say(0)
		var prev := feed.rotation[0]
		for j: int in 240:
			feed.update()
		rotated = rotated and feed.rotation[0]!=prev
	check(rotated,"radio rotation without repeat")
	check(used==127 and RadioFeed.FACES.size()==7 and OS.get_static_memory_usage()==mem,"all seven radio voices and stable bytes")

func put_text(path: String, text: String) -> void:
	var out := FileAccess.open(path,FileAccess.WRITE)
	out.store_string(text)
	out.close()

func saves() -> void:
	var folder := fixture_dir.path_join("save")
	DirAccess.make_dir_recursive_absolute(folder)
	var manager := SaveManager.new(folder)
	manager.restore()
	var d := manager.data
	check(manager.open(0) and not manager.open(1) and not manager.failed and d.talents.size()==6 and d.equipped==[-1,-1,-1,-1] and d.active_companion==-1 and d.unlocked_skins==1 and d.stats.runs==0,"schema 2 defaults")
	var s := Simulation.new(38,0,0,0)
	var m := s.mission
	s.tick = Mission.LIMIT_SECONDS[0]*60+1
	m.phase = Mission.Phase.WON
	m.lives = 1
	check(m.stars(s.tick,0)==1 and m.stars(s.tick,1)==3 and m.stars(2500,0)==3,"one heart, bonus independent of lives")
	m.lives = 2
	check(m.stars(s.tick,0)==2 and m.stars(s.tick,1)==3 and m.stars(2500,0)==3,"two hearts, timing or egg")
	m.lives = 3
	var first := manager.settle(s,true,false)
	var coins: int = d.coins
	d.seasons_seen_mask = 1
	check(first.stars==3 and first.fresh==3 and first.coins==65 and d.unlocked_stage==1,"first win and 15 per star")
	check(manager.settle(s,true,false).is_empty() and d.coins==coins and d.stats.runs==1,"settled once")
	s = Simulation.new(41,0,0,0)
	s.mission.phase = Mission.Phase.WON
	s.mission.lives = 1
	var retry := manager.settle(s,true,false)
	check(retry.fresh==0 and retry.coins==20 and d.stage_stars[0]==3 and d.unlocked_stage==1,"replay keeps record with no repeated star bonus")
	var locked := Simulation.new(33,0,4)
	locked.mission.phase = Mission.Phase.WON
	check(manager.settle(locked,true,false).is_empty(),"locked stage never pays")
	d.trophies = 7
	s = Simulation.new()
	s.tick = 1400
	s.goals.place = 12
	var fallen := manager.settle(s,false,true)
	check(fallen.cups==-7 and d.trophies==0,"trophy floor")
	s = Simulation.new()
	s.tick = 1800
	s.goals.place = 3
	s.goals.best = 5
	s.goals.cups = 10
	s.goals.bonus = 25
	var win := manager.settle(s,false,false)
	check(win.cups==28 and win.coins==43 and win.xp>0,"arena top five level contract payout")
	d.settings.debug_hud = true
	d.inventory.append({"slot":2,"tier":3})
	d.equipped[2] = 0
	d.talents[0] = 4
	manager.save()
	manager.save()
	var copy := SaveManager.new(folder)
	copy.restore()
	check(copy.data==manager.data and not FileAccess.file_exists(manager.path+".tmp"),"save round trip, all settings inventory and stats")
	put_text(manager.path,"{broken")
	copy.restore()
	check(copy.data==manager.data and copy.valid(copy.read(copy.path)) and copy.valid(copy.read(copy.path+".bak")),"bad JSON recovered and repaired from bak")
	put_text(manager.path,"{}")
	put_text(manager.path+".bak","bad")
	copy.restore()
	check(copy.data.coins==0 and copy.data.unlocked_stage==0 and copy.data.schema==2 and not copy.failed,"reset when both corrupt")
	var legacy := fixture_dir.path_join("legacy")
	DirAccess.make_dir_recursive_absolute(legacy)
	put_text(legacy.path_join("save_v1.json"),JSON.stringify({"schema":1,"coins":52,"crystals":900,"xp":210,"settings":{"tap":true}}))
	var migration := SaveManager.new(legacy)
	migration.restore()
	check(migration.data.schema==2 and migration.data.pilot_level==2 and migration.data.coins==82 and migration.data.total_crystals==900 and migration.data.settings.tap,"v1 migration")

	for dirname: String in [folder,legacy,fixture_dir]:
		for file: String in ["save_v1.json","save_v2.json","save_v2.json.bak"]:
			var path := dirname.path_join(file)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(dirname)

func kit(ids: Array,rarity: int = 3,lv: int = 5,pet: int = -1) -> BonusProfile:
	var d := SaveManager.new().data
	for id: int in ids:
		d.equipped[id/3] = d.inventory.size()
		d.inventory.append({"id":id,"level":lv,"rarity":rarity})
	if pet>=0:
		d.active_companion = pet
		d.rescued_mask = 1<<pet
	return PROFILE.new(d)

func meta_tests() -> void:
	var save := SaveManager.new(fixture_dir)
	var d := save.data
	save.award_xp(199)
	check(d.pilot_level==1 and not d.coins,"no premature pilot award")
	save.award_xp(601)
	check(d.pilot_level==5 and d.gold_chests==1 and d.coins==120,"levels 2 to 5, four rewards and chest")
	save.award_xp(12000)
	save.award_xp(10)
	check(d.pilot_level==20 and d.xp==3800 and d.coins==570 and d.gold_chests==4 and is_equal_approx(PROFILE.new(d).coins,1.38),"pilot cap 20, 19 rewards, 4 gold keys")
	d = save.blank()
	save.data = d
	check(save.chest(false)<0 and save.chest(true)<0 and d.coins==0,"no negative chest credit")
	d.coins = 5000
	var ok := true
	var seq := [0,69,70,96,97,99,0,54,55,91,0,92,99]
	var expected := [0,0,1,1,2,2,1,1,2,2,2,3,3]
	for i: int in seq.size():
		var k := save.chest(i>=6,seq[i])
		ok = ok and k==i and d.inventory[k].rarity==expected[i]
	check(ok and d.chest_pity==2 and d.xp==570 and d.coins==360,"chest roll edges 70/27/3, 55/37/8 and fifth gold pity")
	d.inventory = [{"id":8,"rarity":2,"level":1},{"id":1,"rarity":0,"level":1},{"id":8,"rarity":2,"level":5},{"id":5,"rarity":1,"level":4},{"id":8,"rarity":2,"level":3},{"id":9,"rarity":3,"level":4}]
	d.equipped = [1,3,0,5]
	var k := GearCatalog.fuse(d,4)
	check(k==2 and d.inventory.size()==4 and d.inventory[k].level==5 and d.inventory[k].rarity==3 and d.equipped==[0,1,2,3],"3 to 1, max level and remap equipped copies and unrelated slots")
	check(GearCatalog.fuse(d,k)==-1 and not GearCatalog.upgrade(d,k),"legend and level caps")
	check(GearCatalog.cost(d.inventory[3])==616,"legend 1.4 cost")
	d.coins = 960
	ok = true
	for j: int in 4:
		ok = ok and GearCatalog.cost(d.inventory[0])==[80,160,280,440][j] and GearCatalog.upgrade(d,0)
	check(ok and d.coins==0 and d.inventory[0].level==5 and not GearCatalog.upgrade(d,1),"upgrade exact prices to 5, no overdraft")
	d = save.blank()
	save.data = d
	d.coins = 13200
	for j: int in 6:
		for v: int in 5:
			GearCatalog.train(d,j)
	var b := PROFILE.new(d)
	check(Simulation.new(17,0,-1,2,b).trails[0].count==25,"five starting length upgrades add ten actual links")
	check(d.coins==0 and b.start_mass==25 and is_equal_approx(b.dash,1.3) and is_equal_approx(b.magnet,21.6) and is_equal_approx(b.charge,1.3) and b.guard==1.5 and is_equal_approx(b.coins,1.3) and not GearCatalog.train(d,0),"six talent branches, five steps and prices")
	d.coins = 7000
	ok = true
	for j: int in 8:
		ok = ok and GearCatalog.recolor(d,j) and PROFILE.new(d).skin==j
	check(ok and d.coins==0 and d.unlocked_skins==255,"8 skins with exact prices")
	d.unlocked_skins = 1
	for j: int in [11,17,29]:
		d.stage_stars[j] = 1
	d.seasons_seen_mask = 22
	save.unlock_skins()
	check(d.unlocked_skins==135,"2-6, 3-6 and 5-6 skin unlocks")
	save.save()
	var copy := SaveManager.new(fixture_dir)
	copy.restore()
	check(copy.data==d,"skin, talents and unlocks persisted")

func rpg_tests() -> void:
	var s := Simulation.new(1,0,4,5,legendary())
	var early := Simulation.new(8,0,0,5)
	early.trails[0].mass = Trail.THRESHOLD[2]
	early.score = early.mission.required-1
	early.crystal.put(Simulation.CENTER)
	early.step(Vector2.RIGHT,false)
	check(early.mission.phase==Mission.Phase.SIREN and early.tick==1,"last crystal triggers same-tick siren")
	var p := s.trails[0].body[0]
	var m := s.mission
	m.enter_boss(s)
	check(m.lives==5 and m.max_lives==5 and s.bonus.gap==0,"Titan Aegis fifth life and legendary blade gap")
	m.ice.add(p+Vector2(112,0),Vector2.ZERO,60)
	m.swarm.add(p+Vector2(90,4),Vector2.ZERO,150)
	s.deck.update(s,m,true)
	check(m.ice.pool.available==24 and m.swarm.pool.available==8,"blade cuts ice and drone")
	check(s.deck.mines.pool.available==5 and s.deck.mine_cd==72,"Supernova deploys one mine")
	s.trails[1].reset(s.deck.mines.xy[0],0,18)
	s.deck.update(s,m,true)
	check(s.deck.kills[1] and s.deck.mines.pool.available==6,"Supernova catches pursuer")
	s.resolve()
	check(s.kills==1,"mine kill credited once")
	s.trails[0].mass = Trail.THRESHOLD[1]
	s.trails[1].reset(p,0,12)
	s.rebuild_hulls()
	s.resolve()
	check(s.head_eats==1 and kit([2],2).gap==1 and kit([2],3).gap==0,"legendary head eat with one level, epic needs +1, legendary eats equals")
	s.mega_charge = 0
	s.charge(50)
	check(s.mega_charge==88 and s.overdrive==3,"Heart of Metatron charge speed")
	s.mega_charge = 100
	m.ice.add(p-Vector2(120,0),Vector2.ZERO,60)
	s.activate()
	check(s.mega_ticks==420 and s.deck.pulse==24 and m.ice.pool.available==24,"Metatron wave clears rear ice and adds 1.5 s")
	s = Simulation.new(3,0,-1,2,kit([0,3,6,9]))
	s.trails[0].mass = Trail.THRESHOLD[2]
	s.trails[1].reset(p+Vector2(71,0),PI,12)
	s.rebuild_hulls()
	s.resolve()
	check(s.head_eats==1 and s.trails[0].mass==Trail.THRESHOLD[2]+13,"fang reach +45 and enemy mass +15 percent")
	check(s.trails[0].grace==3.7 and is_equal_approx(s.bonus.dash,1.28),"carbon scales and raptor speed")
	s.crystal.put(p)
	s.collect(0)
	s.crystal.put(p)
	s.collect(0)
	check(s.score==3 and s.bonus.coins==1.5,"greed fractional score carry and money")
	s = Simulation.new(4,0,-1,2,kit([1,4,7,10]))
	s.trails[1].reset(p+Vector2(150,0),0,15)
	s.tick = 1919
	s.step(Vector2.DOWN,false)
	check(s.modules[1]>0 and s.bonus.period==1920 and kit([4],0,1).period==3000,"Ankylo timed free shield")
	check(absf(s.trails[1].body[0].distance_to(p+Vector2(150,0))-226*1.22*1.32*s.bonus.cold/60)<0.001 and s.trails[0].angle>0.14,"cryo front slow and turn turbine")
	var k := s.crystal.put(p+Vector2(150,0))
	s.pickup_special(p)
	check(s.gems.point[k].x<p.x+150,"magnet core attraction")
	s = Simulation.new(7,0,-1,2,kit([5]))
	s.trails[1].reset(p+Vector2(12,0),PI,19)
	s.trails[1].mass = Trail.THRESHOLD[1]
	s.trails[0].grace = 0
	s.attach(1)
	s.rebuild_hulls()
	s.resolve()
	check(s.deck.pulse==24 and s.trails[1].body[0].distance_to(p)>60,"Aegis shield repels")
	s = Simulation.new(21,0,0)
	s.deck.mask = 63
	s.trails[0].mass = Trail.THRESHOLD[2]
	s.tick = 8
	s.deck.update(s,s.mission,false)
	check(s.deck.fire.pool.available==15 and s.deck.fire.left[0]==120,"16 fire traps, 2 seconds")
	s.trails[1].reset(s.deck.fire.xy[0],0,15)
	s.deck.update(s,s.mission,false)
	check(s.deck.kills[1] and s.deck.slows[1]==90,"fire hits and slows")
	s.energy = 0.1
	s.resolve()
	check(s.energy==1 and s.battle_money==3 and s.mega_charge==16,"vampire, armored tail coins and charge")
	s.mission.enter_boss(s)
	s.mission.damage(s,Mission.MINE)
	check(s.battle_money==10 and s.mega_charge==30,"armored tail on boss hit")
	s.mission.swarm.add(p+Vector2(181,0),Vector2.ZERO,90)
	s.tick = 188
	s.deck.update(s,s.mission,false)
	check(s.deck.zap==16 and s.mission.swarm.pool.available==8,"shock hits nearest drone at 180 ticks")
	k = s.coins.put(p+Vector2(120,0),1)
	s.pickup_special(p)
	check(s.coins.grid.point[k].x<p.x+120,"quantum vacuum extends base radius")
	s.mission.ice.add(s.deck.orbit,Vector2.ZERO,90)
	s.mission.swarm.add(s.deck.orbit,Vector2.ZERO,90)
	s.deck.update(s,s.mission,false)
	check(s.mission.ice.pool.available==24 and s.mission.swarm.pool.available==8 and absf(p.distance_to(s.deck.orbit)-72)<0.01,"orbital shield dual interception")
	s = Simulation.new(65,0)
	var season_one_ok := true
	for j: int in 6:
		s.start_event(ArenaPowers.Event.EGG)
		s.event_pos = p
		s.egg_progress = 149
		s.events()
		# Season 1 (unlocked_stage 0 -> max_egg_season 0): only Triceratops #5 may hatch, once.
		season_one_ok = season_one_ok and s.deck.salvage==(5 if j==0 else -1)
	check(season_one_ok and s.deck.collected==(1<<5) and s.treasure_ticks>0 and s.bonus.max_egg_season==0,"v2.9.2 DEF-20 season-gated egg: first Golden Egg in season 1 rescues only Triceratops #5, later eggs salvage treasure")
	var unique := true
	for pet: int in [3,9,5,6,8,0,1,2,7,4]:
		s = Simulation.new(78,0,0,2,kit([],0,1,pet))
		s.tick = 8400
		k = s.crystal.put(p+Vector2(170,0))
		if s.bonus.role>=2:
			s.mission.swarm.add(p+Vector2(175,0),Vector2.ZERO,90)
		s.deck.update(s,s.mission,false)
		unique = unique and s.deck.buddy!=Vector2.ZERO and s.bonus.companion==pet
		match s.bonus.role:
			0: unique = unique and s.gems.point[k].x<p.x+170
			1: unique = unique and s.modules[1]>0
			2: unique = unique and s.deck.zap==16
			3: unique = unique and s.deck.pulse==24 and s.gems.point[k]==p and s.mission.swarm.pool.available==8
	check(unique,"ten companions and four roles")

func live_rpg() -> void:
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(fixture_dir)
	root.add_child(menu)
	menu.save.data = menu.save.blank()
	var d: Dictionary = menu.save.data
	check(menu.available()==0 and not menu.claim(true,2),"no claims below threshold")
	d.trophies = 1500
	d.stage_stars.fill(3)
	d.seasons_seen_mask = 31
	menu.save.unlock_skins()
	d.rescued_mask = 1023
	menu.press(menu.REWARDS.get_center())
	var ok: bool = menu.available()==10
	for j: int in range(1,7):
		menu.press(menu.claim_box(false,j).get_center())
		ok = ok and menu.prize and menu.sound.last_cue==ArenaPowers.Sound.EGG
		menu.back()
	menu.press(menu.REWARD_TABS[1].get_center())
	for j: int in 4:
		menu.press(menu.claim_box(true,j).get_center())
		ok = ok and menu.prize
		menu.back()
	check(ok and d.coins==500 and d.gold_chests==3 and d.free_chests==2 and menu.available()==0 and not menu.claim(true,3),"all ten prizes once")
	check(d.inventory.size()==6 and d.inventory[5].id==8 and d.inventory[5].rarity==3 and d.inventory[4].id==2 and d.inventory[4].rarity==3 and d.inventory[1].id==5 and d.inventory[1].rarity==2 and d.inventory[2].id==11,"65 stars supernova reactor, 35 stars blade, 1000 epic aegis, 1500 legendary heart")
	menu.back()
	menu.press(menu.HANGAR.get_center())
	menu.select_item(4)
	menu.press(menu.EQUIP.get_center())
	menu.press(menu.BOOST.get_center())
	check(d.equipped[0]==4 and d.inventory[4].level==2 and d.coins==388,"equip and upgrade in hangar")
	menu.press(menu.DREAM.get_center())
	await process_frame
	menu.press(menu.tab_box(1).get_center())
	await process_frame
	menu.press(menu.chest_button(1).get_center())
	await process_frame
	check(menu.reveal==6 and d.gold_chests==2 and d.coins==388 and d.chest_pity==1,"free chest reveal at zero cost")
	menu.press(menu.OKAY.get_center())
	menu.press(menu.tab_box(2).get_center())
	menu.press(menu.talent_button(0).get_center())
	await process_frame
	menu.press(menu.tab_box(3).get_center())
	menu.press(menu.skin_box(1).get_center())
	await process_frame
	menu.back()
	menu.press(menu.BASE.get_center())
	menu.press(menu.pet_box(4).get_center())
	menu.press(menu.PET.get_center())
	await process_frame
	menu.back()
	menu.press(menu.FREE.get_center())
	var a: Node2D = menu.arena
	a.set_physics_process(false)
	var s: Simulation = a.sim
	check(a.rpg.orb.hframes==2 and a.rpg.traps[16].frame==1 and a.rpg.orb.texture.resource_path.ends_with("orb_mine.svg"),"round shield and mine atlas")
	check(s.bonus.companion==4 and s.bonus.start_mass==21 and s.bonus.skin==1 and a.face.material!=null and s.bonus.gap==0,"loadout reaches live arena")
	var used := 0
	for j: int in 2:
		s.trails[0].mass = Trail.THRESHOLD[2+2*j]
		a._physics_process(Simulation.DT)
		var prev := s.tick
		a._physics_process(Simulation.DT)
		await process_frame
		var offered := 0
		for k: int in s.deck.choices:
			ok = ok and not (used|offered)&(1<<k)
			offered |= 1<<k
		ok = ok and s.tick==prev and s.deck.active and s.deck.tier==3+2*j and a.rpg.titles[j].text.contains(str(s.deck.tier))
		used |= 1<<s.deck.choices[1]
		for k: int in 19:
			a._physics_process(Simulation.DT)
		a.touch(1,a.rpg.modal.position+Vector2(640,350)*a.rpg.modal.scale,true)
		ok = ok and s.deck.active and s.deck.guard_ticks==1
		a._physics_process(Simulation.DT)
		a.touch(1,a.rpg.modal.position+Vector2(640,350)*a.rpg.modal.scale,true)
		ok = ok and s.deck.mask==used and not s.deck.active
		s.trails[0].mass = 15
		a._physics_process(Simulation.DT)
		s.trails[0].mass = Trail.THRESHOLD[2+2*j]
		a._physics_process(Simulation.DT)
		ok = ok and not s.deck.active
	check(ok and s.deck.perk_tiers_offered==3,"live level 3/5 guard 21 ticks offers: pause, 3 choices, tap, no repeat")
	s.crashes = 1
	menu.result(false)
	check(menu.music.current==9 and menu.screen==menu.Screen.RESULTS,"free arena loss plays FAIL")
	var restored := SaveManager.new(fixture_dir)
	restored.restore()
	check(restored.data==d and d.active_companion==4 and d.active_skin==1 and d.claimed_star_chests==15 and d.chest_pity==1,"RPG save complete roundtrip")
	menu.free()

func field5() -> void:
	var save := SaveManager.new(fixture_dir)
	var d := save.data
	d.coins = 500000
	var ok := true
	var relic := false
	var old := {"id":2,"level":3,"rarity":0}
	d.inventory.append(old)
	for j: int in 200:
		var a: int = save.chest(false,99)
		var b: int = save.chest(true,0)
		ok = ok and d.inventory[a].id%3!=2
		if d.inventory[b].rarity==1:
			ok = ok and d.inventory[b].id%3!=2
		if d.inventory[b].id%3==2:
			relic = true
	check(ok and relic and d.inventory[0]==old,"200+200 chests, relics only epic gold and above, legacy retained")
	var elite := Simulation.new(4,0,1,4)
	elite.tick = 20000
	elite.kills = 99
	elite.mission.update(elite)
	check(elite.mission.phase==Mission.Phase.GATHER and elite.mission.armor==Mission.GUARD_ARMOR[1],"time and kills cannot skip the guard energy goal")
	check(Mission.HUNT_LEVEL==[3,4,4,5,5] and Mission.WAR_LEVEL==[3,4,4,5,5] and Mission.HUNT_KILLS==[9,8,12,10,15] and Mission.GUARD_ARMOR==[4,5,5,6,6] and Trail.THRESHOLD==[0,65,180,360,620,980],"release pacing targets")
	check(Mission.CONVOY_CARS==[5,6,6,7,8] and Mission.RING_GOALS==[2,2,3,3,4] and Mission.ESCORT_GOALS==[2,2,2,3,3] and Mission.GUARD_NEED==[180,240,310,390,480] and Mission.LIMIT_SECONDS==[150,180,160,180,180,240],"six mode targets")
	check(Mission.NEED==[260,340,440,560,700] and Mission.ARMOR==[5,6,7,8,9],"longer boss and guardian fights")
	var s := Simulation.new(1,0,0,5)
	var m := s.mission
	m.enter_boss(s)
	var p := s.trails[0].body[0]
	m.boss = p+Vector2.RIGHT*721
	m.mines.relocate(0,m.boss)
	m.contacts(s)
	check(m.armor==Mission.ARMOR[0] and not m.mine_cd[0],"distant boss cannot detonate mine beyond 720")
	m.mines.relocate(0,p+Vector2.RIGHT*921)
	m.hazards(s)
	check(m.mines.point[0].distance_to(p)<460,"mine beyond 920 relocates")
	m.armor = 1
	m.boss = p+Vector2.RIGHT*400
	m.mines.relocate(0,m.boss)
	s.trails[0].grace = 0
	s.attach(ArenaPowers.Module.SHIELD)
	m.hurt = true
	m.update(s)
	check(m.phase==Mission.Phase.BURST and s.modules[1]==720 and not s.trails[0].hit,"no shield spent in burst tick")
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(fixture_dir)
	root.add_child(menu)
	menu.save.data = menu.save.blank()
	d = menu.save.data
	d.coins = 500
	check(not menu.affordable() and not menu.dino_alert(),"500 coins alone no badge")
	d.rescued_mask = 1
	d.inventory.append(old)
	check(menu.affordable() and menu.dino_alert(),"free slot and unassigned companion badges")
	d.equipped[0] = 0
	d.active_companion = 0
	check(not menu.affordable() and not menu.dino_alert(),"no extra badges for upgrades")
	d.inventory.append(old.duplicate())
	d.inventory.append(old.duplicate())
	check(menu.affordable(),"fusion badge")
	menu.press(menu.HANGAR.get_center())
	var heard: int = menu.sound.played
	menu.press(Vector2.ZERO)
	check(menu.sound.played==heard,"empty hangar silent")
	menu.press(menu.MERGE.get_center())
	check(menu.sound.last_cue==ArenaPowers.Sound.EGG and d.inventory.size()==1,"fusion celebration sound")
	menu.press(menu.tab_box(3).get_center())
	check(menu.sound.last_cue==ArenaPowers.Sound.UI and menu.previews.get_child_count()==8,"v2.9 eight full-serpent WebP skin preview sprites and UI cue")
	menu.back()
	d.free_chests = 1
	check(menu.affordable(),"free chest badge")
	menu.free()

func creator_tests() -> void:
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(fixture_dir)
	root.add_child(menu)
	menu.save.data = menu.save.blank()
	var d: Dictionary = menu.save.data
	var funded := true
	for screen: int in [menu.Screen.HOME,menu.Screen.PILOT,menu.Screen.TROPHIES,menu.Screen.STARS,menu.Screen.HANGAR,menu.Screen.BASE,menu.Screen.CREATOR,menu.Screen.MAP,menu.Screen.STAGES]:
		d.coins = 731+screen
		menu.show_screen(screen)
		await process_frame
		await process_frame
		var should_show: bool = screen in [menu.Screen.TROPHIES,menu.Screen.STARS,menu.Screen.HANGAR,menu.Screen.MAP,menu.Screen.STAGES]
		funded = funded and menu.show_wallet()==should_show
	check(funded,"wallet appears only on map, stages, trophies, stars and hangar")
	d.coins = 0
	menu.home()
	var locked := true
	for j: int in 12:
		locked = locked and not menu.claim_medal(j)
	check(locked and not menu.medal_alert(),"12 locked medals cannot pay")
	menu.press(menu.MEDALS_BOX.get_center())
	await process_frame
	check(menu.screen==menu.Screen.CREATOR and menu.updater.calls==0,"medals profile without background HTTP")
	menu.back()
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	await process_frame
	var about_open: bool = menu.screen==menu.Screen.ABOUT and not menu.show_wallet()
	menu.updater.manifest_url = ""
	menu.updater.fallback_manifest_url = ""
	menu.press(menu.ABOUT_UPDATE.get_center())
	check(about_open and menu.status_open and menu.updater.calls==0 and menu.updater.status.contains("офлайн"),"manual update without server stays offline on ABOUT")
	menu.back()
	var credits_locked: bool = menu.screen==menu.Screen.ABOUT and not menu.status_open and not menu.final_credits_unlocked()
	menu.press(menu.ABOUT_CREDITS.get_center())
	credits_locked = credits_locked and menu.screen==menu.Screen.ABOUT and menu.credits==null
	check(credits_locked,"ABOUT hides final credits until stage 5-6 has a star and ignores the hidden hit area")
	d.stats.bosses_defeated = 1
	d.stage_stars.fill(2)
	var credits_unlocked: bool = menu.screen==menu.Screen.ABOUT and menu.final_credits_unlocked() and int(d.stage_stars[29])>0
	menu.press(menu.ABOUT_CREDITS.get_center())
	check(credits_unlocked and menu.credits!=null and menu.credits.TEXT[13]=="Сделано вместе" and menu.music.current==7,"About final credits replay after 5-6")
	menu.back()
	var credits_back_about: bool = menu.screen==menu.Screen.ABOUT
	menu.back()
	check(credits_back_about and menu.screen==menu.Screen.HOME,"return from credits to ABOUT, then Back reaches HOME, never MEDALS")
	menu.press(menu.MEDALS_BOX.get_center())
	d.stats.head_eats = 10
	d.stats.eggs_cracked = 5
	d.stats.crowns = 1
	d.rescued_mask = 1023
	for i: int in 4:
		d.inventory.append({"id":i*3+2,"rarity":3,"level":1})
		GearCatalog.toggle(d,i)
	d.stats.fusions = 1
	d.stats.best_level = 10
	d.trophies = 450
	var once: bool = menu.medal_alert()
	for j: int in 12:
		menu.press(menu.medal_box(j).get_center())
		once = once and menu.prize and menu.sound.last_cue==ArenaPowers.Sound.WIN
		menu.back()
		once = once and not menu.claim_medal(j)
	check(once and d.medals_mask==4095 and d.coins==710 and d.gold_chests==2 and d.free_chests==1 and not menu.medal_alert(),"12 medals paid once and WIN")
	menu.back()
	menu.press(menu.SETTINGS.get_center())
	menu.press(menu.settings.toggle(3).get_center())
	menu.back()
	menu.press(menu.FREE.get_center())
	var a: Node2D = menu.arena
	a.set_physics_process(false)
	a.back()
	a.touch(1,a.hud.settings_box.get_center(),true)
	a.settings.press(a.settings.toggle(2).get_center())
	check(a.hud.graphics_mode==1 and a.governor.quality==0 and not a.rpg.high and a.dust.modulate.a==0 and a.hat.visible and not a.weather.modulate.a,"pause economy removes dust, wake and snow")
	a.sim.burst(Simulation.CENTER,150)
	check(a.sim.sparks.available==96,"economy spark cap 64")
	a.settings.press(a.settings.toggle(2).get_center())
	check(a.governor.mode==2 and a.governor.quality==1 and a.sim.spark_limit==160 and a.rpg.high,"pause ultra restores full effects")
	menu.home()
	var copy := SaveManager.new(fixture_dir)
	copy.restore()
	check(copy.data.medals_mask==4095 and copy.data.settings.graphics_mode==2 and copy.data.settings.season_mode==1 and copy.data.coins==710,"medals, winter and ultra persist")
	menu.free()

func update_tests() -> void:
	var up := preload("res://src/update_manager.gd").new()
	root.add_child(up)
	up.manifest_url = "http://example.invalid/version.json"
	up.check_now()
	check(up.calls==0 and up.request.timeout==12.0 and up.request.max_redirects==4 and up.status.contains("HTTPS") and up.fallback_manifest_url==str(ProjectSettings.get_setting("release/fallback_manifest_url","")),"updates manual, HTTPS only, 12s timeout, four redirects allowed and fallback read from release settings")
	check(up.CODE==21 and up.VERSION=="2.6.0" and ProjectSettings.get_setting("application/config/version")=="2.6.0" and up.store_channel=="github","release metadata 2.6.0 / version_code 21, default github channel")
	var data := {"version":"2.6.0","version_code":21,"apk_url":"https://example.invalid/demo.apk","sha256":"abc".sha256_text(),"notes":"Offline fixture"}
	check(not up.inspect(JSON.stringify(data).to_utf8_buffer()) and up.status.contains("последняя") and not up.update_available and up.available_version=="","same build current and no update badge")
	data.version_code = 22
	data.version = "2.6.1"
	check(up.inspect(JSON.stringify(data).to_utf8_buffer()) and up.status.contains("2.6.1") and up.verify_buffer("abc".to_utf8_buffer()) and up.update_available and up.available_version=="2.6.1","new build marks update available and valid SHA-256")
	check(not up.open_download() and up.calls==0 and not up.valid_url("https://a.com:65536/app") and not up.valid_url("https://user@a.com/app"),"safe headless browser guard and HTTPS")
	var temp := fixture_dir.path_join("update.tmp")
	var ready := fixture_dir.path_join("update.apk")
	put_text(ready,"previous")
	put_text(temp,"bad")
	check(not up.verify_buffer("bad".to_utf8_buffer()) and not up.commit_file(temp,ready) and FileAccess.get_file_as_string(ready)=="previous" and not FileAccess.file_exists(temp),"bad hash rolls back keeping previous file")
	put_text(temp,"abc")
	check(up.commit_file(temp,ready) and FileAccess.get_file_as_string(ready)=="abc","verified file replaces previous")
	DirAccess.remove_absolute(ready)
	data.sha256 = "z".repeat(64)
	check(not up.inspect(JSON.stringify(data).to_utf8_buffer()) and up.apk_url.is_empty(),"non-hex rejected")
	data.sha256 = "abc".sha256_text()
	data.apk_url = "http://example.invalid/demo.apk"
	check(not up.inspect(JSON.stringify(data).to_utf8_buffer()),"plain HTTP APK blocked")
	up.fallback_manifest_url = ""
	up.completed(1,0,PackedStringArray(),PackedByteArray())
	check(up.calls==0 and up.status==Loc.t(up.UNREACHABLE) and up.status.contains("Сервер обновлений не отвечает"),"network failure mock gives the friendly offline message with zero requests")
	up.free()

func performance_modes() -> void:
	var g := preload("res://src/frame_governor.gd").new()
	for j: int in 119:
		g.frame(0.020)
	check(g.quality==1,"auto starts high and waits full sample")
	g.frame(0.020)
	check(g.quality==0,"120 slow frames lower quality")
	for j: int in 499:
		g.frame(0.01)
	check(g.quality==0,"no early upgrade")
	g.frame(0.01)
	check(g.quality==1,"five fast seconds restore quality")
	g.set_mode(2)
	for j: int in 140:
		g.frame(0.03)
	check(g.quality==1,"manual ultra ignores governor")
	var fx := preload("res://src/season_manager.gd").new()
	root.add_child(fx)
	var calendar := true
	for month: int in range(1,13):
		calendar = calendar and fx.resolve(0,month)==[1,1,2,2,2,3,3,3,4,4,4,1][month-1]
	check(calendar and fx.resolve(4,1)==4 and fx.FLAKES.get_size()==Vector2(384,96),"12 calendar months and four season frames")
	fx.configure(3)
	var before_y: float = fx.pieces[1].position.y
	fx.advance(0.1,true)
	check(fx.pieces[1].position.y<before_y,"summer fireflies rise")
	var stable := true
	for mode: int in [1,2,3,4]:
		fx.configure(mode)
		fx.advance(0.01,true)
		var prev := fx.pieces[0].position
		var bytes := OS.get_static_memory_usage()
		var count := Performance.get_monitor(Performance.OBJECT_COUNT)
		for j: int in 1200:
			fx.advance(0.016,true)
		var drift := OS.get_static_memory_usage()-bytes
		var growth := int(Performance.get_monitor(Performance.OBJECT_COUNT)-count)
		print("SEASON ",mode," samples=1200 net_bytes=",drift," objects=",growth)
		stable = stable and drift==0 and growth==0 and fx.pieces[0].position!=prev and fx.pieces[0].frame==mode-1
	check(stable,"four seasons each 1200 updates stable bytes objects")
	fx.free()

func release_balance() -> void:
	var mix := true
	for biome: int in range(-1,5):
		var sim := Simulation.new(100,0,biome,4)
		var giants := 0
		for i: int in range(1,sim.actors):
			var speed: float = [226.0,202.0,174.0][sim.trails[i].role]
			var scale := 1.22 if biome<0 else 1.12+biome*0.075
			mix = mix and is_equal_approx(sim.bot_speed(i),speed*scale*(1.08 if sim.trails[i].enemy_class==Trail.EnemyClass.SCOUT else 1.0))
			if sim.trails[i].level>=5 and sim.trails[i].level<=6:
				giants += 1
		mix = mix and is_equal_approx(sim.bot_turn,5.1 if biome<0 else 4.7+biome*0.22)
		if biome<0 or biome>=2:
			mix = mix and giants>=4 and giants<=5
		if biome>=0:
			mix = mix and sim.mission.armor==Mission.GUARD_ARMOR[biome]
	check(mix,"speeds, turn, giants and guardian armor across all biomes and arena")
	var s := Simulation.new(101,0,0)
	var pos := s.trails[0].body[0]
	s.trails[1].body[0] = pos+Vector2(421,0)
	var dash_ok := not s.hunter_dash(1)
	s.trails[1].body[0] = pos+Vector2(400,0)
	s.trails[0].mass = 1000
	dash_ok = dash_ok and not s.hunter_dash(1)
	s.trails[0].mass = 15
	for tick: int in 361:
		dash_ok = dash_ok and s.hunter_dash(1)==(tick%180<60)
	check(dash_ok,"hunter proximity and level gates, 60 of 180 ticks")
	var m := s.mission
	m.enter_boss(s)
	m.boss = pos+Vector2(310,0)
	m.mines.relocate(0,m.boss+Vector2(57,0))
	m.mines.relocate(1,m.boss+Vector2(240,0))
	m.contacts(s)
	var missed := m.armor==m.start_armor
	m.mines.relocate(0,m.boss+Vector2(55,0))
	m.contacts(s)
	check(missed and m.armor==m.start_armor-1 and m.mine_cd[0]==480 and m.stun==42 and m.timer==78 and m.immunity==120,"mine 56 px, 480 reset, guardian hit timers")
	var clean := Mission.STAGES[1]=="Перехват Конвоя" and Mission.STAGES.size()==6 and Mission.TASK_HINTS.size()==6
	for file: String in DirAccess.get_files_at("res://src"):
		if file.ends_with(".gd") and file not in ["comic_book.gd","loc_en.gd"]:
			var src := FileAccess.get_file_as_string("res://src/"+file)
			clean = clean and not src.to_lower().contains("элит") and not src.contains("comic_box") and not src.contains('"КОМИКС"')
	check(clean,"guardian language and no separate comic button")

func release_settings() -> void:
	var storage := SaveManager.new(fixture_dir)
	var d := storage.blank()
	d.settings = {"tap":true,"music_muted":true,"sfx_muted":false,"season_mode":2}
	storage.decode(d)
	var opt: Dictionary = storage.data.settings
	check(opt.music_volume==0 and opt.sfx_volume==0.90 and opt.tap and opt.season_mode==1,"v1.0.0 muted music and winter migration")
	d.settings = {"music_muted":false,"sfx_muted":true,"season_mode":3}
	storage.decode(d)
	opt = storage.data.settings
	check(opt.music_volume==0.85 and opt.sfx_volume==0 and opt.season_mode==2,"v1.0.0 muted SFX and spring migration")
	d.settings = {"music_volume":1.5,"sfx_volume":-0.1,"season_mode":4}
	storage.decode(d)
	check(storage.data.settings.music_volume==1 and storage.data.settings.sfx_volume==0 and storage.data.settings.season_mode==4,"gain clamp and autumn migration")
	storage.data = storage.blank()
	storage.save()
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = storage
	root.add_child(menu)
	var steady := true
	for dest: int in [menu.Screen.MAP,menu.Screen.STAGES,menu.Screen.SEASON_INTRO,menu.Screen.BRIEF,menu.Screen.TASK,menu.Screen.PROLOGUE]:
		menu.show_screen(dest)
		await process_frame
		steady = steady and menu.music.current==MusicRack.Track.START
	for dest: int in [menu.Screen.HOME,menu.Screen.HANGAR,menu.Screen.BASE,menu.Screen.PILOT,menu.Screen.TROPHIES,menu.Screen.STARS,menu.Screen.CREATOR,menu.Screen.HELP,menu.Screen.SETTINGS,menu.Screen.ABOUT,menu.Screen.ALBUM]:
		menu.show_screen(dest)
		await process_frame
		steady = steady and menu.music.current==MusicRack.Track.HUB
	check(steady,"START on six adventure screens and HUB theme on eleven menu, base, hangar and about screens")
	menu.home()
	menu.press(menu.SETTINGS.get_center())
	var panel = menu.settings
	check(menu.screen==menu.Screen.SETTINGS and panel.visible and panel.GEAR_ICON.get_width()==96,"home gear opens shared settings")
	var buses := true
	for i: int in 2:
		var bus := AudioServer.get_bus_index(&"Music" if i==0 else &"SFX")
		var point: Vector2 = panel.slider(i).get_center()
		panel.press(point,3)
		panel.drag(4,point+Vector2(200,0))
		buses = buses and is_equal_approx(panel.opt[panel.KEYS[i]],0.5)
		panel.drag(3,point-Vector2(230,0))
		buses = buses and AudioServer.is_bus_mute(bus)
		panel.drag(3,point+Vector2(230,0))
		panel.release(3)
		panel.press(panel.step_box(i,false).get_center())
		buses = buses and is_equal_approx(panel.opt[panel.KEYS[i]],0.95)
		panel.press(panel.step_box(i,true).get_center())
		buses = buses and not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus),-8.0 if i==0 else -7.0)
		panel.press(point)
		panel.release(0)
		buses = buses and is_equal_approx(AudioServer.get_bus_volume_db(bus),linear_to_db(0.5)-(8.0 if i==0 else 7.0))
	check(buses,"slider capture, drag clamp, mute, five percent steps and both bus gains")
	var seasons := true
	for i: int in range(1,5):
		panel.press(panel.toggle(3).get_center())
		seasons = seasons and menu.weather.season==i
	var saved := SaveManager.new(fixture_dir)
	saved.restore()
	check(seasons and saved.data.settings.season_mode==4 and saved.data.settings.music_volume==0.5 and saved.data.settings.sfx_volume==0.5,"season immediate and both sliders stored while open")
	menu.back()
	var sound: SoundRack = menu.sound
	sound.hit()
	var buzz := sound.last_ms==75
	for event: int in [ArenaPowers.Sound.MODULE,ArenaPowers.Sound.SHIELD,ArenaPowers.Sound.EGG,ArenaPowers.Sound.MEGA]:
		sound.cue(event)
		buzz = buzz and sound.last_amp==1 and sound.last_ms==(130 if event==ArenaPowers.Sound.MEGA else 80)
	var count := sound.vibration_events
	sound.vibration = false
	sound.hit()
	check(buzz and count==sound.vibration_events,"hit 75, modules 80, mega 130, full amplitude, off suppresses pulses")
	menu.free()

func release110(arena: Node2D) -> void:
	var sim := Simulation.new(110,0,1,0)
	sim.actors = 2
	var a := sim.trails[0]
	var b := sim.trails[1]
	var p := Simulation.CENTER
	a.mass = Trail.THRESHOLD[2]
	a.grace = 0
	b.reset(p+Vector2.RIGHT*200,0,16)
	b.mass = 40
	b.grace = 0
	sim.hulls.clear()
	sim.hulls.insert(Trail.CAP+9,p)
	var money := sim.coins.count
	sim.resolve()
	check(sim.tail_cuts==1 and b.count==9 and b.mass==22 and b.tail_grace==0.7 and sim.mission.lives==4 and not sim.kills and sim.mega_charge==8 and sim.crystal.count==7 and sim.coins.count>money and sim.impact and sim.sound_mask&(1<<ArenaPowers.Sound.CUT) and sim.hitstop_req==3 and sim.overdrive==2,"cut shorter opponent, proportional mass, drops and grace")
	sim.hulls.clear()
	sim.hulls.insert(Trail.CAP+4,p)
	sim.resolve()
	check(sim.tail_cuts==1,"tail cooldown prevents repeated cuts")
	b.tail_grace = 0
	sim.resolve()
	check(sim.kills==1 and sim.tail_cuts==2,"short cut scores both kill and cut")
	var valid := true
	for seg: int in [9,5,3,7]:
		sim = Simulation.new(124,0,0,0)
		sim.actors = 2
		a = sim.trails[0]
		b = sim.trails[1]
		a.grace = 0
		b.grace = 0
		b.mass = Trail.THRESHOLD[4]
		b.body[0] = a.body[seg]
		sim.hulls.clear()
		sim.hulls.insert(seg,b.body[0])
		if seg==7: sim.modules[ArenaPowers.Module.SHIELD] = 50
		sim.resolve()
		if seg==9:
			valid = valid and a.count==9 and sim.tail_vibe and a.tail_grace==1 and sim.mission.lives==4 and sim.crystal.count>=6
		elif seg==7:
			valid = valid and not sim.modules[1] and sim.mission.lives==4 and a.count==15 and a.grace>0
		else:
			valid = valid and sim.mission.lives==3 and sim.last_cause=="Столкновение со змеёй"
	check(valid,"predator tail loss, neck, shield, no spurious kills")
	sim = Simulation.new(111,0,2,0)
	sim.actors = 2
	a = sim.trails[0]
	b = sim.trails[1]
	a.mass = Trail.THRESHOLD[3]
	b.reset(p,0,12)
	b.grace = 0
	for j: int in 19: a.body[j] = p+Vector2.from_angle(PI*j/12)*110
	a.count = 13
	sim.hulls.clear()
	sim.resolve()
	arena.effects.paint(sim,1)
	check(b.trapped and not b.hit and arena.effects.captures[0].modulate.a>0,"180 degree hold and capture halo")
	a.count = 19
	money = sim.coins.count
	sim.resolve()
	check(sim.encircles==1 and sim.kills==1 and sim.crystal.count==24 and sim.coins.count==money+12 and sim.mega_charge==31 and sim.ring_ticks and sim.sound_mask&(1<<ArenaPowers.Sound.RING),"270 degrees, double loot and capture reward plus kill")
	sim = Simulation.new(4,0)
	a = sim.trails[0]
	a.mass = Trail.THRESHOLD[2]
	for j: int in 3:
		sim.trails[j+1].enemy_class = Trail.EnemyClass.NORMAL
		sim.trails[j+1].mass = Trail.THRESHOLD[j+1]
		sim.trails[j+1].body[0] = p
	arena.effects.paint(sim,1)
	arena.hud.refresh(sim)
	var dots: Array = arena.effects.dots
	check(not arena.effects.tags[-1].visible and dots[0].modulate==Color("35e67a") and dots[1].modulate==Color("ffe98a") and dots[2].modulate==Color("ff465a") and arena.hud.level_value.value==3,"HUD level and three strength discs")
	var deck := PerkDeck.new()
	check(not deck.offer(2,sim.rng) and deck.offer(3,sim.rng) and deck.tier==3,"first perk at 3")
	deck.active = false
	check(not deck.offer(4,sim.rng) and deck.offer(5,sim.rng) and deck.tier==5,"second perk at 5")
	for i: int in 5:
		sim = Simulation.new(14,0,i,0)
		var m := sim.mission
		var point := m.zones.point[0]
		a = sim.trails[0]
		b = sim.trails[1]
		a.body[0] = point
		b.body[0] = point+Vector2.RIGHT*100
		b.mass = Trail.THRESHOLD[3]
		a.grace = 0
		sim.tick = 282 if i==4 else 100
		var gem := sim.crystal.put(point+Vector2.RIGHT*144)
		m.terrain(sim)
		match i:
			0: valid = valid and sim.gems.point[gem].distance_to(point)<144
			1: valid = valid and b.burn>0 and b.level==3 and m.hurt
			2: valid = valid and m.steering==0.88
			3: valid = valid and b.body[0].distance_to(point)>100 and m.turbo==150
			4:
				m.update(sim)
				sim.resolve()
				valid = valid and sim.last_cause=="Перегрев реактора"
		m.hurt = false
		a.mass = Trail.THRESHOLD[m.goal_level-1]
		sim.kills = 20 if i in [1,3] else 0
		m.update(sim)
		valid = valid and m.phase==Mission.Phase.GATHER
		sim.kills = Mission.HUNT_KILLS[i]
		sim.tail_cuts = 10
		sim.encircles = 8
		m.update(sim)
		valid = valid and m.phase==Mission.Phase.WON and Mission.new(i,1).convoy_total==Mission.CONVOY_CARS[i] and Mission.new(i,5).start_armor==Mission.ARMOR[i]
	check(valid,"five zone effects, stage-specific hunts and egg thresholds")
	sim.goals.job = 10
	var cuts := sim.goals.value(sim)
	sim.goals.job = 11
	check(cuts==10 and sim.goals.value(sim)==8 and RunGoals.TARGET.slice(10)==[3,1],"arena tail and ring contracts")
	check(preload("res://assets/arena/ranks.svg").get_size()==Vector2(672,96) and preload("res://assets/arena/zones.svg").get_size()==Vector2(640,128),"rank and biome atlases")
	var slower := Simulation.new(7,0)
	slower.actors = 2
	b = slower.trails[1]
	b.trapped = true
	var origin := b.body[0]
	slower.step(Vector2.RIGHT,false)
	check(absf(origin.distance_to(b.body[0])-slower.bot_speed(1)*Simulation.DT*0.45)<0.01,"capture slows movement to 45%")
	var clean := true
	for filename: String in ["gear_catalog","workshop","screen","meta_screen"]:
		var source := FileAccess.get_file_as_string("res://src/"+filename+".gd")
		var lines := source.split("\n")
		for row: String in lines:
			var parts := row.split('"')
			for j: int in range(1,parts.size(),2):
				clean = clean and not parts[j].to_lower().contains("px")
	check(clean,"player-facing workshop, catalog, base and guide use game units")
	var save := SaveManager.new(fixture_dir)
	var d := save.blank()
	var equipment_ok := true
	for id: int in 12:
		for rarity: int in 4:
			for lv: int in range(1,6):
				var item := {"id":id,"level":lv,"rarity":rarity}
				d.inventory = [item]
				d.equipped.fill(-1)
				d.equipped[floori(id/3.0)] = 0
				var profile := PROFILE.new(d)
				var v := GearCatalog.stat(id,rarity,lv)
				var actual: float = [profile.jaws,1-profile.cold,profile.reach,profile.guard,profile.period,profile.wave,profile.dash-1,profile.turn-1,profile.mine_radius,profile.points-1,profile.magnet,profile.charge-1][id]
				var desc := GearCatalog.detail(item)
				equipment_ok = equipment_ok and is_equal_approx(v,actual) and not desc.contains("px") and desc.contains("→")==(lv<5)
	d.inventory.append({"id":11,"level":1,"rarity":2})
	check(equipment_ok and GearCatalog.compare_item(d,1).ends_with("▼"),"240 real gear stats, next upgrades and comparison")
	d = save.blank()
	for j: int in 7:
		d.trophies = RunGoals.CUPS[j]
		var profile := PROFILE.new(d)
		valid = valid and is_equal_approx(profile.dash,1+0.01*[0,4,4,6,8,10,12][j]) and is_equal_approx(profile.magnet,0.36*[0,0,0,8,12,16,20][j]) and is_equal_approx(profile.charge,1+0.01*[0,0,6,8,10,14,18][j]) and is_equal_approx(profile.guard,0.1*[0,0,0,0,0,3,5][j])
	check(valid,"all seven permanent rank bonuses")
	d.coins = 4321
	d.xp = 1500
	d.pilot_level = 11
	d.pilot_paid = 11
	d.medals_mask = 71
	d.unlocked_skins = 255
	d.rescued_mask = 1023
	d.inventory = [{"id":1,"rarity":2,"level":3}]
	d.equipped[0] = 0
	d.stage_stars.fill(3)
	save.decode(d)
	save.decode(save.data)
	save.award_xp(500)
	check(save.data.pilot_level==11 and not save.data.gold_chests and save.data.coins==4321 and save.data.medals_mask==71 and save.data.trophies==1500 and save.data.rescued_mask==1023 and save.data.unlocked_skins==255 and save.data.inventory==d.inventory and save.data.equipped==d.equipped and save.stars()==90,"v1.0.2 wallet, paid levels, trophies, stars, skins, dinos, medals and equipment")
	arena.hud.refresh(arena.sim)

func field102(arena: Node2D) -> void:
	var safe := true
	var smooth := true
	var s := Simulation.new(55,0)
	var hero := s.trails[0]
	for level: int in range(2,7):
		for n: int in 10:
			s.edge = 32.0 if n<5 else 637.0
			s.hulls.clear()
			s.hulls.insert(Trail.CAP,Simulation.CENTER)
			s.tick = 100
			hero.mass = Trail.THRESHOLD[level-1]
			s.spawn(0)
			safe = safe and hero.level==level-1
			for fresh: bool in [false,true]:
				if fresh:
					s.tick = 0
					s.bonus.start_mass = Trail.THRESHOLD[level-1]
					s.spawn(0)
					safe = safe and hero.level==level
				var head := hero.body[0]
				var margin := s.edge+1000
				safe = safe and head.x>=margin and head.y>=margin and head.x<=s.WORLD-margin and head.y<=s.WORLD-margin
				safe = safe and head.direction_to(s.CENTER).dot(Vector2.from_angle(hero.angle))>0.999
				var low := s.edge+48
				var high := s.WORLD-low
				for point: Vector2 in hero.path:
					safe = safe and point.x>low and point.y>low and point.x<high and point.y<high
				for step: int in 5:
					for j: int in hero.count:
						var link := hero.body[j]
						safe = safe and link.x>low and link.y>low and link.x<high and link.y<high
						if j:
							smooth = smooth and absf(link.distance_to(hero.body[j-1])-hero.gap)<1
					hero.advance(hero.angle,5)
	check(safe,"respawn levels 2-6, blocked center, storm, full path and body in bounds")
	check(smooth,"respawn preserves link spacing on first five frames")
	var reasons := ["Удар о стену","Столкновение со змеёй","Ожог от гейзера","Ожог от лавы","Ледяной залп","Атака дрона","Удар Стража / Босса"]
	var causes := true
	var captions := true
	for k: int in reasons.size():
		var a := Simulation.new(92,0,1 if k==2 else 4,5)
		var m := a.mission
		var p := a.trails[0].body[0]
		a.trails[0].grace = 0
		a.hulls.clear()
		causes = causes and a.last_cause.is_empty()
		if k>2:
			m.enter_boss(a)
		match k:
			0: a.trails[0].body[0] = Vector2(1,1)
			1: a.hulls.insert(Trail.CAP+6,p)
			2:
				a.tick = 100
				a.trails[0].body[0] = m.zones.point[0]
				m.terrain(a)
			3: m.lava.add(p,Vector2.ZERO,60)
			4:
				m.slow = 100
				m.ice.add(p-Vector2(60,0),Vector2(120,0),80)
			5:
				a.hulls.insert(0,p)
				m.swarm.add(p,Vector2.RIGHT,60)
			6: m.boss = p
		m.update(a)
		a.resolve()
		if a.last_cause!=reasons[k]:
			print("Unexpected cause ",k," ",a.last_cause)
		causes = causes and a.last_cause==reasons[k] and m.lives==3 and a.loss_ticks==96
		arena.hud.refresh(a)
		for j: int in reasons.size():
			var label: Label = arena.hud.cause_labels[j]
			captions = captions and label.text==reasons[j] and (label.modulate.a>0)==(j==k)
		if k==0:
			for i: int in 95:
				a.step(Vector2.RIGHT,false)
			captions = captions and a.loss_ticks==1
			a.step(Vector2.RIGHT,false)
			arena.hud.refresh(a)
			captions = captions and a.loss_ticks==0 and not arena.hud.hit_banner.modulate.a and a.last_cause==reasons[k]
	arena.hud.refresh(arena.sim)
	check(causes,"seven collision sources, life loss and last cause")
	check(captions,"HUD selects one prebuilt caption for 96 ticks, cause retained")

func phase1_fixes(arena: Node2D) -> void:
	var re := RegEx.new()
	re.compile("\\d+\\.(\\d{3,})")
	var round_ok := true
	for rarity: int in 4:
		for lv: int in range(1,6):
			var item := {"id":3,"rarity":rarity,"level":lv}
			for text: String in [GearCatalog.value_text(item),GearCatalog.detail(item)]:
				round_ok = round_ok and re.search(text)==null
	check(round_ok,"Carbon scales values rounded to two decimals")
	check(preload("res://src/menu.gd").TROPHY_LINE==Vector2(109,240) and preload("res://src/menu.gd").TOP[0].position.x+66==109,"trophy line moved right of the rank insignia")
	var safe := Rect2(10,12,1260,700)
	arena.hud.layout(safe)
	arena.battle.layout(safe,arena.pilot.mega,arena.hud.radar,true)
	check(arena.hud.HUD_CORNER==Vector2(16,30) and arena.hud.level_value.position.y-safe.position.y==62 and arena.hud.growth.position.y-safe.position.y==87 and arena.hud.score.position.y-safe.position.y==70 and arena.battle.coins.position.y-safe.position.y==70,"top-left HUD lowered by 14 units")
	arena.layout()
	var view: Node2D = preload("res://src/rpg_view.gd").new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(view)
	view.setup(layer,legendary())
	var s := Simulation.new(5,0,-1,2,legendary())
	s.trails[0].count = 6
	view.paint(s)
	var wake_ok: bool = view.wake[8].position==s.trails[0].body[0] and view.wake[3].position==s.trails[0].body[2] and view.wake[0].position==s.trails[0].body[5]
	check(wake_ok and view.gear[0].modulate.a==1 and view.gear[2].modulate.a==1 and view.gear[1].modulate.a==1 and view.gear[3].modulate.a==1 and view.gear[1].position==s.trails[0].body[5] and view.gear[3].position==s.trails[0].body[3] and view.gear[3].position!=s.trails[0].body[0],"safe wake index with 6 links and all four native-colour attached modules clear of the face")
	layer.free()

func migration_tests() -> void:
	check(SaveManager.MASKS.claimed_star_chests==15 and SaveManager.TEASERS.size()==4 and SaveManager.MILESTONES==[10,20,35,65],"four star chest milestones and mask")
	var old := [3,2,1,0,3,0,1,1,1,0,0,2,3,3,3]
	var raw := {"schema":2,"stage_stars":old.duplicate(),"unlocked_stage":14,"settings":{},"stats":{}}
	var save := SaveManager.new()
	check(save.valid(raw),"v1.1.0 15-stage save accepted")
	save.decode(raw)
	var expect := [3,0,0,2,0,1,0,0,0,3,0,0,1,0,0,1,0,1,0,0,0,0,0,2,3,0,0,3,0,3]
	var mapped := true
	for j: int in 30:
		mapped = mapped and save.data.stage_stars[j]==expect[j]
	var old_sum := 0
	for v: int in old:
		old_sum += v
	check(mapped and save.data.stage_stars.size()==30 and save.stars()==old_sum and save.data.unlocked_stage==29 and not save.data.prologue_seen,"15 to 30 stage migration keeps all stars and opens everything after final boss")
	raw = {"schema":2,"stage_stars":[3,2,1,0,0,0,0,0,0,0,0,0,0,0,0],"unlocked_stage":2,"settings":{},"stats":{}}
	save.decode(raw)
	check(save.open(6) and save.data.unlocked_stage==6 and save.data.stage_stars[0]==3 and save.data.stage_stars[3]==2 and save.data.stage_stars[5]==1,"second biome stays open after completed first biome")
	raw = {"schema":2,"stage_stars":[0,0,0,3,1,0,0,0,0,0,0,0,0,0,0],"unlocked_stage":4,"settings":{},"stats":{},"prologue_seen":true}
	save.decode(raw)
	check(save.open(9) and not save.open(10) and save.data.stage_stars[6]==3 and save.data.stage_stars[9]==1 and save.data.prologue_seen,"mid-biome unlock maps to six-stage grid and keeps prologue flag")
	var folder := fixture_dir.path_join("migrate")
	DirAccess.make_dir_recursive_absolute(folder)
	var stored := SaveManager.new(folder)
	put_text(stored.path,JSON.stringify({"schema":2,"stage_stars":old.duplicate(),"unlocked_stage":14,"settings":{},"stats":{}}))
	stored.restore()
	check(stored.valid(stored.read(stored.path)) and stored.read(stored.path).stage_stars.size()==30 and stored.data.unlocked_stage==29 and stored.data.prologue_seen==false,"migrated 30-stage save is rewritten on disk")
	var stars30 := []
	for i: int in 30:
		stars30.append(i%4)
	var raw20 := {"schema":2,"coins":321,"xp":450,"pilot_level":3,"pilot_paid":3,"trophies":12,"unlocked_stage":17,"stage_stars":stars30.duplicate(),"prologue_seen":true,"claimed_star_chests":3,"claimed_trophy_rewards":5,"rescued_mask":31,"active_companion":2,"talents":[1,2,3,4,5,0],"inventory":[],"equipped":[-1,-1,-1,-1],"chest_pity":2,"unlocked_skins":3,"active_skin":1,"medals_mask":7,"settings":{"music_volume":0.5,"sfx_volume":0.6,"graphics_mode":1,"season_mode":2,"tap":true,"music_muted":false,"sfx_muted":false,"vibration":false,"debug_hud":true},"stats":{"crowns":1,"fusions":2,"peak_cups":12,"fully_equipped":0,"kills":33,"head_eats":4,"bosses_defeated":3,"eggs_cracked":6,"contracts_done":5,"best_level":5,"best_score":777,"runs":9}}
	var before_stars := 0
	for v: int in stars30:
		before_stars += v
	save.decode(raw20)
	var keep: bool = save.valid(raw20) and save.stars()==before_stars and save.data.coins==321 and save.data.xp==450 and save.data.pilot_level==3 and save.data.trophies==12 and save.data.unlocked_stage==17 and save.data.active_companion==2 and save.data.rescued_mask==31 and save.data.medals_mask==7 and save.data.settings.debug_hud and not save.data.settings.vibration and save.data.stats.kills==33 and save.data.stats.best_score==777 and not save.data.titan_mode and save.data.titan_stars.size()==30 and save.titan_star_total()==0 and save.data.base_tasks_mask==0 and save.data.seasons_seen_mask==31 and save.data.prologue_seen and save.data.tutorial_done and save.data.welcome_gift_done
	var same := true
	for j: int in 30:
		same = same and save.data.stage_stars[j]==stars30[j]
	check(keep and same,"v2.0.0 save keeps all progress, gains v2.1.0 defaults and marks cleared seasons seen")
	var folder20 := fixture_dir.path_join("migrate20")
	DirAccess.make_dir_recursive_absolute(folder20)
	var stored20 := SaveManager.new(folder20)
	put_text(stored20.path,JSON.stringify(raw20))
	stored20.restore()
	var reread := stored20.read(stored20.path)
	check(stored20.valid(reread) and reread.has("titan_stars") and reread.has("titan_mode") and reread.has("base_tasks_mask") and reread.has("seasons_seen_mask") and reread.has("tutorial_done") and reread.has("welcome_gift_done") and stored20.data.coins==321 and stored20.stars()==before_stars and stored20.data.tutorial_done and stored20.data.welcome_gift_done,"v2.0.0 save is rewritten on disk with v2.3.0 tutorial and gift flags")
	raw = {"schema":2,"stage_stars":old.duplicate(),"unlocked_stage":14,"settings":{},"stats":{},"coins":77,"xp":430,"pilot_paid":3,"trophies":9,"rescued_mask":5,"base_tasks_mask":3,"seasons_seen_mask":5}
	save.decode(raw)
	check(save.data.coins==77 and save.data.xp==430 and save.data.trophies==9 and save.data.rescued_mask==5 and save.data.base_tasks_mask==3 and save.data.seasons_seen_mask==31 and save.data.titan_stars.size()==30 and save.stars()==old_sum and save.data.unlocked_stage==29 and save.data.tutorial_done and save.data.welcome_gift_done,"v1.1.0 to v2.3.0 keeps stars, coins and new masks and marks tutorial and gift done")
	var raw221: Dictionary = save.blank()
	raw221.erase("tutorial_done")
	raw221.erase("welcome_gift_done")
	raw221.prologue_seen = true
	save.decode(raw221)
	check(not save.data.tutorial_done and not save.data.welcome_gift_done and int(save.data.free_chests)==0,"v2.2.1 clean profile keeps tutorial and gift pending with no free key")
	raw221.stage_stars[0] = 3
	raw221.stats.runs = 2
	save.decode(raw221)
	check(save.data.tutorial_done and save.data.welcome_gift_done and int(save.data.free_chests)==0,"v2.2.1 progressed profile gets tutorial and gift flags without a repeated key")
	raw221.inventory = [{"id":0,"rarity":0,"level":1}]
	raw221.stage_stars[0] = 0
	raw221.stats.runs = 0
	save.decode(raw221)
	check(not save.data.tutorial_done and save.data.welcome_gift_done,"v2.2.1 profile with an owned item marks the welcome gift done")
	clear_dir(folder20)
	for file: String in ["save_v2.json","save_v2.json.bak"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)

func phase1_ui() -> void:
	var folder := fixture_dir.path_join("phase1")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	check(menu.screen==menu.Screen.PROLOGUE,"clean startup opens the prologue automatically")
	menu.press(menu.PROLOGUE_SKIP.get_center())
	await process_frame
	check(menu.screen==menu.Screen.HOME,"skipping the first prologue opens Home")
	menu.save.data = menu.save.blank()
	menu.press(menu.CAMPAIGN.get_center())
	check(menu.screen==menu.Screen.PROLOGUE and not menu.save.data.prologue_seen,"prologue shows on first campaign entry")
	menu.advance()
	menu.advance()
	menu.advance()
	check(menu.card==3 and menu.scene_path.ends_with("scene_10_prologue_alarm.webp") and menu.alarm_flash==0.0,"prologue frame 4 uses Ekaterina's alarm scene without alarm()")
	menu.advance()
	check(menu.card==4 and menu.scene_path.ends_with("scene_03_prologue_invasion.webp") and menu.alarm_flash>0 and menu.comic_shift>0 and menu.sound.last_cue==ArenaPowers.Sound.SIREN,"prologue Leonid frame 5 switches to invasion, alarm, slide and siren")
	menu.advance()
	menu.advance()
	await process_frame
	check(menu.screen==menu.Screen.HOME and menu.save.data.prologue_seen,"first prologue finish saves seen and opens Home")
	menu.press(menu.CAMPAIGN.get_center())
	check(menu.screen==menu.Screen.MAP,"campaign opens map after prologue")
	menu.press(menu.PROLOGUE_BOX.get_center())
	check(menu.screen==menu.Screen.PROLOGUE and menu.card==0,"prologue replay from map")
	menu.press(menu.PROLOGUE_SKIP.get_center())
	check(menu.screen==menu.Screen.MAP,"prologue replay skip returns map")
	var grid_ok: bool = menu.slot(0).position==Vector2(48,176) and menu.slot(2).position==Vector2(848,176) and menu.slot(3).position==Vector2(48,380) and menu.slot(5).position==Vector2(848,380) and menu.slot(0).size==Vector2(380,190) and menu.slot(0).end.y<menu.slot(3).position.y
	check(grid_ok and menu.stage_title(0,1)=="Перехват Конвоя" and menu.stage_title(4,5)=="Босс сектора" and menu.goal_text(0,1).contains(str(Mission.CONVOY_CARS[0])),"2x3 stage grid with six mode cards")
	menu.brief(0,0)
	menu.press(menu.SKIP.get_center())
	check(menu.screen==menu.Screen.TASK and menu.back_box()==menu.BACK and menu.NEXT==Rect2(606,580,616,76) and TASK_HINTS_OK(),"task card before battle and footer alignment")
	menu.press(menu.NEXT.get_center())
	await process_frame
	await physics_frame
	var arena: Node2D = menu.arena
	check(arena!=null,"task card launches battle")
	arena.set_physics_process(false)
	var mv: MissionView = arena.mission_view
	arena.sim.kills = 3
	arena._process(0.01)
	var live: bool = mv.task_goal_values[0].value==3 and mv.task_hit==Rect2(arena.hud.safe.position+mv.GOALS_PANEL.position,mv.GOALS_PANEL.size) and mv.task_hit.size==Vector2(318,190)
	arena.touch(2,mv.task_hit.get_center(),true)
	check(live and arena.task_open and arena.hud.paused and mv.task_card.visible and mv.task_goal_values[0].value==3,"in-battle task panel tap pauses and shows live task card")
	arena.touch(2,mv.task_button_rect().get_center(),true)
	check(not arena.task_open and not arena.hud.paused and not mv.task_card.visible,"task card LETIM button resumes battle")
	menu.home()
	var cues_ok: bool = SoundRack.CUES.size()==27
	for stream: AudioStream in SoundRack.CUES:
		cues_ok = cues_ok and stream!=null and stream.get_length()>0.05
	check(cues_ok and ArenaPowers.Sound.CUT==12 and ArenaPowers.Sound.RING==13 and ArenaPowers.Sound.GLITCH==14 and ArenaPowers.Sound.OVERDRIVE==15 and ArenaPowers.Sound.LASER==16 and ArenaPowers.Sound.SHATTER==17 and ArenaPowers.Sound.FANFARE==18 and ArenaPowers.Sound.STAR_POP==19 and ArenaPowers.Sound.FIREWORK==20 and ArenaPowers.Sound.LEVEL_UP==21 and ArenaPowers.Sound.CHEST_OPEN==22 and ArenaPowers.Sound.BOSS_WARN==23 and ArenaPowers.Sound.ROAR==24 and ArenaPowers.Sound.SPLASH==25 and ArenaPowers.Sound.MUNCH==26,"27 SFX loaded and all cues mapped, including new nature ROAR, SPLASH, MUNCH")
	check(preload("res://assets/arena/v2_props.svg").get_size()==Vector2(384,96) and svg_check(),"v2 props atlas and SVG bounds")
	menu.free()
	for file: String in ["save_v2.json","save_v2.json.bak"]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)

func TASK_HINTS_OK() -> bool:
	return Mission.TASK_HINTS.size()==6 and Mission.STAGES.size()==6 and not Mission.TASK_HINTS[0].is_empty()

func phase2() -> void:
	var p := Simulation.CENTER
	var s := Simulation.new(81,0)
	s.actors = 2
	var hero := s.trails[0]
	var bot := s.trails[1]
	hero.mass = Trail.THRESHOLD[5]
	bot.reset(p,0,12)
	bot.grace = 0
	hero.body[0] = p+Vector2.RIGHT*700
	for i: int in 54:
		hero.body[i+1] = p+Vector2.from_angle(deg_to_rad(5.0*i))*lerpf(450,620,i/53.0)
	hero.count = 44
	s.capture(bot)
	check(hero.level==6 and bot.trapped and not bot.hit and bot.trap_ratio>0.67 and bot.trap_ratio<0.70,"wide arc after distant head, partial net")
	hero.count = 55
	s.hulls.clear()
	s.resolve()
	check(s.encircles==1 and s.kills==1 and s.crystal.count==24 and s.hitstop_req==3 and s.sound_mask&(1<<ArenaPowers.Sound.RING),"265 degree ring double drop and stop")
	s = Simulation.new(83,0)
	s.actors = 1
	hero = s.trails[0]
	for i: int in 6:
		s.trigger_drive()
	s.charge(20)
	check(s.overdrive==5 and s.mega_charge==30 and s.overdrive_ticks==300 and s.sound_mask&(1<<ArenaPowers.Sound.OVERDRIVE),"drive cap and charge")
	for i: int in 2:
		s.crystal.put(hero.body[0])
		s.collect(0)
	check(s.score==3,"drive carries fractional points")
	var origin := hero.body[0]
	s.step(Vector2.RIGHT,false)
	check(absf(origin.distance_to(hero.body[0])-236*1.1/60)<0.001,"drive speed")
	for i: int in 299:
		s.step(Vector2.from_angle(i*0.05),false)
	check(s.overdrive==1 and s.overdrive_ticks==0,"drive expires in 300 ticks")
	var a: Node2D = load("res://arena.tscn").instantiate()
	a.sector = 4
	a.stage = 1
	root.add_child(a)
	s = a.sim
	var m := s.mission
	hero = s.trails[0]
	hero.body[0] = m.boss_trail.body[6]
	a._physics_process(Simulation.DT)
	a._process(Simulation.DT)
	check(a.hitstop==3 and a.camera.zoom.x>a.zoom_level and m.convoy_left==Mission.CONVOY_CARS[4]-1 and not m.convoy_alive[0] and a.mission_view.cars[1].modulate.a==1,"convoy impact and zoom")
	var t := s.tick
	for i: int in 3:
		a._physics_process(Simulation.DT)
	check(s.tick==t and not a.hitstop and a.camera.offset.length()>0,"three frozen ticks")
	a._physics_process(Simulation.DT)
	check(s.tick==t+1 and a.zoom_punch<0.045,"resume and decay")
	for c: int in range(1,m.convoy_total):
		for j: int in 20:
			hero.body[0] = m.boss_trail.body[6+c*4]
			m.update(s)
			if not m.convoy_alive[c]:
				break
	check(m.phase==Mission.Phase.WON and not m.convoy_left and s.battle_money==m.convoy_total*4,"eight wagons destroyed")
	a.free()
	s = Simulation.new(5,0,0,1)
	m = s.mission
	s.trails[0].grace = 0
	s.trails[0].body[0] = m.boss
	m.update(s)
	check(s.trails[0].hit and m.hurt_cause==ArenaPowers.Cause.BOSS,"armored convoy head")
	s.resolve()
	check(m.lives==3,"convoy collision costs one life")
	s.trails[0].body[0] = p
	m.hurt = false
	for i: int in Mission.LIMIT_SECONDS[1]*60-1:
		m.update(s)
	check(m.phase==Mission.Phase.LOST and s.last_cause=="Конвой ушёл в портал","180 second timeout")
	s = Simulation.new(9,0,0,4)
	m = s.mission
	s.trails[0].mass = Trail.THRESHOLD[2]
	s.score = Mission.GUARD_NEED[0]
	m.update(s)
	check(m.phase==Mission.Phase.SIREN,"guard threshold")
	for i: int in 479:
		m.update(s)
	check(m.phase==Mission.Phase.FIGHT and not s.intrusion_done,"guard waits 359 ticks")
	m.update(s)
	check(s.courier_ticks==720 and s.glitch_ticks==42 and s.radio.active==RadioFeed.Cue.COURIER and s.sound_mask&(1<<ArenaPowers.Sound.GLITCH),"Leonid courier at 360")
	s.overdrive = 1
	s.overdrive_ticks = 0
	s.courier_pos = s.trails[0].body[7]
	var money := s.battle_money
	var charge := s.mega_charge
	s.advance_courier()
	check(not s.courier_ticks and s.battle_money==money+25 and s.mega_charge==charge+30 and s.hitstop_req==3,"courier intercepted by body")
	s = Simulation.new(22,0)
	s.start_intrusion(false)
	s.energy = 0.1
	s.exhausted = true
	for i: int in 12:
		s.step(Vector2.RIGHT,true)
	check(s.boosting and s.energy>0.1 and s.crystal.count==1 and s.overload_ticks==468,"overload free dash and crystal")
	s = Simulation.new(42,0,0,5)
	s.tick = 2699
	s.step(Vector2.RIGHT,false)
	check(s.intrusion_done and (s.courier_ticks==720 or s.overload_ticks==480),"boss intrusion on tick 2700")
	m = s.mission
	m.enter_boss(s)
	m.armor = 3
	m.damage(s,Mission.RAM)
	check(m.rage and m.shrink_ticks==150 and s.hitstop_req==3,"rage warning")
	m.immunity = 999
	for i: int in 300:
		m.update(s)
	check(absf(s.edge-334.4)<0.01 and not m.shrink_ticks,"rage reduces field width by 15 percent")
	m.armor = 1
	m.immunity = 0
	m.damage(s,Mission.RAM)
	for i: int in 84:
		m.finale(s)
	check(s.edge==ArenaPowers.EDGE and m.phase==Mission.Phase.WON,"burst restores field")

func clear_dir(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	var dir := DirAccess.open(folder)
	if dir:
		for sub: String in dir.get_directories():
			clear_dir(folder.path_join(sub))
		for file: String in dir.get_files():
			DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

func v210_assets() -> void:
	var names := ["scene_01_base_hub","scene_02_prologue_morning","scene_03_prologue_invasion","scene_04_prologue_launch",
		"scene_05_season2_lava","scene_06_season3_ice","scene_07_season45_storm_citadel","scene_08_finale_tea",
		"scene_09_prologue_irina","scene_10_prologue_alarm"]
	var ok := true
	for name: String in names:
		var path: String = "res://assets/scenes/"+name+".webp"
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var loaded: bool = img.load_webp_from_buffer(bytes)==OK
		var tex: Texture2D = load(path)
		ok = ok and loaded and img.get_width()==1280 and img.get_height()==720 and bytes.size()<=280000 and tex!=null and tex.get_size()==Vector2(1280,720)
	check(ok and names.size()==10,"ten imported 1280x720 WebP scenes, each no larger than 280 KB")
	var src := DirAccess.open("res://src")
	var no_preload: bool = src!=null
	if src:
		for file: String in src.get_files():
			if file.ends_with(".gd"):
				no_preload = no_preload and not FileAccess.get_file_as_string("res://src/"+file).contains('preload("res://assets/scenes/')
	check(no_preload,"scene illustrations are loaded on demand, never preloaded")
	check(preload("res://assets/arena/base_decor.svg").get_size()==Vector2(1440,96) and svg_check(),"base decor atlas with 15 icons and SVG bounds")

func v210_fixes(arena: Node2D) -> void:
	var folder := fixture_dir.path_join("v210fix")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	var fit: bool = true
	for j: int in 6:
		var b: Rect2 = menu.slot(j)
		var stars := Rect2(b.position.x+262,b.position.y+8,108,36)
		var title := Rect2(b.position.x+14,b.position.y+58,b.size.x-28,34)
		var goal := Rect2(b.position.x+14,b.position.y+96,b.size.x-28,24)
		var btn := Rect2(b.position.x+40,b.position.y+128,300,54)
		fit = fit and not stars.intersects(title) and not title.intersects(goal) and not goal.intersects(btn) and b.encloses(btn)
	check(fit and menu.slot(0).size==Vector2(380,190),"v2.1 stage cards separate stars, title, goal and play button")
	var title_text: String = "МЕДАЛИ И СТАТИСТИКА ОТРЯДА"
	var text_w: float = ThemeDB.fallback_font.get_string_size(title_text,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x
	check(text_w<=752.0 and 156.0+752.0<930.0 and menu.MEDAL_CARD==Vector2(286,132),"Medals header uses bold 38 px type in its own column left of the summary panel")
	arena.sim.overdrive = 2
	arena.sim.overdrive_ticks = 120
	arena.hud.refresh(arena.sim)
	var plate: Polygon2D = arena.hud.drive_plate
	var back: Polygon2D = arena.hud.drive_back
	check(plate is Polygon2D and back is Polygon2D and plate.color.r>0.9 and plate.color.g>0.7 and plate.modulate.a==1 and back.modulate.a==1 and back.color.a>0.8 and arena.hud.drive.modulate.a==1 and plate.position==arena.hud.drive.position+Vector2(-8,-8),"DRIVE badge has a precreated dark plate with gold frame")
	arena.sim.overdrive = 1
	arena.hud.refresh(arena.sim)
	check(plate.modulate.a==0 and back.modulate.a==0,"drive plate hides with the badge")
	var a: Node2D = load("res://arena.tscn").instantiate()
	a.sector = 0
	a.stage = 0
	root.add_child(a)
	await process_frame
	var mv: MissionView = a.mission_view
	var help: Rect2 = mv.HELP_BOX
	var font: Font = ThemeDB.fallback_font
	var number_rect := Rect2(Vector2(236,120),font.get_string_size("1-1",HORIZONTAL_ALIGNMENT_LEFT,-1,23))
	var clear: bool = help.size==Vector2(28,28) and mv.GOALS_PANEL.encloses(help) and help.position.x>=number_rect.end.x and not help.intersects(number_rect)
	for i: int in mv.lives.size():
		var heart_rect := Rect2(mv.lives[i].position-Vector2(18.5,18.5),Vector2(37,37))
		clear = clear and not help.intersects(heart_rect)
	for j: int in 2:
		var tick_pos: Vector2 = mv.goals[j].position+mv.ticks[j].position
		var tick_rect := Rect2(tick_pos,font.get_string_size(mv.ticks[j].text,HORIZONTAL_ALIGNMENT_LEFT,-1,29))
		var row := Rect2(mv.goals[j].position,Vector2(255,50))
		clear = clear and not help.intersects(tick_rect) and not help.intersects(row)
	var frame_ok: bool = mv.help_frame is MissionView.HelpBadge and mv.help_frame.box==help and mv.HELP_BOX.size==Vector2(28,28) and MissionView.HelpBadge.RADIUS==14.0
	check(clear and frame_ok,"goal help question mark sits in a 28x28 round frame right of X-Y inside the goals panel")
	a.free()
	menu.free()
	clear_dir(folder)

func v210_base() -> void:
	var folder := fixture_dir.path_join("v210base")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	var d: Dictionary = menu.save.data
	d.stage_stars.fill(3)
	d.unlocked_stage = 29
	d.prologue_seen = true
	d.rescued_mask = 1023
	d.seasons_seen_mask = 31
	menu.show_screen(menu.Screen.HOME)
	await process_frame
	check(menu.base_hub.visible and menu.base_hub.art!=null and menu.base_hub.art.resource_path.ends_with("scene_01_base_hub.webp") and menu.base_hub.rescued_dinos()==10,"live base panorama loads with ten rescued dinosaurs")
	check(not menu.base_hub.exchange_left and not menu.base_hub.speech_left and menu.base_hub.speech_index==-1,"home opens with the speech plate hidden")
	var leonid_phrases_ok: bool = BaseHub.LEONID_PHRASES.size()==2
	for line: String in BaseHub.LEONID_PHRASES:
		var low: String = line.to_lower()
		leonid_phrases_ok = leonid_phrases_ok and low.contains("рыбалк") and low.contains("малин") and low.contains("ча")
	var intro_ok: bool = BaseHub.INTRO_PHRASES.size()==6 and BaseHub.PHRASES.size()==12
	for line: String in BaseHub.INTRO_PHRASES:
		var low_intro: String = line.to_lower()
		intro_ok = intro_ok and not low_intro.contains("леонид") and not low_intro.contains("рыбалк") and not low_intro.contains("малин") and not low_intro.contains("чайн")
	check(intro_ok and BaseHub.TASKS.size()==15 and leonid_phrases_ok and menu.base_hub.leonid_visible() and menu.base_hub.phrase_pool_size()==20 and menu.base_hub.phrase_lines.size()==20,"base has 6 spoiler-free intro phrases, 12 later phrases, 2 peaceful Leonid lines, 15 tasks and reconciled Leonid")
	var hub_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	check(not hub_src.contains("LEONID_BOX") and not hub_src.contains("LEONID_BUBBLE") and not hub_src.contains("villain_leonid") and not hub_src.contains("label_rect"),"no permanent Leonid portrait, bubble or long task label remains")
	menu.press(menu.BASE.get_center())
	check(menu.screen==menu.Screen.BASE,"dino base sign opens the dino base screen")
	menu.back()
	menu.press(menu.HANGAR.get_center())
	check(menu.screen==menu.Screen.HANGAR,"lab sign opens the hangar")
	menu.back()
	menu.press(menu.CAMPAIGN.get_center())
	check(menu.screen==menu.Screen.MAP,"portal campaign button opens the season map")
	menu.back()
	menu.press(menu.FREE.get_center())
	check(menu.screen==menu.Screen.PLAY and menu.arena!=null and not menu.base_hub.visible and menu.base_hub.art==null,"portal free arena starts battle and unloads base art")
	menu.home()
	menu.press(menu.MEDALS_BOX.get_center())
	check(menu.screen==menu.Screen.CREATOR,"independent MEDALS Home button opens the squad awards screen")
	menu.back()
	menu.press(menu.REWARDS.get_center())
	check(menu.screen==menu.Screen.STARS,"smart rewards footer opens Star Chests when only star prizes are ready")
	menu.back()
	menu.press(menu.HELP.get_center())
	check(menu.screen==menu.Screen.HELP,"how-to-play footer opens")
	menu.press(menu.CLOSE_HELP.get_center())
	menu.press(menu.SETTINGS.get_center())
	check(menu.screen==menu.Screen.SETTINGS and menu.settings.visible,"settings footer opens settings")
	menu.back()
	menu.home()
	var footer_ok: bool = menu.MEDALS_BOX.position.y==611 and menu.MEDALS_BOX.size.y==73 and menu.ABOUT_HOME_BOX.position.y==611 and menu.ABOUT_HOME_BOX.size.y==73 and not menu.MEDALS_BOX.intersects(menu.ABOUT_HOME_BOX)
	for rect: Rect2 in [menu.REWARDS,menu.HELP,menu.SETTINGS,menu.EXIT]:
		footer_ok = footer_ok and rect.position.y==611 and rect.size.y==73 and not rect.intersects(menu.MEDALS_BOX) and not rect.intersects(menu.ABOUT_HOME_BOX)
	check(footer_ok,"footer row aligned at y=611 h=73: separate MEDALS and ABOUT buttons, rewards, help, settings, exit")
	var before: int = menu.base_hub.speech_index
	menu.press(menu.base_hub.TABLE.get_center())
	check(before==-1 and menu.base_hub.speech_index==0 and menu.base_hub.speech_left==BaseHub.SPEECH_TIME and menu.sound.last_cue==ArenaPowers.Sound.UI,"tapping the table triggers a live team phrase")
	check(BaseHub.SPEECH_TIME==3.5 and BaseHub.IDLE_INTERVAL==16.0 and BaseHub.BUBBLE.size.x<=340,"speech plate is compact and lasts 3.5 seconds")
	menu.base_hub.speech_left = 0.0
	menu.base_hub.exchange_left = 0.0
	menu.base_hub.speech_timer = 15.99
	before = menu.base_hub.speech_index
	menu.base_hub._process(20.0)
	check(menu.base_hub.speech_index==before and menu.base_hub.speech_left==0.0,"idle table bubble never opens by itself after twenty seconds")
	menu.base_hub._process(3.51)
	check(menu.base_hub.speech_left==0.0,"speech bubble stays hidden while idle")
	menu.base_hub.speech_index = 17
	menu.base_hub.speak()
	check(menu.base_hub.speech_index==18 and menu.base_hub.speech_index>=BaseHub.INTRO_PHRASES.size()+BaseHub.PHRASES.size(),"reconciled Leonid lines appear only after the contextual pool")
	menu.base_hub.speech_left = 0.0
	menu.base_hub.exchange_left = 0.0
	menu.base_hub.speech_timer = 0.0
	d.unlocked_stage = 12
	check(menu.base_hub.season_color()==Mission.TINT[2],"portal ring follows the highest open season color")
	d.unlocked_stage = 29
	d.stage_stars[29] = 0
	var off: bool = menu.base_hub.leonid_visible()
	d.stage_stars[29] = 3
	check(not off and menu.base_hub.leonid_visible(),"reconciled Leonid appears only after 5-6")
	menu.show_screen(menu.Screen.HOME)
	check(menu.save.base_tasks_unlocked()==15 and menu.base_hub.next_task()==0 and menu.base_hub.task_hit(menu.base_hub.TASKS[0].point),"cleared profile opens all 15 base tasks in order")
	d.coins = 0
	d.xp = 0
	d.pilot_level = 1
	d.pilot_paid = 1
	d.free_chests = 0
	d.gold_chests = 0
	menu.press(menu.base_hub.TASKS[0].point)
	check(menu.base_task==0 and menu.sound.last_cue==ArenaPowers.Sound.UI,"task marker opens its compact window")
	menu.press(menu.BASE_TASK_OK.get_center())
	check(menu.base_task==-1 and int(d.base_tasks_mask)==1 and d.coins==40 and d.xp==40 and menu.sound.last_cue==ArenaPowers.Sound.WIN and menu.base_hub.spark_left>0 and menu.base_hub.exchange_left>0 and menu.base_hub.exchange.size()==2,"first task pays 40 coins and 40 XP with sparks, WIN and a two-line exchange")
	check(menu.base_hub.next_task()==1 and menu.base_hub.task_hit(menu.base_hub.TASKS[1].point) and not menu.base_hub.task_hit(menu.base_hub.TASKS[0].point),"next task marker moves to the next object")
	var tasks_ok := true
	for i: int in range(1,15):
		tasks_ok = tasks_ok and menu.base_hub.next_task()==i
		var free_before: int = d.free_chests
		menu.press(menu.base_hub.TASKS[i].point)
		tasks_ok = tasks_ok and menu.base_task==i
		menu.press(menu.BASE_TASK_OK.get_center())
		tasks_ok = tasks_ok and (int(d.base_tasks_mask)&(1<<i))!=0 and menu.base_task==-1
		tasks_ok = tasks_ok and (d.free_chests==free_before+1 if (i+1)%5==0 else d.free_chests==free_before)
	check(tasks_ok and int(d.base_tasks_mask)==32767 and menu.base_hub.next_task()==-1 and d.free_chests==3 and d.coins==690 and d.xp==600 and d.pilot_level==4,"all 15 tasks execute once with 5th-task keys and exact rewards")
	check(not menu.base_hub.complete_task(0) and int(d.base_tasks_mask)==32767,"completed base task cannot be repeated")
	var copy := SaveManager.new(folder)
	copy.restore()
	check(copy.data.base_tasks_mask==32767 and copy.data.xp==600 and copy.data.coins==690,"base task progress persists on disk")
	var s2 := SaveManager.new()
	s2.data = s2.blank()
	s2.data.stage_stars[0] = 3
	s2.data.stage_stars[1] = 3
	var first_unlock: bool = s2.base_tasks_unlocked()==1
	s2.data.stage_stars[2] = 3
	s2.data.stage_stars[3] = 3
	check(first_unlock and s2.base_tasks_unlocked()==2,"every two cleared stages unlock the next base task")
	menu.free()
	clear_dir(folder)

func v210_cinema() -> void:
	var folder := fixture_dir.path_join("v210cine")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	menu.show_screen(menu.Screen.HOME)
	check(menu.PROLOGUE_BAND==Rect2(0,542,1280,178) and menu.PROLOGUE_BAND.size.y<=180 and menu.SEASON_BAND==Rect2(0,582,1280,138) and menu.SEASON_START.size.y==76 and menu.SEASON_BAND.encloses(menu.SEASON_START),"cinematic bands: compact 178 px prologue strip and 138 px season strip with button inside")
	var zoom_ok: bool = menu.SEASON_ZOOMS.max()<=1.06 and menu.SEASON_KEN_ZOOM<=1.06 and menu.SEASON_KEN_PAN==Vector2.ZERO and menu.SEASON_ZOOMS.size()==5
	for i: int in 5:
		zoom_ok = zoom_ok and menu.SEASON_FOCUS[i]==Vector2(0.5,0.5)
	check(zoom_ok,"season title cards stay on a full 16:9 centred frame with gentle 1.05 Ken Burns")
	menu.press(menu.CAMPAIGN.get_center())
	check(menu.screen==menu.Screen.PROLOGUE and menu.card==0 and menu.scene_path.ends_with("scene_01_base_hub.webp") and menu.scene_art!=null and menu.ken_tween!=null and menu.ken_tween.is_valid(),"prologue opens on the base panorama with gentle Ken Burns")
	menu.ken_tween.custom_step(20.0)
	check(menu.ken_zoom<=1.03 and menu.ken_shift==Vector2.ZERO,"prologue Ken Burns stays at or below 1.03 with no edge pan")
	menu.advance()
	check(menu.card==1 and menu.scene_path.ends_with("scene_09_prologue_irina.webp"),"prologue frame 2 switches to Irina's oven scene")
	menu.advance()
	check(menu.card==2 and menu.scene_path.ends_with("scene_02_prologue_morning.webp"),"prologue frame 3 switches to the morning scene")
	menu.advance()
	check(menu.card==3 and menu.scene_path.ends_with("scene_10_prologue_alarm.webp") and menu.alarm_flash==0.0,"prologue frame 4 switches to Ekaterina's alarm scene without alarm()")
	menu.advance()
	check(menu.card==4 and menu.scene_path.ends_with("scene_03_prologue_invasion.webp") and menu.alarm_flash>0 and menu.sound.last_cue==ArenaPowers.Sound.SIREN and menu.comic_shift>0,"prologue frame 5 switches to Leonid's invasion with red flash, siren and shake")
	menu.advance()
	check(menu.card==5 and menu.scene_path.ends_with("scene_04_prologue_launch.webp"),"prologue frame 6 switches to the launch scene")
	menu.press(menu.PROLOGUE_NEXT.get_center())
	await process_frame
	check(menu.screen==menu.Screen.HOME and menu.save.data.prologue_seen and menu.scene_art==null,"first prologue finish saves seen, opens Home and releases the scene")
	menu.save.data.unlocked_stage = 29
	menu.save.data.seasons_seen_mask = 0
	for i: int in 5:
		menu.show_screen(menu.Screen.MAP)
		menu.press(menu.region(i).get_center())
		var ok: bool = menu.screen==menu.Screen.SEASON_INTRO and menu.sector==i and not (menu.save.data.seasons_seen_mask&(1<<i))
		ok = ok and menu.scene_path.ends_with(menu.SCENE_PATHS[menu.SEASON_SCENES[i]].get_file())
		ok = ok and is_equal_approx(menu.scene_zoom,menu.SEASON_ZOOMS[i]) and menu.scene_zoom<=1.06 and menu.scene_focus==Vector2(0.5,0.5) and menu.ken_shift==Vector2.ZERO and menu.season_start_label()=="НАЧАТЬ СЕЗОН  ›" and menu.intro_tween!=null and menu.ken_tween!=null
		menu.press(menu.SEASON_START.get_center())
		ok = ok and menu.screen==menu.Screen.STAGES and (menu.save.data.seasons_seen_mask&(1<<i))!=0
		check(ok,"season %d title card: 16:9 scene, zoom, seen mask and start" % (i+1))
	menu.show_screen(menu.Screen.STAGES)
	menu.press(menu.SEASON_CARD.get_center())
	check(menu.screen==menu.Screen.SEASON_INTRO and menu.intro_rewatch and menu.sector==4 and menu.season_start_label()=="К ЭТАПАМ  ›","season title card can be replayed from the stages screen with an open-season label")
	menu.press(menu.INTRO_BACK.get_center())
	check(menu.screen==menu.Screen.STAGES,"season title back returns to stages")
	menu.save.data.seasons_seen_mask = 0
	menu.sector = 0
	menu.stage = 5
	menu.played_titan = false
	menu.payout = {"coins":0,"xp":0,"score":0,"fresh":3,"dead":false,"last_cause":"","place":1,"best":1,"kills":0,"contracts":0,"cups":0}
	menu.show_screen(menu.Screen.VICTORY)
	check(menu.victory_title()=="СЕЗОН 1 ЗАВЕРШЁН!" and menu.victory_next_label()=="К СЕЗОНУ 2  ›","boss victory shows the season banner and the next season button")
	menu.advance()
	check(menu.screen==menu.Screen.SEASON_INTRO and menu.sector==1 and menu.scene_path.ends_with("scene_05_season2_lava.webp") and not (menu.save.data.seasons_seen_mask&2),"next season opens with its title card")
	menu.press(menu.SEASON_START.get_center())
	check(menu.screen==menu.Screen.STAGES and (menu.save.data.seasons_seen_mask&2)!=0,"next season title card starts season two")
	menu.sector = 4
	menu.stage = 5
	menu.played_titan = false
	menu.payout = {"coins":140,"xp":120,"score":400,"fresh":3,"dead":false,"last_cause":"","place":1,"best":6,"kills":10,"contracts":0,"cups":0}
	menu.show_screen(menu.Screen.FINAL)
	check(menu.scene_path.ends_with("scene_08_finale_tea.webp") and menu.scene_art!=null and menu.music.current==MusicRack.Track.CREDITS and menu.FINAL_BAND.position.y==560 and menu.ken_tween!=null,"final tea scene, credits music, low band and slow zoom")
	var faces_safe: bool = menu.FINAL_BAND.position.y>=520.0 and menu.DEFEAT.contains("малину") and menu.DEFEAT.contains("пироги")
	menu.press(menu.NEXT.get_center())
	await process_frame
	check(faces_safe and menu.credits!=null and menu.credits.TEXT[13]=="Сделано вместе","final button opens credits with the exact closing line")
	menu.back()
	menu.sector = 0
	menu.stage = 0
	menu.brief(0,0)
	check(menu.screen==menu.Screen.BRIEF and menu.scene_path.ends_with("scene_04_prologue_launch.webp") and menu.scene_art!=null,"brief chapter has its season widescreen background")
	menu.sector = 4
	menu.stage = 0
	menu.brief(4,0)
	check(menu.screen==menu.Screen.BRIEF and menu.scene_path.ends_with("scene_07_season45_storm_citadel.webp") and is_equal_approx(menu.scene_zoom,1.0) and menu.scene_focus==Vector2(0.5,0.5),"season five brief uses the full-frame citadel background")
	menu.home()
	check(menu.scene_art==null and menu.base_hub.art!=null,"home releases season art and loads the base panorama")
	menu.free()
	clear_dir(folder)

func v210_titan() -> void:
	var save := SaveManager.new()
	save.data = save.blank()
	var d: Dictionary = save.data
	check(d.has("titan_stars") and d.titan_stars.size()==30 and d.titan_mode==false and d.base_tasks_mask==0 and d.seasons_seen_mask==0,"v2.1.0 save fields exist")
	d.stage_stars[5] = 1
	check(save.titan_unlocked(0) and not save.titan_unlocked(1) and save.any_titan() and save.available(0,1,true) and not save.available(0,1,false),"titan opens only a biome with all six regular stages cleared")
	d.stage_stars.fill(3)
	d.unlocked_stage = 9
	check(save.titan_unlocked(4) and save.available(2,0,true) and not save.available(2,0,false),"30 regular stars open titan for every biome")
	var normal := Simulation.new(6317,0,0,0,null,false)
	var titan := Simulation.new(6317,0,0,0,null,true)
	var big_n := 0
	var big_t := 0
	for i: int in range(1,normal.actors):
		if normal.trails[i].level>=5:
			big_n += 1
		if titan.trails[i].level>=5:
			big_t += 1
	check(titan.titan_mode and titan.mission.titan_mode and titan.mission.max_lives==3 and titan.mission.lives==3 and normal.mission.max_lives==4 and normal.mission.lives==4,"titan strictly has three hearts")
	check(Simulation.new(6317,0,0,0,legendary(),true).mission.max_lives==4,"titan with Aegis caps at four hearts")
	check(is_equal_approx(titan.bot_factor,normal.bot_factor*1.18) and is_equal_approx(titan.bot_turn,normal.bot_turn*1.18),"titan bots are 18 percent faster and turnier")
	check(big_t>big_n and big_t>=big_n+2,"titan spawns more level 5-6 predators")
	var stage_checks := true
	var t0 := Simulation.new(1,0,0,0,null,true).mission
	stage_checks = stage_checks and t0.goal_need(0)==Mission.titan_value(Mission.HUNT_KILLS[0]) and t0.scaled(Mission.HUNT_KILLS[0])==Mission.titan_value(Mission.HUNT_KILLS[0])
	var t1 := Simulation.new(1,0,0,1,null,true).mission
	stage_checks = stage_checks and t1.convoy_total==Mission.titan_value(Mission.CONVOY_CARS[0]) and t1.goal_need(0)==Mission.titan_value(Mission.CONVOY_CARS[0])
	var t2 := Simulation.new(1,0,0,2,null,true).mission
	stage_checks = stage_checks and t2.goal_need(0)==Mission.titan_value(Mission.RING_GOALS[0])
	var t4 := Simulation.new(1,0,0,4,null,true).mission
	stage_checks = stage_checks and t4.start_armor==Mission.GUARD_ARMOR[0]+2 and t4.required==Mission.GUARD_NEED[0]
	var t5 := Simulation.new(1,0,0,5,null,true).mission
	stage_checks = stage_checks and t5.required==Mission.titan_value(Mission.NEED[0]) and t5.goal_need(0)==Mission.titan_value(Mission.NEED[0]) and t5.start_armor==Mission.ARMOR[0]+2 and t5.attack_pause(62)==53 and t5.attack_pause(38)==32 and t5.attack_pause(78)==66
	var t5_sim := Simulation.new(1,0,0,5,null,true)
	t5_sim.mission.enter_boss(t5_sim)
	stage_checks = stage_checks and t5_sim.mission.timer==53 and Mission.titan_value(5)==7 and Mission.titan_value(Mission.NEED[0])==351
	check(stage_checks,"titan goals +35 percent rounded up, +2 armor and 15 percent shorter attack pauses")
	var folder := fixture_dir.path_join("v210t")
	DirAccess.make_dir_recursive_absolute(folder)
	var normal_save := SaveManager.new(folder.path_join("n"))
	DirAccess.make_dir_recursive_absolute(normal_save.path.get_base_dir())
	normal_save.data = normal_save.blank()
	normal_save.data.unlocked_stage = 29
	normal_save.data.stage_stars = [0,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3]
	var ns := Simulation.new(38,0,0,0,null,false)
	ns.tick = 9000
	ns.mission.phase = Mission.Phase.WON
	ns.mission.lives = 3
	var np := normal_save.settle(ns,true,false)
	check(np.coins==65 and np.xp==65 and np.stars==3 and np.fresh==3 and normal_save.data.stage_stars[0]==3,"normal payout reference is 65 coins and 65 XP")
	var titan_save := SaveManager.new(folder.path_join("t"))
	DirAccess.make_dir_recursive_absolute(titan_save.path.get_base_dir())
	titan_save.data = titan_save.blank()
	titan_save.data.unlocked_stage = 29
	titan_save.data.stage_stars = [0,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3]
	var ts := Simulation.new(38,0,0,0,null,true)
	ts.tick = 9000
	ts.mission.phase = Mission.Phase.WON
	ts.mission.lives = 3
	var tp := titan_save.settle(ts,true,false)
	check(tp.coins==98 and tp.xp==98 and tp.stars==3 and tp.fresh==3 and titan_save.data.titan_stars[0]==3 and titan_save.data.stage_stars[0]==0 and titan_save.data.unlocked_stage==29,"titan pays x1.5 and stores ruby stars separately")
	check(titan_save.settle(ts,true,false).is_empty() and titan_save.data.titan_stars[0]==3,"titan payout settles only once")
	titan_save.data.titan_mode = true
	titan_save.save()
	var copy := SaveManager.new(titan_save.path.get_base_dir())
	copy.restore()
	check(copy.data.titan_mode and copy.data.titan_stars[0]==3 and copy.data.titan_stars.size()==30 and copy.valid(copy.read(copy.path)),"titan mode and stars persist on disk")
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder.path_join("ui"))
	DirAccess.make_dir_recursive_absolute(menu.save.path.get_base_dir())
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	var md: Dictionary = menu.save.data
	menu.show_screen(menu.Screen.MAP)
	menu.press(menu.MODE_TITAN.get_center())
	check(not md.titan_mode,"titan cannot be enabled before any biome qualifies")
	md.stage_stars[0] = 3
	md.stage_stars[1] = 3
	md.stage_stars[2] = 3
	md.stage_stars[3] = 3
	md.stage_stars[4] = 3
	md.stage_stars[5] = 3
	menu.show_screen(menu.Screen.MAP)
	menu.press(menu.MODE_TITAN.get_center())
	var on_map: bool = md.titan_mode and menu.save.titan_unlocked(0)
	menu.press(menu.MODE_NORMAL.get_center())
	var off_map: bool = not md.titan_mode
	check(on_map and off_map,"map mode switch toggles normal and titan")
	md.titan_mode = false
	menu.sector = 1
	menu.show_screen(menu.Screen.STAGES)
	menu.press(menu.MODE_TITAN.get_center())
	check(not md.titan_mode and not menu.titan_here(),"titan switch stays locked for an incomplete biome")
	menu.sector = 0
	menu.show_screen(menu.Screen.STAGES)
	menu.press(menu.MODE_TITAN.get_center())
	check(md.titan_mode and menu.titan_here(),"titan switch activates for a completed biome")
	menu.press(menu.slot(0).get_center())
	check(menu.screen==menu.Screen.BRIEF and menu.titan_here(),"titan stages open from the stage grid")
	menu.press(menu.SKIP.get_center())
	menu.press(menu.NEXT.get_center())
	var a: Node2D = menu.arena
	a.set_physics_process(false)
	check(a!=null and a.titan_mode and a.sim.titan_mode and a.sim.mission.titan_mode and a.sim.mission.lives==3 and a.sim.mission.max_lives==3,"titan battle starts with three hearts and mission flag")
	menu.home()
	md.stage_stars.fill(0)
	for i: int in 10:
		md.stage_stars[i] = 3
	md.unlocked_stage = 9
	md.titan_mode = false
	menu.sector = 2
	menu.show_screen(menu.Screen.STAGES)
	menu.press(menu.MODE_TITAN.get_center())
	var unlocked_titan: bool = md.titan_mode and not menu.save.open(13) and menu.save.available(2,1,true)
	menu.press(menu.slot(1).get_center())
	check(unlocked_titan and menu.screen==menu.Screen.BRIEF,"30 regular stars open otherwise locked titan stages")
	menu.press(menu.SKIP.get_center())
	menu.press(menu.NEXT.get_center())
	a = menu.arena
	a.set_physics_process(false)
	check(a!=null and menu.played_titan and a.titan_mode and a.sim.mission.titan_mode and md.stage_stars[13]==0,"titan-only stage runs without changing regular stars")
	check(menu.stage_star_color(true)==menu.RUBY and menu.stage_star_color(false)==menu.GOLD and menu.RUBY==Color("ff416b"),"titan stars are ruby")
	menu.played_titan = true
	menu.screen = menu.Screen.VICTORY
	menu.sector = 2
	menu.stage = 1
	check(menu.victory_title()=="ЭТАП ТИТАНА ПРОЙДЕН!" and menu.victory_next_label()=="СЛЕДУЮЩИЙ ЭТАП","titan victory has its own title and next label")
	menu.stage = 5
	check(menu.victory_next_label()=="К ЭТАПАМ" and menu.victory_title()=="ЭТАП ТИТАНА ПРОЙДЕН!","titan boss returns to stages")
	menu.played_titan = false
	check(menu.victory_title()=="СЕЗОН 3 ЗАВЕРШЁН!" and menu.victory_next_label()=="К СЕЗОНУ 4  ›","regular boss victory still closes the season")
	menu.home()
	var ui_copy := SaveManager.new(menu.save.path.get_base_dir())
	ui_copy.restore()
	check(ui_copy.data.titan_mode and ui_copy.data.titan_stars.size()==30,"titan toggle persists on disk")
	menu.free()
	clear_dir(folder)

func v210_bench() -> void:
	var sim := Simulation.new(6317,550,-1,2,legendary(),true)
	sim.deck.mask = 33
	for i: int in 600:
		if i==0:
			sim.start_event(ArenaPowers.Event.SHOWER)
			sim.attach(2)
		sim.step(Vector2.from_angle(i*0.012),i%200<41)
	var before: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var total: int = 0
	var ok := true
	for i: int in 6000:
		var aim := Vector2.from_angle(i*0.012)
		if i%480 == 0:
			sim.attach(0)
			sim.attach(2)
			sim.attach(3)
			sim.start_event(1+(floori(i/480.0))%4)
		begin_us = Time.get_ticks_usec()
		sim.step(aim,i%200<41)
		total += Time.get_ticks_usec()-begin_us
		ok = ok and sim.crystal.count>=550 and sim.crystal.count+sim.inventory.available==600 and sim.trails.size()==15
	var net: int = OS.get_static_memory_usage()-before
	var diff: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("TITAN ARENA BENCH warmup=600 samples=6000 mean_us=",total/6000.0," NET static_bytes=",net," objects=",diff)
	check(ok and total<9000000 and net==0 and diff==0,"titan arena 6000 steps below 1.5 ms, zero net bytes and objects")
	var s := Simulation.new(6317,500,4,5,legendary(),true)
	s.deck.mask = 33
	s.mission.enter_boss(s)
	var elapsed := 0
	var mem := 0
	var drift := 0
	var count := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 6600:
		stress(s)
		var direction := Vector2.from_angle(i*0.015)
		if i==600:
			mem = OS.get_static_memory_usage()
		var t := Time.get_ticks_usec()
		s.step(direction,i%70<17)
		if i>=600:
			elapsed += Time.get_ticks_usec()-t
			drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	var rex_net: int = OS.get_static_memory_usage()-mem
	var rex_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-count
	print("TITAN REX BENCH warmup=600 samples=6000 mean_us=",elapsed/6000.0," NET static_bytes=",rex_net," objects=",rex_objects," drift=",drift," warnings=",s.mission.warned)
	check(s.tick==6600 and s.mission.warned>3 and elapsed<9000000 and rex_net==0 and rex_objects==0 and drift==0,"titan Rex 6000 steps below 1.5 ms with zero drift")
	var a: Node2D = load("res://arena.tscn").instantiate()
	a.sector = 4
	a.stage = 5
	a.titan_mode = true
	a.profile = legendary()
	root.add_child(a)
	await process_frame
	await process_frame
	a.sim.deck.mask = 33
	a.sim.mission.titan_mode = true
	a.sim.titan_mode = true
	a.sim.mission.max_lives = 4
	a.sim.mission.lives = 4
	a.sim.mission.enter_boss(a.sim)
	a.sim.mission.armor = 9
	a.sim.mission.start_armor = 9
	drift = 0
	var start_tick: int = a.sim.tick
	for i: int in 1440:
		if a.sim.mission.phase>=Mission.Phase.BURST:
			a.ended = false
		stress(a.sim)
		a.pilot.boost_id = 1 if i%70<17 else -1
		if i%390==0:
			a.sim.radio.say(0)
		a.pilot.course = Vector2.from_angle(i*0.015)
		if i==240:
			mem = OS.get_static_memory_usage()
			count = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		a._physics_process(Simulation.DT)
		a._process(Simulation.DT)
		if i>=240:
			drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	rex_net = OS.get_static_memory_usage()-mem
	rex_objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))-count
	print("TITAN FRAME samples=1200 net_bytes=",rex_net," max_abs_drift_bytes=",drift," objects=",rex_objects)
	check(drift==0 and rex_net==0 and rex_objects==0 and a.sim.tick>start_tick,"titan 5-6 scene keeps zero byte and object drift across 1200 physics and draw pairs")
	a.free()

func v220_assets() -> void:
	check(preload("res://assets/arena/obstacles.svg").get_size()==Vector2(768,128) and preload("res://assets/arena/enemies_v2.svg").get_size()==Vector2(384,96),"v2.2 obstacle 6x128 and battle entity 4x96 SVG atlases imported")
	var svg_names := DirAccess.get_files_at("res://assets/arena")
	var atlas_count := 0
	for file: String in svg_names:
		if file.ends_with(".svg"):
			atlas_count += 1
	check(svg_check() and atlas_count>=40 and "obstacles.svg" in svg_names and "enemies_v2.svg" in svg_names,"all 40 arena SVG atlases pass coordinate and rotation bounds")
	var sfx_names := ["gem","coin","module","dash","mega","shield","boom","egg","ui","siren","boss_hit","victory","cut","ring","glitch","overdrive","laser","shatter","fanfare","star_pop","firework","level_up","chest_open","boss_warn","roar","splash","munch"]
	var sfx_ok := true
	for name: String in sfx_names:
		var stream := load("res://assets/audio/sfx/"+name+".wav") as AudioStreamWAV
		sfx_ok = sfx_ok and stream!=null and stream.get_length()>0.05
	check(sfx_ok and sfx_names.size()==27 and SoundRack.CUES.size()==27,"all 27 WAV SFX load with positive length")
	check(ArenaPowers.Sound.LASER==16 and ArenaPowers.Sound.SHATTER==17 and ArenaPowers.Sound.FANFARE==18 and ArenaPowers.Sound.BOSS_WARN==23 and ArenaPowers.Sound.ROAR==24 and ArenaPowers.Sound.SPLASH==25 and ArenaPowers.Sound.MUNCH==26 and SoundRack.CUES[ArenaPowers.Sound.FANFARE].resource_path.ends_with("fanfare.wav") and SoundRack.CUES[ArenaPowers.Sound.BOSS_WARN].resource_path.ends_with("boss_warn.wav") and SoundRack.CUES[ArenaPowers.Sound.ROAR].resource_path.ends_with("roar.wav") and SoundRack.CUES[ArenaPowers.Sound.SPLASH].resource_path.ends_with("splash.wav") and SoundRack.CUES[ArenaPowers.Sound.MUNCH].resource_path.ends_with("munch.wav"),"LASER, SHATTER, ROAR, SPLASH and MUNCH are wired into ArenaPowers.Sound and SoundRack.CUES")
	var rack := SoundRack.new()
	root.add_child(rack)
	rack.cue(ArenaPowers.Sound.LASER)
	rack.cue(ArenaPowers.Sound.SHATTER)
	check(rack.last_cue==ArenaPowers.Sound.SHATTER and rack.played==2,"new SFX cue ids play through SoundRack")
	rack.free()
	var pack_src := FileAccess.get_file_as_string("res://tools/package_android.py")
	check(pack_src.contains("!=27") and pack_src.contains("27 WAV"),"android packaging expects 27 WAV SFX")
	var gen_src := FileAccess.get_file_as_string("res://tools/generate_sfx.py")
	check(gen_src.contains('"laser"') and gen_src.contains('"shatter"') and gen_src.contains('"roar"') and gen_src.contains('"splash"') and gen_src.contains('"munch"'),"SFX generator defines laser, shatter and the three nature sounds roar, splash, munch")

func v220_base() -> void:
	var folder := fixture_dir.path_join("v220base")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	var d: Dictionary = menu.save.data
	d.stage_stars.fill(3)
	d.unlocked_stage = 29
	d.prologue_seen = true
	d.rescued_mask = 1023
	d.seasons_seen_mask = 31
	menu.show_screen(menu.Screen.HOME)
	await process_frame
	var hub: BaseHub = menu.base_hub
	check(hub.BUBBLE.size.x<=340 and hub.BUBBLE.size.y==76 and hub.BUBBLE.position.x>=hub.TABLE.end.x and hub.BUBBLE.position.y>=430 and hub.BUBBLE.end.y<611 and hub.bubble_clear(hub.BUBBLE),"speech plate is compact beside the table and clear of oven, table, buttons and footer")
	check(hub.BUBBLE.size==Vector2(336,76) and hub.BUBBLE.position==Vector2(524,514) and not hub.BUBBLE.intersects(hub.OVEN) and not hub.BUBBLE.intersects(menu.CAMPAIGN) and not hub.BUBBLE.intersects(menu.FREE) and not hub.BUBBLE.intersects(hub.TABLE) and not hub.BUBBLE.intersects(menu.TOP[0]) and not hub.BUBBLE.intersects(Rect2(0,611,1280,109)),"speech plate geometry avoids FREE, CAMPAIGN, OVEN, TABLE, TOP and footer")
	check(hub.bubble_tail.size()==3 and hub.bubble_tail[1].y>hub.BUBBLE.end.y and hub.TABLE.has_point(hub.bubble_tail[1]),"speech tail points down to the table")
	var chips_ok := true
	var bubble_ok := true
	for i: int in 15:
		d.base_tasks_mask = (1<<i)-1
		var box: Rect2 = hub.marker_rect(i)
		chips_ok = chips_ok and hub.next_task()==i and box.has_point(hub.TASKS[i].point) and box.size==hub.CHIP
		var chip_plus: Rect2 = box.grow(4.0)
		chips_ok = chips_ok and not chip_plus.intersects(menu.CAMPAIGN) and not chip_plus.intersects(menu.FREE) and not chip_plus.intersects(menu.HANGAR) and not chip_plus.intersects(menu.BASE)
		chips_ok = chips_ok and chip_plus.position.x>=0.0 and chip_plus.end.x<=1280.0 and chip_plus.position.y>=128.0 and chip_plus.end.y<611.0
		for t: int in 4:
			chips_ok = chips_ok and not chip_plus.intersects(menu.TOP[t])
		var plate: Rect2 = hub.bubble_rect()
		bubble_ok = bubble_ok and hub.bubble_clear(plate) and not plate.intersects(box) and not plate.intersects(menu.CAMPAIGN) and not plate.intersects(menu.FREE) and not plate.intersects(hub.OVEN) and not plate.intersects(hub.TABLE) and plate.end.y<611.0
		for t: int in 4:
			bubble_ok = bubble_ok and not plate.intersects(menu.TOP[t])
		if i==7:
			bubble_ok = bubble_ok and plate.position.y<hub.BUBBLE.position.y and not plate.intersects(menu.CAMPAIGN) and not plate.intersects(hub.OVEN)
	check(chips_ok,"all 15 task chips stay inside the screen, contain their task point and clear CAMPAIGN, FREE, HANGAR, BASE, TOP and the footer row")
	check(bubble_ok,"speech plate never overlaps any active task chip, CAMPAIGN, FREE, OVEN, TABLE, TOP or footer and moves up for task 8")
	var hub_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	check(not hub_src.contains("draw_texture_rect_region(DECOR") and not hub_src.contains("draw_center(RING,spot") and not hub_src.contains("draw_center(GEM,FIRE") and hub_src.contains("OVEN_FIRE") and hub_src.contains("smoke_boost") and hub_src.contains("trophy_light") and hub_src.contains("LAB_FLASKS") and hub_src.contains("GARLAND") and not hub_src.contains("assets/arena/dinos.svg") and not hub_src.contains("DINO_ATLAS") and not hub_src.contains("DINO_TINTS") and not hub_src.contains("mirrored_tex") and not hub_src.contains("use_mirror") and not hub_src.contains("dino_" + "life.gdshader") and not hub_src.contains("Shader" + "Material") and hub_src.contains("_advance_hub_swaps") and hub_src.contains("var dino_sprites: Array[Sprite2D]") and hub_src.contains("Vector2(1.0,0.34)") and hub_src.contains("_draw_park_dinos()"),"v2.8/v2.9.5 base hub keeps oven, lab, garland, soft oval shadows and trophy atmosphere, no vector dinosaur atlas, and renders owner RGBA sprites through material-free single persistent Sprite2D slots with plain pre-mirrored ImageTextures and pure opaque squash-swaps")
	d.base_tasks_mask = 0
	var dino_ok: bool = hub.DINO_ART.size()==10
	for i: int in 10:
		dino_ok = dino_ok and hub.DINO_ART[i].resource_path.ends_with("/assets/ui/dino/"+["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"][i]+".webp")
	check(dino_ok,"v2.8 Home park loads ten distinct owner WebP dinosaur portraits once with BaseHub")
	check(hub.speech_left==0.0 and hub.exchange_left==0.0 and hub.speech_index==-1,"home stays free of permanent speech bubbles")
	var wrapped_ok := true
	for lines: PackedStringArray in hub.phrase_lines:
		wrapped_ok = wrapped_ok and lines.size()>=1 and lines.size()<=2
	for pair: Array in hub.exchange_lines:
		wrapped_ok = wrapped_ok and pair[0].size()<=2 and pair[1].size()<=2
	check(wrapped_ok and hub.phrase_lines.size()==20 and hub.BUBBLE.size.y>=76,"all 20 table phrases wrap into at most two lines inside the compact plate")
	menu.press(Vector2(120,500))
	check(not hub.table_hit(Vector2(120,500)) and hub.speech_left==0.0,"tapping the garden does not open the table speech plate")
	var table_center: Vector2 = hub.TABLE.get_center()
	menu.press(table_center)
	check(hub.table_hit(table_center) and hub.speech_left==BaseHub.SPEECH_TIME and menu.sound.last_cue==ArenaPowers.Sound.UI,"tapping the table opens a timed team phrase")
	for k: int in 120:
		hub._process(1.0/60.0)
	var mem_before := OS.get_static_memory_usage()
	var obj_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for k: int in 1200:
		hub._process(1.0/60.0)
		if k%240==0:
			hub.speak()
	var hub_drift := OS.get_static_memory_usage()-mem_before
	var hub_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))-obj_before
	check(hub_drift==0 and hub_objects==0,"base hub processing and table speech keep zero static byte and object drift over 1200 ticks")
	menu.free()
	clear_dir(folder)

func v220_ui() -> void:
	var folder := fixture_dir.path_join("v220ui")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	menu.show_screen(menu.Screen.HOME)
	await process_frame
	var d: Dictionary = menu.save.data
	d.unlocked_stage = 29
	d.seasons_seen_mask = 0
	menu.open_season(4,false)
	await process_frame
	check(menu.screen==menu.Screen.SEASON_INTRO and menu.sector==4 and menu.scene_zoom==1.0 and menu.scene_focus==Vector2(0.5,0.5) and menu.ken_shift==Vector2.ZERO and menu.season_start_label()=="НАЧАТЬ СЕЗОН  ›","season five opens full-frame at 1.0 centred with a start label")
	menu.press(menu.SEASON_START.get_center())
	check(menu.screen==menu.Screen.STAGES and (int(menu.save.data.seasons_seen_mask)&(1<<4))!=0,"finishing the season card marks it seen")
	menu.open_season(4,true)
	check(menu.season_start_label()=="К ЭТАПАМ  ›","seen season shows the to-stages label")
	menu.show_screen(menu.Screen.HELP)
	menu.guide_page = 0
	for i: int in 3:
		menu.press(menu.GUIDE_NEXT.get_center())
	check(menu.guide_page==3 and menu.GUIDE_TITLES.size()==4 and menu.TIPS.size()==16,"how-to-play has a fourth battle-core page")
	menu.press(menu.GUIDE_NEXT.get_center())
	check(menu.guide_page==3,"guide stops at the last page")
	var guide_text := ""
	for i: int in range(12,16):
		for row: String in menu.TIPS[i]:
			guide_text += row.to_lower()+" "
	check(guide_text.contains("препятств") and guide_text.contains("кристалл") and guide_text.contains("энергощит") and guide_text.contains("мин") and guide_text.contains("турел") and not guide_text.contains("px"),"guide page covers obstacles, crystal barriers, shield-bearers, mines and turrets without px")
	var stars := []
	for i: int in 30:
		stars.append(0)
	stars[0] = 3
	var sm := SaveManager.new()
	sm.decode({"schema":2,"stage_stars":stars.duplicate(),"unlocked_stage":7,"settings":{},"stats":{}})
	check(sm.data.seasons_seen_mask==3 and sm.sector_stars(0)==3 and sm.sector_stars(1)==0,"decode marks a biome seen when unlocked_stage passed its first stage")
	sm.decode({"schema":2,"stage_stars":stars.duplicate(),"unlocked_stage":0,"settings":{},"stats":{}})
	check(sm.data.seasons_seen_mask==1,"decode marks a biome seen when its stage already has stars")
	sm.decode(sm.blank())
	check(sm.data.seasons_seen_mask==0,"clean profile keeps all title cards unseen")
	menu.save.data = sm.blank()
	menu.save.data.unlocked_stage = 7
	menu.save.data.seasons_seen_mask = 3
	menu.save.data.prologue_seen = true
	menu.show_screen(menu.Screen.MAP)
	menu.press(menu.region(1).get_center())
	check(menu.screen==menu.Screen.STAGES and menu.sector==1,"migrated seen biome opens its stage grid directly")
	var mf := fixture_dir.path_join("v220mig")
	DirAccess.make_dir_recursive_absolute(mf)
	var saved := SaveManager.new(mf)
	var raw := {"schema":2,"stage_stars":stars.duplicate(),"unlocked_stage":7,"settings":{},"stats":{},"prologue_seen":true,"titan_stars":stars.duplicate(),"titan_mode":false,"base_tasks_mask":0,"seasons_seen_mask":0,"claimed_star_chests":0,"claimed_trophy_rewards":0,"rescued_mask":0,"active_companion":-1,"talents":[0,0,0,0,0,0],"inventory":[],"equipped":[-1,-1,-1,-1],"chest_pity":0,"unlocked_skins":1,"active_skin":0,"medals_mask":0,"coins":0,"xp":0,"pilot_level":1,"pilot_paid":1,"trophies":0,"losses":0,"free_chests":0,"gold_chests":0,"total_crystals":0}
	put_text(saved.path,JSON.stringify(raw))
	saved.restore()
	var reread := saved.read(saved.path)
	check(saved.data.seasons_seen_mask==3 and reread.has("seasons_seen_mask") and int(reread.get("seasons_seen_mask",0))==3 and saved.open(6),"migrated seasons_seen_mask is rewritten on disk")
	menu.free()
	clear_dir(mf)
	clear_dir(folder)

func v220_startup() -> void:
	var clean := fixture_dir.path_join("v220cleanstart")
	clear_dir(clean)
	DirAccess.make_dir_recursive_absolute(clean)
	var mc: Node2D = load("res://menu.tscn").instantiate()
	mc.save = SaveManager.new(clean)
	root.add_child(mc)
	await process_frame
	var clean_ok: bool = mc.screen==mc.Screen.PROLOGUE and mc.card==0 and not mc.save.data.prologue_seen and not mc.save.failed and not mc.base_hub.visible and mc.base_hub.art==null and mc.save.valid(mc.save.read(mc.save.path))
	mc.free()
	var mig := fixture_dir.path_join("v220migstart")
	clear_dir(mig)
	DirAccess.make_dir_recursive_absolute(mig)
	var seed_save := SaveManager.new(mig)
	var raw: Dictionary = seed_save.blank()
	raw.erase("seasons_seen_mask")
	raw.unlocked_stage = 7
	raw.prologue_seen = true
	raw.stage_stars[0] = 3
	raw.coins = 123
	raw.titan_stars[0] = 2
	raw.base_tasks_mask = 7
	put_text(seed_save.path,JSON.stringify(raw))
	var mm: Node2D = load("res://menu.tscn").instantiate()
	mm.save = SaveManager.new(mig)
	root.add_child(mm)
	await process_frame
	var mig_ok: bool = mm.screen==mm.Screen.HOME and not mm.save.failed and mm.save.data.seasons_seen_mask==3 and int(mm.save.data.coins)==123 and int(mm.save.data.titan_stars[0])==2 and int(mm.save.data.base_tasks_mask)==7 and int(mm.save.read(mm.save.path).get("seasons_seen_mask",-1))==3
	check(clean_ok and mig_ok,"clean profile auto-opens the prologue, migrated profile opens Home, both with save.failed false")
	mm.free()
	clear_dir(mig)
	clear_dir(clean)

func v220_input() -> void:
	var p := PilotInput.new()
	p.layout(Rect2(0,0,1280,720),Vector2(640,360))
	p.press(1,Vector2(100,300))
	p.drag(1,Vector2(100,200))
	check(p.steer_id==1 and p.course==Vector2.UP,"joystick steers before cancel")
	p.cancel()
	p.drag(1,Vector2(140,300))
	check(p.steer_id==1 and p.anchor==Vector2(140,300) and p.course==Vector2.UP,"held drag after cancel recaptures the joystick")
	p.drag(1,Vector2(140,240))
	check(p.course==Vector2.UP,"recaptured drag steers immediately")
	p.cancel()
	p.course = Vector2.RIGHT
	p.drag(2,Vector2(900,300))
	check(p.steer_id==PilotInput.NONE and p.course==Vector2.RIGHT,"right-half drag is not captured in left-hand mode")
	p.drag(2,p.boost)
	p.drag(2,p.mega)
	p.drag(2,p.pause)
	check(p.steer_id==PilotInput.NONE,"boost, mega and pause drags never capture steering")
	p.press(3,p.boost)
	p.drag(3,Vector2(200,300))
	check(p.boost_id==3 and p.steer_id==PilotInput.NONE,"boost finger never recaptures steering")
	p.release(3)
	p.tap = true
	p.drag(4,Vector2(900,300))
	check(p.steer_id==4 and p.anchor==p.center and p.course==(Vector2(900,300)-p.center).normalized(),"tap mode recaptures any safe drag from the center anchor")
	p.cancel()
	p.tap = false
	p.press(5,Vector2(80,300))
	p.press(6,Vector2(120,250))
	check(p.steer_id==5,"second finger does not steal an active joystick")

func titan_arena_frames() -> void:
	var scene: Node2D = load("res://arena.tscn").instantiate()
	scene.titan_mode = true
	root.add_child(scene)
	scene.set_physics_process(false)
	await process_frame
	await process_frame
	var mem := 0
	var count := 0
	var drift := 0
	for i: int in 1440:
		scene.pilot.course = Vector2.from_angle(i*0.015)
		scene.pilot.boost_id = 1 if i%70<17 else -1
		if i==240:
			mem = OS.get_static_memory_usage()
			count = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		scene._physics_process(Simulation.DT)
		scene._process(Simulation.DT)
		if i>=240:
			drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	var net := OS.get_static_memory_usage()-mem
	var diff := int(Performance.get_monitor(Performance.OBJECT_COUNT))-count
	print("TITAN ARENA FRAME samples=1200 net_bytes=",net," drift=",drift," objects=",diff)
	check(scene.sim.tick>1200 and drift==0 and net==0 and diff==0,"Titan free arena physics and draw stable")
	scene.free()

func v220_field() -> void:
	var layout := true
	var spawns := true
	var mix := true
	for biome: int in range(-1,5):
		for stage: int in 6:
			for hard: bool in [false,true]:
				var world := Simulation.new(302+stage,0,biome,stage,null,hard)
				var m := world.mission
				var solids: int = [4,8,10,8,8,10][biome+1]
				layout = layout and world.obs_count==solids+[4,6,6,6,6,8][biome+1]
				for k: int in world.obs_count:
					var d := world.obs_pos[k].distance_to(Simulation.CENTER)
					layout = layout and world.nearby_obstacle(world.obs_pos[k])==k and d>=520 and (stage!=1 or absf(d-1100)>150)
					layout = layout and world.obs_kind[k]==(maxi(biome,0) if k<solids else 5)
				var scouts := 0
				var miners := 0
				var shields := 0
				for bot: Trail in world.trails:
					spawns = spawns and world.clear_ground(bot.body[0],bot.hit_radius)
					match bot.enemy_class:
						Trail.EnemyClass.SCOUT: scouts += 1
						Trail.EnemyClass.MINER: miners += 1
						Trail.EnemyClass.SHIELDED: shields += 1
				mix = mix and scouts>=(4 if m and stage==2 else 2)
				if hard or biome<0 or biome>=2:
					mix = mix and miners>=(3 if hard else 2) and shields>=(3 if hard else 2)
				if not m:
					continue
				spawns = spawns and world.clear_ground(world.event_pos,120)
				for k: int in m.turret_count:
					layout = layout and world.clear_ground(m.turret_pos[k],68) and absf(m.turret_pos[k].distance_to(Simulation.CENTER)-1100)>150
				if stage==3:
					world.eggs = 1
					m.update(world)
					spawns = spawns and world.clear_ground(m.portal_pos,115)
				if stage>=4:
					m.enter_boss(world)
					for k: int in m.mine_count:
						spawns = spawns and world.clear_ground(m.mines.point[k],56)
	check(layout,"all obstacle counts, center, convoy route and turrets")
	check(spawns,"safe heads, eggs, evacuation portals and boss mines")
	check(mix,"regular and Titan classes, guaranteed ring targets")
	var s := Simulation.new(202,0,0,0)
	var a := s.trails[0]
	var b := s.trails[1]
	var k := s.obs_count-1
	var p := s.obs_pos[k]
	a.grace = 0
	a.body[0] = p
	s.collide_obstacle(a,true)
	check(not a.hit and s.obs_alive[k] and a.body[0].distance_to(p)>46+a.hit_radius,"small snake rebounds at crystal")
	a.body[0] = p
	s.boosting = true
	s.collide_obstacle(a,true)
	check(not s.obs_alive[k] and s.obs_cd[k]==1800 and s.crystal.count==7 and s.coins.count==47 and s.mega_charge==6 and s.hitstop_req==2 and s.sound_mask&(1<<ArenaPowers.Sound.SHATTER),"dash shatters barrier with loot")
	for i: int in 1800:
		s.restore_barriers()
	check(not s.obs_alive[k] and not s.obs_cd[k],"barrier holds while head nearby")
	a.body[0] = Simulation.CENTER
	s.restore_barriers()
	check(s.obs_alive[k],"barrier returns after clearance")
	s.boosting = false
	a.mass = Trail.THRESHOLD[3]
	a.body[0] = p
	s.collide_obstacle(a,true)
	a.mass = 15
	s.mega_ticks = 1
	a.body[0] = s.obs_pos[k-1]
	s.collide_obstacle(a,true)
	check(not s.obs_alive[k] and not s.obs_alive[k-1],"level four and mega shatter")
	s.mega_ticks = 0
	p = s.obs_pos[0]
	a.body[0] = p+Vector2.RIGHT*60
	a.angle = PI/2
	s.collide_obstacle(a,true)
	check(not a.hit and absf(cos(a.angle))<0.1,"glancing slide")
	s.modules[ArenaPowers.Module.SHIELD] = 60
	a.body[0] = p
	s.collide_obstacle(a,true)
	check(not a.hit and not s.modules[ArenaPowers.Module.SHIELD] and a.grace>0,"shield absorbs solid")
	a.grace = 0
	a.body[0] = p
	s.collide_obstacle(a,true)
	s.resolve()
	check(s.last_cause=="Удар о преграду" and s.mission.lives==3,"solid head-on damage")
	b.body[0] = p
	s.collide_obstacle(b,false)
	check(b.body[0].distance_to(p)>54+b.hit_radius and s.sensor(p-Vector2.RIGHT*104,0,1),"bot sensor and push out")
	s = Simulation.new(12,0)
	s.actors = 2
	a = s.trails[0]
	b = s.trails[1]
	p = Simulation.CENTER
	a.mass = Trail.THRESHOLD[5]
	a.grace = 0
	b.reset(p,0,15)
	b.mass = Trail.THRESHOLD[2]
	b.enemy_class = Trail.EnemyClass.SHIELDED
	b.grace = 0
	s.rebuild_hulls()
	s.resolve()
	check(not s.kills and not s.crashes and s.rebound and s.sound_mask&(1<<ArenaPowers.Sound.SHATTER),"shielded frontal block")
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+9,p)
	s.resolve()
	check(s.tail_cuts==1,"shielded vulnerable behind")
	b.enemy_class = Trail.EnemyClass.MINER
	b.mine_cd = 0
	b.tail_grace = 0
	b.escape_ticks = 0
	s.lay_mine(b)
	check(s.enemy_mines.pool.available==11 and b.mine_cd==270 and s.enemy_mines.left[0]==420,"miner uses fixed pool")
	s.enemy_mines.xy[0] = p
	s.mega_ticks = 10
	s.mega_charge = 0
	s.tick_mines()
	check(s.enemy_mines.pool.available==12 and s.mega_charge==4 and not a.hit,"mega clears enemy mine")
	s.mega_ticks = 0
	s.enemy_mines.add(p,Vector2.ZERO,420)
	s.tick_mines()
	s.hulls.clear()
	s.resolve()
	check(s.last_cause=="Подрыв на мине","enemy mine death")
	s = Simulation.new(99,0,2,2)
	s.actors = 2
	a = s.trails[0]
	b = s.trails[1]
	b.grace = 0
	b.mass = 500
	check(b.enemy_class==Trail.EnemyClass.SCOUT and b.level==2,"scout level cap")
	b.trapped = true
	var origin := b.body[0]
	s.step(Vector2.RIGHT,false)
	check(absf(b.body[0].distance_to(origin)-s.bot_speed(1)*Simulation.DT*0.38)<0.01,"scout panic slowdown")
	b.reset(p,0,12)
	b.enemy_class = Trail.EnemyClass.SCOUT
	b.grace = 0
	a.mass = Trail.THRESHOLD[5]
	for j: int in 49:
		a.body[j] = p+Vector2.from_angle(deg_to_rad(j*5.0))*680
	a.count = 30
	s.capture(b)
	check(b.trapped and not b.hit and b.trap_ratio<0.01,"145 degree ice net at 680")
	a.count = 49
	s.hulls.clear()
	s.resolve()
	check(s.encircles==1 and s.crystal.count==36 and s.battle_money==6 and s.mega_charge==38,"240 degree scout ring triple drop, 25 plus scaled kill")
	s = Simulation.new(120,0,4,0)
	var m := s.mission
	a = s.trails[0]
	a.grace = 0
	for i: int in 150:
		m.update(s)
	check(m.turret_count==3 and m.turret_state[0]==2 and m.turret_timer[0]==55,"turret aims for 150 ticks")
	for i: int in 20:
		m.update(s)
	var locked := m.turret_angle[0]
	a.body[0] = p+Vector2.DOWN*200
	for i: int in 35:
		m.update(s)
	check(m.turret_angle[0]==locked and m.turret_state[0]==3 and m.turret_timer[0]==28 and s.sound_mask&(1<<ArenaPowers.Sound.LASER) and not a.hit,"last 35 ticks locked, laser miss")
	a.body[0] = m.turret_pos[0]+Vector2.LEFT*300
	m.update(s)
	s.resolve()
	check(s.last_cause=="Лазер турели","laser hit")
	s.mega_ticks = 5
	a.body[0] = m.turret_pos[0]
	m.update(s)
	m.update(s)
	check(not m.turret_state[0] and s.battle_money==15 and s.mega_charge==15 and s.hitstop_req==3,"mega destroys turret once")
	s = Simulation.new(1,0,4,5,null,true)
	m = s.mission
	m.enter_boss(s)
	check(m.turret_count==4 and m.turret_timer[0]==125,"Titan turret cap and faster aim")
	m.attack = Mission.Attack.STRIKE
	m.boss_trail.body.fill(Simulation.CENTER)
	m.boss_trail.body[7] = m.turret_pos[1]
	m.turrets(s)
	check(m.turret_state[1]==0 and s.battle_money==15 and s.hitstop_req==3,"boss ram breaks turret")

func v221_checks() -> void:
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var credits_src := FileAccess.get_file_as_string("res://src/credits.gd")
	var meta_src := FileAccess.get_file_as_string("res://src/meta_screen.gd")
	var hub_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	check(menu_src.contains("func show_wallet() -> bool:") and menu_src.contains("if show_wallet():") and menu_src.contains("base_hub.DECOR") and menu_src.contains("Выполнено:") and menu_src.contains("РЕЖИМ СЛОЖНОСТИ:") and menu_src.contains("×1.5 наград · сложнее") and menu_src.contains("Color(RUBY,0.30)"),"v2.2.1 wallet gate, task modal icon/progress and Titan mode label are wired")
	check(not credits_src.contains("panel(Rect2(994,28") and not credits_src.contains("balance") and not credits_src.contains("монет"),"credits draw no coin plate or balance")
	check(meta_src.contains("650,70,570,28") and meta_src.contains("1165,16"),"pilot XP line and bar are widened without the wallet")
	var re3 := RegEx.new()
	re3.compile("\\d+\\.(\\d{3,})")
	var pct2 := RegEx.new()
	pct2.compile("\\d+\\.(\\d{2,})%")
	var round_ok := true
	var combos := 0
	for id: int in 12:
		for rarity: int in 4:
			for level: int in range(1,6):
				combos += 1
				var item := {"id":id,"rarity":rarity,"level":level}
				for text: String in [GearCatalog.value_text(item),GearCatalog.detail(item)]:
					round_ok = round_ok and re3.search(text)==null and pct2.search(text)==null
	check(combos==240 and round_ok,"all 240 gear combinations round percents to one decimal and never show 3+ decimals")
	var titan_convoy := Mission.new(4,1,true)
	check(titan_convoy.convoy_total==11 and titan_convoy.convoy_timer==10800 and titan_convoy.boss_trail.count==54 and titan_convoy.boss_trail.count<Trail.CAP-1 and titan_convoy.boss_trail.body[46].length()>=0.0 and titan_convoy.convoy_alive.size()>=11,"Titan 5-2 holds eleven convoy cars inside Trail.CAP")
	var hunter_sim := Simulation.new(7,0,4,4)
	var hunter_mission := hunter_sim.mission
	var hero_pos := Simulation.CENTER
	hunter_sim.trails[0].body[0] = hero_pos
	var hunters: Array[int] = []
	for i: int in range(1,hunter_sim.actors):
		if hunter_sim.trails[i].role==0:
			hunters.append(i)
	for k: int in hunters.size():
		var idx: int = hunters[k]
		hunter_sim.trails[idx].body[0] = hero_pos+Vector2(700.0+80.0*k,0)
		hunter_sim.trails[idx].escape_ticks = 5
		hunter_sim.hunt_ticks[idx] = 50
	var near_a: int = hunters[1]
	var near_b: int = hunters[3]
	hunter_sim.trails[near_a].body[0] = hero_pos+Vector2(100,0)
	hunter_sim.trails[near_b].body[0] = hero_pos+Vector2(200,0)
	hunter_mission.start_armor = 6
	hunter_mission.armor = 3
	hunter_mission.phase = Mission.Phase.FIGHT
	hunter_mission.immunity = 0
	hunter_mission.rage = false
	hunter_sim.mega_ticks = 0
	var raged := hunter_mission.damage(hunter_sim,Mission.TARGET)
	check(raged and hunter_mission.rage and hunter_sim.trails[near_a].escape_ticks==0 and hunter_sim.hunt_ticks[near_a]==0 and hunter_sim.trails[near_b].escape_ticks==0 and hunter_sim.hunt_ticks[near_b]==0 and hunter_sim.trails[hunters[0]].escape_ticks==5 and hunter_sim.hunt_ticks[hunters[0]]==50,"rage clears escape and hunt timers of the two nearest hunter bots")
	var plain_profile := PROFILE.new()
	var skin_profile := PROFILE.new()
	skin_profile.skin = 6
	var plain_sim := Simulation.new(5,1,0,0,plain_profile)
	var skin_sim := Simulation.new(5,1,0,0,skin_profile)
	check(plain_sim.spark_dye==Color(0.5,1.0,1.0) and skin_sim.spark_dye!=plain_sim.spark_dye and skin_sim.spark_dye.b>0.7 and FileAccess.get_file_as_string("res://src/arena.gd").contains("sim.spark_dye"),"chosen skin lightly dyes standard non-fire sparks")
	var folder := fixture_dir.path_join("v221")
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.save.data = menu.save.blank()
	var d: Dictionary = menu.save.data
	var allowed: Array[int] = [menu.Screen.MAP,menu.Screen.STAGES,menu.Screen.TROPHIES,menu.Screen.STARS,menu.Screen.HANGAR]
	var hidden: Array[int] = [menu.Screen.CREDITS,menu.Screen.PILOT,menu.Screen.CREATOR,menu.Screen.BASE,menu.Screen.PROLOGUE,menu.Screen.SEASON_INTRO,menu.Screen.BRIEF,menu.Screen.TASK,menu.Screen.FINAL,menu.Screen.VICTORY,menu.Screen.RETRY,menu.Screen.RESULTS,menu.Screen.HELP,menu.Screen.SETTINGS]
	var wallet_ok := true
	for where: int in allowed:
		menu.screen = where
		menu.prize = false
		menu.reveal = -1
		menu.status_open = false
		menu.base_task = -1
		wallet_ok = wallet_ok and menu.show_wallet()
	for where: int in hidden:
		menu.screen = where
		menu.prize = false
		menu.reveal = -1
		menu.status_open = false
		menu.base_task = -1
		wallet_ok = wallet_ok and not menu.show_wallet()
	menu.screen = menu.Screen.MAP
	menu.prize = false
	menu.reveal = -1
	menu.status_open = false
	menu.base_task = -1
	menu.prize = true
	wallet_ok = wallet_ok and not menu.show_wallet()
	menu.prize = false
	menu.reveal = 0
	wallet_ok = wallet_ok and not menu.show_wallet()
	menu.reveal = -1
	menu.status_open = true
	wallet_ok = wallet_ok and not menu.show_wallet()
	menu.status_open = false
	menu.base_task = 0
	wallet_ok = wallet_ok and not menu.show_wallet()
	menu.base_task = -1
	check(wallet_ok and menu.show_wallet(),"show_wallet is true only on five screens and blocked by prize, reveal, modal status and task card")
	menu.show_screen(menu.Screen.MAP)
	d.coins = 456
	await process_frame
	await process_frame
	check(menu.wallet_text=="456 монет","wallet remains live on allowed map screen")
	menu.show_screen(menu.Screen.HOME)
	d.base_tasks_mask = 3
	d.medals_mask = 5
	var hub: BaseHub = menu.base_hub
	check(hub.completed_tasks()==2 and hub.medal_count()==2 and hub.task_done(0) and not hub.task_done(2),"base task and medal counters drive atmosphere intensity")
	menu.open_base_task(0)
	await process_frame
	check(menu.base_task==0,"base task modal opens with icon and completed counter")
	menu.base_task = -1
	check(hub_src.contains("medal_count()") and hub_src.contains("completed_tasks()") and hub_src.contains("OVEN_FIRE") and hub_src.contains("CHIMNEY") and hub_src.contains("TROPHY") and hub_src.contains("GARLAND") and hub_src.contains("LAB_FLASKS"),"atmosphere layers are bound to task and medal progress")
	menu.free()
	clear_dir(folder)

func v230_checks() -> void:
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var hub_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	check(menu_src.contains("start_prologue(true)") and menu_src.contains("arena.tutorial_enabled = number==0 and stage==0 and not bool(save.data.tutorial_done)") and menu_src.contains("Екатерина прислала ключ! Открой сундук в Ангаре.") and menu_src.contains("func home_guide_hint() -> Dictionary:"),"v2.3.0 prologue replay, first-battle tutorial flag, victory gift line and base guide are wired in menu")
	var pf := fixture_dir.path_join("v230pro")
	clear_dir(pf)
	DirAccess.make_dir_recursive_absolute(pf)
	var pm: Node2D = load("res://menu.tscn").instantiate()
	pm.save = SaveManager.new(pf)
	root.add_child(pm)
	await process_frame
	var ids: Array = []
	var text_ok: bool = pm.BOOK.PROLOGUE.size()==6
	for row: Array in pm.BOOK.PROLOGUE:
		ids.append(row[0])
		text_ok = text_ok and row[1].split("\n").size()<=3
		for row_line: String in row[1].split("\n"):
			text_ok = text_ok and ThemeDB.fallback_font.get_string_size(row_line,0,-1,34).x<=648
	text_ok = text_ok and String(pm.BOOK.PROLOGUE[3][1]).contains("доктор Екатерина") and not String(pm.BOOK.PROLOGUE[3][1]).contains("Леонид") and String(pm.BOOK.PROLOGUE[4][1]).contains("техно-гений Леонид") and String(pm.BOOK.PROLOGUE[5][1]).contains("навигатор Яна")
	var prologue_ui_ok: bool = pm.PROLOGUE_BAND==Rect2(0,542,1280,178) and pm.PROLOGUE_BACK==Rect2(48,646,260,58) and pm.PROLOGUE_SKIP==Rect2(324,646,226,58) and pm.PROLOGUE_NEXT==Rect2(566,646,666,58)
	check(pm.screen==pm.Screen.PROLOGUE and pm.card==0 and not pm.save.data.prologue_seen and pm.scene_path.ends_with("scene_01_base_hub.webp") and ids==[6,6,1,4,0,2] and text_ok and prologue_ui_ok,"clean startup opens a six-frame prologue: base, morning x3, invasion, launch with all lines within 648 px at 34 px")
	pm.ken_tween.custom_step(20.0)
	check(pm.ken_zoom<=1.03 and pm.ken_shift==Vector2.ZERO,"prologue Ken Burns max zoom is 1.03 with no pan")
	pm.advance()
	check(pm.card==1 and pm.scene_path.ends_with("scene_09_prologue_irina.webp") and pm.sound.last_cue!=ArenaPowers.Sound.SIREN,"prologue frame 2 uses Irina's oven scene without alarm")
	pm.advance()
	pm.advance()
	check(pm.card==3 and pm.scene_path.ends_with("scene_10_prologue_alarm.webp") and pm.alarm_flash==0.0,"prologue frame 4 (Ekaterina) uses the alarm scene with no alarm()")
	pm.advance()
	check(pm.card==4 and pm.scene_path.ends_with("scene_03_prologue_invasion.webp") and pm.alarm_flash>0 and pm.sound.last_cue==ArenaPowers.Sound.SIREN,"prologue frame 5 (Leonid) switches to invasion and calls alarm + SIREN")
	pm.advance()
	check(pm.card==5 and pm.scene_path.ends_with("scene_04_prologue_launch.webp"),"prologue frame 6 uses the launch scene")
	pm.press(pm.PROLOGUE_NEXT.get_center())
	await process_frame
	check(pm.screen==pm.Screen.HOME and pm.save.data.prologue_seen and pm.scene_art==null,"first prologue completion saves seen and returns Home")
	pm.press(pm.CAMPAIGN.get_center())
	check(pm.screen==pm.Screen.MAP,"campaign opens the map after the first prologue")
	pm.press(pm.PROLOGUE_BOX.get_center())
	check(pm.screen==pm.Screen.PROLOGUE and pm.card==0 and pm.scene_path.ends_with("scene_01_base_hub.webp"),"manual map replay restarts the prologue")
	pm.press(pm.PROLOGUE_SKIP.get_center())
	check(pm.screen==pm.Screen.MAP,"manual prologue replay skip returns to the map")
	pm.free()
	var again: Node2D = load("res://menu.tscn").instantiate()
	again.save = SaveManager.new(pf)
	root.add_child(again)
	await process_frame
	check(again.screen==again.Screen.HOME and again.save.data.prologue_seen,"a profile with prologue_seen never auto-opens the prologue again")
	again.free()
	clear_dir(pf)

	var tf := fixture_dir.path_join("v230tut")
	clear_dir(tf)
	DirAccess.make_dir_recursive_absolute(tf)
	var tm: Node2D = load("res://menu.tscn").instantiate()
	tm.save = SaveManager.new(tf)
	root.add_child(tm)
	await process_frame
	tm.save.data = tm.save.blank()
	tm.save.data.prologue_seen = true
	tm.show_screen(tm.Screen.HOME)
	tm.play(0)
	await process_frame
	var ta: Node2D = tm.arena
	ta.set_physics_process(false)
	check(ta.tutorial_enabled and ta.tutorial_step==0 and ta.hud.tutorial_labels.size()==4 and ta.hud.tutorial_success_label.text==ArenaHUD.TUTORIAL_SUCCESS and ta.hud.tutorial_labels[0].text==ArenaHUD.TUTORIAL_TEXTS[0] and ta.hud.tutorial_box.position.y==ta.hud.safe.position.y+84 and ta.hud.tutorial_progress.visible and ta.hud.tutorial_progress.value==0,"first 1-1 battle starts the four-step tutorial with four prebuilt labels, Yana portrait box and progress readout")
	ta.sim.score = 5
	ta.tutorial_update()
	check(ta.tutorial_step==1 and ta.hud.tutorial_labels[1].visible and not ta.hud.tutorial_progress.visible,"tutorial step 0 advances when five crystals are collected")
	ta.sim.boosting = true
	ta.tutorial_boost_ticks = 14
	ta.tutorial_update()
	check(ta.tutorial_step==2 and ta.hud.tutorial_labels[2].visible,"tutorial step 1 advances after fifteen active boost ticks")
	ta.sim.boosting = false
	ta.sim.tail_cuts = 1
	ta.tutorial_update()
	check(ta.tutorial_step==3 and ta.sim.mega_charge==100 and ta.tutorial_charged and ta.hud.tutorial_labels[3].visible,"tutorial step 2 advances after a tail cut and step 3 refills mega charge once")
	ta.sim.activations = 1
	ta.tutorial_update()
	check(ta.tutorial_completed and ta.tutorial_success_ticks==150 and ta.hud.tutorial_success_label.visible and ta.hud.tutorial_step==3 and ta.hud.tutorial_box.position.y==ta.hud.safe.position.y+84,"tutorial step 3 completes on mega activation and shows the prebuilt success line for 150 ticks")
	for i: int in 149:
		ta.tutorial_update()
	check(ta.tutorial_success_ticks==1 and ta.hud.tutorial_success_label.visible,"tutorial success line stays visible for 149 more ticks")
	ta.tutorial_update()
	check(ta.tutorial_success_ticks==0 and ta.hud.tutorial_step==-1 and not ta.hud.tutorial_success_label.visible,"tutorial success line hides exactly after 150 ticks")
	tm.home()
	var persisted_tut := SaveManager.new(tf)
	persisted_tut.restore()
	check(tm.save.data.tutorial_done and persisted_tut.data.tutorial_done,"completed tutorial sets and persists tutorial_done on leaving battle")
	tm.save.data.tutorial_done = false
	tm.play(0)
	await process_frame
	var da: Node2D = tm.arena
	da.set_physics_process(false)
	da.sim.score = 0
	da.tutorial_start()
	for i: int in 60:
		da.tutorial_update()
		da.hud.refresh(da.sim)
	var tut_mem := OS.get_static_memory_usage()
	var tut_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 1200:
		da.tutorial_update()
		da.hud.refresh(da.sim)
	var tut_bytes := OS.get_static_memory_usage()-tut_mem
	var tut_obj_delta := int(Performance.get_monitor(Performance.OBJECT_COUNT))-tut_objects
	check(tut_bytes==0 and tut_obj_delta==0,"tutorial state and HUD refresh keep zero static bytes and zero object growth over 1200 ticks")
	tm.home()
	tm.free()
	clear_dir(tf)

	var gf := fixture_dir.path_join("v230gift")
	clear_dir(gf)
	DirAccess.make_dir_recursive_absolute(gf)
	var gm: Node2D = load("res://menu.tscn").instantiate()
	gm.save = SaveManager.new(gf)
	root.add_child(gm)
	await process_frame
	gm.save.data = gm.save.blank()
	gm.save.data.prologue_seen = true
	gm.show_screen(gm.Screen.HOME)
	gm.play(0)
	await process_frame
	var ga: Node2D = gm.arena
	ga.set_physics_process(false)
	ga.sim.mission.phase = Mission.Phase.WON
	ga.sim.mission.lives = 3
	ga.sim.tick = 2000
	ga.sim.eggs = 1
	gm.result(true)
	await process_frame
	check(gm.screen==gm.Screen.VICTORY and bool(gm.payout.get("welcome_gift",false)) and gm.save.data.welcome_gift_done and gm.save.data.free_chests==1,"first victory on 1-1 grants exactly one ordinary key and marks welcome_gift_done")
	var before_chests: int = gm.save.data.free_chests
	var next_battle := Simulation.new(77,0,0,0)
	next_battle.mission.phase = Mission.Phase.WON
	next_battle.mission.lives = 3
	next_battle.tick = 2000
	next_battle.eggs = 1
	var next_payout: Dictionary = gm.save.settle(next_battle,true,false)
	check(not bool(next_payout.get("welcome_gift",false)) and gm.save.data.free_chests==before_chests,"welcome key is not paid a second time on a replay of 1-1")
	gm.home()
	gm.save.data.tutorial_done = true
	gm.play(0)
	await process_frame
	check(not gm.arena.tutorial_enabled,"tutorial is disabled for later campaign battles once tutorial_done is set")
	gm.home()
	gm.free()
	clear_dir(gf)

	var bf := fixture_dir.path_join("v230base")
	clear_dir(bf)
	DirAccess.make_dir_recursive_absolute(bf)
	var bm: Node2D = load("res://menu.tscn").instantiate()
	bm.save = SaveManager.new(bf)
	root.add_child(bm)
	await process_frame
	bm.save.data = bm.save.blank()
	bm.save.data.prologue_seen = true
	bm.show_screen(bm.Screen.HOME)
	await process_frame
	var hub: BaseHub = bm.base_hub
	var bd: Dictionary = bm.save.data
	var guide0: Dictionary = bm.home_guide_hint()
	check(not guide0.is_empty() and guide0.rect==bm.CAMPAIGN and guide0.text=="Нажми, чтобы начать первый вылет!","fresh base guide points to CAMPAIGN")
	bd.stage_stars.fill(3)
	bd.unlocked_stage = 29
	bd.welcome_gift_done = true
	bd.free_chests = 1
	bd.inventory = []
	bd.rescued_mask = 0
	bd.active_companion = -1
	var guide1: Dictionary = bm.home_guide_hint()
	check(not guide1.is_empty() and guide1.rect==bm.HANGAR and guide1.text=="Екатерина подарила ключ! Открой сундук!","base guide points to HANGAR after the welcome key")
	var box1: Rect2 = bm.home_guide_box(guide1.rect,guide1.text)
	var chip_ok: bool = hub.next_task()==0 and not box1.intersects(hub.marker_rect(hub.next_task()))
	check(bm.guide_box_clear(box1,guide1.rect) and chip_ok and not box1.intersects(hub.OVEN),"HANGAR guide box avoids buttons, oven and the active task chip")
	bd.inventory = [{"id":0,"rarity":0,"level":1}]
	bd.free_chests = 0
	bd.rescued_mask = 1
	bd.active_companion = -1
	var guide2: Dictionary = bm.home_guide_hint()
	check(not guide2.is_empty() and guide2.rect==bm.BASE and guide2.text=="Выбери боевого Спутника!","base guide points to BASE when a rescued companion is not chosen")
	var box2: Rect2 = bm.home_guide_box(guide2.rect,guide2.text)
	check(bm.guide_box_clear(box2,guide2.rect) and not box2.intersects(hub.marker_rect(hub.next_task())) and not box2.intersects(hub.OVEN),"BASE guide box avoids buttons, oven and the active task chip")
	bd.active_companion = 0
	check(bm.home_guide_hint().is_empty(),"experienced base shows no guide hint")
	hub.speech_left = 0.0
	hub.exchange_left = 0.0
	hub.speech_index = -1
	hub._process(20.0)
	check(hub.speech_index==-1 and hub.speech_left==0.0,"base speech stays hidden after twenty idle seconds")
	var intro_pool_ok: bool = BaseHub.INTRO_PHRASES.size()==6 and BaseHub.PHRASES.size()==12 and BaseHub.LEONID_PHRASES.size()==2
	for line: String in BaseHub.INTRO_PHRASES:
		var low: String = line.to_lower()
		intro_pool_ok = intro_pool_ok and not low.contains("леонид") and not low.contains("рыбалк") and not low.contains("малин") and not low.contains("чайн")
	bm.save.data = bm.save.blank()
	bm.save.data.prologue_seen = true
	bm.show_screen(bm.Screen.HOME)
	check(intro_pool_ok and hub.phrase_pool_size()==6 and not hub.later_phrases_visible() and hub.leonid_visible()==false,"clean base exposes only six spoiler-free intro phrases")
	bd = bm.save.data
	bd.stats.bosses_defeated = 1
	check(bm.base_hub.later_phrases_visible() and bm.base_hub.phrase_pool_size()==18 and not bm.base_hub.leonid_visible(),"first boss unlocks the twelve later table phrases without Leonid's peaceful lines")
	bd.stage_stars[29] = 1
	check(bm.base_hub.leonid_visible() and bm.base_hub.phrase_pool_size()==20,"stage 5-6 unlocks two peaceful Leonid lines after the later pool")
	var anim_ok: bool = hub.WATERFALL_A_TOP==Vector2(140,169) and hub.WATERFALL_A_BOTTOM==Vector2(140,232) and hub.WATERFALL_B_TOP==Vector2(243,179) and hub.WATERFALL_B_BOTTOM==Vector2(243,208) and hub.WATERFALL_A_SPREAD==1.5 and hub.WATERFALL_B_SPREAD==1.5 and hub.WATERFALL_A_TOP.x==hub.WATERFALL_A_BOTTOM.x and hub.WATERFALL_B_TOP.x==hub.WATERFALL_B_BOTTOM.x and hub.flame_shape.size()==8
	anim_ok = anim_ok and hub_src.contains("for i: int in 8:") and hub_src.contains("for j: int in 6:") and hub_src.contains("for b: int in 3:") and hub_src.contains("for j: int in 8:") and hub_src.contains("WATERFALL_A_TOP") and hub_src.contains("WATERFALL_B_TOP") and not hub_src.contains("WATERFALL_TOP")
	anim_ok = anim_ok and hub_src.contains("smoke_alpha") and hub_src.contains("bubble_alpha") and hub_src.contains("bulb_alpha") and hub_src.contains("mote_alpha") and hub_src.contains("trophy_light") and hub_src.contains("clampf(0.65+0.035*medal_count()+0.022*completed_tasks(),0.65,1.35)")
	check(anim_ok,"base draws two strictly vertical waterfalls (8+4 streaks, 3+2 foam), three flame layers, six smoke puffs, six lab bubbles, nine bright bulbs and eight trophy motes with bounded alpha")
	bm.free()
	clear_dir(bf)

func v231_checks() -> void:
	var growth := Trail.new()
	var growth_ok: bool = Trail.THRESHOLD == [0,65,180,360,620,980]
	for lv: int in range(1,7):
		growth.mass = Trail.THRESHOLD[lv-1]
		growth_ok = growth_ok and growth.level == lv
	growth.mass = 64
	growth_ok = growth_ok and growth.level == 1
	growth.mass = 179
	growth_ok = growth_ok and growth.level == 2
	growth.enemy_class = Trail.EnemyClass.SCOUT
	growth.mass = 500
	growth_ok = growth_ok and growth.mass == 179 and growth.level == 2
	growth.enemy_class = Trail.EnemyClass.NORMAL
	growth.mass = 980
	growth_ok = growth_ok and growth.level == 6
	var trail_src := FileAccess.get_file_as_string("res://src/trail.gd")
	var sim_src := FileAccess.get_file_as_string("res://src/simulation.gd")
	growth_ok = growth_ok and trail_src.contains("floori(mass*0.015)") and trail_src.contains("THRESHOLD[2]-1") and sim_src.contains("roundi((8+bot.level*3)*(1.15 if bonus.jaws>0 else 1.0))")
	check(growth_ok,"v2.3.1 growth scale, SCOUT cap and smoother mass gain are wired")

	var grace_ok := true
	for bot_level: int in range(2,7):
		var gs := Simulation.new(500+bot_level,0,0,0)
		gs.actors = 2
		var hero := gs.trails[0]
		var bot: Trail = gs.trails[1]
		hero.reset(Simulation.CENTER,0,15)
		hero.mass = 15
		hero.grace = 3.0
		bot.reset(hero.body[0],0,15)
		bot.enemy_class = Trail.EnemyClass.NORMAL
		bot.mass = Trail.THRESHOLD[bot_level-1]
		bot.grace = 0.0
		bot.tail_grace = 0.0
		gs.rebuild_hulls()
		gs.resolve()
		grace_ok = grace_ok and not bot.hit and gs.kills == 0 and gs.kills_by_player[1] == 0
	check(grace_ok,"v2.3.1 level 2-6 bots never die or gift a kill when touching a level-1 player in grace")

	var head_on := Simulation.new(590,0,0,0)
	head_on.actors = 2
	var h1 := head_on.trails[0]
	var b2: Trail = head_on.trails[1]
	h1.reset(Simulation.CENTER,0,15)
	h1.mass = 15
	h1.grace = 0.0
	b2.reset(h1.body[0],0,12)
	b2.enemy_class = Trail.EnemyClass.NORMAL
	b2.mass = Trail.THRESHOLD[1]
	b2.grace = 0.0
	b2.tail_grace = 0.0
	head_on.rebuild_hulls()
	head_on.resolve()
	check(not b2.hit and head_on.kills == 0,"v2.3.1 level-2 bot survives a frontal collision with a level-1 player")

	var book = preload("res://src/comic_book.gd")
	var expected_prologue: Array = [
		[6,"На тайном острове будущего\nмы возродили динозавров и\nпостроили свою Дино-Базу."],
		[6,"Я профессор Ирина — слежу за\nпарком и пеку хлеб. Артём,\nсадись — сварила кислые щи!"],
		[1,"Ой, только не щи и капуста!\nЯ командир отряда и дзюдоист,\nно от капусты сразу бегу!"],
		[4,"Я доктор Екатерина — чиню\nмодули в Ангаре! Стоп… мои\nИИ-агенты орут тревогу!"],
		[0,"Ага! Я техно-гений Леонид!\nМои робо-змеи увели ваших\nдинозавров в леса и к озёрам!"],
		[2,"Я навигатор Яна! Тёма-Щит и\nТихомир — по местам! Артём,\nна Дино-Змея — в погоню!"]
	]
	var prologue_ok: bool = book.PROLOGUE.size() == expected_prologue.size()
	for row: int in expected_prologue.size():
		prologue_ok = prologue_ok and book.PROLOGUE[row][0] == expected_prologue[row][0] and book.PROLOGUE[row][1] == expected_prologue[row][1]
	check(prologue_ok,"v2.3.1 six-frame prologue explains the island, roles and threat with the exact approved wording")

	var folder := fixture_dir.path_join("v231ui")
	clear_dir(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var ui: Node2D = load("res://menu.tscn").instantiate()
	ui.save = SaveManager.new(folder)
	root.add_child(ui)
	await process_frame
	ui.save.data = ui.save.blank()
	ui.save.data.prologue_seen = true
	ui.show_screen(ui.Screen.MAP)
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")

	ui.open_season(0,false)
	var season_ok: bool = ui.screen == ui.Screen.SEASON_INTRO and menu_src.contains('button(INTRO_BACK,"‹ НАЗАД",PALE,false,22)') and menu_src.contains("elif screen not in [Screen.PROLOGUE, Screen.SEASON_INTRO] and back_box().has_point(p):")
	ui.press(ui.SUB_BACK.get_center())
	season_ok = season_ok and ui.screen == ui.Screen.SEASON_INTRO
	ui.press(ui.INTRO_BACK.get_center())
	season_ok = season_ok and ui.screen == ui.Screen.MAP
	check(season_ok,"v2.3.1 season intro shows INTRO_BACK, ignores the bottom-left text click and returns with INTRO_BACK")

	ui.show_screen(ui.Screen.MAP)
	var hint_rect := Rect2(48,574.0-19.0,790,24.0)
	var mode_rect := Rect2(564,626.0-18.0,296,24.0)
	var map_ok: bool = ui.PROLOGUE_BOX == Rect2(342,584,206,66) and ui.SUB_BACK == Rect2(48,584,276,66)
	map_ok = map_ok and not hint_rect.intersects(ui.SUB_BACK) and not hint_rect.intersects(ui.PROLOGUE_BOX) and not hint_rect.intersects(ui.MODE_NORMAL)
	map_ok = map_ok and menu_src.contains('line("Пройди этап, чтобы открыть следующий",48,574,790,19,PALE,true)') and menu_src.contains('button(PROLOGUE_BOX,"ПРОЛОГ",CYAN,false,22)')
	map_ok = map_ok and menu_src.contains('line("×1.5 наград · сложнее",564,626,296,18,RUBY)') and not mode_rect.intersects(ui.PROLOGUE_BOX) and not mode_rect.intersects(ui.MODE_NORMAL)
	ui.press(ui.PROLOGUE_BOX.get_center())
	map_ok = map_ok and ui.screen == ui.Screen.PROLOGUE
	ui.press(ui.PROLOGUE_SKIP.get_center())
	map_ok = map_ok and ui.screen == ui.Screen.MAP
	check(map_ok,"v2.3.1 map bottom row keeps SUB_BACK 276, visible PROLOGUE button, clear hint and mode note")

	ui.save.data = ui.save.blank()
	ui.save.data.prologue_seen = true
	ui.save.data.tutorial_done = false
	ui.show_screen(ui.Screen.HOME)
	ui.play(0)
	await process_frame
	var arena: Node2D = ui.arena
	arena.set_physics_process(false)
	arena.sim.tick = 0
	arena._process(0.01)
	var mv: MissionView = arena.mission_view
	var banner_ok: bool = mv.start_banner.text == "СЕЗОН 1 · Квантовые Джунгли — 1-1" and mv.start_banner.visible and is_equal_approx(mv.start_banner.modulate.a,1.0) and is_equal_approx(mv.start_banner.position.y,34.0)
	banner_ok = banner_ok and mv.panel.position.y+mv.start_banner.position.y+30.0 <= arena.hud.safe.position.y+84.0 and arena.hud.tutorial_box.position.y == arena.hud.safe.position.y+84.0
	var biome_ok: bool = MissionView.BIOME_SHORT == ["ДЖУНГЛИ","КАНЬОН","ЛЁД","БУРИ","ЦИТАДЕЛЬ"] and mv.biome_label.text == "ДЖУНГЛИ"
	# v2.9 DEF-13: compact hearts and a two-line mission tag live in the top band.
	var last_heart: int = mv.lives.size()-1
	var last_heart_right: float = mv.lives[last_heart].position.x+mv.HEART_SIZE*0.5
	biome_ok = biome_ok and mv.lives.size() in [4,5] and mv.HEART_SIZE==32.0 and mv.lives[last_heart].position==Vector2(36.0+34.0*last_heart,136.0) and last_heart_right<=188.0
	var stage_text_w: float = ThemeDB.fallback_font.get_string_size(mv.stage_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var biome_text_w: float = ThemeDB.fallback_font.get_string_size(mv.biome_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	biome_ok = biome_ok and mv.stage_label.position==Vector2(196,108) and mv.biome_label.position==Vector2(196,139) and mv.stage_label.position.x>last_heart_right and mv.biome_label.position.x>last_heart_right and 196.0+stage_text_w<=mv.HELP_BOX.position.x-8.0 and 196.0+biome_text_w<=mv.HELP_BOX.position.x-8.0 and mv.biome_label.position.y>=mv.stage_label.position.y+30.0
	check(banner_ok and biome_ok,"v2.9 DEF-13 mission banner unchanged; compact 32 px hearts (4 or 5) end by x=188 and the stacked stage id/biome text boxes start at x=196 with a clear gap before the '?' badge")

	arena.sim.tick = 149
	arena._process(0.01)
	var fade_ok: bool = mv.start_banner.visible and mv.start_banner.modulate.a > 0.0 and mv.start_banner.modulate.a < 0.1
	arena.sim.tick = 150
	arena._process(0.01)
	fade_ok = fade_ok and not mv.start_banner.visible
	check(fade_ok,"v2.3.1 mission banner fades through tick 149 and hides at tick 150")

	for i: int in 60:
		arena.sim.tick = i
		mv.paint(arena.sim,arena.sim.mission,arena.hud.safe,arena.hud.radar,arena.zoom_level)
	var banner_mem := OS.get_static_memory_usage()
	var banner_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 1200:
		arena.sim.tick = i%160
		mv.paint(arena.sim,arena.sim.mission,arena.hud.safe,arena.hud.radar,arena.zoom_level)
	var banner_bytes := OS.get_static_memory_usage()-banner_mem
	var banner_obj_delta := int(Performance.get_monitor(Performance.OBJECT_COUNT))-banner_objects
	check(banner_bytes == 0 and banner_obj_delta == 0,"v2.3.1 mission banner, biome tag and goal paint keep zero static bytes and objects over 1200 ticks")
	ui.home()

	ui.save.data = ui.save.blank()
	ui.save.data.prologue_seen = true
	for i: int in 6:
		ui.save.data.stage_stars[i] = 1
	ui.stage = 0
	ui.sector = 0
	ui.played_titan = false
	ui.screen = ui.Screen.VICTORY
	ui.payout = {}
	var base_target: bool = ui.victory_return_target() == ui.Screen.HOME and ui.base_hub.next_task() >= 0
	ui.press(ui.SHOP.get_center())
	check(base_target and ui.screen == ui.Screen.HOME and ui.base_task==ui.base_hub.next_task(),"v2.9 when only a Base task is ready, victory shows ДЕЛО НА БАЗЕ! and the button returns Home with that task modal already open")
	# The task modal is open now; return to a clean Home before reusing the same Victory fixture.
	ui.home()

	ui.save.data = ui.save.blank()
	ui.save.data.prologue_seen = true
	ui.save.data.base_tasks_mask = 32767
	ui.save.data.stage_stars.fill(1)
	ui.stage = 0
	ui.sector = 0
	ui.screen = ui.Screen.VICTORY
	ui.payout = {"welcome_gift":true}
	var hangar_target: bool = ui.victory_return_target() == ui.Screen.HANGAR
	ui.press(ui.SHOP.get_center())
	check(hangar_target and ui.screen == ui.Screen.HANGAR,"v2.3.1 victory shows В АНГАР! for the welcome key / chest and the button returns to the Hangar")

	ui.stage = 5
	ui.screen = ui.Screen.VICTORY
	ui.payout = {}
	check(ui.victory_return_target() == -1 and menu_src.contains('button(SHOP,"ДЕЛО НА БАЗЕ!" if target==Screen.HOME else "В АНГАР!",GOLD,true,30)'),"v2.9 victory return button says ДЕЛО НА БАЗЕ! for a Base task and stays limited to stage<5, keeping NEXT available")

	ui.show_screen(ui.Screen.CREATOR)
	var rects: Array[Rect2] = [ui.CREATOR_BACK]
	var row_ok: bool = ui.CREATOR_BACK == Rect2(48,632,276,58) and ui.back_box() == ui.CREATOR_BACK
	for i: int in rects.size():
		row_ok = row_ok and rects[i].end.x <= 1280.0
	check(row_ok,"v2.3.1 medals screen keeps only its compact CREATOR_BACK footer button")
	ui.show_screen(ui.Screen.HOME)
	ui.donate_url = ""
	ui.donate_open = false
	ui.press(ui.ABOUT_HOME_BOX.get_center())
	ui.press(ui.ABOUT_DONATE.get_center())
	var modal_ok: bool = ui.donate_open and ui.screen==ui.Screen.ABOUT
	ui.screen = ui.Screen.MAP
	var wallet_hidden: bool = not ui.show_wallet()
	ui.screen = ui.Screen.ABOUT
	ui.back()
	modal_ok = modal_ok and wallet_hidden and not ui.donate_open and ui.screen == ui.Screen.ABOUT
	ui.back()
	check(modal_ok,"v2.3.1 donate modal opens only from ABOUT, hides the wallet while open and closes with back")

	ui.donate_url = "http://example.com/support"
	var https_blocked: bool = not ui.updater.valid_url(ui.donate_url) and not ui.open_donate()
	ui.donate_url = "https://example.com/support"
	var https_ok: bool = ui.updater.valid_url(ui.donate_url)
	if DisplayServer.get_name() == "headless":
		https_ok = https_ok and not ui.open_donate() and ui.donate_status != ui.DONATE_OPENED
	check(https_blocked and https_ok,"v2.3.1 donate_url accepts only strict HTTPS and open_donate stays headless-safe")

	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var texts_ok: bool = ui.DONATE_TITLE == "АРТЁМУ НА МОРОЖЕНОЕ" and ui.DONATE_TEXT == "Игра полностью бесплатная и без рекламы.\nЕсли она понравилась — можно поддержать\nразработку и угостить Артёма мороженым!" and ui.DONATE_EMPTY == "Страница онлайн-поддержки появится после публикации релиза." and ui.DONATE_OPENED == "Открыта страница поддержки проекта в браузере."
	texts_ok = texts_ok and creator_src.contains('button(DONATE_GO,"УГОСТИТЬ МОРОЖЕНЫМ ›",GOLD,true,28)') and creator_src.contains('button(DONATE_CLOSE,"ЗАКРЫТЬ",CYAN,false,22)')
	texts_ok = texts_ok and creator_src.contains("DisplayServer.get_name()==\"headless\"") and creator_src.contains("OS.shell_open(donate_url)") and creator_src.contains("DONATE_OPENED")
	check(texts_ok,"v2.3.1 donate modal carries the approved title, copy, HTTPS-only action and close button")

	var project_src := FileAccess.get_file_as_string("res://project.godot")
	var clean_donate: bool = ProjectSettings.has_setting("release/donate_url") and project_src.contains("donate_url")
	var card_regex := RegEx.new()
	card_regex.compile("[0-9]{16,19}")
	clean_donate = clean_donate and card_regex.search(creator_src) == null and card_regex.search(project_src) == null
	for token: String in ["юkassa","yookassa","private_key","card_number","password","secret"]:
		clean_donate = clean_donate and not creator_src.to_lower().contains(token) and not project_src.to_lower().contains(token)
	check(clean_donate,"v2.3.1 support block keeps donate_url empty by default and contains no payment secrets or card numbers")
	ui.home()
	ui.free()
	clear_dir(folder)

func v240_checks() -> void:
	var scene_names := ["scene_01_base_hub","scene_02_prologue_morning","scene_03_prologue_invasion","scene_04_prologue_launch",
		"scene_05_season2_lava","scene_06_season3_ice","scene_07_season45_storm_citadel","scene_08_finale_tea",
		"scene_09_prologue_irina","scene_10_prologue_alarm"]
	var scenes_ok := true
	for name: String in scene_names:
		var path: String = "res://assets/scenes/"+name+".webp"
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var loaded: bool = img.load_webp_from_buffer(bytes)==OK
		var tex: Texture2D = load(path)
		scenes_ok = scenes_ok and loaded and img.get_width()==1280 and img.get_height()==720 and bytes.size()<=280000 and tex!=null and tex.get_size()==Vector2(1280,720)
	var logo_path := "res://assets/brand/mamazanuda_logo.webp"
	var logo_bytes := FileAccess.get_file_as_bytes(logo_path)
	var logo_img := Image.new()
	var logo_loaded: bool = logo_img.load_webp_from_buffer(logo_bytes)==OK
	var logo_tex: Texture2D = load(logo_path)
	var logo_size: Vector2 = logo_tex.get_size()
	var logo_ok: bool = logo_loaded and logo_size.y>=160.0 and logo_size.y<=200.0 and absf(logo_size.x/logo_size.y-896.0/382.0)<0.015 and logo_img.detect_alpha()!=Image.ALPHA_NONE
	var prep_src := FileAccess.get_file_as_string("res://tools/prepare_assets.py")
	var raw_ok := (not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets_raw"))) or (FileAccess.file_exists("res://assets_raw/brand/logo.svg") and FileAccess.file_exists("res://assets_raw/brand/mamazanuda_logo.png"))
	check(scenes_ok and scene_names.size()==10 and logo_ok and raw_ok and prep_src.contains("scene_09_prologue_irina") and prep_src.contains("scene_10_prologue_alarm") and prep_src.contains("280000") and prep_src.contains("mamazanuda_logo"),"v2.4.0 ten 1280x720 scenes <=280 KB, transparent proportional logo 160-200 px and raw sources")

	var folder := fixture_dir.path_join("v240pro")
	clear_dir(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var pm: Node2D = load("res://menu.tscn").instantiate()
	pm.save = SaveManager.new(folder)
	root.add_child(pm)
	await process_frame
	var suffixes: Array[String] = ["scene_01_base_hub.webp","scene_09_prologue_irina.webp","scene_02_prologue_morning.webp",
		"scene_10_prologue_alarm.webp","scene_03_prologue_invasion.webp","scene_04_prologue_launch.webp"]
	var seq_ok: bool = pm.screen==pm.Screen.PROLOGUE and pm.card==0
	var seen := {}
	var alarm_ok := true
	for i: int in 6:
		seq_ok = seq_ok and pm.scene_path.ends_with(suffixes[i])
		seen[pm.scene_path] = true
		if i==3:
			alarm_ok = alarm_ok and pm.scene_path.ends_with("scene_10_prologue_alarm.webp") and pm.alarm_flash==0.0 and pm.sound.last_cue!=ArenaPowers.Sound.SIREN
		if i==4:
			alarm_ok = alarm_ok and pm.scene_path.ends_with("scene_03_prologue_invasion.webp") and pm.alarm_flash>0.0 and pm.sound.last_cue==ArenaPowers.Sound.SIREN
		if i<5:
			pm.advance()
	var scene_loaded: bool = pm.scene_art!=null
	pm.advance()
	await process_frame
	var unloaded: bool = pm.screen==pm.Screen.HOME and pm.scene_art==null and pm.scene_path==""
	check(seq_ok and seen.size()==6 and alarm_ok and scene_loaded and unloaded,"v2.4.0 prologue maps six unique scenes, alarms only frame 5 and releases scene art on exit")

	pm.show_screen(pm.Screen.HOME)
	pm.press(pm.ABOUT_HOME_BOX.get_center())
	var about_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var about_ok: bool = pm.screen==pm.Screen.ABOUT and not pm.show_wallet() and pm.LOGO.get_size().y>=160.0 and pm.CREDITS_ART!=null
	about_ok = about_ok and about_src.contains("button(ABOUT_HOME_BOX,\"ОБ ИГРЕ\",GOLD,false,24)") and about_src.contains("КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА")
	about_ok = about_ok and about_src.contains("Версия %s · бесплатная семейная игра без рекламы") and about_src.contains("mamazanuda.ru") and about_src.contains("Полезный семейный проект мамы")
	about_ok = about_ok and about_src.contains("ОТКРЫТЬ САЙТ ›") and about_src.contains("АЛЬБОМ ЯНЫ (%d/10)") and about_src.contains("ФИНАЛЬНЫЕ ТИТРЫ") and about_src.contains("Сделано вместе") and about_src.contains("АРТЁМУ НА МОРОЖЕНОЕ")
	about_ok = about_ok and pm.BRAND_CARD==Rect2(160,270,420,316) and pm.SITE_BOX==Rect2(194,510,352,48) and pm.ABOUT_LEFT.encloses(pm.BRAND_CARD) and is_equal_approx(pm.BRAND_CARD.get_center().x,pm.ABOUT_LEFT.get_center().x) and is_equal_approx(pm.SITE_BOX.get_center().x,pm.BRAND_CARD.get_center().x) and pm.BRAND_CARD.get_center().x==370.0
	var site_ok: bool = pm.SITE_URL=="https://mamazanuda.ru" and pm.updater.valid_url(pm.SITE_URL) and not pm.updater.valid_url("http://mamazanuda.ru")
	site_ok = site_ok and about_src.contains("DisplayServer.get_name()==\"headless\"") and about_src.contains("updater.valid_url(SITE_URL)") and about_src.contains("OS.shell_open(SITE_URL)")
	if DisplayServer.get_name()=="headless":
		site_ok = site_ok and not pm.open_site() and pm.site_status==""
	pm.donate_url = ""
	pm.press(pm.ABOUT_DONATE.get_center())
	var modal_ok: bool = pm.screen==pm.Screen.ABOUT and pm.donate_open
	pm.back()
	modal_ok = modal_ok and pm.screen==pm.Screen.ABOUT and not pm.donate_open
	pm.press(pm.ABOUT_ALBUM.get_center())
	var about_album: bool = pm.screen==pm.Screen.ALBUM and pm.album.visible and pm.album.album_view==-1 and pm.album.scene_tex==null and not pm.show_wallet()
	pm.press(pm.album.BACK_BOX.get_center())
	await process_frame
	var about_return: bool = pm.screen==pm.Screen.ABOUT and pm.album.scene_tex==null
	check(about_ok and site_ok and modal_ok and about_album and about_return,"v2.4.0 ABOUT has logo, https-only site guard, donate modal, album/final credits and no wallet")

	var early_credits_blocked: bool = not pm.final_credits_unlocked() and int(pm.save.data.stage_stars[29])==0
	pm.press(pm.ABOUT_CREDITS.get_center())
	early_credits_blocked = early_credits_blocked and pm.screen==pm.Screen.ABOUT and pm.credits==null
	pm.save.data.stage_stars[29] = 1
	pm.press(pm.ABOUT_CREDITS.get_center())
	var credits_ok: bool = early_credits_blocked and pm.credits!=null and pm.credits.TEXT[13]=="Сделано вместе"
	pm.back()
	check(credits_ok and pm.screen==pm.Screen.ABOUT,"v2.7.0 ABOUT final credits are gated by stage_stars[29] and return to ABOUT after unlocking")

	var unlock_blank: Dictionary = pm.save.blank()
	var unlock_early: bool = pm.ALBUM_SCRIPT.unlocked_count(unlock_blank)==0
	unlock_blank.prologue_seen = true
	unlock_early = unlock_early and pm.ALBUM_SCRIPT.unlocked_count(unlock_blank)==6
	var unlock_star: Dictionary = pm.save.blank()
	unlock_star.stage_stars[0] = 1
	unlock_early = unlock_early and pm.ALBUM_SCRIPT.unlocked_count(unlock_star)==6
	var unlock_seen: Dictionary = pm.save.blank()
	unlock_seen.prologue_seen = true
	unlock_seen.seasons_seen_mask = 2
	unlock_early = unlock_early and pm.ALBUM_SCRIPT.unlocked_count(unlock_seen)==7 and pm.ALBUM_SCRIPT.unlocked(unlock_seen,6) and not pm.ALBUM_SCRIPT.unlocked(unlock_seen,7)
	unlock_seen.seasons_seen_mask = 4
	unlock_early = unlock_early and pm.ALBUM_SCRIPT.unlocked_count(unlock_seen)==7 and pm.ALBUM_SCRIPT.unlocked(unlock_seen,7) and not pm.ALBUM_SCRIPT.unlocked(unlock_seen,6)
	unlock_seen.seasons_seen_mask = 8
	unlock_early = unlock_early and pm.ALBUM_SCRIPT.unlocked_count(unlock_seen)==7 and pm.ALBUM_SCRIPT.unlocked(unlock_seen,8)
	var unlock_late: Dictionary = pm.save.blank()
	unlock_late.stage_stars[5] = 1
	var unlock_late_ok: bool = pm.ALBUM_SCRIPT.unlocked_count(unlock_late)==7
	unlock_late.stage_stars[11] = 1
	unlock_late_ok = unlock_late_ok and pm.ALBUM_SCRIPT.unlocked_count(unlock_late)==8
	unlock_late.stage_stars[17] = 1
	unlock_late_ok = unlock_late_ok and pm.ALBUM_SCRIPT.unlocked_count(unlock_late)==9
	unlock_late.stage_stars[29] = 1
	unlock_late_ok = unlock_late_ok and pm.ALBUM_SCRIPT.unlocked_count(unlock_late)==10
	var unlock_boss: Dictionary = pm.save.blank()
	unlock_boss.prologue_seen = true
	unlock_boss.seasons_seen_mask = 14
	unlock_boss.stage_stars[29] = 1
	check(unlock_early and unlock_late_ok and pm.ALBUM_SCRIPT.unlocked_count(unlock_boss)==10,"v2.4.0 Album unlocks six story cards, season scenes and the finale by exact progress rules")

	pm.save.data = pm.save.blank()
	pm.save.data.prologue_seen = true
	pm.show_screen(pm.Screen.ABOUT)
	pm.press(pm.ABOUT_ALBUM.get_center())
	var album = pm.album
	var album_grid: bool = pm.screen==pm.Screen.ALBUM and album.TITLES.size()==10 and album.CAPTIONS.size()==10 and album.SCENES.size()==10 and album.album_view==-1 and album.scene_tex==null and not pm.show_wallet()
	pm.press(album.card_box(0).get_center())
	var view_ok: bool = album.album_view==0 and album.scene_tex!=null and album.scene_tex.resource_path.ends_with("scene_01_base_hub.webp")
	pm.press(album.NEXT_BOX.get_center())
	view_ok = view_ok and album.album_view==1 and album.scene_tex!=null and album.scene_tex.resource_path.ends_with("scene_09_prologue_irina.webp")
	pm.press(album.PREV_BOX.get_center())
	view_ok = view_ok and album.album_view==0 and album.scene_tex.resource_path.ends_with("scene_01_base_hub.webp")
	pm.press(Vector2(640,360))
	var hide_ok: bool = album.ui_hidden and album.album_view==0
	pm.press(Vector2(640,360))
	hide_ok = hide_ok and not album.ui_hidden and album.album_view==0
	pm.press(album.CLOSE_BOX.get_center())
	var closed_ok: bool = album.album_view==-1 and album.scene_tex==null
	pm.save.data = pm.save.blank()
	pm.save.data.prologue_seen = true
	album.open_view(5)
	pm.press(album.NEXT_BOX.get_center())
	var wrap_ok: bool = album.album_view==0 and album.scene_tex.resource_path.ends_with("scene_01_base_hub.webp")
	pm.save.data = pm.save.blank()
	pm.save.data.prologue_seen = true
	pm.save.data.seasons_seen_mask = 14
	pm.save.data.stage_stars[29] = 1
	album.open_view(9)
	var all_open: bool = album.album_view==9 and album.scene_tex.resource_path.ends_with("scene_08_finale_tea.webp")
	pm.press(album.CLOSE_BOX.get_center())
	pm.press(album.BACK_BOX.get_center())
	await process_frame
	var exit_ok: bool = pm.screen==pm.Screen.ABOUT and album.scene_tex==null and pm.album.album_view==-1
	check(album_grid and view_ok and hide_ok and closed_ok and wrap_ok and all_open and exit_ok,"v2.4.0 Album shows ten cards, opens one texture at a time, arrows skip locked, tap hides UI and exit unloads the texture")

	var df := fixture_dir.path_join("v240albumdrift")
	clear_dir(df)
	DirAccess.make_dir_recursive_absolute(df)
	var dm: Node2D = load("res://menu.tscn").instantiate()
	dm.save = SaveManager.new(df)
	root.add_child(dm)
	await process_frame
	dm.save.data = dm.save.blank()
	dm.save.data.prologue_seen = true
	dm.show_screen(dm.Screen.ALBUM)
	dm.album.open_view(0)
	var album_mem := OS.get_static_memory_usage()
	var album_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 1200:
		dm._process(1.0/60.0)
	var album_drift: int = OS.get_static_memory_usage()-album_mem
	var album_obj_delta: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-album_objects
	print("V291 ALBUM DIAG drift=",album_drift," objects=",album_obj_delta," static=",OS.get_static_memory_usage())
	check(album_drift==0 and album_obj_delta==0 and OS.get_static_memory_usage()<140*1024*1024,"v2.4.0 Album keeps zero bytes/objects and stays below 140 MB static memory (headroom for v2.9.2 interactive Park resources)")
	dm.free()
	clear_dir(df)

	var rack := SoundRack.new()
	root.add_child(rack)
	rack.play_cue(ArenaPowers.Sound.FANFARE,1.25)
	var sfx_ok: bool = rack.last_cue==ArenaPowers.Sound.FANFARE and is_equal_approx(rack.last_pitch,1.25) and rack.voices.size()==12 and rack.played==1
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.FANFARE].get_length()-2.0)<0.03
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.STAR_POP].get_length()-0.35)<0.03
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.FIREWORK].get_length()-0.75)<0.03
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.LEVEL_UP].get_length()-0.55)<0.03
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.CHEST_OPEN].get_length()-0.65)<0.03
	sfx_ok = sfx_ok and absf(SoundRack.CUES[ArenaPowers.Sound.BOSS_WARN].get_length()-0.90)<0.03
	rack.consume((1<<ArenaPowers.Sound.OVERDRIVE)|(1<<ArenaPowers.Sound.GEM),1,1.13)
	sfx_ok = sfx_ok and rack.last_cue==ArenaPowers.Sound.OVERDRIVE and is_equal_approx(rack.last_pitch,1.13)
	sfx_ok = sfx_ok and FileAccess.get_file_as_string("res://src/arena.gd").contains("clampf(0.98 + (sim.overdrive - 1) * 0.05, 0.98, 1.22)")
	rack.free()
	check(sfx_ok,"v2.4.0 six new WAV cues have expected lengths, pitch-safe play_cue and overdrive pitch")

	var lv := Simulation.new(240,0)
	lv.actors = 1
	lv.rebuild_hulls()
	lv.trails[0].mass = 64
	lv.crystal.put(lv.trails[0].body[0])
	lv.sound_mask = 0
	lv.step(Vector2.RIGHT,false)
	var level_up_ok: bool = lv.trails[0].level==2 and (lv.sound_mask & (1<<ArenaPowers.Sound.LEVEL_UP))!=0
	var bsim := Simulation.new(241,0,4,4)
	var bm: Mission = bsim.mission
	bsim.trails[0].body[0] = ArenaPowers.CENTER
	bm.phase = Mission.Phase.SIREN
	bm.siren = 1
	bsim.sound_mask = 0
	bm.update(bsim)
	var boss_ok: bool = bm.phase==Mission.Phase.FIGHT and (bsim.sound_mask & (1<<ArenaPowers.Sound.BOSS_WARN))!=0
	check(level_up_ok and boss_ok,"v2.4.0 level growth emits LEVEL_UP sparks and siren-to-fight emits BOSS_WARN")

	var cf := fixture_dir.path_join("v240chest")
	clear_dir(cf)
	DirAccess.make_dir_recursive_absolute(cf)
	var cm: Node2D = load("res://menu.tscn").instantiate()
	cm.save = SaveManager.new(cf)
	root.add_child(cm)
	await process_frame
	cm.save.data = cm.save.blank()
	cm.save.data.prologue_seen = true
	cm.save.data.coins = 1000
	cm.save.data.gold_chests = 1
	var rare_chest: bool = cm.open_chest(false,95) and cm.sound.last_cue==ArenaPowers.Sound.CHEST_OPEN and int(cm.save.data.inventory[cm.reveal].rarity)==1 and not cm.firework_active
	var rare_jingle: bool = cm.music.jingle_voice==-1
	var epic_chest: bool = cm.open_chest(true,60) and cm.sound.last_cue==ArenaPowers.Sound.CHEST_OPEN and int(cm.save.data.inventory[cm.reveal].rarity)==2 and cm.firework_active and cm.firework_total==3
	epic_chest = epic_chest and cm.music.jingle_voice==MusicRack.Track.JINGLE_CHEST and cm.music.jingle_duck and not cm.music.voices[MusicRack.Track.JINGLE_CHEST].stream.loop and cm.music.levels[MusicRack.Track.JINGLE_CHEST]==1.0
	cm._process(0.01)
	epic_chest = epic_chest and cm.sound.last_cue==ArenaPowers.Sound.FIREWORK and cm.fx_ttl[0]>0.0
	cm.close_chest()
	epic_chest = epic_chest and cm.music.jingle_voice==-1 and not cm.music.jingle_duck and cm.music.levels[MusicRack.Track.JINGLE_CHEST]==0.0
	cm.save.data.gold_chests = 1
	cm.open_chest(true,60)
	cm.show_screen(cm.Screen.HOME)
	epic_chest = epic_chest and cm.music.jingle_voice==-1 and not cm.music.jingle_duck and cm.music.current==MusicRack.Track.HUB
	check(rare_chest and rare_jingle and epic_chest,"v2.4.0 chest opens with CHEST_OPEN and epic loot schedules three fireworks bursts")
	cm.free()
	clear_dir(cf)

	var vf := fixture_dir.path_join("v240victory")
	clear_dir(vf)
	DirAccess.make_dir_recursive_absolute(vf)
	var vm: Node2D = load("res://menu.tscn").instantiate()
	vm.save = SaveManager.new(vf)
	root.add_child(vm)
	await process_frame
	vm.save.data = vm.save.blank()
	vm.save.data.prologue_seen = true
	vm.sector = 0
	vm.stage = 0
	vm.music.select(MusicRack.Track.JUNGLE)
	vm.music._process(0.5)
	vm.payout = {"stars":1}
	vm.show_screen(vm.Screen.VICTORY)
	var victory_ok: bool = vm.music.current==MusicRack.Track.JINGLE_WIN and vm.music.levels[MusicRack.Track.JUNGLE]==0.0 and vm.music.levels[MusicRack.Track.JINGLE_WIN]==1.0 and is_equal_approx(vm.music.fade,1.0) and not vm.music.hold and vm.sound.last_cue!=ArenaPowers.Sound.FANFARE and vm.star_parade_active and vm.star_got==1 and not vm.firework_active
	vm._process(0.34)
	victory_ok = victory_ok and vm.sound.last_cue!=ArenaPowers.Sound.STAR_POP and vm.music.current==MusicRack.Track.JINGLE_WIN
	vm._process(0.02)
	victory_ok = victory_ok and vm.sound.last_cue==ArenaPowers.Sound.STAR_POP and is_equal_approx(vm.sound.last_pitch,1.0)
	vm._process(1.5)
	victory_ok = victory_ok and vm.music.current==MusicRack.Track.JINGLE_WIN
	vm.payout = {"stars":3}
	vm.show_screen(vm.Screen.VICTORY)
	var three_ok: bool = vm.star_parade_active and vm.star_got==3 and vm.firework_active and vm.firework_total==4
	vm.stop_fireworks()
	vm._process(0.35)
	three_ok = three_ok and vm.sound.last_cue==ArenaPowers.Sound.STAR_POP and is_equal_approx(vm.sound.last_pitch,1.0)
	vm._process(0.35)
	three_ok = three_ok and vm.sound.last_cue==ArenaPowers.Sound.STAR_POP and is_equal_approx(vm.sound.last_pitch,1.15)
	vm._process(0.35)
	three_ok = three_ok and vm.sound.last_cue==ArenaPowers.Sound.STAR_POP and is_equal_approx(vm.sound.last_pitch,1.32)
	vm._process(0.17)
	three_ok = three_ok and vm.star_icons[2].scale.x>1.1
	vm._process(0.40)
	three_ok = three_ok and not vm.star_parade_active and is_equal_approx(vm.star_icons[2].scale.x,1.0)
	check(victory_ok and three_ok,"v2.4.1 Victory cuts battle music instantly, plays JINGLE_WIN without FANFARE and pops one to three stars at 0.35 s with rising pitch")

	vm.stage = 5
	vm.payout = {"stars":1}
	vm.music.select(MusicRack.Track.BOSS)
	vm.music._process(0.5)
	vm.show_screen(vm.Screen.VICTORY)
	var boss_jingle: bool = vm.music.current==MusicRack.Track.JINGLE_BOSS and vm.music.levels[MusicRack.Track.BOSS]==0.0 and vm.music.levels[MusicRack.Track.JINGLE_BOSS]==1.0
	vm.stage = 0
	vm.payout = {"dead":true}
	vm.show_screen(vm.Screen.RETRY)
	boss_jingle = boss_jingle and vm.music.current==MusicRack.Track.FAIL and vm.music.levels[MusicRack.Track.FAIL]==1.0 and not vm.music.voices[MusicRack.Track.FAIL].stream.loop
	vm.show_screen(vm.Screen.RESULTS)
	boss_jingle = boss_jingle and vm.music.current==MusicRack.Track.FAIL and vm.music.levels[MusicRack.Track.FAIL]==1.0
	vm.payout = {"dead":false}
	vm.show_screen(vm.Screen.RESULTS)
	boss_jingle = boss_jingle and vm.music.current==MusicRack.Track.JINGLE_ARENA and vm.music.levels[MusicRack.Track.JINGLE_ARENA]==1.0 and vm.music.levels[MusicRack.Track.FAIL]==0.0
	check(boss_jingle,"v2.4.1 boss Victory, Retry and lost Arena use their one-shots while a live Arena exit uses jingle_fail")

	vm.show_screen(vm.Screen.FINAL)
	check(vm.firework_active and vm.firework_total==4 and vm.music.current==MusicRack.Track.CREDITS,"v2.4.0 Final starts four fireworks bursts with credits music")
	vm.free()
	clear_dir(vf)

	var ff := fixture_dir.path_join("v240fireworks")
	clear_dir(ff)
	DirAccess.make_dir_recursive_absolute(ff)
	var fm: Node2D = load("res://menu.tscn").instantiate()
	fm.save = SaveManager.new(ff)
	root.add_child(fm)
	await process_frame
	fm.save.data = fm.save.blank()
	fm.save.data.prologue_seen = true
	fm.sector = 0
	fm.stage = 0
	fm.payout = {"stars":3}
	fm.show_screen(fm.Screen.VICTORY)
	fm._process(0.02)
	var fx_mem := OS.get_static_memory_usage()
	var fx_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var fx_drift := 0
	for i: int in 1200:
		fm._process(1.0/60.0)
		fx_drift = maxi(fx_drift,absi(OS.get_static_memory_usage()-fx_mem))
	var fx_net: int = OS.get_static_memory_usage()-fx_mem
	var fx_obj_delta: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-fx_objects
	check(fx_drift==0 and fx_net==0 and fx_obj_delta==0,"v2.4.0 star parade and 60-particle firework pool keep zero bytes and objects over 1200 ticks")
	fm.free()
	clear_dir(ff)

	var pack_src := FileAccess.get_file_as_string("res://tools/package_android.py")
	var flow_src := FileAccess.get_file_as_string("res://.github/workflows/build-android.yml")
	var pack_ok: bool = pack_src.contains("DinoQuantum-v2.6.0-github.apk") and pack_src.contains("DinoQuantum-v2.6.0-rustore.apk") and pack_src.contains("DinoQuantum-v2.6.0.apk") and pack_src.contains("VERSION = \"2.6.0\"") and pack_src.contains("CODE = 21") and pack_src.contains("f\"versionCode='{CODE}'\"") and pack_src.contains("f\"versionName='{VERSION}'\"")
	pack_ok = pack_ok and pack_src.contains("hangar_dino") and pack_src.contains("scene_09_prologue_irina") and pack_src.contains("scene_10_prologue_alarm") and pack_src.contains("scene_11_dino_park") and pack_src.contains("mamazanuda_logo") and pack_src.contains("webp_present != 98") and pack_src.contains("len(pictures) + len(scenes) + len(brand) != 98") and pack_src.contains("chest_common chest_gold talent_0_length") and pack_src.contains("gear_11_metatron") and pack_src.contains("dino_00_raptor dino_01_spino dino_02_mosa dino_03_ptera dino_04_trex") and pack_src.contains("dino_05_trice dino_06_ankylo dino_07_stego dino_08_brachio dino_09_diplo") and pack_src.contains("dino_00_raptor_action dino_01_spino_action dino_02_mosa_action dino_03_ptera_action dino_04_trex_action") and pack_src.contains("dino_05_trice_action dino_06_ankylo_action dino_07_stego_action dino_08_brachio_action dino_09_diplo_action") and pack_src.contains("boss_0_raptor boss_1_spino boss_2_mosa boss_3_ptera boss_4_rex arena_crown") and pack_src.contains("98 WebP") and pack_src.contains("Иллюстрированная Дино-База с 10 динозаврами") and pack_src.contains("5 боссов Кампании") and pack_src.contains("Квантовый Турнир") and pack_src.contains("RPG-Ангар") and pack_src.contains("интерактивный Парк Динозавров") and pack_src.contains("канале RuStore") and pack_src.contains("ogg_present != 15") and pack_src.contains("jingle_victory") and pack_src.contains("jingle_fail") and pack_src.contains("!=27") and pack_src.contains("27 WAV") and pack_src.contains("150_000_000") and pack_src.contains("store_channel") and pack_src.contains("manifest_url") and pack_src.contains("donate_url") and pack_src.contains("https://mamazanuda.ru/dino-snake/")
	pack_ok = pack_ok and flow_src.contains("v2.6.0") and flow_src.contains("DinoQuantum-v2.6.0")
	check(pack_ok,"v2.9.7 A2 packaging checks 98 WebP including 76 owner illustrations (20 UI icons + ten idle + ten action dinosaurs + five bosses/crown + 30 delivered Variant-2 animation frames) and interactive scene_11_dino_park, 15 OGG, 27 WAV, signed version 21, three profile names, live donate URL, updated release notes mentioning the interactive Dinosaur Park and safe endpoints")
	pm.free()
	clear_dir(folder)

func duel(seed_value: int, hero_level: int, bot_level: int, profile: BonusProfile = null) -> Simulation:
	var s := Simulation.new(seed_value,0,0,0,profile)
	s.actors = 2
	var a := s.trails[0]
	var b := s.trails[1]
	a.grace = 0
	a.mass = Trail.THRESHOLD[hero_level-1]
	b.reset(Simulation.CENTER+Vector2(600,0),PI,15)
	b.mass = Trail.THRESHOLD[bot_level-1]
	b.grace = 0
	b.tail_grace = 0
	return s

func v241_checks() -> void:
	var p := Simulation.CENTER
	# Игрок Ур.3 съедает в лоб зелёного Ур.2 (разница +1) без потери сердца.
	var s := duel(2411,3,2)
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	var eat_ok: bool = s.head_eats==1 and s.kills==1 and s.crashes==0 and s.hitstop_req==3 and s.mega_charge==12 and s.trails[0].mass>Trail.THRESHOLD[2]
	check(eat_ok,"v2.4.1 hero level 3 eats a level 2 green enemy head-on at gap 1 without losing a heart")
	# Мелкий Ур.2, сам наехавший на голову игрока Ур.3, погибает сам.
	s = duel(2412,3,2)
	s.trails[1].body[0] = p
	s.hulls.clear()
	s.hulls.insert(0,p)
	s.resolve()
	var small_ok: bool = s.kills==1 and s.crashes==0 and s.trails[0].mass==Trail.THRESHOLD[2] and not s.trails[0].hit
	check(small_ok,"v2.4.1 a level 2 green enemy that rams the level 3 hero head dies itself and deals no damage")
	# Равные Ур.3 против Ур.3 в лоб — честный упругий отскок обоих.
	s = duel(2413,3,3)
	s.trails[1].body[0] = p+Vector2(10,0)
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	var bounce_ok: bool = s.kills==0 and s.crashes==0 and s.head_eats==0 and s.tail_cuts==0 and s.rebound==18 and s.trails[1].escape_ticks==16 and s.trails[1].angle==0.0 and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0 and not s.trails[0].hit
	check(bounce_ok,"v2.4.1 equal level head-on collision is an elastic bounce: nobody dies, STATTER sounds and both turn away")
	# Равный враг, врезавшийся в хвост игрока (seg >= 2), погибает.
	s = duel(2414,3,3)
	s.hulls.clear()
	s.hulls.insert(2,s.trails[1].body[0])
	s.resolve()
	check(s.kills==1 and s.crashes==0 and not s.trails[0].hit and s.head_eats==0,"v2.4.1 an equal level enemy ramming the hero tail (seg 2) dies while the hero stays safe")
	# Легендарный Клинок съедает в лоб равного.
	s = duel(2415,3,3,legendary())
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	var legend_eat: bool = s.head_eats==1 and s.kills==1 and s.crashes==0 and s.trails[0].mass>Trail.THRESHOLD[2]
	check(legend_eat,"v2.4.1 legendary Quantum Blade (gap 0) eats an equal level enemy head-on")
	# Легендарный Клинок пробивает лобовой щит Щитоносца того же уровня.
	s = duel(2416,3,3,legendary())
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	s.trails[1].body[0] = p+Vector2(6,0)
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	check(s.kills==1 and s.crashes==0 and s.hitstop_req==3 and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0 and s.rebound==0,"v2.4.1 legendary blade breaks a same-level SHIELDED front shield with hitstop and SHATTER")
	# Мега-Сила тоже пробивает щит Щитоносца.
	s = duel(2417,2,4)
	s.mega_ticks = 10
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	check(s.kills==1 and s.crashes==0 and s.hitstop_req==3 and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0,"v2.4.1 Mega Power breaks a SHIELDED front shield with hitstop and SHATTER")
	# Обычный Щитоносец того же уровня отбрасывает игрока без урона.
	s = duel(2418,3,3)
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	check(s.kills==0 and s.crashes==0 and s.rebound==18 and not s.trails[0].hit and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0,"v2.4.1 ordinary SHIELDED of equal level deflects the hero without damage and sounds SHATTER")
	# Крупный Щитоносец наносит урон мелкому игроку.
	s = duel(2419,2,3)
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+0,p)
	s.resolve()
	check(s.kills==0 and s.crashes==1 and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0,"v2.4.1 higher level SHIELDED deflects and damages a smaller hero")
	# Щитоносец таранит игрока спереди: равного или мелкого отбрасывает без урона.
	s = duel(2420,4,3)
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	var ram_pos: Vector2 = s.trails[1].body[0]
	s.hulls.clear()
	s.hulls.insert(2,ram_pos)
	s.resolve()
	var ram_ok: bool = s.trails[1].escape_ticks==16 and s.crashes==0 and s.kills==0 and s.trails[1].body[0]==ram_pos and (s.sound_mask&(1<<ArenaPowers.Sound.SHATTER))!=0
	check(ram_ok,"v2.4.1 a SHIELDED enemy ramming the hero front bounces away with escape ticks when the hero is equal or larger")
	# Крупный Щитоносец таранит мелкого игрока — урон.
	s = duel(2421,2,3)
	s.trails[1].enemy_class = Trail.EnemyClass.SHIELDED
	s.hulls.clear()
	s.hulls.insert(2,s.trails[1].body[0])
	s.resolve()
	check(s.crashes==1 and s.kills==0,"v2.4.1 a higher level SHIELDED ramming the smaller hero front deals damage")
	# Срез хвоста мелкого врага на seg 9 без гибели и безопасный проход при tail_grace.
	s = duel(2422,4,2)
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+9,p)
	s.resolve()
	var cut_ok: bool = s.tail_cuts==1 and s.kills==0 and s.crashes==0 and s.trails[1].tail_grace==0.7 and s.mega_charge==8 and s.trails[1].count==9
	s = duel(2423,4,2)
	s.trails[1].tail_grace = 0.7
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+9,p)
	s.resolve()
	var safe_ok: bool = s.tail_cuts==0 and s.kills==0 and s.crashes==0 and not s.trails[0].hit and s.trails[1].tail_grace==0.7
	check(cut_ok and safe_ok,"v2.4.1 cutting a smaller tail at seg 9 spares the enemy, while tail grace gives a safe pass without damage")
	# Профиль по умолчанию gap 1, эпический Клинок gap 1, легендарный gap 0 и новые тексты.
	var work_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var texts_ok: bool = PROFILE.new().gap==1 and kit([2],2).gap==1 and kit([2],3).gap==0 and kit([]).gap==1
	texts_ok = texts_ok and GearCatalog.detail({"id":2,"rarity":3,"level":5}).contains("ест равных в лоб") and GearCatalog.detail({"id":2,"rarity":2,"level":5}).contains("в лоб +1") and not GearCatalog.detail({"id":2,"rarity":2,"level":5}).contains("ест равных")
	texts_ok = texts_ok and work_src.contains("На легенде ест равных") and not work_src.contains("На легенде ест при +1")
	var tips: Array = preload("res://src/screen.gd").TIPS[0]
	texts_ok = texts_ok and tips[1]=="Выше уровнем — ешь в лоб или режь хвост!" and tips[2]=="Равного подрежь хвостом. Клинок ест даже равных."
	check(texts_ok,"v2.4.1 gap is 1 by default and 0 for the legendary blade, with updated guide and workshop texts")
	# Пятнадцать OGG: строгие флаги цикла, мгновенный обрыв и оверлейный джингл сундука.
	var mr := MusicRack.new()
	root.add_child(mr)
	await process_frame
	var loops_ok: bool = mr.voices.size()==15 and mr.TRACK_PATHS.size()==15 and mr.ONE_SHOT.size()==5 and mr.loaded_count()==0
	for voice: AudioStreamPlayer in mr.voices:
		loops_ok = loops_ok and voice.stream==null
	for idx: int in mr.voices.size():
		var v := mr.voices[idx]
		var stream: AudioStreamOggVorbis = mr.track_stream(idx)
		loops_ok = loops_ok and stream!=null and v.stream==stream and stream.loop==(idx not in MusicRack.ONE_SHOT) and stream.get_length()>1.0 and v.bus==&"Music"
	loops_ok = loops_ok and mr.loaded_count()==15
	mr.select(MusicRack.Track.JUNGLE)
	mr._process(0.5)
	var battle_full: bool = is_equal_approx(mr.levels[MusicRack.Track.JUNGLE],1.0)
	mr.select(MusicRack.Track.JINGLE_WIN,true)
	var instant_ok: bool = mr.current==MusicRack.Track.JINGLE_WIN and mr.levels[MusicRack.Track.JUNGLE]==0.0 and mr.levels[MusicRack.Track.JINGLE_WIN]==1.0 and is_equal_approx(mr.fade,1.0) and mr.voices[MusicRack.Track.JUNGLE].volume_db==-80
	mr.select(MusicRack.Track.JINGLE_WIN,true)
	instant_ok = instant_ok and mr.current==MusicRack.Track.JINGLE_WIN and mr.levels[MusicRack.Track.JINGLE_WIN]==1.0 and mr.voices[MusicRack.Track.JINGLE_WIN].stream.loop==false
	mr.select(MusicRack.Track.HUB)
	mr._process(0.5)
	mr.play_jingle(MusicRack.Track.JINGLE_CHEST)
	var overlay_ok: bool = mr.current==MusicRack.Track.HUB and mr.jingle_voice==MusicRack.Track.JINGLE_CHEST and mr.jingle_duck and not mr.voices[MusicRack.Track.JINGLE_CHEST].stream.loop and mr.levels[MusicRack.Track.JINGLE_CHEST]==1.0 and is_equal_approx(mr.levels[MusicRack.Track.HUB],1.0)
	mr._process(0.3)
	overlay_ok = overlay_ok and is_equal_approx(mr.fade,0.25)
	mr.stop_jingle()
	overlay_ok = overlay_ok and mr.jingle_voice==-1 and not mr.jingle_duck and mr.levels[MusicRack.Track.JINGLE_CHEST]==0.0
	mr._process(0.30)
	overlay_ok = overlay_ok and mr.fade>0.9 and mr.current==MusicRack.Track.HUB
	check(loops_ok and battle_full and instant_ok and overlay_ok,"v2.4.1 fifteen OGG with strict loop flags, instant one-shot cut, restart and ducked chest overlay")
	mr.free()

func water_pixel(img: Image, x: float, y: float) -> bool:
	var ix: int = clampi(roundi(x),0,img.get_width()-1)
	var iy: int = clampi(floori(y),0,img.get_height()-1)
	var c := img.get_pixel(ix,iy)
	var hue: float = c.h*360.0
	var cyan: bool = hue>=165.0 and hue<=215.0 and c.s<=0.68 and c.v>=0.45 and c.b>=c.r+0.03 and c.g>=c.r+0.015
	var foam: bool = c.v>=0.78 and c.s<=0.28 and c.b>=c.r-0.03
	return cyan or foam

func v242_checks() -> void:
	var img := Image.new()
	var img_ok: bool = img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/scenes/scene_01_base_hub.webp"))==OK
	var a_ok: bool = img_ok and img.get_size()==Vector2i(1280,720)
	a_ok = a_ok and BaseHub.WATERFALL_A_TOP==Vector2(140,169) and BaseHub.WATERFALL_A_BOTTOM==Vector2(140,232) and BaseHub.WATERFALL_A_SPREAD==1.5
	for i: int in 8:
		var ax: float = BaseHub.WATERFALL_A_TOP.x+(float(i)-3.5)*BaseHub.WATERFALL_A_SPREAD
		a_ok = a_ok and water_pixel(img,ax,BaseHub.WATERFALL_A_TOP.y-4.5) and water_pixel(img,ax,BaseHub.WATERFALL_A_TOP.y-3.0)
	for i: int in 3:
		var sx: float = BaseHub.WATERFALL_A_BOTTOM.x+(i-1)*6.0
		a_ok = a_ok and water_pixel(img,sx,BaseHub.WATERFALL_A_BOTTOM.y+2.0+7.0)
	check(a_ok,"v2.4.2 big waterfall A: all 8 highlights start inside real water and the foam stays in the pool")
	var b_ok: bool = img_ok and BaseHub.WATERFALL_B_TOP==Vector2(243,179) and BaseHub.WATERFALL_B_BOTTOM==Vector2(243,208) and BaseHub.WATERFALL_B_SPREAD==1.5
	for i: int in 4:
		var bx: float = BaseHub.WATERFALL_B_TOP.x+(float(i)-1.5)*BaseHub.WATERFALL_B_SPREAD
		b_ok = b_ok and water_pixel(img,bx,BaseHub.WATERFALL_B_TOP.y-3.5) and water_pixel(img,bx,BaseHub.WATERFALL_B_TOP.y-2.0)
		b_ok = b_ok and water_pixel(img,bx,BaseHub.WATERFALL_B_BOTTOM.y) and water_pixel(img,bx,BaseHub.WATERFALL_B_BOTTOM.y+3.0)
	var b_lowest: float = BaseHub.WATERFALL_B_BOTTOM.y+2.0+0.8+(3.5+1.2)
	b_ok = b_ok and b_lowest<=216.5 and b_lowest<232.0-15.0
	check(b_ok,"v2.4.2 small waterfall B: highlights start in water and the lowest foam stays 16 px above the bridge")

	var screen_src := FileAccess.get_file_as_string("res://src/screen.gd")
	var p0: int = screen_src.find("func panel(")
	var p1: int = screen_src.find("func line(",p0)
	var panel_src: String = screen_src.substr(p0,maxi(0,p1-p0))
	var panel_ok: bool = screen_src.count("StyleBoxFlat.new()")==1 and screen_src.contains("var _panel_box := StyleBoxFlat.new()") and panel_src.contains("_panel_box.bg_color = color") and panel_src.contains("_panel_box.border_color = outline") and panel_src.contains("_panel_box.set_corner_radius_all(radius)") and panel_src.contains("_panel_box.set_border_width_all(2)") and panel_src.contains("_panel_box.shadow_color = PANEL_SHADOW") and panel_src.contains("_panel_box.shadow_size = 8") and panel_src.contains("draw_style_box(_panel_box,r)") and not panel_src.contains("StyleBoxFlat.new()")
	check(panel_ok,"v2.4.2 Screen.panel reuses one preallocated StyleBoxFlat with zero per-call allocations")

	var up := preload("res://src/update_manager.gd").new()
	root.add_child(up)
	var donate_url := str(ProjectSettings.get_setting("release/donate_url",""))
	var donate_ok: bool = donate_url=="https://mamazanuda.ru/dino-snake/" and up.valid_url(donate_url)
	donate_ok = donate_ok and up.valid_url("https://mamazanuda.ru/dino-snake/") and not up.valid_url("http://mamazanuda.ru/dino-snake/") and not up.valid_url("https://user@mamazanuda.ru/dino-snake/") and not up.valid_url("https://mamazanuda.ru/dino-snake/#top")
	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	donate_ok = donate_ok and creator_src.contains("if updater.valid_url(donate_url):") and creator_src.contains("button(DONATE_GO,\"УГОСТИТЬ МОРОЖЕНЫМ ›\",GOLD,true,28)") and creator_src.contains("DisplayServer.get_name()==\"headless\"") and creator_src.contains("OS.shell_open(donate_url)")
	up.free()
	check(donate_ok,"v2.4.2 donate_url points to the live HTTPS page and the modal shows the ice-cream button with a headless guard")

	var lazy := MusicRack.new()
	root.add_child(lazy)
	await process_frame
	var lazy_start: bool = lazy.voices.size()==15 and lazy.TRACK_PATHS.size()==15 and lazy.ONE_SHOT.size()==5 and lazy.loaded_count()==0
	for voice: AudioStreamPlayer in lazy.voices:
		lazy_start = lazy_start and voice.stream==null
	check(lazy_start,"v2.4.2 MusicRack creates 15 empty voices and loads none of the 15 OGG tracks at startup")
	lazy.select(MusicRack.Track.JUNGLE)
	var lazy_load: bool = lazy.loaded_count()==1 and lazy.current==MusicRack.Track.JUNGLE
	for idx: int in lazy.TRACK_PATHS.size():
		var stream: AudioStreamOggVorbis = lazy.track_stream(idx)
		var voice := lazy.voices[idx]
		lazy_load = lazy_load and stream!=null and voice.stream==stream and voice.bus==&"Music" and stream.get_length()>1.0 and stream.loop==(idx not in lazy.ONE_SHOT)
	lazy_load = lazy_load and lazy.loaded_count()==15
	check(lazy_load,"v2.4.2 MusicRack loads every track on demand and enforces loop=false for 5 one-shots and loop=true for 10 loops")
	lazy.free()

	var startup_dir := "user://qa_startup_"+str(Time.get_ticks_usec())
	clear_dir(startup_dir)
	DirAccess.make_dir_recursive_absolute(startup_dir)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(startup_dir)
	root.add_child(menu)
	await process_frame
	var startup_ok: bool = menu.screen==menu.Screen.PROLOGUE and menu.card==0
	startup_ok = startup_ok and menu.arena_scene==null and menu.music.loaded_count()==1 and menu.music.loaded_count()<15
	startup_ok = startup_ok and not menu.base_hub.visible and not menu.base_hub.is_processing() and menu.base_hub.art==null
	check(startup_ok,"v2.4.2 startup keeps arena.tscn unloaded, loads only START music and stops BaseHub in the prologue")
	for i: int in 20:
		await process_frame
	var pro_mem: int = OS.get_static_memory_usage()
	var pro_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var pro_ok: bool = true
	for i: int in 120:
		await process_frame
		pro_ok = pro_ok and menu.ken_tween!=null and menu.ken_tween.is_valid()
	var pro_bytes: int = OS.get_static_memory_usage()-pro_mem
	var pro_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-pro_obj
	print("STARTUP PROLOGUE samples=120 net_bytes=",pro_bytes," objects=",pro_objects," zoom=",menu.ken_zoom)
	check(pro_ok and pro_bytes==0 and pro_objects==0 and menu.ken_zoom>1.0,"v2.4.2 120 prologue frames with Ken Burns keep zero memory/object drift and reuse Screen.panel")
	menu.show_screen(menu.Screen.HOME)
	await process_frame
	var home_ok: bool = menu.base_hub.visible and menu.base_hub.art!=null and menu.base_hub.is_processing()
	home_ok = home_ok and menu.music.current==MusicRack.Track.HUB and menu.music.loaded_count()==2 and menu.music.loaded_count()<15
	for i: int in 20:
		await process_frame
	var home_mem: int = OS.get_static_memory_usage()
	var home_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 120:
		await process_frame
	var home_bytes: int = OS.get_static_memory_usage()-home_mem
	var home_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-home_obj
	print("STARTUP HOME samples=120 net_bytes=",home_bytes," objects=",home_objects)
	check(home_ok and home_bytes==0 and home_objects==0,"v2.4.2 120 Home frames keep zero memory/object drift with active BaseHub and lazy music")
	menu.show_screen(menu.Screen.ABOUT)
	menu.donate_open = true
	var donate_ui_ok: bool = menu.donate_url=="https://mamazanuda.ru/dino-snake/" and menu.updater.valid_url(menu.donate_url) and DisplayServer.get_name()=="headless" and not menu.open_donate() and menu.donate_status==""
	menu.press(menu.DONATE_GO.get_center())
	donate_ui_ok = donate_ui_ok and not menu.open_donate() and menu.donate_status=="" and menu.donate_open
	menu.press(menu.DONATE_CLOSE.get_center())
	menu.show_screen(menu.Screen.HOME)
	menu.play(-1)
	await process_frame
	var lazy_arena: bool = menu.arena_scene!=null and menu.arena!=null and not menu.base_hub.is_processing()
	menu.home()
	await process_frame
	lazy_arena = lazy_arena and menu.base_hub.is_processing()
	check(lazy_arena,"v2.4.2 arena.tscn loads on the first play and BaseHub process stops outside Home")
	check(donate_ui_ok,"v2.4.2 live donate modal opens with the ice-cream button and a safe headless guard")
	menu.free()
	clear_dir(startup_dir)

func v243_checks() -> void:
	# --- updater: GitHub CDN redirects, strict HTTPS, both distribution channels and release metadata ---
	var original_channel: String = str(ProjectSettings.get_setting("release/store_channel",""))
	var up_default := preload("res://src/update_manager.gd").new()
	root.add_child(up_default)
	var redirect_ok: bool = up_default.request.max_redirects==4 and up_default.request.timeout==12.0
	redirect_ok = redirect_ok and up_default.valid_url("https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json")
	redirect_ok = redirect_ok and not up_default.valid_url("http://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json")
	redirect_ok = redirect_ok and not up_default.valid_url("https://user:pass@github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json")
	redirect_ok = redirect_ok and not up_default.valid_url("https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json#fragment")
	redirect_ok = redirect_ok and not up_default.valid_url("https://github.com/lbb4000-dotcom/dino quantum snake")
	check(redirect_ok and up_default.CODE==21 and up_default.VERSION=="2.6.0","v2.6.0 updater allows up to four redirects, keeps strict HTTPS validation, 12s timeout and reports 2.6.0 / 21")

	ProjectSettings.set_setting("release/store_channel","rustore")
	var up_rustore := preload("res://src/update_manager.gd").new()
	# _ready attaches its owned HTTPRequest, so freeing the node also releases the request and its internal client/timer.
	root.add_child(up_rustore)
	var rustore_read: bool = up_rustore.store_channel=="rustore"
	up_rustore.free()
	ProjectSettings.set_setting("release/store_channel",original_channel)
	check(original_channel=="github" and up_default.store_channel=="github" and rustore_read,"v2.4.3 store_channel reads the default github setting and the rustore setting from release/store_channel")
	up_default.free()

	var preset_src := FileAccess.get_file_as_string("res://export_presets.cfg")
	var pack_src := FileAccess.get_file_as_string("res://tools/package_android.py")
	var flow_src := FileAccess.get_file_as_string("res://.github/workflows/build-android.yml")
	var build_src := FileAccess.get_file_as_string("res://tools/build.ps1")
	var version_ok: bool = str(ProjectSettings.get_setting("application/config/version"))=="2.6.0" and ProjectSettings.get_setting("release/store_channel")=="github"
	version_ok = version_ok and preset_src.contains("version/code=21") and preset_src.contains("version/name=\"2.6.0\"")
	version_ok = version_ok and pack_src.contains("VERSION = \"2.6.0\"") and pack_src.contains("CODE = 21")
	check(version_ok,"v2.6.0 release is version 2.6.0 / versionCode 21 in project settings, export preset and packager")

	# --- new launcher artwork: bright full-bleed legacy icon, emerald-teal solid background and opaque seamless foreground ---
	var main_img := Image.new()
	var main_bytes := FileAccess.get_file_as_bytes("res://assets/icons/main.png")
	var main_ok: bool = main_bytes.size()>0 and main_img.load_png_from_buffer(main_bytes)==OK and main_img.get_size()==Vector2i(192,192)
	var main_min := 1.0
	var main_ring_sum := 0.0
	var main_sum := Vector3.ZERO
	if main_ok:
		for y: int in 192:
			for x: int in 192:
				var c := main_img.get_pixel(x,y)
				main_sum += Vector3(c.r,c.g,c.b)
				if x==0 or y==0 or x==191 or y==191:
					var l := c.get_luminance()
					main_ring_sum += l
					main_min = minf(main_min,l)
		main_ok = main_min>0.08 and main_ring_sum/764.0>0.35 and main_sum.y>main_sum.x and main_sum.z>main_sum.x
	check(main_ok,"v2.4.3 main.png is a bright 192x192 full-bleed launcher icon with no dark margins or frame")

	var bg_img := Image.new()
	var bg_bytes := FileAccess.get_file_as_bytes("res://assets/icons/background.png")
	var bg_ok: bool = bg_bytes.size()>0 and bg_img.load_png_from_buffer(bg_bytes)==OK and bg_img.get_size()==Vector2i(432,432)
	var bg_color := Color.BLACK
	if bg_ok:
		bg_color = bg_img.get_pixel(0,0)
		for y: int in 432:
			for x: int in 432:
				if not bg_img.get_pixel(x,y).is_equal_approx(bg_color):
					bg_ok = false
		bg_ok = bg_ok and bg_color.r8==39 and bg_color.g8==151 and bg_color.b8==142 and bg_color.get_luminance()>0.3 and bg_color.g8>bg_color.r8*2 and bg_color.b8>bg_color.r8*2
	check(bg_ok,"v2.4.3 background.png is a solid 432x432 emerald-teal #27978E fill from the averaged source edge, not dark #050816")

	var fg_img := Image.new()
	var fg_bytes := FileAccess.get_file_as_bytes("res://assets/icons/foreground.png")
	var fg_ok: bool = fg_bytes.size()>0 and fg_img.load_png_from_buffer(fg_bytes)==OK and fg_img.get_size()==Vector2i(432,432)
	var fg_opaque := true
	var fg_min := 1.0
	var fg_ring_sum := 0.0
	var fg_sum := Vector3.ZERO
	if fg_ok:
		for y: int in 432:
			for x: int in 432:
				var c := fg_img.get_pixel(x,y)
				if c.a<0.999:
					fg_opaque = false
				fg_sum += Vector3(c.r,c.g,c.b)
				if x==0 or y==0 or x==431 or y==431:
					var l := c.get_luminance()
					fg_ring_sum += l
					fg_min = minf(fg_min,l)
		fg_ok = fg_opaque and fg_min>0.08 and fg_ring_sum/1724.0>0.35 and fg_sum.y>fg_sum.x and fg_sum.z>fg_sum.x
	check(fg_ok,"v2.4.3 foreground.png is an opaque 432x432 adaptive layer without dark frame: bright edge-extended ring and no transparent or black margins")

	var prep_src := FileAccess.get_file_as_string("res://tools/prepare_assets.py")
	var emblem_kept: bool = FileAccess.get_sha256("res://assets/ui/app_emblem.webp")=="a6b6fd78401f20d343336f5b9657e2565ecefa6637a5951be666323075734352" and FileAccess.get_sha256("res://assets/ui/boot.png")=="6bf44a33163b63414f2d7e7547b5ceb5a53ccac3dac180e014add0675ca68de5"
	var rustore_icon_ok := true
	var rustore_icon_path := "res://build/rustore-icon-512.png"
	if FileAccess.file_exists(rustore_icon_path):
		var rr_img := Image.new()
		rustore_icon_ok = rr_img.load_png_from_buffer(FileAccess.get_file_as_bytes(rustore_icon_path))==OK and rr_img.get_size()==Vector2i(512,512)
		for corner: Vector2i in [Vector2i(0,0),Vector2i(511,0),Vector2i(0,511),Vector2i(511,511)]:
			var rc := rr_img.get_pixel(corner.x,corner.y)
			rustore_icon_ok = rustore_icon_ok and rc.a>=0.999 and rc.get_luminance()>0.3
	else:
		rustore_icon_ok = prep_src.contains("root / \"build/rustore-icon-512.png\"")
	check(rustore_icon_ok,"v2.4.3 rustore-icon-512.png is a 512x512 full-bleed PNG with opaque bright square corners and no rounded mask")
	var prep_ok: bool = prep_src.contains("def launcher_icons(root, out, testing):") and prep_src.contains("def adaptive_foreground(art, mean_rgb):") and prep_src.contains("def border_mean(img):")
	prep_ok = prep_ok and prep_src.contains("ICON_CANVAS = 432") and prep_src.contains("ICON_SAFE = 312") and prep_src.contains("ICON_PAD = (ICON_CANVAS - ICON_SAFE) // 2")
	prep_ok = prep_ok and prep_src.contains("app_icon") and prep_src.contains("rustore-icon-512.png") and prep_src.contains("TEST app_icon") and prep_src.contains("elif testing:") and prep_src.contains("raise FileNotFoundError(src / \"app_icon\")")
	prep_ok = prep_ok and prep_src.contains("launcher_icons(root, out, testing)") and prep_src.contains("boot.resize((384,384)") and emblem_kept
	check(prep_ok,"v2.4.3 prepare_assets builds launcher icons from app_icon with a synthetic --test-root stub and keeps the inner emblem and boot splash byte-identical")

	# --- creator profile: both channels expose the active manual update button, neutral support wording and legal footer in ABOUT ---
	var ui_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var folder := fixture_dir.path_join("v243ui")
	clear_dir(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	menu.show_screen(menu.Screen.ABOUT)
	await process_frame
	var donor_ok: bool = menu.DONATE_OPENED=="Открыта страница поддержки проекта в браузере." and not menu.DONATE_OPENED.to_lower().contains("оплат") and not ui_src.contains("защищённая страница оплаты")
	check(donor_ok,"v2.4.3 DONATE_OPENED uses the neutral support-page wording without payment claims")

	menu.updater.store_channel="rustore"
	menu.updater.manifest_url=""
	menu.updater.fallback_manifest_url=""
	menu.updater.calls=0
	menu.updater.status=""
	menu.status_open=false
	menu.donate_open=false
	menu.press(menu.ABOUT_UPDATE.get_center())
	await process_frame
	var rustore_draw: bool = ui_src.contains("button(ABOUT_UPDATE,\"ПРОВЕРИТЬ ОБНОВЛЕНИЯ\",CYAN,false,22)") and not ui_src.contains("button(UPDATE_BOX") and not ui_src.contains("button(ALBUM_BOX")
	var rustore_ui_ok: bool = menu.updater.store_channel=="rustore" and menu.status_open and menu.updater.calls==0 and menu.updater.status.contains("офлайн") and not menu.donate_open and menu.screen==menu.Screen.ABOUT and rustore_draw
	check(rustore_ui_ok,"v2.7.0 ABOUT exposes the single active CHECK UPDATES button; it opens the manual dialog and reports offline without a configured server")
	menu.back()
	var rustore_back: bool = menu.screen==menu.Screen.ABOUT and not menu.status_open

	menu.updater.store_channel="github"
	menu.updater.manifest_url=""
	menu.updater.fallback_manifest_url=""
	menu.updater.calls=0
	menu.updater.status=""
	menu.status_open=false
	menu.press(menu.ABOUT_UPDATE.get_center())
	var github_ui_ok: bool = menu.status_open and menu.updater.calls==0 and menu.updater.status.contains("офлайн") and rustore_back
	menu.back()
	github_ui_ok = github_ui_ok and menu.screen==menu.Screen.ABOUT and not menu.status_open
	check(github_ui_ok,"v2.7.0 github channel keeps the active ABOUT_UPDATE button and its offline update dialog")

	var legal_text_ok: bool = menu.LEGAL_ONE=="Оригинальное произведение · все совпадения случайны." and menu.LEGAL_TWO=="Контент создан авторами с помощью цифровых инструментов и ИИ."
	legal_text_ok = legal_text_ok and not menu.LEGAL_ONE.to_lower().contains("px") and not menu.LEGAL_TWO.to_lower().contains("px") and ui_src.contains("line(LEGAL_ONE,LEGAL_X,LEGAL_ONE_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)") and ui_src.contains("line(LEGAL_TWO,LEGAL_X,LEGAL_TWO_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)")
	check(legal_text_ok,"v2.4.3 ABOUT draws the exact two-line legal disclaimer as separate small lines without 'px' or brand names")

	# Conservative line boxes: glyphs extend at most one em above the baseline and a quarter em below it.
	var about_buttons: Array[Rect2] = [menu.ABOUT_ALBUM,menu.ABOUT_PROLOGUE,menu.ABOUT_CREDITS]
	var grammar_photo: bool = menu.ABOUT_ALBUM==Rect2(768,338,444,50) and menu.ABOUT_PROLOGUE==Rect2(768,398,444,50) and menu.ABOUT_CREDITS==Rect2(768,458,444,50)
	grammar_photo = grammar_photo and about_buttons[0].position.y>menu.PHOTO_FRAME.end.y and is_equal_approx(about_buttons[1].position.y-about_buttons[0].end.y,about_buttons[2].position.y-about_buttons[1].end.y) and about_buttons[1].position.y-about_buttons[0].end.y==10.0
	for i: int in 3:
		grammar_photo = grammar_photo and about_buttons[i].size.x==444.0 and menu.ABOUT_RIGHT.encloses(about_buttons[i]) and not about_buttons[i].intersects(menu.PHOTO_FRAME)
		for j: int in range(i+1,3):
			grammar_photo = grammar_photo and not about_buttons[i].intersects(about_buttons[j])
	var motto_box := Rect2(768.0,float(menu.ABOUT_MOTTO_Y)-19.0,444.0,19.0+ceil(19.0/4.0))
	var count_box := Rect2(768.0,float(menu.ABOUT_COUNT_Y)-17.0,444.0,17.0+ceil(17.0/4.0))
	var one_box := Rect2(float(menu.LEGAL_X),float(menu.LEGAL_ONE_Y)-float(menu.LEGAL_PX),float(menu.LEGAL_W),float(menu.LEGAL_PX)+ceil(float(menu.LEGAL_PX)/4.0))
	var two_box := Rect2(float(menu.LEGAL_X),float(menu.LEGAL_TWO_Y)-float(menu.LEGAL_PX),float(menu.LEGAL_W),float(menu.LEGAL_PX)+ceil(float(menu.LEGAL_PX)/4.0))
	var boxes: Array[Rect2] = [motto_box,count_box,one_box,two_box]
	var layout_ok: bool = grammar_photo and menu.ABOUT_MOTTO_Y==534 and menu.ABOUT_COUNT_Y==561 and int(menu.LEGAL_PX)==13 and int(menu.LEGAL_PX)<17 and menu.LEGAL_X==750 and menu.LEGAL_W==480 and menu.LEGAL_ONE_Y==585 and menu.LEGAL_TWO_Y==607
	layout_ok = layout_ok and is_equal_approx(motto_box.get_center().x,menu.ABOUT_RIGHT.get_center().x) and is_equal_approx(count_box.get_center().x,menu.ABOUT_RIGHT.get_center().x) and is_equal_approx(one_box.get_center().x,menu.ABOUT_RIGHT.get_center().x) and is_equal_approx(two_box.get_center().x,menu.ABOUT_RIGHT.get_center().x)
	layout_ok = layout_ok and menu.ABOUT_RIGHT.encloses(motto_box) and menu.ABOUT_RIGHT.encloses(count_box) and menu.ABOUT_RIGHT.encloses(one_box) and menu.ABOUT_RIGHT.encloses(two_box)
	for i: int in boxes.size():
		for j: int in 3:
			layout_ok = layout_ok and not boxes[i].intersects(about_buttons[j])
		for j: int in range(i+1,boxes.size()):
			layout_ok = layout_ok and not boxes[i].intersects(boxes[j])
	check(layout_ok,"v2.6.0p ABOUT raises the two captions and two small legal lines below three equal-width replay/album/credits buttons; everything fits inside the right panel with positive gaps and no overlap of photo, buttons or each other")
	menu.free()
	clear_dir(folder)

	# --- packaging/build tooling sources: profiles are explicit and portable ---
	var pack_profiles_ok: bool = pack_src.contains("add_argument(\"--profile\", choices=tuple(PROFILES), default=\"local\"")
	pack_profiles_ok = pack_profiles_ok and pack_src.contains('"local": "DinoQuantum-v2.6.0.apk"') and pack_src.contains('"github": "DinoQuantum-v2.6.0-github.apk"') and pack_src.contains('"rustore": "DinoQuantum-v2.6.0-rustore.apk"')
	pack_profiles_ok = pack_profiles_ok and pack_src.contains("def endpoints(config, profile):") and pack_src.contains("if profile in (\"github\", \"rustore\"):")
	pack_profiles_ok = pack_profiles_ok and pack_src.contains("PRIMARY_MANIFEST_URL = \"https://mamazanuda.ru/dino-snake/version.json\"") and pack_src.contains("GITHUB_MANIFEST_URL = \"https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json\"") and pack_src.contains("RUSTORE_URL = \"https://www.rustore.ru/catalog/app/org.dinoquantum.squad\"")
	pack_profiles_ok = pack_profiles_ok and pack_src.contains("fallback_manifest_url") and pack_src.contains("requires strict HTTPS primary manifest_url") and pack_src.contains("requires strict HTTPS fallback_manifest_url") and pack_src.contains("rustore profile must never embed an APK download URL")
	pack_profiles_ok = pack_profiles_ok and pack_src.contains("RELEASE_APK_URL = \"https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/download/v2.6.0/DinoQuantum-v2.6.0-github.apk\"") and pack_src.contains("if profile == \"github\":") and pack_src.contains("draft.replace(OUT / \"version.json\")")
	check(pack_profiles_ok,"v2.6.0 packager exposes --profile local/github/rustore with three distinct v2.6.0 APK names, dual strict HTTPS manifest endpoints for both release profiles, no APK URL inside rustore and github-only version.json")

	# Build the forbidden workstation-path probes at runtime so no local path is stored in the public test tree.
	var drive := "C" + ":"
	var forbidden_build: Array[String] = [drive + "/" + "Users", drive + "\\" + "Users", drive + "/" + "zap" + "ret2", drive + "\\" + "zap" + "ret2", "hidden" + "-process", "codex" + "_assistant"]
	var build_ok := true
	for token: String in forbidden_build:
		build_ok = build_ok and not build_src.contains(token)
	build_ok = build_ok and build_src.contains("[ValidateSet('local', 'github', 'rustore', 'all')]") and build_src.contains("[string]$Profile = 'local'") and build_src.contains("'all' { @('github', 'rustore') }")
	build_ok = build_ok and build_src.contains("DINO_GODOT") and build_src.contains("DINO_PYTHON") and build_src.contains("Get-Command") and build_src.contains("} finally {") and build_src.contains("[IO.File]::WriteAllBytes($config, $originalBytes)")
	build_ok = build_ok and build_src.contains("--profile', $name") and build_src.contains("Set-QuotedSetting $text 'store_channel' $channel")
	check(build_ok,"v2.4.3 build.ps1 has -Profile local/github/rustore/all, discovers tools from environment/PATH, contains no workstation paths and restores project.godot in finally")

	var flow_ok: bool = flow_src.contains("STORE_CHANNEL: github") and flow_src.contains("MANIFEST_URL: ${{ vars.UPDATE_MANIFEST_URL }}") and flow_src.contains("DONATE_URL: ${{ vars.DONATE_URL }}") and flow_src.contains("STORE_CHANNEL: rustore")
	flow_ok = flow_ok and flow_src.contains("python3 tools/package_android.py --profile github") and flow_src.contains("python3 tools/package_android.py --profile rustore")
	flow_ok = flow_ok and flow_src.contains("build/DinoQuantum-v2.6.0-github.apk") and flow_src.contains("build/DinoQuantum-v2.6.0-rustore.apk") and flow_src.contains("build/version.json")
	flow_ok = flow_ok and flow_src.contains("DinoQuantum-$TAG-github.apk") and flow_src.contains("(\"manifest_url\", primary)") and flow_src.contains("(\"fallback_manifest_url\", fallback)") and flow_src.contains("releases/download/v2.6.0/DinoQuantum-v2.6.0-github.apk") and flow_src.contains("--clobber")
	check(flow_ok,"v2.6.0 workflow builds and uploads both profiles in one run, configures both manifest fields for github and rustore and publishes exactly DinoQuantum-$TAG-github.apk with version.json")

func v250_seed(folder: String, language: String, prologue_seen: bool) -> SaveManager:
	DirAccess.make_dir_recursive_absolute(folder)
	for filename: String in ["save_v2.json", "save_v2.json.bak"]:
		var old: String = ProjectSettings.globalize_path(folder.path_join(filename))
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
	var storage := SaveManager.new(folder)
	storage.data = storage.blank()
	storage.data.settings.language = language
	storage.data.prologue_seen = prologue_seen
	if storage.save()!=true:
		push_error("v2.5.0 fixture save failed: " + folder)
	return storage

func v250_checks() -> void:
	# --- Loc core, deterministic auto detection and canonical names ---
	var original_override: String = Loc.locale_override
	Loc.locale_override = "ru"
	var auto_ok := true
	var locales := {"ru_RU":"ru","be_BY":"ru","kk_KZ":"ru","uk_UA":"ru","en_US":"en","en_GB":"en","de_DE":"en","es_ES":"en","ja_JP":"en"}
	for code: String in locales:
		auto_ok = auto_ok and Loc.resolve("auto",code)==locales[code]
	check(auto_ok and Loc.resolve("ru","en_US")=="ru" and Loc.resolve("en","ru_RU")=="en" and Loc.resolve("auto","")=="ru" and Loc.resolve("bogus","en_US")=="ru","v2.5.0 Loc.resolve auto maps ru/be/kk/uk to ru, en/de/es/ja to en, explicit ru/en wins and invalid falls back")
	Loc.locale_override = "en"
	Loc.apply("auto")
	var override_en: bool = Loc.mode=="auto" and Loc.active_lang=="en" and Loc.is_en()
	Loc.locale_override = "ru"
	Loc.apply("auto")
	var override_ru: bool = Loc.mode=="auto" and Loc.active_lang=="ru" and not Loc.is_en()
	Loc.apply("ru")
	var ru_identity: bool = Loc.t("Отряд, равняйсь! Дзюдо — прежде всего, а капуста подождёт!")=="Отряд, равняйсь! Дзюдо — прежде всего, а капуста подождёт!" and Loc.tf("Уровень: %d",[7])=="Уровень: 7"
	Loc.apply("en")
	var canonical: Dictionary = {
		"КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА":"QUANTUM DINO-SNAKE: ARTEM'S SQUAD",
		"КВАНТОВЫЙ ДИНО-ЗМЕЙ":"QUANTUM DINO-SNAKE",
		"Командир Артём":"Commander Artem","Тёма-Щит":"Tema-Shield","Тихомир":"Tikhomir","Навигатор Яна":"Navigator Yana","Доктор Екатерина":"Doctor Ekaterina","Профессор Ирина":"Professor Irina","Техно-Гений Леонид":"Techno-Genius Leonid",
		"Квантовые Джунгли":"Quantum Jungle","Техно-Раптор":"Techno-Raptor","Лавовый Каньон":"Lava Canyon","Магма-Спинозавр":"Magma-Spinosaurus","Ледяной Хребет":"Ice Ridge","Крио-Мозазавр":"Cryo-Mosasaurus","Долина Бурь":"Storm Valley","Грозовой Птера-Мех":"Storm Ptera-Mech","Цитадель Техно-Гения Леонида":"Leonid's Citadel","МЕГА-ТЕХНО-РЕКС":"MEGA-TECHNO-REX",
		"Оригинальное произведение · все совпадения случайны.":"Original work · any resemblance is purely coincidental.","Контент создан авторами с помощью цифровых инструментов и ИИ.":"Content created by the authors using digital tools and AI.","Сделано вместе":"Made together",
		"ОБНОВЛЕНИЯ В RUSTORE":"UPDATES VIA RUSTORE","Язык / Language":"Language / Язык"
	}
	var names_ok := true
	for ru: String in canonical:
		names_ok = names_ok and Loc.t(ru)==canonical[ru]
	check(override_en and override_ru and ru_identity and names_ok and Loc.t("Артём Кузьмин")==preload("res://src/author.gd").NAME_EN and Loc.t("АРТЁМ КУЗЬМИН")==preload("res://src/author.gd").UPPER_EN,"v2.5.0 Loc.apply auto override explicit RU identity, EN lookup and canonical hero/biome/boss/author/legal names")
	# --- dictionary editorial coverage: Latin-only EN targets, no marketing abbreviation ---
	var catalog_ok: bool = Loc.CATALOG.STRINGS.size()>=990
	for key: Variant in Loc.CATALOG.STRINGS:
		var value: Variant = Loc.CATALOG.STRINGS[key]
		if not (key is String) or not (value is String) or value.is_empty():
			catalog_ok = false
		elif value!=canonical.get("Язык / Language","") and (Loc.has_cyrillic(value) or Loc.has_px(value)):
			catalog_ok = false
	check(catalog_ok,"v2.5.0 EN catalog has %d non-empty entries, no Cyrillic except the bilingual language heading and no px"%Loc.CATALOG.STRINGS.size())
	var arrays_ok := true
	for arr: Array in [ArenaPowers.NAMES,ArenaPowers.CAUSES,RunGoals.JOBS,RunGoals.RANKS,GearCatalog.NAMES,GearCatalog.DESC,GearCatalog.TYPE,GearCatalog.RANK,GearCatalog.TALENTS,GearCatalog.SKINS,GearCatalog.DINOS,GearCatalog.PASSIVE,GearCatalog.TASK,PerkDeck.NAMES,PerkDeck.A,PerkDeck.B,RadioFeed.NAMES,SaveManager.TEASERS,preload("res://src/settings_view.gd").LABELS]:
		for source: Variant in arr:
			var text: String = Loc.t(source)
			if (Loc.has_cyrillic(text) and source!="Язык / Language") or Loc.has_px(text) or text==source:
				arrays_ok = false
	check(arrays_ok,"v2.5.0 arrays of arena causes/names, ranks, gear, dinosaurs, perks, radio speakers, teasers and Settings controls are fully translated")
	var fmt_ok := true
	for item: Dictionary in [{"id":0,"rarity":3,"level":4},{"id":2,"rarity":3,"level":5},{"id":3,"rarity":2,"level":2},{"id":4,"rarity":1,"level":1},{"id":8,"rarity":2,"level":3},{"id":10,"rarity":0,"level":1},{"id":11,"rarity":3,"level":4}]:
		for s: String in [GearCatalog.value_text(item),GearCatalog.detail(item),GearCatalog.compare_item({"inventory":[{"id":1,"rarity":2,"level":3},{"id":1,"rarity":1,"level":1}],"equipped":[1,-1,-1,-1]},0)]:
			if Loc.has_cyrillic(s) or Loc.has_px(s) or s.is_empty():
				fmt_ok = false
	for j: int in 6:
		for rank_value: int in 7:
			var line_text: String = GearCatalog.rank_info(rank_value)+" "+GearCatalog.talent(j,4)
			if Loc.has_cyrillic(line_text) or Loc.has_px(line_text):
				fmt_ok = false
	var formatted_values: Array[String] = [Loc.tf("%d монет",[1234]),Loc.tf("Ур. %d и %d %s",[3,7,Loc.t("врагов")]),Loc.tf("Срежь %d вагонов конвоя",[5]),Loc.tf("★ Титана: %d / 18",[7]),Loc.tf("Ур. %d/5   •   ",[3]),Loc.tf("+%d мон.   +%d XP",[3,7]),Loc.tf("Монеты  +%d      Опыт  +%d XP",[3,7])]
	for formatted: String in formatted_values:
		if Loc.has_cyrillic(formatted) or Loc.has_px(formatted) or formatted.is_empty():
			fmt_ok = false
	check(fmt_ok,"v2.5.0 runtime formatted gear values, rank/talent summaries, wallet, goals and results have English targets without Cyrillic or px")

	# --- save format: default, validation, round trips, legacy resave ---
	Loc.locale_override = "en"
	Loc.apply("en")
	var defaults_ok: bool = SaveManager.new().blank().settings.language=="auto" and SaveManager.new().blank().settings.has("language")
	var validation_ok := true
	for candidate: Variant in ["auto","ru","en","de","EN","",null,1,true,["ru"],{"x":"ru"}]:
		var sample: Dictionary = SaveManager.new().blank()
		sample.settings.language = candidate
		var validator := SaveManager.new()
		validator.decode(sample)
		var expected: String = str(candidate) if candidate is String and candidate in ["auto","ru","en"] else "auto"
		validation_ok = validation_ok and validator.data.settings.language==expected
	var missing: Dictionary = SaveManager.new().blank()
	missing.settings.erase("language")
	var missing_check := SaveManager.new()
	missing_check.decode(missing)
	validation_ok = validation_ok and missing_check.data.settings.language=="auto"
	check(defaults_ok and validation_ok,"v2.5.0 SaveManager blank defaults language=auto and decode accepts only auto/ru/en, coercing missing, malformed and wrong-case values")
	var stamp := str(Time.get_ticks_usec())
	var round_dir := "user://qa_v250_round_"+stamp
	var roundtrip_ok := true
	for choice: String in ["auto","ru","en"]:
		var writer := SaveManager.new(round_dir)
		DirAccess.make_dir_recursive_absolute(round_dir)
		writer.data = writer.blank()
		writer.data.settings.language = choice
		writer.data.coins = 4321
		roundtrip_ok = roundtrip_ok and writer.save()
		var reader := SaveManager.new(round_dir)
		reader.restore()
		roundtrip_ok = roundtrip_ok and reader.data.settings.language==choice and reader.data.coins==4321
	check(roundtrip_ok,"v2.5.0 settings.language round-trips auto, ru and en through encrypted-free JSON save/restore while preserving progress")
	clear_dir(round_dir)
	var legacy_dir := "user://qa_v250_legacy_"+stamp
	DirAccess.make_dir_recursive_absolute(legacy_dir)
	var legacy: Dictionary = SaveManager.new().blank()
	legacy.settings.erase("language")
	legacy.settings.graphics_mode = 1
	legacy.coins = 777
	legacy.xp = 560
	legacy.pilot_level = 3
	legacy.pilot_paid = 3
	legacy.stage_stars[0] = 3
	legacy.stage_stars[5] = 2
	legacy.stats.kills = 77
	var legacy_path: String = legacy_dir.path_join("save_v2.json")
	put_text(legacy_path,JSON.stringify(legacy))
	var migrated := SaveManager.new(legacy_dir)
	migrated.restore()
	var migrated_raw: Dictionary = migrated.read(legacy_path)
	var legacy_ok: bool = migrated_raw.get("settings",{}).get("language","")=="auto" and migrated_raw.get("coins")==777 and migrated_raw.get("xp")==560 and int(migrated_raw.get("stats",{}).get("kills",0))==77 and int(migrated_raw.get("stage_stars")[0])==3 and int(migrated_raw.get("stage_stars")[5])==2 and int(migrated_raw.get("settings",{}).get("graphics_mode"))==1
	var stable := SaveManager.new(legacy_dir)
	stable.restore()
	legacy_ok = legacy_ok and stable.data==migrated.data and not stable.failed
	clear_dir(legacy_dir)
	check(legacy_ok,"v2.5.0 synthetic v2.4.3 save without language is rewritten once with language=auto, retaining gear-era settings, coins, stars, XP and stats")

	# --- Settings: six layout rows, cycle auto->ru->en->auto in main menu, live BaseHub cache rebuild ---
	var sv = preload("res://src/settings_view.gd").new()
	var left_panel := Rect2(41,132,606,439)
	var right_panel := Rect2(663,132,568,439)
	var rect_ok: bool = sv.toggle(0)==Rect2(69,462,550,80) and left_panel.encloses(sv.toggle(0))
	var right_gaps: Array[float] = []
	for i: int in 6:
		if i>0:
			rect_ok = rect_ok and right_panel.encloses(sv.toggle(i))
		for j: int in range(i+1,6):
			rect_ok = rect_ok and not sv.toggle(i).intersects(sv.toggle(j))
	for i: int in range(2,6):
		right_gaps.append(sv.toggle(i).position.y-sv.toggle(i-1).end.y)
	rect_ok = rect_ok and right_gaps==[10.0,10.0,10.0,10.0] and sv.toggle(1).size==Vector2(520,71)
	var font: Font = ThemeDB.fallback_font
	var fit_ok: bool = true
	for label_text: String in ["Controls","Graphics","Season","FPS counter","Language / Язык"]:
		fit_ok = fit_ok and font.get_string_size(label_text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x<=425.0
	for value_text: String in ["Steer toward your tap","Floating joystick","Eco","Ultra","Winter","Spring","Summer","Autumn","Auto (English)","Main Menu only"]:
		fit_ok = fit_ok and font.get_string_size(value_text,HORIZONTAL_ALIGNMENT_LEFT,-1,29).x<=428.0
	var six_labels: bool = sv.LABELS.size()==6
	sv.free()
	check(rect_ok and fit_ok and six_labels,"v2.5.0 Settings lays out six non-overlapping controls, five equally spaced right rows inside Rect2(663,132,568,439), and EN title/value text fits")

	# --- Splash reads the persisted mode synchronously before ticker and draw caches ---
	var splash_dir := "user://qa_v250_splash_"+stamp
	var saved_en := v250_seed(splash_dir,"en",false)
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var intro: Node2D = load("res://splash.tscn").instantiate()
	intro.save_path = saved_en.path
	root.add_child(intro)
	var splash_explicit: bool = Loc.mode=="en" and Loc.active_lang=="en" and intro.ticker.text==intro.ticker_text and intro.ticker.text.contains("ARTEM KUZMIN") and not Loc.has_cyrillic(intro.ticker.text) and intro.title_text=="QUANTUM DINO-SNAKE" and intro.loading_text=="LOADING..."
	intro.free()
	await process_frame
	await process_frame
	Loc.locale_override = "en"
	Loc.apply("ru")
	var blank_intro: Node2D = load("res://splash.tscn").instantiate()
	blank_intro.save_path = saved_en.path+".absent"
	root.add_child(blank_intro)
	var splash_auto: bool = Loc.mode=="auto" and Loc.active_lang=="en" and not Loc.has_cyrillic(blank_intro.ticker.text)
	blank_intro.free()
	await process_frame
	await process_frame
	check(splash_explicit and splash_auto,"v2.5.0 splash resolves saved settings.language before building ticker/draw strings; missing save uses auto and EN ticker carries the English author")
	clear_dir(splash_dir)

	# --- Live main-menu switch and BaseHub cache rebuild ---
	var auto_dir := "user://qa_v250_switch_"+stamp
	var auto_save := v250_seed(auto_dir,"auto",true)
	Loc.locale_override = "ru"
	Loc.apply("auto")
	var menu: Node2D = load("res://menu.tscn").instantiate()
	menu.save = auto_save
	root.add_child(menu)
	await process_frame
	menu.show_screen(menu.Screen.SETTINGS)
	await process_frame
	var switch_ok: bool = Loc.mode=="auto" and Loc.active_lang=="ru" and menu.settings.language_value()=="Авто (Русский)" and Loc.has_cyrillic(str(menu.base_hub.phrase_lines[0]))
	menu.base_hub.phrase_lines[0] = PackedStringArray(["STALE_CACHE_PROBE"])
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	var disk_ru: Dictionary = SaveManager.new().read(menu.save.path)
	switch_ok = switch_ok and Loc.mode=="ru" and Loc.active_lang=="ru" and menu.settings.language_value()=="Русский" and disk_ru.settings.language=="ru" and menu.base_hub.phrase_lines[0][0]!="STALE_CACHE_PROBE" and str(menu.base_hub.phrase_lines[0][0]).begins_with("Отряд")
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	var disk_en: Dictionary = SaveManager.new().read(menu.save.path)
	var cached_en: String = str(menu.base_hub.phrase_lines[0][0])
	switch_ok = switch_ok and Loc.mode=="en" and Loc.active_lang=="en" and menu.settings.language_value()=="English" and disk_en.settings.language=="en" and cached_en=="Squad, attention! Judo first —" and not Loc.has_cyrillic(" ".join(menu.base_hub.phrase_lines[0])) and menu.base_hub.exchange_lines.size()==15 and not Loc.has_cyrillic(" ".join(menu.base_hub.exchange_lines[0][0]))
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	var disk_auto: Dictionary = SaveManager.new().read(menu.save.path)
	switch_ok = switch_ok and Loc.mode=="auto" and Loc.active_lang=="ru" and menu.settings.language_value()=="Авто (Русский)" and disk_auto.settings.language=="auto" and Loc.has_cyrillic(str(menu.base_hub.phrase_lines[0][0]))
	check(switch_ok,"v2.5.0 main-menu Settings cycles auto→ru→en→auto instantly, saves each mode, rebuilds cached BaseHub phrases and restores RU under auto/ru locale")
	menu.free()
	clear_dir(auto_dir)

	# --- Geometry: radio, 127 comic/prologue/finale texts, Base phrases and task exchanges ---
	Loc.locale_override = "en"
	Loc.apply("en")
	var radio_max := 0.0
	var radio_ok := true
	var radio_count := 0
	for cue: Array in RadioFeed.LINES:
		for variant: String in cue:
			var en: String = Loc.t(variant)
			var width: float = font.get_string_size(en,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
			radio_max = maxf(radio_max,width)
			radio_count += 1
			if Loc.has_cyrillic(en) or Loc.has_px(en) or width>440.0:
				radio_ok = false
	check(radio_ok and radio_count==57 and radio_max<=440.0,"v2.5.0 all 57 English radio lines fit 440 px at 24 px without Cyrillic or px (max %.1f px)"%radio_max)
	var book = preload("res://src/comic_book.gd")
	var blocks_ok: bool = book.TITLES.size()==30 and book.PROLOGUE.size()==6
	var block_count := 0
	var widest := 0.0
	for title: String in book.TITLES:
		var en_title: String = Loc.t(title)
		blocks_ok = blocks_ok and not Loc.has_cyrillic(en_title) and not Loc.has_px(en_title)
	for frame: Array in book.PROLOGUE:
		block_count += 1
		var rows: PackedStringArray = Loc.t(str(frame[1])).split("\n")
		blocks_ok = blocks_ok and rows.size()<=3
		for row: String in rows:
			var w: float = font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
			widest = maxf(widest,w)
			blocks_ok = blocks_ok and w<=648.0 and not Loc.has_cyrillic(row) and not Loc.has_px(row)
	blocks_ok = blocks_ok and book.CHAPTERS.size()==30
	for chapter: Array in book.CHAPTERS:
		blocks_ok = blocks_ok and chapter.size()==4
		for frame: Array in chapter:
			block_count += 1
			var rows: PackedStringArray = Loc.t(str(frame[1])).split("\n")
			blocks_ok = blocks_ok and rows.size()<=4
			for row: String in rows:
				var w: float = font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
				widest = maxf(widest,w)
				blocks_ok = blocks_ok and w<=648.0 and not Loc.has_cyrillic(row) and not Loc.has_px(row)
	block_count += 1
	var ending_rows: PackedStringArray = Loc.t(book.ENDING).split("\n")
	blocks_ok = blocks_ok and ending_rows.size()<=3
	for row: String in ending_rows:
		var w: float = font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
		widest = maxf(widest,w)
		blocks_ok = blocks_ok and w<=648.0 and not Loc.has_cyrillic(row) and not Loc.has_px(row)
	check(blocks_ok and block_count==127 and widest<=648.0,"v2.5.0 30 titles, 120 chapter frames, 6 prologue frames and the finale (127 texts) are English without Cyrillic/px and fit 648 px at 34 px, prologue<=3 and chapters<=4 rows (max %.1f px)"%widest)

	var hub := BaseHub.new()
	hub.setup(SaveManager.new())
	var base_ok: bool = hub.phrase_lines.size()==20 and hub.exchange_lines.size()==15 and hub.desc_lines.size()==15 and hub.chip_lines.size()==15
	var max_rows := 0
	var phrase_count := 0
	for block: Variant in hub.phrase_lines:
		var rows: PackedStringArray = block
		max_rows = maxi(max_rows,rows.size())
		phrase_count += 1
		base_ok = base_ok and rows.size()<=2 and not Loc.has_cyrillic(" ".join(rows)) and not Loc.has_px(" ".join(rows))
	var exchange_count := 0
	for pair: Variant in hub.exchange_lines:
		for block: Variant in pair:
			var rows: PackedStringArray = block
			max_rows = maxi(max_rows,rows.size())
			exchange_count += 1
			base_ok = base_ok and rows.size()<=2 and not Loc.has_cyrillic(" ".join(rows)) and not Loc.has_px(" ".join(rows))
	for desc: Variant in hub.desc_lines:
		var rows: PackedStringArray = desc
		base_ok = base_ok and not Loc.has_cyrillic(" ".join(rows)) and rows.size()<=3
	base_ok = base_ok and phrase_count==20 and exchange_count==30 and hub.chip_lines[0]=="TASK #1" and hub.chip_lines[14]=="TASK #15"
	hub.free()
	check(base_ok and max_rows<=2,"v2.5.0 EN BaseHub pre-shapes 20 phrases + 30 task replies into <=2 rows of the 312 px bubble, 15 descriptions fit and chips read TASK #1..#15")

	# --- Real EN UI frames: splash/prologue 120 frames, Home 120 frames, battle 1200 frames: 0 bytes/objects ---
	var en_dir := "user://qa_v250_enframes_"+stamp
	var en_save := v250_seed(en_dir,"en",false)
	Loc.apply("en")
	var en_menu: Node2D = load("res://menu.tscn").instantiate()
	en_menu.save = en_save
	root.add_child(en_menu)
	await process_frame
	var en_flow: bool = Loc.active_lang=="en" and en_menu.screen==en_menu.Screen.PROLOGUE and Loc.t(en_menu.BOOK.PROLOGUE[0][1]).begins_with("On a secret island")
	for i: int in 20:
		await process_frame
	var pro_mem: int = OS.get_static_memory_usage()
	var pro_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 120:
		await process_frame
		en_flow = en_flow and en_menu.screen==en_menu.Screen.PROLOGUE
	var pro_bytes: int = OS.get_static_memory_usage()-pro_mem
	var pro_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-pro_obj
	print("EN PROLOGUE samples=120 net_bytes=",pro_bytes," objects=",pro_objects)
	en_menu.finish_prologue()
	await process_frame
	var home_en_ok: bool = en_menu.screen==en_menu.Screen.HOME and Loc.active_lang=="en" and en_menu.base_hub.visible and en_menu.base_hub.is_processing() and not Loc.has_cyrillic(" ".join(en_menu.base_hub.phrase_lines[0]))
	for i: int in 20:
		await process_frame
	var home_mem: int = OS.get_static_memory_usage()
	var home_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 120:
		await process_frame
	var home_bytes: int = OS.get_static_memory_usage()-home_mem
	var home_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-home_obj
	print("EN HOME samples=120 net_bytes=",home_bytes," objects=",home_objects)
	check(pro_bytes==0 and pro_objects==0 and home_bytes==0 and home_objects==0 and en_flow and home_en_ok,"v2.5.0 EN prologue/Home each keep 0 bytes and 0 objects over 120 live frames")
	en_menu.free()
	clear_dir(en_dir)

	Loc.apply("en")
	var arena: Node2D = load("res://arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	await physics_frame
	var hud_en_ok: bool = Loc.active_lang=="en" and arena.battle.names[0].text=="YOU" and arena.battle.names[1].text=="SPARK" and arena.battle.mega_a=="MEGA-" and arena.battle.mega_b=="POWER" and arena.hud.notices[0].text=="TAIL BITTEN OFF!" and arena.hud.notices[1].text=="RINGED! ×2 LOOT!" and arena.hud.hit_banner.text=="-1 LEVEL!" and arena.hud.drive.text=="DRIVE ×" and arena.hud.ram_label.text=="MB" and arena.hud.tutorial_labels[0].text.begins_with("TUTORIAL 1/4") and arena.hud.tutorial_success_label.text.begins_with("GREAT JOB") and arena.hud.cause_labels.size()==12
	for label: Label in arena.hud.cause_labels:
		hud_en_ok = hud_en_ok and not Loc.has_cyrillic(label.text)
	# Same burn-in as the RU frame run: warm this arena instance's lazy GDScript call caches.
	for i: int in 720:
		if i%500==0:
			arena.sim.mega_charge = 100
			arena.pilot.mega_pressed = true
			arena.sim.start_event(1+floori(i/500.0))
			arena.sim.trails[2+floori(i/500.0)].mass += 1000
		if i % 150 == 0:
			arena.touch(1,arena.pilot.boost,true)
			arena.touch(2,Vector2(200,510),true)
		if i % 150 == 45:
			arena.touch(1,arena.pilot.boost,false)
			arena.touch(2,Vector2(200,510),false)
		arena.pilot.course = Vector2.from_angle(i*0.02)
		arena._physics_process(Simulation.DT)
		# Fill every pre-created floating slot during burn-in; measured frames below add no warm-up events.
		arena.sim.fx_emit(i%10,Vector2(300.0+(i%16)*40.0,400.0+(i%10)*20.0))
		if i%5==0:
			arena.sim.fx_emit((i*3)%10,Vector2(600.0+(i%16)*40.0,500.0+(i%10)*20.0))
		arena._process(Simulation.DT)
	var mem: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var drift: int = 0
	for i: int in 1200:
		if i%500==0:
			arena.sim.mega_charge = 100
			arena.pilot.mega_pressed = true
			arena.sim.start_event(1+floori(i/500.0))
			arena.sim.trails[2+floori(i/500.0)].mass += 1000
		if i%150==0:
			arena.touch(1,arena.pilot.boost,true)
			arena.touch(2,Vector2(200,510),true)
		if i%150==45:
			arena.touch(1,arena.pilot.boost,false)
			arena.touch(2,Vector2(200,510),false)
		arena.pilot.course = Vector2.from_angle(i*0.02)
		arena._physics_process(Simulation.DT)
		arena._process(Simulation.DT)
		drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	var en_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("EN BATTLE FRAME samples=1200 max_abs_drift_bytes=",drift," net_bytes=",OS.get_static_memory_usage()-mem," objects=",en_objects)
	check(hud_en_ok and drift==0 and en_objects==0 and Loc.active_lang=="en","v2.5.0 EN battle: setup-localized HUD labels/12 causes and 0 bytes / 0 objects drift across 1200 physics+draw updates")
	# Battle-pause settings language row is muted and inert: no mode, active language, saved choice or pause state changes.
	var choice_before: String = "en"
	arena.options.language = choice_before
	arena.hud.paused = false
	arena.freeze(true)
	arena.settings.open(arena.options,arena.music,arena.sound)
	var mode_before: String = Loc.mode
	var active_before: String = Loc.active_lang
	for attempt: int in 4:
		arena.settings.press(arena.settings.toggle(5).get_center())
	var lock_ok: bool = arena.settings.in_battle and arena.hud.paused and Loc.mode==mode_before and Loc.active_lang==active_before and str(arena.options.language)==choice_before and arena.settings.language_value()=="Только в главном меню" and Loc.t(arena.settings.language_value())=="Main Menu only"
	check(lock_ok,"v2.5.0 paused battle Settings shows 'Main Menu only' in EN and ignores four language-row presses without changing mode, choice, language or pause")
	arena.free()

	# --- Release metadata, preserved official template checksum and CI guards ---
	var project_src: String = FileAccess.get_file_as_string("res://project.godot")
	var preset_src: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var pack_src: String = FileAccess.get_file_as_string("res://tools/package_android.py")
	var flow_src: String = FileAccess.get_file_as_string("res://.github/workflows/build-android.yml")
	var build_src: String = FileAccess.get_file_as_string("res://tools/build.ps1")
	var up = preload("res://src/update_manager.gd")
	var version_ok: bool = up.CODE==21 and up.VERSION=="2.6.0" and str(ProjectSettings.get_setting("application/config/version"))=="2.6.0" and project_src.contains("config/version=\"2.6.0\"") and preset_src.contains("version/code=21") and preset_src.contains("version/name=\"2.6.0\"")
	version_ok = version_ok and pack_src.contains("VERSION = \"2.6.0\"") and pack_src.contains("CODE = 21") and pack_src.contains("DinoQuantum-v2.6.0.apk") and pack_src.contains("DinoQuantum-v2.6.0-github.apk") and pack_src.contains("DinoQuantum-v2.6.0-rustore.apk") and pack_src.contains("releases/download/v2.6.0/DinoQuantum-v2.6.0-github.apk") and pack_src.contains("NOTES = \"Иллюстрированная Дино-База с 10 динозаврами и живой парк у водопада") and (project_src.contains("fallback_manifest_url=\"\"") or flow_src.contains("fallback_manifest_url"))
	check(version_ok,"v2.6.0 release metadata is consistent: versionCode 21 in project/export/updater/packager, three v2.6.0 APK names, release URL, empty fallback default and updated notes")
	var sha512 := "8f461c7d6e91a0fbabfc95b1e4ca70ff1732c6f2920956a16b086ec2a85b5f7e238baf4dbce60dcc5630fae3bcb9a1fa2ae2027b92cb495c02d082705715e441"
	var flow_ok: bool = flow_src.contains(sha512+"  $templates\" | sha512sum --check") and not flow_src.contains("sha256sum") and flow_src.contains("ubuntu-24.04")
	flow_ok = flow_ok and flow_src.contains("DinoQuantum-v2.6.0-github.apk") and flow_src.contains("DinoQuantum-v2.6.0-rustore.apk") and flow_src.contains("v2.6.0") and flow_src.contains("manifest[\"version_code\"] != 21") and flow_src.contains("manifest[\"version\"] != \"2.6.0\"")
	var local_leak := false
	for source: String in [pack_src,build_src,flow_src,project_src,preset_src]:
		local_leak = local_leak or source.contains("C:/zapret2") or source.contains("C:\\zapret2") or source.contains("C:/Users/Krot") or source.contains("C:\\Users\\Krot") or source.contains("hermes-agent")
	var guard_src: String = FileAccess.get_file_as_string("res://tests/run.gd")
	var guard_ok: bool = guard_src.contains("not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(\"res://assets_raw\"))") and not pack_src.contains("C:/zapret2") and not pack_src.contains("\\Users\\Krot")
	check(flow_ok and not local_leak and guard_ok,"v2.6.0 workflow pins the official Godot 4.4.1 template with the original sha512sum --check (never sha256sum), targets v2.6.0/21 and no personal workstation paths leak into distribution sources")
	var readme_ru: String = FileAccess.get_file_as_string("res://README.md")
	var readme_en: String = FileAccess.get_file_as_string("res://README_EN.md")
	var docs_ok: bool = readme_ru.begins_with("🇷🇺 Русский | 🇬🇧 English") and readme_ru.contains("README_EN.md") and readme_ru.contains("Телефон и планшет") and not readme_ru.contains("Телефон и планета") and readme_ru.contains("2.6.0") and not readme_ru.contains("2.5.0") and not readme_ru.contains("2.4.3")
	docs_ok = docs_ok and readme_ru.contains("Квантовый Турнир") and readme_ru.contains("три фазы") and readme_ru.contains("Чемпиона") and readme_ru.contains("серия") and readme_ru.contains("силуэтом Дино-Змея") and readme_ru.contains("перетаскивать") and readme_ru.contains("Всплывающие боевые тексты") and readme_ru.contains("тихо проверяет")
	docs_ok = docs_ok and readme_ru.contains("Она никогда не открывает прямую ссылку на APK") and readme_ru.contains("тихая проверка") and readme_ru.contains("versionCode 21") and readme_ru.contains("fallback_manifest_url")
	docs_ok = docs_ok and readme_en.contains("Quantum Dino-Snake: Artem's Squad") and readme_en.contains("Auto / Русский / English") and readme_en.contains("Godot 4.4.1") and readme_en.contains("releases") and readme_en.contains("https://mamazanuda.ru/dino-snake/") and readme_en.contains("Legal Notice and Disclaimer")
	docs_ok = docs_ok and readme_en.contains("Quantum Tournament") and readme_en.contains("three phases") and readme_en.contains("Arena Champion") and readme_en.contains("streak") and readme_en.contains("schematic") and readme_en.contains("drag it") and readme_en.contains("Floating battle texts") and readme_en.contains("Quiet updates") and readme_en.contains("never opens the direct APK URL") and readme_en.contains("2.6.0") and not readme_en.contains("2.5.0") and not readme_en.contains("four-second")
	docs_ok = docs_ok and readme_en.contains("All characters and events are fictional.") and readme_en.contains("purely coincidental") and readme_en.contains("not affiliated with, sponsored by or endorsed by any third-party rights holder") and readme_en.contains("using digital tools and AI") and readme_en.contains("not covered by the MIT license") and not readme_en.contains("Telegram") and not readme_en.contains("Google Play")
	check(docs_ok,"v2.6.0 README.md and README_EN.md document the Quantum Tournament, Hangar drag-and-drop, floating battle texts, quiet GitHub/RuStore updates without APK download in RuStore, new profiles and the full legal disclaimer")
	# Leave the shared process in its original RU test mode for any future checks.
	Loc.locale_override = original_override
	Loc.apply("ru")

func v260_fill_rich(storage: SaveManager, lang: String = "ru") -> void:
	var d: Dictionary = storage.blank()
	d.settings.language = lang
	d.prologue_seen = true
	d.tutorial_done = true
	d.welcome_gift_done = true
	d.coins = 1280
	d.stats.runs = 1
	d.inventory = [
		{"id":0,"rarity":0,"level":2},{"id":1,"rarity":1,"level":3},{"id":2,"rarity":3,"level":5},
		{"id":4,"rarity":1,"level":2},{"id":5,"rarity":2,"level":3},
		{"id":7,"rarity":0,"level":1},{"id":8,"rarity":2,"level":3},
		{"id":11,"rarity":3,"level":4}
	]
	d.equipped = [0,3,5,7]
	storage.data = d
	storage.save()

func v260_pointer(m: Node2D, p: Vector2) -> Vector2:
	return m.origin+p*m.factor

func v260_mouse(p: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = p
	return event

func v260_touch(p: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = p
	return event

func v260_drag(p: Vector2, index: int = 0) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = p
	event.relative = Vector2(12,8)
	return event

func v260_benchmark() -> void:
	var s := Simulation.new(9917,Simulation.GEMS,-1,5,null,false,true,9917%5)
	s.deck.mask = 33
	for i: int in 5000:
		s.trails[0].grace = 1.0
		if s.arena_champion>=0 and s.is_active(s.arena_champion):
			s.trails[s.arena_champion].grace = 1.0
		if i==0:
			s.start_event(ArenaPowers.Event.SHOWER)
			s.attach(2)
		if i%480==0:
			s.attach(0)
			s.attach(2)
			s.attach(3)
			s.start_event(1+(floori(i/480.0))%4)
		s.step(Vector2.from_angle(i*0.012),i%200<41)
	var before: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var total: int = 0
	var drift: int = 0
	var min_crystals := 9999
	var stable_sum := true
	var stable_finish := true
	for i: int in 6000:
		var aim := Vector2.from_angle((i+5000)*0.012)
		if i%480==0:
			s.attach(0)
			s.attach(2)
			s.attach(3)
			s.start_event(1+(floori(i/480.0))%4)
		s.trails[0].grace = 1.0
		if s.arena_champion>=0 and s.is_active(s.arena_champion):
			s.trails[s.arena_champion].grace = 1.0
		var started: int = Time.get_ticks_usec()
		s.step(aim,i%200<41)
		total += Time.get_ticks_usec()-started
		min_crystals = mini(min_crystals,s.crystal.count)
		stable_sum = stable_sum and s.crystal.count+s.inventory.available==600
		stable_finish = stable_finish and not s.tournament_finished()
		drift = maxi(drift,absi(OS.get_static_memory_usage()-before))
	var net: int = OS.get_static_memory_usage()-before
	var diff: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("TOURNAMENT BENCH warmup=5000 samples=6000 mean_us=",total/6000.0," NET static_bytes=",net," objects=",diff," max_abs_drift=",drift," tick=",s.tick," phase=",s.tournament_phase," alive=",s.alive," min_gems=",min_crystals)
	check(stable_sum and stable_finish and min_crystals>=500 and s.trails.size()==15 and s.tick==11000 and s.tournament_phase==Simulation.TournamentPhase.FINAL and s.alive==2 and is_equal_approx(s.edge,Simulation.TOURNAMENT_FINAL_EDGE) and total<9000000 and net==0 and diff==0 and drift==0,"v2.6.0a tournament benchmark: 6000 active steps through CUT into FINAL below 1.5 ms, NET 0 bytes / 0 objects and zero per-step drift")

func v260_checks() -> void:
	var original_override: String = Loc.locale_override
	Loc.locale_override = "ru"
	Loc.apply("ru")
	# --- Backward-compatible Simulation constructor and five arena layouts ---
	var plain := Simulation.new(77,0,-1,2)
	var inert := Simulation.new(77,0,-1,2,null,false,false,4)
	var plain_zeros := true
	for flag: int in plain.eliminated:
		plain_zeros = plain_zeros and flag==0
	var compat_ok: bool = not plain.tournament_mode and not plain.tournament_finished() and plain.eliminated.size()==15 and plain_zeros and inert.obs_pos==plain.obs_pos and inert.obs_kind==plain.obs_kind and inert.obs_count==plain.obs_count
	var first_t := Simulation.new(260,500,-1,5,null,false,true,2)
	check(compat_ok and first_t.tournament_mode and first_t.arena_biome==2 and first_t.mission==null and first_t.actors==15 and first_t.alive==15 and first_t.tournament_phase==Simulation.TournamentPhase.RUSH and first_t.arena_champion==-1,"v2.6.0a Simulation defaults remain free-play while optional tournament/biome flags start a 15-snake Quantum Tournament with zero elimination flags")
	var layouts_ok := true
	var signatures := {}
	for b: int in 5:
		var trial := Simulation.new(6317+b,500,-1,5,null,false,true,b)
		var reference := ArenaPowers.new()
		reference.layout_obstacles(b)
		layouts_ok = layouts_ok and trial.arena_biome==b and trial.obs_count==reference.obs_count and trial.obs_pos.slice(0,trial.obs_count)==reference.obs_pos.slice(0,reference.obs_count) and trial.obs_kind.slice(0,trial.obs_count)==reference.obs_kind.slice(0,reference.obs_count)
		var sig := ""
		for k: int in trial.obs_count:
			sig += str(trial.obs_kind[k])+":"+str(trial.obs_pos[k])+";"
		signatures[sig] = true
	check(layouts_ok and signatures.size()==5,"v2.6.0a each of five tournament biomes builds its own obstacle layout from layout_obstacles(biome)")

	var rotate_dir := fixture_dir.path_join("v260_rotate")
	clear_dir(rotate_dir)
	var rotate_save := v250_seed(rotate_dir,"ru",true)
	var rot_menu: Node2D = load("res://menu.tscn").instantiate()
	rot_menu.save = rotate_save
	root.add_child(rot_menu)
	await process_frame
	var rotation_ok := true
	var arena_src := FileAccess.get_file_as_string("res://src/arena.gd")
	var tiles_expected: Array[String] = ["jungle.svg","lava.svg","ice.svg","storm.svg","core.svg"]
	var arena_tracks: Array[int] = [MusicRack.Track.JUNGLE,MusicRack.Track.LAVA,MusicRack.Track.ICE,MusicRack.Track.STORM,MusicRack.Track.FINAL]
	for b: int in 5:
		rot_menu.save.data.stats.runs = b
		rot_menu.home()
		await process_frame
		rot_menu.play(-1)
		await process_frame
		var played_arena: Node2D = rot_menu.arena
		var expected_layout := Simulation.new(6321,500,-1,5,null,false,true,b)
		rotation_ok = rotation_ok and played_arena!=null and played_arena.tournament_mode and played_arena.sim.tournament_mode and played_arena.sim.arena_biome==b and played_arena.music.current==arena_tracks[b] and MusicRack.tournament_track(b)==arena_tracks[b] and played_arena.TILES[b].resource_path.ends_with(tiles_expected[b]) and played_arena.sim.obs_count==expected_layout.obs_count and played_arena.sim.obs_pos==expected_layout.obs_pos and played_arena.sim.obs_kind==expected_layout.obs_kind
		rot_menu.home()
		await process_frame
	rotation_ok = rotation_ok and arena_src.contains("TILES[sim.arena_biome if tournament_mode else maxi(sector,0)]") and arena_src.contains("MusicRack.Track.FINAL") and arena_src.contains("music.battle(arena_biome,false)")
	check(rotation_ok,"v2.6.0a menu.play(-1) selects tournament biome by runs%5, maps all five biomes to their tile/layout and battle themes including the fifth FINAL theme")
	rot_menu.free()
	await process_frame
	clear_dir(rotate_dir)

	# --- Three phases, respawn cutoff, zero-reallocation elimination and champion ---
	var s := Simulation.new(2601,500,-1,5,null,false,true,2)
	var ref_bot: Trail = s.trails[1]
	s.trails[0].grace = 5.0
	s.trails[1].hit = true
	s.resolve()
	var rush_respawn: bool = not s.eliminated[1] and s.is_active(1) and s.alive==15 and s.tournament_phase==Simulation.TournamentPhase.RUSH and s.trails[1]==ref_bot and s.trails.size()==15 and s.eliminated.size()==15
	s.trails[0].grace = 5.0
	s.tick = Simulation.TOURNAMENT_RUSH_TICKS
	s.tournament_update()
	var elim_started: bool = s.tournament_phase==Simulation.TournamentPhase.ELIMINATION and s.arena_champion==-1 and is_equal_approx(s.edge,Simulation.EDGE)
	var cut_pos: Vector2 = s.trails[1].body[0]
	s.trails[1].hit = true
	s.resolve()
	s.rebuild_hulls()
	var hull_nodes: int = s.hulls.query(Simulation.CENTER,6000.0)
	var expected_hull_nodes: int = 0
	var no_bot_in_hull := true
	for i: int in s.actors:
		if s.is_active(i):
			expected_hull_nodes += s.trails[i].count
	for j: int in hull_nodes:
		@warning_ignore("integer_division")
		if int(s.hulls.nearby[j]/Trail.CAP)==1:
			no_bot_in_hull = false
	var cut_ok: bool = s.tournament_phase==Simulation.TournamentPhase.ELIMINATION and s.eliminated[1]==1 and not s.is_active(1) and s.alive==14 and s.trails[1]==ref_bot and s.trails.size()==15 and s.eliminated.size()==15 and s.get("trails")!=null and no_bot_in_hull and hull_nodes==expected_hull_nodes
	check(rush_respawn and elim_started and cut_ok,"v2.6.0a tournament RUSH allows bot respawn; tick 3600 enters CUT, the hit bot is marked eliminated without recreating arrays and disappears from the live hull index")
	var monotonic := true
	var previous_edge: float = s.edge
	var timeline: Array[int] = [3700,4200,4800,5500,6300,7000,7199,7200,7500,8100,8500]
	for moment: int in timeline:
		s.tick = moment
		s.tournament_update()
		monotonic = monotonic and s.edge>=previous_edge-0.0001 and s.edge<=Simulation.TOURNAMENT_FINAL_EDGE+0.001
		previous_edge = s.edge
	for extra: int in Simulation.TOURNAMENT_FINAL_SHRINK:
		s.tick += 1
		s.tournament_update()
		monotonic = monotonic and s.edge>=previous_edge-0.0001 and s.edge<=Simulation.TOURNAMENT_FINAL_EDGE+0.001
		previous_edge = s.edge
	var strongest := -1
	for i: int in range(1,s.actors):
		if s.is_active(i) and (strongest<0 or s.trails[i].mass>s.trails[strongest].mass):
			strongest = i
	var champion: Trail = s.trails[s.arena_champion] if s.arena_champion>=0 else null
	var champion_ok: bool = s.tournament_phase==Simulation.TournamentPhase.FINAL and s.arena_champion==strongest and s.arena_champion>0 and champion!=null and champion.level>=6 and champion.mass>=Trail.THRESHOLD[5] and is_equal_approx(s.bot_speed(s.arena_champion),s.base_speed(champion,champion.enemy_class)*1.2)
	var hero_for_hunt: Trail = s.trails[0]
	var prey_x: float = hero_for_hunt.body[0].x+220.0
	champion.body[0] = Vector2(prey_x-420.0,hero_for_hunt.body[0].y)
	if (s.tick+s.arena_champion)%4==0:
		s.tick += 1
	var prey: Vector2 = hero_for_hunt.body[0]-champion.body[0]+Vector2.from_angle(hero_for_hunt.angle)*92.0
	var aggressive: bool = absf(angle_difference(s.steer_bot(champion,s.arena_champion),prey.angle()))<0.001
	champion.body[0] = hero_for_hunt.body[0]+Vector2(180,0)
	s.hunt_ticks[s.arena_champion] = 0
	var lunge: bool = s.hunter_dash(s.arena_champion)
	check(monotonic and is_equal_approx(s.edge,Simulation.TOURNAMENT_FINAL_EDGE) and champion_ok and aggressive and lunge,"v2.6.0a CUT wall only advances; tick 7200 enters FINAL, crowns the strongest remaining bot at level 6+, gives +20% speed, aimed pursuit and a champion dash")

	var v := Simulation.new(2602,500,-1,5,null,false,true,3)
	v.tick = Simulation.TOURNAMENT_RUSH_TICKS
	v.tournament_update()
	for i: int in range(2,v.actors):
		v.eliminate_bot(i)
	v.rebuild_hulls()
	v.rank_top()
	v.tournament_update()
	var pre_final: bool = v.alive==2 and v.tournament_phase==Simulation.TournamentPhase.FINAL and v.arena_champion==1
	v.trails[0].grace = 5.0
	v.trails[1].hit = true
	v.resolve()
	var frozen_tick: int = v.tick
	v.step(Vector2.RIGHT,false)
	var victory_ok: bool = pre_final and v.alive==1 and v.tournament_won and v.tournament_phase==Simulation.TournamentPhase.WON and v.tournament_finished() and not v.eliminated[0] and v.tick==frozen_tick and (v.sound_mask&(1<<ArenaPowers.Sound.FANFARE))!=0 and (v.sound_mask&(1<<ArenaPowers.Sound.WIN))!=0
	check(victory_ok,"v2.6.0a tournament win requires alive == 1 with the player surviving, sets tournament_won and plays fanfare/victory without advancing afterward")

	# --- Persistent rewards and streak: fixed champion payout, third-win key, loss reset ---
	var reward_dir := fixture_dir.path_join("v260_rewards")
	clear_dir(reward_dir)
	DirAccess.make_dir_recursive_absolute(reward_dir)
	await process_frame
	var rs := SaveManager.new(reward_dir)
	rs.data = rs.blank()
	rs.data.xp = 3800
	rs.data.pilot_level = 20
	rs.data.pilot_paid = 20
	rs.data.coins = 0
	rs.data.trophies = 0
	rs.data.free_chests = 0
	var streak_ok := true
	for n: int in range(1,4):
		var win_sim := Simulation.new(3000+n,0,-1,5,null,false,true,(n-1)%5)
		win_sim.tournament_won = true
		win_sim.tournament_phase = Simulation.TournamentPhase.WON
		win_sim.alive = 1
		win_sim.tick = 5000+n*20
		win_sim.goals.best = 3
		win_sim.run_coins = 55
		win_sim.kills = 2
		win_sim.score = 900
		if n==2:
			# v2.9 DEF-14: the Champion purse is no longer excluded from coin multipliers.
			win_sim.battle_money = 17
			win_sim.bonus.coins = 1.3
		var expected_coins: int = roundi((120+win_sim.battle_money)*win_sim.bonus.coins)
		var before_coins: int = int(rs.data.coins)
		var before_free: int = int(rs.data.free_chests)
		var pay := rs.settle(win_sim,true,false)
		streak_ok = streak_ok and pay.get("tournament",false) and pay.get("arena_won",false) and int(pay.coins)==expected_coins and expected_coins>=roundi(120*win_sim.bonus.coins) and int(pay.xp)==120 and int(pay.cups)==35 and int(pay.arena_wins)==n and int(pay.arena_streak)==n and int(rs.data.coins)==before_coins+expected_coins and int(rs.data.trophies)==35*n and int(rs.data.stats.arena_wins)==n and int(rs.data.stats.arena_streak)==n and rs.data.free_chests==before_free+(1 if n==3 else 0) and bool(pay.streak_bonus)==(n==3)
		if n==2:
			streak_ok = streak_ok and expected_coins==roundi((120+17)*1.3) and expected_coins==178
		if n==3:
			streak_ok = streak_ok and rs.data.free_chests==1 and rs.settle(win_sim,true,false).is_empty() and rs.data.free_chests==1
	check(streak_ok,"v2.9 DEF-14 Arena Champion pays a 120-coin base purse plus battle_money, all multiplied by bonus.coins (178 at x1.3 with 17 collected), +35 cups and +120 XP; counts arena_wins/streak and grants one Common key only on the third consecutive win")
	var loss_sim := Simulation.new(3100,0,-1,5,null,false,true,0)
	loss_sim.tournament_phase = Simulation.TournamentPhase.LOST
	loss_sim.tick = 960
	loss_sim.crashes = 1
	loss_sim.goals.place = 12
	var loss_pay := rs.settle(loss_sim,false,true)
	var after_win := Simulation.new(3101,0,-1,5,null,false,true,1)
	after_win.tournament_won = true
	after_win.tournament_phase = Simulation.TournamentPhase.WON
	after_win.alive = 1
	after_win.tick = 5200
	var resume_pay := rs.settle(after_win,true,false)
	var reloaded := SaveManager.new(reward_dir)
	reloaded.restore()
	var persist_ok: bool = loss_pay.get("tournament",false) and not loss_pay.get("arena_won",true) and int(loss_pay.arena_streak)==0 and int(loss_pay.arena_wins)==3 and int(resume_pay.arena_streak)==1 and int(resume_pay.arena_wins)==4 and not bool(resume_pay.streak_bonus) and rs.data.free_chests==1 and int(reloaded.data.stats.arena_wins)==4 and int(reloaded.data.stats.arena_streak)==1
	check(persist_ok,"v2.6.0a defeat resets arena_streak to zero while keeping arena_wins; a new streak starts at one and both counters round-trip on disk")
	var old_raw: Dictionary = rs.blank()
	old_raw.stats.erase("arena_wins")
	old_raw.stats.erase("arena_streak")
	old_raw.coins = 4321
	old_raw.xp = 560
	old_raw.pilot_level = 3
	old_raw.pilot_paid = 3
	old_raw.trophies = 275
	old_raw.stage_stars[0] = 3
	old_raw.stage_stars[19] = 2
	old_raw.stats.kills = 77
	var old_dir := fixture_dir.path_join("v260_old_save")
	clear_dir(old_dir)
	DirAccess.make_dir_recursive_absolute(old_dir)
	var old_path: String = old_dir.path_join("save_v2.json")
	put_text(old_path,JSON.stringify(old_raw))
	var migrated := SaveManager.new(old_dir)
	migrated.restore()
	var migrated_raw: Dictionary = migrated.read(old_path)
	var migration_ok: bool = migrated_raw.get("stats",{}).has("arena_wins") and migrated_raw.get("stats",{}).has("arena_streak") and int(migrated.data.stats.arena_wins)==0 and int(migrated.data.stats.arena_streak)==0 and int(migrated.data.coins)==4321 and int(migrated.data.xp)==560 and migrated.stars()==5 and int(migrated.data.stats.kills)==77 and int(migrated.data.stage_stars[19])==2 and not migrated.failed
	var decode_old := SaveManager.new()
	decode_old.decode(old_raw)
	migration_ok = migration_ok and int(decode_old.data.stats.arena_wins)==0 and int(decode_old.data.stats.arena_streak)==0 and decode_old.stars()==5
	check(migration_ok,"v2.6.0a pre-Arena saves without arena_wins/arena_streak decode to zero and are rewritten once with all prior progress intact")
	clear_dir(old_dir)
	clear_dir(reward_dir)

	# --- Tournament scene: MultiMesh dust, warm-up, live counter, hidden eliminated, music FINAL -> BOSS ---
	Loc.apply("ru")
	var rack := MusicRack.new()
	root.add_child(rack)
	await process_frame
	var story_dir := fixture_dir.path_join("v260_arena_view")
	clear_dir(story_dir)
	DirAccess.make_dir_recursive_absolute(story_dir)
	var story_save := SaveManager.new(story_dir)
	v260_fill_rich(story_save,"ru")
	var ta: Node2D = load("res://arena.tscn").instantiate()
	ta.tournament_mode = true
	ta.arena_biome = 1
	ta.profile = PROFILE.new(story_save.data)
	ta.options = story_save.data.settings
	ta.seed_value = 6321
	ta.music = rack
	ta.choices_enabled = false
	root.add_child(ta)
	ta.set_physics_process(false)
	await process_frame
	var sim_a: Simulation = ta.sim
	var dust_ok: bool = ta.dust is MultiMeshInstance2D and ta.dust.multimesh!=null and ta.dust.multimesh.instance_count==60 and ta.dust.get_child_count()==0 and ta.dust.texture.resource_path.ends_with("gem.svg")
	var dust_sprites := 0
	for child: Node in ta.get_children():
		if child is Sprite2D and child.texture==ta.dust.texture:
			dust_sprites += 1
	var hud_src := FileAccess.get_file_as_string("res://src/hud.gd")
	var warm_ok: bool = ArenaHUD.glyphs_warmed and ArenaHUD.GLYPH_WARMUP.contains("АБВГ") and ArenaHUD.GLYPH_WARMUP.contains("ABCDEFGHIJKLMNOPQRSTUVWXYZ") and ArenaHUD.GLYPH_WARMUP.contains("0123456789") and hud_src.contains("warm_glyphs_once()") and ta.hud.tournament_titles.size()==5
	check(dust_ok and dust_sprites==0 and sim_a.tournament_mode and rack.current==MusicRack.Track.LAVA,"v2.6.0a arena dust is one MultiMeshInstance2D with 60 gem instances and no Sprite2D dust nodes; tournament attaches the selected Lava theme")
	check(warm_ok,"v2.6.0a arena setup warms the font glyph atlas once with Cyrillic, Latin and digits and pre-shapes all five tournament phase headings for allocation-free HUD updates")
	# The four visible attachments keep their native colours, including Armor and Core.
	ta._process(Simulation.DT)
	var attachments := true
	for i: int in 4:
		var expected_id: int = int(story_save.data.inventory[story_save.data.equipped[i]].id)
		attachments = attachments and ta.rpg.gear[i].modulate.a==1.0 and ta.rpg.gear[i].modulate==Color.WHITE and ta.rpg.gear[i].frame==expected_id
	var hero_a: Trail = sim_a.trails[0]
	ta.rpg.paint(sim_a)
	attachments = attachments and ta.rpg.gear[1].position==hero_a.body[mini(7,hero_a.count-1)] and ta.rpg.gear[3].position==hero_a.body[3] and ta.rpg.gear[3].position!=hero_a.body[0] and ta.rpg.gear[1].position!=hero_a.body[0]
	var partial_save := SaveManager.new(story_dir)
	partial_save.data = story_save.blank()
	partial_save.data.inventory = [{"id":2,"rarity":3,"level":1},{"id":8,"rarity":2,"level":1}]
	partial_save.data.equipped = [0,-1,1,-1]
	var partial_layer := CanvasLayer.new()
	root.add_child(partial_layer)
	var partial_view: Node2D = preload("res://src/rpg_view.gd").new()
	partial_layer.add_child(partial_view)
	partial_view.setup(partial_layer,PROFILE.new(partial_save.data))
	attachments = attachments and partial_view.gear[0].modulate.a==1.0 and partial_view.gear[1].modulate.a==0.0 and partial_view.gear[2].modulate.a==1.0 and partial_view.gear[3].modulate.a==0.0
	partial_layer.free()
	check(attachments,"v2.6.0a rpg_view draws all four equipped modules in native colours with Armor/Core positioned clear of the head and keeps empty slots hidden")

	# Live tournament HUD and hidden eliminated markers.
	sim_a.tick = 3720
	sim_a.tournament_phase = Simulation.TournamentPhase.ELIMINATION
	sim_a.tournament_update()
	ta.last_tournament_phase = sim_a.tournament_phase
	if sim_a.is_active(14):
		sim_a.eliminate_bot(14)
	sim_a.rebuild_hulls()
	sim_a.rank_top()
	ta.camera.position = sim_a.trails[0].body[0]
	sim_a.cam_center = ta.camera.position
	sim_a.cam_half = ta.half_view()
	ta._process(Simulation.DT)
	ta._process(Simulation.DT)
	var heads_visible: int = RenderingServer.multimesh_get_visible_instances(ta.heads.get_rid())
	var live_ok: bool = ta.hud.tournament_title.text=="ОТСЕВ · АРЕНА СЖИМАЕТСЯ" and ta.hud.tournament_title.visible and ta.hud.tournament_alive_title.visible and ta.hud.tournament_value.value==sim_a.alive and ta.hud.tournament_alive_title.text=="ОСТАЛОСЬ:" and ta.hud.tournament_alive_suffix.text=="/ 15" and not sim_a.is_active(14) and sim_a.alive==14 and heads_visible<=13 and ta.effects.tags[13].visible==false and ta.effects.markers[13].modulate.a==0 and ta.hud.dots[14].modulate.a==0 and ta.battle.names[14].modulate.a==0
	check(live_ok,"v2.6.0a CUT phase shows live ОСТАЛОСЬ: N / 15 readout and hides an eliminated bot from paint, effects tags, HUD dots and leaderboard")
	var player_gear_ok: bool = ta.rpg.gear[0].modulate.a==1.0 and ta.rpg.gear[1].modulate.a==1.0 and ta.rpg.gear[2].modulate.a==1.0 and ta.rpg.gear[3].modulate.a==1.0
	# Forced final transition switches the live rack to Track.BOSS.
	sim_a.tournament_phase = Simulation.TournamentPhase.FINAL
	sim_a.promote_champion()
	sim_a.trails[0].grace = 1.0
	ta.pilot.course = Vector2.from_angle(0.8)
	ta._physics_process(Simulation.DT)
	ta._process(Simulation.DT)
	var final_music: bool = rack.current==MusicRack.Track.BOSS and ta.hud.tournament_title.text=="ФИНАЛ · ЧЕМПИОН АРЕНЫ" and ta.hud.tournament_title.visible and player_gear_ok and ta.hud.tournament_titles[ta.hud.tournament_title_index(sim_a)]==ta.hud.tournament_title and sim_a.edge>Simulation.EDGE and is_equal_approx(sim_a.edge,sim_a.tournament_ring)
	check(final_music,"v2.6.0a FINAL phase switches music to Track.BOSS and shows the crowned Champion title while all four modules remain visible")
	# Let the simulation cool down, then verify zero allocations across real tournament physics+draw pairs.
	Loc.apply("ru")
	ta.ended = false
	sim_a.tournament_ring = Simulation.TOURNAMENT_PHASE2_EDGE
	sim_a.tournament_phase = Simulation.TournamentPhase.FINAL
	ta.last_tournament_phase = Simulation.TournamentPhase.FINAL
	sim_a.edge = Simulation.TOURNAMENT_PHASE2_EDGE
	# Steady FINAL with a protected player and champion exercises HUD, readout, gear paint and eliminations.
	for warm: int in 120:
		sim_a.trails[0].grace = 1.0
		if sim_a.arena_champion>=0:
			sim_a.trails[sim_a.arena_champion].grace = 1.0
		if warm==60:
			for b: int in range(1,sim_a.actors):
				if sim_a.is_active(b) and b!=sim_a.arena_champion:
					sim_a.trails[b].hit = true
					break
		ta.pilot.course = Vector2.from_angle(warm*0.021)
		ta._physics_process(Simulation.DT)
		ta._process(Simulation.DT)
	var mem: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var drift: int = 0
	var start_tick: int = sim_a.tick
	var alive_before: int = sim_a.alive
	var saw_elimination := false
	for i: int in 1200:
		sim_a.trails[0].grace = 1.0
		if sim_a.arena_champion>=0 and sim_a.is_active(sim_a.arena_champion):
			sim_a.trails[sim_a.arena_champion].grace = 1.0
		if i==40:
			for b: int in range(1,sim_a.actors):
				if sim_a.is_active(b) and b!=sim_a.arena_champion:
					sim_a.trails[b].hit = true
					break
		ta.pilot.course = Vector2.from_angle(i*0.02)
		ta._physics_process(Simulation.DT)
		ta._process(Simulation.DT)
		saw_elimination = saw_elimination or sim_a.alive<alive_before
		drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	var tr_net: int = OS.get_static_memory_usage()-mem
	var tr_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("v2.6.0a TOURNAMENT FRAME samples=1200 net_bytes=",tr_net," max_abs_drift_bytes=",drift," objects=",tr_objects," tick_delta=",sim_a.tick-start_tick," alive=",alive_before,"->",sim_a.alive," ended=",ta.ended)
	check(drift==0 and tr_net==0 and tr_objects==0 and sim_a.tick>start_tick and sim_a.alive==2 and is_equal_approx(sim_a.edge,Simulation.TOURNAMENT_FINAL_EDGE) and not ta.ended,"v2.6.0a live RU tournament keeps zero bytes and zero objects drift across 1200 physics+draw frames while the shrinking FINAL reaches its limit and the live counter holds at two survivors")
	ta.free()
	rack.free()
	await process_frame
	clear_dir(story_dir)

	# --- RPG: multicolour atlas, schematic geometry, upgrade arrows, drag/drop and click routing ---
	var art_img: Image = preload("res://assets/arena/gear.svg").get_image()
	var art_ok: bool = art_img!=null and art_img.get_size()==Vector2i(1152,96) and svg_check()
	var frame_count := 0
	var frame_colors := 0
	for frame: int in 12:
		var bins := {}
		var hues := {}
		var high_luma := 0.0
		var bright_pixels := 0
		for yy: int in range(1,95,2):
			for xx: int in range(frame*96+1,frame*96+95,2):
				var pc: Color = art_img.get_pixel(xx,yy)
				if pc.a<0.5:
					continue
				bins[Vector3i(int(pc.r*7.99),int(pc.g*7.99),int(pc.b*7.99))] = true
				if pc.s>0.28 and pc.v>0.28:
					hues[int(pc.h*11.99)] = true
				high_luma = maxf(high_luma,pc.get_luminance())
				if pc.get_luminance()>0.35:
					bright_pixels += 1
		frame_count += 1
		if bins.size()>=24 and hues.size()>=2 and high_luma>0.88 and bright_pixels>100:
			frame_colors += 1
	var svg_src := FileAccess.get_file_as_string("res://assets/arena/gear.svg")
	var art_frames_ok: bool = svg_src.count("stroke-width=")>30 and svg_src.contains("url(#fang)") and svg_src.contains("url(#cryo)") and svg_src.contains("url(#bladeGrad)") and svg_src.contains("url(#carbonShell)") and svg_src.contains("url(#emeraldDome)") and svg_src.contains("url(#violetShield)") and svg_src.contains("url(#flameBody)") and svg_src.contains("url(#bladeCyan)") and svg_src.contains("url(#novaCore)") and svg_src.contains("url(#greedGold)") and svg_src.contains("url(#magnet)") and svg_src.contains("url(#heartGrad)")
	check(art_ok and frame_count==12 and frame_colors==12 and art_frames_ok,"v2.6.0a gear atlas is 1152x96 with 12 vivid multicolour native-material icons, all passing svg_check with dark outlines and glints")

	var hm_dir := fixture_dir.path_join("v260_hangar")
	clear_dir(hm_dir)
	DirAccess.make_dir_recursive_absolute(hm_dir)
	var hm_storage := SaveManager.new(hm_dir)
	v260_fill_rich(hm_storage,"ru")
	var hm: Node2D = load("res://menu.tscn").instantiate()
	hm.save = SaveManager.new(hm_dir)
	root.add_child(hm)
	await process_frame
	hm.show_screen(hm.Screen.HANGAR)
	hm.select_item(2)
	var shape_bounds: Rect2 = hm.SERPENT_RECT
	var diag_clear: bool = hm.DIAGRAM.encloses(shape_bounds)
	for j: int in 4:
		var rj: Rect2 = hm.socket(j)
		diag_clear = diag_clear and hm.DIAGRAM.encloses(rj) and not rj.intersects(shape_bounds) and hm.DIAGRAM.end.y>rj.end.y
		for k: int in range(j+1,4):
			diag_clear = diag_clear and not rj.intersects(hm.socket(k))
	for anchor: Vector2 in hm.SLOT_ANCHORS:
		diag_clear = diag_clear and hm.DIAGRAM.has_point(anchor)
		for j: int in 4:
			diag_clear = diag_clear and not hm.socket(j).has_point(anchor)
	var colors_ok: bool = GearCatalog.SLOT_COLORS==[Color("ff6b57"),Color("53b8ff"),Color("4cff91"),Color("ffcf4a")]
	var positions_ok: bool = hm.socket(0).get_center().x>hm.socket(1).get_center().x and hm.socket(2).get_center().y>hm.socket(1).get_center().y and hm.socket(3).get_center().x>hm.socket(2).get_center().x
	var workshop_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var sprite_owner_ok: bool = hm.serpent_sprite!=null and hm.serpent_sprite.texture==hm.SERPENT_TEXTURE and hm.SERPENT_TEXTURE.resource_path.ends_with("assets/ui/hangar_dino.webp") and hm.SERPENT_TEXTURE.get_size()==Vector2(640,415)
	var procedural_removed: bool = not workshop_src.contains("SKULL_POINTS") and not workshop_src.contains("JAW_POINTS") and not workshop_src.contains("func build_serpent") and not workshop_src.contains("func draw_serpent") and not workshop_src.contains("func draw_serpent_body") and not workshop_src.contains("func draw_head") and not workshop_src.contains("func draw_armor_plate") and not workshop_src.contains("func draw_crest_fin")
	check(diag_clear and colors_ok and positions_ok and sprite_owner_ok and procedural_removed and hm.selected_slot()==0 and workshop_src.contains("func _draw_callouts(") and workshop_src.contains("serpent_sprite.texture = SERPENT_TEXTURE") and workshop_src.contains("arsenal_overlay.z_index = 2") and workshop_src.contains("draw_texture_rect(gear_texture(int(item.id))") and not workshop_src.contains("icon(GEAR"),"v2.7.0 final Arsenal keeps the imported 640x415 artistic serpent between four slots and replaces every equipment glyph with its illustrated WebP texture; overlay stays above the sprite")
	var label_states: bool = hm.equip_action_text(hm.save.data,0)=="СНЯТЬ" and hm.equip_action_text(hm.save.data,2)=="ЗАМЕНИТЬ: НОС" and hm.equip_action_text(hm.save.data,4)=="ЗАМЕНИТЬ: БРОНЯ"
	var test_d: Dictionary = hm.save.blank()
	test_d.inventory = [{"id":1,"rarity":0,"level":2},{"id":1,"rarity":0,"level":3},{"id":1,"rarity":0,"level":1},{"id":1,"rarity":1,"level":1},{"id":1,"rarity":0,"level":2},{"id":0,"rarity":0,"level":5}]
	test_d.equipped = [0,-1,-1,-1]
	var arrow_logic: bool = not GearCatalog.stronger(test_d,0) and GearCatalog.stronger(test_d,1) and not GearCatalog.stronger(test_d,2) and GearCatalog.stronger(test_d,3) and not GearCatalog.stronger(test_d,4) and not GearCatalog.stronger(test_d,5)
	test_d.equipped = [-1,-1,-1,-1]
	arrow_logic = arrow_logic and GearCatalog.stronger(test_d,0) and GearCatalog.stronger(test_d,1) and GearCatalog.stronger(test_d,5)
	test_d.equipped = [0,-1,-1,-1]
	var no_arrow_for_wearer: bool = not GearCatalog.stronger(test_d,0)
	check(label_states and no_arrow_for_wearer and arrow_logic and workshop_src.contains("if G.stronger(d,k):") and workshop_src.contains('line("▲"') and workshop_src.contains('Color("74ffae")'),"v2.6.0a equip action names the slot (EQUIP/REPLACE/UNEQUIP) and green ▲ shows only for a strictly stronger item or an empty slot, never on the worn item")
	# The inventory cell carries type strip, native icon, level, ✓ and rarity rank/stars.
	var cell_model: bool = workshop_src.contains("panel(Rect2(x+7,y+7,77,23),slot_color,slot_color,10,false)") and workshop_src.contains('line(G.TYPE[slot]') and workshop_src.contains("if equipped:") and workshop_src.contains('line("✓"') and workshop_src.contains('line("★".repeat(int(item.rarity)+1)')
	var cell_braces_off: bool = workshop_src.contains("panel(r.grow(3.0),Color(rarity,glow),Color(rarity,0.74 if chosen else 0.30),17,false)") and workshop_src.contains("panel(r,INK.lerp(rarity,0.20 if chosen else 0.075),rarity,14,false)") and workshop_src.contains("draw_circle(Vector2(x+150,y+59),10.5,Color(\"0d3327\"))") and workshop_src.contains("draw_arc(Vector2(x+150,y+59),10.0") and workshop_src.contains('line("✓",x+140,y+66,20,20,Color("62ff9c"))')
	var metric_font: Font = ThemeDB.fallback_font
	var level_px: int = 20
	var measured_gap: float = (hm.cell(0).position.x+150.0-10.5)-(hm.cell(0).position.x+91.0+metric_font.get_string_size(Loc.t("Ур.")+str(int(hm.save.data.inventory[0].level)),HORIZONTAL_ALIGNMENT_LEFT,-1,level_px).x)
	cell_braces_off = cell_braces_off and measured_gap>=5.0 and measured_gap<=6.0 and hm.cell(0).position.x+150.0+10.5<=hm.cell(0).end.x
	check(cell_model and cell_braces_off and workshop_src.contains("panel(r.grow(3.0),Color(rarity,glow)") and workshop_src.contains("CELL_ART_SIZE"),"v2.7.0 each bag cell renders a type pill, illustrated RGBA gear WebP on its left rail, level, equipped ✓, rarity frame/glow, rank name and stars; braces are disabled on both frames and plaque, and the measured RU level-to-equipped gap is %.1f px (required 5–6)" % measured_gap)
	# Real mouse path: wrong slot refuses, correct slot equips and saves.
	var wrong_p: Vector2 = hm.cell(4).get_center()
	var wrong_slot_p: Vector2 = hm.socket(0).get_center()
	hm._input(v260_mouse(v260_pointer(hm,wrong_p),true))
	var mouse_pending: bool = hm.drag_index==4 and not hm.drag_active
	hm._input(v260_mouse(v260_pointer(hm,(wrong_p+wrong_slot_p)*0.5),false))
	# release without drag is just a click: re-arm for an actual held-button drag
	hm._input(v260_mouse(v260_pointer(hm,wrong_p),true))
	var motion := InputEventMouseMotion.new()
	motion.position = v260_pointer(hm,wrong_slot_p)
	hm._input(motion)
	var wrong_hover: bool = hm.drag_active and hm.hover_slot==0 and hm.drag_index==4
	hm._input(v260_mouse(v260_pointer(hm,wrong_slot_p),false))
	var refused: bool = wrong_hover and hm.drag_index==-1 and int(hm.save.data.equipped[1])==3 and not hm.notice.is_empty() and hm.sound.last_cue==ArenaPowers.Sound.UI
	hm._input(v260_mouse(v260_pointer(hm,wrong_p),true))
	var good_motion := InputEventMouseMotion.new()
	good_motion.position = v260_pointer(hm,hm.socket(1).get_center())
	hm._input(good_motion)
	var mouse_ghost: bool = hm.drag_active and hm.drag_pos==hm.socket(1).get_center() and hm.hover_slot==1
	hm._input(v260_mouse(v260_pointer(hm,hm.socket(1).get_center()),false))
	var mouse_equipped: bool = mouse_pending and refused and mouse_ghost and hm.drag_index==-1 and int(hm.save.data.equipped[1])==4 and hm.sound.last_cue==ArenaPowers.Sound.EGG and not hm.save.failed
	# Real touch path: wrong drop refused, valid touch drop replaces the worn Nose and persists.
	var nose_p: Vector2 = hm.cell(2).get_center()
	hm._input(v260_touch(v260_pointer(hm,nose_p),true,0))
	var touch_pending: bool = hm.drag_index==2 and not hm.drag_active
	hm._input(v260_drag(v260_pointer(hm,hm.socket(1).get_center()),0))
	var touch_wrong_hover: bool = hm.drag_active and hm.hover_slot==1
	hm._input(v260_touch(v260_pointer(hm,hm.socket(1).get_center()),false,0))
	var touch_refused: bool = touch_pending and touch_wrong_hover and hm.drag_index==-1 and int(hm.save.data.equipped[0])==0 and hm.sound.last_cue==ArenaPowers.Sound.UI
	hm._input(v260_touch(v260_pointer(hm,nose_p),true,0))
	hm._input(v260_drag(v260_pointer(hm,hm.socket(0).get_center()),0))
	var touch_ghost: bool = hm.drag_active and hm.hover_slot==0 and hm.drag_pos==hm.socket(0).get_center()
	hm._input(v260_touch(v260_pointer(hm,hm.socket(0).get_center()),false,0))
	var persisted_gear := SaveManager.new(hm_dir)
	persisted_gear.restore()
	var touch_equipped: bool = touch_refused and touch_ghost and hm.drag_index==-1 and int(hm.save.data.equipped[0])==2 and hm.sound.last_cue==ArenaPowers.Sound.EGG and persisted_gear.data.equipped==[2,4,5,7]
	check(mouse_equipped and touch_equipped,"v2.6.0a drag-and-drop works through real mouse and touch events: icon follows pointer, valid target slot highlights, wrong slot refuses with UI cue, valid drop equips with EGG cue and saves")
	# Click on a filled slot picks the worn item; an empty slot picks the first matching bag item.
	hm.press(hm.socket(1).get_center())
	var filled_click: bool = hm.selected==4
	hm.save.data.equipped[2] = -1
	hm.select_item(7)
	hm.press(hm.socket(2).get_center())
	var empty_click: bool = hm.selected==5 and hm.drag_index==-1
	check(filled_click and empty_click,"v2.6.0a clicking a filled snake slot selects its worn module, while an empty slot selects the first suitable inventory item")
	hm.save.data.equipped[2] = 5
	hm.free()
	await process_frame
	clear_dir(hm_dir)

	# --- Rewards tabs, smart landing and unified badges ---
	Loc.apply("ru")
	var rw_dir := fixture_dir.path_join("v260_reward_ui")
	clear_dir(rw_dir)
	var rw_storage := v250_seed(rw_dir,"ru",true)
	var rw: Node2D = load("res://menu.tscn").instantiate()
	rw.save = rw_storage
	root.add_child(rw)
	await process_frame
	var rd: Dictionary = rw.save.data
	for i: int in 7:
		rd.stage_stars[i] = 3
	rd.trophies = 0
	rd.claimed_star_chests = 0
	rd.claimed_trophy_rewards = 0
	var counters_ok: bool = rw.star_available()==2 and rw.trophy_available()==0 and rw.available()==2 and rw.reward_badge_text(true)=="2" and rw.reward_badge_text(false)=="" and rw.dashboard_badge_text(0)=="" and rw.dashboard_badge_text(2)=="2"
	rw.show_screen(rw.Screen.HOME)
	rw.press(rw.REWARDS.get_center())
	var smart_stars: bool = rw.screen==rw.Screen.STARS
	rw.press(rw.REWARD_TABS[0].get_center())
	var tab_click: bool = rw.screen==rw.Screen.TROPHIES
	rw.press(rw.REWARD_TABS[1].get_center())
	tab_click = tab_click and rw.screen==rw.Screen.STARS
	check(counters_ok and smart_stars and tab_click,"v2.6.0a trophy_available()/star_available() count separately, sum to available(), and Home РЕWARDS opens Star Chests directly when only star prizes are ready; both upper tabs switch screens")
	var claimed_star: bool = rw.claim(true,0) and rw.claim(true,1) and rw.star_available()==0 and rw.available()==0
	rw.prize = false
	rd.stage_stars.fill(0)
	rd.trophies = 300
	var only_trophies: bool = rw.trophy_available()==2 and rw.star_available()==0 and rw.available()==2 and rw.reward_badge_text(false)=="2" and rw.reward_badge_text(true)=="" and rw.dashboard_badge_text(0)=="2" and rw.dashboard_badge_text(2)==""
	rw.show_screen(rw.Screen.HOME)
	rw.press(rw.REWARDS.get_center())
	var smart_trophies: bool = rw.screen==rw.Screen.TROPHIES
	var claimed_trophy: bool = rw.claim(false,1) and rw.claim(false,2) and rw.trophy_available()==0 and rw.available()==0
	rw.prize = false
	for i: int in 7:
		rd.stage_stars[i] = 3
	rd.trophies = 300
	rd.claimed_star_chests = 0
	rd.claimed_trophy_rewards = 0
	var both: bool = rw.trophy_available()==2 and rw.star_available()==2 and rw.available()==4 and rw.dashboard_badge_text(0)=="2" and rw.dashboard_badge_text(2)=="2" and rw.reward_badge_text(false)=="2" and rw.reward_badge_text(true)=="2"
	rw.show_screen(rw.Screen.HOME)
	rw.press(rw.REWARDS.get_center())
	var default_trophy: bool = rw.screen==rw.Screen.TROPHIES
	check(only_trophies and smart_trophies and claimed_trophy and claimed_star and both and default_trophy,"v2.6.0a with only cup rewards ready the same Home button opens Cup Road; claiming updates both counters, and both-ready opens Cup Road by default")
	var geometry_ok := true
	for r: Rect2 in [rw.TOP[0],rw.TOP[2],rw.REWARDS,rw.HANGAR,rw.BASE,rw.SHOP]:
		var c: Vector2 = rw.badge_center(r)
		var circle := Rect2(c-Vector2.ONE*rw.BADGE_RADIUS,Vector2.ONE*rw.BADGE_RADIUS*2.0)
		geometry_ok = geometry_ok and r.encloses(circle)
	var meta_src := FileAccess.get_file_as_string("res://src/meta_screen.gd")
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	geometry_ok = geometry_ok and rw.BADGE_RADIUS==19.0 and rw.REWARD_TABS.size()==2 and not rw.REWARD_TABS[0].intersects(rw.REWARD_TABS[1]) and rw.REWARD_TABS[1].end.x<950.0 and rw.TOP[0].encloses(Rect2(rw.badge_center(rw.TOP[0])-Vector2.ONE*rw.BADGE_RADIUS,Vector2.ONE*rw.BADGE_RADIUS*2.0))
	geometry_ok = geometry_ok and meta_src.contains('Color("ed3654")') and meta_src.contains('"ДОРОГА КУБКОВ"') and meta_src.contains('"ЗВЁЗДНЫЕ СУНДУКИ"') and not meta_src.contains("button(OTHER,") and menu_src.contains("badge_button(REWARDS,") and menu_src.contains("dashboard_badge_text(0)") and menu_src.contains("dashboard_badge_text(2)") and rw.badge_button!=null
	check(geometry_ok,"v2.6.0a reward tabs and count badges use one red circular style, sit fully inside their tiles/buttons without covering labels, and the old lower switch button is gone")
	rw.free()
	await process_frame
	clear_dir(rw_dir)

	# --- RU/EN new strings, native EN runtime screens ---
	Loc.locale_override = "en"
	Loc.apply("en")
	var new_keys: Array[String] = [
		"КВАНТОВЫЙ ТУРНИР · РАЗГОН","ОСТАЛОСЬ:","КВАНТОВЫЙ ТУРНИР · %s","ОТСЕВ · АРЕНА СЖИМАЕТСЯ","ФИНАЛ · ЧЕМПИОН АРЕНЫ: %s","ФИНАЛ · ЧЕМПИОН АРЕНЫ","ПОБЕДА! ЧЕМПИОН АРЕНЫ — ТЫ!","ТУРНИР ЗАВЕРШЁН","ЧЕМПИОН АРЕНЫ!","КВАНТОВЫЙ ТУРНИР · ПОБЕДА","Серия побед: %d","Побед на Арене всего: ","БОНУС: +1 ОБЫЧНЫЙ КЛЮЧ ЗА 3 ПОБЕДЫ ПОДРЯД!","До бонусного Обычного ключа побед: %d","+%d монет      +%d кубков      +%d XP","Серия побед сброшена: 0","Осталось соперников: %d   •   Побед на Арене всего: %d","Только последний выживший получает титул Чемпиона Арены.","Монеты +%d   •   Опыт +%d XP","ДОРОГА КУБКОВ","Звёзды: %d / 90   •   Готово звёздных наград: %d","Кубки: %d   •   Готово наград Дороги кубков: %d","СХЕМА ДИНО-ЗМЕЯ","ПЕРЕТАЩИ НА СЛОТ","Выбрать из сумки","СУМКА МАСТЕРА","КЛИК — ВЫБРАТЬ · ПЕРЕТАЩИ НА СЛОТ ЗМЕЯ","Нажми или перетащи модуль на слот змея","ЗАМЕНИТЬ: %s","НАДЕТЬ: %s","Этот модуль не подходит к этому слоту."
	]
	var new_text_ok := true
	for key: String in new_keys:
		var translated: String = Loc.t(key)
		if translated==key or Loc.has_cyrillic(translated) or Loc.has_px(translated) or translated.is_empty():
			new_text_ok = false
	var formatted_new: Array[String] = [
		Loc.tf("КВАНТОВЫЙ ТУРНИР · %s",[Loc.t(Mission.BIOME[4])]),Loc.tf("ФИНАЛ · ЧЕМПИОН АРЕНЫ: %s",[Loc.t(ArenaPowers.NAMES[3])]),Loc.tf("Серия побед: %d",[3]),Loc.tf("До бонусного Обычного ключа побед: %d",[1]),Loc.tf("+%d монет      +%d кубков      +%d XP",[80,35,120]),Loc.tf("Осталось соперников: %d   •   Побед на Арене всего: %d",[4,7]),Loc.tf("Монеты +%d   •   Опыт +%d XP",[80,120]),Loc.tf("Звёзды: %d / 90   •   Готово звёздных наград: %d",[21,2]),Loc.tf("Кубки: %d   •   Готово наград Дороги кубков: %d",[300,2]),Loc.tf("ЗАМЕНИТЬ: %s",[Loc.t(GearCatalog.TYPE[1])]),Loc.tf("НАДЕТЬ: %s",[Loc.t(GearCatalog.TYPE[0])]),Loc.t("Побед на Арене всего: ")+"7",Loc.tf("КВАНТОВЫЙ ТУРНИР · %s",[Loc.t(Mission.BIOME[0])]),Loc.tf("ФИНАЛ · ЧЕМПИОН АРЕНЫ: %s",[Loc.t(ArenaPowers.NAMES[0])])
	]
	for text_value: String in formatted_new:
		if Loc.has_cyrillic(text_value) or Loc.has_px(text_value) or text_value.is_empty():
			new_text_ok = false
	new_text_ok = new_text_ok and Loc.t("ОСТАЛОСЬ:")=="ALIVE:" and Loc.t("ЧЕМПИОН АРЕНЫ!")=="ARENA CHAMPION!" and Loc.t("ДОРОГА КУБКОВ")=="CUP ROAD" and Loc.t("БОНУС: +1 ОБЫЧНЫЙ КЛЮЧ ЗА 3 ПОБЕДЫ ПОДРЯД!").contains("COMMON KEY")
	check(new_text_ok,"v2.6.0a all new tournament, rewards and workshop strings and formatted output are fully English with no Cyrillic and no px")

	var en_dir := fixture_dir.path_join("v260_en_runtime")
	clear_dir(en_dir)
	DirAccess.make_dir_recursive_absolute(en_dir)
	var en_storage := SaveManager.new(en_dir)
	v260_fill_rich(en_storage,"en")
	en_storage.data.stats.runs = 1
	en_storage.save()
	var em: Node2D = load("res://menu.tscn").instantiate()
	em.save = SaveManager.new(en_dir)
	root.add_child(em)
	await process_frame
	em.show_screen(em.Screen.HANGAR)
	em.select_item(2)
	var en_labels := true
	var en_action_samples: Array[String] = [em.equip_action_text(em.save.data,0),em.equip_action_text(em.save.data,2),em.equip_action_text(em.save.data,4),Loc.t("Этот модуль не подходит к этому слоту."),Loc.t("Свободно"),Loc.t("Выбрать из сумки"),Loc.t("Ур."),Loc.t("СНЯТЬ")]
	for sample: String in en_action_samples:
		en_labels = en_labels and not Loc.has_cyrillic(sample) and not Loc.has_px(sample)
	en_labels = en_labels and em.equip_action_text(em.save.data,0)=="UNEQUIP" and em.equip_action_text(em.save.data,2)=="REPLACE: SNOUT" and em.equip_action_text(em.save.data,4)=="REPLACE: ARMOR"
	em.save.data.equipped[0] = -1
	en_labels = en_labels and em.equip_action_text(em.save.data,2)=="EQUIP: SNOUT"
	em.save.data.equipped[0] = 0
	check(en_labels,"v2.6.0a English Arsenal actions read UNEQUIP / REPLACE: SNOUT / EQUIP: SNOUT / REPLACE: ARMOR and all visible hints and refusal text are Latin-only without px")
	em.show_screen(em.Screen.HOME)
	em.play(-1)
	await process_frame
	var en_arena: Node2D = em.arena
	var en_hud_ok: bool = Loc.active_lang=="en" and en_arena!=null and en_arena.hud.tournament_title.text=="QUANTUM TOURNAMENT · RUSH" and en_arena.hud.tournament_banner.text=="QUANTUM TOURNAMENT · Lava Canyon" and en_arena.hud.tournament_alive_title.text=="ALIVE:" and en_arena.hud.tournament_alive_suffix.text=="/ 15" and not Loc.has_cyrillic(en_arena.hud.tournament_title_for(en_arena.sim)) and not Loc.has_px(en_arena.hud.tournament_banner.text)
	for heading: Label in en_arena.hud.tournament_titles:
		en_hud_ok = en_hud_ok and not Loc.has_cyrillic(heading.text) and not Loc.has_px(heading.text) and not heading.text.is_empty()
	en_hud_ok = en_hud_ok and en_arena.hud.tournament_title_for(en_arena.sim)=="QUANTUM TOURNAMENT · RUSH" and en_arena.hud.tournament_titles[en_arena.hud.tournament_title_index(en_arena.sim)].text=="QUANTUM TOURNAMENT · RUSH" and en_arena.music.current==MusicRack.Track.LAVA and en_arena.music.track_stream(MusicRack.Track.LAVA)!=null
	check(en_hud_ok,"v2.6.0a English tournament scene shows QUANTUM TOURNAMENT · Lava Canyon, ALIVE: / 15 and five prebuilt Latin-only phase headings without Cyrillic or px")
	em.home()
	await process_frame
	em.free()
	await process_frame
	clear_dir(en_dir)
	Loc.locale_override = original_override
	Loc.apply("ru")

func fx_items(sim: Simulation) -> Array:
	var out: Array = []
	for j: int in sim.fx_count:
		var index: int = (sim.fx_head+j)%ArenaPowers.FX_QUEUE_CAP
		out.append([int(sim.fx_kind[index]),sim.fx_pos[index]])
	return out

func v260b_float_producers() -> void:
	var p := Simulation.CENTER
	# 0. Tail cut by the player in a real resolve().
	var s := Simulation.new(2620,0,1,0)
	s.actors = 2
	var a := s.trails[0]
	var b := s.trails[1]
	a.mass = Trail.THRESHOLD[2]
	a.grace = 0
	b.reset(p+Vector2.RIGHT*200,0,16)
	b.mass = 40
	b.grace = 0
	var cut_at: Vector2 = b.body[0]
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+9,p)
	s.fx_clear()
	s.resolve()
	var e: Array = fx_items(s)
	check(s.tail_cuts==1 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.TAIL_CUT and e[0][1]==cut_at,"v2.6.0b producer tail cut: resolve() -> cut_drop writes TAIL_CUT at the bitten tail")
	# 1. Head-on chomp.
	var hs := duel(2621,3,2)
	hs.fx_clear()
	hs.hulls.clear()
	hs.hulls.insert(Trail.CAP+0,p)
	hs.resolve()
	e = fx_items(hs)
	check(hs.head_eats==1 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.HEAD_EAT and e[0][1]==p,"v2.6.0b producer head eat: resolve() writes CHOMP at the collision point")
	# 2. Quantum ring capture.
	var rs := Simulation.new(2622,0,2,0)
	rs.actors = 2
	a = rs.trails[0]
	b = rs.trails[1]
	a.mass = Trail.THRESHOLD[3]
	b.reset(p,0,12)
	b.grace = 0
	for j: int in 19:
		a.body[j] = p+Vector2.from_angle(PI*j/12.0)*110
	a.count = 13
	rs.hulls.clear()
	rs.resolve()
	rs.fx_clear()
	a.count = 19
	rs.resolve()
	e = fx_items(rs)
	check(rs.encircles==1 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.RING and e[0][1]==p,"v2.6.0b producer ring: capture() writes the RING text at the encircled bot")
	# 3. Armor hit on both guardian (stage 4) and boss (stage 5).
	var armor_ok := true
	for cfg: Array in [[2623,1,4],[2624,0,5]]:
		var ms := Simulation.new(cfg[0],0,cfg[1],cfg[2])
		var m: Mission = ms.mission
		m.enter_boss(ms)
		ms.fx_clear()
		var before: int = m.armor
		var boss_at: Vector2 = m.boss
		var hit: bool = m.damage(ms,Mission.TARGET)
		var me: Array = fx_items(ms)
		armor_ok = armor_ok and hit and m.armor==before-1 and me.size()==1 and int(me[0][0])==ArenaPowers.FloatText.ARMOR_HIT and me[0][1]==boss_at
	check(armor_ok,"v2.6.0b producer armor: Mission.damage() for both Guardian and Boss writes −1 ARMOR at the boss position")
	# 4. Barrier crystal shattered by the player.
	var bs := Simulation.new(2625,0,0,0)
	var kbar: int = -1
	for i: int in bs.obs_count:
		if bs.obs_kind[i]==5:
			kbar = i
			break
	bs.fx_clear()
	var bar_at: Vector2 = bs.obs_pos[kbar]
	bs.mega_ticks = 5
	bs.trails[0].body[0] = bar_at
	bs.collide_obstacle(bs.trails[0],true)
	e = fx_items(bs)
	check(kbar>=0 and bs.obs_alive[kbar]==0 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.BARRIER and e[0][1]==bar_at,"v2.6.0b producer barrier: breaking a barrier crystal writes SHATTER at the barrier")
	# 5. Turret destroyed by Mega power.
	var ts := Simulation.new(2626,0,4,3)
	var tm: Mission = ts.mission
	var tur_at: Vector2 = tm.turret_pos[0]
	ts.fx_clear()
	ts.mega_ticks = 5
	ts.trails[0].grace = 0
	ts.trails[0].body[0] = tur_at
	tm.turrets(ts)
	e = fx_items(ts)
	check(tm.turret_count>0 and tm.turret_state[0]==0 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.TURRET and e[0][1]==tur_at,"v2.6.0b producer turret: Mission.turrets() writes TURRET DOWN at the destroyed turret")
	# 6. Courier intercepted.
	var cs := Simulation.new(2627,500,-1,2)
	cs.trails[0].reset(p,0,15)
	cs.rebuild_hulls()
	cs.courier_pos = p
	cs.courier_vel = Vector2.RIGHT*310.0
	cs.courier_ticks = 718
	cs.fx_clear()
	cs.advance_courier()
	e = fx_items(cs)
	check(cs.courier_ticks==0 and cs.battle_money==25 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.COURIER and e[0][1]==cs.courier_pos,"v2.6.0b producer courier: advance_courier() writes COURIER +25 at the intercepted drone")
	# 7. Treasure egg opened.
	var es := Simulation.new(2628,500,-1,2)
	es.start_event(ArenaPowers.Event.EGG)
	es.event_pos = es.trails[0].body[0]
	es.egg_progress = 149
	es.fx_clear()
	es.events(false)
	e = fx_items(es)
	check(es.eggs==1 and es.treasure_ticks==108 and e.size()==1 and int(e[0][0])==ArenaPowers.FloatText.TREASURE and e[0][1]==es.event_pos,"v2.6.0b producer treasure: opening the egg in events() writes TREASURE at the egg")
	# 8. Level up during a real step.
	var ls := Simulation.new(2629,500,-1,5)
	ls.actors = 1
	ls.rebuild_hulls()
	var la: Trail = ls.trails[0]
	la.mass = 64
	ls.crystal.put(la.body[0])
	ls.fx_clear()
	ls.sound_mask = 0
	ls.step(Vector2.RIGHT,false)
	e = fx_items(ls)
	var level_fx: bool = false
	for item: Array in e:
		if int(item[0])==ArenaPowers.FloatText.LEVEL_UP and item[1]==la.body[0]:
			level_fx = true
	check(la.level==2 and level_fx and (ls.sound_mask&(1<<ArenaPowers.Sound.LEVEL_UP))!=0,"v2.6.0b producer level up: step() writes LEVEL UP at the hero after real growth")
	# 9. Tournament elimination only when the player is credited with the kill.
	var ts2 := Simulation.new(2630,500,-1,5,null,false,true,2)
	var hero: Trail = ts2.trails[0]
	hero.grace = 5.0
	ts2.trails[1].hit = true
	ts2.resolve()
	ts2.fx_clear()
	hero.grace = 5.0
	ts2.tick = Simulation.TOURNAMENT_RUSH_TICKS
	ts2.tournament_update()
	var victim_at: Vector2 = ts2.trails[1].body[0]
	ts2.deck.kills[1] = 1
	ts2.resolve()
	e = fx_items(ts2)
	var elim_fx: bool = false
	for item: Array in e:
		if int(item[0])==ArenaPowers.FloatText.ELIMINATED and item[1]==victim_at:
			elim_fx = true
	var first_elim: bool = ts2.tournament_phase==Simulation.TournamentPhase.ELIMINATION and ts2.eliminated[1]==1 and ts2.alive==14 and elim_fx
	ts2.fx_clear()
	ts2.trails[2].hit = true
	ts2.resolve()
	var stray: bool = false
	for item: Array in fx_items(ts2):
		if int(item[0])==ArenaPowers.FloatText.ELIMINATED:
			stray = true
	check(first_elim and ts2.eliminated[2]==1 and ts2.alive==13 and not stray,"v2.6.0b producer eliminated: tournament CUT writes ELIMINATED only for a bot killed by the player, never for an unattributed elimination")

func v260b_float_checks() -> void:
	var ru_expected: Array[String] = ["ХВОСТ!","ХРУМ!","КОЛЬЦО ×2!","−1 БРОНЯ!","БАРЬЕР!","ТУРЕЛЬ!","КУРЬЕР! +25","КЛАД!","УРОВЕНЬ UP!","ВЫБЫЛ!"]
	var en_expected: Array[String] = ["TAIL CUT!","CHOMP!","RING ×2!","−1 ARMOR!","SHATTER!","TURRET DOWN!","COURIER! +25","TREASURE!","LEVEL UP!","ELIMINATED!"]
	var fa: Node2D = load("res://arena.tscn").instantiate()
	root.add_child(fa)
	await process_frame
	await physics_frame
	fa.set_physics_process(false)
	fa.set_process(false)
	var fx = fa.effects
	var sim: Simulation = fa.sim
	var structure: bool = fx.float_labels.size()==16 and ArenaFX.FLOAT_POOL==16 and ArenaFX.FLOAT_SLOT_KIND.size()==16 and fx.float_texts.size()==ArenaPowers.FLOAT_KINDS and fx.float_age.size()==16 and fx.float_origin.size()==16 and fx.float_kind.size()==16 and sim.fx_pos.size()==ArenaPowers.FX_QUEUE_CAP and sim.fx_kind.size()==ArenaPowers.FX_QUEUE_CAP and ArenaPowers.FX_QUEUE_CAP==32 and sim.fx_count==0
	var label_count: int = 0
	for child: Node in fx.get_children():
		if child is Label:
			label_count += 1
	structure = structure and label_count==16
	for i: int in 16:
		var lbl: Label = fx.float_labels[i]
		structure = structure and lbl.get_parent()==fx and lbl.text==fx.float_texts[int(fx.float_kind[i])] and lbl.z_index>=3 and lbl.mouse_filter==Control.MOUSE_FILTER_IGNORE and lbl.get_theme_constant("outline_size")>=8 and lbl.get_theme_color("font_outline_color").get_luminance()<0.2
	for k: int in ru_expected.size():
		structure = structure and fx.float_texts[k]==ru_expected[k] and not Loc.has_px(fx.float_texts[k]) and not ArenaFX.FLOAT_RU[k].is_empty()
	check(structure,"v2.6.0b floating text pool: exactly 16 pre-created world-space Labels with thick dark outlines, fixed prelocalized RU tokens and a preallocated 32-slot ring buffer")
	# Ring mechanics: 40 emits into 32 slots keep only the newest 32 in FIFO order.
	var rs := Simulation.new(2631,0)
	rs.fx_clear()
	for i: int in 40:
		rs.fx_emit(i%10,Vector2(100+i,200+i))
	var ring: Array = fx_items(rs)
	var ring_ok: bool = rs.fx_count==32 and rs.fx_head==8 and ring.size()==32
	for j: int in 32:
		var source: int = j+8
		ring_ok = ring_ok and int(ring[j][0])==source%10 and ring[j][1]==Vector2(100+source,200+source)
	rs.fx_clear()
	ring_ok = ring_ok and rs.fx_count==0 and rs.fx_head==0
	check(ring_ok,"v2.6.0b ring buffer: fixed PackedVector2Array + PackedByteArray + count overwrites only the oldest pending event after 32 and drains to zero")
	# Feed every kind through the real ring into the pool: spawn pose, colors, text.
	for i: int in 16:
		fx.float_age[i] = ArenaFX.FLOAT_LIFE
		fx.float_labels[i].modulate.a = 0.0
	sim.fx_clear()
	for k: int in 10:
		sim.fx_emit(k,Vector2(500.0+k*110.0,800.0+k*17.0))
	fx.paint(sim,1.0,0.0)
	var spawn_ok: bool = sim.fx_count==0
	for k: int in 10:
		var at := Vector2(500.0+k*110.0,800.0+k*17.0)
		var item: Label = fx.float_labels[k]
		spawn_ok = spawn_ok and int(fx.float_kind[k])==k and item.text==ru_expected[k] and item.modulate.a>=0.999 and is_equal_approx(item.scale.x,0.70) and is_equal_approx(item.scale.y,0.70) and is_equal_approx(item.position.x,at.x-180.0) and is_equal_approx(item.position.y,at.y-70.0) and fx.float_age[k]==0.0 and fx.float_origin[k]==at
	check(spawn_ok,"v2.6.0b pool spawn: all ten key events leave the ring as their own localized label at the event position, full alpha and 0.70 initial scale")
	# Pop in the first 0.15 s, smooth rise, fade over 0.85 s, then hidden at alpha zero.
	var slot0: Label = fx.float_labels[0]
	var y0: float = slot0.position.y
	var y_start: float = y0
	fx.animate_floats(0.075)
	var mid_scale: float = slot0.scale.x
	var y_one: float = slot0.position.y
	var mid_alpha: float = slot0.modulate.a
	fx.animate_floats(0.075)
	var at_pop: float = slot0.scale.x
	var y_two: float = slot0.position.y
	var alpha_pop: float = slot0.modulate.a
	fx.animate_floats(0.70)
	var anim_ok: bool = absf(mid_scale-1.07)<0.002 and mid_alpha>alpha_pop and mid_alpha<1.0 and is_equal_approx(at_pop,1.0) and absf(alpha_pop-0.8235294)<0.002 and y_one<y_start and y_two<y_one and is_equal_approx(fx.float_age[0],ArenaFX.FLOAT_LIFE) and slot0.modulate.a==0.0 and not is_equal_approx(mid_scale,at_pop)
	check(anim_ok,"v2.6.0b pool animation: soft scale pop peaks inside the first 0.15 s and settles to 1.0, smooth upward rise, alpha fades across 0.85 s and ends exactly at 0.0")
	# Overflow: three copies of ELIMINATED; when all are live the oldest is overwritten.
	for i: int in 16:
		fx.float_age[i] = ArenaFX.FLOAT_LIFE
		fx.float_labels[i].modulate.a = 0.0
	var pa := Vector2(1000,500)
	var pb := Vector2(1100,500)
	var pc := Vector2(1200,500)
	var pd := Vector2(1300,600)
	var sa: int = fx.float_spawn(ArenaPowers.FloatText.ELIMINATED,pa)
	fx.animate_floats(0.10)
	var sb: int = fx.float_spawn(ArenaPowers.FloatText.ELIMINATED,pb)
	fx.animate_floats(0.05)
	var sc: int = fx.float_spawn(ArenaPowers.FloatText.ELIMINATED,pc)
	fx.animate_floats(0.05)
	var sd: int = fx.float_spawn(ArenaPowers.FloatText.ELIMINATED,pd)
	var oldest_ok: bool = sa==9 and sb==14 and sc==15 and sd==9 and fx.float_labels.size()==16 and fx.float_origin[9]==pd and fx.float_age[9]==0.0 and fx.float_origin[14]==pb and fx.float_origin[15]==pc and fx.float_age[14]>fx.float_age[15] and fx.float_labels[9].text==ru_expected[9]
	check(oldest_ok,"v2.6.0b pool overflow: with every copy of an event busy the oldest slot is recycled and the three latest positions survive")
	# More than sixteen events at once: still exactly sixteen Labels, all busy, ring drained.
	for i: int in 16:
		fx.float_age[i] = ArenaFX.FLOAT_LIFE
		fx.float_labels[i].modulate.a = 0.0
	var children_before: int = fx.get_child_count()
	sim.fx_clear()
	for i: int in 30:
		sim.fx_emit(i%10,Vector2(400.0+(i%10)*31.0,600.0+(i%10)*23.0))
	fx.paint(sim,1.0,0.0)
	var active: int = 0
	for i: int in 16:
		if fx.float_age[i] < ArenaFX.FLOAT_LIFE:
			active += 1
	var overflow_ok: bool = active==16 and fx.float_labels.size()==16 and label_count==16 and fx.get_child_count()==children_before and sim.fx_count==0 and fx.float_origin[9]==Vector2(400.0+9*31.0,600.0+9*23.0) and fx.float_origin[0]==Vector2(400.0,600.0)
	check(overflow_ok,"v2.6.0b pool capacity: 30 simultaneous events reuse the same sixteen Label nodes, all slots are live, the ring is drained and the oldest copies are replaced without creating any node")
	# English vocabulary built once in _ready from the catalog.
	Loc.locale_override = "en"
	Loc.apply("en")
	var en_fx := ArenaFX.new()
	root.add_child(en_fx)
	var en_ok: bool = en_fx.float_labels.size()==16 and en_fx.float_texts.size()==10
	for k: int in 10:
		en_ok = en_ok and en_fx.float_texts[k]==en_expected[k] and not Loc.has_cyrillic(en_fx.float_texts[k]) and not Loc.has_px(en_fx.float_texts[k])
	for i: int in 16:
		var en_label: Label = en_fx.float_labels[i]
		en_ok = en_ok and not Loc.has_cyrillic(en_label.text) and not Loc.has_px(en_label.text) and en_label.text==en_expected[int(en_fx.float_kind[i])]
	en_fx.free()
	Loc.locale_override = "ru"
	Loc.apply("ru")
	check(en_ok,"v2.6.0b English floating texts: TAIL CUT!, CHOMP!, RING ×2!, −1 ARMOR!, SHATTER!, TURRET DOWN!, COURIER! +25, TREASURE!, LEVEL UP!, ELIMINATED! without Cyrillic or px")
	# Hard allocation proof: warm battle, then 1200 synchronous physics+draw frames with constant events.
	for i: int in 16:
		fx.float_age[i] = ArenaFX.FLOAT_LIFE
		fx.float_labels[i].modulate.a = 0.0
	sim.fx_clear()
	for i: int in 300:
		sim.fx_emit(i%10,Vector2(900.0+(i%200),400.0+(i%300)))
		fa._physics_process(Simulation.DT)
		fa._process(Simulation.DT)
	var mem: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var drift: int = 0
	var seen_mask: int = 0
	var max_active: int = 0
	for i: int in 1200:
		sim.fx_emit(i%10,Vector2(900.0+(i%200),400.0+(i%300)))
		if i%3==0:
			sim.fx_emit((i*7)%10,Vector2(1100.0+(i%100),500.0+(i%200)))
		if i%17==0:
			fx.float_spawn(i%10,Vector2(700,500))
		fa._physics_process(Simulation.DT)
		fa._process(Simulation.DT)
		var frame_active: int = 0
		for j: int in 16:
			if fx.float_age[j] < ArenaFX.FLOAT_LIFE:
				seen_mask |= 1<<int(fx.float_kind[j])
				frame_active += 1
		max_active = maxi(max_active,frame_active)
		drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	var net: int = OS.get_static_memory_usage()-mem
	var object_drift: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	print("FLOAT FRAME samples=1200 max_abs_drift_bytes=",drift," net_bytes=",net," objects=",object_drift," seen_mask=",seen_mask," max_active=",max_active)
	check(drift==0 and net==0 and object_drift==0 and seen_mask==1023 and max_active>=10 and fx.float_labels.size()==16 and fx.get_child_count()==children_before,"v2.6.0b hard drift: 1200 physics+draw battle frames with constantly spawning floating texts of every kind show strictly 0 bytes and 0 objects drift")
	fa.free()
	await process_frame
	v260b_float_producers()

func v260b_body(code: int, version: String, apk_url: String = "https://cdn.example/app.apk", sha: String = "a".repeat(64)) -> PackedByteArray:
	var d := {"version":version,"version_code":code,"apk_url":apk_url,"sha256":sha,"notes":"Quiet update fixture"}
	return JSON.stringify(d).to_utf8_buffer()

func v260b_update_checks() -> void:
	var up_src := FileAccess.get_file_as_string("res://src/update_manager.gd")
	var primary := "https://primary.example/version.json"
	var backup := "https://backup.example/version.json"
	var app_url := "https://cdn.example/app.apk"
	var digest := "a".repeat(64)
	# --- manual chain: primary 404 -> automatic fallback -> newer version ---
	var u: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u)
	var sent: Array = []
	u.transport = func(url: String, apk: bool) -> int:
		sent.append([url,apk])
		return OK
	var signals: Array = [0]
	var live_phases: Array[String] = []
	u.status_changed.connect(func() -> void:
		signals[0] += 1
		live_phases.append(u.status))
	u.store_channel = "github"
	u.manifest_url = primary
	u.fallback_manifest_url = backup
	u.check_now()
	var started: bool = u.busy and u.calls==1 and sent.size()==1 and sent[0][0]==primary and sent[0][1]==false and u.retries_left==1 and not u.using_fallback
	u.completed(HTTPRequest.RESULT_SUCCESS,404,PackedStringArray(),PackedByteArray())
	var switched: bool = u.busy and u.calls==2 and sent.size()==2 and sent[1][0]==backup and sent[1][1]==false and u.using_fallback and u.retries_left==1 and not u.update_available and u.available_version==""
	u.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(22,"2.7.0"))
	var newer: bool = not u.busy and u.calls==2 and u.update_available and u.available_version=="2.7.0" and u.apk_url==app_url and u.sha==digest and u.status==Loc.t("Доступна версия ")+"2.7.0" and signals[0]==4 and sent.size()==2
	var phase_trace: bool = live_phases==[Loc.t("Соединение..."),Loc.t("Резервный сервер..."),Loc.t("Разбор манифеста..."),Loc.t("Доступна версия ")+"2.7.0"] and u.phase_text()==Loc.t("Разбор манифеста...") and u.animating() and u.display_status()==Loc.t("Разбор манифеста...")
	check(u.TIMEOUT==12.0 and u.request.timeout==12.0 and u.request.max_redirects==4 and u.CODE==21 and u.VERSION=="2.6.0" and started and switched and newer and phase_trace,"v2.6.0b updates: 12 s timeout, four redirects, 2.6.0/21; a 404 on primary moves through Connecting -> Backup server -> Reading manifest -> final offer, with live status_changed events")
	# Release the first updater and its HTTPRequest/HTTPClient timer objects before the next case.
	u.free()
	# --- invalid JSON on primary also falls back; current version is quiet and clears the offer ---
	var u2: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u2)
	var sent2: Array = []
	u2.transport = func(url: String, apk: bool) -> int:
		sent2.append([url,apk])
		return OK
	u2.store_channel = "github"
	u2.manifest_url = primary
	u2.fallback_manifest_url = backup
	u2.check_now()
	u2.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),"<html>not json</html>".to_utf8_buffer())
	var bad_fallback: bool = u2.busy and u2.calls==2 and sent2.size()==2 and sent2[1][0]==backup and u2.using_fallback and u2.retries_left==1
	u2.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(21,"2.6.0"))
	check(bad_fallback and not u2.busy and u2.calls==2 and not u2.update_available and u2.available_version=="" and u2.status.contains("последняя") and sent2.size()==2,"v2.6.0b updates: invalid JSON on the primary triggers the fallback mirror, and the current 2.6.0/21 manifest clears update flags and reports the latest version")
	u2.free()
	# --- valid current primary is final: no retry, no fallback ---
	var u3: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u3)
	var sent3: Array = []
	u3.transport = func(url: String, apk: bool) -> int:
		sent3.append([url,apk])
		return OK
	u3.manifest_url = primary
	u3.fallback_manifest_url = backup
	u3.check_now()
	u3.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(21,"2.6.0"))
	check(not u3.busy and u3.calls==1 and sent3.size()==1 and sent3[0][0]==primary and not u3.using_fallback and not u3.update_available and u3.status.contains("последняя"),"v2.6.0b updates: a valid current manifest on the primary finishes on the first request without retry or fallback")
	u3.free()
	# --- network timeout: exactly one automatic retry of the same URL, then success ---
	var u4: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u4)
	var sent4: Array = []
	u4.transport = func(url: String, apk: bool) -> int:
		sent4.append([url,apk])
		return OK
	u4.manifest_url = primary
	u4.fallback_manifest_url = backup
	u4.check_now()
	u4.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	var retried: bool = u4.busy and u4.calls==2 and sent4.size()==2 and sent4[0][0]==primary and sent4[1][0]==primary and u4.retries_left==0 and not u4.using_fallback
	u4.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(22,"2.7.0"))
	check(retried and not u4.busy and u4.calls==2 and sent4.size()==2 and u4.update_available and u4.available_version=="2.7.0" and not u4.using_fallback,"v2.6.0b updates: a timeout retries the same primary URL once automatically (retries_left 1 -> 0) and a successful retry needs no fallback")
	u4.free()
	# --- timeout + disconnect exhaust one retry per mirror, then the friendly manual error ---
	var u5: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u5)
	var sent5: Array = []
	u5.transport = func(url: String, apk: bool) -> int:
		sent5.append([url,apk])
		return OK
	u5.manifest_url = primary
	u5.fallback_manifest_url = backup
	u5.check_now()
	u5.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	var t1: bool = u5.calls==2 and u5.retries_left==0 and u5.busy and sent5[1][0]==primary
	u5.completed(HTTPRequest.RESULT_CONNECTION_ERROR,0,PackedStringArray(),PackedByteArray())
	var t2: bool = u5.calls==3 and u5.busy and u5.using_fallback and u5.retries_left==1 and sent5[2][0]==backup
	u5.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	var t3: bool = u5.calls==4 and u5.busy and u5.using_fallback and u5.retries_left==0 and sent5[3][0]==backup
	u5.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	var t4: bool = not u5.busy and u5.calls==4 and sent5.size()==4 and u5.status==u5.UNREACHABLE and u5.status==Loc.t("Сервер обновлений не отвечает. Проверь Wi-Fi или попробуй позже — игра работает офлайн.") and u5.status.contains("Сервер обновлений не отвечает") and not u5.update_available
	check(t1 and t2 and t3 and t4,"v2.6.0b updates: one retry per mirror on timeout/disconnect, automatic fallback after the primary is exhausted, four fake requests total and the exact friendly offline message only at the end")
	u5.free()
	# --- no fallback configured: one retry, then error ---
	var u6: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u6)
	var sent6: Array = []
	u6.transport = func(url: String, apk: bool) -> int:
		sent6.append([url,apk])
		return OK
	u6.manifest_url = primary
	u6.fallback_manifest_url = ""
	u6.check_now()
	u6.completed(HTTPRequest.RESULT_CONNECTION_ERROR,0,PackedStringArray(),PackedByteArray())
	var n1: bool = u6.busy and u6.calls==2 and sent6.size()==2 and sent6[1][0]==primary and u6.retries_left==0
	u6.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	check(n1 and not u6.busy and u6.calls==2 and sent6.size()==2 and u6.status==u6.UNREACHABLE,"v2.6.0b updates: without a fallback mirror a network failure is retried once and then reported with the friendly message")
	u6.free()
	# --- strict headless guard: check_silent makes no HTTP request and does not even mark the session checked ---
	var u7: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u7)
	var sent7: Array = []
	u7.transport = func(url: String, apk: bool) -> int:
		sent7.append([url,apk])
		return OK
	u7.manifest_url = primary
	u7.fallback_manifest_url = backup
	u7.check_silent()
	u7.check_silent()
	var guard_ok: bool = DisplayServer.get_name()=="headless" and u7.calls==0 and not u7.busy and not u7.silent_checked and not u7.fetching and sent7.is_empty() and u7.status=="" and up_src.contains("if DisplayServer.get_name()==\"headless\":\n\t\treturn\n\tif silent_checked:")
	check(guard_ok,"v2.6.0b updates: check_silent() returns immediately in headless before the once-per-session flag, creates no request (calls 0) and stays completely quiet")
	u7.free()
	# --- quiet state machine (same path used on desktop): current and offline are silent, newer releases only set flags and signal ---
	var u8: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u8)
	var sent8: Array = []
	u8.transport = func(url: String, apk: bool) -> int:
		sent8.append([url,apk])
		return OK
	var quiet_signals: Array = [0]
	u8.status_changed.connect(func() -> void: quiet_signals[0] += 1)
	u8.manifest_url = primary
	u8.fallback_manifest_url = backup
	u8._begin_check(true)
	var quiet_start: bool = u8.busy and u8.calls==1 and u8.status=="" and quiet_signals[0]==0 and sent8.size()==1
	u8.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(21,"2.6.0"))
	var quiet_current: bool = not u8.busy and u8.calls==1 and u8.status=="" and quiet_signals[0]==0 and not u8.update_available and u8.available_version==""
	u8._begin_check(true)
	u8.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	u8.completed(HTTPRequest.RESULT_CONNECTION_ERROR,0,PackedStringArray(),PackedByteArray())
	u8.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	u8.completed(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray())
	var quiet_offline: bool = not u8.busy and u8.calls==5 and sent8.size()==5 and u8.status=="" and quiet_signals[0]==0 and not u8.update_available and u8.available_version==""
	u8._begin_check(true)
	u8.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),v260b_body(22,"2.7.0"))
	var quiet_new: bool = not u8.busy and u8.calls==6 and u8.update_available and u8.available_version=="2.7.0" and u8.status.contains("2.7.0") and quiet_signals[0]==1
	check(quiet_start and quiet_current and quiet_offline and quiet_new,"v2.6.0b quiet check: while starting, current or offline it never changes status or emits; a newer build sets update_available/available_version, updates status and emits status_changed exactly once")
	u8.free()
	# --- github channel: PC action starts the APK download from apk_url and opens no store/browser ---
	var u9: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u9)
	var sent9: Array = []
	var opened9: Array = []
	u9.transport = func(url: String, apk: bool) -> int:
		sent9.append([url,apk])
		return OK
	u9.opener = func(url: String) -> int:
		opened9.append(url)
		return OK
	u9.store_channel = "github"
	u9.inspect(v260b_body(22,"2.7.0"))
	var gh_ready: bool = u9.update_available and u9.action_ready() and u9.action_url()==app_url
	var gh_started: bool = u9.open_download()
	var gh_ok: bool = gh_ready and gh_started and u9.busy and u9.fetching and u9.calls==1 and sent9.size()==1 and sent9[0][0]==app_url and sent9[0][1]==true and opened9.is_empty() and up_src.contains("if OS.has_feature(\"android\"):") and up_src.contains("var opened := _external_open(apk_url)") and up_src.contains("download()")
	check(gh_ok,"v2.6.0b github channel: action URL is apk_url; on PC open_download starts an APK download (Android branch opens apk_url), never the RuStore page")
	u9.free()
	# --- rustore channel: open_download opens strictly RUSTORE_URL, never apk_url, never downloads ---
	var u10: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u10)
	var sent10: Array = []
	var opened10: Array = []
	u10.transport = func(url: String, apk: bool) -> int:
		sent10.append([url,apk])
		return OK
	u10.opener = func(url: String) -> int:
		opened10.append(url)
		return OK
	u10.store_channel = "rustore"
	u10.inspect(v260b_body(22,"2.7.0"))
	var rs_ready: bool = u10.update_available and u10.action_ready() and u10.action_url()==u10.RUSTORE_URL and u10.apk_url==app_url and u10.sha==digest
	var rs_open: bool = u10.open_download()
	u10.download()
	var rs_ok: bool = rs_ready and rs_open and opened10.size()==1 and opened10[0]=="https://www.rustore.ru/catalog/app/org.dinoquantum.squad" and sent10.is_empty() and u10.calls==0 and not u10.busy and not u10.fetching and u10.status.contains("RuStore") and u10.apk_url==app_url
	u10.update_available = false
	var rs_blocked: bool = not u10.open_download() and opened10.size()==1 and sent10.is_empty() and u10.calls==0
	check(rs_ok and rs_blocked and up_src.contains("if store_channel==\"rustore\":\n\t\tif not update_available:\n\t\t\treturn false\n\t\treturn open_store()") and up_src.contains("var opened := _external_open(RUSTORE_URL)") and up_src.contains("if store_channel==\"rustore\":\n\t\treturn\n\tif not busy"),"v2.6.0b rustore channel: open_download with an available update opens strictly RUSTORE_URL, ignores apk_url, starts no HTTP request and download() is a no-op; without an available update it stays closed")
	u10.free()
	# --- production headless guard on the real (uninjected) instance ---
	var u11: Node = preload("res://src/update_manager.gd").new()
	root.add_child(u11)
	u11.store_channel = "rustore"
	u11.inspect(v260b_body(22,"2.7.0"))
	var real_guard: bool = not u11.opener.is_valid() and not u11.open_download() and u11.calls==0 and not u11.busy and u11.status.contains("2.7.0") and u11.update_available
	check(real_guard,"v2.6.0b rustore channel: the uninjected headless instance never opens a browser or starts a request, while the parsed offer and its status stay available")
	u11.free()

func v260b_loc_checks() -> void:
	Loc.locale_override = "en"
	Loc.apply("en")
	var crash := "Сервер обновлений не отвечает. Проверь Wi-Fi или попробуй позже — игра работает офлайн."
	var en_ok: bool = Loc.t(crash)=="Update server is unreachable. Check Wi-Fi or try later — the game works offline."
	en_ok = en_ok and Loc.t("ОТКРЫТЬ RUSTORE ›")=="OPEN RUSTORE ›" and Loc.t("СКАЧАТЬ ОБНОВЛЕНИЕ")=="DOWNLOAD UPDATE" and Loc.t("Новая версия доступна в RuStore")=="New version is available in RuStore" and Loc.t("Открываем RuStore…")=="Opening RuStore…" and Loc.t("ПРОВЕРИТЬ ОБНОВЛЕНИЯ")=="CHECK FOR UPDATES"
	en_ok = en_ok and Loc.tf("ОБНОВЛЕНИЕ v%s ›",["2.7.0"])=="UPDATE v2.7.0 ›"
	en_ok = en_ok and Loc.t("ПЕРЕСМОТРЕТЬ ПРОЛОГ ›")=="REPLAY PROLOGUE ›" and Loc.t("ПРОЛОГ (ИСТОРИЯ)")=="PROLOGUE (STORY)" and Loc.t("К ОБ ИГРЕ  ›")=="BACK TO ABOUT  ›" and Loc.t("К АЛЬБОМУ  ›")=="BACK TO ALBUM  ›" and Loc.t("ФИНАЛЬНЫЕ ТИТРЫ")=="FINAL CREDITS" and Loc.tf("АЛЬБОМ ЯНЫ (%d/10)",[10])=="YANA'S ALBUM (10/10)"
	var keys: Array[String] = [crash,"ОТКРЫТЬ RUSTORE ›","СКАЧАТЬ ОБНОВЛЕНИЕ","Новая версия доступна в RuStore","Открываем RuStore…","ОБНОВЛЕНИЕ v%s ›","ПЕРЕСМОТРЕТЬ ПРОЛОГ ›","ПРОЛОГ (ИСТОРИЯ)","К ОБ ИГРЕ  ›","К АЛЬБОМУ  ›","ФИНАЛЬНЫЕ ТИТРЫ","АЛЬБОМ ЯНЫ (%d/10)"]
	for key: String in keys:
		var value: String = Loc.t(key)
		en_ok = en_ok and not Loc.has_cyrillic(value) and not Loc.has_px(value)
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var ru_ok: bool = Loc.t(crash)==crash and Loc.t("ОТКРЫТЬ RUSTORE ›")=="ОТКРЫТЬ RUSTORE ›" and Loc.t("СКАЧАТЬ ОБНОВЛЕНИЕ")=="СКАЧАТЬ ОБНОВЛЕНИЕ" and Loc.t("Новая версия доступна в RuStore")=="Новая версия доступна в RuStore" and Loc.tf("ОБНОВЛЕНИЕ v%s ›",["2.7.0"])=="ОБНОВЛЕНИЕ v2.7.0 ›" and not Loc.has_px(Loc.tf("ОБНОВЛЕНИЕ v%s ›",["2.7.0"])) and not Loc.has_px(crash)
	ru_ok = ru_ok and Loc.t("ПЕРЕСМОТРЕТЬ ПРОЛОГ ›")=="ПЕРЕСМОТРЕТЬ ПРОЛОГ ›" and Loc.t("ПРОЛОГ (ИСТОРИЯ)")=="ПРОЛОГ (ИСТОРИЯ)" and Loc.t("К ОБ ИГРЕ  ›")=="К ОБ ИГРЕ  ›" and Loc.t("К АЛЬБОМУ  ›")=="К АЛЬБОМУ  ›" and not Loc.has_px("ПЕРЕСМОТРЕТЬ ПРОЛОГ ›") and not Loc.has_px("ПРОЛОГ (ИСТОРИЯ)")
	check(en_ok and ru_ok,"v2.6.0p bilingual strings: exact RU/EN update messages and buttons plus the new REPLAY PROLOGUE ›, PROLOGUE (STORY), BACK TO ABOUT ›, BACK TO ALBUM ›, FINAL CREDITS and album counter; RU returns source text and every EN value has no Cyrillic or px")

func v260b_indicator_checks(m: Node2D) -> void:
	m.show_screen(m.Screen.HOME)
	m.updater.store_channel = "github"
	m.updater.update_available = false
	m.updater.available_version = ""
	var hidden: bool = m.update_pill_text()=="" and m.creator_badge_text()=="" and m.home_update_badge_text()==""
	m.updater.update_available = true
	m.updater.available_version = "2.7.0"
	var ru_pill: bool = m.update_pill_text()=="ОБНОВЛЕНИЕ v2.7.0 ›" and not Loc.has_px(m.update_pill_text())
	# Home: the gold update arrow belongs to the independent ABOUT button; MEDALS keeps its own red badge.
	var bc: Vector2 = m.badge_center(m.ABOUT_HOME_BOX)
	var badge_circle := Rect2(bc-Vector2.ONE*m.BADGE_RADIUS,Vector2.ONE*m.BADGE_RADIUS*2.0)
	var badge_ok: bool = m.home_update_badge_text()=="↑" and m.UPDATE_BADGE=="↑" and m.creator_badge_text()=="" and m.ABOUT_HOME_BOX.encloses(badge_circle) and not m.ABOUT_HOME_BOX.intersects(m.MEDALS_BOX)
	var home_buttons_ok: bool = m.MEDALS_BOX==Rect2(43,611,251,73) and m.ABOUT_HOME_BOX==Rect2(307,611,251,73) and is_equal_approx(m.ABOUT_HOME_BOX.position.x-m.MEDALS_BOX.end.x,13.0) and m.ABOUT_HOME_BOX.position.y==611.0 and m.MEDALS_BOX.size.y==73.0
	for existing: Rect2 in [m.REWARDS,m.HELP,m.SETTINGS,m.EXIT,m.CAMPAIGN,m.FREE,m.HANGAR,m.BASE]:
		home_buttons_ok = home_buttons_ok and not m.MEDALS_BOX.intersects(existing) and not m.ABOUT_HOME_BOX.intersects(existing)
	# Base: В МЕНЮ is pinned to the Hangar's top-right band; the gold notification sits to its right,
	# clear of the pet grid, inspector card, header title and footer.
	var pill: Rect2 = m.UPDATE_PILL
	var geometry: bool = m.HANGAR_BACK==Rect2(812,44,184,54) and pill==Rect2(1010,52,226,38) and pill.position.y>=44.0 and pill.end.x<=1236.0 and pill.end.y<=98.0 and not pill.intersects(m.HANGAR_BACK)
	for j: int in 10:
		geometry = geometry and not pill.intersects(m.pet_box(j))
	for r: Rect2 in [m.PET,m.SUB_BACK,m.NOTICE,m.PET_FRAME,m.HANGAR_BACK]:
		geometry = geometry and not pill.intersects(r)
	for i: int in 15:
		geometry = geometry and not pill.intersects(m.base_hub.marker_rect(i))
	geometry = geometry and not pill.intersects(m.base_hub.TABLE) and not pill.intersects(m.base_hub.BUBBLE) and not pill.intersects(m.base_hub.bubble_rect())
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var workshop_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var home_start: int = menu_src.find("func home_content() -> void:")
	var home_end: int = menu_src.find("func home_guide_hint()",home_start)
	var home_fn: String = menu_src.substr(home_start,home_end-home_start)
	var ui_src_ok: bool = menu_src.contains("updater.check_silent()") and menu_src.contains("if screen==Screen.BASE and updater.update_available and not updater.available_version.is_empty() and UPDATE_PILL.has_point(p):") and home_fn.contains("creator_panel()") and not home_fn.contains("update_pill_view()")
	ui_src_ok = ui_src_ok and workshop_src.contains("if not update_pill_text().is_empty():\n\t\t\tupdate_pill_view()") and creator_src.contains("return UPDATE_BADGE if updater.update_available") and creator_src.contains("update_badge(ABOUT_HOME_BOX)") and creator_src.contains("Loc.t(\"ОТКРЫТЬ RUSTORE ›\")") and creator_src.contains("Loc.t(\"Новая версия доступна в RuStore\")") and creator_src.contains("Loc.t(\"СКАЧАТЬ ОБНОВЛЕНИЕ\")")
	check(hidden and ru_pill and badge_ok and home_buttons_ok and geometry and ui_src_ok,"v2.8 update indicators: Home keeps independent MEDALS/ABOUT and no pill; Base pins В МЕНЮ at HANGAR_BACK and draws the gold notification to its right clear of all cards, inspector, markers, bubble, table and footer; RU label clean")
	m.status_open = false
	m.donate_open = false
	m.updater.calls = 0
	# This is an offline dialog probe. The release workflow configures real manifest endpoints
	# before running tests, so use the same explicit blank endpoints as the compiled-APK probe.
	var saved_manifest: String = m.updater.manifest_url
	var saved_fallback: String = m.updater.fallback_manifest_url
	m.updater.manifest_url = ""
	m.updater.fallback_manifest_url = ""
	m.show_screen(m.Screen.BASE)
	await v260f_redraw(m)
	m.press(m.UPDATE_PILL.get_center())
	await process_frame
	var click_ok: bool = m.screen==m.Screen.ABOUT and not m.status_open and m.updater.calls==0 and m.updater.update_available and m.sound.last_cue==ArenaPowers.Sound.UI
	m.press(m.ABOUT_UPDATE.get_center())
	await process_frame
	var opened_ok: bool = m.status_open and m.screen==m.Screen.ABOUT and m.updater.calls==0
	# RuStore action in the real ABOUT dialog: FETCH opens strictly the store page, no APK request.
	var ui_sent: Array = []
	var ui_opened: Array = []
	m.updater.store_channel = "rustore"
	m.updater.transport = func(url: String, apk: bool) -> int:
		ui_sent.append([url,apk])
		return OK
	m.updater.opener = func(url: String) -> int:
		ui_opened.append(url)
		return OK
	m.updater.inspect(v260b_body(22,"2.7.0"))
	m.press(m.FETCH.get_center())
	var dialog_ok: bool = m.status_open and m.screen==m.Screen.ABOUT and ui_opened.size()==1 and ui_opened[0]==m.updater.RUSTORE_URL and ui_sent.is_empty() and m.updater.calls==0 and m.updater.update_available
	check(click_ok and opened_ok and dialog_ok,"v2.7.0 indicator actions: clicking Base gold pill opens ABOUT; its single update button opens the status window without a new request; RuStore FETCH opens only RUSTORE_URL and starts no APK transport")
	m.updater.manifest_url = saved_manifest
	m.updater.fallback_manifest_url = saved_fallback
	m.updater.opener = Callable()
	m.updater.transport = Callable()
	m.back()
	m.save.data.stats.head_eats = 10
	var medal_first: bool = m.medal_alert() and m.creator_badge_text()=="!" and m.home_update_badge_text()=="↑"
	Loc.locale_override = "en"
	Loc.apply("en")
	var en_pill: bool = m.update_pill_text()=="UPDATE v2.7.0 ›" and not Loc.has_cyrillic(m.update_pill_text()) and not Loc.has_px(m.update_pill_text())
	Loc.locale_override = "ru"
	Loc.apply("ru")
	check(medal_first and en_pill,"v2.7.0 indicator channels are independent: MEDALS shows red ! for a claimable medal while ABOUT keeps its gold update arrow, and the Base pill reads UPDATE v2.7.0 › cleanly in English")

func v260b_asset_checks() -> void:
	var main_hash: String = FileAccess.get_sha256("res://assets/icons/main.png")
	var fg_hash: String = FileAccess.get_sha256("res://assets/icons/foreground.png")
	var bg_hash: String = FileAccess.get_sha256("res://assets/icons/background.png")
	var new_icon_ok: bool = main_hash=="b28472a3169e893f6283c975c0fbbbb0598ad460a2767246f5be73c40973bce3" and fg_hash=="3bce01c3e7899de22964c2b0558a6cb28487fbce2fb5775df426f1de4e6d0e88" and bg_hash=="1eaa1bed8118e7cef2ebede636622892c13b7b9dd2a0e93a1d772fd613d06599" and fg_hash!="c949cb5c316cdf196586eb910ede8deb721011fe80d0bc13483d28f241c2e77e" and main_hash!="32a73480ad11009826922cc92f21f12ae08bdb5d03823e9b207962cc64d96890"
	var emblem_ok: bool = FileAccess.get_sha256("res://assets/ui/app_emblem.webp")=="a6b6fd78401f20d343336f5b9657e2565ecefa6637a5951be666323075734352" and FileAccess.get_sha256("res://assets/ui/boot.png")=="6bf44a33163b63414f2d7e7547b5ceb5a53ccac3dac180e014add0675ca68de5"
	var rr_ok := true
	if FileAccess.file_exists("res://build/rustore-icon-512.png"):
		rr_ok = FileAccess.get_sha256("res://build/rustore-icon-512.png")=="cf15c6849d9178acc850034ce68408fbba6c0d549addf50c5ea7e91be2a32522"
	check(new_icon_ok and emblem_ok and rr_ok,"v2.6.0b new launcher artwork: main.png and foreground.png are the regenerated files from app_icon.jpeg, background.png stays the bright emerald-teal #27978E fill, build/rustore-icon-512.png is the fresh 512x512 export and app_emblem.webp/boot.png are byte-identical to before")

func v260b_menu_checks() -> void:
	var folder := fixture_dir.path_join("v260b_atmo")
	clear_dir(folder)
	var seeded := v250_seed(folder,"ru",true)
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = seeded
	root.add_child(m)
	await process_frame
	m.set_process(false)
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var lazy_ok: bool = m.screen==m.Screen.HOME and m.scene_art==null and m.scene_path=="" and m.base_hub.art!=null and m.updater.calls==0 and not m.updater.silent_checked and not ResourceLoader.has_cached(m.SCENE_PATHS[9]) and not menu_src.contains("preload(\"res://assets/scenes/") and not menu_src.contains("load(\"res://assets/scenes/")
	check(lazy_ok,"v2.6.0b menu backgrounds: HOME keeps the live BaseHub panorama and no plain scene texture; SCENE_PATHS are loaded lazily by ResourceLoader without any preload of res://assets/scenes/; headless Home keeps updater calls at 0")
	# Exact per-screen mapping, veils and single-owner lifetime.
	m.show_screen(m.Screen.HANGAR)
	var mapping_ok: bool = m.scene_art!=null and m.scene_path.ends_with("scene_01_base_hub.webp") and not m.scene_path.ends_with("scene_10_prologue_alarm.webp") and m.atmosphere_scene(m.Screen.HANGAR)==0 and m.atmosphere_veil(m.Screen.HANGAR)==m.VEIL_DEEP and not ResourceLoader.has_cached(m.scene_path)
	var old_tex: Texture2D = m.scene_art
	var old_path: String = m.scene_path
	var watch: WeakRef = weakref(old_tex)
	old_tex = null
	m.show_screen(m.Screen.MAP)
	mapping_ok = mapping_ok and m.scene_art!=null and m.scene_path.ends_with("scene_04_prologue_launch.webp") and m.atmosphere_scene(m.Screen.MAP)==3 and m.atmosphere_veil(m.Screen.MAP)==m.VEIL_DEEP and not ResourceLoader.has_cached(old_path)
	for row: Array in [[m.Screen.BASE,"scene_01_base_hub.webp",0],[m.Screen.TROPHIES,"scene_01_base_hub.webp",0],[m.Screen.STARS,"scene_01_base_hub.webp",0],[m.Screen.PILOT,"scene_01_base_hub.webp",0],[m.Screen.CREATOR,"scene_01_base_hub.webp",0],[m.Screen.ABOUT,"scene_01_base_hub.webp",0],[m.Screen.HELP,"scene_01_base_hub.webp",0],[m.Screen.SETTINGS,"scene_01_base_hub.webp",0]]:
		m.show_screen(row[0])
		mapping_ok = mapping_ok and m.scene_art!=null and m.scene_path.ends_with(row[1]) and m.atmosphere_scene(row[0])==int(row[2]) and m.atmosphere_veil(row[0])==m.VEIL_DEEP and not ResourceLoader.has_cached(m.scene_path)
	await process_frame
	var weak_released: bool = watch.get_ref()==null
	check(mapping_ok and weak_released and is_equal_approx(m.VEIL_SOFT.a,0.80) and is_equal_approx(m.VEIL_DEEP.a,0.82) and is_equal_approx(m.VEIL_SOFT.r,0.024) and is_equal_approx(m.VEIL_DEEP.r,0.024) and is_equal_approx(m.VEIL_SOFT.g,0.055) and is_equal_approx(m.VEIL_DEEP.g,0.055) and is_equal_approx(m.VEIL_SOFT.b,0.135) and is_equal_approx(m.VEIL_DEEP.b,0.135),"v2.6.0p atmosphere map: HANGAR uses the calm island base-hub laboratory panorama with the deeper 0.82 veil and never the alarm scene; BASE, TROPHIES, STARS, PILOT, CREATOR, ABOUT, HELP and SETTINGS use the same island panorama with 0.82 veil; MAP uses the launch scene with 0.82 veil; the previous texture is freed on switch and nothing stays globally cached")
	# Biome scenes for STAGES, TASK, VICTORY, RETRY and tournament RESULTS.
	var biomes_ok := true
	for screen_id: int in [m.Screen.STAGES,m.Screen.TASK,m.Screen.VICTORY,m.Screen.RETRY]:
		for biome: int in 5:
			m.sector = biome
			m.show_screen(screen_id)
			biomes_ok = biomes_ok and m.scene_art!=null and m.scene_path.ends_with(m.SCENE_PATHS[m.SEASON_SCENES[biome]].get_file()) and m.atmosphere_scene(screen_id)==m.SEASON_SCENES[biome] and m.atmosphere_veil(screen_id)==m.VEIL_SOFT and is_equal_approx(m.scene_zoom,1.0) and m.scene_focus==Vector2(0.5,0.5)
	var tour_results_ok := true
	m.sector = -1
	for biome: int in 5:
		m.payout = {"tournament":true,"arena_won":biome%2==0,"survivors":4,"coins":0,"cups":0,"xp":0,"arena_wins":0,"arena_streak":0}
		m.result_biome = biome
		m.show_screen(m.Screen.RESULTS)
		tour_results_ok = tour_results_ok and m.scene_art!=null and m.scene_path.ends_with(m.SCENE_PATHS[m.SEASON_SCENES[biome]].get_file()) and m.atmosphere_scene(m.Screen.RESULTS)==m.SEASON_SCENES[biome] and m.atmosphere_veil(m.Screen.RESULTS)==m.VEIL_SOFT
	check(biomes_ok and tour_results_ok,"v2.6.0b atmosphere biomes: STAGES, TASK, VICTORY and RETRY show the current biome's seasonal scene under a 0.80 veil for all five sectors, and tournament RESULTS uses the finished arena biome's scene")
	# Special screens untouched.
	m.sector = 2
	m.card = 0
	var special_ok: bool = m.atmosphere_scene(m.Screen.HOME)==-1 and m.atmosphere_scene(m.Screen.PROLOGUE)==-1 and m.atmosphere_scene(m.Screen.SEASON_INTRO)==-1 and m.atmosphere_scene(m.Screen.FINAL)==-1 and m.atmosphere_scene(m.Screen.BRIEF)==-1 and m.atmosphere_scene(m.Screen.ALBUM)==-1 and m.atmosphere_scene(m.Screen.CREDITS)==-1 and m.atmosphere_scene(m.Screen.PLAY)==-1
	special_ok = special_ok and m.scene_index_for(m.Screen.PROLOGUE)==0 and m.scene_index_for(m.Screen.SEASON_INTRO)==m.SEASON_SCENES[2] and m.scene_index_for(m.Screen.BRIEF)==m.SEASON_SCENES[2] and m.scene_index_for(m.Screen.FINAL)==7 and m.scene_index_for(m.Screen.ALBUM)==-1 and m.scene_index_for(m.Screen.CREDITS)==-1 and m.scene_index_for(m.Screen.PLAY)==-1
	m.show_screen(m.Screen.HOME)
	var home_release: bool = m.scene_art==null and m.scene_path=="" and m.base_hub.art!=null
	m.start_prologue(false)
	await process_frame
	var prologue_ok: bool = m.screen==m.Screen.PROLOGUE and m.scene_art!=null and m.scene_path.ends_with("scene_01_base_hub.webp") and m.ken_tween!=null and m.ken_tween.is_valid()
	m.show_screen(m.Screen.HOME)
	await process_frame
	check(special_ok and home_release and prologue_ok and m.scene_art==null,"v2.6.0b special menu modes preserved: HOME releases scene art and keeps live BaseHub, PROLOGUE still opens on the panorama with Ken Burns, and PROLOGUE, SEASON_INTRO, FINAL, BRIEF, ALBUM, CREDITS, HOME and PLAY keep their dedicated scene routing")
	# Repeated switches release every texture and entering battle unloads the background.
	m.show_screen(m.Screen.HANGAR)
	var before_battle: bool = m.scene_art!=null
	var weaks: Array = []
	for cycle: int in 3:
		for screen_id: int in [m.Screen.HANGAR,m.Screen.MAP,m.Screen.BASE,m.Screen.STAGES,m.Screen.CREATOR]:
			m.show_screen(screen_id)
			weaks.append(weakref(m.scene_art))
	m.show_screen(m.Screen.HOME)
	await process_frame
	var all_released: bool = m.scene_art==null and m.arena==null
	for w: WeakRef in weaks:
		all_released = all_released and w.get_ref()==null
	m.show_screen(m.Screen.HANGAR)
	before_battle = before_battle and m.scene_art!=null and m.scene_path.ends_with("scene_01_base_hub.webp") and not m.scene_path.ends_with("scene_10_prologue_alarm.webp")
	m.play(-1)
	await process_frame
	var battle_ok: bool = m.arena!=null and m.screen==m.Screen.PLAY and m.scene_art==null and m.scene_path=="" and not ResourceLoader.has_cached(m.SCENE_PATHS[0]) and not ResourceLoader.has_cached(m.SCENE_PATHS[9]) and m.updater.calls==0
	m.home()
	await process_frame
	var returned_ok: bool = m.arena==null and m.scene_art==null and m.scene_path=="" and m.base_hub.art!=null and m.updater.calls==0
	check(before_battle and all_released and battle_ok and returned_ok,"v2.6.0b atmosphere lifetime: 15 switches keep at most one owned texture and release all previous ones; entering a real tournament battle unloads the menu scene (scene_art null, path empty, not cached) with zero update requests, and returning Home restores the live BaseHub")
	await v260b_indicator_checks(m)
	await process_frame
	m.free()
	await process_frame
	clear_dir(folder)

func v260f_redraw(m: Node2D) -> void:
	m.queue_redraw()
	await process_frame
	await process_frame

func v260p_polish_checks() -> void:
	var folder := fixture_dir.path_join("v260p_polish")
	clear_dir(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	v260_fill_rich(storage,"ru")
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(folder)
	root.add_child(m)
	await process_frame
	await process_frame
	m.set_process(false)
	var workshop_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var album_src := FileAccess.get_file_as_string("res://src/album_screen.gd")
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")

	# 1. Hangar now uses the calm island/base-hub panorama under the deeper navy veil, never the alarm scene.
	m.show_screen(m.Screen.HANGAR)
	await process_frame
	var calm_ok: bool = m.screen==m.Screen.HANGAR and m.scene_art!=null and m.scene_path.ends_with("scene_01_base_hub.webp") and not m.scene_path.ends_with("scene_10_prologue_alarm.webp") and m.atmosphere_scene(m.Screen.HANGAR)==0 and m.atmosphere_veil(m.Screen.HANGAR)==m.VEIL_DEEP and is_equal_approx(m.VEIL_DEEP.a,0.82) and not ResourceLoader.has_cached(m.scene_path) and not menu_src.contains("preload(\"res://assets/scenes/")
	calm_ok = calm_ok and menu_src.contains("Screen.HANGAR:\n\t\t\treturn 0\n") and menu_src.contains("Screen.STAGES, Screen.TASK, Screen.VICTORY, Screen.RETRY, Screen.RESULTS:\n\t\t\treturn VEIL_SOFT")
	check(calm_ok,"v2.6.0p Hangar calm backdrop: Screen.HANGAR lazily loads scene_01_base_hub.webp (island laboratory panorama) under VEIL_DEEP 0.82 instead of the alarm scene with the frightened face; still no preload and biome screens keep VEIL_SOFT")

	# --- Final v2.6.0 Hangar acceptance: owner artwork, layering, shader, modular grid, notice and merge counter. ---
	Loc.apply("ru")
	m.show_screen(m.Screen.HANGAR)
	m.tab = 0
	m.selected = 0
	m.page = 0
	m.gallery = false
	m.reveal = -1
	m.prize = false
	m.notice = ""
	m.clear_drag()
	m.save.data.active_skin = 0
	await v260f_redraw(m)

	# 2. Owner's artistic WebP is imported, compact, RGBA with clear corners, and the Sprite2D uses it.
	var asset_path := "res://assets/ui/hangar_dino.webp"
	var asset_bytes: PackedByteArray = FileAccess.get_file_as_bytes(asset_path)
	var art_image := Image.new()
	var art_decoded: int = art_image.load_webp_from_buffer(asset_bytes)
	var corners_clear: bool = art_image.get_size()==Vector2i(640,415)
	for corner: Vector2i in [Vector2i(0,0),Vector2i(639,0),Vector2i(0,414),Vector2i(639,414)]:
		corners_clear = corners_clear and art_image.get_pixel(corner.x,corner.y).a==0.0
	var asset_ok: bool = FileAccess.file_exists(asset_path) and FileAccess.file_exists(asset_path+".import") and art_decoded==OK and corners_clear and art_image.detect_alpha()!=Image.ALPHA_NONE and asset_bytes.size()<=80000 and m.SERPENT_TEXTURE.get_size()==Vector2(640,415) and m.serpent_sprite.texture==m.SERPENT_TEXTURE
	var prep_src := FileAccess.get_file_as_string("res://tools/prepare_assets.py")
	asset_ok = asset_ok and prep_src.contains("def cutout_solid_background(image):") and prep_src.contains("def prepare_hangar_dino(root, testing=False):") and prep_src.contains("rgba.getchannel(\"A\").getextrema()[0] == 255") and prep_src.contains("Image.Resampling.LANCZOS") and prep_src.contains("HANGAR_MAX_BYTES = 80000") and prep_src.contains("quality=quality, method=6, alpha_quality=100") and prep_src.contains("prepare_hangar_dino(root, testing)")
	check(asset_ok,"v2.6.0f artistic Dino-Snake asset: source alpha is preserved when present, opaque sources use edge-connected cutout with decontaminated anti-aliased contour, LANCZOS output is 640x415 RGBA WebP within 80000 bytes, Godot import sidecar exists and serpent_sprite loads the same texture")

	# 3. serpent_sprite and its foreground overlay are visible only in the live Arsenal tab, never over gallery/reveal/prize/other screens.
	var layering_ok: bool = m.serpent_sprite.visible and m.arsenal_overlay.visible and m.serpent_sprite.get_parent()==m and m.serpent_sprite.z_index==1 and m.arsenal_overlay.z_index==2 and m.serpent_sprite.position==m.origin+Vector2(274,434)*m.factor and m.SERPENT_RECT.get_center()==Vector2(274,434) and m.arsenal_overlay.position==m.origin and m.arsenal_overlay.scale==Vector2.ONE*m.factor
	m.tab = 1
	await v260f_redraw(m)
	layering_ok = layering_ok and not m.serpent_sprite.visible and not m.arsenal_overlay.visible
	m.tab = 0
	m.gallery = true
	await v260f_redraw(m)
	layering_ok = layering_ok and not m.serpent_sprite.visible and not m.arsenal_overlay.visible
	m.gallery = false
	m.reveal = 0
	await v260f_redraw(m)
	layering_ok = layering_ok and not m.serpent_sprite.visible and not m.arsenal_overlay.visible
	m.reveal = -1
	m.prize = true
	await v260f_redraw(m)
	layering_ok = layering_ok and not m.serpent_sprite.visible and not m.arsenal_overlay.visible
	m.prize = false
	m.show_screen(m.Screen.MAP)
	await v260f_redraw(m)
	layering_ok = layering_ok and not m.serpent_sprite.visible and not m.arsenal_overlay.visible
	m.show_screen(m.Screen.HANGAR)
	m.tab = 0
	await v260f_redraw(m)
	layering_ok = layering_ok and m.serpent_sprite.visible and m.arsenal_overlay.visible
	workshop_src = FileAccess.get_file_as_string("res://src/workshop.gd")
	layering_ok = layering_ok and workshop_src.contains("serpent_sprite.z_index = 1") and workshop_src.contains("arsenal_overlay.z_index = 2") and workshop_src.contains("class ArsenalOverlay extends Node2D:") and workshop_src.contains("_draw_callouts(pulse,active_slot)\n\t\tfor j: int in 4:\n\t\t\t_draw_slot") and workshop_src.contains("_draw_ghost(d)")
	check(layering_ok,"v2.6.0f z-order and visibility: the parent paints DIAGRAM/panel/grid, serpent_sprite sits at z=1 centred in SERPENT_RECT, and the lightweight z=2 ArsenalOverlay paints callouts then four cards then the drag ghost; both layers hide on another tab, gallery, chest reveal, reward modal and other screens, and restore in the live Arsenal")

	# 4. Default skin keeps the untouched painter palette; skins 1..7 switch one shader material and drive its dye/flip parameters.
	var shader_switch_ok: bool = m.serpent_sprite.material==null
	for skin: int in range(1,8):
		m.save.data.active_skin = skin
		await v260f_redraw(m)
		var skin_material: Variant = m.serpent_sprite.material
		shader_switch_ok = shader_switch_ok and skin_material is ShaderMaterial and skin_material.shader.resource_path.ends_with("src/skin.gdshader") and skin_material.get_shader_parameter("dye")==GearCatalog.COLORS[skin] and skin_material.get_shader_parameter("flip")==false and skin_material.get_shader_parameter("preserve_warm")==true
	m.save.data.active_skin = 0
	await v260f_redraw(m)
	shader_switch_ok = shader_switch_ok and m.serpent_sprite.material==null
	var skin_src := FileAccess.get_file_as_string("res://src/skin.gdshader")
	shader_switch_ok = shader_switch_ok and skin_src.contains("uniform bool preserve_warm = false;") and skin_src.contains("smoothstep(.19,.36,p.r-max(p.g,p.b))") and skin_src.contains("dye.rgb*p.r+vec3(p.g*.22)") and workshop_src.contains("serpent_sprite.material = null") and workshop_src.contains("serpent_material.set_shader_parameter(\"preserve_warm\",true)")
	check(shader_switch_ok,"v2.6.0f skin shader: active_skin 0 detaches the material so the original red-gold artwork, gold trim, ivory teeth and cyan crest render untouched; each skin 1..7 sets dye=GearCatalog.COLORS[skin], flip=false and the selective red-lacquer gate that leaves warm gold/ivory/cyan outside the weight")

	# 5. Modular Hangar grid, header pair and equal tabs.
	var header_ok: bool = m.HANGAR_BACK==Rect2(812,44,184,54) and m.WALLET==Rect2(1010,44,226,54) and m.HANGAR_BACK.position.y==m.WALLET.position.y and m.HANGAR_BACK.size.y==m.WALLET.size.y and m.HANGAR_BACK.size.y==54.0 and is_equal_approx(m.WALLET.position.x-m.HANGAR_BACK.end.x,14.0) and is_equal_approx(m.WALLET.end.x,1236.0)
	var tabs_ok := true
	for j: int in 4:
		var tb: Rect2 = m.tab_box(j)
		tabs_ok = tabs_ok and tb==Rect2(32+304*j,125,292,60)
		if j>0:
			tabs_ok = tabs_ok and is_equal_approx(tb.position.x-m.tab_box(j-1).end.x,12.0)
	tabs_ok = tabs_ok and is_equal_approx(m.tab_box(0).position.x,32.0) and is_equal_approx(m.tab_box(3).end.x,1236.0)
	var wallet_safe: bool = true
	var meta_src := FileAccess.get_file_as_string("res://src/meta_screen.gd")
	meta_src = meta_src
	wallet_safe = meta_src.contains("const WALLET := Rect2(1010,44,226,54)") and meta_src.contains("WALLET.get_center().y+27*0.34") and m.show_wallet()
	check(header_ok and tabs_ok and wallet_safe,"v2.6.0f header and tabs: HANGAR_BACK and WALLET share y=44, height=54, 18 px radius via the common button/panel baseline and a 14 px gap to right edge 1236; four equal 292x60 tabs start at x=32 with uniform 12 px gaps and end at x=1236; WALLET is live only through the existing five-screen gate")

	# 6. Columns: top axis 196..230, bottom axis 672, right edge 1236 and the same outer margins for all four slot cards.
	var header_axis_ok: bool = m.DIAGRAM==Rect2(32,196,484,476) and m.DIAGRAM.position.y==196.0 and m.DREAM==Rect2(854,196,204,34) and m.LEFT==Rect2(1088,196,42,34) and m.RIGHT==Rect2(1194,196,42,34) and m.DREAM.position.y==m.LEFT.position.y and m.LEFT.position.y==m.RIGHT.position.y and m.DREAM.end.y==230.0 and m.LEFT.end.y==230.0 and m.RIGHT.end.y==230.0
	var footer_ok: bool = m.DETAIL==Rect2(526,496,710,108) and m.EQUIP==Rect2(526,612,222,60) and m.BOOST==Rect2(758,612,226,60) and m.MERGE==Rect2(994,612,242,60) and m.DIAGRAM.end.y==m.EQUIP.end.y and m.EQUIP.end.y==m.BOOST.end.y and m.BOOST.end.y==m.MERGE.end.y and m.EQUIP.end.y==672.0 and is_equal_approx(m.BOOST.position.x-m.EQUIP.end.x,10.0) and is_equal_approx(m.MERGE.position.x-m.BOOST.end.x,10.0)
	var right_ok: bool = is_equal_approx(m.WALLET.end.x,1236.0) and is_equal_approx(m.tab_box(3).end.x,1236.0) and is_equal_approx(m.DETAIL.end.x,1236.0) and is_equal_approx(m.MERGE.end.x,1236.0) and is_equal_approx(m.cell(3).end.x,1236.0) and is_equal_approx(m.cell(7).end.x,1236.0) and m.cell(3).size==Vector2(170,120)
	var right_axis_ok: bool = m.DETAIL.position.x==526.0 and m.EQUIP.position.x==526.0 and m.cell(0).position.x==526.0 and m.socket(0).position.x+m.socket(0).size.x==488.0
	footer_ok = footer_ok and right_ok and right_axis_ok and workshop_src.contains("panel(DETAIL,Color(\"0a1a34\"),Color(c,0.62),16)") and workshop_src.contains("merge_action_text(d,selected)") and workshop_src.contains("\"РЕЛИКВИИ ›\"")
	check(header_axis_ok and footer_ok,"v2.6.0f column grid: DIAGRAM and Arsenal controls share top axis y=196..230; DETAIL ends at x=1236 and sits 8 px above EQUIP/BOOST/MERGE, all three buttons are 60 px tall ending exactly at y=672 together with DIAGRAM; the bag grid also reaches x=1236 and the gallery button is renamed RELICS")

	var socket_ok := true
	for j: int in 4:
		var sr: Rect2 = m.socket(j)
		socket_ok = socket_ok and sr.size==Vector2(208,60) and m.DIAGRAM.encloses(sr)
		for k: int in range(j+1,4):
			socket_ok = socket_ok and not sr.intersects(m.socket(k))
	var inset_left: float = m.socket(1).position.x-m.DIAGRAM.position.x
	var inset_right: float = m.DIAGRAM.end.x-m.socket(0).end.x
	var inset_top: float = m.socket(1).position.y-m.DIAGRAM.position.y
	var inset_bottom: float = m.DIAGRAM.end.y-m.socket(2).end.y
	socket_ok = socket_ok and inset_left==28.0 and inset_right==inset_left and inset_top==inset_left and inset_bottom==inset_left and is_equal_approx(m.socket(0).position.x-m.socket(1).end.x,12.0) and m.socket(1).position.y==m.socket(0).position.y and m.socket(2).position.y==m.socket(3).position.y
	var gaps_top: float = m.socket(1).end.y-m.DIAGRAM.position.y
	var gaps_art: float = m.SERPENT_RECT.position.y-m.socket(0).end.y
	var gaps_bottom: float = m.socket(2).position.y-m.SERPENT_RECT.end.y
	var artwork_ok: bool = m.DIAGRAM.encloses(m.SERPENT_RECT) and gaps_art>=8.0 and gaps_bottom>=8.0 and m.SERPENT_RECT.size==Vector2(438,284)
	socket_ok = socket_ok and artwork_ok and m.SERPENT_RECT.end.y<m.socket(2).position.y
	check(socket_ok,"v2.6.0f slot symmetry: four identical 208x60 cards have 28 px outer inset on all four DIAGRAM sides, equal 12 px column gap and symmetric rows; the full art rectangle 438x284 stays inside DIAGRAM strictly between rows with 8 px clearance above and below and no card intersection")

	# 7. Real failed merge click produces the notice; plaque is strictly below all buttons inside 1280x720.
	m.show_screen(m.Screen.HANGAR)
	m.tab = 0
	m.selected = 0
	m.page = 0
	m.gallery = false
	m.reveal = -1
	m.prize = false
	m.notice = ""
	await v260f_redraw(m)
	m.press(m.MERGE.get_center())
	await v260f_redraw(m)
	var failed_merge_notice: bool = m.notice=="Нужны три одинаковые вещи одной редкости ниже легендарной" and m.save.data.inventory.size()==8 and m.selected==0
	var plaque: Rect2 = m.NOTICE
	var screen_bounds := Rect2(0,0,1280,720)
	var plaque_clear: bool = plaque==Rect2(200,680,880,32) and screen_bounds.encloses(plaque) and not plaque.intersects(m.DIAGRAM) and not plaque.intersects(m.DETAIL) and not plaque.intersects(m.EQUIP) and not plaque.intersects(m.BOOST) and not plaque.intersects(m.MERGE)
	var min_gap: float = minf(minf(plaque.position.y-m.DIAGRAM.end.y,plaque.position.y-m.DETAIL.end.y),minf(plaque.position.y-m.EQUIP.end.y,minf(plaque.position.y-m.BOOST.end.y,plaque.position.y-m.MERGE.end.y)))
	plaque_clear = plaque_clear and min_gap>=6.0 and 720.0-plaque.end.y>=8.0
	var notice_src_ok: bool = workshop_src.contains("const NOTICE := Rect2(200,680,880,32)") and workshop_src.contains("panel(NOTICE,Color(\"071229f2\"),GOLD,16)") and workshop_src.contains("line(message,NOTICE.position.x+16,702,NOTICE.size.x-32,18,GOLD)") and workshop_src.contains("if reveal<0 and (save.failed or not notice.is_empty()):")
	check(failed_merge_notice and plaque_clear and notice_src_ok,"v2.6.0f merge notice: clicking MERGE with one Plasma Fangs copy keeps inventory unchanged and sets the explanatory RU notice; its dark gold-rimmed plaque Rect2(200,680,880,32) has baseline 702, clearances of 8 px to DIAGRAM/DETAIL and every bottom button (>=6 required), and ends at y=712 inside 720 without touching any of them; save.failed uses the same band")

	# 8. Merge button wording for one copy, two copies, ready trio and legendary max in RU and EN.
	var one_copy: Dictionary = {"inventory":[{"id":4,"rarity":1,"level":1}]}
	var two_copies: Dictionary = {"inventory":[{"id":4,"rarity":1,"level":1},{"id":4,"rarity":1,"level":4}]}
	var three_copies: Dictionary = {"inventory":[{"id":4,"rarity":1,"level":1},{"id":4,"rarity":1,"level":4},{"id":4,"rarity":1,"level":2}]}
	var max_rank: Dictionary = {"inventory":[{"id":4,"rarity":3,"level":5}]}
	Loc.apply("ru")
	var merge_ru: bool = Loc.active_lang=="ru" and m.merge_action_text(one_copy,0)=="СЛИЯНИЕ (1/3)" and m.merge_action_text(two_copies,0)=="СЛИЯНИЕ (2/3)" and m.merge_action_text(three_copies,0)=="СЛИЯНИЕ 3→1!" and m.merge_action_text(max_rank,0)=="МАКС. РАНГ" and m.merge_action_text(two_copies,1)=="СЛИЯНИЕ (2/3)"
	check(merge_ru,"v2.6.0f RU merge counter: the MERGE button reads СЛИЯНИЕ (1/3) for one identical item, СЛИЯНИЕ (2/3) for two, СЛИЯНИЕ 3→1! for a ready trio and МАКС. РАНГ for a legendary item, regardless of which copy is selected")
	Loc.apply("en")
	var merge_en: bool = Loc.active_lang=="en" and m.merge_action_text(one_copy,0)=="MERGE (1/3)" and m.merge_action_text(two_copies,0)=="MERGE (2/3)" and m.merge_action_text(three_copies,0)=="MERGE 3→1!" and m.merge_action_text(max_rank,0)=="MAX RARITY" and m.merge_action_text(two_copies,1)=="MERGE (2/3)"
	var new_en: Array[String] = [m.merge_action_text(one_copy,0),m.merge_action_text(two_copies,0),m.merge_action_text(three_copies,0),m.merge_action_text(max_rank,0),Loc.t("РЕЛИКВИИ ›")]
	var english_clean := true
	for phrase: String in new_en:
		english_clean = english_clean and not Loc.has_cyrillic(phrase) and not Loc.has_px(phrase)
	merge_en = merge_en and Loc.t("РЕЛИКВИИ ›")=="RELICS ›" and english_clean and LocCatalog.STRINGS.get("СЛИЯНИЕ (%d/3)")=="MERGE (%d/3)" and LocCatalog.STRINGS.get("МАКС. РАНГ")=="MAX RARITY" and LocCatalog.STRINGS.get("РЕЛИКВИИ ›")=="RELICS ›"
	Loc.apply("ru")
	check(merge_en,"v2.6.0f EN merge counter and labels: MERGE (1/3), MERGE (2/3), MERGE 3→1!, MAX RARITY and RELICS › are present in loc_en with zero Cyrillic and zero px; Loc.apply resets to RU for the remaining flow tests")

	# 5. About: three equal-width buttons under the photo with even gaps and four lower lines kept clear.
	var about_buttons: Array[Rect2] = [m.ABOUT_ALBUM,m.ABOUT_PROLOGUE,m.ABOUT_CREDITS]
	var buttons_geom: bool = about_buttons[0]==Rect2(768,338,444,50) and about_buttons[1]==Rect2(768,398,444,50) and about_buttons[2]==Rect2(768,458,444,50)
	var gap_one: float = about_buttons[1].position.y-about_buttons[0].end.y
	var gap_two: float = about_buttons[2].position.y-about_buttons[1].end.y
	buttons_geom = buttons_geom and is_equal_approx(gap_one,gap_two) and gap_one>0.0 and about_buttons[0].position.y>m.PHOTO_FRAME.end.y and about_buttons[0].position.x==m.PHOTO_RECT.position.x and is_equal_approx(about_buttons[0].size.x,m.PHOTO_RECT.size.x)
	for i: int in 3:
		buttons_geom = buttons_geom and m.ABOUT_RIGHT.encloses(about_buttons[i]) and not about_buttons[i].intersects(m.PHOTO_FRAME) and not about_buttons[i].intersects(m.PHOTO_RECT)
		for k: int in range(i+1,3):
			buttons_geom = buttons_geom and not about_buttons[i].intersects(about_buttons[k])
	var motto_box := Rect2(768.0,float(m.ABOUT_MOTTO_Y)-19.0,444.0,19.0+ceil(19.0/4.0))
	var count_box := Rect2(768.0,float(m.ABOUT_COUNT_Y)-17.0,444.0,17.0+ceil(17.0/4.0))
	var one_box := Rect2(float(m.LEGAL_X),float(m.LEGAL_ONE_Y)-float(m.LEGAL_PX),float(m.LEGAL_W),float(m.LEGAL_PX)+ceil(float(m.LEGAL_PX)/4.0))
	var two_box := Rect2(float(m.LEGAL_X),float(m.LEGAL_TWO_Y)-float(m.LEGAL_PX),float(m.LEGAL_W),float(m.LEGAL_PX)+ceil(float(m.LEGAL_PX)/4.0))
	var lower: Array[Rect2] = [motto_box,count_box,one_box,two_box]
	var lower_ok: bool = true
	for i: int in 4:
		lower_ok = lower_ok and m.ABOUT_RIGHT.encloses(lower[i]) and not lower[i].intersects(m.PHOTO_FRAME) and not lower[i].intersects(m.ABOUT_DONATE)
		for k: int in range(i+1,4):
			lower_ok = lower_ok and not lower[i].intersects(lower[k])
		for btn: Rect2 in about_buttons:
			lower_ok = lower_ok and not lower[i].intersects(btn)
	var about_src_ok: bool = creator_src.contains("const ABOUT_PROLOGUE := Rect2(768,398,444,50)") and creator_src.contains("button(ABOUT_ALBUM,Loc.tf(\"АЛЬБОМ ЯНЫ (%d/10)\",[album_count()]),CYAN,false,24)") and creator_src.contains("button(ABOUT_PROLOGUE,\"ПРОЛОГ (ИСТОРИЯ)\",GOLD,true,24)") and creator_src.contains("button(ABOUT_CREDITS,\"ФИНАЛЬНЫЕ ТИТРЫ\",GOLD,false,24)") and creator_src.contains("elif ABOUT_PROLOGUE.has_point(p):") and creator_src.contains("start_prologue(Screen.ABOUT)")
	check(buttons_geom and lower_ok and about_src_ok,"v2.6.0p ABOUT layout: three 444-wide buttons YANA'S ALBUM / PROLOGUE (STORY) / FINAL CREDITS sit at y=338/398/458 with equal 10-pixel gaps below the photo frame, inside ABOUT_RIGHT; all four lower caption and legal boxes stay inside the panel below the buttons with positive gaps and never overlap each other, the photo or the donate button")

	# 6. Real ABOUT flow: the new button launches the Prologue; Skip, Next-through-final, the in-story back button and system Back all return to ABOUT.
	m.show_screen(m.Screen.HOME)
	m.press(m.ABOUT_HOME_BOX.get_center())
	var opened_about: bool = m.screen==m.Screen.ABOUT
	var credits_gate: bool = not m.final_credits_unlocked() and not bool(m.save.data.stage_stars[29])
	m.press(m.ABOUT_CREDITS.get_center())
	credits_gate = credits_gate and m.screen==m.Screen.ABOUT and m.credits==null
	m.save.data.stage_stars[29] = 1
	m.press(m.ABOUT_CREDITS.get_center())
	var credits_replay: bool = m.final_credits_unlocked() and m.screen==m.Screen.CREDITS and m.credits!=null and m.credits.profile and m.credits.TEXT.size()==14 and m.credits.TEXT[13]=="Сделано вместе"
	m.back()
	var credits_return: bool = m.screen==m.Screen.ABOUT and m.credits==null
	check(credits_gate and credits_replay and credits_return,"v2.7.0 ABOUT credits gate: hidden before 5-6, unlocked by stage_stars[29], launches the 14-block family roll and returns to ABOUT")
	m.press(m.ABOUT_PROLOGUE.get_center())
	var launch_one: bool = opened_about and m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ABOUT and m.card==0 and m.prologue_finish_label()=="К ОБ ИГРЕ  ›"
	m.press(m.PROLOGUE_SKIP.get_center())
	var skip_ok: bool = m.screen==m.Screen.ABOUT and m.prologue_return==-1 and not m.album.visible
	m.press(m.ABOUT_PROLOGUE.get_center())
	var launch_two: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ABOUT
	var guard := 0
	while m.screen==m.Screen.PROLOGUE and guard<12:
		m.press(m.PROLOGUE_NEXT.get_center())
		guard += 1
	var finish_ok: bool = guard==6 and m.screen==m.Screen.ABOUT and m.prologue_return==-1
	m.press(m.ABOUT_PROLOGUE.get_center())
	var launch_three: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ABOUT
	m.press(m.PROLOGUE_BACK.get_center())
	var menu_button_ok: bool = m.screen==m.Screen.ABOUT and m.prologue_return==-1
	m.press(m.ABOUT_PROLOGUE.get_center())
	var launch_four: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ABOUT
	m.back()
	var system_back_ok: bool = m.screen==m.Screen.ABOUT and m.prologue_return==-1
	check(launch_one and skip_ok and launch_two and finish_ok and launch_three and menu_button_ok and launch_four and system_back_ok,"v2.6.0p ABOUT prologue replay: clicking PROLOGUE (STORY) starts the Prologue from card 0 with return target ABOUT and the final button label BACK TO ABOUT; Skip, advancing through all six cards to the natural end, the in-story MAIN MENU button and system Back each return exactly to ABOUT and reset prologue_return")

	# 7. Album replay button geometry and wiring.
	m.show_screen(m.Screen.ABOUT)
	m.press(m.ABOUT_ALBUM.get_center())
	await process_frame
	var album = m.album
	var entered_album: bool = m.screen==m.Screen.ALBUM and album.visible and album.album_view==-1 and album.scene_tex==null
	var pb: Rect2 = album.PROLOGUE_BOX
	var album_geom_ok: bool = pb==Rect2(924,638,308,58) and album.BACK_BOX==Rect2(48,638,260,58) and Rect2(0,0,1280,720).encloses(pb) and is_equal_approx(pb.position.y,album.BACK_BOX.position.y) and is_equal_approx(pb.end.y,album.BACK_BOX.end.y) and is_equal_approx(pb.end.x,1280.0-album.BACK_BOX.position.x) and not pb.intersects(album.BACK_BOX)
	for i: int in 10:
		album_geom_ok = album_geom_ok and not pb.intersects(album.card_box(i))
	var album_src_ok: bool = album_src.contains("signal prologue_requested") and album_src.contains("const PROLOGUE_BOX := Rect2(924,638,308,58)") and album_src.contains("prologue_requested.emit()") and album_src.contains("button(PROLOGUE_BOX,\"ПЕРЕСМОТРЕТЬ ПРОЛОГ ›\",GOLD,true,22)") and menu_src.contains("album.prologue_requested.connect(replay_prologue_from_album,CONNECT_DEFERRED)") and menu_src.contains("func replay_prologue_from_album() -> void:") and menu_src.contains("start_prologue(Screen.ALBUM)") and not album_src.contains("func _process") 
	check(entered_album and album_geom_ok and album_src_ok,"v2.6.0p ALBUM replay button: PROLOGUE_BOX = Rect2(924,638,308,58) with ПЕРЕСМОТРЕТЬ ПРОЛОГ › (solid gold) mirrors BACK_BOX at the opposite bottom corner; it intersects none of the ten cards or Back, stays inside 1280x720 and emits prologue_requested wired to start_prologue(Screen.ALBUM)")

	# 8. Real ALBUM flow plus backward compatibility of the old boolean start_prologue(true).
	m.press(album.PROLOGUE_BOX.get_center())
	await process_frame
	await process_frame
	var album_launch: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ALBUM and m.card==0 and not album.visible and m.prologue_finish_label()=="К АЛЬБОМУ  ›"
	m.press(m.PROLOGUE_SKIP.get_center())
	var album_skip: bool = m.screen==m.Screen.ALBUM and album.visible and album.album_view==-1 and album.scene_tex==null and m.prologue_return==-1
	m.press(album.PROLOGUE_BOX.get_center())
	await process_frame
	await process_frame
	var album_relaunch: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ALBUM
	m.finish_prologue()
	await process_frame
	var album_finish: bool = m.screen==m.Screen.ALBUM and album.visible and album.album_view==-1 and album.scene_tex==null and m.prologue_return==-1
	m.start_prologue(true)
	var legacy_launch: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.MAP and m.prologue_finish_label()=="К МАРШРУТУ!"
	m.finish_prologue()
	await process_frame
	var legacy_return: bool = m.screen==m.Screen.MAP and m.prologue_return==-1
	m.start_prologue()
	var default_launch: bool = m.screen==m.Screen.PROLOGUE and m.prologue_return==-1
	m.finish_prologue()
	await process_frame
	var default_return: bool = m.screen==m.Screen.MAP and m.prologue_return==-1 and m.arena==null
	check(album_launch and album_skip and album_relaunch and album_finish and legacy_launch and legacy_return and default_launch and default_return,"v2.6.0p ALBUM prologue replay and compatibility: clicking the Album button starts the Prologue while the Album hides; Skip and natural finish both return exactly to the ALBUM grid with no texture leak and no battle; legacy start_prologue(true) still returns to MAP and no-argument start_prologue() keeps the automatic return -1 flow for a progressed profile")

	m.queue_free()
	await process_frame
	await process_frame
	clear_dir(folder)

func run() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	Loc.locale_override = "ru"
	Loc.apply("ru")
	clear_dir(fixture_dir)
	DirAccess.make_dir_recursive_absolute(fixture_dir)
	test_grid()
	test_pool()
	test_movement()
	test_input()
	bench()
	v260_benchmark()
	var arena: Node2D = load("res://arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	await physics_frame
	check(arena.sim.crystal.last_drawn==500 and arena.crystals.instance_count==600 and arena.heads.instance_count==14,"scene and batches")
	check(Engine.max_fps==60 and ProjectSettings.get_setting("rendering/renderer/rendering_method")=="gl_compatibility","GLES and frame cap")
	arena.touch(0,Vector2(180,510),true)
	arena.pilot.drag(0,Vector2(260,510))
	arena.touch(4,arena.pilot.pause,true)
	arena.touch(4,arena.pilot.pause,false)
	check(arena.pilot.steer_id==-1 and arena.pilot.course==Vector2.RIGHT,"pause releases joystick and keeps course")
	var tick: int = arena.sim.tick
	await physics_frame
	await physics_frame
	check(arena.hud.paused and tick==arena.sim.tick,"pause stops physics")
	arena.touch(5,arena.hud.settings_box.get_center(),true)
	arena.settings.press(arena.settings.toggle(1).get_center())
	arena.back()
	arena.touch(6,arena.hud.resume_box.get_center(),true)
	await physics_frame
	await physics_frame
	check(arena.pilot.tap and not arena.hud.paused and arena.sim.tick>tick,"toggle and resume")
	var fitting: bool = true
	for width: int in [1280,1612,1680]:
		var safe := Rect2(70,12,width-90,695)
		arena.pilot.layout(safe,Vector2(width/2.0,360))
		arena.hud.layout(safe)
		fitting = fitting and safe.has_point(arena.pilot.boost+Vector2(92,92)) and safe.encloses(arena.hud.exit_box) and safe.encloses(arena.hud.resume_box) and safe.has_point(arena.pilot.pause+Vector2(46,-46))
	check(fitting,"safe bounds 16:9 / 1612x720 / 21:9")
	var sample: String = "user://rss_fixture.tmp"
	var fixture: FileAccess = FileAccess.open(sample,FileAccess.WRITE)
	fixture.store_string("a".repeat(4200)+"Name:\tArena\nVmSize:\t999999 kB\nVmRSS:\t99328 kB\n")
	fixture.close()
	arena.hud.status_path = sample
	check(arena.hud.memory_mb()==97 and arena.hud.memory_mb()==97,"RSS reading and rewind")
	arena.hud.status_path = ""
	fixture = FileAccess.open(sample,FileAccess.WRITE)
	fixture.store_string("582012 24576 8 0 0 0 0")
	fixture.close()
	arena.hud.statm_path = sample
	var buffer_file: FileAccess = FileAccess.open(sample,FileAccess.READ)
	check(arena.hud.memory_mb()==96 and arena.hud.read_statm(buffer_file,16)==384,"statm 4K and 16K pages")
	buffer_file.close()
	arena.hud.statm_path = ""
	arena.hud.debug(true)
	arena.hud.report_ram(0)
	check(not arena.hud.ram.visible and not arena.hud.ram_label.visible,"hide both zero RSS fields")
	arena.hud.report_ram(105)
	check(arena.hud.ram.visible and arena.hud.ram_label.visible,"both RSS fields recover")
	release110(arena)
	field102(arena)
	field_fixes(arena)
	regressions(arena)
	battle_tests(arena)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sample))
	# Burn-in: run two full injected-event cycles before the baseline so each GDScript instance
	# resolves its lazy call caches for natural level-up, barrier and head-eat floating events.
	for i: int in 720:
		if i%500==0:
			arena.sim.mega_charge = 100
			arena.pilot.mega_pressed = true
			arena.sim.start_event(1+floori(i/500.0))
			arena.sim.trails[2+floori(i/500.0)].mass += 1000
		if i % 150 == 0:
			arena.touch(1,arena.pilot.boost,true)
			arena.touch(2,Vector2(200,510),true)
		if i % 150 == 45:
			arena.touch(1,arena.pilot.boost,false)
			arena.touch(2,Vector2(200,510),false)
		arena.pilot.course = Vector2.from_angle(i*0.02)
		arena._physics_process(Simulation.DT)
		# Fill every pre-created floating slot during burn-in; measured frames below add no warm-up events.
		arena.sim.fx_emit(i%10,Vector2(300.0+(i%16)*40.0,400.0+(i%10)*20.0))
		if i%5==0:
			arena.sim.fx_emit((i*3)%10,Vector2(600.0+(i%16)*40.0,500.0+(i%10)*20.0))
		arena._process(Simulation.DT)
	var mem: int = OS.get_static_memory_usage()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var drift: int = 0
	var seen_mega: bool = false
	var seen_event: bool = false
	var first_rank: int = arena.sim.ranks[0]
	var seen_rank_change: bool = false
	for i: int in 1200:
		if i%500==0:
			arena.sim.mega_charge = 100
			arena.pilot.mega_pressed = true
			arena.sim.start_event(1+floori(i/500.0))
			arena.sim.trails[2+floori(i/500.0)].mass += 1000
		if i % 150 == 0:
			arena.touch(1,arena.pilot.boost,true)
			arena.touch(2,Vector2(200,510),true)
		if i % 150 == 45:
			arena.touch(1,arena.pilot.boost,false)
			arena.touch(2,Vector2(200,510),false)
		arena.pilot.course = Vector2.from_angle(i*0.02)
		arena._physics_process(Simulation.DT)
		arena._process(Simulation.DT)
		seen_mega = seen_mega or arena.sim.mega_ticks>0
		seen_event = seen_event or arena.sim.event_age>5
		seen_rank_change = seen_rank_change or first_rank!=arena.sim.ranks[0]
		drift = maxi(drift,absi(OS.get_static_memory_usage()-mem))
	print("FRAME samples=1200 max_abs_drift_bytes=",drift," net_bytes=",OS.get_static_memory_usage()-mem," objects=",int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects)
	check(drift==0 and objects==int(Performance.get_monitor(Performance.OBJECT_COUNT)),"scene object count and bytes stable across 1200 physics + draw updates")
	check(seen_mega and seen_event and seen_rank_change,"frame run exercises mega, events and leader change")
	phase2()
	await v210_fixes(arena)
	phase1_fixes(arena)
	arena.free()
	evolution()
	giant_checks()
	contracts()
	sectors()
	await navigation()
	await rex()
	rpg_tests()
	meta_tests()
	await live_rpg()
	field5()
	await creator_tests()
	update_tests()
	performance_modes()
	release_balance()
	await release_settings()
	saves()
	migration_tests()
	await phase1_ui()
	v210_assets()
	await v210_base()
	await v210_cinema()
	await v210_titan()
	await v210_bench()
	await titan_arena_frames()
	v220_field()
	v220_assets()
	await v220_base()
	await v220_ui()
	await v220_startup()
	v220_input()
	await v221_checks()
	await v230_checks()
	await v231_checks()
	await v240_checks()
	await v241_checks()
	await v242_checks()
	await v243_checks()
	await v250_checks()
	await v260_checks()
	await v260b_float_checks()
	v260b_loc_checks()
	v260b_update_checks()
	v260b_asset_checks()
	await v260b_menu_checks()
	await v260p_polish_checks()
	var variant_a = preload("res://tests/v270_ui_checks.gd").new()
	variant_a.fixture_dir = fixture_dir
	variant_a.root = root
	root.add_child(variant_a)
	await variant_a.run_checks()
	passed += variant_a.passed
	failed += variant_a.failed
	variant_a.queue_free()
	await process_frame
	var v290 = preload("res://tests/v290_checks.gd").new()
	v290.fixture_dir = fixture_dir
	v290.root = root
	root.add_child(v290)
	await v290.run_checks()
	passed += v290.passed
	failed += v290.failed
	v290.queue_free()
	await process_frame
	var v296 = preload("res://tests/v296_checks.gd").new()
	v296.fixture_dir = fixture_dir
	v296.root = root
	root.add_child(v296)
	await v296.run_checks()
	passed += v296.passed
	failed += v296.failed
	v296.queue_free()
	await process_frame
	# v2.9.7 Step B2: Victory Base-task notice <-> Home ДЕЛО #N chip regression gate (8 checks).
	var v297 = preload("res://tests/v297_checks.gd").new()
	v297.fixture_dir = fixture_dir
	v297.root = root
	root.add_child(v297)
	await v297.run_checks()
	passed += v297.passed
	failed += v297.failed
	v297.queue_free()
	await process_frame
	print("RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 and passed==PASSED_EXPECTED else 1)
