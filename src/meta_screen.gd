extends "res://src/screen.gd"
enum Screen { HOME, MAP, BRIEF, PLAY, VICTORY, RETRY, FINAL, CREDITS, STAGES, RESULTS, PROLOGUE, TASK, TROPHIES, PILOT, STARS, HANGAR, HELP, BASE, CREATOR, SETTINGS, SEASON_INTRO, ABOUT, ALBUM }
const TOP := [Rect2(43,26,350,102),Rect2(403,26,286,102),Rect2(699,26,241,102),Rect2(950,26,287,102)]
const DEST := [Screen.TROPHIES,Screen.PILOT,Screen.STARS,Screen.HANGAR]
const PRIZES := ["Старт","100 монет","Обычный сундук","Редкий Форсаж Раптора","Золотой сундук","Эпическая Эгида Титана","Легендарное Сердце Метатрона"]
const STELLAR := ["150 монет и Обычный сундук","Эпическое Ядро Магнита и 250 монет","Легендарный Квантовый Клинок Всевластия","Легендарный Реактор «Сверхновая» и 2 Золотых ключа"]
const PREV := Rect2(474,590,194,71)
const MORE := Rect2(932,590,194,71)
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

func available() -> int:
	var n := 0
	for j: int in 11:
		if ready_prize(j>=7,j-7 if j>=7 else j):
			n += 1
	return n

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

func claim_box(stellar: bool,j: int) -> Rect2:
	return Rect2(1030,232+j*86 if stellar else 99+j*66,194,66 if stellar else 55)

func rewards(stellar: bool) -> void:
	var d := save.data
	line("ЗВЁЗДНЫЕ СУНДУКИ" if stellar else "ДОРОГА КУБКОВ И ЗВАНИЙ",49,65,653,42,GOLD,true)
	line(str(save.stars())+" / 90 ★" if stellar else str(d.trophies)+Loc.t(" кубков"),694,68,248,27,CYAN)
	if stellar:
		line("1★  Победи       2★  Сохрани два сердца       3★  Сохрани три сердца",42,139,1194,31)
		line("Для 3★ также достаточно открыть яйцо или уложиться во время этапа.",42,191,1194,25,PALE)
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
	button(OTHER,"ДОРОГА КУБКОВ  ›" if stellar else "ЗВЁЗДНЫЕ СУНДУКИ  ›",CYAN)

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
		var c := CYAN if lv<=d.pilot_level else (GOLD if lv%5==0 else PALE)
		var x := 51+(j%5)*238
		var y := 251+floori(j/5.0)*156
		panel(Rect2(x,y,222,141),INK.lerp(c,0.10),c)
		line(Loc.t("УР. ")+str(lv)+("  ✓" if lv<=d.pilot_level else ""),x,y+40,222,27,c)
		line(str((lv-1)*200)+" XP",x,y+79,222,24)
		line(Loc.t("+30 и ключ" if lv%5==0 else ("Старт" if lv==1 else "+30 монет")),x+6,y+117,210,21,GOLD)
	button(PREV,"‹  НАЗАД" if page>0 else "‹  УР. 20")
	button(MORE,"ДАЛЕЕ  ›" if page<1 else "УР. 1  ›")
	line(str(page+1)+" / 2",687,636,218,29,PALE)

func badge(r: Rect2, s: String) -> void:
	var pos := Vector2(r.end.x-11,r.position.y+7)
	draw_circle(pos,22,GOLD)
	draw_circle(pos,19,Color("d5294b"))
	line(s,pos.x-17,pos.y+9,34,25)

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

const WALLET := Rect2(950,44,224,54)
func wallet() -> void:
	panel(WALLET,Color("0c1e39"),GOLD,20)
	line(balance_text(),956,81,212,27,GOLD)

func ui() -> void:
	sound.cue(ArenaPowers.Sound.UI)
