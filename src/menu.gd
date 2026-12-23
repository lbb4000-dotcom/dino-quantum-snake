extends "res://src/creator_screen.gd"
signal quit_requested
const PROFILE = preload("res://src/bonus_profile.gd")
var arena_scene: PackedScene = null
const ROLL := preload("res://credits.tscn")
const FX_COUNT := 60
const FACES := RadioFeed.FACES
const NAMES := ["Техно-Гений Леонид","Командир Артём","Яна","Тёма-Щит","Доктор Екатерина","Тихомир","Профессор Ирина"]
const BOOK = preload("res://src/comic_book.gd")
const DINO_ATLAS := preload("res://assets/arena/dinos.svg")
const STORIES := BOOK.CHAPTERS
const DEFEAT := BOOK.ENDING
var settings := preload("res://src/settings_view.gd").new()
const SETTINGS := Rect2(914,611,168,73)
var from_creator := false
const TAUNTS := ["Ха-ха! Мои технозмеи хитрее!\nПрокачайся в Ангаре и приходи снова!","Какой вираж! Жаль, прямо в ловушку.\nМожет, примеришь новую броню?","Запишу в дневник изобретений.\nМой план сработал с первого раза!","Хвост у тебя что надо.\nОсталось научить его поворачивать!"]
const CAMPAIGN := Rect2(432,368,408,66)
const FREE := Rect2(432,442,408,66)
const HANGAR := Rect2(960,356,280,54)
const BASE := Rect2(56,330,300,46)
const REWARDS := Rect2(568,611,162,73)
const HELP := Rect2(738,611,168,73)
const EXIT := Rect2(1090,611,147,73)
const SHOP := Rect2(354,580,236,76)
const NEXT := Rect2(606,580,616,76)
const BACK := Rect2(48,580,290,76)
const PROLOGUE_BOX := Rect2(342,584,206,66)
const SUB_BACK := Rect2(48,584,276,66)
const EMBLEM_CENTER := Vector2(307,358)
const TROPHY_LINE := Vector2(109,240)
const SKIP := Rect2(354,580,236,76)
const RUBY := Color("ff416b")
const MODE_NORMAL := Rect2(872,604,164,64)
const MODE_TITAN := Rect2(1044,604,164,64)
const SEASON_CARD := Rect2(28,92,212,46)
const SEASON_START := Rect2(840,613,396,76)
const INTRO_BACK := Rect2(28,26,200,50)
const BASE_TASK_PANEL := Rect2(300,180,680,376)
const BASE_TASK_OK := Rect2(440,462,400,68)
const BASE_TASK_CLOSE := Rect2(906,198,52,52)
const PROLOGUE_BAND := Rect2(0,542,1280,178)
const PROLOGUE_BACK := Rect2(48,646,260,58)
const PROLOGUE_SKIP := Rect2(324,646,226,58)
const PROLOGUE_NEXT := Rect2(566,646,666,58)
const FINAL_BAND := Rect2(0,560,1280,160)
const SCENE_PATHS: Array[String] = [
	"res://assets/scenes/scene_01_base_hub.webp","res://assets/scenes/scene_02_prologue_morning.webp",
	"res://assets/scenes/scene_03_prologue_invasion.webp","res://assets/scenes/scene_04_prologue_launch.webp",
	"res://assets/scenes/scene_05_season2_lava.webp","res://assets/scenes/scene_06_season3_ice.webp",
	"res://assets/scenes/scene_07_season45_storm_citadel.webp","res://assets/scenes/scene_08_finale_tea.webp",
	"res://assets/scenes/scene_09_prologue_irina.webp","res://assets/scenes/scene_10_prologue_alarm.webp"]
const BURST_POS: Array[Vector2] = [Vector2(310,220),Vector2(960,200),Vector2(520,150),Vector2(810,270)]
const BURST_COL: Array[Color] = [Color("ffcb58"),Color("4fffe1"),Color("ff6b9d"),Color("bb9eff")]
const SEASON_SCENES: Array[int] = [3,4,5,6,6]
const SEASON_TITLES: Array[String] = [
	"Квантовые Джунгли — Ягодная охота Леонида","Лавовый Каньон — Полевая кухня у вулкана",
	"Ледяной Хребет — Подлёдная рыбалка","Долина Бурь — Грибная разведка",
	"Цитадель Леонида — Секретная поляна"]
const SEASON_ZOOMS: Array[float] = [1.0,1.0,1.0,1.0,1.0]
const SEASON_FOCUS: Array[Vector2] = [Vector2(0.5,0.5),Vector2(0.5,0.5),Vector2(0.5,0.5),Vector2(0.5,0.5),Vector2(0.5,0.5)]
const SEASON_BAND := Rect2(0,582,1280,138)
const SEASON_KEN_ZOOM := 1.05
const SEASON_KEN_PAN := Vector2.ZERO
var screen: int = Screen.HOME
var sector := 0
var card := 0
var weather := preload("res://src/season_manager.gd").new()
var arena: Node2D
var credits: Node2D
var album
var album_return: int = Screen.ABOUT
var star_got := 0
var star_parade_active := false
var star_parade_time := 0.0
var star_parade_fired := 0
var star_born := PackedFloat32Array([0.0,0.0,0.0])
var firework_active := false
var firework_clock := 0.0
var firework_burst := 0
var firework_total := 0
var fx_pos := PackedVector2Array()
var fx_vel := PackedVector2Array()
var fx_ttl := PackedFloat32Array()
var fx_life := PackedFloat32Array()
var fx_col := PackedColorArray()
var tap := false

var stage := 0
var payout := {}
var earned := Node2D.new()
var star_icons: Array[Label] = []
var debug_hud := false
var sequence: Tween
var comic_shift := 0.0
var comic_tween: Tween
var alarm_flash := 0.0
var alarm_tween: Tween
var base_hub: BaseHub
var scene_art: Texture2D
var scene_path := ""
var scene_zoom := 1.0
var scene_focus := Vector2(0.5,0.5)
var ken_zoom := 1.0
var ken_shift := Vector2.ZERO
var ken_tween: Tween
var intro_alpha := 1.0
var intro_tween: Tween
var intro_rewatch := false
var base_task := -1
var played_titan := false
var base_task_notice := ""
var mode_notice := ""
var prologue_from_map := false
var guide_clock := 0.0
var guide_style := StyleBoxFlat.new()
var _lang_mode := ""

func _ready() -> void:
	get_tree().quit_on_go_back = false
	save.restore()
	Loc.apply(str(save.data.settings.get("language","auto")))
	_lang_mode = Loc.mode
	base_hub = BaseHub.new()
	base_hub.setup(save)
	add_child(base_hub)
	add_child(weather)
	settings.hide()
	add_child(settings)
	guide_style.bg_color = Color("071229e6")
	guide_style.border_color = GOLD
	guide_style.set_corner_radius_all(12)
	guide_style.set_border_width_all(2)
	guide_style.shadow_color = Color("02051880")
	guide_style.shadow_size = 6
	settings.changed.connect(options_changed)
	settings.closed.connect(home)
	get_viewport().size_changed.connect(settings.layout)
	season_changed()
	add_child(updater)
	updater.status_changed.connect(queue_redraw)
	add_child(music)
	add_child(sound)
	fx_pos.resize(FX_COUNT)
	fx_vel.resize(FX_COUNT)
	fx_ttl.resize(FX_COUNT)
	fx_life.resize(FX_COUNT)
	fx_col.resize(FX_COUNT)
	for i: int in FX_COUNT:
		fx_ttl[i] = 0.0
		fx_life[i] = 1.0
	album = ALBUM_SCRIPT.new()
	album.save = save
	album.audio = sound
	add_child(album)
	album.exit_requested.connect(close_album,CONNECT_DEFERRED)
	stage_skins()
	add_child(earned)
	for j: int in 3:
		var star := Label.new()
		star.text = "★"
		star.add_theme_font_size_override("font_size",64)
		star.modulate = GOLD
		star.position = Vector2(j*84,0)
		earned.add_child(star)
		star.pivot_offset = Vector2(30,40)
		star_icons.append(star)
	var opt: Dictionary = save.data.settings
	music.volume = opt.music_volume
	sound.volume = opt.sfx_volume
	sound.vibration = opt.vibration
	debug_hud = opt.debug_hud
	tap = opt.tap
	layout()
	get_viewport().size_changed.connect(layout)
	if not bool(save.data.prologue_seen) and int(save.data.stats.runs)==0 and save.stars()==0:
		start_prologue()
	else:
		show_screen(Screen.HOME)

func layout() -> void:
	super.layout()
	if base_hub:
		base_hub.position = origin
		base_hub.scale = Vector2.ONE*factor

func season_changed() -> void:
	weather.configure(save.data.settings.season_mode)
	weather.advance(0,save.data.settings.graphics_mode!=1)

func set_ken_zoom(value: float) -> void:
	ken_zoom = value
	queue_redraw()

func set_ken_shift(value: Vector2) -> void:
	ken_shift = value
	queue_redraw()

func set_intro_alpha(value: float) -> void:
	intro_alpha = value
	queue_redraw()

func start_ken(duration: float, max_zoom: float = 1.07, pan: Vector2 = Vector2(0.6,0.35)) -> void:
	if ken_tween and ken_tween.is_valid():
		ken_tween.kill()
	ken_zoom = 1.0
	ken_shift = Vector2(-pan.x,-pan.y)
	ken_tween = create_tween().set_parallel(true)
	ken_tween.tween_method(set_ken_zoom,1.0,max_zoom,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ken_tween.tween_method(set_ken_shift,Vector2(-pan.x,-pan.y),pan,duration)

func intro_fade() -> void:
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	intro_alpha = 0.0
	intro_tween = create_tween()
	intro_tween.tween_method(set_intro_alpha,0.0,1.0,0.9)

func scene_index_for(where: int) -> int:
	match where:
		Screen.PROLOGUE:
			return 0 if card==0 else (8 if card==1 else (1 if card==2 else (9 if card==3 else (2 if card==4 else 3))))
		Screen.SEASON_INTRO:
			return SEASON_SCENES[clampi(sector,0,4)]
		Screen.BRIEF:
			return SEASON_SCENES[clampi(sector,0,4)]
		Screen.FINAL:
			return 7
	return -1

func load_scene(index: int) -> void:
	if index<0:
		scene_art = null
		scene_path = ""
		return
	var path: String = SCENE_PATHS[index]
	if scene_path==path and scene_art!=null:
		return
	scene_art = null
	scene_path = ""
	scene_art = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)
	scene_path = path

func refresh_scene() -> void:
	load_scene(scene_index_for(screen))
	scene_zoom = 1.0
	scene_focus = Vector2(0.5,0.5)
	ken_zoom = 1.0
	ken_shift = Vector2.ZERO
	if screen==Screen.PROLOGUE and scene_art:
		start_ken(10.0,1.03,Vector2.ZERO)
	elif screen==Screen.SEASON_INTRO and scene_art:
		scene_zoom = SEASON_ZOOMS[clampi(sector,0,4)]
		scene_focus = SEASON_FOCUS[clampi(sector,0,4)]
		start_ken(11.0,SEASON_KEN_ZOOM,SEASON_KEN_PAN)
		intro_fade()
	elif screen==Screen.FINAL and scene_art:
		scene_zoom = 1.04
		scene_focus = Vector2(0.5,0.48)
		start_ken(14.0)
	elif screen==Screen.BRIEF and scene_art:
		scene_zoom = SEASON_ZOOMS[clampi(sector,0,4)]
		scene_focus = SEASON_FOCUS[clampi(sector,0,4)]

func paint_scene(modulate: Color = Color.WHITE) -> void:
	if scene_art==null:
		return
	var total_zoom: float = maxf(1.0,scene_zoom*ken_zoom)
	var w: float = 1280.0/total_zoom
	var h: float = 720.0/total_zoom
	var cx: float = clampf(scene_focus.x*1280.0+ken_shift.x*w*0.12,w*0.5,1280.0-w*0.5)
	var cy: float = clampf(scene_focus.y*720.0+ken_shift.y*h*0.12,h*0.5,720.0-h*0.5)
	if screen==Screen.PROLOGUE and alarm_flash>0.0:
		cx = clampf(cx+sin(alarm_flash*44.0)*13.0*alarm_flash,w*0.5,1280.0-w*0.5)
		cy = clampf(cy+cos(alarm_flash*37.0)*9.0*alarm_flash,h*0.5,720.0-h*0.5)
	draw_texture_rect_region(scene_art,Rect2(0,0,1280,720),Rect2(cx-w*0.5,cy-h*0.5,w,h),modulate)

func options_changed() -> void:
	var opt: Dictionary = save.data.settings
	var chosen: String = str(opt.get("language","auto"))
	Loc.apply(chosen)
	var language_changed: bool = chosen != _lang_mode
	_lang_mode = Loc.mode
	if language_changed and base_hub:
		base_hub.rebuild_texts()
	tap = opt.tap
	debug_hud = opt.debug_hud
	sound.volume = opt.sfx_volume
	sound.vibration = opt.vibration
	season_changed()
	save.save()
	queue_redraw()

func store_options() -> void:
	if not arena:
		return
	var rescued: int = arena.sim.deck.collected
	if rescued & ~save.data.rescued_mask:
		save.data.rescued_mask |= rescued
		save.save()

func show_screen(where: int) -> void:
	screen = where
	base_task = -1
	base_task_notice = ""
	mode_notice = ""
	weather.visible = where==Screen.SETTINGS
	if where==Screen.HOME:
		base_hub.activate()
	else:
		base_hub.deactivate()
	refresh_scene()
	if where==Screen.SETTINGS:
		settings.open(save.data.settings,music,sound)
	else:
		settings.hide()
	if where==Screen.HELP:
		guide_page = 0
	if where==Screen.ABOUT:
		donate_open = false
		donate_status = ""
		status_open = false
		site_status = ""
	if where in [Screen.HANGAR,Screen.BASE]:
		reset_shop()
	if album:
		if where==Screen.ALBUM:
			album.save = save
			album.audio = sound
			album.open_gallery()
		else:
			album.leave()
	music.ducked = false
	music.stop_jingle()
	if where!=Screen.PLAY:
		var track := MusicRack.Track.HUB
		if where in [Screen.PROLOGUE,Screen.MAP,Screen.STAGES,Screen.SEASON_INTRO,Screen.BRIEF,Screen.TASK]:
			track = MusicRack.Track.START
		elif where==Screen.FINAL or where==Screen.CREDITS:
			track = MusicRack.Track.CREDITS
		elif where==Screen.RETRY or (where==Screen.RESULTS and payout.get("dead",false)):
			track = MusicRack.Track.FAIL
		elif where==Screen.VICTORY:
			track = MusicRack.Track.JINGLE_BOSS if stage==5 else MusicRack.Track.JINGLE_WIN
		elif where==Screen.RESULTS:
			track = MusicRack.Track.JINGLE_ARENA
		music.select(track,where in [Screen.VICTORY,Screen.RETRY,Screen.RESULTS])
	music.hold = false
	if where==Screen.PILOT:
		page = mini(1,(save.data.pilot_level-1)/10)
	if sequence and sequence.is_valid():
		sequence.kill()
	if where not in [Screen.VICTORY,Screen.FINAL]:
		stop_fireworks()
	star_parade_active = false
	earned.visible = where==Screen.VICTORY or where==Screen.FINAL
	if earned.visible:
		var got: int = clampi(int(payout.get("stars",0)),0,3)
		star_got = got
		for j: int in 3:
			var star := star_icons[j]
			star.modulate = GOLD if j<got else Color("476183")
			star.scale = Vector2.ONE
		if where==Screen.VICTORY:
			for j: int in star_got:
				star_icons[j].scale = Vector2.ONE*0.001
			star_parade_time = 0.0
			star_parade_fired = 0
			star_born[0] = 0.0
			star_born[1] = 0.0
			star_born[2] = 0.0
			star_parade_active = star_got > 0
			if star_got >= 3 or stage == 5:
				celebrate_fireworks(4)
		else:
			celebrate_fireworks(4)
	queue_redraw()

func brief(number: int, step: int = 0) -> void:
	if number<0 or number>4 or step<0 or step>5:
		return
	var titan: bool = bool(save.data.titan_mode) and save.titan_unlocked(number)
	if not save.available(number,step,titan):
		return
	sector = number
	stage = step
	card = 0
	comic_shift = 0.0
	alarm_flash = 0.0
	show_screen(Screen.BRIEF)

func play(number: int) -> void:
	if number>=0:
		var titan_ok: bool = bool(save.data.titan_mode) and save.titan_unlocked(number)
		if not save.available(number,stage,titan_ok):
			return
		played_titan = titan_ok
	else:
		played_titan = false
	sector = number
	if arena_scene == null:
		arena_scene = load("res://arena.tscn")
	show_screen(Screen.PLAY)
	arena = arena_scene.instantiate()
	arena.sector = number
	arena.stage = stage
	arena.titan_mode = played_titan
	arena.profile = PROFILE.new(save.data)
	arena.choices_enabled = true
	arena.tutorial_enabled = number==0 and stage==0 and not bool(save.data.tutorial_done)
	arena.seed_value = 6317+int(save.data.stats.runs)
	arena.music = music
	arena.options = save.data.settings
	arena.sound.volume = sound.volume
	arena.sound.vibration = sound.vibration
	arena.hud.graphics_mode = save.data.settings.graphics_mode
	arena.season_mode = save.data.settings.season_mode
	arena.hud.debug_hud = debug_hud
	arena.pilot.tap = tap
	arena.menu_requested.connect(quit_battle,CONNECT_DEFERRED)
	arena.settings_changed.connect(options_changed)
	arena.finished.connect(result,CONNECT_DEFERRED)
	add_child(arena)

func leave() -> void:
	if arena:
		store_options()
		if arena.tutorial_completed and not bool(save.data.tutorial_done):
			save.data.tutorial_done = true
			save.save()
		remove_child(arena)
		arena.queue_free()
		arena = null
		get_viewport().canvas_transform = Transform2D.IDENTITY
	if credits:
		credits.queue_free()
		credits = null

func home() -> void:
	leave()
	show_screen(Screen.HOME)

func quit_battle() -> void:
	if not arena:
		return
	if sector<0 and arena.sim.tick>=1200:
		result(false)
	else:
		home()

func result(won: bool) -> void:
	if arena==null:
		return
	store_options()
	payout = save.settle(arena.sim,won,not won and arena.sim.crashes>0)
	leave()
	if payout.is_empty():
		home()
	elif sector<0:
		show_screen(Screen.RESULTS)
	elif won:
		if stage==0:
			sound.cue(ArenaPowers.Sound.WIN)
		var finale: bool = sector==4 and stage==5 and not played_titan
		show_screen(Screen.FINAL if finale else Screen.VICTORY)
	else:
		show_screen(Screen.RETRY)

func start_prologue(from_map: bool = false) -> void:
	sector = 0
	stage = 0
	card = 0
	comic_shift = 0.0
	alarm_flash = 0.0
	prologue_from_map = from_map
	show_screen(Screen.PROLOGUE)
	slide_comic()

func finish_prologue() -> void:
	save.data.prologue_seen = true
	save.save()
	var first_time: bool = int(save.data.stats.runs)==0 and save.stars()==0
	var destination: int = Screen.HOME if first_time and not prologue_from_map else Screen.MAP
	prologue_from_map = false
	show_screen(destination)

func slide_comic() -> void:
	if comic_tween and comic_tween.is_valid():
		comic_tween.kill()
	comic_shift = 1.0
	comic_tween = create_tween()
	comic_tween.tween_method(set_comic_shift,1.0,0.0,0.22)

func set_comic_shift(value: float) -> void:
	comic_shift = value
	queue_redraw()

func alarm() -> void:
	sound.cue(ArenaPowers.Sound.SIREN)
	if alarm_tween and alarm_tween.is_valid():
		alarm_tween.kill()
	alarm_flash = 1.0
	alarm_tween = create_tween()
	alarm_tween.tween_method(set_alarm,1.0,0.0,0.55)

func set_alarm(value: float) -> void:
	alarm_flash = value
	queue_redraw()

func advance() -> void:
	match screen:
		Screen.BRIEF:
			card += 1
			if card==STORIES[sector*6+stage].size():
				card = 0
				show_screen(Screen.TASK)
			else:
				slide_comic()
				queue_redraw()
		Screen.PROLOGUE:
			card += 1
			if card==BOOK.PROLOGUE.size():
				finish_prologue()
			else:
				if card==4:
					alarm()
				refresh_scene()
				slide_comic()
				queue_redraw()
		Screen.TASK:
			play(sector)
		Screen.VICTORY:
			if played_titan:
				if stage<5:
					brief(sector,stage+1)
				else:
					show_screen(Screen.STAGES)
			elif stage==5:
				if sector<4:
					open_season(sector+1,false)
				else:
					home()
			else:
				brief(sector,stage+1)
		Screen.RETRY:
			play(sector)
		Screen.RESULTS:
			play(-1)
		Screen.FINAL:
			start_credits(false)
		Screen.SEASON_INTRO:
			finish_season_intro()

func open_season(index: int, rewatch: bool = false) -> void:
	sector = clampi(index,0,4)
	intro_rewatch = rewatch
	show_screen(Screen.SEASON_INTRO)

func finish_season_intro() -> void:
	save.data.seasons_seen_mask |= 1<<clampi(sector,0,4)
	save.save()
	show_screen(Screen.STAGES)

func set_titan(on: bool) -> void:
	if on:
		var can: bool = save.titan_unlocked(sector) if screen==Screen.STAGES else save.any_titan()
		if not can:
			return
	if bool(save.data.titan_mode)!=on:
		save.data.titan_mode = on
		save.save()
	queue_redraw()

func biome_open(i: int) -> bool:
	return save.open(i*6) or (bool(save.data.titan_mode) and save.titan_unlocked(i))

func open_base_task(i: int) -> void:
	if i<0:
		return
	base_task = i
	sound.cue(ArenaPowers.Sound.UI)
	queue_redraw()

func complete_base_task(i: int) -> void:
	if base_hub and base_hub.complete_task(i):
		base_task = -1
		sound.cue(ArenaPowers.Sound.WIN)
		queue_redraw()

func open_album(source: int) -> void:
	album_return = source
	show_screen(Screen.ALBUM)

func close_album() -> void:
	if screen==Screen.ALBUM:
		show_screen(album_return)

func start_credits(profile: bool) -> void:
	from_creator = profile
	show_screen(Screen.CREDITS)
	credits = ROLL.instantiate()
	credits.profile = from_creator
	credits.home.connect(close_credits,CONNECT_DEFERRED)
	add_child(credits)

func close_credits() -> void:
	if screen==Screen.CREDITS:
		ui()
		leave()
		show_screen(Screen.CREATOR if from_creator else Screen.HOME)

func back() -> void:
	if donate_open:
		donate_open = false
		queue_redraw()
		return
	if status_open:
		status_open = false
		queue_redraw()
		return
	if base_task>=0:
		base_task = -1
		queue_redraw()
		return
	if screen==Screen.CREDITS:
		close_credits()
		return
	if prize:
		prize = false
		queue_redraw()
		return
	if screen==Screen.HANGAR and reveal>=0:
		close_chest()
		return
	if screen==Screen.ALBUM:
		if album and album.handle_back():
			return
		show_screen(album_return)
		return
	match screen:
		Screen.HOME:
			if quit_requested.has_connections():
				quit_requested.emit()
			else:
				get_tree().quit()
		Screen.BRIEF:
			show_screen(Screen.STAGES)
		Screen.STAGES:
			show_screen(Screen.MAP)
		Screen.TASK:
			show_screen(Screen.STAGES)
		Screen.PROLOGUE:
			finish_prologue()
		Screen.SEASON_INTRO:
			if intro_rewatch:
				show_screen(Screen.STAGES)
			else:
				show_screen(Screen.MAP)
		Screen.PLAY:
			pass # Arena receives Android Back directly.
		Screen.ABOUT:
			show_screen(Screen.CREATOR)
		_:
			home()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
		settings.dragging = -1
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		back()

func _input(e: InputEvent) -> void:
	if screen==Screen.PLAY:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		back()
	elif screen==Screen.SETTINGS:
		settings.handle(e)
	elif screen!=Screen.CREDITS and tapped(e):
		get_viewport().set_input_as_handled()
		press(pointer(e))

func region(i: int) -> Rect2:
	return Rect2(37+i*244,136,230,413)

func stage_title(i: int,j: int) -> String:
	return Mission.STAGES[j]

func back_box() -> Rect2:
	if screen==Screen.CREATOR:
		return CREATOR_BACK
	if screen==Screen.ABOUT:
		return ABOUT_BACK
	if screen==Screen.PROLOGUE:
		return PROLOGUE_BACK
	return BACK if screen in [Screen.BRIEF,Screen.RETRY,Screen.VICTORY,Screen.FINAL,Screen.RESULTS,Screen.BASE,Screen.TASK] else SUB_BACK

func press(p: Vector2) -> void:
	if screen==Screen.SETTINGS:
		settings.press(p)
		return
	if screen==Screen.ALBUM:
		if album:
			album.press(p)
		return
	if base_task>=0:
		if BASE_TASK_OK.has_point(p):
			ui()
			complete_base_task(base_task)
		elif BASE_TASK_CLOSE.has_point(p) or not BASE_TASK_PANEL.has_point(p):
			ui()
			base_task = -1
			queue_redraw()
		return
	if prize:
		if PRIZE_GO.has_point(p):
			ui()
			prize = false
			if prize_item>=0 or prize_chest:
				show_screen(Screen.HANGAR)
				if prize_item>=0:
					select_item(prize_item)
				else:
					tab = 1
			queue_redraw()
		elif (prize_item>=0 or prize_chest) and PRIZE_OK.has_point(p):
			ui()
			back()
		return
	if screen==Screen.CREATOR:
		if donate_open:
			creator_press(p)
			return
		if not status_open and CREDIT_BOX.has_point(p):
			ui()
			show_screen(Screen.ABOUT)
		elif not status_open and ALBUM_BOX.has_point(p):
			ui()
			open_album(Screen.CREATOR)
		elif not status_open and back_box().has_point(p):
			ui()
			home()
		else:
			creator_press(p)
		return
	if screen==Screen.ABOUT:
		about_press(p)
		return
	if screen==Screen.HOME:
		if CREATOR.has_point(p):
			ui()
			show_screen(Screen.CREATOR)
			return
		for j: int in 4:
			if TOP[j].has_point(p):
				sound.cue(ArenaPowers.Sound.UI)
				show_screen(DEST[j])
				return
		for j: int in 4:
			if [HANGAR,BASE,REWARDS,HELP][j].has_point(p):
				sound.cue(ArenaPowers.Sound.UI)
				show_screen([Screen.HANGAR,Screen.BASE,Screen.TROPHIES,Screen.HELP][j])
				return
		if base_hub and base_hub.task_hit(p):
			open_base_task(base_hub.next_task())
			return
		if base_hub and base_hub.table_hit(p):
			base_hub.speak()
			ui()
			return
		if CAMPAIGN.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			if save.data.prologue_seen:
				show_screen(Screen.MAP)
			else:
				start_prologue()
		elif FREE.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			play(-1)
		elif EXIT.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			back()
		elif SETTINGS.has_point(p):
			ui()
			show_screen(Screen.SETTINGS)
	elif screen==Screen.HELP:
		if guide_press(p,sound):
			home()
	elif screen==Screen.VICTORY and SHOP.has_point(p) and victory_return_target()>=0:
		ui()
		show_screen(victory_return_target())
		return
	elif screen==Screen.RETRY and SHOP.has_point(p):
		ui()
		show_screen(Screen.HANGAR)
	elif screen==Screen.HANGAR and reveal>=0:
		shop_input(p,false)
	elif screen not in [Screen.PROLOGUE, Screen.SEASON_INTRO] and back_box().has_point(p):
		sound.cue(ArenaPowers.Sound.UI)
		back()
	elif screen==Screen.HANGAR or screen==Screen.BASE:
		shop_input(p,screen==Screen.BASE)
	elif screen==Screen.PILOT:
		if PREV.has_point(p) or MORE.has_point(p):
			ui()
			page = 1-page
			queue_redraw()
	elif screen==Screen.TROPHIES or screen==Screen.STARS:
		var stellar := screen==Screen.STARS
		if OTHER.has_point(p):
			ui()
			show_screen(Screen.TROPHIES if stellar else Screen.STARS)
		for j: int in (4 if stellar else 7):
			if claim_box(stellar,j).has_point(p) and ready_prize(stellar,j):
				ui()
				award(j,stellar)
	elif screen==Screen.PROLOGUE:
		if PROLOGUE_BACK.has_point(p) or PROLOGUE_SKIP.has_point(p):
			ui()
			finish_prologue()
		elif PROLOGUE_NEXT.has_point(p):
			ui()
			advance()
	elif screen==Screen.MAP:
		if MODE_NORMAL.has_point(p) or MODE_TITAN.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			set_titan(MODE_TITAN.has_point(p))
			return
		if PROLOGUE_BOX.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			start_prologue(true)
			return
		for i: int in 5:
			if region(i).has_point(p) and biome_open(i):
				sound.cue(ArenaPowers.Sound.UI)
				sector = i
				if int(save.data.seasons_seen_mask)&(1<<i):
					show_screen(Screen.STAGES)
				else:
					open_season(i,false)
				return
	elif screen==Screen.STAGES:
		if MODE_NORMAL.has_point(p) or MODE_TITAN.has_point(p):
			sound.cue(ArenaPowers.Sound.UI)
			set_titan(MODE_TITAN.has_point(p))
			return
		if SEASON_CARD.has_point(p):
			ui()
			open_season(sector,true)
			return
		var titan_view: bool = bool(save.data.titan_mode) and save.titan_unlocked(sector)
		for j: int in 6:
			if slot(j).has_point(p) and save.available(sector,j,titan_view):
				sound.cue(ArenaPowers.Sound.UI)
				brief(sector,j)
				return
	elif screen==Screen.SEASON_INTRO:
		if SEASON_START.has_point(p):
			ui()
			finish_season_intro()
		elif INTRO_BACK.has_point(p):
			ui()
			back()
	elif screen==Screen.BRIEF and SKIP.has_point(p):
		ui()
		card = 0
		show_screen(Screen.TASK)
	elif screen in [Screen.RETRY,Screen.RESULTS,Screen.VICTORY,Screen.FINAL,Screen.BRIEF,Screen.TASK] and NEXT.has_point(p):
		sound.cue(ArenaPowers.Sound.UI)
		advance()

func slot(j: int) -> Rect2:
	return Rect2(48+(j%3)*400,176+floori(j/3.0)*204,380,190)

func progress_bar() -> void:
	var total := save.stars()
	line(str(total)+" / 90 ★",39,62,193,32,GOLD)
	var full := 704.0
	draw_rect(Rect2(261,41,full,12),Color("274267"))
	draw_rect(Rect2(261,41,full*total/90.0,12),GOLD)
	for j: int in SaveManager.MILESTONES.size():
		var step: int = SaveManager.MILESTONES[j]
		var x := 261+full*step/90.0
		var shade := GOLD if total>=step else PALE
		draw_circle(Vector2(x,47),10,shade)
		line(str(step)+"★ "+Loc.t(SaveManager.TEASERS[j]),261+j*172,90,170,19,shade)

func stamp(x: float, y: float, width: float, won: int) -> void:
	for j: int in 3:
		line("★",x+width*0.5-90+60*j,y,60,46,GOLD if j<won else Color("4c6386"))

func lock_at(center: Vector2) -> void:
	draw_arc(center-Vector2(0,7),14,PI,TAU,24,PALE,6,true)
	panel(Rect2(center-Vector2(21,8),Vector2(42,34)),Color("253952"),PALE,6)
	draw_circle(center+Vector2(0,8),5,PALE)

func titan_here() -> bool:
	return bool(save.data.titan_mode) and save.titan_unlocked(sector)

func goal_text(i: int, j: int, titan: bool = false) -> String:
	var kills: int = Mission.titan_value(Mission.HUNT_KILLS[i]) if titan else Mission.HUNT_KILLS[i]
	var cars: int = Mission.titan_value(Mission.CONVOY_CARS[i]) if titan else Mission.CONVOY_CARS[i]
	var rings: int = Mission.titan_value(Mission.RING_GOALS[i]) if titan else Mission.RING_GOALS[i]
	var energy: int = Mission.titan_value(Mission.NEED[i]) if titan else Mission.NEED[i]
	match j:
		0:
			return Loc.tf("Ур. %d и %d %s",[Mission.HUNT_LEVEL[i],kills,Loc.t(["врагов","срезов хвоста","врагов","срезов хвоста","врагов"][i])])
		1:
			return Loc.tf("Срежь %d вагонов конвоя",[cars])
		2:
			return Loc.tf("Ур. %d и %d колец",[Mission.RING_LEVEL[i],rings])
		3:
			return Loc.tf("Спаси и проводи %d малышей",[Mission.ESCORT_GOALS[i]])
		4:
			return Loc.tf("Ур. %d и %d энергии Стража",[Mission.WAR_LEVEL[i],Mission.GUARD_NEED[i]])
	return Loc.tf("Ур. %d и %d энергии портала",[Mission.WAR_LEVEL[i],energy])

func map_view() -> void:
	progress_bar()
	if screen==Screen.MAP:
		for j: int in 5:
			var box := region(j)
			var x := box.position.x
			var unlocked := save.open(j*6) or (bool(save.data.titan_mode) and save.titan_unlocked(j))
			var c := Mission.TINT[j] if unlocked else Color("7a90ac")
			panel(box,INK.lerp(c,0.11),c)
			line(Loc.t("БИОМ ")+str(j+1),x,188,230,30,c)
			draw_texture_rect(MissionView.TITANS[j],Rect2(x+34,209,162,130),false,Color.WHITE if unlocked else Color("526079"))
			if not unlocked:
				lock_at(Vector2(x+115,270))
			line(Mission.BIOME[j] if j!=4 else "Цитадель Леонида",x+8,371,214,24)
			line(Mission.BOSS[j],x+9,401,212,21,c)
			line(Mission.FEATURES[j],x+5,430,220,19,CYAN)
			var tally := 0
			for k: int in 6:
				tally += int(save.data.stage_stars[6*j+k])
			line(str(tally)+" / 18 ★" if unlocked else "ЗАКРЫТО",x+9,460,212,26,GOLD if unlocked else PALE)
			line(Loc.t("Спасён · " if save.data.rescued_mask & (1<<j) else "Спасти · ")+Loc.t(Mission.RESCUE[j]),x+8,514,216,22,PALE)
		line("Пройди этап, чтобы открыть следующий",48,574,790,19,PALE,true)
		button(PROLOGUE_BOX,"ПРОЛОГ",CYAN,false,22)
		mode_switch(false)
	else:
		var titan_view: bool = bool(save.data.titan_mode) and save.titan_unlocked(sector)
		line(Loc.t(Mission.BIOME[sector])+"    •    "+Loc.t(Mission.FEATURES[sector]),0,160,1280,33)
		for j: int in 6:
			var id := sector*6+j
			var box := slot(j)
			var x := box.position.x
			var y := box.position.y
			var unlocked := save.available(sector,j,titan_view)
			var c := Mission.TINT[sector] if unlocked else Color("566e91")
			panel(box,INK.lerp(c,0.12),c)
			line(str(sector+1)+"-"+str(j+1),x+16,y+40,140,30,c,true)
			var won: int = int((save.data.titan_stars if titan_view else save.data.stage_stars)[id])
			var lit: Color = stage_star_color(titan_view)
			var dim: Color = Color("5c2a44") if titan_view else Color("4c6386")
			for k: int in 3:
				line("★",x+262+k*36,y+38,36,30,lit if k<won else dim)
			line(stage_title(sector,j),x+14,y+86,352,28,FONT_COLOR,true)
			line(goal_text(sector,j,titan_view),x+14,y+114,352,18,PALE,true)
			if unlocked:
				button(Rect2(x+40,y+128,300,54),"ИГРАТЬ",c,true,24)
			else:
				lock_at(Vector2(x+190,y+154))
		button(SEASON_CARD,"ЗАСТАВКА СЕЗОНА",CYAN,false,18)
		line("Для 3★ сохрани 3 сердца, открой яйцо или уложись во время",350,630,500,21,GOLD)
		line("Открой все яйца по очереди, чтобы спасти малышей",350,656,500,19,PALE)
		mode_switch(true)

func mode_switch(stages: bool) -> void:
	var on: bool = bool(save.data.titan_mode)
	var can: bool = save.titan_unlocked(sector) if stages else save.any_titan()
	if not can:
		on = false
	line("РЕЖИМ СЛОЖНОСТИ:",872,596,336,16,PALE,true)
	button(MODE_NORMAL,"ОБЫЧНЫЙ",PALE if on else GOLD,not on,22)
	button(MODE_TITAN,"ТИТАН",RUBY if can else Color("56606e"),on,22)
	if can and not on:
		draw_rect(MODE_TITAN.grow(3.0),Color(RUBY,0.30),false,2.0)
		if not stages:
			line("×1.5 наград · сложнее",564,626,296,18,RUBY)
	if on and stages:
		line(Loc.tf("★ Титана: %d / 18",[titan_sector_stars()]),0,596,872,18,RUBY)

func titan_sector_stars() -> int:
	var total := 0
	for k: int in 6:
		total += int(save.data.titan_stars[sector*6+k])
	return total

func dashboard() -> void:
	var d := save.data
	var rank := RunGoals.rank_for(d.trophies)
	var cap: int = RunGoals.CUPS[mini(rank+1,6)]
	var base: int = RunGoals.CUPS[rank]
	var ratio := clampf(float(d.trophies-base)/maxi(1,cap-base),0,1) if rank<6 else 1.0
	for r: Rect2 in TOP:
		panel(r,Color("0c1e39"),Color("32648c"))
		line("›",r.end.x-36,87,32,36,CYAN)
	insignia(rank,49,32,55)
	line(RunGoals.RANKS[rank],109,64,257,26,GOLD,true)
	line(str(d.trophies)+" / "+str(cap)+Loc.t(" кубков") if rank<6 else str(d.trophies)+Loc.t(" кубков"),109,94,240,20,PALE,true)
	draw_rect(Rect2(68,108,297,7),Color("2a4366"))
	draw_rect(Rect2(68,108,297*ratio,7),GOLD)
	line(Loc.t("ПИЛОТ  •  УР. ")+str(d.pilot_level),398,66,300,25,CYAN)
	line(str(d.xp)+" XP",398,103,300,22,PALE)
	line("ЗВЁЗДЫ",713,66,204,21,PALE)
	line(str(save.stars())+" / 90 ★",713,106,204,29,GOLD)
	line("АНГАР",943,66,256,21,PALE)
	line(balance_text(),943,106,256,29,GOLD)
	if save.failed:
		line("Не удалось сохранить прогресс",0,601,1280,21,Color("ff7c68"))

func results_view() -> void:
	var d := save.data
	line("ИТОГИ АРЕНЫ",0,90,1280,52,GOLD)
	panel(Rect2(69,140,1142,349),Color("102340"),CYAN)
	line(Loc.t("МЕСТО  № ")+str(payout.place),94,234,420,53,GOLD)
	line(Loc.t("Макс. уровень  ")+str(payout.best),94,316,420,32)
	line(Loc.t("Побед  ")+str(payout.kills)+Loc.t("     Контрактов  ")+str(payout.contracts),94,404,420,28,PALE)
	line(RunGoals.RANKS[RunGoals.rank_for(d.trophies)],550,225,618,39,CYAN)
	line(Loc.tf("Кубки   %d  (%+d)",[d.trophies,payout.cups]),552,295,615,34,GOLD)
	line(Loc.tf("Монеты  +%d      Опыт  +%d XP",[payout.coins,payout.xp]),552,361,615,29)
	line(Loc.tf("Пилот Ур. %d    •    %d XP",[d.pilot_level,d.xp]),552,426,615,26,PALE)
	if payout.dead:
		line(Loc.t("Причина: ")+Loc.t(payout.last_cause),70,541,1140,29,GOLD)
	button(NEXT,"ЕЩЁ РАЗ!",GOLD,true,32)

func spawn_firework_burst(index: int) -> void:
	var origin_pos: Vector2 = BURST_POS[index]
	var base_col: Color = BURST_COL[index]
	var start: int = index*15
	for j: int in 15:
		var i: int = start+j
		var angle: float = TAU*float(j)/15.0+float(index)*0.37
		var speed: float = 155.0+float(j%3)*44.0
		fx_pos[i] = origin_pos
		fx_vel[i] = Vector2.from_angle(angle)*speed+Vector2(0,-18)
		fx_life[i] = 0.95+float(j%2)*0.22
		fx_ttl[i] = fx_life[i]
		fx_col[i] = base_col.lerp(GOLD,float(j%4)*0.08)

func celebrate_fireworks(bursts: int = 4) -> void:
	firework_total = clampi(bursts,1,4)
	firework_burst = 0
	firework_clock = 0.0
	firework_active = true
	for i: int in FX_COUNT:
		fx_ttl[i] = 0.0
	queue_redraw()

func stop_fireworks() -> void:
	firework_active = false
	firework_total = 0
	firework_burst = 0
	firework_clock = 0.0
	for i: int in FX_COUNT:
		fx_ttl[i] = 0.0

func draw_fireworks_overlay() -> void:
	draw_set_transform(origin,0,Vector2.ONE*factor)
	for i: int in FX_COUNT:
		if fx_ttl[i] > 0.0:
			var ratio: float = clampf(fx_ttl[i]/fx_life[i],0.0,1.0)
			draw_line(fx_pos[i],fx_pos[i]-fx_vel[i]*0.055,Color(fx_col[i],0.55*ratio),3.0,true)
			draw_circle(fx_pos[i],4.5+7.0*ratio,Color(fx_col[i],0.16*ratio))
			draw_circle(fx_pos[i],2.2+4.0*ratio,Color(fx_col[i],clampf(ratio*1.25,0.0,1.0)))

func _process(dt: float) -> void:
	guide_clock += dt
	if arena and arena.tutorial_completed and not bool(save.data.tutorial_done):
		save.data.tutorial_done = true
		save.save()
	if weather.visible:
		weather.advance(dt,save.data.settings.graphics_mode!=1)
	var animation: bool = star_parade_active or firework_active
	if star_parade_active:
		star_parade_time += dt
		while star_parade_fired < star_got and star_parade_time >= 0.35*float(star_parade_fired+1):
			var k: int = star_parade_fired
			var pitch: float = 1.0
			if k == 1:
				pitch = 1.15
			elif k == 2:
				pitch = 1.32
			sound.play_cue(ArenaPowers.Sound.STAR_POP,pitch)
			star_born[k] = star_parade_time
			star_parade_fired += 1
		for j: int in 3:
			if j < star_parade_fired:
				var u: float = star_parade_time-star_born[j]
				var pop_scale: float = 1.0
				if u < 0.34:
					pop_scale = lerpf(0.001,1.0,clampf(u/0.16,0.0,1.0))+0.22*sin(PI*clampf(u/0.34,0.0,1.0))
				star_icons[j].scale = Vector2.ONE*maxf(0.001,pop_scale)
		if star_parade_fired >= star_got and star_parade_time >= 0.35*float(star_got)+0.36:
			star_parade_active = false
			for j: int in star_got:
				star_icons[j].scale = Vector2.ONE
	if firework_active:
		firework_clock += dt
		while firework_burst < firework_total and firework_clock >= 0.30*float(firework_burst):
			spawn_firework_burst(firework_burst)
			sound.play_cue(ArenaPowers.Sound.FIREWORK,1.0+0.03*float(firework_burst))
			firework_burst += 1
		var alive := false
		for i: int in FX_COUNT:
			if fx_ttl[i] > 0.0:
				fx_ttl[i] -= dt
				if fx_ttl[i] > 0.0:
					fx_vel[i].y += 260.0*dt
					fx_pos[i] += fx_vel[i]*dt
					alive = true
		if not alive and firework_burst >= firework_total:
			firework_active = false
	if animation or star_parade_active or firework_active:
		queue_redraw()

func show_wallet() -> bool:
	return screen in [Screen.MAP,Screen.STAGES,Screen.TROPHIES,Screen.STARS,Screen.HANGAR] and not prize and reveal<0 and not status_open and not donate_open and base_task<0

func _draw() -> void:
	previews.visible = screen==Screen.HANGAR and tab==3
	previews.position = origin
	previews.scale = Vector2.ONE*factor
	if screen==Screen.ALBUM:
		return
	content()
	if screen in [Screen.HOME,Screen.PLAY,Screen.CREDITS]:
		return
	if prize:
		presentation()
	if show_wallet():
		wallet()
	if firework_active:
		draw_fireworks_overlay()

func content() -> void:
	if screen==Screen.PLAY or screen==Screen.CREDITS:
		return
	if screen==Screen.HOME:
		draw_set_transform(origin,0,Vector2.ONE*factor)
		dashboard()
		home_content()
		if base_task>=0:
			base_task_modal()
		return
	var i: int = maxi(0,sector) if screen!=Screen.MAP else 0
	var tint: Color = Mission.TINT[i]
	draw_rect(get_viewport_rect(),INK)
	draw_set_transform(origin,0,Vector2.ONE*factor)
	var full_scene: bool = screen in [Screen.PROLOGUE,Screen.SEASON_INTRO,Screen.FINAL]
	if scene_art!=null:
		if screen==Screen.BRIEF:
			paint_scene(Color(1,1,1,0.28))
		elif full_scene:
			paint_scene()
	if not full_scene:
		for j: int in 190:
			draw_circle(Vector2((j*709)%1920-320,(j*j*137)%749),1+j%3,Color(PALE,0.12+j%4*0.1))
	if screen==Screen.SETTINGS:
		return
	if screen==Screen.HELP:
		manual()
		return
	if screen not in [Screen.PROLOGUE,Screen.SEASON_INTRO,Screen.FINAL,Screen.ABOUT,Screen.ALBUM]:
		var back_label: String = "К ЭТАПАМ" if screen in [Screen.BRIEF,Screen.TASK] else ("К БИОМАМ" if screen==Screen.STAGES else "В МЕНЮ")
		button(back_box(),back_label,PALE)
	if screen in [Screen.PROLOGUE,Screen.SEASON_INTRO,Screen.FINAL,Screen.BRIEF]:
		match screen:
			Screen.PROLOGUE: prologue(tint)
			Screen.SEASON_INTRO: season_intro()
			Screen.FINAL: final_view()
			_: comic(i,tint)
		return
	var axis := EMBLEM_CENTER
	for j: int in 7:
		draw_arc(axis,229+49*j,j*0.7,TAU-0.18+j*0.7,120,Color(tint,0.21-j*0.024),3,true)
	if screen>=Screen.TROPHIES:
		match screen:
			Screen.TROPHIES,Screen.STARS: rewards(screen==Screen.STARS)
			Screen.PILOT: pilot_card()
			Screen.CREATOR: creator_view()
			Screen.ABOUT: about_view()
			Screen.ALBUM: return
			_: workshop(screen==Screen.BASE)
		return
	if screen==Screen.MAP or screen==Screen.STAGES:
		map_view()
		return
	if screen==Screen.RESULTS:
		results_view()
		return
	if screen==Screen.TASK:
		task_card()
		return
	var retry := screen==Screen.RETRY
	var boss_win: bool = stage==5 and not retry and not played_titan
	line(victory_title(),50,94,900,46,tint,true)
	panel(Rect2(48,137,413,413),INK,tint)
	panel(Rect2(485,137,738,390),Color("102340"),Color("32648c"))
	earned.position = origin+Vector2(782,284)*factor
	earned.scale = Vector2.ONE*factor
	if not retry and stage==5:
		draw_texture_rect_region(DINO_ATLAS,Rect2(102,176,306,306),Rect2(sector*96,0,96,96))
		line("СПАСЁН!",92,514,326,32,GOLD)
	else:
		draw_texture_rect(FACES[0 if retry else 1],Rect2(56,145,397,397),false)
	line(Loc.t("Награды сохранены") if retry else (Loc.t(Mission.RESCUE[i])+Loc.t(" на свободе!") if stage==5 else Loc.t(stage_title(i,stage))+Loc.t(" · Победа!")),510,234,690,39,tint)
	if payout.get("welcome_gift",false):
		line("Екатерина прислала ключ! Открой сундук в Ангаре.",510,280,690,23,GOLD)
	elif boss_win:
		line("На Базе открылось новое Дело!",510,280,690,26,GOLD)
		if sector<4:
			line("Следующий сезон уже ждёт!",510,314,690,23,PALE)
		else:
			line("Отряд возвращается домой — к чаю!",510,314,690,23,PALE)
	elif stage==5 and played_titan:
		line(Loc.tf("★ Титана: +%d   •   Награда ×1.5",[payout.fresh]),510,280,690,24,RUBY)
	if retry:
		line(Loc.t("Причина: ")+Loc.t(payout.last_cause),509,278,689,29,GOLD)
		var phrase: String = Loc.t(TAUNTS[posmod(save.data.losses-1,4)])
		line(phrase.get_slice("\n",0),509,328,689,30,PALE)
		line(phrase.get_slice("\n",1),509,368,689,30,PALE)
		button(SHOP,"В АНГАР!",GOLD,true,30)
		if affordable():
			badge(SHOP,"!")
	elif screen==Screen.VICTORY:
		var target: int = victory_return_target()
		if target>=0:
			button(SHOP,"НА БАЗУ!" if target==Screen.HOME else "В АНГАР!",GOLD,true,30)
			badge(SHOP,"!")
	line(Loc.tf("+%d монет      +%d XP      %d кр.",[payout.coins,payout.xp,payout.score]),510,426,690,32,GOLD)
	if played_titan:
		line(Loc.tf("Звёзды Титана   %d / 90   •   Новых   +%d",[save.titan_star_total(),payout.fresh]),510,485,690,21,RUBY)
	else:
		line(Loc.tf("Всего звёзд   %d / 90   •   Бонус за новые   +%d мон.",[save.stars(),payout.fresh*15]),510,485,690,21,PALE)
	var next_label: String = victory_next_label()
	button(NEXT,next_label,tint,true,34)
	if save.failed:
		line("Ошибка записи прогресса",500,690,688,22,Color("ff6f56"))

func victory_title() -> String:
	if screen==Screen.RETRY:
		return Loc.t("СЕГОДНЯ НЕ ТВОЙ ДЕНЬ...")
	if stage==5 and not played_titan:
		return Loc.tf("СЕЗОН %d ЗАВЕРШЁН!",[sector+1])
	if played_titan:
		return Loc.t("ЭТАП ТИТАНА ПРОЙДЕН!")
	return Loc.t("ЭТАП ПРОЙДЕН!")

func victory_return_target() -> int:
	if screen!=Screen.VICTORY or stage>=5:
		return -1
	if base_hub and base_hub.next_task()>=0:
		return Screen.HOME
	if bool(payout.get("welcome_gift",false)) or affordable():
		return Screen.HANGAR
	return -1

func victory_next_label() -> String:
	if screen==Screen.RETRY:
		return Loc.t("ЕЩЁ РАЗ!")
	if played_titan:
		return Loc.t("К ЭТАПАМ") if stage==5 else Loc.t("СЛЕДУЮЩИЙ ЭТАП")
	if stage==5:
		return Loc.tf("К СЕЗОНУ %d  ›",[sector+2]) if sector<4 else Loc.t("СЛЕДУЮЩИЙ ЭТАП")
	return Loc.t("СЛЕДУЮЩИЙ ЭТАП")

func stage_star_color(titan_view: bool) -> Color:
	return RUBY if titan_view else GOLD

func home_content() -> void:
	creator_panel()
	button(CAMPAIGN,"КАМПАНИЯ (5 СЕЗОНОВ)",GOLD,true,27)
	button(FREE,"СВОБОДНАЯ АРЕНА",CYAN,false,27)
	button(HANGAR,"АНГАР",CYAN,true,28)
	if affordable():
		badge(HANGAR,"!")
	var found := total_dinos()
	button(BASE,Loc.tf("ДИНО-БАЗА (%d/10)",[found]),GOLD,false,21)
	if dino_alert():
		badge(BASE,"!")
	button(REWARDS,"НАГРАДЫ",GOLD,false,21)
	if available()>0:
		badge(REWARDS,str(available()))
	button(HELP,"? КАК ИГРАТЬ",PALE,false,20)
	panel(SETTINGS,Color("102541"),CYAN)
	draw_texture_rect(settings.GEAR_ICON,Rect2(SETTINGS.position.x+12,SETTINGS.position.y+19,36,36),false)
	line("НАСТРОЙКИ",SETTINGS.position.x+46,SETTINGS.position.y+44,112,21,CYAN)
	button(EXIT,"ВЫХОД",PALE,false,21)
	home_guide()
	if save.failed:
		line("Не удалось сохранить прогресс",0,601,1280,21,Color("ff7c68"))

func home_guide_hint() -> Dictionary:
	if save.stars()==0:
		return {"rect": CAMPAIGN, "text": Loc.t("Нажми, чтобы начать первый вылет!")}
	if bool(save.data.welcome_gift_done) and int(save.data.free_chests)>0 and save.data.inventory.is_empty():
		return {"rect": HANGAR, "text": Loc.t("Екатерина подарила ключ! Открой сундук!")}
	if int(save.data.rescued_mask)!=0 and int(save.data.active_companion)==-1:
		return {"rect": BASE, "text": Loc.t("Выбери боевого Спутника!")}
	return {}

func guide_box_clear(box: Rect2, target: Rect2) -> bool:
	if box.position.x<0.0 or box.position.y<0.0 or box.end.x>1280.0 or box.end.y>=600.0:
		return false
	if box.intersects(target):
		return false
	return base_hub.bubble_clear(box)

func home_guide_box(target: Rect2, text: String) -> Rect2:
	var tw: float = ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	var box_w: float = clampf(maxf(target.size.x,tw+28.0),260.0,520.0)
	var box_x: float = clampf(target.get_center().x-box_w*0.5,24.0,1256.0-box_w)
	var fallback := Rect2(box_x,target.position.y-62.0,box_w,46.0)
	for attempt: int in 6:
		var box := Rect2(box_x,target.position.y-62.0-attempt*58.0,box_w,46.0)
		if guide_box_clear(box,target):
			return box
	return fallback

func home_guide() -> void:
	if base_task>=0 or status_open or prize:
		return
	var hint: Dictionary = home_guide_hint()
	if hint.is_empty():
		return
	var target: Rect2 = hint.rect
	var box: Rect2 = home_guide_box(target,hint.text)
	var pulse: float = 0.5+0.5*sin(guide_clock*3.6)
	draw_rect(target.grow(4.0+2.0*pulse),Color(GOLD,0.38+0.42*pulse),false,3.0)
	draw_style_box(guide_style,box)
	line(hint.text,box.position.x+8,box.position.y+30,box.size.x-16,20,GOLD)

func base_task_modal() -> void:
	if base_task<0 or base_hub==null:
		return
	draw_rect(Rect2(-640,-360,2560,1440),Color("050c20e8"))
	panel(BASE_TASK_PANEL,Color("0b1c38"),GOLD,24)
	draw_texture_rect_region(base_hub.DECOR,Rect2(344,198,56,56),Rect2(base_task*96,0,96,96))
	line(Loc.tf("ДЕЛО #%d из 15  •  Выполнено: %d / 15",[base_task+1,base_hub.completed_tasks()]),412,236,480,24,GOLD,true)
	line(base_hub.TASKS[base_task].title,336,272,600,26,FONT_COLOR,true)
	var y := 318
	for row: String in base_hub.desc_lines[base_task]:
		line(row,336,y,600,22,PALE,true)
		y += 28
	var reward: String = Loc.t("Награда: +40 монет  •  +40 XP")
	if (base_task+1)%5==0:
		reward += Loc.t("  •  +1 Обычный ключ")
	line(reward,336,420,600,22,GOLD,true)
	line("Дело навсегда оживит Базу тёплыми огнями и деталями.",336,448,600,18,PALE,true)
	button(BASE_TASK_OK,"ВЫПОЛНИТЬ!",GOLD,true,30)
	line("×",BASE_TASK_CLOSE.position.x+13,BASE_TASK_CLOSE.position.y+38,30,34,PALE)

func season_seen(i: int) -> bool:
	var s: int = clampi(i,0,4)
	return (int(save.data.seasons_seen_mask)&(1<<s))!=0 or save.sector_stars(s)>0

func season_start_label() -> String:
	return Loc.t("К ЭТАПАМ  ›" if season_seen(sector) else "НАЧАТЬ СЕЗОН  ›")

func season_intro() -> void:
	var tint: Color = Mission.TINT[clampi(sector,0,4)]
	draw_rect(SEASON_BAND,Color("050c20d8"))
	draw_rect(Rect2(SEASON_BAND.position.x,SEASON_BAND.position.y,SEASON_BAND.size.x,3),Color(tint,intro_alpha))
	var parts: PackedStringArray = Loc.t(SEASON_TITLES[clampi(sector,0,4)]).split(" — ")
	line(Loc.tf("СЕЗОН %d · %s",[clampi(sector,0,4)+1,parts[0]]),64,636,740,28,Color(GOLD,intro_alpha),true)
	if parts.size()>1:
		line(parts[1],64,676,740,23,Color(tint,intro_alpha),true)
	button(SEASON_START,season_start_label(),tint,true,30)
	button(INTRO_BACK,"‹ НАЗАД",PALE,false,22)
	if intro_alpha<0.99:
		draw_rect(Rect2(0,0,1280,720),Color(0.02,0.03,0.08,0.25*(1.0-intro_alpha)))

func final_view() -> void:
	var tint: Color = Mission.TINT[4]
	draw_rect(Rect2(36,24,620,58),Color("050c20c4"))
	line("ДИНО-ЗЕМЛЯ СПАСЕНА!",44,66,604,42,tint,true)
	draw_rect(Rect2(0,560,1280,160),Color(0.02,0.04,0.10,0.88))
	draw_rect(Rect2(0,560,1280,3),GOLD)
	line("Леонид:",44,588,300,24,GOLD,true)
	var rows: PackedStringArray = Loc.t(DEFEAT).split("\n")
	var y := 612
	for row: String in rows:
		line(row,44,y,544,21,FONT_COLOR,true)
		y += 22
	line(Loc.tf("+%d мон.   +%d XP",[payout.coins,payout.xp]),44,684,544,22,GOLD,true)
	earned.visible = true
	earned.position = origin+Vector2(1004,494)*factor
	earned.scale = Vector2.ONE*factor*0.56
	button(NEXT,"ФИНАЛ И ТИТРЫ  ›",GOLD,true,31)
	if save.failed:
		line("Ошибка записи прогресса",500,690,688,22,Color("ff6f56"))

func comic(i: int,tint: Color) -> void:
	var chapter := i*6+stage
	var frames: Array = STORIES[chapter]
	var who: int = frames[card][0]
	var words: PackedStringArray = Loc.t(frames[card][1]).split("\n")
	var color: Color = [Color("ff8368"),GOLD,CYAN,Color("65bcff"),Color("e797ff"),Color("69ffa4"),Color("ffd491")][who]
	line(Loc.tf("ГЛАВА %d · %s",[chapter+1,Loc.t(BOOK.TITLES[chapter])]),47,76,924,44,tint,true)
	panel(Rect2(48,121,407,422),Color("112648"),color,32)
	draw_texture_rect(FACES[who],Rect2(56+comic_shift*96.0,129,391,391),false)
	button(Rect2(65,480,373,66),Loc.t(NAMES[who]),color,true,29)
	var paper := Color("fff7dd")
	panel(Rect2(506,139,710,317),paper,color,54)
	draw_colored_polygon(PackedVector2Array([Vector2(514,248),Vector2(450,299),Vector2(514,303)]),color)
	draw_colored_polygon(PackedVector2Array([Vector2(522,246),Vector2(458,296),Vector2(522,301)]),paper)
	for j: int in words.size():
		line(words[j],537,310+(j-(words.size()-1)*0.5)*57,648,34,INK)
	line(Loc.tf("Кадр %d / %d",[card+1,frames.size()]),507,508,175,25,color)
	line(goal_text(i,stage,titan_here())+"  •  "+str(Mission.LIMIT_SECONDS[stage])+Loc.t(" с"),698,508,518,24,PALE)
	button(SKIP,"Пропустить",PALE,false,24)
	button(NEXT,"ДАЛЕЕ  ›" if card+1<frames.size() else "К ЗАДАЧЕ!",tint,true,33)

func prologue(tint: Color) -> void:
	var frames: Array = BOOK.PROLOGUE
	var who: int = frames[card][0]
	var words: PackedStringArray = Loc.t(frames[card][1]).split("\n")
	var color: Color = [Color("ff8368"),GOLD,CYAN,Color("65bcff"),Color("e797ff"),Color("69ffa4"),Color("ffd491")][who]
	draw_rect(Rect2(34,20,690,52),Color("050c20b8"))
	line("ПРОЛОГ · ОТРЯД СОБИРАЕТСЯ",46,58,666,36,tint,true)
	draw_rect(Rect2(1000,22,246,48),Color("050c20b8"))
	line(Loc.tf("Кадр %d / %d",[card+1,frames.size()]),1004,56,238,26,color)
	draw_rect(PROLOGUE_BAND,Color(0.02,0.04,0.10,0.86))
	draw_rect(Rect2(PROLOGUE_BAND.position.x,PROLOGUE_BAND.position.y,PROLOGUE_BAND.size.x,3),Color(color,0.85))
	var shake := Vector2(sin(alarm_flash*44.0)*9.0,cos(alarm_flash*37.0)*7.0)*alarm_flash
	var portrait := Rect2(44+comic_shift*22.0+shake.x,550+shake.y,82,82)
	panel(portrait.grow(4),Color("112648"),color,16)
	draw_texture_rect(FACES[who],portrait,false)
	panel(Rect2(142,514,280,32),color,color,12)
	line(Loc.t(NAMES[who]),150,537,264,19,INK)
	var paper := Color("fff7dd")
	panel(Rect2(142,550,1090,84),paper,color,24)
	draw_colored_polygon(PackedVector2Array([Vector2(142,584),Vector2(126,592),Vector2(142,602)]),color)
	var n: int = words.size()
	var top: float = 550.0+(84.0-n*26.0)*0.5+19.0
	for j: int in n:
		line(words[j],162,top+j*26.0,1050,24,INK)
	button(PROLOGUE_BACK,"В МЕНЮ",PALE,false,23)
	button(PROLOGUE_SKIP,"Пропустить",PALE,false,23)
	var final_label: String = "НА БАЗУ  ›" if int(save.data.stats.runs)==0 and save.stars()==0 and not prologue_from_map else "К МАРШРУТУ!"
	button(PROLOGUE_NEXT,"ДАЛЕЕ  ›" if card+1<frames.size() else final_label,tint,true,28)
	if alarm_flash>0:
		draw_rect(Rect2(0,0,1280,720),Color(1.0,0.08,0.12,0.35*alarm_flash))

func task_card() -> void:
	var tint: Color = Mission.TINT[sector]
	var titan: bool = titan_here()
	line(Loc.tf("ЗАДАЧА ЭТАПА %d-%d · %s",[sector+1,stage+1,Loc.t(Mission.STAGES[stage])]),47,92,1180,44,tint,true)
	panel(Rect2(48,120,1184,424),Color("102340"),Color("32648c"))
	line("УСЛОВИЯ ЭТАПА",84,172,500,28,GOLD,true)
	var goal := ""
	var extra := ""
	match stage:
		0:
			goal = Loc.tf("Цель «%s»: %d",[Loc.t(Mission.HUNT_NAMES[sector]).capitalize() if Loc.is_en() else Mission.HUNT_NAMES[sector],Mission.titan_value(Mission.HUNT_KILLS[sector]) if titan else Mission.HUNT_KILLS[sector]])
			extra = Loc.tf("Уровень: %d",[Mission.HUNT_LEVEL[sector]])
		1:
			goal = Loc.tf("Срезать вагонов конвоя: %d",[Mission.titan_value(Mission.CONVOY_CARS[sector]) if titan else Mission.CONVOY_CARS[sector]])
			extra = Loc.tf("Успеть за %d с",[Mission.LIMIT_SECONDS[stage]])
		2:
			goal = Loc.tf("Замкнуть кольцо вокруг врагов: %d",[Mission.titan_value(Mission.RING_GOALS[sector]) if titan else Mission.RING_GOALS[sector]])
			extra = Loc.tf("Уровень: %d",[Mission.RING_LEVEL[sector]])
		3:
			goal = Loc.tf("Спасти и проводить малышей: %d",[Mission.ESCORT_GOALS[sector]])
			extra = Loc.tf("Успеть за %d с",[Mission.LIMIT_SECONDS[stage]])
		4:
			goal = Loc.tf("Собрать энергии до Стража: %d",[Mission.GUARD_NEED[sector]])
			extra = Loc.tf("Уровень: %d · броня Стража: %d",[Mission.WAR_LEVEL[sector],Mission.GUARD_ARMOR[sector]+(2 if titan else 0)])
		_:
			goal = Loc.tf("Собрать энергии портала: %d",[Mission.titan_value(Mission.NEED[sector]) if titan else Mission.NEED[sector]])
			extra = Loc.tf("Уровень: %d · броня босса: %d",[Mission.WAR_LEVEL[sector],Mission.ARMOR[sector]+(2 if titan else 0)])
	line("1. "+goal,84,232,1112,31,FONT_COLOR,true)
	line("2. "+extra,84,286,1112,31,FONT_COLOR,true)
	line("КАК ВЫПОЛНИТЬ",84,352,1112,28,GOLD,true)
	line(Mission.TASK_HINTS[stage],84,404,1112,33,FONT_COLOR,true)
	line(Loc.t("ЛАНДШАФТ БИОМА: ")+Loc.t(Mission.FEATURES[sector]),84,462,1112,25,CYAN,true)
	line("ТИТАН: 3 сердца (4 с Эгидой), броня +2, боты +18%, награда ×1.5." if titan else "3★: сохрани 3 сердца, открой яйцо или уложись во время этапа.",84,512,1112,21,RUBY if titan else PALE,true)
	button(NEXT,"В БОЙ!",tint,true,36)

