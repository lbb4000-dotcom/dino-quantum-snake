class_name GearCatalog
extends RefCounted

const NAMES := ["Плазменные Клыки","Крио-Жало","Квантовый Клинок Всевластия","Карбон-Чешуя","Анкило-Панцирь","Эгида Титана","Форсаж Раптора","Вихрь-Турбина","Реактор «Сверхновая»","Ядро Алчности","Ядро Магнита","Сердце Метатрона"]
const DESC := ["Масса +15% · захват","Замедление спереди","Срез льда и дронов","Защита после удара","Автощит","Пятое сердце · волна","Рывок и огненный след","Разворот","Мины каждые 1,2 с","Монеты и очки","Радиус сбора","Мега +1,5 с · заряд"]
const DASH := [0,4,4,6,8,10,12]
const CHARGE := [0,0,6,8,10,14,18]
const PICKUP := [0,0,0,8,12,16,20]
const GUARD := [0,0,0,0,0,3,5]

static func rank_info(r: int) -> String:
	var info := Loc.t("Старт отряда") if not r else Loc.tf("Рывок +%d%%",[DASH[r]])
	if CHARGE[r]: info += Loc.tf(" · заряд +%d%%",[CHARGE[r]])
	if PICKUP[r]: info += Loc.tf(" · сбор +%d%%",[PICKUP[r]])
	if GUARD[r]: info += Loc.tf(" · защита +0,%d с",[GUARD[r]])
	return info

static func stat(id: int, rarity: int, level: int) -> float:
	var p := rarity*0.25+(level-1)*0.0625
	match id:
		0: return 18+27*p
		1: return 0.25+0.15*p
		2: return roundi(108+58*p)
		3: return 0.6+0.9*p
		4: return roundi(60*(50-18*p))
		5: return roundi(195+125*p)
		6: return 0.12+0.16*p
		7: return 0.15+0.2*p
		8: return roundi(49+32*p)
		9: return 0.2+0.3*p
		10: return roundi(70+90*p)
		_: return 0.2+0.2*p

static func value_text(item: Dictionary, offset := 0) -> String:
	var v := stat(item.id,item.rarity,item.level+offset)
	match item.id:
		0,2,5,8: return String.num(v/18,2)+Loc.t(" зв.")
		3: return "+"+String.num(v,2)+Loc.t(" с")
		4: return String.num(v/60,2)+Loc.t(" с")
		10: return "+"+String.num(v/36*100,1)+"%"
		11: return "+"+String.num(v*100,1)+Loc.t("% · волна ")+String.num(roundi(230+700*(v-0.2))/18.0,1)+Loc.t(" зв.")
		_: return "+"+String.num(v*100,1)+"%"

static func detail(item: Dictionary) -> String:
	var info: String = Loc.t(DESC[item.id])+"  "+value_text(item)
	if item.id==2: info += Loc.t(" · ест равных в лоб" if item.rarity==3 else " · в лоб +1")
	if item.level<5:
		info += Loc.tf("  →  Ур. %d: ",[item.level+1])+value_text(item,1)
		var delta := stat(item.id,item.rarity,item.level+1)-stat(item.id,item.rarity,item.level)
		match item.id:
			0,2,5,8: info += " (+"+String.num(delta/18,2)+Loc.t(" зв.)")
			3: info += " (+"+String.num(delta,2)+Loc.t(" с)")
			4: info += " ("+String.num(delta/60,2)+Loc.t(" с)")
			10: info += " (+"+String.num(delta/36*100,1)+"%)"
			_: info += " (+"+String.num(delta*100,1)+"%)"
	return info

static func compare_item(d: Dictionary, index: int) -> String:
	var a: Dictionary = d.inventory[index]
	var other: int = d.equipped[floori(a.id/3.0)]
	if other<0 or other==index or other>=d.inventory.size() or not valid(d.inventory[other]): return ""
	var b: Dictionary = d.inventory[other]
	var info: String = Loc.t("В слоте: ")+Loc.t(NAMES[b.id])+" "+value_text(b)+Loc.t("   |   Этот: ")+value_text(a)
	if a.id!=b.id:
		info = Loc.t("В слоте: ")+Loc.t(NAMES[b.id])+" · "+Loc.t(DESC[b.id])+" "+value_text(b)
		var quality: int = a.rarity-b.rarity
		return info+(Loc.t("   |   Редкость ▲") if quality>0 else (Loc.t("   |   Редкость ▼") if quality<0 else Loc.t("   |   Редкость =")))
	var diff: int = (a.rarity-b.rarity)*4+a.level-b.level
	if a.id==2 and (a.rarity==3)!=(b.rarity==3): diff = a.rarity-b.rarity
	return info+(" ▲" if diff>0 else (" ▼" if diff<0 else " ="))

static func talent(j: int, lv: int) -> String:
	if j==0: return Loc.tf("+%d зв.",[2*lv])
	if j==4: return Loc.tf("+%.1f с",[0.3*lv])
	return ["+%d%%"%(2*lv),"+%d%%"%(6*lv),"+%d%%"%(12*lv),"+%d%%"%(6*lv),"+%d%%"%(6*lv),"+%d%%"%(6*lv)][j]

const TYPE := ["НОС","БРОНЯ","ХВОСТ","ЯДРО"]
const RANK := ["Обычный","Редкий","Эпический","Легендарный"]
const TINT := [Color("c5dcf3"),Color("53dfff"),Color("d08bff"),Color("ffcc4b")]
const SLOT_COLORS: Array[Color] = [Color("ff6b57"),Color("53b8ff"),Color("4cff91"),Color("ffcf4a")]
const COST := [80,160,280,440]
const TALENTS := ["Стартовая длина","Скорость рывка","Радиус сбора","Заряд Мега-Силы","Защита после удара","Монеты за бой"]
const TRAIN := [100,220,380,600,900]
const SKINS := ["Красный Раптор","Броня Тёмы-Щита","Вихрь Тихомира","Квантовый Неон","Лавовый Дракон","Крио-Волк","Кибер-Изумруд","Золотой Титан"]
const PRICES := [0,350,450,600,800,1100,1500,2200]
const COLORS := [Color("ff4031"),Color("4577ff"),Color("29e5ff"),Color("ec3fff"),Color("ff8412"),Color("addcff"),Color("21ff96"),Color("ffd13a")]
const DINOS := ["Велоцираптор","Спинозавр","Мозазавр","Птеранодон","Тираннозавр","Трицератопс","Анкилозавр","Стегозавр","Брахиозавр","Диплодок"]
const PASSIVE := ["+3% к рывку","+3% к развороту","+5% к заряду","+10% сбора","+6% монет","+0,15 с защиты","+0,15 с защиты","+2 массы на старте","+2 массы на старте","+12% сбора"]
const ROLES := [2,2,2,0,3,1,1,2,1,0]
const TASK := ["Сборщик • собирает добычу в радиусе 10 звеньев","Защитник • каждые 28 с даёт щит или сбивает угрозу","Охотник • каждые 5 с бьёт дрона или добычу","Огонь • каждые 10 с сжигает лёд и дронов, притягивает лут"]

static func valid(item: Variant) -> bool:
	return item is Dictionary and item.get("id") is int and item.id>=0 and item.id<12 and item.get("rarity") is int and item.rarity>=0 and item.rarity<=3 and item.get("level") is int and item.level>0 and item.level<=5

static func cost(item: Dictionary) -> int:
	if not valid(item) or item.level>=5:
		return -1
	return roundi(COST[item.level-1]*(1.4 if item.rarity>=2 else 1.0))

static func upgrade(d: Dictionary, i: int) -> bool:
	var price := cost(d.inventory[i])
	if price<0 or d.coins<price:
		return false
	d.coins -= price
	d.inventory[i].level += 1
	return true

static func toggle(d: Dictionary, i: int) -> void:
	var slot := floori(d.inventory[i].id/3.0)
	d.equipped[slot] = -1 if d.equipped[slot]==i else i
	if -1 not in d.equipped:
		d.stats.fully_equipped = 1

static func slot_of(item: Variant) -> int:
	return floori(int(item.id)/3.0) if valid(item) else -1

static func equip(d: Dictionary, index: int, slot: int) -> bool:
	if slot<0 or slot>=4 or index<0 or index>=d.inventory.size():
		return false
	var item: Variant = d.inventory[index]
	if not valid(item) or slot_of(item)!=slot:
		return false
	d.equipped[slot] = index
	if -1 not in d.equipped:
		d.stats.fully_equipped = 1
	return true

static func first_for_slot(d: Dictionary, slot: int) -> int:
	for j: int in d.inventory.size():
		if slot_of(d.inventory[j])==slot:
			return j
	return -1

static func stronger(d: Dictionary, index: int) -> bool:
	if index<0 or index>=d.inventory.size() or not valid(d.inventory[index]):
		return false
	var a: Dictionary = d.inventory[index]
	var slot: int = slot_of(a)
	var other: int = int(d.equipped[slot])
	if other<0 or other>=d.inventory.size() or not valid(d.inventory[other]):
		return true
	if other==index:
		return false
	var b: Dictionary = d.inventory[other]
	if a.id!=b.id:
		return a.rarity>b.rarity
	var diff: int = (int(a.rarity)-int(b.rarity))*4+int(a.level)-int(b.level)
	return diff>0

static func group(d: Dictionary, index: int) -> Array[int]:
	var item: Dictionary = d.inventory[index]
	var ids: Array[int] = [index]
	if item.rarity<3:
		for j: int in d.inventory.size():
			var alt: Variant = d.inventory[j]
			if j!=index and valid(alt) and alt.id==item.id and alt.rarity==item.rarity:
				ids.append(j)
				if ids.size()==3:
					break
	return ids

static func fuse(d: Dictionary, index: int) -> int:
	var ids := group(d,index)
	if ids.size()!=3:
		return -1
	var item: Dictionary = d.inventory[index]
	item.level = maxi(item.level,maxi(d.inventory[ids[1]].level,d.inventory[ids[2]].level))
	item.rarity += 1
	d.stats.fusions += 1
	for j: int in 4:
		var old: int = d.equipped[j]
		if old in ids:
			old = index
		d.equipped[j] = old-int(old>ids[1])-int(old>ids[2])
	d.inventory.remove_at(ids[2])
	d.inventory.remove_at(ids[1])
	return index-int(index>ids[1])-int(index>ids[2])

static func train(d: Dictionary,i: int) -> bool:
	var lv: int = d.talents[i]
	if lv>=5 or d.coins<TRAIN[lv]:
		return false
	d.coins -= TRAIN[lv]
	d.talents[i] += 1
	return true

static func recolor(d: Dictionary,i: int) -> bool:
	if not d.unlocked_skins&(1<<i):
		if d.coins<PRICES[i]:
			return false
		d.coins -= PRICES[i]
		d.unlocked_skins |= 1<<i
	d.active_skin = i
	return true
