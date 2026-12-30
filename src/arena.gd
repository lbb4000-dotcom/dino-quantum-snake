extends Node2D

const PROFILE = preload("res://src/bonus_profile.gd")
const PALETTE: Array[Color] = [Color("32eaff"), Color("c48aff"), Color("ffc332"), Color("60ff93"), Color("ff61ba")]
const FOES: Array[Color] = [Color("4fcaff"), Color("ff60b6"), Color("a986ff"), Color("80f766")]
const MOUSE := 1000000
signal exit_requested
signal menu_requested
signal finished(won: bool)
const TILES: Array[Texture2D] = [preload("res://assets/arena/jungle.svg"),preload("res://assets/arena/lava.svg"),preload("res://assets/arena/ice.svg"),preload("res://assets/arena/storm.svg"),preload("res://assets/arena/core.svg")]
signal settings_changed
var seed_value := 6317
var stage := 5
var titan_mode := false
var boundary := Node2D.new()
var walls: Array[Polygon2D] = []
var rims: Array[Polygon2D] = []
var sector: int = -1
var music: MusicRack
var mission_view: MissionView
var sim: Simulation
var ended: bool = false
var governor := preload("res://src/frame_governor.gd").new()
var weather := preload("res://src/season_manager.gd").new()
var hat := Sprite2D.new()
var season_mode := 0
var tournament_mode := false
var arena_biome := 0
var last_tournament_phase := -1
var dust := MultiMeshInstance2D.new()
var options: Dictionary = {}
var settings := preload("res://src/settings_view.gd").new()
var pilot := PilotInput.new()
var camera := Camera2D.new()
var guide := preload("res://src/guide.gd").new()
var profile := PROFILE.new()
var choices_enabled := false
var rpg := preload("res://src/rpg_view.gd").new()
var hud := ArenaHUD.new()
var effects := ArenaFX.new()
var battle := BattleHUD.new()
var sound := SoundRack.new()
var token_mesh: MultiMesh
var capsule_mesh: MultiMesh
var crystals: MultiMesh
var scales: MultiMesh
var heads: MultiMesh
var plates: MultiMesh
var sparks: MultiMesh
var face := Sprite2D.new()
var zoom_level: float = 1.0
var hitstop := 0
var zoom_punch := 0.0
var shake := 0.0
var keys := Vector2.ZERO
var task_open := false
var tutorial_enabled := false
var tutorial_step := -1
var tutorial_completed := false
var tutorial_boost_ticks := 0
var tutorial_barriers_before := 0
var tutorial_charged := false
var tutorial_success_ticks := 0

func batch(texture: Texture2D, size: Vector2, capacity: int, additive: bool = false, atlas: bool = false) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = size
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.use_custom_data = atlas
	mesh.mesh = quad
	mesh.instance_count = capacity
	mesh.custom_aabb = AABB(Vector3(-512,-512,-1),Vector3(5120,5120,2))
	var layer := MultiMeshInstance2D.new()
	layer.multimesh = mesh
	layer.texture = texture
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/bright.gdshader") if additive else preload("res://src/upright.gdshader")
	if atlas:
		mat.shader = preload("res://src/atlas.gdshader")
	layer.material = mat
	add_child(layer)
	return mesh

func dye(node: CanvasItem,flip: bool) -> void:
	if not profile.skin:
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/skin.gdshader")
	mat.set_shader_parameter("dye",GearCatalog.COLORS[profile.skin])
	mat.set_shader_parameter("flip",flip)
	node.material = mat

func _ready() -> void:
	Engine.max_fps = 60
	sim = Simulation.new(seed_value,Simulation.GEMS,sector,stage,profile,titan_mode,tournament_mode,arena_biome)
	add_child(boundary)
	for i: int in 4:
		var side := Polygon2D.new()
		side.polygon = PackedVector2Array([Vector2(0,0),Vector2(4096,0),Vector2(4096,1),Vector2(0,1)])
		side.position = [Vector2.ZERO,Vector2(4096,0),Vector2(4096,4096),Vector2(0,4096)][i]
		side.rotation = i*PI/2
		side.color = Color("ff0e5c70")
		side.z_index = 2
		boundary.add_child(side)
		walls.append(side)
		var rim := Polygon2D.new()
		rim.polygon = PackedVector2Array([Vector2(0,0),Vector2(4096,0),Vector2(4096,5),Vector2(0,5)])
		rim.color = Color("ff546d")
		rim.rotation = side.rotation
		rim.z_index = 2
		boundary.add_child(rim)
		rims.append(rim)
	var dust_mesh := MultiMesh.new()
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(96,96)
	dust_mesh.transform_format = MultiMesh.TRANSFORM_2D
	dust_mesh.use_colors = true
	dust_mesh.mesh = dust_quad
	dust_mesh.instance_count = 60
	dust.multimesh = dust_mesh
	dust.texture = preload("res://assets/arena/gem.svg")
	var dust_mat := ShaderMaterial.new()
	dust_mat.shader = preload("res://src/upright.gdshader")
	dust.material = dust_mat
	add_child(dust)
	var dust_tint: Color = Mission.TINT[sim.arena_biome if tournament_mode else maxi(sector,0)]
	for i: int in 60:
		dust_mesh.set_instance_transform_2d(i,Transform2D(0.0,Vector2.ONE*(0.14+(i%3)*0.07),0.0,Vector2((i*643)%4100,(i*509)%4120)))
		dust_mesh.set_instance_color(i,Color(dust_tint.r,dust_tint.g,dust_tint.b,0.28))
	if sector>=0:
		mission_view = MissionView.new()
		add_child(mission_view)
	if music:
		if tournament_mode:
			if arena_biome==4:
				music.select(MusicRack.Track.FINAL)
			else:
				music.battle(arena_biome,false)
		else:
			music.battle(sector,false)
	last_tournament_phase = sim.tournament_phase if tournament_mode else -1
	if options.is_empty():
		options = SaveManager.new().blank().settings
		options.music_volume = music.volume if music else 0.85
		options.sfx_volume = sound.volume
		options.vibration = sound.vibration
		options.tap = pilot.tap
		options.debug_hud = hud.debug_hud
		options.graphics_mode = hud.graphics_mode
		options.season_mode = season_mode
	get_tree().quit_on_go_back = false
	camera.position = Simulation.CENTER
	add_child(camera)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(sound)
	crystals = batch(preload("res://assets/arena/shards.svg"),Vector2(35,35),Simulation.LIMIT,false,true)
	token_mesh = batch(preload("res://assets/arena/coin.svg"),Vector2(35,35),128)
	capsule_mesh = batch(preload("res://assets/arena/capsules.svg"),Vector2(58,58),24,false,true)
	sync_crystals()
	scales = batch(preload("res://assets/arena/scale.svg"), Vector2(32,35), (Simulation.AGENTS-1)*Trail.CAP)
	heads = batch(preload("res://assets/arena/bot.svg"), Vector2(55,55), Simulation.AGENTS-1)
	plates = batch(preload("res://assets/arena/plate.svg"), Vector2(35,47), Trail.CAP)
	dye(get_child(-1),true)
	dye(face,false)
	for i: int in Trail.CAP:
		RenderingServer.multimesh_instance_set_color(plates.get_rid(),i,Color.WHITE)
	face.texture = preload("res://assets/arena/head.svg")
	face.scale = Vector2.ONE * 0.53
	add_child(face)
	sparks = batch(preload("res://assets/arena/gem.svg"), Vector2(18,18), Simulation.SPARKS, true)
	add_child(effects)
	effects.setup_field(sim)
	# Warm the pending-event drain path once, then hide the warmed floating texts before play.
	sim.fx_emit(0,Simulation.CENTER)
	effects.drain_floats(sim)
	effects.warm_floats()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(weather)
	weather.configure(season_mode)
	hat.texture = preload("res://assets/arena/hat.svg")
	hat.visible = weather.season==1
	add_child(hat)
	overlay.add_child(hud)
	guide.hide()
	overlay.add_child(guide)
	hud.setup(pilot,tournament_mode,arena_biome)
	overlay.add_child(battle)
	if mission_view:
		mission_view.setup(sim.mission,overlay,batch(preload("res://assets/arena/plate.svg"),Vector2(33,45),36))
		move_child(get_child(-1),get_children().find(mission_view))
	add_child(rpg)
	rpg.setup(overlay,profile)
	governor.set_mode(hud.graphics_mode)
	apply_quality()
	overlay.move_child(guide,-1)
	settings.in_battle = true
	settings.hide()
	overlay.add_child(settings)
	settings.changed.connect(apply_settings)
	get_viewport().size_changed.connect(layout)
	layout()
	paint()
	hud.refresh(sim)
	if tutorial_enabled:
		tutorial_start()

func tutorial_barrier_count() -> int:
	var total := 0
	for k: int in sim.obs_count:
		if sim.obs_kind[k]==5 and sim.obs_alive[k]:
			total += 1
	return total

func tutorial_start() -> void:
	tutorial_step = 0
	tutorial_completed = false
	tutorial_boost_ticks = 0
	tutorial_charged = false
	tutorial_success_ticks = 0
	tutorial_barriers_before = tutorial_barrier_count()
	hud.set_tutorial(0,sim.score,false)

func tutorial_set_step(next_step: int) -> void:
	if next_step<=tutorial_step or next_step>3:
		return
	tutorial_step = next_step
	if next_step==3 and not tutorial_charged:
		sim.mega_charge = 100
		tutorial_charged = true
	hud.set_tutorial(tutorial_step,sim.score,false)

func tutorial_update() -> void:
	if not tutorial_enabled or tutorial_step<0:
		return
	if tutorial_completed:
		if tutorial_success_ticks>0:
			tutorial_success_ticks -= 1
			if tutorial_success_ticks==0:
				hud.set_tutorial(-1,sim.score,false)
		return
	match tutorial_step:
		0:
			if sim.score>=5:
				tutorial_set_step(1)
			else:
				hud.set_tutorial(0,sim.score,false)
		1:
			if sim.boosting:
				tutorial_boost_ticks += 1
			if tutorial_boost_ticks>=15 or (tutorial_barriers_before>0 and tutorial_barrier_count()<tutorial_barriers_before):
				tutorial_set_step(2)
		2:
			if sim.tail_cuts>0 or sim.kills>0:
				tutorial_set_step(3)
		3:
			if not tutorial_charged:
				sim.mega_charge = 100
				tutorial_charged = true
				hud.set_tutorial(3,sim.score,false)
			if sim.activations>0:
				tutorial_completed = true
				tutorial_success_ticks = 150
				hud.set_tutorial(3,sim.score,true)

func _draw() -> void:
	var arena := Rect2(0,0,Simulation.WORLD,Simulation.WORLD)
	draw_texture_rect(TILES[sim.arena_biome if tournament_mode else maxi(sector,0)], arena, true)
	draw_rect(arena.grow(-16), Color("621334"), false, 32)
	draw_rect(arena.grow(-30), Color("ff3765"), false, 7)
	draw_rect(arena.grow(-40), Color("ffb559"), false, 2)
	for i: int in range(70,Simulation.WORLD-50,88):
		draw_rect(Rect2(i,8,42,12),Color("ff6431"))
		draw_rect(Rect2(i,Simulation.WORLD-20,42,12),Color("ff6431"))
		draw_rect(Rect2(8,i,12,42),Color("ff6431"))
		draw_rect(Rect2(Simulation.WORLD-20,i,12,42),Color("ff6431"))

func layout() -> void:
	var rect: Rect2 = get_viewport_rect()
	var safe: Rect2 = rect
	if OS.has_feature("mobile"):
		var screen: Rect2 = DisplayServer.get_display_safe_area()
		var transform: Transform2D = get_viewport().get_screen_transform().affine_inverse()
		var cropped: Rect2 = rect.intersection(transform * screen)
		if cropped.has_area():
			safe = cropped
	pilot.layout(safe.grow(-8.0),rect.get_center())
	guide.layout()
	settings.layout()
	hud.layout(safe.grow(-8.0))
	if mission_view:
		mission_view.layout_task(hud.safe)
	rpg.layout(hud.safe)
	battle.layout(hud.safe,pilot.mega,hud.radar,sector>=0)

func apply_settings() -> void:
	pilot.cancel()
	pilot.tap = options.tap
	hud.debug(options.debug_hud)
	if hud.graphics_mode!=options.graphics_mode:
		hud.graphics_mode = options.graphics_mode
		governor.set_mode(hud.graphics_mode)
	season_mode = options.season_mode
	weather.configure(season_mode)
	hat.visible = weather.season==1
	apply_quality()
	hud.queue_redraw()
	settings_changed.emit()

func freeze(value: bool) -> void:
	settings.dragging = -1
	if not value:
		task_open = false
		settings.hide()
		guide.hide()
	governor.reset()
	hud.paused = value
	rpg.modal.visible = not value
	rpg.bar.visible = not value
	battle.visible = not value
	if mission_view:
		mission_view.panel.visible = not value
		if not value:
			mission_view.task_card.visible = false
		else:
			mission_view.task_card.visible = task_open
	if music:
		music.ducked = value
	pilot.cancel()
	hud.stick.modulate.a = 0.0
	hud.thumb.modulate.a = 0.0
	hud.target.modulate.a = 0.0
	hud.hit_banner.modulate.a = 0.0
	hud.elapsed = Time.get_ticks_usec()
	hud.frames = 0
	hud.queue_redraw()

func request_exit() -> void:
	if menu_requested.has_connections():
		menu_requested.emit()
	elif exit_requested.has_connections():
		exit_requested.emit()
	else:
		get_tree().quit()

func back() -> void:
	if settings.visible:
		settings.close()
	elif guide.visible:
		guide.hide()
	elif task_open:
		close_task()
	elif hud.paused:
		freeze(false)
	else:
		freeze(true)

func _notification(what: int) -> void:
	if not is_node_ready() or ended:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pilot.cancel()
		freeze(true)
		settings_changed.emit()

func open_task() -> void:
	if not mission_view or not sim.mission or task_open:
		return
	task_open = true
	freeze(true)

func close_task() -> void:
	if not task_open:
		return
	task_open = false
	if mission_view:
		mission_view.task_card.visible = false
	freeze(false)

func touch(index: int, pos: Vector2, down: bool) -> void:
	if task_open:
		if down and mission_view.task_button_rect().has_point(pos):
			sound.cue(ArenaPowers.Sound.UI)
			close_task()
		return
	if settings.visible:
		if down:
			settings.press((pos-settings.origin)/settings.factor,index)
		else:
			settings.release(index)
	elif not down:
		pilot.release(index)
	elif sim.deck.active and not hud.paused:
		if sim.deck.pick(rpg.selection(pos),sim.tick):
			rpg.modal.modulate.a = 0
			pilot.cancel()
			sound.cue(ArenaPowers.Sound.UI)
			offer_perks()
	elif mission_view and not hud.paused and mission_view.task_hit.has_point(pos):
		sound.cue(ArenaPowers.Sound.UI)
		open_task()
	elif hud.paused:
		if guide.visible:
			if guide.guide_press((pos-guide.origin)/guide.factor,sound):
				guide.hide()
			return
		elif hud.help_box.has_point(pos):
			guide.open()
		elif hud.settings_box.has_point(pos):
			settings.open(options,music,sound)
		elif hud.exit_box.has_point(pos):
			request_exit()
		elif hud.resume_box.has_point(pos):
			freeze(false)
		else:
			return
		sound.cue(ArenaPowers.Sound.UI)
	elif pilot.press(index,pos):
		sound.cue(ArenaPowers.Sound.UI)
		freeze(true)

func _input(event: InputEvent) -> void:
	if settings.visible and not event is InputEventKey:
		settings.handle(event)
		return
	if sim.deck.active and not hud.paused and not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		return
	if event is InputEventScreenTouch:
		touch(event.index,event.position,event.pressed and not event.canceled)
	elif event is InputEventScreenDrag and not hud.paused:
		pilot.drag(event.index,event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not hud.paused:
			pilot.mega_pressed = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touch(MOUSE,event.position,event.pressed)
	elif event is InputEventMouseMotion and not hud.paused:
		if pilot.steer_id == MOUSE:
			pilot.drag(MOUSE,event.position)
		elif pilot.steer_id == -1 and (event.position-pilot.center).length_squared() > 36.0:
			pilot.course = (event.position - pilot.center).normalized()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			back()
		elif event.keycode == KEY_P and not guide.visible and not settings.visible:
			freeze(not hud.paused)
		elif event.physical_keycode == KEY_E and not hud.paused:
			pilot.mega_pressed = true
		elif event.keycode == KEY_TAB and not hud.paused:
			options.tap = not pilot.tap
			apply_settings()

func offer_perks() -> void:
	if choices_enabled and (not sim.mission or sim.mission.phase<Mission.Phase.BURST) and sim.deck.offer(sim.trails[0].level,sim.rng):
		pilot.cancel()
		rpg.show_offer(sim.deck)

func kick_camera() -> void:
	camera.offset = Vector2.from_angle((sim.tick-hitstop)*2.48)*40*shake
	shake = maxf(0,shake-Simulation.DT)
	camera.zoom = Vector2.ONE*(zoom_level+zoom_punch)

func _physics_process(_dt: float) -> void:
	if hud.paused or ended:
		return
	zoom_punch = move_toward(zoom_punch,0.0,0.008)
	if hitstop>0:
		hitstop -= 1
		kick_camera()
		return
	if sim.deck.active:
		sim.deck.guard_ticks = maxi(0,sim.deck.guard_ticks-1)
		return
	keys.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	keys.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if not keys.is_zero_approx():
		pilot.course = keys.normalized()
	pilot.marker = maxf(0,pilot.marker - Simulation.DT)
	sim.cam_center = camera.position
	sim.cam_half = half_view()
	sim.step(pilot.course,pilot.boost_id != -1 or Input.is_physical_key_pressed(KEY_SPACE),pilot.mega_pressed)
	if tournament_mode and sim.tournament_phase!=last_tournament_phase:
		last_tournament_phase = sim.tournament_phase
		if sim.tournament_phase==Simulation.TournamentPhase.FINAL and music:
			music.select(MusicRack.Track.BOSS)
	hitstop = sim.hitstop_req
	zoom_punch = maxf(zoom_punch,sim.zoom_punch_req)
	shake = maxf(shake,sim.shake_req)
	if sim.mission and sim.mission.impact_ticks==90:
		shake = 0.25
	kick_camera()
	pilot.mega_pressed = false
	tutorial_update()
	if sim.tail_vibe:
		sound.vibe(100)
	elif sim.impact:
		sound.hit()
	if sim.sound_mask:
		# The persistent menu rack plays victory after this arena leaves the tree.
		var mask: int = sim.sound_mask
		if finished.has_connections() and sim.mission and sim.mission.stage==0:
			mask &= ~(1<<ArenaPowers.Sound.WIN)
		var drive_pitch: float = clampf(0.98 + (sim.overdrive - 1) * 0.05, 0.98, 1.22)
		sound.consume(mask,sim.combo,drive_pitch)
	if sim.hurt_vibe:
		sound.vibe(140)
	if sim.mission and sim.mission.phase==Mission.Phase.BURST and sim.mission.final_ticks==84:
		sound.vibe(170)
	if sim.tournament_won and finished.has_connections():
		ended = true
		finished.emit(true)
		return
	if not sim.mission and sim.crashes and finished.has_connections():
		ended = true
		finished.emit(false)
		return
	if sim.mission:
		var phase: int = sim.mission.phase
		if music:
			music.ducked = phase==Mission.Phase.SIREN
			if phase==Mission.Phase.FIGHT:
				music.battle(sector if stage>=4 else 0,true)
		if phase>=Mission.Phase.WON:
			ended = true
			finished.emit(phase==Mission.Phase.WON)
			return
	offer_perks()
	sync_crystals()
	var player: Trail = sim.trails[0]
	var goal: Vector2 = player.body[0]
	if sim.mission and sim.mission.phase==Mission.Phase.BURST:
		var boss := sim.mission
		var part := mini(boss.boss_trail.count,floori((84-boss.final_ticks)*boss.boss_trail.count/82.0))
		goal = boss.boss.lerp(boss.boss_trail.body[part],0.30)
		zoom_level = lerpf(zoom_level,0.52,0.14)
		camera.zoom = Vector2.ONE*(zoom_level+zoom_punch)
		camera.position = camera.position.lerp(goal,0.30)
		return
	if goal.distance_squared_to(camera.position) > 400000.0:
		camera.position = goal
	camera.position = camera.position.lerp(goal,0.22)
	zoom_level = lerpf(zoom_level,0.55 if sim.modules[ArenaPowers.Module.VORTEX] else clampf(1.0 - (player.count-15)*0.004,0.68,1.0),0.045)
	camera.zoom = Vector2.ONE*(zoom_level+zoom_punch)

func apply_quality() -> void:
	dust.modulate.a = governor.quality
	sim.spark_budget(64 if governor.quality==0 else Simulation.SPARKS)
	rpg.high = governor.quality==1
	weather.advance(0,rpg.high)

func _process(_dt: float) -> void:
	if not hud.paused:
		if not sim.deck.active:
			var previous := governor.quality
			governor.frame(_dt)
			if previous!=governor.quality:
				apply_quality()
			weather.advance(_dt,rpg.high)
		paint(_dt)
		hud.refresh(sim)
		battle.refresh(sim,camera.position,zoom_level)

func sync_field(field: LootField, mesh: MultiMesh, type: int) -> void:
	for j: int in field.pending:
		var row: int = field.updates[j]
		field.queued[row] = 0
		if row >= field.count:
			continue
		var id: int = field.row_id[row]
		var kind: int = field.kind[id]
		var size: float = 1.0
		var tint := Color.WHITE
		if type==0:
			tint = PALETTE[id%PALETTE.size()]
			if kind:
				size = 1.57
				tint = tint.lightened(0.35)
			RenderingServer.multimesh_instance_set_custom_data(mesh.get_rid(),row,Color((id%4)/3.0,0,0,1))
		elif type==1:
			size = 1.5 if kind==3 else 1.0
		else:
			tint = ArenaPowers.COLORS[kind]
			RenderingServer.multimesh_instance_set_custom_data(mesh.get_rid(),row,Color(kind/3.0,0,0,1))
		RenderingServer.multimesh_instance_set_color(mesh.get_rid(),row,tint)
		RenderingServer.multimesh_instance_set_transform_2d(mesh.get_rid(),row,Transform2D(0.0,Vector2.ONE*size,0.0,field.grid.point[id]))
	field.pending = 0
	# Change only GPU rows and active length, without Resource.changed redraws.
	if field.count != field.last_drawn:
		RenderingServer.multimesh_set_visible_instances(mesh.get_rid(),field.count)
		field.last_drawn = field.count

func sync_crystals() -> void:
	sync_field(sim.crystal,crystals,0)
	sync_field(sim.coins,token_mesh,1)
	sync_field(sim.capsules,capsule_mesh,2)

func half_view() -> Vector2:
	return get_viewport_rect().size * 0.5 / zoom_level + Vector2(96,96)

func paint(dt: float = 0.0) -> void:
	var bounds: Vector2 = half_view()
	var nh: int = 0
	var n: int = 0
	var player: Trail = sim.trails[0]
	for i: int in 4:
		walls[i].scale.y = sim.edge
		rims[i].position = walls[i].position+Vector2.DOWN.rotated(walls[i].rotation)*sim.edge
		rims[i].modulate.a = (0.76+0.24*sin(sim.tick*0.2)) if sim.edge>32 else 0
	dust.position = (camera.position-Simulation.CENTER)*0.27
	effects.paint(sim,zoom_level,dt)
	rpg.paint(sim)
	if mission_view:
		mission_view.paint(sim,sim.mission,hud.safe,hud.radar,zoom_level)
	var giant: bool = sim.mega_ticks>0
	face.scale = Vector2.ONE*player.girth*(0.89 if giant else 0.53)
	face.position = player.body[0]
	face.rotation = player.angle
	if hat.visible:
		hat.position = face.position+Vector2(-2,-30)*player.girth*(1.55 if giant else 1.0)
		hat.scale = face.scale*0.9
		hat.rotation = -0.22+0.12*sin(player.angle)
	face.modulate = Color.WHITE
	face.modulate.a = 0.56 + 0.44 * absf(sin(sim.tick*0.15)) if player.grace > 0 else 1.0
	for i: int in range(1, sim.actors):
		if sim.eliminated[i]:
			continue
		var s: Trail = sim.trails[i]
		var color: Color = Color("ff672d") if s.burn and sim.tick%12<7 else (Color("ffd84f") if i==sim.arena_champion else FOES[i % FOES.size()])
		var d: Vector2 = (s.body[0]-camera.position).abs()
		if d.x <= bounds.x and d.y <= bounds.y:
			RenderingServer.multimesh_instance_set_transform_2d(heads.get_rid(),nh,Transform2D(s.angle,Vector2.ONE*s.girth,0.0,s.body[0]))
			RenderingServer.multimesh_instance_set_color(heads.get_rid(),nh,color)
			nh += 1
		for j: int in range(s.count-1,0,-1):
			var pos: Vector2 = s.body[j]
			if absf(pos.x-camera.position.x) > bounds.x or absf(pos.y-camera.position.y) > bounds.y:
				continue
			var heading: float = (s.body[j-1]-pos).angle()
			RenderingServer.multimesh_instance_set_transform_2d(scales.get_rid(),n,Transform2D(heading,Vector2.ONE*s.girth,0,pos))
			RenderingServer.multimesh_instance_set_color(scales.get_rid(),n,color)
			n += 1
	RenderingServer.multimesh_set_visible_instances(heads.get_rid(),nh)
	RenderingServer.multimesh_set_visible_instances(scales.get_rid(),n)
	n = 0
	for j: int in range(player.count-1,0,-1):
		var angle: float = (player.body[j-1]-player.body[j]).angle()
		var scale_factor: float = player.girth*minf(1.0,0.43+(player.count-j)*0.095)
		RenderingServer.multimesh_instance_set_color(plates.get_rid(),n,Color.WHITE)
		RenderingServer.multimesh_instance_set_transform_2d(plates.get_rid(),n,Transform2D(angle,Vector2.ONE*scale_factor*(1.58 if giant else 1.0),0.0,player.body[j]))
		n += 1
	RenderingServer.multimesh_set_visible_instances(plates.get_rid(),n)
	n = 0
	for k: int in Simulation.SPARKS:
		if sim.sparks.used[k]:
			RenderingServer.multimesh_instance_set_transform_2d(sparks.get_rid(),n,Transform2D(sim.ttl[k]*9.0,sim.spark_pos[k]))
			RenderingServer.multimesh_instance_set_color(sparks.get_rid(),n,Color(1.0,0.43,0.06,sim.ttl[k]*3.0) if sim.fire[k]==1 else (Color(1.0,0.86,0.16,sim.ttl[k]*3.0) if sim.fire[k]==2 else Color(sim.spark_dye.r,sim.spark_dye.g,sim.spark_dye.b,sim.ttl[k]*3.0)))
			n += 1
	RenderingServer.multimesh_set_visible_instances(sparks.get_rid(),n)
