extends "res://src/screen.gd"

signal changed
signal closed
const SEASON = preload("res://src/season_manager.gd")
const GEAR_ICON = preload("res://assets/arena/gear_ui.svg")
const DONE := Rect2(442,595,396,80)
const KEYS := ["music_volume","sfx_volume"]
const LABELS := ["Вибрация","Управление","Графика","Сезон","Счётчик FPS","Язык / Language"]
const LANG_CYCLE := {"auto":"ru","ru":"en","en":"auto"}
const GRAPHICS := ["Авто","Эконом","Ультра"]
var in_battle := false
var opt: Dictionary
var rack: MusicRack
var audio: SoundRack
var dragging := -1
var finger := -1

func open(options: Dictionary, music: MusicRack, sound: SoundRack) -> void:
	opt = options
	rack = music
	audio = sound
	dragging = -1
	layout()
	show()

func slider(i: int) -> Rect2:
	return Rect2(153,219+140*i,382,70)

func step_box(i: int, add: bool) -> Rect2:
	return Rect2(549 if add else 69,219+140*i,70,70)

func toggle(i: int) -> Rect2:
	if i==0:
		return Rect2(69,462,550,80)
	# Five equal rows with equal 10 px gaps, 22 px inset top and bottom of the right panel.
	return Rect2(687,154+(i-1)*81,520,71)

func language_value() -> String:
	if in_battle:
		return "Только в главном меню"
	var chosen: String = str(opt.get("language","auto"))
	if chosen=="ru":
		return "Русский"
	if chosen=="en":
		return "English"
	return "Авто (Русский)" if Loc.active_lang=="ru" else "Auto (English)"

func update_value() -> void:
	opt.music_muted = opt.music_volume<=0.001
	opt.sfx_muted = opt.sfx_volume<=0.001
	if rack:
		rack.volume = opt.music_volume
	audio.volume = opt.sfx_volume
	audio.vibration = opt.vibration
	changed.emit()
	queue_redraw()

func volume_at(i: int, value: float) -> void:
	var v := clampi(roundi(value*20),0,20)/20.0
	if not is_equal_approx(opt[KEYS[i]],v):
		opt[KEYS[i]] = v
		update_value()

func drag(id: int,p: Vector2) -> void:
	if dragging>=0 and finger==id:
		var bar := slider(dragging)
		volume_at(dragging,(p.x-bar.position.x)/bar.size.x)

func release(id: int) -> void:
	if id==finger:
		dragging = -1

func close() -> void:
	dragging = -1
	hide()
	closed.emit()

func press(p: Vector2,id: int = 0) -> void:
	if dragging>=0 and id!=finger:
		return
	dragging = -1
	if DONE.has_point(p):
		audio.cue(ArenaPowers.Sound.UI)
		close()
		return
	for i: int in 2:
		if slider(i).has_point(p):
			dragging = i
			finger = id
			drag(id,p)
		elif step_box(i,false).has_point(p):
			volume_at(i,opt[KEYS[i]]-0.05)
		elif step_box(i,true).has_point(p):
			volume_at(i,opt[KEYS[i]]+0.05)
		else:
			continue
		audio.cue(ArenaPowers.Sound.UI)
		return
	for i: int in 6:
		if toggle(i).has_point(p):
			if i==5:
				if in_battle:
					return
				var chosen: String = str(opt.get("language","auto"))
				opt.language = LANG_CYCLE.get(chosen,"ru")
				Loc.apply(opt.language)
				update_value()
				audio.cue(ArenaPowers.Sound.UI)
				return
			match i:
				0: opt.vibration = not opt.vibration
				1: opt.tap = not opt.tap
				2: opt.graphics_mode = (opt.graphics_mode+1)%3
				3: opt.season_mode = (opt.season_mode+1)%5
				4: opt.debug_hud = not opt.debug_hud
			update_value()
			audio.cue(ArenaPowers.Sound.UI)
			if i==0 and opt.vibration:
				audio.vibe(85)
			return

func handle(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled:
			press(pointer(e),e.index)
		else:
			release(e.index)
	elif e is InputEventScreenDrag:
		drag(e.index,pointer(e))
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			press(pointer(e),-2)
		else:
			release(-2)
	elif e is InputEventMouseMotion:
		drag(-2,pointer(e))

func _draw() -> void:
	if in_battle:
		draw_rect(get_viewport_rect(),INK)
	draw_set_transform(origin,0,Vector2.ONE*factor)
	draw_texture_rect(GEAR_ICON,Rect2(51,37,62,62),false)
	line("НАСТРОЙКИ",134,88,780,48,FONT_COLOR,true)
	panel(Rect2(41,132,606,439),Color("0a1c35"),Color("284969"),26)
	panel(Rect2(663,132,568,439),Color("0a1c35"),Color("284969"),26)
	for i: int in 2:
		var bar := slider(i)
		var y := bar.get_center().y
		var vol: float = opt[KEYS[i]]
		var c := CYAN if i==0 else GOLD
		line("Музыка" if i==0 else "Звуки",75,y-49,339,31,FONT_COLOR,true)
		line(str(roundi(vol*100))+"%" if vol>0 else "ВЫКЛ",484,y-49,132,29,c)
		button(step_box(i,false),"−",c,false,38)
		button(step_box(i,true),"+",c,false,38)
		var start := Vector2(bar.position.x,y)
		var knob := start+Vector2(bar.size.x*vol,0)
		draw_line(start,start+Vector2(bar.size.x,0),Color("355070"),11,true)
		if vol>0:
			draw_line(start,knob,c,11,true)
		draw_circle(knob,17,c)
		draw_circle(knob,9,INK)
	var values := ["Вкл" if opt.vibration else "Выкл","Куда нажал — туда летит" if opt.tap else "Плавающий джойстик",GRAPHICS[opt.graphics_mode],SEASON.NAMES[opt.season_mode],"Вкл" if opt.debug_hud else "Выкл",language_value()]
	for i: int in range(1,6):
		var r := toggle(i)
		var c := GOLD if i==3 else CYAN
		if i==5 and in_battle:
			c = Color("6e89a4")
		panel(r,Color("112c49"),Color("346182"))
		line(LABELS[i],r.position.x+22,r.position.y+24,425,20,PALE,true)
		line(values[i],r.position.x+22,r.position.y+56,428,28 if i==5 else 29,c,true)
		line("›",r.end.x-59,r.position.y+47,47,40,c)
	button(DONE,"ГОТОВО",CYAN,true,30)
