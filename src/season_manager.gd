extends Node2D
const NAMES := ["Авто","Зима","Весна","Лето","Осень"]
const LIGHT := [Color.WHITE,Color("79dcff"),Color("caffcb"),Color("ffde60"),Color("ff9f3c")]
const MAPLE := [Color("ffcc33"),Color("ff7b24"),Color("e83b3b")]
const FLAKES := preload("res://assets/arena/season.svg")
var season := 1
var pieces: Array[Sprite2D] = []
var age := 0.0
var area := Vector2(1280,720)

static func resolve(mode: int,month: int) -> int:
	if mode!=0:
		return mode
	return 1+floori((month%12)/3.0)

func _ready() -> void:
	for i: int in 38:
		var s := Sprite2D.new()
		s.texture = FLAKES
		s.hframes = 4
		s.scale = Vector2.ONE*(0.24+0.052*(i%5))
		s.modulate.a = 0.34+0.11*(i%4)
		add_child(s)
		pieces.append(s)
	area = get_viewport_rect().size
	get_viewport().size_changed.connect(resized)

func resized() -> void:
	area = get_viewport_rect().size

func configure(mode: int) -> void:
	season = resolve(mode,Time.get_date_dict_from_system().month)
	for i: int in pieces.size():
		var s := pieces[i]
		s.frame = season-1
		s.modulate = MAPLE[i%3] if season==4 else Color.WHITE
		s.modulate.a = 0.46+0.12*(i%4)
	advance(0,true)

func advance(dt: float,enabled: bool) -> void:
	modulate.a = 1 if enabled else 0
	if not enabled:
		return
	age += dt
	for i: int in pieces.size():
		var s := pieces[i]
		var phase := i*2.7+age*(0.78+0.13*(i%5))
		var x := i*439.0
		var y := i*173.0
		match season:
			1:
				y += age*(34+i%7*9)
				x += age*12+sin(phase)*42
				s.rotation = phase*0.67
			2:
				y += age*(32+i%6*6)+cos(phase)*11
				x += age*48+sin(phase)*63
				s.rotation = i+sin(phase)*0.86
			3:
				y -= age*(21+i%6*6)
				x += sin(phase)*38+age*18
				s.rotation = phase*0.31
				s.modulate.a = 0.62+0.35*sin(phase*1.9)
			4:
				y += age*(48+i%7*6)+cos(phase*2)*8
				x += age*23+sin(phase)*98
				s.rotation = 0.36+cos(phase)*1.12
		s.position = Vector2(fposmod(x,area.x+56)-28,fposmod(y,area.y+56)-28)
