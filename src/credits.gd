extends "res://src/screen.gd"
signal home
const ART := preload("res://assets/ui/credits_duo.webp")
const AUTHOR := preload("res://src/author.gd")
# Fourteen warm, gently ironic family blocks: title, lead credit, ten scenes of gratitude,
# a playful warning and the closing line. LocCatalog carries the editorial English mirror.
const TEXT: Array[String] = [
	"КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА",
	"Руководитель и главный создатель игры — "+preload("res://src/author.gd").NAME,
	"Командир Артём собрал отряд, которому по силам даже техно-динозавры.",
	"Отряд героев: Командир Артём · Тёма-Щит · Тихомир · Навигатор Яна",
	"Дино-База: Доктор Екатерина · Профессор Ирина",
	"Главный изобретатель технозмей: Техно-Гений Леонид",
	"Доктор Екатерина лечит, чинит и терпеливо объясняет, почему опять всё заискрило.",
	"Профессор Ирина печёт хлеб и присматривает за Базой — даже когда там что-то взрывается.",
	"Техно-Гений Леонид изобрёл слишком много змеев. Мы всё равно его благодарим: без него не было бы приключения!",
	"Спасибо маме и папе — за терпение, тёплый чай и веру в нас. И за то, что не спрашивали каждый вечер: «Ну что, уже вышло?»",
	"Спасибо всей семье за идеи, честные отзывы, смешные опечатки и поддержку в три часа ночи.",
	"Каждый уровень начинался с «а что, если...» и заканчивался «ну ещё одну маленькую правку».",
	"Спасибо тебе, игрок! Ты кормишь Дино-Змея, спасаешь динозавров и доказываешь, что доброта сильнее Леонида.",
	"Сделано вместе"]
const BACK := Rect2(1000,608,235,78)
const SCROLL_SPEED := 53.0
const SCROLL_WIDTH := 434.0
var profile := false
var scroll := Node2D.new()
var sparks: Array[Sprite2D] = []
var clock := 0.0
var length := 0.0
var trail_extent := 0.0

func _ready() -> void:
	add_child(scroll)
	var last_index: int = TEXT.size()-1
	for i: int in TEXT.size():
		var label := Label.new()
		label.text = Loc.t("Руководитель и главный создатель игры — ")+AUTHOR.display_name() if i==1 else Loc.t(TEXT[i])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size.x = SCROLL_WIDTH
		label.add_theme_font_size_override("font_size",34 if i==0 else (30 if i==1 else (31 if i==last_index else 26)))
		label.modulate = GOLD if i==last_index else (CYAN if i==0 else (Color("ffe6a6") if i==1 else FONT_COLOR))
		label.position = Vector2(0,length)
		scroll.add_child(label)
		var line_h: float = maxf(label.get_minimum_size().y,float(label.get_theme_font_size("font_size")))
		trail_extent = length+line_h
		length += maxf(130,label.get_minimum_size().y+58)
	for i: int in 60:
		var s := Sprite2D.new()
		s.texture = preload("res://assets/arena/gem.svg")
		s.modulate = [GOLD,CYAN,Color("ff91ca")][i%3]
		add_child(s)
		sparks.append(s)
	layout()
	get_viewport().size_changed.connect(layout)
	_process(0)

func art_rect(view: Vector2) -> Rect2:
	# Cover-fit horizontally. Vertical overflow is deliberately kept below the picture: anchoring
	# to y=0 protects Dad's head on tall 20:9 canvases instead of centering the crop into his hair.
	var area: Vector2 = ART.get_size()*maxf(view.x/float(ART.get_width()),view.y/float(ART.get_height()))
	return Rect2((view-area)*Vector2(0.5,0.0),area)

func _draw() -> void:
	var view := get_viewport_rect().size
	draw_texture_rect(ART,art_rect(view),false)
	draw_rect(Rect2(0,0,origin.x+500*factor,view.y),Color("040925db"))
	draw_set_transform(origin,0,Vector2.ONE*factor)
	button(BACK,"К ОБ ИГРЕ" if profile else "В МЕНЮ",CYAN,true)

func _process(dt: float) -> void:
	clock += dt
	scroll.scale = Vector2.ONE*factor
	var band_w: float = origin.x+500.0*factor
	# Seamless loop: the travel equals the visible height plus the exact distance to the bottom
	# of the last block. The closing line leaves the top on the very frame block one enters at
	# the bottom, so the old trailing-length pause is gone (viewport ratios included).
	var bottom_local: float = maxf(1.0,(get_viewport_rect().size.y-origin.y)/factor)
	var loop_distance: float = bottom_local+trail_extent
	var travel: float = fposmod(clock*SCROLL_SPEED,loop_distance)
	scroll.position = Vector2((band_w-SCROLL_WIDTH*factor)*0.5,origin.y+(bottom_local-travel)*factor)
	for i: int in sparks.size():
		var n: int = i/20
		var t: float = fposmod(clock*0.58+n*0.33,1)
		var center := Vector2(635+n*231,125+(n%2)*202)
		var offset := Vector2.from_angle(i*TAU/20)*(120+i%4*19)*t
		sparks[i].position = origin+(center+offset+Vector2(0,85*t*t))*factor
		sparks[i].modulate.a = sin(t*PI)*0.73
		sparks[i].scale = Vector2.ONE*(0.29-t*0.21)*factor

func _input(e: InputEvent) -> void:
	if tapped(e) and BACK.has_point(pointer(e)):
		get_viewport().set_input_as_handled()
		home.emit()
