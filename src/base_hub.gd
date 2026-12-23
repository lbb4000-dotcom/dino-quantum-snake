class_name BaseHub
extends Node2D
# Live Dino Base on the main screen: scene, natural dinosaurs, portal, living oven/waterfall/
# lab/garland/trophy atmosphere; context table phrases (6 intro + 12 later + 2 reconciled
# Leonid lines) and 15 tasks. Everything is drawn immediately on this node so overlays stay above sprites.

const SCENE_PATH := "res://assets/scenes/scene_01_base_hub.webp"
const DINO_ATLAS := preload("res://assets/arena/dinos.svg")
const RING := preload("res://assets/arena/ring.svg")
const GEM := preload("res://assets/arena/gem.svg")
const DECOR := preload("res://assets/arena/base_decor.svg")
const GOLD := Color("ffcb58")
const RUBY := Color("ff416b")
const PORTAL := Vector2(612,228)
# Scene-true points: the firebox arch centre, chimney mouth, laboratory screens,
# trophy showcase beam and the upper terrace garland wire.
const OVEN_FIRE := Vector2(234,512)
const CHIMNEY := Vector2(226,447)
const TABLE := Rect2(300,530,220,92)
const GARDEN := Rect2(24,420,290,185)
# Compact speech plate beside the table: below FREE, right of TABLE and above the footer.
const BUBBLE := Rect2(524,514,336,76)
const BUBBLE_PAD := 12
const SPEECH_TIME := 3.5
const IDLE_INTERVAL := 16.0
const FADE_TIME := 0.45
const CHIP := Vector2(138,34)
const OVEN := Rect2(150,395,150,155)
const LAB_SCREEN := Rect2(968,152,74,60)
const LAB_SMALL := Rect2(1053,180,24,22)
const LAB_FLASKS: Array[Vector2] = [Vector2(1135,222),Vector2(1184,222)]
const TROPHY := Vector2(1070,495)
const TROPHY_BEAM_TOP := 425.0
const BANNERS: Array[Rect2] = [Rect2(1027,410,28,56),Rect2(1148,442,32,52)]
const GARLAND: Array[Vector2] = [
	Vector2(258,474),Vector2(278,466),Vector2(297,462),Vector2(312,471),Vector2(329,475),
	Vector2(345,475),Vector2(363,473),Vector2(381,476),Vector2(399,472)]
# Screen-space zones the task chips and the speech plate must keep clear of.
const UI_ZONES: Array[Rect2] = [
	Rect2(432,368,408,66),Rect2(432,442,408,66),Rect2(960,356,280,54),Rect2(56,330,300,46),
	Rect2(43,26,350,102),Rect2(403,26,286,102),Rect2(699,26,241,102),Rect2(950,26,287,102),
	Rect2(0,611,1280,109)
]
# Natural homes across the grass terraces, bridge and stone path of the left aviary.
# None touch the TOP panels or the BASE/CAMPAIGN buttons.
const DINO_HOMES: Array[Vector2] = [
	Vector2(218,196),Vector2(268,198),Vector2(324,205),Vector2(165,206),Vector2(383,216),
	Vector2(232,256),Vector2(56,268),Vector2(325,270),Vector2(392,292),Vector2(86,304)]
const DINO_SCALES: Array[float] = [0.34,0.38,0.33,0.36,0.40,0.35,0.37,0.39,0.32,0.36]
const DINO_TINTS: Array[Color] = [
	Color("5fe08a"),Color("ffd27a"),Color("44d7d9"),Color("b8c95a"),Color("e88a63"),
	Color("77e6b4"),Color("f3bf4f"),Color("75b8ff"),Color("d9a56d"),Color("a5dc6b")]
const DINO_FLIP: Array[bool] = [false,true,false,true,false,true,true,false,true,false]
const WATERFALL_A_TOP := Vector2(140,169)
const WATERFALL_A_BOTTOM := Vector2(140,232)
const WATERFALL_B_TOP := Vector2(243,179)
const WATERFALL_B_BOTTOM := Vector2(243,208)
const WATERFALL_A_SPREAD := 1.5
const WATERFALL_B_SPREAD := 1.5
# Six safe opening phrases for a fresh Base: no peaceful Leonid, fishing or tea spoilers.
const INTRO_PHRASES := [
	"Отряд, равняйсь! Дзюдо — прежде всего, а капуста подождёт!",
	"Ирина, твой хлеб пахнет даже в квантовом портале!",
	"Екатерина, твои ИИ-агенты опять спорят, кто главный?",
	"Яна, шах и мат за три хода — а пироги за один!",
	"Дзюдо учит падать красиво. Попробуем на льду?",
	"В рецепте пирога главное — не добавлять капусту!"
]
# Twelve further table phrases open after the first boss or six campaign stars.
const PHRASES := [
	"Леонид, малина на удочке — это новый вид рыбалки?",
	"Мой ИИ-агент посчитал: на столе ровно сорок пирожков.",
	"Шахматная партия с динозавром — всегда ничья?",
	"Рыбалка без малины — это просто сидение у воды.",
	"Кто снова посадил капусту вместо клубники?",
	"Квантовый змей умеет всё. Даже мыть посуду?",
	"Удар из дзюдо — и самовар уже на столе!",
	"Ирина, испеки хлеб с малиной. Леонид оценит.",
	"Екатерина, скажи агенту, чтобы принёс чай!",
	"Яна, нарисуй нас всех на новой картине!",
	"Капуста — это тоже квантовая запутанность?",
	"Отряд, чай остывает! Кто последний — тот моет вольеры!"
]
# Peaceful reconciled Leonid joins the common table pool after stage 5-6.
const LEONID_PHRASES := [
	"Леонид вернулся с рыбалки: малина к чаю — вот это мир!",
	"Рыбалка на рассвете удалась! Все к столу — малина и чай готовы!"
]
const TASKS: Array = [
	{"title":"Починить антенну ИИ-агентов","desc":"Антенна на крыше лаборатории молчит. Верни сигнал агентам Екатерины!","point":Vector2(1040,206),"lines":["Антенна поймала сигнал! ИИ-агенты снова в сети.","Отлично! Теперь пусть следят за капустой."]},
	{"title":"Убрать обломки у вольера","desc":"После побега динозавров у вольеров остались обломки. Расчистим площадку!","point":Vector2(330,300),"lines":["Обломки убраны — вольер снова как новый!","Артём, принимай бросок через плечо!"]},
	{"title":"Поставить кормушку Велоцираптору","desc":"Велоцираптор проголодался. Собери и поставь ему кормушку.","point":Vector2(140,262),"lines":["Велоцираптор доволен: кормушка полна!","Только капусту в неё не кладите!"]},
	{"title":"Поставить татами для дзюдо Артёму","desc":"Артёму нужна площадка для тренировок. Расстели татами!","point":Vector2(292,446),"lines":["Татами готово! Артём уже разминается.","Бросок через бедро — и я в дамках!"]},
	{"title":"Зажечь хлебную печь Ирины","desc":"Печь погасла, а без неё не будет ни хлеба, ни пирогов. Разожги огонь!","point":Vector2(206,472),"lines":["Печь Ирины горит! Пахнет свежим хлебом!","Первый каравай — отряду, второй — Леониду!"]},
	{"title":"Посадить грядку клубники (без капусты!)","desc":"Ирина просит клубнику. Капусту сажать категорически запрещено!","point":Vector2(96,570),"lines":["Грядка клубники посажена — без капусты!","Проверю лично. Капусту вижу из космоса!"]},
	{"title":"Поставить шахматный стол Яне","desc":"Яна ждёт партию. Собери шахматный стол и расставь фигуры!","point":Vector2(346,566),"lines":["Шахматный стол готов. Яна, твой ход!","Е2-е4. И пирожок с малиной на кон!"]},
	{"title":"Повесить мольберт Яны с рисунками","desc":"Яна написала новые картины. Повесь мольберт на видном месте!","point":Vector2(858,566),"lines":["Мольберт висит, краски на месте!","Нарисую всех: и отряд, и Дино-Змея!"]},
	{"title":"Настроить фотостудию Екатерины","desc":"Екатерина готовит новый пост. Настрой свет и камеру!","point":Vector2(1132,214),"lines":["Фотостудия настроена — свет и камера!","Улыбаемся! Это пойдёт в лучший кадр!"]},
	{"title":"Включить подогрев вольера Спинозавра","desc":"Спинозавру холодно. Включи подогрев вольера!","point":Vector2(62,286),"lines":["В вольере Спинозавра тепло, как в джунглях!","Теперь он не мёрзнет даже в ледниковый период!"]},
	{"title":"Поставить ледяной бассейн Мозазавру","desc":"Мозазавру нужен бассейн. Наполни его льдом и водой!","point":Vector2(944,566),"lines":["Ледяной бассейн готов, Мозазавр ныряет!","Главное, чтобы лёд был не толще пирога!"]},
	{"title":"Натянуть ветряную вышку Птеранодону","desc":"Птеранодону нужен ветер. Натяни вышку и закрепи тросы!","point":Vector2(900,486),"lines":["Ветряная вышка поднята — Птеранодон парит!","Ветер попутный, настроение отличное!"]},
	{"title":"Поставить трофей Мега-Техно-Рекса","desc":"Пора выставить главный трофей на почётную стойку!","point":Vector2(1072,512),"lines":["Трофей Мега-Техно-Рекса занял почётное место!","Леонид, признайся: ты им любуешься?"]},
	{"title":"Накрыть большой стол к чаепитию","desc":"Отряд заслужил праздник. Накрой большой стол к чаепитию!","point":Vector2(420,566),"lines":["Большой стол накрыт: самовар, пироги, чай!","Все за стол! Капусту даже не ставьте!"]},
	{"title":"Поставить удочку и корзину малины Леонида","desc":"Леонид принёс удочку и малину. Найди им место у стола!","point":Vector2(1178,562),"lines":["Удочка и корзина малины ждут Леонида!","Малина к чаю — и мир навсегда!"]}
]

var save: SaveManager
var art: Texture2D
var clock := 0.0
var speech_timer := 0.0
var speech_left := 0.0
var speech_index := -1
var exchange_left := 0.0
var exchange := PackedStringArray()
var spark_left := 0.0
var spark_at := Vector2.ZERO
var phrase_lines: Array = []
var exchange_lines: Array = []
var desc_lines: Array = []
var chip_lines: Array[String] = []
var bubble_style := StyleBoxFlat.new()
var chip_style := StyleBoxFlat.new()
var pulse_style := StyleBoxFlat.new()
var bubble_tail := PackedVector2Array()
var flame_shape := PackedVector2Array()

func wrap_words(text: String, width: float, px: int) -> PackedStringArray:
	var words := text.split(" ",false)
	var out := PackedStringArray()
	var current := ""
	for word: String in words:
		var candidate: String = word if current.is_empty() else current+" "+word
		if current.is_empty() or ThemeDB.fallback_font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:
			current = candidate
		else:
			out.append(current)
			current = word
	if not current.is_empty():
		out.append(current)
	return out

func setup(owner_save: SaveManager) -> void:
	save = owner_save
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bubble_style.set_corner_radius_all(14)
	bubble_style.set_border_width_all(2)
	bubble_style.shadow_color = Color("02051880")
	bubble_style.shadow_size = 6
	chip_style.bg_color = GOLD
	chip_style.set_corner_radius_all(17)
	chip_style.border_color = Color("fff1b0")
	chip_style.set_border_width_all(2)
	chip_style.shadow_color = Color(1.0,0.62,0.2,0.4)
	chip_style.shadow_size = 4
	pulse_style.bg_color = Color(0,0,0,0)
	pulse_style.set_corner_radius_all(17)
	pulse_style.border_color = Color("fff1b0")
	pulse_style.set_border_width_all(2)
	bubble_tail = PackedVector2Array([Vector2(BUBBLE.position.x+58,BUBBLE.end.y-2),Vector2(BUBBLE.position.x-20,BUBBLE.end.y+8),Vector2(BUBBLE.position.x+18,BUBBLE.end.y-2)])
	flame_shape = PackedVector2Array([Vector2(0,12),Vector2(-11,5),Vector2(-8,-3),Vector2(-4,-1),Vector2(0,-17),Vector2(4,-1),Vector2(8,-3),Vector2(11,5)])
	rebuild_texts()
	show_behind_parent = true

# Re-shapes every cached line for the current language. Called only from setup
# and from the Settings language switch in the main menu, never per frame.
func rebuild_texts() -> void:
	phrase_lines.clear()
	exchange_lines.clear()
	desc_lines.clear()
	chip_lines.clear()
	var text_width: int = int(BUBBLE.size.x) - BUBBLE_PAD*2
	for phrase: String in INTRO_PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for phrase: String in PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for phrase: String in LEONID_PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for task: Dictionary in TASKS:
		var pair: Array = task.lines
		exchange_lines.append([wrap_words(Loc.t(pair[0]),text_width,17),wrap_words(Loc.t(pair[1]),text_width,17)])
		desc_lines.append(wrap_words(Loc.t(task.desc),600,23))
	for i: int in TASKS.size():
		chip_lines.append(Loc.tf("ДЕЛО #%d",[i+1]))
	exchange = PackedStringArray()
	exchange_left = 0.0
	speech_left = 0.0
	speech_timer = 0.0
	speech_index = -1

func activate() -> void:
	visible = true
	set_process(true)
	if art==null:
		art = ResourceLoader.load(SCENE_PATH,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)
	speech_left = 0.0
	exchange_left = 0.0
	speech_timer = 0.0
	speech_index = -1
	queue_redraw()

func deactivate() -> void:
	set_process(false)
	visible = false
	art = null
	speech_left = 0.0
	exchange_left = 0.0
	speech_timer = 0.0
	speech_index = -1

func season_color() -> Color:
	if save==null:
		return Mission.TINT[0]
	return Mission.TINT[clampi(floori(save.data.unlocked_stage/6.0),0,4)]

func next_task() -> int:
	if save==null:
		return -1
	var limit: int = mini(SaveManager.BASE_TASKS,save.base_tasks_unlocked())
	for i: int in limit:
		if not (int(save.data.base_tasks_mask)&(1<<i)):
			return i
	return -1

func unlocked_tasks() -> int:
	return save.base_tasks_unlocked() if save!=null else 0

func rescued_dinos() -> int:
	if save==null:
		return 0
	var total := 0
	for i: int in 10:
		if int(save.data.rescued_mask)&(1<<i):
			total += 1
	return total

func leonid_visible() -> bool:
	return save!=null and int(save.data.stage_stars[29])>0

func marker_rect(i: int) -> Rect2:
	var p: Vector2 = TASKS[i].point
	var box := Rect2(p-CHIP*0.5,CHIP)
	box.position.x = clampf(box.position.x,4.0,1280.0-CHIP.x-4.0)
	box.position.y = clampf(box.position.y,4.0,600.0-CHIP.y)
	for zone: Rect2 in UI_ZONES:
		if not box.intersects(zone):
			continue
		if zone.get_center().x<p.x:
			box.position.x = zone.end.x+4.0
		else:
			box.position.x = zone.position.x-CHIP.x-4.0
		box.position.x = clampf(box.position.x,4.0,1280.0-CHIP.x-4.0)
	return box

func task_hit(p: Vector2) -> bool:
	var i := next_task()
	if i<0:
		return false
	return marker_rect(i).grow(6.0).has_point(p)

func table_hit(p: Vector2) -> bool:
	return TABLE.has_point(p)

func task_done(i: int) -> bool:
	return save!=null and i>=0 and i<SaveManager.BASE_TASKS and (int(save.data.base_tasks_mask)&(1<<i))!=0

func completed_tasks() -> int:
	if save==null:
		return 0
	var mask: int = int(save.data.base_tasks_mask)
	var total := 0
	for i: int in SaveManager.BASE_TASKS:
		if mask&(1<<i):
			total += 1
	return total

func medal_count() -> int:
	if save==null:
		return 0
	var mask: int = int(save.data.medals_mask)
	var total := 0
	for i: int in 12:
		if mask&(1<<i):
			total += 1
	return total

func later_phrases_visible() -> bool:
	return save!=null and (int(save.data.stats.bosses_defeated)>0 or save.stars()>=6)

func phrase_pool_size() -> int:
	var pool: int = INTRO_PHRASES.size()
	if later_phrases_visible():
		pool += PHRASES.size()
	if leonid_visible():
		pool += LEONID_PHRASES.size()
	return pool

func phrase_at(index: int) -> PackedStringArray:
	var cursor: int = clampi(index,0,maxi(0,phrase_pool_size()-1))
	if cursor < INTRO_PHRASES.size():
		return phrase_lines[cursor]
	cursor -= INTRO_PHRASES.size()
	if later_phrases_visible():
		if cursor < PHRASES.size():
			return phrase_lines[INTRO_PHRASES.size()+cursor]
		cursor -= PHRASES.size()
	var leonid_start: int = INTRO_PHRASES.size()+PHRASES.size()
	return phrase_lines[leonid_start+clampi(cursor,0,LEONID_PHRASES.size()-1)]

func bubble_clear(box: Rect2) -> bool:
	if box.intersects(OVEN) or box.intersects(GARDEN) or box.intersects(TABLE):
		return false
	for zone: Rect2 in UI_ZONES:
		if box.intersects(zone):
			return false
	var task := next_task()
	if task>=0 and box.intersects(marker_rect(task).grow(6.0)):
		return false
	return true

func bubble_rect() -> Rect2:
	if bubble_clear(BUBBLE):
		return BUBBLE
	# An active task chip can reach the table plate: slide it up, then up-left,
	# keeping it clear of CAMPAIGN, FREE, OVEN, TABLE, TOP and the footer row.
	for y: float in [BUBBLE.position.y-236.0,198.0]:
		for x: float in [BUBBLE.position.x,BUBBLE.position.x-202.0]:
			var box := Rect2(Vector2(x,y),BUBBLE.size)
			if bubble_clear(box):
				return box
	return BUBBLE

func speak() -> void:
	var pool: int = phrase_pool_size()
	if pool<=0:
		return
	exchange_left = 0.0
	speech_index = (speech_index+1)%pool
	speech_left = SPEECH_TIME
	speech_timer = 0.0

func show_exchange(a: String, b: String) -> void:
	exchange = PackedStringArray([Loc.t(a),Loc.t(b)])
	exchange_left = 5.2
	speech_left = 0.0
	speech_timer = 0.0

func complete_task(i: int) -> bool:
	if save==null or i<0 or i>=SaveManager.BASE_TASKS or i>=save.base_tasks_unlocked():
		return false
	if int(save.data.base_tasks_mask)&(1<<i):
		return false
	save.data.base_tasks_mask |= 1<<i
	save.data.coins += 40
	save.award_xp(40)
	if (i+1)%5==0:
		save.data.free_chests += 1
	save.save()
	var pair: Array = TASKS[i].lines
	show_exchange(pair[0],pair[1])
	spark_left = 0.7
	spark_at = TASKS[i].point
	return true

func _process(dt: float) -> void:
	if not visible:
		return
	clock += dt
	if spark_left>0:
		spark_left = maxf(0.0,spark_left-dt)
	if speech_left>0:
		speech_left = maxf(0.0,speech_left-dt)
	if exchange_left>0:
		exchange_left = maxf(0.0,exchange_left-dt)
	# Speech appears only from a table tap or a completed reconstruction task.
	queue_redraw()

func draw_center(tex: Texture2D, pos: Vector2, angle: float, width: float, color: Color) -> void:
	var h: float = width*tex.get_height()/tex.get_width()
	draw_set_transform(pos,angle,Vector2.ONE)
	draw_texture_rect(tex,Rect2(-width*0.5,-h*0.5,width,h),false,color)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_text_center(text: String, x: float, y: float, w: float, px: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var size: int = mini(px,floori(px*w/maxf(width,1)))
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER,w,size,color)

func bubble(lines: PackedStringArray, accent: Color, alpha: float) -> void:
	var box := bubble_rect()
	bubble_style.bg_color = Color(0.027,0.047,0.11,0.93*alpha)
	bubble_style.border_color = Color(accent,alpha)
	var tail_color := Color(0.027,0.047,0.11,0.93*alpha)
	if box.position==BUBBLE.position:
		draw_colored_polygon(bubble_tail,tail_color)
	else:
		draw_set_transform(box.position-BUBBLE.position,0,Vector2.ONE)
		draw_colored_polygon(bubble_tail,tail_color)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_style_box(bubble_style,box)
	var font: Font = ThemeDB.fallback_font
	var total_h: float = lines.size()*22.0
	var y: float = box.position.y+(box.size.y-total_h)*0.5+16.0
	for row: String in lines:
		draw_string(font,Vector2(box.position.x+BUBBLE_PAD,y),row,HORIZONTAL_ALIGNMENT_LEFT,box.size.x-BUBBLE_PAD*2,17,Color(0.965,0.984,1.0,alpha))
		y += 22.0

func key_icon(center: Vector2, s: float, color: Color) -> void:
	var ring := center+Vector2(-s*0.30,0)
	draw_arc(ring,s*0.34,0,TAU,16,color,s*0.19,true)
	draw_line(ring+Vector2(s*0.34,0),center+Vector2(s*0.5,0),color,s*0.19,true)
	draw_line(center+Vector2(s*0.34,0),center+Vector2(s*0.34,s*0.30),color,s*0.19,true)
	draw_line(center+Vector2(s*0.16,0),center+Vector2(s*0.16,s*0.24),color,s*0.19,true)

func _draw() -> void:
	if art!=null:
		draw_texture_rect(art,Rect2(0,0,1280,720),false)
	else:
		draw_rect(Rect2(0,0,1280,720),Color("071229"))
	# Readability plate under the top dashboard and the footer row.
	draw_rect(Rect2(0,0,1280,128),Color(0.02,0.045,0.11,0.74))
	draw_rect(Rect2(0,600,1280,120),Color(0.02,0.045,0.11,0.82))
	var tint := season_color()
	# Portal energy rings behind the buttons.
	draw_center(RING,PORTAL,-clock*0.36,330.0,Color(tint.lightened(0.15),0.40+0.16*sin(clock*1.1)))
	draw_center(RING,PORTAL,clock*0.58,250.0+8.0*sin(clock*1.8),Color(tint,0.62+0.24*sin(clock*1.6)))
	for k: int in 3:
		var start: float = clock*(0.35+k*0.12)+k*1.3
		draw_arc(PORTAL,126.0+k*14.0,start,start+1.7,40,Color(tint,0.34-k*0.08),4,true)
	var task_mask: int = int(save.data.base_tasks_mask) if save else 0
	# Rescued dinosaurs: ten natural tints, mirrored poses and soft ground shadows.
	if save:
		for i: int in 10:
			if int(save.data.rescued_mask)&(1<<i):
				var scale_i: float = DINO_SCALES[i]
				var home: Vector2 = DINO_HOMES[i]+Vector2(0,1.4*sin(clock*1.3+i*0.6))
				draw_set_transform(home+Vector2(0,44.0*scale_i),0.0,Vector2(1.0,0.34))
				draw_circle(Vector2.ZERO,44.0*scale_i,Color(0.015,0.035,0.03,0.30))
				draw_circle(Vector2.ZERO,31.0*scale_i,Color(0.015,0.04,0.035,0.22))
				var facing: float = -1.0 if DINO_FLIP[i] else 1.0
				var breathe: float = 1.0+0.03*sin(clock*2.1+i*0.9)
				draw_set_transform(home,0.045*sin(clock*1.3+i*0.7),Vector2(scale_i*facing*breathe,scale_i*breathe))
				draw_texture_rect_region(DINO_ATLAS,Rect2(-48,-48,96,96),Rect2(i*96,0,96,96),DINO_TINTS[i])
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# Two strictly vertical waterfalls from the illustration: 8 + 4 down streaks and 3 + 2 foam puffs.
	var foam: float = 0.5+0.5*sin(clock*3.2)
	for i: int in 8:
		var t_a: float = fposmod(clock*0.62+float(i)/8.0,1.0)
		var x_a: float = WATERFALL_A_TOP.x+(float(i)-3.5)*WATERFALL_A_SPREAD
		var y_a: float = lerpf(WATERFALL_A_TOP.y,WATERFALL_A_BOTTOM.y,t_a)
		var alpha_a: float = 0.35+0.30*sin(t_a*PI)
		draw_line(Vector2(x_a,y_a-4.5),Vector2(x_a,y_a+4.5),Color(0.68,0.95,1.0,alpha_a),2.4,true)
		draw_circle(Vector2(x_a,y_a+4.0),1.8,Color(0.88,0.99,1.0,alpha_a))
	for i: int in 3:
		var splash_a: Vector2 = Vector2(WATERFALL_A_BOTTOM.x+(i-1)*6.0+sin(clock*2.0+i)*1.5,WATERFALL_A_BOTTOM.y+2.0+sin(clock*2.5+i)*1.0)
		draw_circle(splash_a,5.0+2.0*foam,Color(0.82,0.97,1.0,0.35+0.30*foam))
	for i: int in 4:
		var t_b: float = fposmod(clock*0.72+float(i)/4.0,1.0)
		var x_b: float = WATERFALL_B_TOP.x+(float(i)-1.5)*WATERFALL_B_SPREAD
		var y_b: float = lerpf(WATERFALL_B_TOP.y,WATERFALL_B_BOTTOM.y,t_b)
		var alpha_b: float = 0.38+0.30*sin(t_b*PI)
		draw_line(Vector2(x_b,y_b-3.5),Vector2(x_b,y_b+3.5),Color(0.72,0.96,1.0,alpha_b),1.8,true)
		draw_circle(Vector2(x_b,y_b+3.0),1.4,Color(0.9,1.0,1.0,alpha_b))
	for i: int in 2:
		var splash_b: Vector2 = Vector2(WATERFALL_B_BOTTOM.x+(i-0.5)*6.0+sin(clock*1.8+i)*1.2,WATERFALL_B_BOTTOM.y+2.0+sin(clock*2.3+i)*0.8)
		draw_circle(splash_b,3.5+1.2*foam,Color(0.82,0.97,1.0,0.34+0.28*foam))
	# Laboratory: soft pulsing screens, scan lines and six bubbles in two culture tubes (no reticles).
	var lab_boost: float = 1.0
	if task_mask&1: lab_boost += 0.35
	if task_mask&256: lab_boost += 0.35
	var lab_pulse: float = 0.5+0.5*sin(clock*1.8)
	draw_circle(Vector2(1005,184),58.0+3.0*lab_pulse,Color(0.25,1.0,0.9,0.10*lab_boost*(0.7+0.3*lab_pulse)))
	draw_circle(Vector2(1005,184),42.0,Color(0.3,1.0,0.9,0.15*lab_boost*(0.75+0.25*lab_pulse)))
	draw_rect(LAB_SCREEN,Color(0.35,1.0,0.9,0.12*lab_boost*(0.7+0.3*lab_pulse)))
	var scan_y: float = LAB_SCREEN.position.y+LAB_SCREEN.size.y*fposmod(clock*0.27,1.0)
	draw_rect(Rect2(LAB_SCREEN.position.x+3.0,scan_y,LAB_SCREEN.size.x-6.0,1.5),Color(0.68,1.0,0.95,clampf(0.40*lab_boost,0.0,0.72)))
	draw_circle(Vector2(1065,191),20.0,Color(0.3,1.0,0.9,0.12*lab_boost*(0.8+0.2*lab_pulse)))
	draw_rect(LAB_SMALL,Color(0.4,1.0,0.9,0.14*lab_boost*(0.75+0.25*lab_pulse)))
	var scan_small: float = LAB_SMALL.position.y+LAB_SMALL.size.y*fposmod(clock*0.31+0.4,1.0)
	draw_rect(Rect2(LAB_SMALL.position.x+1.0,scan_small,LAB_SMALL.size.x-2.0,1.0),Color(0.7,1.0,0.96,0.40*lab_boost))
	for i: int in 2:
		var center: Vector2 = LAB_FLASKS[i]
		var pulse: float = 0.5+0.5*sin(clock*1.45+i*1.9)
		draw_circle(center,32.0+2.0*pulse,Color(0.3,1.0,0.9,0.11*lab_boost*(0.7+0.3*pulse)))
		draw_circle(center,22.0,Color(0.35,1.0,0.9,0.16*lab_boost*(0.7+0.3*pulse)))
		draw_rect(Rect2(center.x-11.0,center.y-24.0,22.0,52.0),Color(0.4,1.0,0.9,0.11*lab_boost*(0.7+0.3*pulse)))
		for b: int in 3:
			var rise: float = fposmod(clock*(0.42+b*0.05)+float(b)/3.0+i*0.23,1.0)
			var bubble := Vector2(center.x+(-7.0+b*7.0)+sin(clock*1.7+b+i)*2.0,center.y+23.0-rise*48.0)
			var bubble_alpha: float = clampf((0.45+0.40*sin(rise*PI))*lab_boost,0.45,0.85)
			draw_circle(bubble,2.4+1.2*(1.0-rise),Color(0.74,1.0,0.97,bubble_alpha))
			draw_circle(bubble+Vector2(-0.8,-0.8),0.9,Color(1.0,1.0,1.0,bubble_alpha*0.85))
	# Oven: three warm flickering flame layers in the firebox, arch reflection and six smoke puffs plus sparks.
	var oven_boost: float = 1.0+(0.25 if task_mask&(1<<4) else 0.0)
	var breath: float = 0.5+0.5*sin(clock*2.3)
	draw_circle(OVEN_FIRE+Vector2(0,5),36.0+4.0*breath,Color(1.0,0.48,0.16,0.20+0.10*breath))
	draw_arc(OVEN_FIRE+Vector2(0,4),30.0+2.0*breath,PI+0.25,TAU-0.25,28,Color(1.0,0.60,0.25,0.30+0.20*breath),4.0,true)
	for layer: int in 3:
		var layer_pulse: float = 0.5+0.5*sin(clock*(4.4+layer*1.1)+layer*1.8)
		var layer_alpha: float = clampf((0.28+0.37*layer_pulse)*oven_boost,0.28,0.65)
		var layer_scale: float = 1.28-0.20*layer+0.10*layer_pulse
		for t: int in 3:
			var fx: float = (t-1)*7.5+sin(clock*5.0+t*1.7+layer)*2.0
			draw_set_transform(OVEN_FIRE+Vector2(fx,7.0),0.08*sin(clock*6.0+t+layer),Vector2.ONE*layer_scale)
			draw_colored_polygon(flame_shape,Color(1.0,0.40+0.17*layer,0.10+0.10*layer,layer_alpha))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var smoke_boost: float = 1.2 if task_mask&(1<<4) else 0.85
	for j: int in 6:
		var rise: float = fposmod(clock*0.18+float(j)/6.0,1.0)
		var pos: Vector2 = CHIMNEY+Vector2(sin(clock*1.2+j*1.8)*12.0*rise-5.0*rise,-rise*84.0)
		var smoke_alpha: float = 0.18+0.16*sin(rise*PI)
		var smoke_radius: float = 5.0+(5.0+2.0*smoke_boost)*rise
		draw_circle(pos,smoke_radius,Color(0.86,0.74,0.62,smoke_alpha))
		draw_circle(pos+Vector2(4.0*rise,2.0),smoke_radius*0.72,Color(0.74,0.62,0.52,smoke_alpha*0.65))
		var spark_rise: float = fposmod(clock*0.52+float(j)/6.0,1.0)
		var spark: Vector2 = CHIMNEY+Vector2(sin(clock*2.4+j*2.1)*15.0*spark_rise-4.0*spark_rise,-spark_rise*82.0)
		var spark_alpha: float = clampf(0.55+0.30*sin(spark_rise*PI),0.55,0.85)
		draw_circle(spark,1.7+1.0*(1.0-spark_rise),Color(1.0,0.84,0.38,spark_alpha))
	# Upper terrace garland: nine strong warm bulbs with halos and task boosts.
	var garland_boost: float = 1.0
	if task_mask&(1<<5): garland_boost += 0.2
	if task_mask&(1<<13): garland_boost += 0.2
	for j: int in GARLAND.size():
		var glow_at: Vector2 = GARLAND[j]
		var pulse: float = 0.5+0.5*sin(clock*2.1+j*0.82)
		var bulb_alpha: float = clampf(0.45+0.40*pulse+0.10*(garland_boost-1.0),0.45,0.85)
		draw_circle(glow_at,11.0+2.0*pulse,Color(1.0,0.72,0.30,0.16+0.14*pulse))
		draw_circle(glow_at,5.2,Color(1.0,0.90,0.55,bulb_alpha))
		draw_circle(glow_at,2.4,Color(1.0,1.0,0.82,bulb_alpha*0.90))
	# Trophy showcase: bright beam, eight drifting gold motes and warm banner highlights.
	var trophy_light: float = clampf(0.65+0.035*medal_count()+0.022*completed_tasks(),0.65,1.35)
	var beam_pulse: float = 0.5+0.5*sin(clock*1.7)
	draw_rect(Rect2(TROPHY.x-34.0,TROPHY_BEAM_TOP,68.0,TROPHY.y-TROPHY_BEAM_TOP),Color(1.0,0.81,0.36,0.16+0.08*beam_pulse))
	draw_rect(Rect2(TROPHY.x-20.0,TROPHY_BEAM_TOP+4.0,40.0,TROPHY.y-TROPHY_BEAM_TOP-4.0),Color(1.0,0.86,0.46,0.18+0.08*beam_pulse))
	draw_rect(Rect2(TROPHY.x-8.0,TROPHY_BEAM_TOP+8.0,16.0,TROPHY.y-TROPHY_BEAM_TOP-8.0),Color(1.0,0.93,0.64,0.20+0.08*beam_pulse))
	draw_circle(TROPHY+Vector2(0,4),38.0,Color(1.0,0.8,0.35,0.20*trophy_light*beam_pulse))
	for j: int in 8:
		var rise: float = fposmod(clock*0.11+float(j)/8.0,1.0)
		var mote := Vector2(TROPHY.x+(float(j)-3.5)*8.0+sin(clock*0.8+j*1.5)*7.0,TROPHY.y+2.0-rise*(TROPHY.y-TROPHY_BEAM_TOP))
		var mote_alpha: float = clampf(0.70+0.25*sin(rise*PI),0.70,0.95)
		draw_circle(mote,1.8+0.8*float(j%2),Color(1.0,0.86,0.42,mote_alpha))
	for j: int in 2:
		var banner: Rect2 = BANNERS[j]
		var pulse: float = 0.5+0.5*sin(clock*2.0+j*1.9)
		draw_circle(banner.get_center(),44.0,Color(1.0,0.84,0.38,0.14*trophy_light*(0.7+0.3*pulse)))
		draw_rect(banner,Color(1.0,0.86,0.46,0.28*trophy_light*(0.5+0.5*pulse)))
	# Completion sparks.
	if spark_left>0:
		var t: float = 1.0-spark_left/0.7
		for j: int in 20:
			var dir := Vector2.from_angle(j*TAU/20.0)
			var pos: Vector2 = spark_at+dir*(18.0+96.0*t)
			draw_center(GEM,pos,j*0.7,16.0+10.0*t,Color(GOLD if j%2==0 else Color("fff3b0"),spark_left/0.7))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# Live speech plate from the table/garden: hidden by default, fades out after 3.5 s.
	var left: float = exchange_left if exchange_left>0.0 else speech_left
	if left>0.0 and (exchange_left>0.0 or speech_index>=0):
		var lines: PackedStringArray = exchange if exchange_left>0.0 else phrase_at(speech_index)
		bubble(lines,GOLD if exchange_left>0.0 else Color("4fffe1"),clampf(left/FADE_TIME,0.0,1.0))
	# Active reconstruction task: compact pulsing gold chip (key + short number).
	var task := next_task()
	if task>=0:
		var box := marker_rect(task)
		var pulse: float = 0.5+0.5*sin(clock*5.2)
		draw_style_box(chip_style,box)
		pulse_style.border_color = Color(1.0,0.946,0.69,0.35+0.5*pulse)
		draw_style_box(pulse_style,box.grow(2.0+2.0*pulse))
		key_icon(Vector2(box.position.x+19,box.get_center().y),15.0,Color("071229"))
		draw_text_center(chip_lines[task],box.position.x+30,box.get_center().y+5.5,box.size.x-38,15,Color("071229"))

