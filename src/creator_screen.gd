extends "res://src/workshop.gd"
const AUTHOR := preload("res://src/author.gd")
const ALBUM_SCRIPT := preload("res://src/album_screen.gd")
const EMBLEM := preload("res://assets/ui/app_emblem.webp")
const LOGO := preload("res://assets/brand/mamazanuda_logo.webp")
const CREDITS_ART := preload("res://assets/ui/credits_duo.webp")
const CREATOR := Rect2(43,611,515,73)
const CREATOR_BACK := Rect2(48,584,198,66)
const CREDIT_BOX := Rect2(260,584,186,66)
const DONATE_BOX := Rect2(460,584,386,66)
const UPDATE_BOX := Rect2(860,584,372,66)
const RUSTORE_NOTE := "ОБНОВЛЕНИЯ В RUSTORE"
const AMBER_EDGE := Color("2f6385")
const AMBER_TINT := Color("8fb6d6")
const LEGAL_TINT := Color("a8c9eb")
const ALBUM_BOX := Rect2(942,28,304,54)
const ABOUT_LEFT := Rect2(30,22,680,602)
const ABOUT_RIGHT := Rect2(730,22,520,602)
const BRAND_CARD := Rect2(160,270,420,316)
const SITE_BOX := Rect2(194,510,352,48)
const PHOTO_RECT := Rect2(768,62,444,249.75)
const PHOTO_FRAME := Rect2(756,50,468,274)
const ABOUT_BACK := Rect2(42,640,300,58)
const ABOUT_DONATE := Rect2(360,640,440,58)
const ABOUT_ALBUM := Rect2(768,350,444,62)
const ABOUT_CREDITS := Rect2(768,428,444,62)
const SITE_URL := "https://mamazanuda.ru"
const SITE_OPENED := "Открыта страница mamazanuda.ru в браузере."
const SITE_BROKEN := "Не удалось открыть браузер."
const FETCH := Rect2(326,405,397,68)
const CLOSE := Rect2(745,405,210,68)
const DONATE_PANEL := Rect2(180,164,920,392)
const DONATE_GO := Rect2(280,456,430,74)
const DONATE_CLOSE := Rect2(744,456,264,74)
const DONATE_TITLE := "АРТЁМУ НА МОРОЖЕНОЕ"
const DONATE_TEXT := "Игра полностью бесплатная и без рекламы.\nЕсли она понравилась — можно поддержать\nразработку и угостить Артёма мороженым!"
const DONATE_EMPTY := "Страница онлайн-поддержки появится после публикации релиза."
const DONATE_OPENED := "Открыта страница поддержки проекта в браузере."
const LEGAL_ONE := "Оригинальное произведение · все совпадения случайны."
const LEGAL_TWO := "Контент создан авторами с помощью цифровых инструментов и ИИ."
const ABOUT_MOTTO_Y := 524
const ABOUT_COUNT_Y := 554
const LEGAL_ONE_Y := 579
const LEGAL_TWO_Y := 600
const LEGAL_PX := 13
const LEGAL_X := 750
const LEGAL_W := 480
const MEDALS := ["Первый Босс","Гроза Леонида","Охотник в лоб","Взломщик Яиц","Король Арены","Коллекционер 10/10","Владелец Клинка","Мастер Слияния","Звёздный Мастер","Дино-Титан","Капитан Арены","Полный Арсенал"]
const HINT := ["Боссы","Финал 5-6","В лоб","Яйца","Корона","Спасены","Клинок","Слияния","Звёзды","Уровень","Кубки","Слоты"]
const TARGETS := [1,1,10,5,1,10,1,1,30,6,450,4]
const MONEY := [60,0,60,80,80,0,120,70,0,90,80,70]
const TITLE_WIDTH := 1020
const TITLE_PX := 28
var updater := preload("res://src/update_manager.gd").new()
var status_open := false
var donate_open := false
var donate_url: String = ProjectSettings.get_setting("release/donate_url","")
var donate_status := ""
var site_status := ""

func album_count() -> int:
	return ALBUM_SCRIPT.unlocked_count(save.data)

func total_dinos() -> int:
	var found := 0
	for j: int in 10:
		found += (save.data.rescued_mask>>j)&1
	return found

func progress(j: int) -> int:
	var d := save.data
	var st: Dictionary = d.stats
	match j:
		0: return st.bosses_defeated
		1: return int(d.stage_stars[29]>0)
		2: return st.head_eats
		3: return st.eggs_cracked
		4: return st.crowns
		5: return total_dinos()
		6:
			for item: Variant in d.inventory:
				if G.valid(item) and item.id==2:
					return 1
		7: return st.fusions
		8: return save.stars()
		9: return st.best_level
		10: return maxi(d.trophies,st.peak_cups)
		11: return 4 if st.fully_equipped else 4-d.equipped.count(-1)
	return 0

func unlocked(j: int) -> bool:
	return not save.data.medals_mask&(1<<j) and progress(j)>=TARGETS[j]

func medal_alert() -> bool:
	for j: int in 12:
		if unlocked(j):
			return true
	return false

func claim_medal(j: int) -> bool:
	if j<0 or j>=12 or not unlocked(j):
		return false
	var d := save.data
	d.medals_mask |= 1<<j
	d.coins += MONEY[j]
	var chest_id := 0
	if j==8:
		d.free_chests += 1
		chest_id = 1
	elif j==1 or j==5:
		d.gold_chests += 1
		chest_id = 2
	save.save()
	celebrate(MONEY[j],chest_id,-1,true)
	return true

func medal_box(j: int) -> Rect2:
	return Rect2(45+299*(j%4),178+floori(j/4.0)*130,286,120)

func medallion(p: Vector2,id: int,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(-19,4),p+Vector2(-23,32),p+Vector2(0,23),p+Vector2(22,32),p+Vector2(18,4)]),Color("c63662"))
	draw_circle(p,24,c)
	draw_circle(p,20,INK)
	icon(GEAR,id,p,34,c)

func creator_panel() -> void:
	panel(CREATOR,Color("102541"),GOLD)
	line(Loc.t("Руководитель проекта — ")+AUTHOR.display_name()+"  ›",106,CREATOR.get_center().y+8,425,24,GOLD)
	medallion(CREATOR.position+Vector2(33,32),11,GOLD)
	if medal_alert():
		badge(CREATOR,"!")

func creator_view() -> void:
	var d := save.data
	var st: Dictionary = d.stats
	draw_texture_rect(EMBLEM,Rect2(44,14,146,146),false)
	line(Loc.t("Руководитель и создатель игры — ")+AUTHOR.display_name(),208,55,TITLE_WIDTH,TITLE_PX,GOLD,true)
	line(Loc.tf("%s    •    Пилот %d/20    •    %d/90 ★    •    Динозавры %d/10",[Loc.t(RunGoals.RANKS[RunGoals.rank_for(d.trophies)]),d.pilot_level,save.stars(),total_dinos()]),208,98,732,26,CYAN,true)
	line(Loc.tf("Побед %d   ·   В лоб %d   ·   Боссов %d   ·   Яиц %d   ·   Рекорды  Ур. %d  /  %d очков",[st.kills,st.head_eats,st.bosses_defeated,st.eggs_cracked,st.best_level,st.best_score]),208,140,1020,23,PALE,true)
	for j: int in 12:
		var r := medal_box(j)
		var x := r.position.x
		var y := r.position.y
		var can := unlocked(j)
		var got := bool(d.medals_mask&(1<<j))
		var tint := GOLD if can else (CYAN if got else PALE)
		panel(r,INK.lerp(tint,0.10),tint,15)
		medallion(r.position+Vector2(36,36),j,tint)
		line(Loc.t(MEDALS[j]),x+68,y+31,210,21,tint)
		line(Loc.tf("%s  %d/%d",[Loc.t(HINT[j]),mini(progress(j),TARGETS[j]),TARGETS[j]]),x+67,y+59,210,18)
		var prize_name := Loc.tf("+%d мон.",[MONEY[j]]) if MONEY[j] else Loc.t("Обычный" if j==8 else "Золотой")
		line(prize_name,x+6,y+100,104,19,tint)
		if can:
			button(Rect2(x+116,y+68,161,45),"ЗАБРАТЬ",GOLD,true,20)
		else:
			line("ПОЛУЧЕНО ✓" if got else ("СУНДУК" if not MONEY[j] else "ЗАКРЫТО"),x+114,y+99,164,18,tint)
	button(ALBUM_BOX,Loc.tf("АЛЬБОМ ЯНЫ (%d/10)",[album_count()]),CYAN,false,20)
	button(CREDIT_BOX,"ОБ ИГРЕ",GOLD)
	button(DONATE_BOX,"АРТЁМУ НА МОРОЖЕНОЕ",GOLD,false,22)
	if updater.store_channel == "rustore":
		# RuStore updates are delivered by the store; the button is not drawn and its hit area is inert.
		panel(UPDATE_BOX,Color("0c1e39"),AMBER_EDGE)
		line(RUSTORE_NOTE,UPDATE_BOX.position.x+12,UPDATE_BOX.get_center().y+20*0.34,UPDATE_BOX.size.x-24,20,AMBER_TINT)
	else:
		button(UPDATE_BOX,"ПРОВЕРИТЬ ОБНОВЛЕНИЯ",CYAN,false,22)
	if donate_open:
		donate_modal()
	if status_open:
		draw_rect(Rect2(-640,-360,2560,1440),Color("050c20ee"))
		panel(Rect2(119,176,1042,348),INK,CYAN)
		line("ОБНОВЛЕНИЯ   •   "+updater.VERSION,160,246,960,28,CYAN)
		line(updater.status,153,314,974,34,GOLD)
		line(updater.notes,153,370,974,22,PALE)
		if not updater.apk_url.is_empty() and not updater.busy:
			button(FETCH,"СКАЧАТЬ ОБНОВЛЕНИЕ" if OS.has_feature("android") else "СКАЧАТЬ И ПРОВЕРИТЬ",GOLD,true,22)
		button(CLOSE,"ЗАКРЫТЬ",CYAN)

func donate_modal() -> void:
	draw_rect(Rect2(-640,-360,2560,1440),Color("050c20ee"))
	panel(DONATE_PANEL,INK,GOLD,24)
	line(DONATE_TITLE,220,224,840,36,GOLD,true)
	var rows: PackedStringArray = Loc.t(DONATE_TEXT).split("\n")
	for row_index: int in rows.size():
		line(rows[row_index],220,284+32*row_index,840,24,PALE,true)
	if updater.valid_url(donate_url):
		button(DONATE_GO,"УГОСТИТЬ МОРОЖЕНЫМ ›",GOLD,true,28)
		if not donate_status.is_empty():
			line(donate_status,220,418,840,22,CYAN)
	else:
		line(DONATE_EMPTY,220,408,840,22,PALE,true)
	button(DONATE_CLOSE,"ЗАКРЫТЬ",CYAN,false,22)

func about_view() -> void:
	panel(ABOUT_LEFT,Color("102541"),Color("32648c"),24)
	panel(ABOUT_RIGHT,Color("102541"),Color("32648c"),24)
	line("КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА",54,58,632,27,GOLD,true)
	line(Loc.tf("Версия %s · бесплатная семейная игра без рекламы",[updater.VERSION]),54,90,632,19,CYAN,true)
	line("СОЗДАТЕЛИ",54,128,632,22,GOLD,true)
	line(Loc.t("Руководитель проекта — ")+AUTHOR.display_name(),54,160,632,22,FONT_COLOR,true)
	line("Отряд героев: Командир Артём · Тёма-Щит · Тихомир · Навигатор Яна",54,190,632,17,PALE,true)
	line("Дино-База: Доктор Екатерина · Профессор Ирина",54,216,632,17,PALE,true)
	line("Главный изобретатель технозмей: Техно-Гений Леонид",54,242,632,17,PALE,true)
	panel(BRAND_CARD,Color("fff4df"),Color("e4c37e"),22)
	var logo_size: Vector2 = LOGO.get_size()
	var logo_w: float = 360.0
	var logo_h: float = logo_w * logo_size.y / logo_size.x
	draw_texture_rect(LOGO,Rect2(BRAND_CARD.position.x+(BRAND_CARD.size.x-logo_w)*0.5,BRAND_CARD.position.y+10,logo_w,logo_h),false)
	line("mamazanuda.ru",BRAND_CARD.position.x+10,470,BRAND_CARD.size.x-20,28,Color("2b4d66"))
	line("Полезный семейный проект мамы",BRAND_CARD.position.x+10,497,BRAND_CARD.size.x-20,18,Color("425b70"))
	button(SITE_BOX,"ОТКРЫТЬ САЙТ ›",GOLD,true,21)
	if not site_status.is_empty():
		line(site_status,BRAND_CARD.position.x+10,579,BRAND_CARD.size.x-20,15,Color("425b70"))
	line("Сделано вместе",54,613,632,22,GOLD)
	panel(PHOTO_FRAME,Color("173354"),GOLD,24)
	draw_texture_rect(CREDITS_ART,PHOTO_RECT,false)
	draw_rect(PHOTO_RECT,FONT_COLOR,false,3.0)
	button(ABOUT_ALBUM,Loc.tf("АЛЬБОМ ЯНЫ (%d/10)",[album_count()]),CYAN,false,24)
	button(ABOUT_CREDITS,"ФИНАЛЬНЫЕ ТИТРЫ",GOLD,false,24)
	line("Семейная игра, сделанная вместе",768,ABOUT_MOTTO_Y,444,19,PALE)
	line("10 сцен · 5 сезонов · 1 отряд",768,ABOUT_COUNT_Y,444,17,CYAN)
	line(LEGAL_ONE,LEGAL_X,LEGAL_ONE_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)
	line(LEGAL_TWO,LEGAL_X,LEGAL_TWO_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)
	button(ABOUT_BACK,"‹ НАЗАД",PALE,false,23)
	button(ABOUT_DONATE,"АРТЁМУ НА МОРОЖЕНОЕ",GOLD,false,22)
	if donate_open:
		donate_modal()

func open_site() -> bool:
	if not updater.valid_url(SITE_URL) or DisplayServer.get_name()=="headless":
		return false
	if OS.shell_open(SITE_URL)!=OK:
		site_status = SITE_BROKEN
		return false
	site_status = SITE_OPENED
	return true

func about_press(p: Vector2) -> void:
	if donate_open:
		creator_press(p)
		return
	if SITE_BOX.has_point(p):
		ui()
		open_site()
		queue_redraw()
	elif ABOUT_ALBUM.has_point(p):
		ui()
		open_album(Screen.ABOUT)
	elif ABOUT_CREDITS.has_point(p):
		ui()
		start_credits(true)
	elif ABOUT_DONATE.has_point(p):
		ui()
		donate_open = true
		donate_status = ""
		queue_redraw()
	elif ABOUT_BACK.has_point(p):
		ui()
		show_screen(Screen.CREATOR)

func open_donate() -> bool:
	if not updater.valid_url(donate_url) or DisplayServer.get_name()=="headless":
		return false
	if OS.shell_open(donate_url)!=OK:
		donate_status = "Не удалось открыть браузер."
		return false
	donate_status = DONATE_OPENED
	return true

func creator_press(p: Vector2) -> void:
	if donate_open:
		if updater.valid_url(donate_url) and DONATE_GO.has_point(p):
			ui()
			open_donate()
			queue_redraw()
		elif DONATE_CLOSE.has_point(p) or not DONATE_PANEL.has_point(p):
			ui()
			donate_open = false
			donate_status = ""
			queue_redraw()
		return
	if status_open:
		if CLOSE.has_point(p):
			ui()
			status_open = false
			queue_redraw()
		elif FETCH.has_point(p) and not updater.apk_url.is_empty() and not updater.busy:
			ui()
			updater.open_download()
		return
	if DONATE_BOX.has_point(p):
		ui()
		donate_open = true
		donate_status = ""
		queue_redraw()
	elif UPDATE_BOX.has_point(p):
		if updater.store_channel == "rustore":
			return
		ui()
		status_open = true
		updater.check_now()
		queue_redraw()
	else:
		for j: int in 12:
			if medal_box(j).has_point(p) and unlocked(j):
				ui()
				claim_medal(j)
				return
