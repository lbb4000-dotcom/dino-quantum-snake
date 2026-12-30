extends "res://src/screen.gd"
enum Screen { HOME, MAP, BRIEF, PLAY, VICTORY, RETRY, FINAL, CREDITS, STAGES, RESULTS, PROLOGUE, TASK, TROPHIES, PILOT, STARS, HANGAR, HELP, BASE, CREATOR, SETTINGS, SEASON_INTRO, ABOUT, ALBUM, PARK }
const TOP := [Rect2(43,26,350,102),Rect2(403,26,286,102),Rect2(699,26,241,102),Rect2(950,26,287,102)]
const DEST := [Screen.TROPHIES,Screen.PILOT,Screen.STARS,Screen.HANGAR]
# DEF-19: reward names say which key the player receives. The chests themselves keep their
# names in the Hangar; only the reward vocabulary is unified here and in the medal cards.
const PRIZES := ["Старт","100 монет","Обычный ключ","Редкий Форсаж Раптора","Золотой ключ","Эпическая Эгида Титана","Легендарное Сердце Метатрона"]
const STELLAR := ["150 монет и Обычный ключ","Эпическое Ядро Магнита и 250 монет","Легендарный Квантовый Клинок Всевластия","Легендарный Реактор «Сверхновая» и 2 Золотых ключа"]
const PREV := Rect2(474,590,194,71)
const MORE := Rect2(932,590,194,71)
const PILOT_BACK := Rect2(48,590,276,71)
const PILOT_PAGER := Rect2(690,590,220,71)
const COIN_ICON := preload("res://assets/arena/coin.svg")
const OTHER := Rect2(721,582,507,75)
var sound := SoundRack.new()
var save := SaveManager.new()
var music := MusicRack.new()
var page := 0

func ready_prize(stellar: bool, j: int) -> bool:
	var d := save.data
	if stellar:
		return save.stars()>=SaveManager.MILESTONES[j] and not d.claimed_star_chests&(1<<j)
	return j>0 and d.trophies>=RunGoals.CUPS[j] and not d.claimed_trophy_rewards&(1<<j)

func trophy_available() -> int:
	var n := 0
	for j: int in 7:
		if ready_prize(false,j):
			n += 1
	return n

func star_available() -> int:
	var n := 0
	for j: int in 4:
		if ready_prize(true,j):
			n += 1
	return n

func available() -> int:
	return trophy_available()+star_available()

func claim(stellar: bool, j: int) -> bool:
	if not ready_prize(stellar,j):
		return false
	var d := save.data
	if stellar:
		d.claimed_star_chests |= 1<<j
		d.coins += [150,250,0,0][j]
		if j==0:
			d.free_chests += 1
		elif j==1:
			d.inventory.append({"id":10,"rarity":2,"level":1})
		elif j==2:
			d.inventory.append({"id":2,"rarity":3,"level":1})
		elif j==3:
			d.inventory.append({"id":8,"rarity":3,"level":1})
			d.gold_chests += 2
	else:
		d.claimed_trophy_rewards |= 1<<j
		match j:
			1: d.coins += 100
			2: d.free_chests += 1
			4: d.gold_chests += 1
			_: d.inventory.append({"id":6 if j==3 else (5 if j==5 else 11),"rarity":(j-1)>>1,"level":1})
	save.save()
	return true

const REWARD_TABS: Array[Rect2] = [Rect2(48,32,420,62),Rect2(480,32,420,62)]
const BADGE_RADIUS := 19.0
const STAR_HINT := "Собирай звёзды ★ в Кампании — открывай сундуки с монетами и ключами"
const STAR_HINT_Y := 123.0
const STAR_ROW_Y := 226.0
const STAR_ROW_STEP := 86.0

func claim_box(stellar: bool,j: int) -> Rect2:
	return Rect2(1030,STAR_ROW_Y+j*STAR_ROW_STEP,194,68) if stellar else Rect2(1030,144+j*62,194,58)

func reward_badge_text(stellar_tab: bool) -> String:
	var count: int = star_available() if stellar_tab else trophy_available()
	return str(count) if count>0 else ""

func dashboard_badge_text(tile: int) -> String:
	var count: int = 0
	if tile==0:
		count = trophy_available()
	elif tile==2:
		count = star_available()
	return str(count) if count>0 else ""

func rewards(stellar: bool) -> void:
	var d := save.data
	var trophy_ready: int = trophy_available()
	var star_ready: int = star_available()
	button(REWARD_TABS[0],"ДОРОГА КУБКОВ",CYAN,not stellar,25)
	button(REWARD_TABS[1],"ЗВЁЗДНЫЕ СУНДУКИ",CYAN,stellar,25)
	if not reward_badge_text(false).is_empty():
		badge(REWARD_TABS[0],reward_badge_text(false))
	if not reward_badge_text(true).is_empty():
		badge(REWARD_TABS[1],reward_badge_text(true))
	if stellar:
		# Plain-language purpose of the tab, directly under its title: stars earned in Campaign
		# unlock these chests and their coin/key rewards. Four measured lines fit above box y=216.
		line(Loc.t(STAR_HINT),42,STAR_HINT_Y,1196,25,FONT_COLOR)
		line(Loc.tf("Звёзды: %d / 90   •   Готово звёздных наград: %d",[save.stars(),star_ready]),48,150,1184,23,GOLD)
		line("1★  Победи       2★  Сохрани два сердца       3★  Сохрани три сердца",42,179,1196,26)
		line("Для 3★ также достаточно открыть яйцо или уложиться во время этапа.",42,207,1196,21,PALE)
	else:
		line(Loc.tf("Кубки: %d   •   Готово наград Дороги кубков: %d",[d.trophies,trophy_ready]),48,128,880,24,GOLD)
	for j: int in (4 if stellar else 7):
		var r := claim_box(stellar,j)
		var y := r.get_center().y+9
		var can := ready_prize(stellar,j)
		var taken: bool = bool((d.claimed_star_chests if stellar else d.claimed_trophy_rewards)&(1<<j))
		var tint := GOLD if can else (CYAN if taken else PALE)
		draw_rect(Rect2(49,r.position.y,969,r.size.y),Color(tint,0.09))
		line(str(SaveManager.MILESTONES[j])+" ★" if stellar else str(RunGoals.CUPS[j]),50,y,125,28,tint)
		if not stellar:
			insignia(j,165,y-33,46)
			line(Loc.t(RunGoals.RANKS[j]),220,y-11,285,22,CYAN,true)
			line(GearCatalog.rank_info(j),220,y+15,776,19,GOLD,true)
		line(STELLAR[j] if stellar else PRIZES[j],193 if stellar else 516,y if stellar else y-11,815 if stellar else 487,30 if stellar else 24,FONT_COLOR,true)
		button(r,"ЗАБРАТЬ" if can else ("ПОЛУЧЕНО" if taken else ("СТАРТ" if j==0 and not stellar else "ЗАКРЫТО")),tint,can,22)

func insignia(r: int, x: float, y: float, w: float) -> void:
	draw_texture_rect_region(preload("res://assets/arena/ranks.svg"),Rect2(x,y,w,w),Rect2(r*96,0,96,96))

func pilot_card() -> void:
	var d := save.data
	line(Loc.t("КАРТОЧКА ПИЛОТА   /   УР. ")+str(d.pilot_level),55,72,594,44,GOLD,true)
	var full: bool = d.pilot_level==20
	line(Loc.t("Верховный Командир") if full else Loc.tf("%d / 200 XP  до Ур. %d",[d.xp%200,d.pilot_level+1]),650,70,570,28,CYAN)
	draw_rect(Rect2(55,99,1165,16),Color("274267"))
	draw_rect(Rect2(55,99,1165 if full else 1165*(d.xp%200)/200.0,16),CYAN)
	line(Loc.tf("Бонус Пилота: +%d%% к монетам за каждый бой",[(d.pilot_level-1)*2]),50,177,1180,29)
	line(Loc.t("За уровень +2% и 30 монет. За 5, 10, 15 и 20 — Золотой ключ!"),50,219,1180,24,PALE)
	for j: int in 10:
		var lv := page*10+j+1
		var milestone: bool = lv%5==0
		var current: bool = lv==d.pilot_level
		var c := GOLD if current else (CYAN if lv<=d.pilot_level else (GOLD if milestone else PALE))
		var x := 51+(j%5)*238
		var y := 251+floori(j/5.0)*156
		if current:
			# The live pilot level is the single gold-lit card on the ladder, with a halo and rail.
			panel(Rect2(x-3,y-3,228,147),Color(GOLD,0.14),Color("ffe58a"),21)
		panel(Rect2(x,y,222,141),Color("07142b").lerp(c,0.17 if current else 0.085),c,17)
		line(Loc.t("УР. ")+str(lv)+("  ✓" if lv<=d.pilot_level else "")+("  •  "+Loc.t("СЕЙЧАС") if current else ""),x+4,y+39,214,27 if not current else 24,c)
		line(str((lv-1)*200)+" XP",x,y+77,222,24)
		if lv==1:
			line("Старт",x+6,y+116,210,21,GOLD)
		elif milestone:
			# Milestone rewards: golden coin + golden key icons, both visibly present on 5/10/15/20.
			draw_texture_rect(COIN_ICON,Rect2(x+52,y+95,27,27),false)
			line("+30",x+83,y+117,48,22,GOLD,true)
			draw_golden_key(Vector2(x+158,y+109),1.0)
		else:
			draw_texture_rect(COIN_ICON,Rect2(x+63,y+95,26,26),false)
			line("+30",x+93,y+116,62,22,GOLD,true)
	button(PREV,"‹  НАЗАД" if page>0 else "‹  УР. 20")
	panel(PILOT_PAGER,Color("09172f"),Color("32648c"),18,false)
	line(str(page+1)+" / 2",PILOT_PAGER.position.x+8,PILOT_PAGER.get_center().y+29*0.34,PILOT_PAGER.size.x-16,29,GOLD)
	button(MORE,"ДАЛЕЕ  ›" if page<1 else "УР. 1  ›")

func draw_golden_key(center: Vector2, scale: float = 1.0) -> void:
	# Procedural gold key glyph for pilot milestone rewards (bow at left, shaft and two teeth right).
	var edge := Color("7a4b0b")
	var gold := Color("ffd45a")
	var shine := Color("fff3ad")
	draw_line(center+Vector2(-12,0)*scale,center+Vector2(17,0)*scale,edge,6.0*scale,true)
	draw_circle(center+Vector2(-11,0)*scale,8.3*scale,edge)
	draw_circle(center+Vector2(-11,0)*scale,7.1*scale,gold)
	draw_circle(center+Vector2(-11,0)*scale,3.3*scale,Color("3a2507"))
	draw_line(center+Vector2(-2,0)*scale,center+Vector2(16,0)*scale,shine,2.6*scale,true)
	draw_line(center+Vector2(9,1)*scale,center+Vector2(9,6)*scale,edge,4.0*scale,true)
	draw_line(center+Vector2(16,1)*scale,center+Vector2(16,8)*scale,edge,4.0*scale,true)
	draw_line(center+Vector2(9,1)*scale,center+Vector2(9,6)*scale,gold,2.4*scale,true)
	draw_line(center+Vector2(16,1)*scale,center+Vector2(16,8)*scale,gold,2.4*scale,true)
	draw_arc(center+Vector2(-11,0)*scale,5.3*scale,PI*1.05,PI*1.82,10,shine,1.25*scale,true)

func badge_button(r: Rect2, s: String, tint: Color, solid: bool, font_size: int, mark: String) -> void:
	panel(r,tint if solid else Color("102541"),tint,18,false)
	line(s,r.position.x+12,r.get_center().y+font_size*0.34,r.size.x-24-(46.0 if not mark.is_empty() else 0.0),font_size,INK if solid else tint)
	if not mark.is_empty():
		badge(r,mark)

func badge_center(r: Rect2) -> Vector2:
	return Vector2(r.end.x-BADGE_RADIUS-4.0,r.position.y+BADGE_RADIUS+4.0)

func badge(r: Rect2, s: String) -> void:
	var pos := badge_center(r)
	draw_circle(pos,BADGE_RADIUS+1.5,Color("38142b"))
	draw_circle(pos,BADGE_RADIUS,Color("ed3654"))
	draw_arc(pos,BADGE_RADIUS-1.0,0,TAU,32,Color("ffd36e"),1.8,true)
	line(s,pos.x-BADGE_RADIUS+2.0,pos.y+8.0,2.0*BADGE_RADIUS-4.0,24,Color.WHITE)

func affordable() -> bool:
	var d := save.data
	if d.free_chests>0 or d.gold_chests>0:
		return true
	var counts := {}
	for item: Variant in d.inventory:
		if not GearCatalog.valid(item):
			continue
		if d.equipped[item.id/3]==-1:
			return true
		var key: int = 4*item.id+item.rarity
		counts[key] = counts.get(key,0)+1
		if item.rarity<3 and counts[key]>=3:
			return true
	return false

func dino_alert() -> bool:
	return save.data.rescued_mask!=0 and save.data.active_companion==-1

var wallet_text := ""

func balance_text() -> String:
	wallet_text = Loc.tf("%d монет",[save.data.coins])
	return wallet_text

const WALLET := Rect2(1010,44,226,54)
func wallet() -> void:
	# Same 54 px height, 18 px radius and baseline formula as the HANGAR_BACK button beside it.
	panel(WALLET,Color("0c1e39"),GOLD,18)
	line(balance_text(),WALLET.position.x+12,WALLET.get_center().y+27*0.34,WALLET.size.x-24,27,GOLD)

func ui() -> void:
	sound.cue(ArenaPowers.Sound.UI)
