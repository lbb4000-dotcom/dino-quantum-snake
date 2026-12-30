extends "res://src/workshop.gd"
const AUTHOR := preload("res://src/author.gd")
const ALBUM_SCRIPT := preload("res://src/album_screen.gd")
const EMBLEM := preload("res://assets/ui/app_emblem.webp")
const LOGO := preload("res://assets/brand/mamazanuda_logo.webp")
const CREDITS_ART := preload("res://assets/ui/credits_duo.webp")
# Variant A medal artwork: twelve illustrated gear WebPs, one distinct reward identity per medal.
# The order is deliberately thematic (fangs for head-on hunts, blade for the Blade owner, etc.).
const MEDAL_ART := [
	preload("res://assets/ui/gear_04_ankylo.webp"),preload("res://assets/ui/gear_00_fangs.webp"),
	preload("res://assets/ui/gear_07_turbine.webp"),preload("res://assets/ui/gear_01_cryo.webp"),
	preload("res://assets/ui/gear_11_metatron.webp"),preload("res://assets/ui/gear_09_greed.webp"),
	preload("res://assets/ui/gear_02_blade.webp"),preload("res://assets/ui/gear_05_aegis.webp"),
	preload("res://assets/ui/gear_08_supernova.webp"),preload("res://assets/ui/gear_03_carbon.webp"),
	preload("res://assets/ui/gear_06_raptor.webp"),preload("res://assets/ui/gear_10_magnet.webp")]
# Two independent Home actions replace the old composite creator button.
const MEDALS_BOX := Rect2(43,611,251,73)
const ABOUT_HOME_BOX := Rect2(307,611,251,73)
const CREATOR_BACK := Rect2(48,632,276,58)
const RUSTORE_NOTE := "ОБНОВЛЕНИЯ В RUSTORE"
const UPDATE_BADGE := "↑"
const LEGAL_TINT := Color("a8c9eb")
const ABOUT_ALBUM := Rect2(768,338,444,50)
const ABOUT_PROLOGUE := Rect2(768,398,444,50)
const ABOUT_CREDITS := Rect2(768,458,444,50)
const ABOUT_UPDATE := Rect2(930,640,294,58)
const ABOUT_LEFT := Rect2(30,22,680,602)
const ABOUT_RIGHT := Rect2(730,22,520,602)
const BRAND_CARD := Rect2(160,270,420,316)
const SITE_BOX := Rect2(194,510,352,48)
const PHOTO_RECT := Rect2(768,62,444,249.75)
const PHOTO_FRAME := Rect2(756,50,468,274)
const ABOUT_BACK := Rect2(42,640,230,58)
const ABOUT_DONATE := Rect2(286,640,382,58)
const SITE_URL := "https://mamazanuda.ru"
const SITE_OPENED := "Открыта страница mamazanuda.ru в браузере."
const SITE_BROKEN := "Не удалось открыть браузер."
const UPDATE_DIALOG := Rect2(119,176,1042,348)
const UPDATE_PROGRESS := Rect2(168,330,944,22)
const FETCH := Rect2(326,405,397,68)
const CLOSE := Rect2(745,405,210,68)
const CLOSE_CENTERED := Rect2(535,405,210,68)
const DONATE_PANEL := Rect2(180,164,920,392)
const DONATE_GO := Rect2(280,456,430,74)
const DONATE_CLOSE := Rect2(744,456,264,74)
const DONATE_TITLE := "АРТЁМУ НА МОРОЖЕНОЕ"
const DONATE_TEXT := "Игра полностью бесплатная и без рекламы.\nЕсли она понравилась — можно поддержать\nразработку и угостить Артёма мороженым!"
const DONATE_EMPTY := "Страница онлайн-поддержки появится после публикации релиза."
const DONATE_OPENED := "Открыта страница поддержки проекта в браузере."
const LEGAL_ONE := "Оригинальное произведение · все совпадения случайны."
const LEGAL_TWO := "Контент создан авторами с помощью цифровых инструментов и ИИ."
const ABOUT_MOTTO_Y := 534
const ABOUT_COUNT_Y := 561
const LEGAL_ONE_Y := 585
const LEGAL_TWO_Y := 607
const LEGAL_PX := 13
const LEGAL_X := 750
const LEGAL_W := 480
const MEDALS := ["Первый Босс","Гроза Леонида","Охотник в лоб","Взломщик Яиц","Король Арены","Коллекционер 10/10","Владелец Клинка","Мастер Слияния","Звёздный Мастер","Дино-Титан","Капитан Арены","Полный Арсенал"]
const HINT := ["Боссы","Финал 5-6","В лоб","Яйца","Корона","Спасены","Клинок","Слияния","Звёзды","Уровень","Кубки","Слоты"]
const TARGETS := [1,1,10,5,1,10,1,1,30,6,450,4]
const MONEY := [60,0,60,80,80,0,120,70,0,90,80,70]
const TITLE_WIDTH := 1020
const TITLE_PX := 28
const MEDAL_CARD := Vector2(286,132)
const MEDAL_ART_SIZE := 84.0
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

func claimed_medals() -> int:
	var count := 0
	for j: int in 12:
		if save.data.medals_mask&(1<<j):
			count += 1
	return count

func claimable_medals() -> int:
	var count := 0
	for j: int in 12:
		if unlocked(j):
			count += 1
	return count

func medal_ratio(j: int) -> float:
	if j<0 or j>=12:
		return 0.0
	return clampf(float(mini(progress(j),TARGETS[j]))/float(TARGETS[j]),0.0,1.0)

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
	return Rect2(45+299*(j%4),172+floori(j/4.0)*145,MEDAL_CARD.x,MEDAL_CARD.y)

# Only unclaimed medals carry the red "!" on their dedicated Home button. Update offers are gold.
func creator_badge_text() -> String:
	return "!" if medal_alert() else ""

func home_update_badge_text() -> String:
	return UPDATE_BADGE if updater.update_available and not updater.available_version.is_empty() else ""

func creator_panel() -> void:
	badge_button(MEDALS_BOX,Loc.t("МЕДАЛИ"),GOLD,false,24,creator_badge_text())
	button(ABOUT_HOME_BOX,"ОБ ИГРЕ",GOLD,false,24)
	if not home_update_badge_text().is_empty():
		update_badge(ABOUT_HOME_BOX)

func update_badge(r: Rect2) -> void:
	var pos := badge_center(r)
	draw_circle(pos,BADGE_RADIUS+1.8,Color("6a3a05"))
	draw_circle(pos,BADGE_RADIUS,GOLD)
	draw_arc(pos,BADGE_RADIUS-1.2,0,TAU,32,Color("fff2ad"),1.8,true)
	line(UPDATE_BADGE,pos.x-BADGE_RADIUS+3.0,pos.y+8.2,2.0*BADGE_RADIUS-6.0,24,INK)

func creator_view() -> void:
	# Medals and squad statistics are self-contained. Author, album, support and updater links
	# live only in ABOUT (and the two Home navigation buttons above), never duplicated here.
	var d := save.data
	var st: Dictionary = d.stats
	draw_texture_rect(EMBLEM,Rect2(48,20,92,92),false)
	line("МЕДАЛИ И СТАТИСТИКА ОТРЯДА",156,62,752,38,GOLD,true)
	line(Loc.tf("%s    •    Пилот %d/20    •    %d/90 ★    •    Динозавры %d/10",[Loc.t(RunGoals.RANKS[RunGoals.rank_for(d.trophies)]),d.pilot_level,save.stars(),total_dinos()]),156,99,746,22,CYAN,true)
	line(Loc.tf("Побед %d   ·   В лоб %d   ·   Боссов %d   ·   Яиц %d   ·   Рекорды  Ур. %d  /  %d очков",[st.kills,st.head_eats,st.bosses_defeated,st.eggs_cracked,st.best_level,st.best_score]),50,139,1180,21,PALE,true)
	var claimed := claimed_medals()
	var ready := claimable_medals()
	panel(Rect2(930,20,306,100),Color("091a32"),GOLD,20)
	line(Loc.tf("ОТКРЫТО %d / 12",[claimed]),948,50,270,21,GOLD)
	meter(Rect2(948,62,270,12),claimed/12.0,GOLD,12)
	line(Loc.tf("ДОСТУПНО К ПОЛУЧЕНИЮ: %d",[ready]) if ready>0 else Loc.t("НОВЫХ НАГРАД ПОКА НЕТ"),948,103,270,15,CYAN if ready>0 else PALE)
	for j: int in 12:
		var r := medal_box(j)
		var x := r.position.x
		var y := r.position.y
		var can := unlocked(j)
		var got := bool(d.medals_mask&(1<<j))
		var tint := GOLD if can else (CYAN if got else PALE)
		if can:
			panel(r.grow(3.0),Color(GOLD,0.10),Color(GOLD,0.68),19)
		panel(r,Color("07142b").lerp(tint,0.095),tint,17)
		panel(Rect2(x+10,y+14,94,94),Color("0a1d38").lerp(tint,0.07),Color(tint,0.44),16)
		draw_texture_rect(MEDAL_ART[j],Rect2(x+15,y+19,MEDAL_ART_SIZE,MEDAL_ART_SIZE),false,Color.WHITE if (can or got) else Color(0.62,0.69,0.79,0.88))
		line(Loc.t(MEDALS[j]),x+109,y+31,164,21,tint)
		line(Loc.tf("%s  %d/%d",[Loc.t(HINT[j]),mini(progress(j),TARGETS[j]),TARGETS[j]]),x+109,y+54,164,17,PALE if not (can or got) else tint)
		meter(Rect2(x+109,y+64,164,10),medal_ratio(j),GOLD if can else (CYAN if got else PALE),0)
		# DEF-19: medal rewards are named by the key they grant, matching the Hangar button.
		var prize_name := Loc.tf("+%d мон.",[MONEY[j]]) if MONEY[j] else Loc.t("Обычный ключ" if j==8 else "Золотой ключ")
		line(prize_name,x+3,y+120,104,16,tint)
		if can:
			button(Rect2(x+109,y+82,164,40),"ЗАБРАТЬ",GOLD,true,19)
		else:
			line("ПОЛУЧЕНО ✓" if got else ("КЛЮЧ" if not MONEY[j] else "ЗАКРЫТО"),x+109,y+108,164,18,tint)

func final_credits_unlocked() -> bool:
	return int(save.data.stage_stars[29])>0

func update_modal() -> void:
	draw_rect(Rect2(-640,-360,2560,1440),Color("050c20ee"))
	panel(UPDATE_DIALOG,Color("08172d"),CYAN,24)
	line(Loc.t("ОБНОВЛЕНИЯ   •   ")+updater.VERSION,160,237,956,28,CYAN)
	line(updater.display_status(),153,309,974,32,GOLD)
	if updater.busy:
		update_progress_bar(UPDATE_PROGRESS)
	# While connecting, downloading or the brief parse-phase hold the dialog shows only live
	# transport feedback. The offer, notes and action appear once the state machine has settled.
	var settled: bool = not updater.animating()
	if settled and updater.store_channel=="rustore":
		if updater.update_available:
			line(Loc.t("Новая версия доступна в RuStore"),153,375,974,24,CYAN)
			button(FETCH,Loc.t("ОТКРЫТЬ RUSTORE ›"),GOLD,true,22)
	elif settled:
		if not updater.notes.is_empty():
			line(updater.notes,153,372,974,22,PALE)
		if updater.action_ready():
			button(FETCH,Loc.t("СКАЧАТЬ ОБНОВЛЕНИЕ"),GOLD,true,22)
	# During a live check CLOSE is the only action: centre it on the dialog. Once settled it keeps
	# its right-hand position, paired with the conditional action on the left.
	button(update_close_box(),"ЗАКРЫТЬ",CYAN)

func update_close_box() -> Rect2:
	# CLOSE shares the row with the action button. Without a visible FETCH (busy,
	# connecting/parsing animation or no ready action) it is centred as the sole control.
	if updater.busy or updater.animating() or not updater.action_ready():
		return CLOSE_CENTERED
	return CLOSE

# Indeterminate run of light with a fading tail, bright head and etched measure ticks.
func update_progress_bar(r: Rect2) -> void:
	panel(r,Color("061229"),Color(CYAN,0.68),int(r.size.y*0.5))
	var inner: Rect2 = r.grow(-3.0)
	if inner.size.x<=0.0 or inner.size.y<=0.0:
		return
	for j: int in range(1,24):
		var tx: float = inner.position.x+inner.size.x*j/24.0
		draw_line(Vector2(tx,inner.position.y+1.0),Vector2(tx,inner.end.y-1.0),Color(CYAN,0.18),1.0,true)
	var tail_w: float = inner.size.x*0.34
	var head: float = inner.position.x+fposmod(float(Time.get_ticks_msec())*0.00052,1.0)*(inner.size.x+tail_w)
	var tail: float = head-tail_w
	var left: float = maxf(inner.position.x,tail)
	var right: float = minf(inner.end.x,head)
	if right>left:
		var dim := Color(CYAN,0.0)
		var lit := Color("d6ffff",0.98)
		var a_left: Color = dim.lerp(lit,clampf((left-tail)/tail_w,0.0,1.0))
		var a_right: Color = dim.lerp(lit,clampf((right-tail)/tail_w,0.0,1.0))
		draw_polygon(PackedVector2Array([Vector2(left,inner.position.y),Vector2(left,inner.end.y),Vector2(right,inner.end.y),Vector2(right,inner.position.y)]),PackedColorArray([a_left,a_left,a_right,a_right]))
		if head<=inner.end.x:
			draw_line(Vector2(head,inner.position.y+0.5),Vector2(head,inner.end.y-0.5),Color(1,1,1,0.92),2.0,true)
			draw_circle(Vector2(head,inner.position.y+inner.size.y*0.5),inner.size.y*0.42,Color(CYAN,0.20))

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
	line("КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА",62,58,624,27,GOLD,true)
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
	button(ABOUT_PROLOGUE,"ПРОЛОГ (ИСТОРИЯ)",GOLD,true,24)
	var credits_ready := final_credits_unlocked()
	if credits_ready:
		button(ABOUT_CREDITS,"ФИНАЛЬНЫЕ ТИТРЫ",GOLD,false,24)
	line("Семейная игра, сделанная вместе",768,ABOUT_MOTTO_Y,444,19,PALE)
	line("10 сцен · 5 сезонов · 1 отряд",768,ABOUT_COUNT_Y,444,17,CYAN)
	line(LEGAL_ONE,LEGAL_X,LEGAL_ONE_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)
	line(LEGAL_TWO,LEGAL_X,LEGAL_TWO_Y,LEGAL_W,LEGAL_PX,LEGAL_TINT)
	button(ABOUT_BACK,"‹ НАЗАД",PALE,false,23)
	button(ABOUT_DONATE,"АРТЁМУ НА МОРОЖЕНОЕ",GOLD,false,22)
	button(ABOUT_UPDATE,"ПРОВЕРИТЬ ОБНОВЛЕНИЯ",CYAN,false,22)
	if donate_open:
		donate_modal()
	elif status_open:
		update_modal()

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
		donate_press(p)
		return
	if status_open:
		update_modal_press(p)
		return
	if SITE_BOX.has_point(p):
		ui()
		open_site()
		queue_redraw()
	elif ABOUT_ALBUM.has_point(p):
		ui()
		open_album(Screen.ABOUT)
	elif ABOUT_PROLOGUE.has_point(p):
		ui()
		start_prologue(Screen.ABOUT)
	elif final_credits_unlocked() and ABOUT_CREDITS.has_point(p):
		ui()
		start_credits(true)
	elif ABOUT_DONATE.has_point(p):
		ui()
		donate_open = true
		donate_status = ""
		queue_redraw()
	elif ABOUT_UPDATE.has_point(p):
		ui()
		status_open = true
		updater.check_now()
		queue_redraw()
	elif ABOUT_BACK.has_point(p):
		ui()
		# ABOUT is entered from Home (and from the Base update pill); its Back is never Medals.
		show_screen(Screen.HOME)

func open_donate() -> bool:
	if not updater.valid_url(donate_url) or DisplayServer.get_name()=="headless":
		return false
	if OS.shell_open(donate_url)!=OK:
		donate_status = "Не удалось открыть браузер."
		return false
	donate_status = DONATE_OPENED
	return true

func donate_press(p: Vector2) -> void:
	if updater.valid_url(donate_url) and DONATE_GO.has_point(p):
		ui()
		open_donate()
		queue_redraw()
	elif DONATE_CLOSE.has_point(p) or not DONATE_PANEL.has_point(p):
		ui()
		donate_open = false
		donate_status = ""
		queue_redraw()

func update_modal_press(p: Vector2) -> void:
	if update_close_box().has_point(p):
		ui()
		status_open = false
		queue_redraw()
	elif FETCH.has_point(p) and not updater.animating() and updater.action_ready():
		ui()
		updater.open_download()

func creator_press(p: Vector2) -> void:
	for j: int in 12:
		if medal_box(j).has_point(p) and unlocked(j):
			ui()
			claim_medal(j)
			return
