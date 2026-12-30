extends "res://src/screen.gd"
signal exit_requested
signal prologue_requested

const SCENES: Array[String] = [
	"res://assets/scenes/scene_01_base_hub.webp",
	"res://assets/scenes/scene_09_prologue_irina.webp",
	"res://assets/scenes/scene_02_prologue_morning.webp",
	"res://assets/scenes/scene_10_prologue_alarm.webp",
	"res://assets/scenes/scene_03_prologue_invasion.webp",
	"res://assets/scenes/scene_04_prologue_launch.webp",
	"res://assets/scenes/scene_05_season2_lava.webp",
	"res://assets/scenes/scene_06_season3_ice.webp",
	"res://assets/scenes/scene_07_season45_storm_citadel.webp",
	"res://assets/scenes/scene_08_finale_tea.webp"]
const TITLES: Array[String] = [
	"Дино-База на острове","Печь и парк Ирины","Артём и кислые щи","Тревога в Ангаре",
	"Вторжение Леонида","Вылет в портал","Уха у вулкана","Подлёдная рыбалка",
	"Буря и Цитадель","Большое чаепитие"]
const CAPTIONS: Array[String] = [
	"Наш остров, наш дом и начало большого приключения.",
	"Профессор Ирина печёт хлеб, а парк уже ждёт гостей.",
	"Кислые щи отменяются — Артём уже выбрал дзюдо!",
	"ИИ-агенты мигают красным: в Ангаре что-то случилось!",
	"Леонид явился за нашими динозаврами — встречаем!",
	"Тёма-Щит, Тихомир и Артём летят в портал за Леонидом.",
	"У вулкана жарко даже без мангала — держим ухо востро!",
	"На льду тихо, но рыба и приключения уже на крючке.",
	"Буря шумит, а Цитадель всё ближе — отряд не сдаётся!",
	"Всё закончилось большим чаепитием — без капусты!"]
const HINTS: Array[String] = [
	"Посмотри Пролог","Посмотри Пролог","Посмотри Пролог","Посмотри Пролог",
	"Посмотри Пролог","Посмотри Пролог","Дойди до Сезона 2","Дойди до Сезона 3",
	"Дойди до Сезона 4","Победи Мега-Техно-Рекса"]
const BADGES: Array[String] = [
	"БАЗА","ПЕЧЬ","ЩИ","АНГАР","ЛЕОНИД","ПОРТАЛ","ВУЛКАН","ЛЁД","БУРЯ","ЧАЙ"]
const TINTS: Array[Color] = [
	Color("4fffe1"),Color("ffc76b"),Color("ffb24f"),Color("ff416b"),Color("bb9eff"),
	Color("65bcff"),Color("ff642a"),Color("71ecff"),Color("cf87ff"),Color("ffd36a")]
const GRID_X := 29.0
const GRID_Y := 108.0
const CARD_W := 230.0
const CARD_H := 232.0
const GAP_X := 18.0
const GAP_Y := 14.0
const BACK_BOX := Rect2(48,638,260,58)
const PROLOGUE_BOX := Rect2(924,638,308,58)
const CLOSE_BOX := Rect2(1186,14,68,52)
const PREV_BOX := Rect2(18,310,64,100)
const NEXT_BOX := Rect2(1198,310,64,100)
const HIDE_CENTER := Rect2(150,112,980,500)

var save: SaveManager
var audio: SoundRack
var album_view := -1
var scene_tex: Texture2D
var ui_hidden := false

func _ready() -> void:
	hide()
	layout()
	get_viewport().size_changed.connect(layout)

static func _stage_stars(data: Dictionary, index: int) -> int:
	var stars: Variant = data.get("stage_stars", [])
	if stars is Array and index >= 0 and index < stars.size():
		return int(stars[index])
	return 0

static func _star_total(data: Dictionary) -> int:
	var stars: Variant = data.get("stage_stars", [])
	if not (stars is Array):
		return 0
	var total := 0
	for value: Variant in stars:
		total += int(value)
	return total

static func unlocked(data: Dictionary, index: int) -> bool:
	if index < 0 or index >= 10:
		return false
	if index <= 5:
		return bool(data.get("prologue_seen", false)) or _star_total(data) > 0
	var seen: int = int(data.get("seasons_seen_mask", 0))
	match index:
		6: return (seen & 2) != 0 or _stage_stars(data,5) > 0
		7: return (seen & 4) != 0 or _stage_stars(data,11) > 0
		8: return (seen & 8) != 0 or _stage_stars(data,17) > 0
		9: return _stage_stars(data,29) > 0
	return false

static func unlocked_count(data: Dictionary) -> int:
	var total := 0
	for i: int in 10:
		if unlocked(data,i):
			total += 1
	return total

func card_box(index: int) -> Rect2:
	return Rect2(GRID_X+(index%5)*(CARD_W+GAP_X),GRID_Y+floori(index/5.0)*(CARD_H+GAP_Y),CARD_W,CARD_H)

func open_gallery() -> void:
	album_view = -1
	scene_tex = null
	ui_hidden = false
	show()
	queue_redraw()

func leave() -> void:
	album_view = -1
	scene_tex = null
	ui_hidden = false
	hide()
	queue_redraw()

func load_view_tex() -> void:
	scene_tex = null
	if album_view >= 0 and album_view < SCENES.size():
		scene_tex = ResourceLoader.load(SCENES[album_view],"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)

func open_view(index: int) -> void:
	if save == null or not unlocked(save.data,index):
		return
	album_view = index
	ui_hidden = false
	load_view_tex()
	if audio:
		audio.cue(ArenaPowers.Sound.UI)
	queue_redraw()

func close_view() -> void:
	album_view = -1
	scene_tex = null
	ui_hidden = false
	if audio:
		audio.cue(ArenaPowers.Sound.UI)
	queue_redraw()

func step_view(direction: int) -> void:
	if save == null or album_view < 0:
		return
	for offset: int in range(1,10):
		var index: int = posmod(album_view+direction*offset,10)
		if unlocked(save.data,index):
			album_view = index
			ui_hidden = false
			load_view_tex()
			if audio:
				audio.cue(ArenaPowers.Sound.UI)
			queue_redraw()
			return

func handle_back() -> bool:
	if album_view >= 0:
		close_view()
		return true
	return false

func press(p: Vector2) -> void:
	if album_view >= 0:
		if ui_hidden:
			ui_hidden = false
			queue_redraw()
			return
		if CLOSE_BOX.has_point(p):
			close_view()
		elif PREV_BOX.has_point(p):
			step_view(-1)
		elif NEXT_BOX.has_point(p):
			step_view(1)
		elif HIDE_CENTER.has_point(p):
			ui_hidden = true
			queue_redraw()
		return
	if BACK_BOX.has_point(p):
		if audio:
			audio.cue(ArenaPowers.Sound.UI)
		exit_requested.emit()
		return
	if PROLOGUE_BOX.has_point(p):
		if audio:
			audio.cue(ArenaPowers.Sound.UI)
		prologue_requested.emit()
		return
	if save == null:
		return
	for i: int in 10:
		if card_box(i).has_point(p) and unlocked(save.data,i):
			open_view(i)
			return

func locked_icon(center: Vector2) -> void:
	draw_arc(center-Vector2(0,7),14,PI,TAU,24,PALE,5,true)
	panel(Rect2(center-Vector2(21,8),Vector2(42,34)),Color("253952"),PALE,6)
	draw_circle(center+Vector2(0,8),5,PALE)

func draw_grid() -> void:
	var count := 0 if save == null else unlocked_count(save.data)
	line("АЛЬБОМ ЯНЫ",52,52,650,38,GOLD,true)
	line("Иллюстрации путешествия отряда · нажми на открытую карточку",52,84,860,20,PALE,true)
	line("%d / 10"%count,966,52,254,30,GOLD,true)
	for i: int in 10:
		var r := card_box(i)
		var open: bool = save != null and unlocked(save.data,i)
		var tint: Color = TINTS[i]
		var edge: Color = tint if open else Color("425773")
		panel(r,INK.lerp(tint,0.13 if open else 0.04),edge,18)
		line("%02d"%(i+1),r.position.x+16,r.position.y+50,60,30,edge,true)
		panel(Rect2(r.position.x+84,r.position.y+18,r.size.x-100,30),INK.lerp(tint,0.24 if open else 0.08),edge,10)
		line(BADGES[i],r.position.x+84,r.position.y+38,r.size.x-100,15,edge)
		line(TITLES[i],r.position.x+14,r.position.y+98,r.size.x-28,21,FONT_COLOR if open else PALE,true)
		if open:
			panel(Rect2(r.position.x+26,r.position.y+118,r.size.x-52,78),INK.lerp(tint,0.16),tint,14)
			line("ОТКРЫТО",r.position.x+26,r.position.y+164,r.size.x-52,22,tint)
			line("нажми, чтобы увеличить",r.position.x+10,r.position.y+214,r.size.x-20,16,PALE)
		else:
			locked_icon(Vector2(r.position.x+r.size.x*0.5,r.position.y+160))
			line(HINTS[i],r.position.x+10,r.position.y+214,r.size.x-20,16,PALE)
	button(BACK_BOX,"‹ НАЗАД",PALE,false,22)
	button(PROLOGUE_BOX,"ПЕРЕСМОТРЕТЬ ПРОЛОГ ›",GOLD,true,22)

func draw_view() -> void:
	var card := album_view
	var tint: Color = TINTS[card]
	if not ui_hidden:
		draw_rect(Rect2(0,0,1280,112),Color("050c20d6"))
		draw_rect(Rect2(0,110,1280,3),Color(tint,0.85))
		line(TITLES[card],30,42,900,31,GOLD,true)
		line(Loc.t("Яна: «")+Loc.t(CAPTIONS[card])+Loc.t("»"),30,78,1130,20,PALE,true)
		line("%d / 10"%(card+1),982,56,186,25,tint)
		button(CLOSE_BOX,"✕",PALE,false,24)
		button(PREV_BOX,"‹",PALE,false,38)
		button(NEXT_BOX,"›",PALE,false,38)

func _draw() -> void:
	var view := get_viewport_rect()
	draw_rect(view,Color("02050f"))
	if album_view >= 0:
		var frame := Rect2(origin,Vector2(1280,720)*factor)
		if scene_tex:
			draw_texture_rect(scene_tex,frame,false)
		draw_set_transform(origin,0,Vector2.ONE*factor)
		draw_view()
		return
	draw_set_transform(origin,0,Vector2.ONE*factor)
	draw_grid()
