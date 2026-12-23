extends "res://src/screen.gd"
signal home
const ART := preload("res://assets/ui/credits_duo.webp")
const AUTHOR := preload("res://src/author.gd")
const TEXT: Array[String] = [
	"КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА",
	"Руководитель и главный создатель игры — "+preload("res://src/author.gd").NAME,
	"Отряд героев: Командир Артём · Тёма-Щит · Тихомир · Навигатор Яна",
	"Дино-База: Доктор Екатерина · Профессор Ирина",
	"Главный изобретатель технозмей: Техно-Гений Леонид",
	"Сделано вместе"]
const BACK := Rect2(1000,608,235,78)
var profile := false
var scroll := Node2D.new()
var sparks: Array[Sprite2D] = []
var clock := 0.0
var length := 0.0

func _ready() -> void:
	add_child(scroll)
	for i: int in TEXT.size():
		var label := Label.new()
		label.text = Loc.t("Руководитель и главный создатель игры — ")+AUTHOR.display_name() if i==1 else Loc.t(TEXT[i])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size.x = 434
		label.add_theme_font_size_override("font_size",32 if i==0 or i==5 else 27)
		label.modulate = GOLD if i==5 else (CYAN if i==0 else FONT_COLOR)
		label.position = Vector2(0,length)
		scroll.add_child(label)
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

func _draw() -> void:
	var view := get_viewport_rect().size
	var area: Vector2 = ART.get_size()*maxf(view.x/1024,view.y/576)
	draw_texture_rect(ART,Rect2((view-area)*0.5,area),false)
	draw_rect(Rect2(0,0,origin.x+500*factor,view.y),Color("040925db"))
	draw_set_transform(origin,0,Vector2.ONE*factor)
	button(BACK,"К ПРОФИЛЮ" if profile else "В МЕНЮ",CYAN,true)

func _process(dt: float) -> void:
	clock += dt
	scroll.scale = Vector2.ONE*factor
	var band_w: float = origin.x+500.0*factor
	scroll.position = Vector2((band_w-434.0*factor)*0.5,origin.y+(575.0-fposmod(clock*53.0,length+730.0))*factor)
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
