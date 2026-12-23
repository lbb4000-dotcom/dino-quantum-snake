extends "res://src/meta_screen.gd"
const G = preload("res://src/gear_catalog.gd")
const GEAR := preload("res://assets/arena/gear.svg")
const DINO := preload("res://assets/arena/dinos.svg")
const EQUIP := Rect2(453,476,198,72)
const BOOST := Rect2(666,476,261,72)
const MERGE := Rect2(942,476,282,72)
const DREAM := Rect2(851,584,373,66)
const LEFT := Rect2(450,589,93,61)
const RIGHT := Rect2(720,589,93,61)
const PET := Rect2(724,580,476,76)
const OKAY := Rect2(406,512,468,75)
const TABS := ["АРСЕНАЛ","СУНДУКИ","ТАЛАНТЫ","СКИНЫ"]
var tab := 0
var selected := 0
var animal := 0
var gallery := false
var reveal := -1
var flash := 0.0
var notice := ""

func reset_shop() -> void:
	tab = 0
	page = 0
	selected = maxi(0,save.data.inventory.size()-1)
	page = selected/8
	gallery = false
	reveal = -1
	animal = maxi(0,save.data.active_companion)
	notice = ""

func tab_box(j: int) -> Rect2:
	return Rect2(49+298*j,125,282,60)

func cell(j: int) -> Rect2:
	return Rect2(49+j%4*94,328+floori(j/4.0)*111,85,101)

func socket(j: int) -> Rect2:
	return Rect2(49+298*j,202,282,91)

func training(j: int) -> Rect2:
	return Rect2(51+j%3*396,211+floori(j/3.0)*178,377,159)

func skin_box(j: int) -> Rect2:
	return Rect2(52+j%4*297,206+floori(j/4.0)*181,278,162)

func chest_box(j: int) -> Rect2:
	return Rect2(75+586*j,212,544,345)

func pet_box(j: int) -> Rect2:
	return Rect2(52+(j%5)*237,135+floori(j/5.0)*157,220,143)

func icon(tex: Texture2D,j: int,pos: Vector2,width: float,c: Color) -> void:
	draw_texture_rect_region(tex,Rect2(pos-Vector2.ONE*width/2,Vector2.ONE*width),Rect2(j*96,0,96,96),c)

func arsenal() -> void:
	var d := save.data
	for j: int in 4:
		var r := socket(j)
		var k: int = d.equipped[j]
		var item: Variant = d.inventory[k] if k>=0 else null
		var ok := G.valid(item)
		var c: Color = G.TINT[item.rarity] if ok else PALE
		panel(r,Color("132644"),c)
		if ok:
			icon(GEAR,item.id,r.position+Vector2(42,45),69,c)
		line(G.TYPE[j],r.position.x+78,237,192,20,c)
		line(G.NAMES[item.id] if ok else "Свободно",r.position.x+73,272,201,23)
	button(DREAM,"‹ К АРСЕНАЛУ" if gallery else "ВИТРИНА МЕЧТЫ  ›",GOLD)
	if gallery:
		for j: int in 4:
			var id := 2+3*j
			var x := 50+j*298
			panel(Rect2(x,315,282,244),Color("302849"),GOLD)
			icon(GEAR,id,Vector2(x+141,360),76,GOLD)
			line(G.NAMES[id],x+6,419,270,24,GOLD)
			line(["Режет лёд и дронов","Сердце и волна","Мини-мины при рывке","Волна и +1,5 с Мега"][j],x+9,457,264,21)
			line(["35★ или золотой","1000 кубков дают эпик","65★ или золотой сундук","1500 кубков"][j],x+7,504,268,22,CYAN)
			line(["На легенде ест равных","Слей 3 эпика в легенду","Или слей 3 эпика","Или золотой сундук"][j],x+8,538,266,20,PALE)
		return
	if d.inventory.is_empty():
		line("Первый предмет ждёт в сундуке!",60,397,1160,37,GOLD)
		line("Заработай монеты в бою или забери награды за звёзды и кубки.",60,467,1160,27,PALE)
		return
	for j: int in 8:
		var k := page*8+j
		if k>=d.inventory.size():
			break
		var item: Variant = d.inventory[k]
		if not G.valid(item):
			continue
		var r := cell(j)
		var c: Color = G.TINT[item.rarity]
		panel(r,INK.lerp(c,0.38 if k==selected else 0.08),Color.WHITE if k==selected else c,12)
		icon(GEAR,item.id,r.position+Vector2(42,36),60,c)
		line(("✓ " if k in d.equipped else "")+Loc.t("Ур.")+str(item.level),r.position.x,r.end.y-10,85,19,c)
	button(LEFT,"‹",CYAN,false,38)
	button(RIGHT,"›",CYAN,false,38)
	line("%d / %d"%[page+1,ceili(d.inventory.size()/8.0)],548,630,166,26)
	var item: Variant = d.inventory[selected]
	if not G.valid(item):
		return
	var c: Color = G.TINT[item.rarity]
	var cost := G.cost(item)
	var ready := G.group(d,selected).size()==3
	line(G.NAMES[item.id],457,358,770,36,c,true)
	line(Loc.tf("%s   •   Ур. %d / 5   •   %s",[Loc.t(G.RANK[item.rarity]),item.level,Loc.t(G.TYPE[item.id/3])]),457,403,762,24,PALE,true)
	line(G.detail(item),457,434,766,22,FONT_COLOR,true)
	var comparison := G.compare_item(d,selected)
	line(comparison,457,463,766,21,Color("ff687b") if comparison.ends_with("▼") else CYAN,true)
	button(EQUIP,"СНЯТЬ" if selected in d.equipped else "НАДЕТЬ",CYAN,true)
	button(BOOST,Loc.t("УЛУЧШИТЬ · ")+str(cost) if cost>0 else "МАКС. УРОВЕНЬ",GOLD if cost>0 and d.coins>=cost else PALE,false,22)
	button(MERGE,"СЛИЯНИЕ 3→1!",GOLD if ready else PALE,ready,24)

func chest_text(free: int, gold: bool) -> String:
	return Loc.t("ОТКРЫТЬ КЛЮЧОМ ×")+str(free) if free else Loc.t("ОТКРЫТЬ · 500" if gold else "ОТКРЫТЬ · 200")

func open_chest(gold: bool, roll: int = -1) -> bool:
	var index: int = save.chest(gold,roll)
	if index < 0:
		notice = "Недостаточно монет"
		return false
	reveal = index
	save.save()
	sound.play_cue(ArenaPowers.Sound.CHEST_OPEN)
	var item: Dictionary = save.data.inventory[index]
	if int(item.rarity) >= 2:
		music.play_jingle(MusicRack.Track.JINGLE_CHEST)
		celebrate_fireworks(3)
	flash = 1.0
	create_tween().tween_method(animate,1.0,0.0,0.45)
	return true

func chests() -> void:
	var d := save.data
	for j: int in 2:
		var r := chest_box(j)
		var x := r.position.x
		var c := GOLD if j else CYAN
		panel(r,INK.lerp(c,0.08),c)
		line("ЗОЛОТОЙ КВАНТОВЫЙ СУНДУК" if j else "ОБЫЧНЫЙ КВАНТОВЫЙ СУНДУК",x+8,261,528,30,c)
		panel(Rect2(x+202,287,140,79),INK.lerp(c,0.35),c,14)
		draw_rect(Rect2(x+201,314,142,8),c)
		draw_rect(Rect2(x+257,306,30,33),INK)
		draw_circle(Vector2(x+272,322),8,c)
		line("55% редкий · 37% эпик · 8% легенда" if j else "70% обычный · 27% редкий · 3% эпик",x+8,404,528,23)
		line(Loc.tf("+60 XP · Эпик или лучше на 5-м · %d/5",[d.chest_pity]) if j else Loc.t("+25 XP за открытие"),x+9,444,526,22,PALE)
		var free: int = d.gold_chests if j else d.free_chests
		button(Rect2(x+39,466,466,68),chest_text(free,j==1),c,true)
	line("Реликвии — только в золотом сундуке на ранге эпик и выше",390,627,828,24,GOLD)
	if reveal>=0:
		var item: Dictionary = d.inventory[reveal]
		var c: Color = G.TINT[item.rarity]
		draw_rect(Rect2(-640,-360,2560,1440),Color("040921ef"))
		for j: int in 24:
			var v := Vector2.from_angle(j*TAU/24)
			draw_line(Vector2(640,266)+v*115,Vector2(640,266)+v*(166 if j%2 else 215),Color(c,0.28),6,true)
		draw_circle(Vector2(640,266),119,Color(c,0.16))
		icon(GEAR,item.id,Vector2(640,266),185,c)
		line(Loc.t(G.RANK[item.rarity]).to_upper()+Loc.t(" ПРЕДМЕТ"),50,98,1180,42,c)
		line(G.NAMES[item.id],100,410,1080,39,c)
		line(G.detail(item),100,449,1080,25)
		var comparison := G.compare_item(d,reveal)
		line(comparison,100,488,1080,22,Color("ff687b") if comparison.ends_with("▼") else CYAN)
		button(OKAY,"В АРСЕНАЛ  ›",c,true)
		draw_rect(Rect2(-640,-360,2560,1440),Color(c,flash))

func base_view() -> void:
	var d := save.data
	for j: int in 10:
		var r := pet_box(j)
		var found := bool(d.rescued_mask&(1<<j))
		var c := GOLD if j==animal else (CYAN if found else Color("6780a2"))
		panel(r,INK.lerp(c,0.19 if j==animal else 0.06),c)
		icon(DINO,j,r.position+Vector2(110,52),91,c)
		line(G.DINOS[j],r.position.x+6,r.end.y-18,208,23,c)
		if j==d.active_companion:
			line("✓",r.position.x+171,r.position.y+36,39,29,GOLD)
	var owned := bool(d.rescued_mask&(1<<animal))
	line(Loc.t(G.DINOS[animal])+Loc.t("    •    Постоянно ")+Loc.t(G.PASSIVE[animal]),54,486,1172,32,GOLD)
	line(G.TASK[G.ROLES[animal]],53,539,1174,27)
	var eggs := 0
	for j: int in range(5,10):
		eggs += (d.rescued_mask>>j)&1
	var hint := Loc.tf("Победи босса %d-6",[animal+1]) if animal<5 else Loc.tf("Взломай Золотое Яйцо в любом бою (спасено %d/5)",[eggs])
	button(PET if owned else Rect2(417,580,796,76),("В ОТРЯДЕ  ✓" if d.active_companion==animal else "В БОЙ!") if owned else hint,CYAN if owned else PALE,owned)

func workshop(base: bool) -> void:
	var d := save.data
	draw_texture_rect(RadioFeed.FACES[6 if base else 4],Rect2(50,14,99,99),false)
	line("ДИНО-БАЗА ПРОФЕССОРА ИРИНЫ" if base else "АНГАР ДОКТОРА ЕКАТЕРИНЫ",173,72,760,40,CYAN,true)
	
	if base:
		line("Пассивные бонусы работают от всех спасённых сразу. Выбери 1 Спутника в бой!",171,111,768,20,GOLD,true)
		base_view()
		return
	for j: int in 4:
		button(tab_box(j),TABS[j],CYAN,j==tab,25)
	match tab:
		0: arsenal()
		1: chests()
		2:
			for j: int in 6:
				var r := training(j)
				var lv: int = d.talents[j]
				var x := r.position.x
				panel(r,Color("102541"),CYAN)
				line(G.TALENTS[j],x,r.position.y+41,377,29,CYAN)
				line(Loc.t("Сейчас: ")+G.talent(j,lv)+(Loc.tf(" → Ур. %d: ",[lv+1])+G.talent(j,lv+1) if lv<5 else ""),x,r.position.y+82,377,23)
				line(Loc.tf("Ур. %d/5   •   ",[lv])+(Loc.t("Улучшить ")+str(G.TRAIN[lv]) if lv<5 else Loc.t("МАКС.")),x,r.position.y+129,377,23,GOLD)
		3:
			for j: int in 8:
				var r := skin_box(j)
				var c: Color = G.COLORS[j]
				var price := str(G.PRICES[j])+Loc.t(" мон.")
				if j in [1,2,7]:
					price += Loc.t(" или ")+("2-6" if j==1 else ("3-6" if j==2 else "5-6"))
				panel(r,INK.lerp(c,0.13),c)
				line(G.SKINS[j],r.position.x+6,r.position.y+100,266,24)
				line(("ВЫБРАН ✓" if d.active_skin==j else "ВЫБРАТЬ") if d.unlocked_skins&(1<<j) else price,r.position.x+6,r.end.y-19,266,21,GOLD)
	if tab==3:
		line("Облик твоей змеи и цвет шлейфа в бою",397,628,807,26,CYAN)
	if reveal<0:
		line("Ошибка записи прогресса" if save.failed else notice,40,699,1200,23,GOLD)

func animate(value: float) -> void:
	flash = value
	queue_redraw()

func select_item(k: int) -> void:
	selected = k
	page = k/8
	gallery = false
	tab = 0

func close_chest() -> void:
	music.stop_jingle()
	select_item(reveal)
	reveal = -1
	queue_redraw()

func shop_input(p: Vector2,base: bool) -> void:
	var d := save.data
	if reveal>=0:
		if OKAY.has_point(p):
			ui()
			close_chest()
		return
	notice = ""
	queue_redraw()
	if base:
		for j: int in 10:
			if pet_box(j).has_point(p):
				ui()
				animal = j
		if PET.has_point(p) and d.rescued_mask&(1<<animal):
			ui()
			d.active_companion = animal
			save.save()
		return
	for j: int in 4:
		if tab_box(j).has_point(p):
			ui()
			tab = j
			gallery = false
			return
	match tab:
		0:
			if DREAM.has_point(p):
				ui()
				gallery = not gallery
				return
			for j: int in 4:
				if socket(j).has_point(p) and d.equipped[j]>=0:
					ui()
					select_item(d.equipped[j])
					return
			if gallery or d.inventory.is_empty():
				return
			var pages := ceili(d.inventory.size()/8.0)
			if LEFT.has_point(p) or RIGHT.has_point(p):
				ui()
				select_item(8*posmod(page+(1 if RIGHT.has_point(p) else -1),pages))
				return
			for j: int in 8:
				if cell(j).has_point(p) and page*8+j<d.inventory.size():
					ui()
					select_item(page*8+j)
					return
			if not G.valid(d.inventory[selected]):
				return
			if EQUIP.has_point(p):
				ui()
				G.toggle(d,selected)
			elif BOOST.has_point(p):
				ui()
				if not G.upgrade(d,selected):
					notice = "Уже Ур. 5" if d.inventory[selected].level>=5 else "Недостаточно монет"
					return
			elif MERGE.has_point(p):
				ui()
				var result := G.fuse(d,selected)
				if result<0:
					notice = "Нужны три одинаковые вещи одной редкости ниже легендарной"
					return
				sound.cue(ArenaPowers.Sound.EGG)
				select_item(result)
				notice = "Слияние успешно! Сохранён лучший уровень."
			else:
				return
			save.save()
		1:
			for j: int in 2:
				if Rect2(chest_box(j).position.x+39,466,466,68).has_point(p):
					ui()
					open_chest(j==1)
					return
		2,3:
			for j: int in (6 if tab==2 else 8):
				if (training(j) if tab==2 else skin_box(j)).has_point(p):
					ui()
					if G.train(d,j) if tab==2 else G.recolor(d,j):
						save.save()
					else:
						notice = "Уже Ур. 5" if tab==2 and d.talents[j]==5 else "Недостаточно монет"
					return
const PRIZE_GO := Rect2(367,505,546,82)
const PRIZE_OK := Rect2(500,607,280,64)
var prize := false
var prize_item := -1
var prize_coins := 0
var prize_chest := 0
var previews := Node2D.new()

func stage_skins() -> void:
	add_child(previews)
	previews.hide()
	for id: int in 8:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/skin.gdshader")
		mat.set_shader_parameter("dye",G.COLORS[id])
		for j: int in 4:
			var part := Sprite2D.new()
			part.texture = preload("res://assets/arena/head.svg") if j==3 else preload("res://assets/arena/plate.svg")
			part.position = skin_box(id).position+Vector2(74+39*j,45)
			part.scale = Vector2.ONE*(0.54 if j==3 else 0.29+j*0.055)
			if id:
				part.material = mat
			previews.add_child(part)

func celebrate(coins: int, chest_id: int, item_index: int, medal: bool = false) -> void:
	prize = true
	prize_coins = coins
	prize_chest = chest_id
	prize_item = item_index
	sound.cue(ArenaPowers.Sound.WIN if medal else ArenaPowers.Sound.EGG)
	flash = 1.0
	create_tween().tween_method(animate,1.0,0.0,0.4)
	queue_redraw()

func award(j: int, stellar: bool) -> void:
	var d := save.data
	var before: int = d.coins
	var items: int = d.inventory.size()
	var free: int = d.free_chests
	var gold: int = d.gold_chests
	if claim(stellar,j):
		celebrate(d.coins-before,2 if d.gold_chests>gold else (1 if d.free_chests>free else 0),items if items<d.inventory.size() else -1)

func presentation() -> void:
	draw_rect(Rect2(-640,-360,2560,1440),Color("050c20fb"))
	var item: Dictionary = save.data.inventory[prize_item] if prize_item>=0 else {}
	var c: Color = G.TINT[item.rarity] if prize_item>=0 else GOLD
	line("НАГРАДА ПОЛУЧЕНА!",98,91,1084,48,c)
	var center := Vector2(640,245)
	for j: int in 30:
		var v := Vector2.from_angle(j*TAU/30)
		draw_line(center+v*99,center+v*(131 if j%2 else 176),Color(c,0.36),7,true)
	draw_circle(center,95,Color(c,0.17))
	var title := Loc.tf("+%d монет",[prize_coins]) if prize_coins else ""
	var sub := ""
	if prize_item>=0:
		icon(GEAR,item.id,center,164,c)
		title = Loc.t(G.NAMES[item.id])
		sub = Loc.t(G.RANK[item.rarity])+" • "+G.detail(item)
		if prize_coins:
			title += Loc.tf("  +%d монет",[prize_coins])
	elif prize_chest:
		var tint := CYAN if prize_chest==1 else GOLD
		panel(Rect2(569,195,142,100),INK.lerp(tint,0.35),tint)
		draw_rect(Rect2(570,231,140,10),tint)
		draw_circle(center,16,tint)
		title = Loc.t("Обычный сундук" if prize_chest==1 else "Золотой сундук")+(Loc.t(" и ")+title if title else "")
		sub = "Бесплатное открытие во вкладке «Сундуки»"
	else:
		draw_texture_rect(preload("res://assets/arena/coin.svg"),Rect2(564,169,152,152),false)
		sub = "Монеты зачислены в кошелёк"
	line(title,75,402,1130,40,c)
	line(sub,62,460,1156,26)
	button(PRIZE_GO,"В АРСЕНАЛ ›" if prize_item>=0 else ("ОТКРЫТЬ В АНГАРЕ ›" if prize_chest else "ОТЛИЧНО!"),c,true,30)
	if prize_item>=0 or prize_chest:
		button(PRIZE_OK,"ОТЛИЧНО!",PALE)
	draw_rect(Rect2(-640,-360,2560,1440),Color(c,flash))
