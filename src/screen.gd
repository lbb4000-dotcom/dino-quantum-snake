extends Node2D
const GOLD := Color("ffcb58")
const CYAN := Color("4fffe1")
const PALE := Color("b4d7fa")
const INK := Color("071229")
const FONT_COLOR := Color("f6fbff")
const PANEL_SHADOW := Color("02051880")
var origin := Vector2.ZERO
var factor := 1.0
var _panel_box := StyleBoxFlat.new()

func show_screen(_where: int) -> void:
	pass

func open_album(_source: int) -> void:
	pass

func start_prologue(_from: Variant = false) -> void:
	pass

func start_credits(_profile: bool) -> void:
	pass

func celebrate_fireworks(_bursts: int = 4) -> void:
	pass

func layout() -> void:
	var safe := get_viewport_rect()
	if OS.has_feature("mobile"):
		var clipped := safe.intersection(get_viewport().get_screen_transform().affine_inverse()*Rect2(DisplayServer.get_display_safe_area()))
		if clipped.has_area():
			safe = clipped
	factor = minf(safe.size.x/1280,safe.size.y/720)
	origin = safe.get_center()-Vector2(640,360)*factor
	queue_redraw()

func panel(r: Rect2, color: Color, outline: Color, radius: int = 18, ornaments: bool = true) -> void:
	# One reusable StyleBox owns the rounded silhouette, border and shadow. Every surface gets
	# the feathered sheen and bevelled edges; only spacious panels/cards opt into corner ornaments.
	_panel_box.bg_color = color
	_panel_box.border_color = outline
	_panel_box.set_corner_radius_all(radius)
	_panel_box.set_border_width_all(2)
	_panel_box.shadow_color = PANEL_SHADOW
	_panel_box.shadow_size = 8
	draw_style_box(_panel_box,r)
	_tech_finish(r,outline,float(radius),ornaments)

func _tech_finish(r: Rect2, outline: Color, radius: float, ornaments: bool = true) -> void:
	var w: float = r.size.x
	var h: float = r.size.y
	if w<18.0 or h<14.0:
		return
	# Soft upper light: brightest at the rim and fading to zero toward the card body.
	var band_inset: float = minf(radius*0.64+1.0,w*0.22)
	var band_top: float = r.position.y+2.6
	var band_h: float = clampf(h*0.27,2.0,17.0)
	var band_w: float = w-2.0*band_inset
	if band_w>2.0 and h>=22.0:
		var sheen := PackedColorArray([Color(1.0,1.0,1.0,0.155),Color(1.0,0.98,0.91,0.078),Color(1.0,1.0,1.0,0.0),Color(1.0,1.0,1.0,0.0)])
		draw_polygon(PackedVector2Array([Vector2(r.position.x+band_inset,band_top),Vector2(r.position.x+band_inset,band_top+band_h),Vector2(r.end.x-band_inset,band_top+band_h),Vector2(r.end.x-band_inset,band_top)]),sheen)
		# A narrow specular stroke sits on the upper interior bevel.
		var rim: float = radius*0.72
		draw_line(Vector2(r.position.x+rim,r.position.y+1.6),Vector2(r.end.x-rim,r.position.y+1.6),Color(outline.lightened(0.46),0.60),1.0,true)
	# Thin inner chamfer: bright top lip, shaded underside and faint vertical returns.
	draw_line(Vector2(r.position.x+radius*0.78,r.end.y-1.65),Vector2(r.end.x-radius*0.78,r.end.y-1.65),Color(0.01,0.025,0.075,0.38),1.2,true)
	if h>36.0:
		draw_line(Vector2(r.position.x+1.65,r.position.y+radius),Vector2(r.position.x+1.65,r.end.y-radius),Color(1,1,1,0.055),1.0,true)
		draw_line(Vector2(r.end.x-1.65,r.position.y+radius),Vector2(r.end.x-1.65,r.end.y-radius),Color(0.01,0.025,0.075,0.22),1.0,true)
	# Instrument chrome is for spacious cards only. Buttons pass ornaments=false; compact pills
	# (h<=58) keep their sheen and chamfer without braces competing with text or icons.
	if ornaments and h>58.0 and w>=74.0:
		var accent := outline.lightened(0.30)
		accent.a = 0.88
		# Short, fine brackets hug the outer rim, leaving the interior safe for headings and art.
		var inset: float = clampf(radius*0.24,3.0,5.5)
		var arm: float = clampf(minf(w,h)*0.14,6.0,10.0)
		var thickness: float = 1.35 if minf(w,h)>=44.0 else 1.05
		draw_polyline(PackedVector2Array([Vector2(r.position.x+inset,r.position.y+inset+arm),Vector2(r.position.x+inset,r.position.y+inset),Vector2(r.position.x+inset+arm,r.position.y+inset)]),accent,thickness,true)
		draw_polyline(PackedVector2Array([Vector2(r.end.x-inset-arm,r.end.y-inset),Vector2(r.end.x-inset,r.end.y-inset),Vector2(r.end.x-inset,r.end.y-inset-arm)]),Color(accent,0.68),thickness,true)
		# Micro telemetry: three fading ticks live on the same spacious cards as the brackets.
		if w>=132.0:
			var marker := outline.lightened(0.42)
			for i: int in 3:
				marker.a = 0.52-0.13*i
				draw_rect(Rect2(r.end.x-radius*0.76-20.0+i*6.0,r.position.y+6.4,3.2,2.0),marker)

func line(s: String, x: float, y: float, w: float, px: int, color: Color = FONT_COLOR, left: bool = false) -> void:
	s = Loc.t(s)
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var size: int = mini(px,floori(px*w/maxf(width,1)))
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER,w,size,color)

func button(r: Rect2, s: String, tint: Color = CYAN, solid: bool = false, px: int = 27) -> void:
	panel(r,tint if solid else Color("102541"),tint,18,false)
	line(s,r.position.x+12,r.get_center().y+px*0.34,r.size.x-24,px,INK if solid else tint)

# Recessed luminous meter used for achievement, talent and pilot progress. It shares the re-used
# style box with panel(); the fill has its own tight gloss and shaded heel so it never reads flat.
func meter(r: Rect2, ratio: float, tint: Color, ticks: int = 0) -> void:
	var value: float = clampf(ratio,0.0,1.0)
	_panel_box.bg_color = Color("061229")
	_panel_box.border_color = Color(tint,0.55)
	_panel_box.set_corner_radius_all(maxi(2,floori(r.size.y*0.5)))
	_panel_box.set_border_width_all(1)
	_panel_box.shadow_color = Color(0,0,0,0)
	_panel_box.shadow_size = 0
	draw_style_box(_panel_box,r)
	var inner: Rect2 = r.grow(-2.0)
	if value>0.0 and inner.size.x>0.0 and inner.size.y>0.0:
		var fw: float = maxf(1.0,inner.size.x*value)
		draw_rect(Rect2(inner.position,Vector2(fw,inner.size.y)),Color(tint,0.90))
		var gloss_h: float = maxf(1.0,inner.size.y*0.34)
		draw_rect(Rect2(inner.position,Vector2(fw,gloss_h)),Color(1,1,1,0.32))
		if inner.size.y>=7.0:
			draw_rect(Rect2(inner.position.x,inner.position.y+inner.size.y-maxf(1.0,inner.size.y*0.24),fw,maxf(1.0,inner.size.y*0.24)),Color(0.01,0.04,0.12,0.28))
	if ticks>1:
		for j: int in range(1,ticks):
			var x: float = inner.position.x+inner.size.x*float(j)/float(ticks)
			draw_line(Vector2(x,r.position.y+1.5),Vector2(x,r.end.y-1.5),Color(INK,0.60),1.0,true)

func pointer(e: InputEvent) -> Vector2:
	return (e.position-origin)/factor

func tapped(e: InputEvent) -> bool:
	return (e is InputEventScreenTouch and e.pressed and not e.canceled) or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT)

const CLOSE_HELP := Rect2(878,592,323,78)
const GUIDE_PREV := Rect2(79,592,258,78)
const GUIDE_NEXT := Rect2(514,592,258,78)
const GUIDE_TITLES := ["БОЙ, ВРАГИ И БОССЫ","РОСТ, ЗВЁЗДЫ, КУБКИ И МЕДАЛИ","АНГАР, РЕЛИКВИИ И ДИНО-БАЗА","ТАКТИКА И КВАНТОВЫЙ ТУРНИР"]
const TIP_ICONS := [preload("res://assets/arena/bot.svg"),preload("res://assets/arena/bot.svg"),preload("res://assets/arena/egg.svg"),preload("res://assets/arena/boss5.svg")]
const TIPS := [
	["Зелёный враг","Выше уровнем — ешь в лоб или режь хвост!","Равного подрежь хвостом. Клинок ест даже равных."],
	["Красный враг","Он может откусить твой хвост. Уводи шею!","Используй щит, мину или Мега-Силу."],
	["Золотое яйцо","Обвей яйцо хвостом или держись рядом.","В режиме Сопровождения спаси всех малышей — и вперёд!"],
	["Страж и Босс","Заведи на мину, бей хвостом или Мега-Силой.","Одна активация Мега-Силы снимает до 1 пластины."],
	["Уровни 1–6","Собирай кристаллы, чтобы стать толще. На уровнях 3 и 5","выбирай навык. При гибели теряешь один уровень."],
	["90 звёзд","30 этапов: 5 биомов по 6 режимов. Сундуки на 10, 20, 35 и 65★.","За 65★ — Легендарный Реактор «Сверхновая» и 2 ключа."],
	["7 званий Арены","Выполняй контракты, удерживай № 1 до короны Короля.","Звания усиливают рывок, заряд, сбор и защиту."],
	["Пилот и медали","20 ур. За уровень +2% к монетам и 30 монет.","В разделе «Медали» ждут 12 наград отряда."],
	["Арсенал","Нос, Броня, Хвост и Ядро. Прокачивай до уровня 5.","Слияние 3 → 1 повышает редкость предмета."],
	["Биомы","Оазис заряжает, гейзер жжёт, лёд ускоряет.","Катушка даёт турбо. Красный реактор обжигает."],
	["Ангар","Открывай сундуки, развивай таланты и меняй скины.","Пятый золотой сундук гарантирует Эпик или выше."],
	["Дино-База","Спаси 10 динозавров ради их постоянных бонусов.","Выбери одного боевого спутника — он полетит с тобой."],
	["Препятствия и барьеры","Колонны, скалы, лёд и пилоны: обходи или тарань.","Кристаллы: Разбей на Рывке, в Мега-Силе или с Ур. 4+."],
	["Щитоносцы и минеры","Энергощит спереди не пробить лобовой атакой.","Заходи в бок; мины обходи или сноси в Мега-Силе."],
	["Квантовый Турнир","Три фазы: Разгон, Отсев с сужением, Финал с Чемпионом.","Три победы подряд дают Обычный ключ."],
	["Турели Леонида","Стационарные пушки бьют лазером по линии огня.","Следи за прицелом на арене и не стой на повороте."]
]
var guide_page := 0

func guide_press(p: Vector2, audio: SoundRack) -> bool:
	if CLOSE_HELP.has_point(p):
		audio.cue(ArenaPowers.Sound.UI)
		return true
	if GUIDE_PREV.has_point(p) and guide_page>0:
		guide_page -= 1
	elif GUIDE_NEXT.has_point(p) and guide_page<GUIDE_TITLES.size()-1:
		guide_page += 1
	else:
		return false
	audio.cue(ArenaPowers.Sound.UI)
	queue_redraw()
	return false

func manual() -> void:
	line(GUIDE_TITLES[guide_page],72,76,900,42,GOLD,true)
	for i: int in 4:
		var y := 111+i*117
		var c: Color = [CYAN,Color("ff8575"),GOLD,Color("bb9eff")][i]
		var tip: Array = TIPS[guide_page*4+i]
		panel(Rect2(73,y,1134,104),Color("102541"),c)
		if guide_page==0:
			draw_texture_rect(TIP_ICONS[i],Rect2(94,y+11,82,82),false,c if i<2 else Color.WHITE)
		else:
			draw_circle(Vector2(134,y+52),32,c)
			line(str(i+1),102,y+64,64,35,INK)
		line(tip[0],195,y+62,250,29,c,true)
		line(tip[1],464,y+43,715,26,FONT_COLOR,true)
		line(tip[2],464,y+78,715,26,PALE,true)
	button(GUIDE_PREV,"‹ НАЗАД",CYAN if guide_page else Color("506583"))
	line("%d / %d"%[guide_page+1,GUIDE_TITLES.size()],337,643,177,31,GOLD)
	button(GUIDE_NEXT,"ДАЛЕЕ ›",CYAN if guide_page<GUIDE_TITLES.size()-1 else Color("506583"))
	button(CLOSE_HELP,"ПОНЯТНО",CYAN,true,31)
