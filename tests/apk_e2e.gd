extends SceneTree
# Сквозная проверка v2.6.0 на скомпилированных ресурсах подписанного APK.
# Драйвер не входит в APK: он копируется во временный распакованный проект
# и обращается к res://src/*.gdc через remap-файлы APK. Один и тот же драйвер
# проверяет оба профиля: github (встроенная проверка обновлений) и rustore.

const EXPECTED := 184

var passed := 0
var failed := 0
var destination: PackedScene = null
var expected_debug := true

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
		passed += 1
	else:
		push_error("FAIL " + label)
		failed += 1

# Real input handlers on compiled screens: local layout coordinates become window pixels.
func e2e_click(host: Node2D, local: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = host.origin+local*host.factor
	host._input(event)

func e2e_cancel_action(host: Node2D) -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	event.strength = 1.0
	host._input(event)

func e2e_cancel_escape(host: Node2D) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	host._input(event)

func e2e_android_back(host: Node2D) -> void:
	host.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

func clean_folder(folder: String) -> void:
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var p: String = ProjectSettings.globalize_path(folder.path_join(name))
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

func finish_battle(a: Node2D, limit: int = 600) -> bool:
	var guard := 0
	while not a.ended and guard < limit:
		a._physics_process(Simulation.DT)
		guard += 1
	return a.ended

func stage0(a: Node2D) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	hero.mass = Trail.THRESHOLD[5]
	m.lives = 4
	sim.kills = maxi(sim.kills, 15)
	sim.tail_cuts = maxi(sim.tail_cuts, 15)
	m.hurt = false
	m.update(sim)
	a._physics_process(Simulation.DT)
	return m.phase == Mission.Phase.WON and a.ended

func convoy_stage(a: Node2D) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	m.lives = 4
	var guard := 0
	while m.convoy_left > 0 and guard < 5000:
		for c: int in m.convoy_total:
			if m.convoy_alive[c]:
				hero.body[0] = m.boss_trail.body[6 + c * 4]
				break
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	return m.phase == Mission.Phase.WON and m.convoy_left == 0 and guard < 5000

func ring_stage(a: Node2D, i: int) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	var center: Vector2 = ArenaPowers.CENTER
	var goal: int = Mission.RING_GOALS[i]
	var partial_ok := false
	var captures := 0
	var guard := 0
	while sim.encircles < goal and guard < 12:
		var bot: Trail = sim.trails[1]
		bot.reset(center, 0.0, 12)
		bot.grace = 0.0
		hero.mass = Trail.THRESHOLD[5]
		hero.count = 44
		hero.body[0] = center + Vector2.RIGHT * 700
		for k: int in 54:
			hero.body[k + 1] = center + Vector2.from_angle(deg_to_rad(5.0 * k)) * lerpf(450.0, 620.0, k / 53.0)
		sim.capture(bot)
		partial_ok = bot.trapped and not bot.hit and bot.trap_ratio > 0.67 and bot.trap_ratio < 0.70
		var before: int = sim.encircles
		hero.count = 55
		sim.hulls.clear()
		sim.resolve()
		if sim.encircles > before:
			captures += 1
		else:
			break
		guard += 1
	hero.count = 15
	m.lives = 4
	m.update(sim)
	a._physics_process(Simulation.DT)
	return partial_ok and captures >= goal and sim.encircles >= goal and m.phase == Mission.Phase.WON

func escort_stage(a: Node2D, i: int) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	m.lives = 4
	var goal: int = Mission.ESCORT_GOALS[i]
	var saw_egg := false
	var saw_baby := false
	var guard := 0
	while m.escort_done < goal and guard < 9000:
		if m.escort_waiting:
			hero.body[0] = m.escort_pos
		elif m.escort_carrying:
			saw_baby = true
			hero.body[0] = m.portal_pos
		elif sim.event == ArenaPowers.Event.EGG:
			saw_egg = true
			hero.body[0] = sim.event_pos
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	return saw_egg and saw_baby and m.escort_done >= goal and m.phase == Mission.Phase.WON

func guard_stage(a: Node2D, i: int) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	m.lives = 4
	hero.mass = Trail.THRESHOLD[5]
	sim.score = m.required
	hero.grace = 3.0
	var guard := 0
	while m.phase == Mission.Phase.GATHER and guard < 30:
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	var siren_ok: bool = m.phase == Mission.Phase.SIREN and m.siren == 120 and (sim.sound_mask & (1 << ArenaPowers.Sound.GLITCH)) != 0
	guard = 0
	while m.phase == Mission.Phase.SIREN and guard < 220:
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	var entry_ok: bool = m.phase == Mission.Phase.FIGHT and m.boss_trail.count == 18 and m.armor == Mission.GUARD_ARMOR[i]
	var insert_ok := false
	guard = 0
	while m.phase == Mission.Phase.FIGHT and m.fight_ticks < 360 and guard < 900:
		hero.grace = 3.0
		m.immunity = 2
		a._physics_process(Simulation.DT)
		guard += 1
		if sim.glitch_ticks > 0:
			insert_ok = sim.glitch_ticks == 42 and sim.courier_ticks == 720 and sim.radio.active == RadioFeed.Cue.COURIER and (sim.sound_mask & (1 << ArenaPowers.Sound.GLITCH)) != 0
	if m.phase != Mission.Phase.FIGHT or m.fight_ticks < 360:
		print("DBG guard early i=", i, " phase=", m.phase, " fight_ticks=", m.fight_ticks, " armor=", m.armor, " siren_ok=", siren_ok, " entry_ok=", entry_ok)
		return false
	var money: int = sim.battle_money
	var courier_before: int = sim.courier_ticks
	hero.body[0] = sim.courier_pos
	hero.grace = 3.0
	a._physics_process(Simulation.DT)
	var intercept_ok: bool = courier_before > 0 and sim.courier_ticks == 0 and sim.battle_money >= money + 25
	m.immunity = 0
	m.armor = 1
	var killed: bool = m.damage(sim, Mission.RAM) and m.phase == Mission.Phase.BURST and m.final_ticks == 84
	finish_battle(a, 160)
	var result: bool = siren_ok and entry_ok and insert_ok and intercept_ok and killed and a.ended and m.phase == Mission.Phase.WON
	if not result:
		print("DBG guard fail i=", i, " siren_ok=", siren_ok, " entry_ok=", entry_ok, " insert_ok=", insert_ok, " intercept_ok=", intercept_ok, " killed=", killed, " ended=", a.ended, " phase=", m.phase, " courier=", sim.courier_ticks, " glitch=", sim.glitch_ticks)
	return result

func boss_stage(a: Node2D, i: int) -> bool:
	var sim: Simulation = a.sim
	var m: Mission = sim.mission
	var hero: Trail = sim.trails[0]
	m.lives = 4
	hero.mass = Trail.THRESHOLD[5]
	sim.score = m.required
	hero.grace = 3.0
	var guard := 0
	while m.phase == Mission.Phase.GATHER and guard < 30:
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	guard = 0
	while m.phase == Mission.Phase.SIREN and guard < 220:
		hero.grace = 3.0
		a._physics_process(Simulation.DT)
		guard += 1
	var entry_ok: bool = m.phase == Mission.Phase.FIGHT and m.boss_trail.count == 24 + i * 3 and m.armor == Mission.ARMOR[i]
	if not entry_ok:
		return false
	m.immunity = 0
	m.armor = floori(m.start_armor / 2.0)
	var hit_ok: bool = m.damage(sim, Mission.RAM) and m.rage and m.shrink_ticks == 150 and m.speed_factor > 1.0
	guard = 0
	while guard < 900 and m.phase == Mission.Phase.FIGHT and (m.shrink_ticks > 0 or absf(sim.edge - (ArenaPowers.EDGE + Mission.SHRINK)) >= 0.05):
		hero.grace = 3.0
		m.immunity = 9999
		a._physics_process(Simulation.DT)
		guard += 1
	var shrunk: bool = absf(sim.edge - (ArenaPowers.EDGE + Mission.SHRINK)) < 0.05
	m.immunity = 0
	m.armor = 1
	var killed: bool = m.damage(sim, Mission.RAM) and m.phase == Mission.Phase.BURST and m.final_ticks == 84
	finish_battle(a, 160)
	var result: bool = hit_ok and shrunk and killed and a.ended and m.phase == Mission.Phase.WON and absf(sim.edge - ArenaPowers.EDGE) < 0.05
	if not result:
		print("DBG boss fail i=", i, " hit=", hit_ok, " shrunk=", shrunk, " killed=", killed, " ended=", a.ended, " phase=", m.phase, " edge=", sim.edge, " shrink=", m.shrink_ticks, " armor=", m.armor, " lives=", m.lives, " rage=", m.rage, " speed=", m.speed_factor)
	return result

func v220_markers(hub: BaseHub, menu: Node2D) -> bool:
	var ok: bool = hub.BUBBLE.size == Vector2(336,76) and hub.BUBBLE.position == Vector2(524,514)
	ok = ok and hub.bubble_clear(hub.BUBBLE) and not hub.BUBBLE.intersects(hub.OVEN) and not hub.BUBBLE.intersects(hub.TABLE) and not hub.BUBBLE.intersects(menu.CAMPAIGN) and not hub.BUBBLE.intersects(menu.FREE)
	for i: int in 15:
		var box: Rect2 = hub.marker_rect(i)
		var grown := box.grow(4.0)
		ok = ok and box.size == hub.CHIP and box.has_point(hub.TASKS[i].point)
		ok = ok and grown.position.x >= 0.0 and grown.end.x <= 1280.0 and grown.position.y >= 128.0 and grown.end.y < 611.0
		ok = ok and not grown.intersects(menu.CAMPAIGN) and not grown.intersects(menu.FREE) and not grown.intersects(menu.HANGAR) and not grown.intersects(menu.BASE)
		for t: int in 4:
			ok = ok and not grown.intersects(menu.TOP[t])
	return ok

func help_badge_ok(a: Node2D) -> bool:
	var mv: MissionView = a.mission_view
	var box: Rect2 = mv.HELP_BOX
	var font: Font = ThemeDB.fallback_font
	var number_rect := Rect2(Vector2(196,108), Vector2(font.get_string_size("1-1", HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x,30))
	var biome_rect := Rect2(Vector2(196,139), Vector2(font.get_string_size(mv.biome_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x,16))
	var clear: bool = box.size == Vector2(28,28) and mv.GOALS_PANEL.encloses(box) and box.position.x >= number_rect.end.x + 8.0 and box.position.x >= biome_rect.end.x + 8.0 and not box.intersects(number_rect) and not box.intersects(biome_rect) and not number_rect.intersects(biome_rect)
	for i: int in mv.lives.size():
		var heart := Rect2(mv.lives[i].position - Vector2(16,16), Vector2(32,32))
		clear = clear and mv.lives[i].position == Vector2(36.0 + 34.0*i,136.0) and heart.end.x <= 188.001 and not box.intersects(heart) and not heart.intersects(number_rect) and not heart.intersects(biome_rect)
	for j: int in 2:
		var tick_pos: Vector2 = mv.goals[j].position + mv.ticks[j].position
		var tick := Rect2(tick_pos, font.get_string_size(mv.ticks[j].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 29))
		var row := Rect2(mv.goals[j].position, Vector2(255,50))
		clear = clear and not box.intersects(tick) and not box.intersects(row)
	return clear and mv.help_frame is MissionView.HelpBadge and mv.help_frame.box == box and MissionView.HelpBadge.RADIUS == 14.0

func v220_joystick() -> bool:
	var p := PilotInput.new()
	p.layout(Rect2(0,0,1280,720),Vector2(640,360))
	p.press(1,Vector2(100,300))
	p.drag(1,Vector2(100,200))
	var before := p.steer_id == 1 and p.course == Vector2.UP
	p.cancel()
	p.drag(1,Vector2(140,300))
	var recapture := p.steer_id == 1 and p.anchor == Vector2(140,300) and p.course == Vector2.UP
	p.drag(1,Vector2(140,240))
	var steers := p.course == Vector2.UP
	p.cancel()
	p.course = Vector2.RIGHT
	p.drag(2,Vector2(900,300))
	var right_ignored := p.steer_id == PilotInput.NONE and p.course == Vector2.RIGHT
	p.drag(2,p.boost)
	p.drag(2,p.mega)
	p.drag(2,p.pause)
	var buttons_ignored := p.steer_id == PilotInput.NONE
	p.press(3,p.boost)
	p.drag(3,Vector2(200,300))
	var boost_ignored := p.boost_id == 3 and p.steer_id == PilotInput.NONE
	p.release(3)
	p.tap = true
	p.drag(4,Vector2(900,300))
	var tap_ok := p.steer_id == 4 and p.anchor == p.center and p.course == (Vector2(900,300)-p.center).normalized()
	p.cancel()
	p.tap = false
	p.press(5,Vector2(80,300))
	p.press(6,Vector2(120,250))
	var steal_ok := p.steer_id == 5
	return before and recapture and steers and right_ignored and buttons_ignored and boost_ignored and tap_ok and steal_ok

func v220_mechanics() -> void:
	var s := Simulation.new(202,0,0,0)
	var a: Trail = s.trails[0]
	var k: int = s.obs_count - 1
	var p: Vector2 = s.obs_pos[k]
	a.grace = 0.0
	a.body[0] = p
	s.boosting = true
	s.collide_obstacle(a, true)
	check(not s.obs_alive[k] and s.obs_cd[k] == 1800 and s.crystal.count == 7 and s.coins.count == 47 and s.mega_charge == 6 and s.hitstop_req == 2 and (s.sound_mask & (1 << ArenaPowers.Sound.SHATTER)) != 0, "barrier crystal shatters with SHATTER and loot")
	for i: int in 1800:
		s.restore_barriers()
	var held: bool = not s.obs_alive[k] and not s.obs_cd[k]
	a.body[0] = Simulation.CENTER
	s.restore_barriers()
	check(held and s.obs_alive[k], "barrier holds while the head is near and returns after clearance")
	s.boosting = false
	p = s.obs_pos[0]
	a.body[0] = p + Vector2.RIGHT*60
	a.angle = PI/2
	s.collide_obstacle(a, true)
	var slide_ok: bool = not a.hit and absf(cos(a.angle)) < 0.1
	a.grace = 0.0
	a.body[0] = p
	s.collide_obstacle(a, true)
	s.resolve()
	check(slide_ok and s.last_cause == "Удар о преграду" and s.mission.lives == 3, "solid barrier slides glancing hit and deals OBSTACLE damage head-on")

	s = Simulation.new(12,0)
	s.actors = 2
	a = s.trails[0]
	var b: Trail = s.trails[1]
	p = Simulation.CENTER
	a.mass = Trail.THRESHOLD[5]
	a.grace = 0.0
	b.reset(p,0,15)
	b.mass = Trail.THRESHOLD[2]
	b.enemy_class = Trail.EnemyClass.SHIELDED
	b.grace = 0.0
	s.rebuild_hulls()
	s.resolve()
	var shield_ok: bool = not s.kills and not s.crashes and s.rebound and (s.sound_mask & (1 << ArenaPowers.Sound.SHATTER)) != 0
	s.hulls.clear()
	s.hulls.insert(Trail.CAP+9, p)
	s.resolve()
	check(shield_ok and s.tail_cuts == 1, "shield-bearer blocks the front and exposes a rear cut")
	b.enemy_class = Trail.EnemyClass.MINER
	b.mine_cd = 0
	b.tail_grace = 0.0
	b.escape_ticks = 0
	s.lay_mine(b)
	check(s.enemy_mines.pool.available == 11 and b.mine_cd == 270 and s.enemy_mines.left[0] == 420, "miner lays a pooled mine")
	s.enemy_mines.xy[0] = p
	s.mega_ticks = 10
	s.mega_charge = 0
	s.tick_mines()
	check(s.enemy_mines.pool.available == 12 and s.mega_charge == 4 and not a.hit, "mega charge clears an enemy mine")
	s.mega_ticks = 0
	s.enemy_mines.add(p,Vector2.ZERO,420)
	s.tick_mines()
	s.hulls.clear()
	s.resolve()
	check(s.last_cause == "Подрыв на мине", "enemy mine death reports MINE")

	s = Simulation.new(99,0,2,2)
	s.actors = 2
	a = s.trails[0]
	b = s.trails[1]
	b.grace = 0.0
	b.mass = 500
	var scout_class: bool = b.enemy_class == Trail.EnemyClass.SCOUT and b.level == 2
	b.trapped = true
	var origin := b.body[0]
	s.step(Vector2.RIGHT,false)
	scout_class = scout_class and absf(b.body[0].distance_to(origin)-s.bot_speed(1)*Simulation.DT*0.38) < 0.01
	b.reset(p,0,12)
	b.enemy_class = Trail.EnemyClass.SCOUT
	b.grace = 0.0
	a.mass = Trail.THRESHOLD[5]
	for j: int in 49:
		a.body[j] = p + Vector2.from_angle(deg_to_rad(j*5.0))*680
	a.count = 30
	s.capture(b)
	check(scout_class and b.trapped and not b.hit and b.trap_ratio < 0.01, "scout panics in the 145-degree ice net")
	a.count = 49
	s.hulls.clear()
	s.resolve()
	check(s.encircles == 1 and s.crystal.count == 36 and s.battle_money == 6 and s.mega_charge == 38, "240-degree scout ring pays triple loot")

	s = Simulation.new(120,0,4,0)
	var m: Mission = s.mission
	a = s.trails[0]
	a.grace = 0.0
	for i: int in 150:
		m.update(s)
	check(m.turret_count == 3 and m.turret_state[0] == 2 and m.turret_timer[0] == 55, "laser turret aims for 150 ticks")
	for i: int in 20:
		m.update(s)
	var locked: float = m.turret_angle[0]
	a.body[0] = p + Vector2.DOWN*200
	for i: int in 35:
		m.update(s)
	check(m.turret_angle[0] == locked and m.turret_state[0] == 3 and m.turret_timer[0] == 28 and (s.sound_mask & (1 << ArenaPowers.Sound.LASER)) != 0 and not a.hit, "turret telegraph locks aim and fires LASER")
	a.body[0] = m.turret_pos[0] + Vector2.LEFT*300
	m.update(s)
	s.resolve()
	check(s.last_cause == "Лазер турели", "laser hit reports LASER cause")
	s.mega_ticks = 5
	a.body[0] = m.turret_pos[0]
	m.update(s)
	m.update(s)
	check(not m.turret_state[0] and s.battle_money == 15 and s.mega_charge == 15 and s.hitstop_req == 3, "mega destroys the turret once")

func persisted_path(folder: String) -> String:
	return folder.path_join("save_v2.json")

func run() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var folder := "user://apk_e2e"
	clean_folder(folder)
	var compiled_version: bool = str(ProjectSettings.get_setting("application/config/version")) == "2.6.0" and preload("res://src/update_manager.gd").CODE == 21 and preload("res://src/update_manager.gd").VERSION == "2.6.0" and str(ProjectSettings.get_setting("release/donate_url")) == "https://mamazanuda.ru/dino-snake/"
	check(compiled_version, "compiled version 2.6.0 build 21 and live donate URL")
	var compiled_sfx_ok: bool = SoundRack.CUES.size() == 27
	for stream: AudioStream in SoundRack.CUES:
		compiled_sfx_ok = compiled_sfx_ok and stream != null and stream.get_length() > 0.05
	compiled_sfx_ok = compiled_sfx_ok and SoundRack.CUES[ArenaPowers.Sound.FANFARE].resource_path.ends_with("fanfare.wav") and SoundRack.CUES[ArenaPowers.Sound.BOSS_WARN].get_length() > 0.8 and SoundRack.CUES[ArenaPowers.Sound.ROAR].resource_path.ends_with("roar.wav") and SoundRack.CUES[ArenaPowers.Sound.SPLASH].resource_path.ends_with("splash.wav") and SoundRack.CUES[ArenaPowers.Sound.MUNCH].resource_path.ends_with("munch.wav")
	check(compiled_sfx_ok, "all 27 SFX compiled and packed, including the v2.9.2 nature cues roar, splash and munch")
	var rack := MusicRack.new()
	root.add_child(rack)
	await process_frame
	var compiled_music: bool = rack.voices.size() == 15 and rack.TRACK_PATHS.size() == 15 and rack.ONE_SHOT.size() == 5 and rack.loaded_count() == 0
	for idx: int in rack.TRACK_PATHS.size():
		var stream: AudioStreamOggVorbis = rack.track_stream(idx)
		compiled_music = compiled_music and stream != null and stream.get_length() > 1.0 and stream.loop == (idx not in MusicRack.ONE_SHOT)
	compiled_music = compiled_music and rack.loaded_count() == 15
	rack.free()
	check(compiled_music, "all 15 OGG tracks compiled lazily, including five non-looping one-shot jingles and the hub theme")
	check(FileAccess.file_exists("res://src/mission.gdc") and not FileAccess.file_exists("res://src/mission.gd") and FileAccess.file_exists("res://arena.tscn.remap"), "running compiled APK resources")
	var channel := str(ProjectSettings.get_setting("release/store_channel", ""))
	var compiled_manifest := str(ProjectSettings.get_setting("release/manifest_url", ""))
	var compiled_fallback := str(ProjectSettings.get_setting("release/fallback_manifest_url", ""))
	var manifest_ok: bool = channel in ["github", "rustore"] and compiled_manifest == "https://mamazanuda.ru/dino-snake/version.json" and compiled_fallback == "https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json"
	check(manifest_ok and Engine.max_fps == 60 and ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "compiled %s profile embeds the fast RF primary manifest and the GitHub fallback mirror, 60 fps and GL Compatibility" % channel)

	var intro: Node2D = load("res://splash.tscn").instantiate()
	intro.loaded.connect(func(scene: PackedScene): destination = scene)
	root.add_child(intro)
	intro.finish()
	check(not intro.done and intro.logo.texture.resource_path.ends_with("app_emblem.webp"), "splash waits for warm resources")
	var x: float = intro.ticker.position.x
	for j: int in 6:
		await process_frame
	intro._process(0.35)
	check(intro.ring.rotation > 0 and intro.ticker.position.x < x and intro.ticker.text.contains(preload("res://src/author.gd").UPPER) and intro.bar.scale.x > 0 and intro.bar.scale.x < 1, "splash spinner, ticker and progress")
	intro.fast = true
	intro._process(0.01)
	check(intro.bar.scale.x == 1 and destination == preload("res://menu.tscn"), "splash completes to main menu")
	intro.free()

	var menu: Node2D = destination.instantiate()
	menu.save = SaveManager.new(folder)
	root.add_child(menu)
	await process_frame
	check(menu.screen == menu.Screen.PROLOGUE and menu.card == 0 and not menu.save.data.prologue_seen and menu.scene_path.ends_with("scene_01_base_hub.webp") and menu.BOOK.PROLOGUE.size() == 6 and menu.PROLOGUE_BAND == Rect2(0, 542, 1280, 178), "clean profile auto-opens the six-frame prologue on the base panorama")
	check(menu.arena_scene == null and menu.music.loaded_count() == 1 and not menu.base_hub.is_processing(), "compiled lazy startup keeps arena.tscn unloaded, loads only START and stops BaseHub in the prologue")
	check(menu.updater.store_channel == channel and menu.updater.manifest_url == compiled_manifest and menu.updater.fallback_manifest_url == compiled_fallback and menu.updater.request.max_redirects == 4 and menu.updater.request.timeout == 12.0 and menu.updater.RUSTORE_URL == "https://www.rustore.ru/catalog/app/org.dinoquantum.squad", "compiled updater reads store_channel, both manifest mirrors, allows four redirects within 12 s and carries the strict RuStore URL")
	check(BaseHub.WATERFALL_A_TOP == Vector2(140, 169) and BaseHub.WATERFALL_A_BOTTOM == Vector2(140, 232) and BaseHub.WATERFALL_B_TOP == Vector2(243, 179) and BaseHub.WATERFALL_B_BOTTOM == Vector2(243, 208), "compiled BaseHub uses pixel-measured waterfall bounds")
	menu.advance()
	check(menu.card == 1 and menu.scene_path.ends_with("scene_09_prologue_irina.webp"), "prologue frame 2 uses Irina's oven scene")
	menu.advance()
	check(menu.card == 2 and menu.scene_path.ends_with("scene_02_prologue_morning.webp"), "prologue frame 3 uses the morning scene")
	menu.advance()
	check(menu.card == 3 and menu.scene_path.ends_with("scene_10_prologue_alarm.webp") and menu.alarm_flash == 0.0, "prologue frame 4 uses Ekaterina's alarm scene without alarm()")
	menu.advance()
	check(menu.card == 4 and menu.scene_path.ends_with("scene_03_prologue_invasion.webp") and menu.alarm_flash > 0 and menu.comic_shift > 0 and menu.sound.last_cue == ArenaPowers.Sound.SIREN, "prologue frame 5 switches to invasion with alarm, red flash, slide and siren")
	menu.advance()
	check(menu.card == 5 and menu.scene_path.ends_with("scene_04_prologue_launch.webp"), "prologue frame 6 switches to the launch scene")
	menu.press(menu.PROLOGUE_NEXT.get_center())
	await process_frame
	check(menu.screen == menu.Screen.HOME and menu.save.data.prologue_seen and menu.scene_art == null and FileAccess.file_exists(ProjectSettings.globalize_path(folder.path_join("save_v2.json"))), "six prologue frames finish to Home, release art and save")
	check(menu.arena == null and not menu.save.failed and menu.base_hub.speech_left == 0.0 and menu.base_hub.exchange_left == 0.0 and menu.base_hub.speech_index == -1 and menu.base_hub.phrase_pool_size() == 6, "clean Home has hidden speech and only six opening base phrases")
	check(menu.base_hub.visible and menu.base_hub.art != null and menu.base_hub.art.resource_path.ends_with("scene_01_base_hub.webp") and BaseHub.INTRO_PHRASES.size() == 6 and BaseHub.PHRASES.size() == 12 and BaseHub.TASKS.size() == 15, "live base panorama, 6 intro + 12 later phrases and 15 repair tasks")
	check(v220_markers(menu.base_hub, menu), "all 15 task markers stay clear of UI zones on the live base")
	var clean_guide: Dictionary = menu.home_guide_hint()
	check(not clean_guide.is_empty() and clean_guide.rect == menu.CAMPAIGN and clean_guide.text == "Нажми, чтобы начать первый вылет!", "clean Base guide points to the campaign button")
	menu.base_hub._process(20.0)
	check(menu.base_hub.speech_index == -1 and menu.base_hub.speech_left == 0.0, "idle Base never opens the speech plate by itself")
	menu.press(Vector2(120,500))
	var garden_quiet: bool = not menu.base_hub.table_hit(Vector2(120,500)) and menu.base_hub.speech_left == 0.0
	menu.press(menu.base_hub.TABLE.get_center())
	check(garden_quiet and menu.base_hub.speech_left > 0 and menu.base_hub.speech_index >= 0 and menu.sound.last_cue == ArenaPowers.Sound.UI, "garden stays quiet; table tap triggers a live crew phrase")

	menu.press(menu.CAMPAIGN.get_center())
	await process_frame
	check(menu.screen == menu.Screen.MAP and menu.save.data.prologue_seen, "campaign opens the map after the first prologue")
	menu.press(menu.PROLOGUE_BOX.get_center())
	check(menu.screen == menu.Screen.PROLOGUE and menu.card == 0 and menu.scene_path.ends_with("scene_01_base_hub.webp"), "map PROLOGUE button replays the six-frame prologue")
	menu.press(menu.PROLOGUE_SKIP.get_center())
	check(menu.screen == menu.Screen.MAP, "prologue replay skip returns to map")
	menu.back()
	check(menu.screen == menu.Screen.HOME, "map back returns home")

	var season_layout: bool = menu.SEASON_BAND.size.y <= 145.0 and menu.SEASON_BAND.end.y <= 720.0 and menu.SEASON_START.end.y <= 720.0 and menu.SEASON_START.position.y >= menu.SEASON_BAND.position.y
	for z: float in menu.SEASON_ZOOMS:
		season_layout = season_layout and z <= 1.06
	check(season_layout, "season title cards keep zoom <= 1.06 and compact strip <= 145 px")
	var seasons_cards := true
	var help_ok := false
	for idx: int in 30:
		if idx == 22:
			menu.press(menu.TOP[2].get_center())
			await process_frame
			var on_stars: bool = menu.screen == menu.Screen.STARS
			var ready: bool = menu.ready_prize(true, 3) and menu.save.stars() >= 65
			var items_before: int = menu.save.data.inventory.size()
			var gold_before: int = menu.save.data.gold_chests
			menu.press(menu.claim_box(true, 3).get_center())
			var reactor_ok := false
			for item: Variant in menu.save.data.inventory:
				if int(item.id) == 8 and int(item.rarity) == 3:
					reactor_ok = true
			var claim_ok: bool = on_stars and ready and (menu.save.data.claimed_star_chests & (1 << 3)) != 0 and reactor_ok and menu.save.data.inventory.size() == items_before + 1 and menu.save.data.gold_chests == gold_before + 2 and menu.prize
			check(claim_ok, "65-star milestone grants Supernova reactor and two gold keys")
			menu.back()
			menu.back()
			await process_frame
			check(menu.screen == menu.Screen.HOME, "milestone claim returns to home")

		var i: int = floori(idx / 6.0)
		var step: int = idx % 6
		menu.press(menu.CAMPAIGN.get_center())
		menu.press(menu.region(i).get_center())
		if menu.screen == menu.Screen.SEASON_INTRO:
			seasons_cards = seasons_cards and not (menu.save.data.seasons_seen_mask & (1 << i)) and menu.scene_path.ends_with(menu.SCENE_PATHS[menu.SEASON_SCENES[i]].get_file()) and menu.intro_tween != null and is_equal_approx(menu.scene_zoom, menu.SEASON_ZOOMS[i]) and menu.scene_zoom <= 1.06 and menu.SEASON_BAND.size.y <= 145.0
			menu.press(menu.SEASON_START.get_center())
		else:
			seasons_cards = seasons_cards and (menu.save.data.seasons_seen_mask & (1 << i)) != 0
		await process_frame
		var opens: bool = menu.screen == menu.Screen.STAGES and menu.save.open(idx)
		menu.press(menu.slot(step).get_center())
		var brief_ok: bool = menu.screen == menu.Screen.BRIEF and menu.card == 0 and menu.sector == i and menu.stage == step
		for row: Array in menu.STORIES[idx]:
			await process_frame
			brief_ok = brief_ok and menu.screen == menu.Screen.BRIEF and menu.FACES[row[0]].get_width() == 512
			menu.press(menu.NEXT.get_center())
		brief_ok = brief_ok and menu.screen == menu.Screen.TASK and menu.arena == null
		menu.press(menu.NEXT.get_center())
		await process_frame
		var a: Node2D = menu.arena
		var started: bool = a != null and a.sim.mission.number() == idx and a.sim.mission.stage == step and a.sim.mission.sector == i
		a.set_physics_process(false)
		a.choices_enabled = false
		if idx == 0:
			var tut_ok: bool = a.tutorial_enabled and a.tutorial_step == 0 and a.hud.tutorial_labels.size() == 4 and a.hud.tutorial_progress.visible and a.hud.tutorial_box.position.y == a.hud.safe.position.y + 84
			a.sim.score = 5
			a.tutorial_update()
			tut_ok = tut_ok and a.tutorial_step == 1 and not a.hud.tutorial_progress.visible
			a.sim.boosting = true
			a.tutorial_boost_ticks = 14
			a.tutorial_update()
			a.sim.boosting = false
			tut_ok = tut_ok and a.tutorial_step == 2
			a.sim.tail_cuts = 1
			a.tutorial_update()
			tut_ok = tut_ok and a.tutorial_step == 3 and a.sim.mega_charge == 100
			a.sim.activations = 1
			a.tutorial_update()
			tut_ok = tut_ok and a.tutorial_completed and a.tutorial_success_ticks == 150 and a.hud.tutorial_success_label.visible
			check(tut_ok, "compiled APK first 1-1 runs the four-step tutorial with mega refill and success line")
		var m: Mission = a.sim.mission
		m.lives = 4
		var mv: MissionView = a.mission_view
		a._process(0.01)
		if idx == 0:
			help_ok = help_badge_ok(a)
		var live: int = mv.task_goal_values[0].value
		a.touch(2, mv.task_hit.get_center(), true)
		var task_ok: bool = a.task_open and a.hud.paused and mv.task_card.visible and mv.task_goal_values[0].value == live
		var tick_before: int = a.sim.tick
		a._physics_process(Simulation.DT)
		task_ok = task_ok and a.sim.tick == tick_before
		a.touch(2, mv.task_button_rect().get_center(), true)
		task_ok = task_ok and not a.task_open and not a.hud.paused and not mv.task_card.visible
		check(opens and brief_ok and started and task_ok, "stage %d-%d brief, task card and live in-battle goals" % [i + 1, step + 1])

		if idx == 0:
			m.lives = 1
			a.sim.trails[0].grace = 0.0
			a.sim.trails[0].body[0] = Vector2(1, 1)
			a._physics_process(Simulation.DT)
			await process_frame
			await process_frame
			var retry_ok: bool = menu.screen == menu.Screen.RETRY
			menu.press(menu.NEXT.get_center())
			await process_frame
			a = menu.arena
			retry_ok = retry_ok and a != null and a.sim.mission.number() == 0 and a.sim.mission.lives == 4 and a.sim.score == 0 and a.sim.tick < 100
			check(retry_ok, "defeat opens RETRY and restart resets stage 1-1")
			a.set_physics_process(false)
			a.choices_enabled = false
			m = a.sim.mission
			m.lives = 4

		var mech_ok := false
		match step:
			0: mech_ok = stage0(a)
			1: mech_ok = convoy_stage(a)
			2: mech_ok = ring_stage(a, i)
			3: mech_ok = escort_stage(a, i)
			4: mech_ok = guard_stage(a, i)
			_: mech_ok = boss_stage(a, i)
		if not a.ended:
			finish_battle(a, 200)
		await process_frame
		await process_frame
		var expected_screen: int = menu.Screen.FINAL if idx == 29 else menu.Screen.VICTORY
		var won_ok: bool = menu.screen == expected_screen and menu.save.data.stage_stars[idx] == 3
		check(mech_ok and won_ok, "stage %d-%d real mechanics reach victory with three stars" % [i + 1, step + 1])
		if idx == 0:
			check(menu.save.data.welcome_gift_done and menu.save.data.free_chests == 1 and bool(menu.payout.get("welcome_gift", false)), "first 1-1 victory grants exactly one welcome key")
		if idx < 29:
			menu.advance()
			var next_ok := false
			if step == 5:
				next_ok = menu.screen == menu.Screen.SEASON_INTRO and menu.sector == i + 1 and menu.save.data.seasons_seen_mask & (1 << (i + 1)) == 0
				if next_ok:
					menu.press(menu.SEASON_START.get_center())
					next_ok = menu.screen == menu.Screen.STAGES and menu.sector == i + 1 and menu.save.data.seasons_seen_mask & (1 << (i + 1)) != 0
			else:
				next_ok = menu.sector * 6 + menu.stage == idx + 1 and menu.screen == menu.Screen.BRIEF
			check(next_ok, "victory advances to the next season card or stage %d-%d" % [floori((idx + 1) / 6.0) + 1, (idx + 1) % 6 + 1])
			menu.home()
		else:
			var final_scene: bool = menu.screen == menu.Screen.FINAL and menu.scene_path.ends_with("scene_08_finale_tea.webp") and menu.FINAL_BAND.position.y == 560 and menu.music.current == MusicRack.Track.CREDITS
			check(menu.save.stars() == 90 and (menu.save.data.rescued_mask & 31) == 31 and menu.DEFEAT.contains("пироги") and final_scene, "finale: 90 stars, five rescued flags, Leonid line and 16:9 tea scene")
			menu.advance()
			await process_frame
			var c: Node2D = menu.credits
			var credits_all: String = " ".join(PackedStringArray(c.TEXT))
			var credits_ok: bool = c != null and c.TEXT.size() == 14 and c.TEXT[c.TEXT.size() - 1] == "Сделано вместе" and c.TEXT[1].contains(preload("res://src/author.gd").NAME) and credits_all.contains("Спасибо тебе, игрок!") and c.get("balance") == null
			check(credits_ok, "credits show fourteen family blocks, gratitude to players, the author line and final Сделано вместе")
			menu.back()
			await process_frame
			check(menu.screen == menu.Screen.HOME, "credits return to home")
			menu.show_screen(menu.Screen.HELP)
			menu.guide_page = 0
			for g: int in 3:
				menu.press(menu.GUIDE_NEXT.get_center())
			var guide_text := ""
			for g: int in range(12,16):
				for row: String in menu.TIPS[g]:
					guide_text += row.to_lower() + " "
			var guide_ok: bool = menu.guide_page == 3 and menu.GUIDE_TITLES.size() == 4 and menu.TIPS.size() == 16 and guide_text.contains("препятств") and guide_text.contains("кристалл") and guide_text.contains("энергощит") and guide_text.contains("мин") and guide_text.contains("турел") and not guide_text.contains("px")
			check(guide_ok, "help has four pages with the v2.2 battle primer and no px")
			menu.show_screen(menu.Screen.HOME)
			await process_frame

	check(seasons_cards and (menu.save.data.seasons_seen_mask & 31) == 31, "five season title cards shown on first entry with their 16:9 scenes")
	check(help_ok, "goal help badge sits inside the goals panel clear of X-Y, hearts and goals")
	check(v220_joystick(), "held drag recaptures joystick after cancel and rejects unsafe captures")
	v220_mechanics()
	menu.press(menu.CAMPAIGN.get_center())
	menu.press(menu.MODE_TITAN.get_center())
	check(menu.save.data.titan_mode and menu.save.any_titan(), "titan mode switch works on the map")
	menu.press(menu.region(0).get_center())
	await process_frame
	check(menu.screen == menu.Screen.STAGES and menu.titan_here(), "titan stages open from the season map")
	menu.press(menu.slot(0).get_center())
	check(menu.screen == menu.Screen.BRIEF and menu.scene_path.ends_with("scene_04_prologue_launch.webp"), "titan briefing keeps the season backdrop")
	menu.press(menu.SKIP.get_center())
	menu.press(menu.NEXT.get_center())
	await process_frame
	var ta: Node2D = menu.arena
	var titan_start_ok: bool = ta != null and ta.titan_mode and ta.sim.titan_mode and ta.sim.mission.titan_mode and ta.sim.mission.lives == 3 and ta.sim.mission.max_lives == 3 and ta.sim.mission.goal_need(0) == Mission.titan_value(Mission.HUNT_KILLS[0])
	if ta != null:
		ta.set_physics_process(false)
		ta.choices_enabled = false
	check(titan_start_ok, "titan battle starts with three hearts and +35 percent goals")
	if ta != null:
		ta.sim.trails[0].mass = Trail.THRESHOLD[5]
		ta.sim.kills = maxi(ta.sim.kills, 15)
		ta.sim.tail_cuts = maxi(ta.sim.tail_cuts, 15)
		ta.sim.mission.hurt = false
		ta.sim.mission.update(ta.sim)
		ta._physics_process(Simulation.DT)
	await process_frame
	await process_frame
	check(menu.screen == menu.Screen.VICTORY and menu.save.data.titan_stars[0] == 3 and menu.save.data.stage_stars[0] == 3 and menu.victory_title() == "ЭТАП ТИТАНА ПРОЙДЕН!", "titan victory pays ruby stars and keeps regular stars")
	menu.home()
	menu.sector = 0
	menu.stage = 4
	menu.brief(0,4)
	menu.press(menu.SKIP.get_center())
	menu.press(menu.NEXT.get_center())
	await process_frame
	ta = menu.arena
	if ta != null:
		ta.set_physics_process(false)
	check(ta != null and ta.sim.mission.titan_mode and ta.sim.mission.start_armor == Mission.GUARD_ARMOR[0] + 2, "titan guards gain two armor plates")
	menu.home()
	menu.show_screen(menu.Screen.MAP)
	menu.press(menu.MODE_NORMAL.get_center())
	check(not menu.save.data.titan_mode, "normal mode switch turns titan off")
	menu.home()
	await process_frame
	check(menu.base_hub.art != null and menu.base_hub.unlocked_tasks() == 15 and menu.base_hub.next_task() == 0 and menu.base_hub.leonid_visible() and menu.base_hub.phrase_pool_size() == 20, "cleared profile shows live base, reconciled Leonid phrases in the pool and all 15 tasks")
	var tasks_ok := true
	for i: int in 15:
		tasks_ok = tasks_ok and menu.base_hub.completed_tasks() == i
		menu.press(menu.base_hub.TASKS[i].point)
		tasks_ok = tasks_ok and menu.base_task == i
		menu.press(menu.BASE_TASK_OK.get_center())
		tasks_ok = tasks_ok and (int(menu.save.data.base_tasks_mask) & (1 << i)) != 0 and menu.base_task == -1
	check(tasks_ok and int(menu.save.data.base_tasks_mask) == 32767 and menu.base_hub.completed_tasks() == 15 and menu.base_hub.next_task() == -1 and menu.save.data.free_chests == 4, "all 15 live-base tasks execute through their windows with counter progress and pay keys every fifth")

	menu.press(menu.FREE.get_center())
	await process_frame
	var fa: Node2D = menu.arena
	check(fa != null and fa.sim.mission == null and fa.sim.actors == 15 and menu.arena_scene != null, "free arena starts without a mission and loads arena.tscn on first use")
	fa.set_physics_process(false)
	fa.choices_enabled = false
	fa._physics_process(Simulation.DT)
	fa._physics_process(Simulation.DT)
	var t0: int = fa.sim.tick
	fa.touch(4, fa.pilot.pause, true)
	fa.touch(4, fa.pilot.pause, false)
	check(fa.hud.paused, "pause button stops the free arena")
	fa._physics_process(Simulation.DT)
	var paused_ok: bool = fa.sim.tick == t0
	fa.touch(5, fa.hud.settings_box.get_center(), true)
	var settings_open: bool = fa.settings.visible
	var debug_before: bool = fa.hud.debug_hud
	fa.settings.press(fa.settings.toggle(4).get_center())
	expected_debug = not debug_before
	var toggled: bool = fa.hud.debug_hud == expected_debug and fa.hud.fps.visible == expected_debug
	fa.back()
	check(paused_ok and settings_open and toggled and fa.hud.paused and not fa.settings.visible, "pause settings toggle debug HUD while battle stays paused")
	fa.touch(6, fa.hud.resume_box.get_center(), true)
	var resumed: bool = not fa.hud.paused
	fa._physics_process(Simulation.DT)
	check(resumed and fa.sim.tick > t0, "resume button continues simulation")
	fa.sim.tick = 1330
	fa.back()
	var paused_back: bool = fa.hud.paused and menu.screen == menu.Screen.PLAY and menu.arena == fa
	fa.back()
	check(paused_back and not fa.hud.paused and menu.screen == menu.Screen.PLAY and menu.arena == fa, "v2.9 compiled Back/Esc in a paused Tournament arena resumes the fight instead of exiting to the menu")
	var exit_coins: int = int(menu.save.data.coins)
	var exit_cups: int = int(menu.save.data.trophies)
	var exit_runs: int = int(menu.save.data.stats.runs)
	fa.back()
	fa.touch(11, fa.hud.exit_box.get_center(), true)
	await process_frame
	await process_frame
	check(menu.screen == menu.Screen.HOME and menu.arena == null and int(menu.save.data.coins) == exit_coins and int(menu.save.data.trophies) == exit_cups and int(menu.save.data.stats.runs) == exit_runs, "v2.9 compiled pause В МЕНЮ in Tournament after tick 1200 returns Home with no coins, cups, XP or settle farming")
	menu.press(menu.FREE.get_center())
	await process_frame
	var fa2: Node2D = menu.arena
	var restart_ok: bool = fa2 != null and fa2 != fa and fa2.sim.mission == null and fa2.sim.tick < 10 and fa2.sim.crashes == 0
	fa2.set_physics_process(false)
	fa2.back()
	fa2.touch(12, fa2.hud.exit_box.get_center(), true)
	await process_frame
	await process_frame
	check(restart_ok and menu.screen == menu.Screen.HOME and menu.arena == null, "v2.9 after an explicit Tournament exit a new free-arena press creates a fresh arena; its В МЕНЮ returns cleanly Home")

	menu.press(menu.MEDALS_BOX.get_center())
	var creator_compiled: bool = menu.screen == menu.Screen.CREATOR and menu.MEDALS_BOX == Rect2(43, 611, 251, 73) and menu.updater.store_channel == channel and menu.MEDAL_ART.size() == 12 and menu.GEAR_ART.size() == 12 and menu.TALENT_ART.size() == 6 and menu.CHEST_ART.size() == 2 and menu.DINO_ART.size() == 10 and menu.BOSS_ART.size() == 5 and menu.CROWN_ART.get_size() == Vector2(256,256) and menu.CROWN_ART.resource_path.ends_with("/assets/ui/arena_crown.webp") and menu.SERPENT_TEXTURE.resource_path.ends_with("/assets/ui/hangar_dino.webp") and menu.previews.get_child_count() == 8
	var dino_stems: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
	var mission_dino: Array = preload("res://src/mission_view.gd").DINO_ART
	var rpg_dino: Array = preload("res://src/rpg_view.gd").DINO_ART
	for j: int in 10:
		creator_compiled = creator_compiled and (menu.DINO_ART[j] as Texture2D).get_size() == Vector2(256,256) and (menu.DINO_ART[j] as Texture2D).resource_path.ends_with("/assets/ui/dino/"+dino_stems[j]+".webp") and (mission_dino[j] as Texture2D).resource_path.ends_with("/assets/ui/dino/"+dino_stems[j]+".webp") and (rpg_dino[j] as Texture2D).resource_path.ends_with("/assets/ui/dino/"+dino_stems[j]+".webp")
		creator_compiled = creator_compiled and (rpg_dino[j] as Texture2D).get_size() == Vector2(256,256) and (mission_dino[j] as Texture2D).get_size() == Vector2(256,256)
	var boss_stems: Array[String] = ["boss_0_raptor","boss_1_spino","boss_2_mosa","boss_3_ptera","boss_4_rex"]
	for j: int in 5:
		creator_compiled = creator_compiled and (menu.BOSS_ART[j] as Texture2D).get_size() == Vector2(256,256) and (menu.BOSS_ART[j] as Texture2D).resource_path.ends_with("/assets/ui/bosses/"+boss_stems[j]+".webp")
	for id: int in 8:
		var gallery_part: Sprite2D = menu.previews.get_child(id) as Sprite2D
		creator_compiled = creator_compiled and gallery_part != null and gallery_part.texture == menu.SERPENT_TEXTURE and gallery_part.scale.is_equal_approx(Vector2.ONE*(68.0/415.0)) and (gallery_part.material == null if id == 0 else (gallery_part.material is ShaderMaterial and gallery_part.material.shader == menu.SKIN_SHADER and gallery_part.material.get_shader_parameter("preserve_warm") == true))
	menu.back()
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	creator_compiled = creator_compiled and menu.screen == menu.Screen.ABOUT and menu.ABOUT_UPDATE == Rect2(930, 640, 294, 58) and menu.ABOUT_HOME_BOX == Rect2(307, 611, 251, 73)
	# Both channels expose the manual check here. Clear the endpoints for this offline dialog probe so headless never touches the network.
	var saved_manifest: String = menu.updater.manifest_url
	var saved_fallback: String = menu.updater.fallback_manifest_url
	menu.updater.manifest_url = ""
	menu.updater.fallback_manifest_url = ""
	menu.updater.calls = 0
	menu.status_open = false
	menu.press(menu.ABOUT_UPDATE.get_center())
	await process_frame
	creator_compiled = creator_compiled and menu.status_open and menu.updater.calls == 0 and menu.updater.status.contains("офлайн") and not menu.donate_open
	menu.back()
	menu.updater.manifest_url = saved_manifest
	menu.updater.fallback_manifest_url = saved_fallback
	check(creator_compiled, "v2.9 compiled %s profile separates MEDALS/ABOUT, embeds the 36 owner illustrations across UI/boss/crown/dinosaur pools, eight hangar_dino.webp skin previews with the dye shader, and exposes the active manual update check in ABOUT" % channel)
	var compiled_legal: bool = menu.LEGAL_ONE == "Оригинальное произведение · все совпадения случайны." and menu.LEGAL_TWO == "Контент создан авторами с помощью цифровых инструментов и ИИ." and menu.DONATE_OPENED == "Открыта страница поддержки проекта в браузере." and not menu.LEGAL_ONE.contains("px") and not menu.LEGAL_TWO.contains("px")
	check(compiled_legal, "compiled About carries both legal lines and the neutral support-page wording")
	var compiled_about: bool = menu.screen == menu.Screen.ABOUT and menu.LOGO.get_size().y >= 160.0 and menu.updater.valid_url(menu.SITE_URL) and not menu.updater.valid_url("http://mamazanuda.ru") and not menu.show_wallet() and menu.BRAND_CARD == Rect2(160, 270, 420, 316) and menu.SITE_BOX == Rect2(194, 510, 352, 48) and is_equal_approx(menu.BRAND_CARD.get_center().x, menu.ABOUT_LEFT.get_center().x)
	menu.press(menu.ABOUT_DONATE.get_center())
	var compiled_donate: bool = menu.donate_open and menu.donate_url == "https://mamazanuda.ru/dino-snake/" and menu.updater.valid_url(menu.donate_url) and not menu.open_donate() and menu.donate_status == ""
	menu.press(menu.DONATE_CLOSE.get_center())
	menu.press(menu.ABOUT_ALBUM.get_center())
	var album: Node2D = menu.album
	var compiled_album: bool = menu.screen == menu.Screen.ALBUM and album.album_view == -1 and album.scene_tex == null and menu.ALBUM_SCRIPT.unlocked_count(menu.save.data) == 10
	menu.press(album.card_box(0).get_center())
	var compiled_view: bool = album.album_view == 0 and album.scene_tex != null and album.scene_tex.resource_path.ends_with("scene_01_base_hub.webp")
	menu.press(album.CLOSE_BOX.get_center())
	menu.press(album.BACK_BOX.get_center())
	await process_frame
	check(compiled_about, "compiled About screen shows the logo, HTTPS site guard and no wallet")
	check(compiled_donate, "compiled live donate modal opens with the HTTPS page and headless guard")
	check(compiled_album, "compiled Album unlocks ten cards for the 90-star profile")
	check(compiled_view, "compiled Album loads one scene texture on demand")
	check(menu.screen == menu.Screen.ABOUT and album.scene_tex == null, "compiled Album unloads its texture when leaving to About")

	# --- v2.7.0 final DEF-08 on compiled APK resources: real clicks and all system Back channels. ---
	var def08_about_open: bool = menu.screen == menu.Screen.ABOUT
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_about_open and menu.screen == menu.Screen.HOME and menu.screen != menu.Screen.CREATOR, "compiled DEF-08 Home -> ABOUT -> on-screen BACK -> exactly HOME, never MEDALS")

	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_action: bool = menu.screen == menu.Screen.ABOUT
	e2e_cancel_action(menu)
	def08_action = def08_action and menu.screen == menu.Screen.HOME and menu.screen != menu.Screen.CREATOR
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_escape: bool = menu.screen == menu.Screen.ABOUT
	e2e_cancel_escape(menu)
	def08_escape = def08_escape and menu.screen == menu.Screen.HOME and menu.screen != menu.Screen.CREATOR
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_android: bool = menu.screen == menu.Screen.ABOUT
	e2e_android_back(menu)
	def08_android = def08_android and menu.screen == menu.Screen.HOME and menu.screen != menu.Screen.CREATOR
	check(def08_action and def08_escape and def08_android, "compiled DEF-08 ABOUT system Back: ui_cancel, Escape and Android Back each return exactly HOME, never MEDALS")

	menu.press(menu.MEDALS_BOX.get_center())
	var def08_medals_open: bool = menu.screen == menu.Screen.CREATOR
	menu.press(menu.CREATOR_BACK.get_center())
	check(def08_medals_open and menu.screen == menu.Screen.HOME, "compiled DEF-08 Home -> MEDALS -> on-screen BACK -> exactly HOME")

	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_album_entry: bool = menu.screen == menu.Screen.ABOUT
	menu.press(menu.ABOUT_ALBUM.get_center())
	var def08_album_live: bool = def08_album_entry and menu.screen == menu.Screen.ALBUM and menu.album.visible
	menu.press(menu.album.BACK_BOX.get_center())
	await process_frame
	await process_frame
	def08_album_live = def08_album_live and menu.screen == menu.Screen.ABOUT
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_album_live and menu.screen == menu.Screen.HOME, "compiled DEF-08 nested Album: Home -> ABOUT -> Album -> Back -> ABOUT -> Back -> HOME")

	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_prologue_entry: bool = menu.screen == menu.Screen.ABOUT
	menu.press(menu.ABOUT_PROLOGUE.get_center())
	var def08_prologue_live: bool = def08_prologue_entry and menu.screen == menu.Screen.PROLOGUE and menu.prologue_return == menu.Screen.ABOUT
	menu.press(menu.PROLOGUE_BACK.get_center())
	def08_prologue_live = def08_prologue_live and menu.screen == menu.Screen.ABOUT and menu.prologue_return == -1
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_prologue_live and menu.screen == menu.Screen.HOME, "compiled DEF-08 nested Prologue: Home -> ABOUT -> Prologue -> its Back -> ABOUT -> Back -> HOME")

	menu.press(menu.ABOUT_HOME_BOX.get_center())
	var def08_credits_entry: bool = menu.screen == menu.Screen.ABOUT
	menu.press(menu.ABOUT_CREDITS.get_center())
	var def08_credits_live: bool = def08_credits_entry and menu.screen == menu.Screen.CREDITS and menu.credits != null and menu.credits.profile
	e2e_click(menu.credits, menu.credits.BACK.get_center())
	await process_frame
	await process_frame
	def08_credits_live = def08_credits_live and menu.screen == menu.Screen.ABOUT and menu.credits == null
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_credits_live and menu.screen == menu.Screen.HOME, "compiled DEF-08 nested Credits: Home -> ABOUT -> final credits -> actual Back button -> ABOUT -> Back -> HOME")

	# Busy update dialog on compiled updater: moved centred Close must be the actual hit target.
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	menu.updater.store_channel = "github"
	menu.updater.manifest_url = "https://example.invalid/version.json"
	menu.updater.fallback_manifest_url = "https://backup.example.invalid/version.json"
	menu.updater.transport = func(_url: String, _apk: bool) -> int: return OK
	menu.press(menu.ABOUT_UPDATE.get_center())
	var def08_busy: bool = menu.screen == menu.Screen.ABOUT and menu.status_open and menu.updater.busy and menu.update_close_box() == menu.CLOSE_CENTERED
	var def08_centered: bool = menu.CLOSE_CENTERED == Rect2(535, 405, 210, 68) and is_equal_approx(menu.update_close_box().get_center().x, menu.UPDATE_DIALOG.get_center().x) and menu.update_close_box().get_center().y == menu.CLOSE.get_center().y
	check(def08_busy and def08_centered, "compiled ABOUT updates busy: sole ЗАКРЫТЬ is centred at x=640 on UPDATE_DIALOG (CLOSE_CENTERED Rect2(535,405,210,68)) while updater.busy=true")
	menu.press(menu.update_close_box().get_center())
	var def08_busy_closed: bool = menu.screen == menu.Screen.ABOUT and not menu.status_open and menu.updater.busy
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_busy_closed and menu.screen == menu.Screen.HOME, "compiled DEF-08: busy update modal closes via its centred hit rect, ABOUT stays intact, next Back goes exactly HOME")

	# Tear down QA transport; an offline settled dialog is dismissed by ui_cancel, then Back goes Home.
	menu.updater.transport = Callable()
	menu.updater.busy = false
	menu.updater.fetching = false
	menu.updater.phase = menu.updater.PHASE_IDLE
	menu.updater._phase_hold_until = 0
	menu.updater.manifest_url = ""
	menu.updater.fallback_manifest_url = ""
	menu.updater.status = ""
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	menu.press(menu.ABOUT_UPDATE.get_center())
	var def08_settled: bool = menu.screen == menu.Screen.ABOUT and menu.status_open and not menu.updater.busy and not menu.updater.animating() and not menu.updater.action_ready() and menu.update_close_box() == menu.CLOSE_CENTERED
	e2e_cancel_action(menu)
	def08_settled = def08_settled and menu.screen == menu.Screen.ABOUT and not menu.status_open
	# The centred button is also the real hit target when no FETCH is offered.
	menu.press(menu.ABOUT_HOME_BOX.get_center())
	menu.press(menu.ABOUT_UPDATE.get_center())
	e2e_click(menu, menu.update_close_box().get_center())
	def08_settled = def08_settled and menu.screen == menu.Screen.ABOUT and not menu.status_open
	menu.press(menu.ABOUT_BACK.get_center())
	check(def08_settled and menu.screen == menu.Screen.HOME, "v2.9 compiled DEF-17/DEF-08: an offline update dialog has no FETCH and its sole ЗАКРЫТЬ is centred in CLOSE_CENTERED; both ui_cancel and the centred hit target dismiss only the modal, then ABOUT Back returns exactly HOME")
	menu.updater.store_channel = channel
	menu.updater.manifest_url = saved_manifest
	menu.updater.fallback_manifest_url = saved_fallback
	menu.updater.status = ""
	menu.show_screen(menu.Screen.HOME)
	await process_frame

	# --- v2.5.0 compiled localization: auto detection, live cycle, EN runtime and paused lock ---
	Loc.locale_override = "en"
	Loc.apply("en")
	var catalog_ok: bool = Loc.CATALOG.STRINGS.size() >= 990 and Loc.t("НАСТРОЙКИ") == "SETTINGS" and Loc.t("ОБНОВЛЕНИЯ В RUSTORE") == "UPDATES VIA RUSTORE" and Loc.t("Сделано вместе") == "Made together" and Loc.t("Оригинальное произведение · все совпадения случайны.") == "Original work · any resemblance is purely coincidental."
	for key: Variant in Loc.CATALOG.STRINGS:
		var value: Variant = Loc.CATALOG.STRINGS[key]
		if not (value is String) or value.is_empty() or Loc.has_px(value) or (Loc.has_cyrillic(value) and key != "Язык / Language"):
			catalog_ok = false
	var auto_ok := true
	var samples: Dictionary = {"ru_RU":"ru","be_BY":"ru","kk_KZ":"ru","uk_UA":"ru","en_US":"en","en_GB":"en","de_DE":"en","es_ES":"en","ja_JP":"en"}
	for code: String in samples:
		auto_ok = auto_ok and Loc.resolve("auto",code) == samples[code]
	check(catalog_ok and auto_ok, "compiled v2.5.0 EN catalog, canonical strings and Loc.resolve auto rules for ru/be/kk/uk and en/de/es/ja")

	Loc.locale_override = "ru"
	Loc.apply("auto")
	menu.show_screen(menu.Screen.SETTINGS)
	await process_frame
	var live_ok: bool = Loc.mode == "auto" and Loc.active_lang == "ru" and menu.settings.language_value() == "Авто (Русский)"
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	live_ok = live_ok and Loc.mode == "ru" and Loc.active_lang == "ru" and menu.settings.language_value() == "Русский" and SaveManager.new(folder).read(persisted_path(folder)).settings.language == "ru"
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	var en_first: String = str(menu.base_hub.phrase_lines[0][0])
	live_ok = live_ok and Loc.mode == "en" and Loc.active_lang == "en" and menu.settings.language_value() == "English" and SaveManager.new(folder).read(persisted_path(folder)).settings.language == "en" and not Loc.has_cyrillic(en_first) and menu.base_hub.phrase_lines.size() == 20 and menu.base_hub.exchange_lines.size() == 15 and menu.base_hub.chip_lines[0] == "TASK #1"
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	live_ok = live_ok and Loc.mode == "auto" and Loc.active_lang == "ru" and menu.settings.language_value() == "Авто (Русский)" and SaveManager.new(folder).read(persisted_path(folder)).settings.language == "auto"
	menu.settings.press(menu.settings.toggle(5).get_center())
	menu.settings.press(menu.settings.toggle(5).get_center())
	await process_frame
	live_ok = live_ok and Loc.mode == "en" and Loc.active_lang == "en" and SaveManager.new(folder).read(persisted_path(folder)).settings.language == "en" and not Loc.has_cyrillic(str(menu.base_hub.phrase_lines[0][0]))
	check(live_ok, "compiled Settings live cycle auto→ru→en→auto→en saves each choice, selects Auto EN only when locale allows and rebuilds BaseHub caches")

	menu.show_screen(menu.Screen.HOME)
	menu.sector = 0
	menu.stage = 0
	menu.play(0)
	await process_frame
	await physics_frame
	var localized_arena: Node2D = menu.arena
	var runtime_ok: bool = false
	runtime_ok = localized_arena != null and Loc.active_lang == "en" and localized_arena.battle.names[0].text == "YOU" and localized_arena.battle.names[1].text == "SPARK" and localized_arena.battle.mega_a == "MEGA-" and localized_arena.battle.mega_b == "POWER"
	runtime_ok = runtime_ok and localized_arena.hud.notices[0].text == "TAIL BITTEN OFF!" and localized_arena.hud.hit_banner.text == "-1 LEVEL!" and localized_arena.hud.drive.text == "DRIVE ×" and localized_arena.hud.ram_label.text == "MB" and localized_arena.hud.tutorial_labels[0].text.begins_with("TUTORIAL 1/4") and localized_arena.hud.tutorial_success_label.text.begins_with("GREAT JOB")
	for caption: Label in localized_arena.hud.cause_labels:
		runtime_ok = runtime_ok and not Loc.has_cyrillic(caption.text)
	for message: Label in localized_arena.battle.messages:
		runtime_ok = runtime_ok and not Loc.has_cyrillic(message.text) and not Loc.has_px(message.text)
	localized_arena.set_physics_process(false)
	localized_arena.freeze(true)
	localized_arena.settings.open(localized_arena.options,menu.music,menu.sound)
	await process_frame
	var popped_mega: int = localized_arena.sim.mega_charge
	for attempt: int in 4:
		localized_arena.settings.press(localized_arena.settings.toggle(5).get_center())
	var compiled_lock: bool = runtime_ok and localized_arena.settings.in_battle and localized_arena.hud.paused and Loc.mode == "en" and Loc.active_lang == "en" and str(localized_arena.options.language) == "en" and localized_arena.settings.language_value() == "Только в главном меню" and Loc.t(localized_arena.settings.language_value()) == "Main Menu only" and localized_arena.sim.mega_charge == popped_mega
	check(runtime_ok, "compiled EN arena builds all Labels in setup: player names, MEGA POWER, notices, 12 death captions, teaching texts and battle messages are English with no px")
	check(compiled_lock, "compiled paused battle locks Language / Язык: four clicks stay inert, show dimmed Main Menu only, keep EN and pause state")
	localized_arena.freeze(false)
	menu.home()
	await process_frame
	await process_frame

	var persisted := SaveManager.new(folder)
	persisted.restore()
	var all3 := true
	for j: int in 30:
		all3 = all3 and persisted.data.stage_stars[j] == 3
	check(persisted.stars() == 90 and all3 and persisted.data.unlocked_stage == 29 and persisted.data.prologue_seen and not persisted.failed, "profile on disk keeps 90 stars, 30 stages and prologue flag")
	check((persisted.data.rescued_mask & 31) == 31 and persisted.data.stats.bosses_defeated == 5 and persisted.data.settings.debug_hud == expected_debug, "profile on disk keeps rescues, bosses and debug setting")
	check(persisted.valid(persisted.read(persisted.path)) and persisted.data.stage_stars.size() == 30, "saved profile passes format validation")
	check(persisted.data.base_tasks_mask == 32767 and persisted.data.titan_stars[0] == 3 and persisted.data.titan_stars.size() == 30 and (persisted.data.seasons_seen_mask & 31) == 31, "profile on disk keeps live-base tasks, ruby stars and seen season cards")
	check(persisted.data.tutorial_done and persisted.data.welcome_gift_done, "profile on disk keeps tutorial and welcome-gift flags")

	menu.free()
	clean_folder(folder)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("RESULT passed=", passed, " failed=", failed, " expected=", EXPECTED)
	quit(0 if failed == 0 and passed == EXPECTED else 1)
