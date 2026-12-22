class_name RadioFeed
extends RefCounted

enum Cue { GROW, HUNT, EAT, CUT, LOSS, LAST, RAIN, EGG, BOUNTY, FEVER, STORM, OPEN, ELITE, BOSS, RAGE, HIT, ALERT, COURIER, OVERLOAD }
const WHO := [3,1,5,5,4,6,2,2,2,2,2,2,0,0,0,1,2,0,0]
const PRIORITY := [1,2,2,3,7,8,2,3,2,2,4,4,6,6,7,5,6,9,9]
const LINES := [
	["Ого, какая чешуя! Растём!","Смотри, как вырос хвост!","Мы стали толще и сильнее!"],
	["Зелёный враг? Ешь в лоб!","Пора охотиться на мелких!","Урра! Лови тех, кто меньше!"],
	["Хрум! Вот так перекус!","Съели прямо на лету!","Был враг — стал обедом!"],
	["Гигант пойман на хвост!","Вот это подрезка!","Хвост сильнее великана!"],
	["Собери осколки, подрастёшь!","Верни размер кристаллами!","Держись! Собирай алмазы!"],
	["Одно сердце! Ищи щит!","Последняя жизнь. Осторожно!","Сбереги последнее сердце!"],
	["Дождь! Лети на метку!","Алмазы падают! На радар!","Лови кристаллы под дождём!"],
	["Обвей яйцо хвостом!","Лети к яйцу и кружи рядом!","Спаси малыша из яйца!"],
	["За корону — тройной приз!","Лови бота с короной!","Цель на радаре! Приз ×3!"],
	["Жми рывок! Он бесплатный!","Газуй! Энергия не тратится!","10 секунд на полной тяге!"],
	["Граница идёт! В центр!","Сужение! Лети к кладу!","В центре безопаснее!"],
	["Яйцо открыто! Бери клад!","Есть! Хватай монеты!","Забирай добычу и модуль!"],
	["Выпускаю Стража Яйца!","Страж Яйца уже близко!","Как тебе Страж Яйца?"],
	["Мой босс уже здесь!","От моего гиганта не уйти!","Это ещё кто кого поймает!"],
	["ЯРОСТЬ! Я стал быстрее!","Ярость! Держись, командир!","Разгоняю босса до предела!"],
	["Броня треснула! Ещё заход!","Отличный удар! Бери лут!","Минус броня! Поднажмём!"],
	["Тревога! Веди босса на мину!","Босс идёт! Подставь хвост!","Готовь Мега-Силу к бою!"],
	["Лови моего курьера!","Догони золотого дрона!","Курьер уходит с золотом!"],
	["Включаю перегрузку!","Рывок за мой счёт!","Турбо! Жми на газ!"]]
const NAMES := ["Леонид","Артём","Яна","Тёма-Щит","Екатерина","Тихомир","Ирина"]
const FACES: Array[Texture2D] = [
	preload("res://assets/portraits/villain_leonid.webp"),preload("res://assets/portraits/artem_hero.webp"),
	preload("res://assets/portraits/yana.webp"),preload("res://assets/portraits/tema_shield.webp"),
	preload("res://assets/portraits/doctor_ekaterina.webp"),preload("res://assets/portraits/tihomir.webp"),
	preload("res://assets/portraits/professor_irina.webp")]
var pending := PackedInt32Array()
var time := 0
var cooldown := 0
var active := -1
var rotation := PackedInt32Array()
var variant := 0
var left := 0

func _init() -> void:
	pending.resize(WHO.size())
	rotation.resize(WHO.size())

func say(id: int) -> void:
	if active!=id and pending[id]==0:
		pending[id] = time+1

func update() -> void:
	time += 1
	left = maxi(0,left-1)
	if left==0:
		active = -1
	cooldown = maxi(0,cooldown-1)
	if cooldown:
		return
	var best := -1
	for i: int in pending.size():
		if pending[i]==0:
			continue
		if time-pending[i]>990:
			pending[i] = 0
		elif best<0 or PRIORITY[i]>PRIORITY[best] or (PRIORITY[i]==PRIORITY[best] and pending[i]<pending[best]):
			best = i
	if best>=0:
		broadcast(best)

func broadcast(id: int) -> void:
	pending[id] = 0
	active = id
	variant = rotation[id]
	rotation[id] = (variant+1)%3
	left = 180
	cooldown = 240
