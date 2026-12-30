class_name BaseHub
extends Node2D
# Live Dino Base on the main screen: scene, natural dinosaurs, portal, living oven/waterfall/
# lab/garland/trophy atmosphere; context table phrases (6 intro + 12 later + 2 reconciled
# Leonid lines) and 15 tasks. Everything is drawn immediately on this node so overlays stay above sprites.

# v2.9.5 DEF-18e: layered Home park. Backdrop owns painted art/shadows; one plain material-free
# Sprite2D per species sits above it. BaseHub draw list remains the UI/VFX plane.
class HubBackdrop extends Node2D:
	var host = null
	func _draw() -> void:
		if host == null:
			return
		if host.art != null:
			draw_texture_rect(host.art,Rect2(0.0,0.0,1280.0,720.0),false)
		else:
			draw_rect(Rect2(0.0,0.0,1280.0,720.0),Color("071229"))
		if host.save == null:
			return
		var mask: int = int(host.save.data.rescued_mask)
		if (mask & (1 << 3)) != 0:
			draw_set_transform(Vector2(host.dino_anchor_x[3],host.dino_anchor_y[3] + host.PTERA_SHADOW_DY),0.0,Vector2(1.0,0.32))
			draw_circle(Vector2.ZERO,host.PTERA_SHADOW_RADIUS,Color(0.02,0.06,0.085,host.PTERA_SHADOW_ALPHA))
		for slot: int in 8:
			var i: int = host.dino_order[slot]
			if host.DINO_KINDS[i] != 0 or (mask & (1 << i)) == 0:
				continue
			var side: float = host.DINO_SIDES[i]
			# Planted at the ground anchor, never carried up by dino_bob; only a slight squash.
			var lift: float = clampf(-host.dino_bob[i] / host.HOME_BOUNCE_MAX,0.0,1.0)
			draw_set_transform(Vector2(host.dino_anchor_x[i],host.dino_anchor_y[i] + 0.5),0.0,Vector2(1.0,0.34))
			draw_circle(Vector2.ZERO,side * 0.42 * (1.0 - 0.11 * lift),Color(0.015,0.035,0.03,0.20))
			draw_circle(Vector2.ZERO,side * 0.30 * (1.0 - 0.09 * lift),Color(0.015,0.04,0.035,0.15))
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

const SCENE_PATH := "res://assets/scenes/scene_01_base_hub.webp"
const HUB_Z_BACKDROP := -100
const HUB_Z_DUST := -60
const HUB_Z_DINO_BACK := -50
const DINO_COUNT := 10
# Mini-park sprites are deliberately compact so all ten territories stay separate on the two lawns.
const HOME_ART_SCALE := 0.62
const DINO_ART := [
	preload("res://assets/ui/dino/dino_00_raptor.webp"),preload("res://assets/ui/dino/dino_01_spino.webp"),
	preload("res://assets/ui/dino/dino_02_mosa.webp"),preload("res://assets/ui/dino/dino_03_ptera.webp"),
	preload("res://assets/ui/dino/dino_04_trex.webp"),preload("res://assets/ui/dino/dino_05_trice.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo.webp"),preload("res://assets/ui/dino/dino_07_stego.webp"),
	preload("res://assets/ui/dino/dino_08_brachio.webp"),preload("res://assets/ui/dino/dino_09_diplo.webp")]
const DINO_ACTION_ART := [
	preload("res://assets/ui/dino/dino_00_raptor_action.webp"),preload("res://assets/ui/dino/dino_01_spino_action.webp"),
	preload("res://assets/ui/dino/dino_02_mosa_action.webp"),preload("res://assets/ui/dino/dino_03_ptera_action.webp"),
	preload("res://assets/ui/dino/dino_04_trex_action.webp"),preload("res://assets/ui/dino/dino_05_trice_action.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo_action.webp"),preload("res://assets/ui/dino/dino_07_stego_action.webp"),
	preload("res://assets/ui/dino/dino_08_brachio_action.webp"),preload("res://assets/ui/dino/dino_09_diplo_action.webp")]
const DINO_PARK := Rect2(28.0,128.0,408.0,198.0)
const MOSA_WATER := Rect2(112.0,232.0,53.0,35.0)
const DINO_KINDS: Array[int] = [0,0,1,2,0,0,0,0,0,0]
const DINO_NATIVE_FACING: Array[int] = [1,1,1,1,1,1,1,1,1,1]
# ------------------------------- v2.9.7 DEF-18g Variant-2 animation tables -----------------------
# Same pure table-driven frame engine as Park. F_IDLE/F_ACTION are owner base art. Every extended
# slot probes <slug>_<suffix>.webp/.png once on activation: Step A2 delivers 30 frames (walk1,
# walk2, trans for eight land species; swim/peak/splash_dive for #02; takeoff/flight_up/
# flight_down for #03). Loaded frames use their own measured anchors/scale; slots without owner
# art (e.g. STOP, LANDING, BREACH) keep the documented base idle/action fallback.
const F_IDLE := 0
const F_WALK1 := 1
const F_WALK2 := 2
const F_STOP := 3
const F_TRANS_IN := 4
const F_TRANS_OUT := 5
const F_ACTION := 6
const F_TAKEOFF := 7
const F_FLIGHT_UP := 8
const F_FLIGHT_DOWN := 9
const F_LANDING := 10
const F_SWIM := 11
const F_BREACH := 12
const F_PEAK := 13
const F_SPLASH_DIVE := 14
const F_COUNT := 15
const EXT_FRAME_SLUGS: Array[String] = ["", "walk1", "walk2", "stop", "trans", "trans", "", "takeoff", "flight_up", "flight_down", "landing", "swim", "breach", "peak", "splash_dive"]
const FRAME_FALLBACK_ACTION: Array[int] = [0,0,0,0,0,1,1,0,0,0,0,0,1,1,1]
const DINO_SLUGS: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
const ANIM_IDLE := 0
const ANIM_WALK := 1
const ANIM_STOP := 2
const ANIM_TRANS_IN := 3
const ANIM_ACTION := 4
const ANIM_TRANS_OUT := 5
const ANIM_TRANS_TIME := 0.16
const ANIM_STOP_TIME := 0.14
const ANIM_ACTION_RECOVER := 0.12
# v2.9.7 Step B2 calm measured stride on Home: gentle lift 0.8..1.3 px (HOME_BOUNCE_MAX = 1.3)
# and roll 0.020..0.032 rad (~1.1..1.8 deg); each land species keeps its own values.
const HOME_BOUNCE_PX: Array[float] = [1.20,1.15,0.0,0.0,1.30,1.05,1.10,1.15,1.20,1.25]
const HOME_ROLL_RAD: Array[float] = [0.031,0.029,0.0,0.0,0.031,0.027,0.028,0.029,0.030,0.030]
const HOME_BOUNCE_MAX := 1.3
const DUST_REDRAW_WARM_TICKS := 180
const STEP_IMPULSE_K := 0.012
const DINO_SIDES: Array[float] = [52.0,58.0,44.0,54.0,60.0,51.0,50.0,52.0,60.0,58.0]
# Same twenty measured alpha anchors as the big Park (see park_screen.gd for definitions).
const DINO_IDLE_BOTTOM_Y: Array[int] = [210,236,211,230,236,233,231,204,243,236]
const DINO_ACTION_BOTTOM_Y: Array[int] = [231,236,238,240,246,208,231,204,196,236]
const DINO_IDLE_FOOT_CENTER_X: Array[float] = [114.0,124.0,144.5,150.5,121.0,126.0,134.0,139.0,130.0,137.0]
const DINO_ACTION_FOOT_CENTER_X: Array[float] = [125.0,124.0,91.5,144.5,122.0,133.0,140.5,159.5,156.5,156.0]
const ACTION_SCALE_MULT: Array[float] = [0.965,1.000,1.000,1.000,0.963,1.150,1.000,1.000,1.032,1.000]
const MOSA_BODY_CENTER: Array[Vector2] = [Vector2(127.5,128.0),Vector2(126.5,130.5)]
const PTERA_FLIGHT_CENTER: Array[float] = [125.0,129.0]
const SWAP_HALF_TIME := 0.07
const SWAP_TIME := 0.14
const SQUASH_LOW := 0.94
const SQUASH_HIGH := 1.05
const WALK_RAMP := 0.15
const LAND_BOB_PX := 1.8
const LAND_SWAY_RAD := 0.025
const BREATH_NORM := 0.012
const DINO_BREATH_PERIOD: Array[float] = [3.20,3.60,0.0,0.0,3.88,3.45,4.10,4.30,3.75,4.45]
const DINO_STEP_HZ: Array[float] = [0.95,0.84,0.0,0.0,0.88,0.72,0.74,0.72,0.79,0.82]
const GRAZE_NOD_RAD := 0.025
const HOME_ROAR_RAD := 0.022
const HOME_ROAR_TIME := 1.40
const HOME_ROARERS: Array[int] = [0,1,4]
const LAND_IDS: Array[int] = [0,1,4,5,6,7,8,9]
const HOME_CHEWS: Array[int] = [0,0,0,0,0,3,4,3,4,4]
const HOME_BREATH := 0
const HOME_WALK := 1
const HOME_GRAZE := 2
const HOME_ROAR := 3
const HOME_S_IDLE := 0
const HOME_S_WALK := 1
const HOME_S_ACTION := 2
const ACT_GRAZE := 1
const ACT_ROAR := 2
# v2.9.7 Step B2 measured Home stroll: speeds -23..-25%; long quiet pauses dominate and grazing lasts 4..7 s.
const HOME_SPEED: Array[float] = [15.0,13.0,0.0,0.0,12.0,13.5,11.5,11.5,10.5,10.0]
const HOME_INITIAL_IDLE_MIN := 2.0
const HOME_INITIAL_IDLE_MAX := 5.5
const HOME_AFTER_WALK_IDLE_MIN := 4.5
const HOME_AFTER_WALK_IDLE_MAX := 9.5
const HOME_AFTER_ACTION_IDLE_MIN := 4.0
const HOME_AFTER_ACTION_IDLE_MAX := 8.5
const HOME_TURN_IDLE_MIN := 3.5
const HOME_TURN_IDLE_MAX := 7.5
const HOME_RETRY_IDLE_MIN := 3.5
const HOME_RETRY_IDLE_MAX := 7.5
const HOME_GRAZE_MIN_TIME := 4.0
const HOME_GRAZE_MAX_TIME := 7.0
const HOME_ROAR_MIN_TIME := 1.4
const HOME_ROAR_MAX_TIME := 1.9
const HOME_WALK_CHANCE := 320
const HOME_ACTION_CHANCE := 860
const HOME_MAX_GRAZERS := 3
const HOME_MAX_WALKERS := 1
const HOME_WALK_MIN := 22.0
const HOME_WALK_MAX := 44.0
const HOME_FLAT_ANGLE := 0.4228539261
const HOME_TARGET_FLAT_TRIES := 96
const HOME_TARGET_ANY_TRIES := 192
const HOME_TARGET_TRIES := 288
# Compact Home sprites share small hand-authored lawns; these tightened swept-lane clearances keep
# the eight residents collision-safe while still admitting 22..44 px gentle dashes.
const HOME_KEEP_DX := 24.0
const HOME_KEEP_DY := 8.0
const HOME_KEEP_DIST := 20.0
# ------------------------------- v2.9.7 approved hand-authored Home polygons -------------------
# Strict interior only; boundary points are rejected. Land species never sample HSV or bitsets.
const HOME_LAWN_LEFT: Array[Vector2] = [
	Vector2(38.0,284.0),Vector2(80.0,286.0),Vector2(112.0,288.0),Vector2(156.0,288.0),
	Vector2(158.0,304.0),Vector2(56.0,304.0),Vector2(38.0,294.0)]
const HOME_LAWN_RIGHT: Array[Vector2] = [
	Vector2(324.0,218.0),Vector2(382.0,222.0),Vector2(398.0,236.0),Vector2(386.0,248.0),
	Vector2(356.0,264.0),Vector2(332.0,268.0),Vector2(298.0,264.0),Vector2(296.0,246.0),
	Vector2(308.0,232.0)]
const HOME_RIGHT_MASK := (1 << 0) | (1 << 1) | (1 << 4) | (1 << 5) | (1 << 8)
# Hard real-grid bridge/rail exclusion: zero anchors, zero goals, zero sampled route points.
const HOME_BRIDGE_FORBID := Rect2(162.0,230.0,128.0,54.0)
const HOME_START_X: Array[float] = [332.0,376.0,0.0,0.0,312.0,354.0,52.0,98.0,332.0,144.0]
const HOME_START_Y: Array[float] = [225.0,229.0,0.0,0.0,248.0,246.0,294.0,296.0,264.0,296.0]
const HOME_MOSA_X0 := 134.0
const HOME_MOSA_X1 := 142.0
const HOME_MOSA_Y := 246.0
const HOME_MOSA_PERIOD := 12.0
const HOME_MOSA_PHASE := 0.0
const HOME_MOSA_BOB_PX := 1.0
const HOME_MOSA_LEAP_PX := 4.0
const HOME_MOSA_LEAP_START := 5.2
const HOME_MOSA_LEAP_TIME := 1.2
const MOSA_RIPPLES := 3
const MOSA_RIPPLE_RATE := 0.53
const MOSA_BUBBLES := 5
const M_SURFACE := 0
const M_BREACH := 1
const M_PEAK := 2
const M_SPLASH_DIVE := 3
const M_REACT := 4
const HOME_MOSA_BREACH_END := 0.32
const HOME_MOSA_PEAK_END := 0.58
const HOME_MOSA_SWIM_HALF := 0.62
const P_CRUISE := 2
const PTERA_SHADOW_DY := 62.0
const PTERA_SHADOW_RADIUS := 18.0
const PTERA_SHADOW_ALPHA := 0.14
const HOME_PTERA_CX := 365.0
const HOME_PTERA_CY := 150.0
const HOME_PTERA_AX := 6.0
const HOME_PTERA_AY := 4.0
const HOME_PTERA_PERIOD := 7.0
const HOME_PTERA_PHASE := 0.15
const HOME_PTERA_FLAP_LOW := 0.94
const HOME_PTERA_FLAP_SPAN := 0.10
const HOME_PTERA_FLAP_RATE := 4.8
const HOME_PTERA_BANK_RAD := 0.05

# Compact hint pill inside the park's free upper-left corner. park_hit() additionally removes
# the live task chip rectangle and the fixed dashboard/DINO-BASE controls from the hit area.
# v2.9.3: clean gold plaque. The old U+2315 glyph was missing from the Android fallback font;
# the little magnifier is now drawn with draw_arc + draw_line, never as text.
const PARK_HINT_RECT := Rect2(36.0,134.0,112.0,30.0)
const PARK_HINT_TEXT := "ПАРК ›"
const TOP_GUARD := Rect2(0.0,0.0,1280.0,128.0)
const BASE_BUTTON_GUARD := Rect2(56.0,330.0,300.0,46.0)
const RING := preload("res://assets/arena/ring.svg")
const GEM := preload("res://assets/arena/gem.svg")
const DECOR := preload("res://assets/arena/base_decor.svg")
const GOLD := Color("ffcb58")
const RUBY := Color("ff416b")
const PORTAL := Vector2(612,228)
# Scene-true points: the firebox arch centre, chimney mouth, laboratory screens,
# trophy showcase beam and the upper terrace garland wire.
const OVEN_FIRE := Vector2(234,512)
const CHIMNEY := Vector2(226,447)
const TABLE := Rect2(300,530,220,92)
const GARDEN := Rect2(24,420,290,185)
# Compact speech plate beside the table: below FREE, right of TABLE and above the footer.
const BUBBLE := Rect2(524,514,336,76)
const BUBBLE_PAD := 12
const SPEECH_TIME := 3.5
const IDLE_INTERVAL := 16.0
const FADE_TIME := 0.45
const CHIP := Vector2(138,34)
const OVEN := Rect2(150,395,150,155)
const LAB_SCREEN := Rect2(968,152,74,60)
const LAB_SMALL := Rect2(1053,180,24,22)
const LAB_FLASKS: Array[Vector2] = [Vector2(1135,222),Vector2(1184,222)]
const TROPHY := Vector2(1070,495)
const TROPHY_BEAM_TOP := 425.0
const BANNERS: Array[Rect2] = [Rect2(1027,410,28,56),Rect2(1148,442,32,52)]
const GARLAND: Array[Vector2] = [
	Vector2(258,474),Vector2(278,466),Vector2(297,462),Vector2(312,471),Vector2(329,475),
	Vector2(345,475),Vector2(363,473),Vector2(381,476),Vector2(399,472)]
# Screen-space zones the task chips and the speech plate must keep clear of.
const UI_ZONES: Array[Rect2] = [
	Rect2(432,368,408,66),Rect2(432,442,408,66),Rect2(960,356,280,54),Rect2(56,330,300,46),
	Rect2(43,26,350,102),Rect2(403,26,286,102),Rect2(699,26,241,102),Rect2(950,26,287,102),
	Rect2(0,611,1280,109)
]
const WATERFALL_A_TOP := Vector2(140,169)
const WATERFALL_A_BOTTOM := Vector2(140,232)
const WATERFALL_B_TOP := Vector2(243,179)
const WATERFALL_B_BOTTOM := Vector2(243,208)
const WATERFALL_A_SPREAD := 1.5
const WATERFALL_B_SPREAD := 1.5
# Six safe opening phrases for a fresh Base: no peaceful Leonid, fishing or tea spoilers.
const INTRO_PHRASES := [
	"Отряд, равняйсь! Дзюдо — прежде всего, а капуста подождёт!",
	"Ирина, твой хлеб пахнет даже в квантовом портале!",
	"Екатерина, твои ИИ-агенты опять спорят, кто главный?",
	"Яна, шах и мат за три хода — а пироги за один!",
	"Дзюдо учит падать красиво. Попробуем на льду?",
	"В рецепте пирога главное — не добавлять капусту!"
]
# Twelve further table phrases open after the first boss or six campaign stars.
const PHRASES := [
	"Леонид, малина на удочке — это новый вид рыбалки?",
	"Мой ИИ-агент посчитал: на столе ровно сорок пирожков.",
	"Шахматная партия с динозавром — всегда ничья?",
	"Рыбалка без малины — это просто сидение у воды.",
	"Кто снова посадил капусту вместо клубники?",
	"Квантовый змей умеет всё. Даже мыть посуду?",
	"Удар из дзюдо — и самовар уже на столе!",
	"Ирина, испеки хлеб с малиной. Леонид оценит.",
	"Екатерина, скажи агенту, чтобы принёс чай!",
	"Яна, нарисуй нас всех на новой картине!",
	"Капуста — это тоже квантовая запутанность?",
	"Отряд, чай остывает! Кто последний — тот моет вольеры!"
]
# Peaceful reconciled Leonid joins the common table pool after stage 5-6.
const LEONID_PHRASES := [
	"Леонид вернулся с рыбалки: малина к чаю — вот это мир!",
	"Рыбалка на рассвете удалась! Все к столу — малина и чай готовы!"
]
const TASKS: Array = [
	{"title":"Починить антенну ИИ-агентов","desc":"Антенна на крыше лаборатории молчит. Верни сигнал агентам Екатерины!","point":Vector2(1040,206),"lines":["Антенна поймала сигнал! ИИ-агенты снова в сети.","Отлично! Теперь пусть следят за капустой."]},
	{"title":"Убрать обломки у вольера","desc":"После побега динозавров у вольеров остались обломки. Расчистим площадку!","point":Vector2(330,300),"lines":["Обломки убраны — вольер снова как новый!","Артём, принимай бросок через плечо!"]},
	{"title":"Поставить кормушку Велоцираптору","desc":"Велоцираптор проголодался. Собери и поставь ему кормушку.","point":Vector2(140,262),"lines":["Велоцираптор доволен: кормушка полна!","Только капусту в неё не кладите!"]},
	{"title":"Поставить татами для дзюдо Артёму","desc":"Артёму нужна площадка для тренировок. Расстели татами!","point":Vector2(292,446),"lines":["Татами готово! Артём уже разминается.","Бросок через бедро — и я в дамках!"]},
	{"title":"Зажечь хлебную печь Ирины","desc":"Печь погасла, а без неё не будет ни хлеба, ни пирогов. Разожги огонь!","point":Vector2(206,472),"lines":["Печь Ирины горит! Пахнет свежим хлебом!","Первый каравай — отряду, второй — Леониду!"]},
	{"title":"Посадить грядку клубники (без капусты!)","desc":"Ирина просит клубнику. Капусту сажать категорически запрещено!","point":Vector2(96,570),"lines":["Грядка клубники посажена — без капусты!","Проверю лично. Капусту вижу из космоса!"]},
	{"title":"Поставить шахматный стол Яне","desc":"Яна ждёт партию. Собери шахматный стол и расставь фигуры!","point":Vector2(346,566),"lines":["Шахматный стол готов. Яна, твой ход!","Е2-е4. И пирожок с малиной на кон!"]},
	{"title":"Повесить мольберт Яны с рисунками","desc":"Яна написала новые картины. Повесь мольберт на видном месте!","point":Vector2(858,566),"lines":["Мольберт висит, краски на месте!","Нарисую всех: и отряд, и Дино-Змея!"]},
	{"title":"Настроить фотостудию Екатерины","desc":"Екатерина готовит новый пост. Настрой свет и камеру!","point":Vector2(1132,214),"lines":["Фотостудия настроена — свет и камера!","Улыбаемся! Это пойдёт в лучший кадр!"]},
	{"title":"Включить подогрев вольера Спинозавра","desc":"Спинозавру холодно. Включи подогрев вольера!","point":Vector2(62,286),"lines":["В вольере Спинозавра тепло, как в джунглях!","Теперь он не мёрзнет даже в ледниковый период!"]},
	{"title":"Поставить ледяной бассейн Мозазавру","desc":"Мозазавру нужен бассейн. Наполни его льдом и водой!","point":Vector2(944,566),"lines":["Ледяной бассейн готов, Мозазавр ныряет!","Главное, чтобы лёд был не толще пирога!"]},
	{"title":"Натянуть ветряную вышку Птеранодону","desc":"Птеранодону нужен ветер. Натяни вышку и закрепи тросы!","point":Vector2(900,486),"lines":["Ветряная вышка поднята — Птеранодон парит!","Ветер попутный, настроение отличное!"]},
	{"title":"Поставить трофей Мега-Техно-Рекса","desc":"Пора выставить главный трофей на почётную стойку!","point":Vector2(1072,512),"lines":["Трофей Мега-Техно-Рекса занял почётное место!","Леонид, признайся: ты им любуешься?"]},
	{"title":"Накрыть большой стол к чаепитию","desc":"Отряд заслужил праздник. Накрой большой стол к чаепитию!","point":Vector2(420,566),"lines":["Большой стол накрыт: самовар, пироги, чай!","Все за стол! Капусту даже не ставьте!"]},
	{"title":"Поставить удочку и корзину малины Леонида","desc":"Леонид принёс удочку и малину. Найди им место у стола!","point":Vector2(1178,562),"lines":["Удочка и корзина малины ждут Леонида!","Малина к чаю — и мир навсегда!"]}
]

var save: SaveManager
var art: Texture2D
var clock := 0.0
var speech_timer := 0.0
var speech_left := 0.0
var speech_index := -1
var exchange_left := 0.0
var exchange := PackedStringArray()
var spark_left := 0.0
var spark_at := Vector2.ZERO
var phrase_lines: Array = []
var exchange_lines: Array = []
var desc_lines: Array = []
var chip_lines: Array[String] = []
var bubble_style := StyleBoxFlat.new()
var chip_style := StyleBoxFlat.new()
var pulse_style := StyleBoxFlat.new()
var bubble_tail := PackedVector2Array()
var flame_shape := PackedVector2Array()
var dino_x := PackedFloat32Array()
var dino_y := PackedFloat32Array()
var dino_bob := PackedFloat32Array()
var dino_angle := PackedFloat32Array()
var dino_scale_x := PackedFloat32Array()
var dino_scale_y := PackedFloat32Array()
var dino_squash_x := PackedFloat32Array()
var dino_squash_y := PackedFloat32Array()
var dino_facing := PackedInt32Array()
var dino_mirror := PackedInt32Array()
var dino_walk_weight := PackedFloat32Array()
var dino_width_factor := PackedFloat32Array()
var dino_breath_y := PackedFloat32Array()
var dino_graze := PackedFloat32Array()
var dino_alert := PackedFloat32Array()
var dino_roar_elapsed := PackedFloat32Array()
var dino_dive := PackedFloat32Array()
var dino_phase := PackedInt32Array()
var dino_order := PackedInt32Array()
var dino_action_target := PackedFloat32Array()
var dino_step_phase := PackedFloat32Array()
var dino_frame := PackedInt32Array()
var dino_anim_state := PackedInt32Array()
var dino_anim_elapsed := PackedFloat32Array()
var dino_step_mark := PackedInt32Array()
var dino_dust_events := PackedInt32Array()
var frame_tex: Array[Texture2D] = []
var frame_tex_mirrored: Array[Texture2D] = []
var frame_ext_present := PackedInt32Array()
var routes_chosen := 0
var flat_routes_chosen := 0
var dust_events := 0
var dust_warm_ticks := 0
var dino_anchor_x := PackedFloat32Array()
var dino_anchor_y := PackedFloat32Array()
var dino_start_x := PackedFloat32Array()
var dino_start_y := PackedFloat32Array()
var dino_target_x := PackedFloat32Array()
var dino_target_y := PackedFloat32Array()
var dino_state := PackedInt32Array()
var dino_action_kind := PackedInt32Array()
var dino_pending := PackedInt32Array()
var dino_rng := PackedInt32Array()
var dino_timer := PackedFloat32Array()
var dino_state_len := PackedFloat32Array()
var walk_cursor := 0
# -1 uses monotonic uptime; tests may set a fixed non-negative seed before activate().
var behavior_seed_override: int = -1
var dino_drawn_mask := 0
var dino_drawn_count := 0
var dino_mirrored_art: Array[Texture2D] = []
var action_mirrored_art: Array[Texture2D] = []
var hub_backdrop: HubBackdrop = null
var dust_pool: DinoDust = null
var dino_sprites: Array[Sprite2D] = []
var park_hint_style := StyleBoxFlat.new()
var park_hint_text := ""

func wrap_words(text: String, width: float, px: int) -> PackedStringArray:
	var words := text.split(" ",false)
	var out := PackedStringArray()
	var current := ""
	for word: String in words:
		var candidate: String = word if current.is_empty() else current+" "+word
		if current.is_empty() or ThemeDB.fallback_font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:
			current = candidate
		else:
			out.append(current)
			current = word
	if not current.is_empty():
		out.append(current)
	return out

func setup(owner_save: SaveManager) -> void:
	save = owner_save
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bubble_style.set_corner_radius_all(14)
	bubble_style.set_border_width_all(2)
	bubble_style.shadow_color = Color("02051880")
	bubble_style.shadow_size = 6
	chip_style.bg_color = GOLD
	chip_style.set_corner_radius_all(17)
	chip_style.border_color = Color("fff1b0")
	chip_style.set_border_width_all(2)
	chip_style.shadow_color = Color(1.0,0.62,0.2,0.4)
	chip_style.shadow_size = 4
	pulse_style.bg_color = Color(0,0,0,0)
	pulse_style.set_corner_radius_all(17)
	pulse_style.border_color = Color("fff1b0")
	pulse_style.set_border_width_all(2)
	bubble_tail = PackedVector2Array([Vector2(BUBBLE.position.x+58,BUBBLE.end.y-2),Vector2(BUBBLE.position.x-20,BUBBLE.end.y+8),Vector2(BUBBLE.position.x+18,BUBBLE.end.y-2)])
	flame_shape = PackedVector2Array([Vector2(0,12),Vector2(-11,5),Vector2(-8,-3),Vector2(-4,-1),Vector2(0,-17),Vector2(4,-1),Vector2(8,-3),Vector2(11,5)])
	park_hint_style.bg_color = Color(0.027,0.047,0.11,0.86)
	park_hint_style.border_color = Color(GOLD,0.78)
	park_hint_style.set_corner_radius_all(15)
	park_hint_style.set_border_width_all(1.4)
	park_hint_style.shadow_color = Color(0.008,0.02,0.05,0.34)
	park_hint_style.shadow_size = 3
	rebuild_texts()
	_allocate_dino_buffers()
	_build_hub_sprite_pool()
	show_behind_parent = true

func _build_hub_sprite_pool() -> void:
	hub_backdrop = HubBackdrop.new()
	hub_backdrop.host = self
	hub_backdrop.name = "HubBackdrop"
	hub_backdrop.z_index = HUB_Z_BACKDROP
	add_child(hub_backdrop)
	dust_pool = DinoDust.new()
	dust_pool.z_index = HUB_Z_DUST
	dust_pool.visible = false
	add_child(dust_pool)
	for i: int in DINO_COUNT:
		var sprite := Sprite2D.new()
		sprite.name = "Dino_%02d" % i
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.visible = false
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE
		sprite.z_index = HUB_Z_DINO_BACK
		sprite.modulate = Color.WHITE
		# material intentionally stays null: pure RGBA texture, no shader, no material override.
		add_child(sprite)
		dino_sprites.append(sprite)

func _allocate_dino_buffers() -> void:
	dino_x.resize(10); dino_y.resize(10); dino_bob.resize(10); dino_angle.resize(10); dino_scale_x.resize(10); dino_scale_y.resize(10)
	dino_squash_x.resize(10); dino_squash_y.resize(10); dino_facing.resize(10); dino_mirror.resize(10); dino_walk_weight.resize(10)
	dino_width_factor.resize(10); dino_breath_y.resize(10); dino_graze.resize(10); dino_alert.resize(10); dino_roar_elapsed.resize(10)
	dino_dive.resize(10); dino_phase.resize(10); dino_order.resize(10); dino_action_target.resize(10); dino_step_phase.resize(10)
	dino_anchor_x.resize(10); dino_anchor_y.resize(10); dino_start_x.resize(10); dino_start_y.resize(10); dino_target_x.resize(10); dino_target_y.resize(10)
	dino_timer.resize(10); dino_state_len.resize(10)
	dino_x.fill(0.0); dino_y.fill(0.0); dino_bob.fill(0.0); dino_angle.fill(0.0); dino_scale_x.fill(1.0); dino_scale_y.fill(1.0)
	dino_squash_x.fill(1.0); dino_squash_y.fill(1.0); dino_facing.fill(1); dino_mirror.fill(0); dino_walk_weight.fill(0.0)
	dino_width_factor.fill(1.0); dino_breath_y.fill(1.0); dino_graze.fill(0.0); dino_alert.fill(0.0); dino_roar_elapsed.fill(-1.0)
	dino_dive.fill(0.0); dino_phase.fill(HOME_BREATH); dino_order.fill(-1); dino_action_target.fill(0.0); dino_step_phase.fill(0.0)
	dino_anchor_x.fill(0.0); dino_anchor_y.fill(0.0); dino_start_x.fill(0.0); dino_start_y.fill(0.0); dino_target_x.fill(0.0); dino_target_y.fill(0.0)
	dino_timer.fill(0.0); dino_state_len.fill(0.0)
	dino_frame.resize(10); dino_anim_state.resize(10); dino_anim_elapsed.resize(10); dino_step_mark.resize(10); dino_dust_events.resize(10)
	dino_frame.fill(F_IDLE); dino_anim_state.fill(ANIM_IDLE); dino_anim_elapsed.fill(0.0); dino_step_mark.fill(0); dino_dust_events.fill(0)
	dino_state.resize(10); dino_action_kind.resize(10); dino_pending.resize(10); dino_rng.resize(10)
	dino_state.fill(HOME_S_IDLE); dino_action_kind.fill(0); dino_pending.fill(0); dino_rng.fill(1)
	frame_ext_present.resize(10); frame_ext_present.fill(0)
	frame_tex.clear(); frame_tex_mirrored.clear()
	routes_chosen = 0; flat_routes_chosen = 0; dust_events = 0
	dino_drawn_mask = 0
	dino_drawn_count = 0
	dino_mirrored_art.clear()
	action_mirrored_art.clear()


# ------------------------------- v2.9.7 Variant-2 frame table engine -----------------------------
# v2.9.7 Step A2 measured anchors/scales for the 30 delivered extended WebPs (256x256, RGBA,
# opaque = alpha/255 > 0.15). Index = species * F_COUNT + frame. Only loaded ext slots read these
# tables; absent slots and the original base IDLE/ACTION art keep the A1 tables above.
# EXT_FRAME_ANCHOR_X/Y: boundary coordinates (foot_center_x,bottom_y+1) for land; opaque bbox
# boundary centre (cx,cy) for Mosa #02 and Ptera #03. EXT_FRAME_SCALE_MULT: pose multiplier
# normalising the measured drawing to IDLE body scale (spino walk2 = 1.210); trans copies the
# action-family correction of its own species. F_TRANS_IN and F_TRANS_OUT share one trans art.
# Extended-frame anchor X in 256px texture boundary coordinates: land foot_center_x; #02/#03 opaque bbox centre x. Index = species * F_COUNT + frame.
const EXT_FRAME_ANCHOR_X: Array[float] = [
	0.0, 119.5, 112.0, 0.0, 125.0, 125.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #00
	0.0, 116.0, 121.5, 0.0, 124.0, 124.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #01
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 128.0, 0.0, 128.5, 129.0, # #02
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 127.5, 127.5, 127.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #03
	0.0, 112.0, 74.0, 0.0, 122.0, 122.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #04
	0.0, 124.5, 125.5, 0.0, 112.0, 112.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #05
	0.0, 133.0, 133.0, 0.0, 134.0, 134.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #06
	0.0, 138.5, 142.0, 0.0, 139.0, 139.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #07
	0.0, 130.0, 136.0, 0.0, 126.0, 126.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #08
	0.0, 139.0, 143.0, 0.0, 137.0, 137.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 # #09
]
# Extended-frame anchor Y in boundary coordinates: land bottom_y + 1 (bottom edge of last opaque row); #02/#03 opaque bbox centre y. Index = species * F_COUNT + frame.
const EXT_FRAME_ANCHOR_Y: Array[float] = [
	0.0, 210.0, 211.0, 0.0, 232.0, 232.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #00
	0.0, 237.0, 217.0, 0.0, 237.0, 237.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #01
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 128.5, 0.0, 132.5, 129.5, # #02
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 137.0, 114.5, 142.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #03
	0.0, 237.0, 237.0, 0.0, 247.0, 247.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #04
	0.0, 234.0, 234.0, 0.0, 209.0, 209.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #05
	0.0, 232.0, 232.0, 0.0, 232.0, 232.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #06
	0.0, 205.0, 205.0, 0.0, 205.0, 205.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #07
	0.0, 244.0, 244.0, 0.0, 197.0, 197.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #08
	0.0, 237.0, 237.0, 0.0, 237.0, 237.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 # #09
]
# Measured pose multiplier for loaded extended frames only: spino walk2 = 1.210 (raw drawing ~0.826x IDLE); trans uses the action-family correction of its species (raptor .965, T-Rex .963, Triceratops 1.150, Brachio 1.032); all other delivered frames are already at IDLE scale 1.0.
const EXT_FRAME_SCALE_MULT: Array[float] = [
	1.0, 1.000, 1.000, 1.0, 0.965, 0.965, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #00
	1.0, 1.000, 1.210, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #01
	1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.000, 1.0, 1.000, 1.000, # #02
	1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.000, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, # #03
	1.0, 1.000, 1.000, 1.0, 0.963, 0.963, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #04
	1.0, 1.000, 1.000, 1.0, 1.150, 1.150, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #05
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #06
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #07
	1.0, 1.000, 1.000, 1.0, 1.032, 1.032, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #08
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0 # #09
]
func _try_load_extended_frame(slug: String, suffix: String) -> Texture2D:
	var path: String = "res://assets/ui/dino/%s_%s.webp" % [slug,suffix]
	if ResourceLoader.exists(path,"Texture2D"):
		var res: Resource = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_REUSE)
		if res is Texture2D:
			return res as Texture2D
	path = "res://assets/ui/dino/%s_%s.png" % [slug,suffix]
	if ResourceLoader.exists(path,"Texture2D"):
		var res_png: Resource = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_REUSE)
		if res_png is Texture2D:
			return res_png as Texture2D
	return null

func _frame_applies(i: int, frame: int) -> bool:
	if DINO_KINDS[i] == 0:
		return frame >= F_WALK1 and frame <= F_TRANS_OUT
	if DINO_KINDS[i] == 1:
		return frame == F_SWIM or (frame >= F_BREACH and frame <= F_SPLASH_DIVE)
	if DINO_KINDS[i] == 2:
		return frame >= F_TAKEOFF and frame <= F_LANDING
	return false

func _prepare_extended_frames() -> void:
	frame_tex.clear()
	frame_tex_mirrored.clear()
	frame_ext_present.fill(0)
	for i: int in DINO_COUNT:
		for frame: int in F_COUNT:
			var fb_action: bool = FRAME_FALLBACK_ACTION[frame] != 0
			var plain: Texture2D = DINO_ACTION_ART[i] if fb_action else DINO_ART[i]
			var mir: Texture2D = action_mirrored_art[i] if fb_action else dino_mirrored_art[i]
			var suffix: String = EXT_FRAME_SLUGS[frame]
			if not suffix.is_empty() and _frame_applies(i,frame):
				var ext: Texture2D = _try_load_extended_frame(DINO_SLUGS[i],suffix)
				if ext != null:
					plain = ext
					var img: Image = ext.get_image().duplicate()
					img.flip_x()
					mir = ImageTexture.create_from_image(img)
					frame_ext_present[i] |= 1 << frame
			frame_tex.append(plain)
			frame_tex_mirrored.append(mir)

func _frame_pose_multiplier(i: int, frame: int) -> float:
	# Loaded owner frame: its own measured scale, never ACTION_SCALE_MULT.
	if (frame_ext_present[i] & (1 << frame)) != 0:
		return EXT_FRAME_SCALE_MULT[i * F_COUNT + frame]
	# Absent slot only: the original A1 fallback rule (idle scale 1.0 or base ACTION correction).
	if FRAME_FALLBACK_ACTION[frame] != 0:
		return ACTION_SCALE_MULT[i]
	return 1.0

func _frame_texture(i: int, frame: int, mirrored: bool) -> Texture2D:
	var idx: int = i * F_COUNT + frame
	return frame_tex_mirrored[idx] if mirrored else frame_tex[idx]

func _frame_anchor_offset(i: int, frame: int, mirrored: bool) -> Vector2:
	if (frame_ext_present[i] & (1 << frame)) != 0:
		# Loaded owner frame: its own measured anchor; FRAME_FALLBACK_ACTION is irrelevant here.
		var ext_idx: int = i * F_COUNT + frame
		var ext_x: float = EXT_FRAME_ANCHOR_X[ext_idx]
		return Vector2(ext_x - 128.0 if mirrored else 128.0 - ext_x,128.0 - EXT_FRAME_ANCHOR_Y[ext_idx])
	# Absent slot only: base idle/action art through the original A1 fallback geometry.
	var action_bit: int = 2 if FRAME_FALLBACK_ACTION[frame] != 0 else 0
	return _anchor_offset(i,action_bit + (1 if mirrored else 0))

func _prepare_dino_mirrors() -> void:
	if dino_mirrored_art.size() != 10 or action_mirrored_art.size() != 10:
		dino_mirrored_art.clear()
		action_mirrored_art.clear()
		for i: int in 10:
			var mirrored: Image = DINO_ART[i].get_image().duplicate()
			mirrored.flip_x()
			dino_mirrored_art.append(ImageTexture.create_from_image(mirrored))
			var mirrored_action: Image = DINO_ACTION_ART[i].get_image().duplicate()
			mirrored_action.flip_x()
			action_mirrored_art.append(ImageTexture.create_from_image(mirrored_action))
	if frame_tex.size() != DINO_COUNT * F_COUNT or frame_tex_mirrored.size() != DINO_COUNT * F_COUNT:
		_prepare_extended_frames()

func _texture_for_variant(i: int, variant: int) -> Texture2D:
	if (variant >> 1) == 0:
		return dino_mirrored_art[i] if (variant & 1) != 0 else DINO_ART[i]
	return action_mirrored_art[i] if (variant & 1) != 0 else DINO_ACTION_ART[i]

# Same overlap-safe opaque crossfade as Park: incoming alpha=t/0.65 reaches 1 before outgoing
# starts to fade; outgoing holds 1 until then and is faded over the final35% of 0.30 s. At every
# instant max(alpha_out,alpha_in)==1.0: zero transparency hole, zero blink. Texture changes occur
# only at transition boundaries; steady frames touch scalar transforms only.


# Boundary-coordinate anchor -> Sprite2D.offset. Plain owner files and exact flipped ImageTextures.
func _anchor_offset(i: int, variant: int) -> Vector2:
	var action: bool = (variant >> 1) != 0
	var mirrored: bool = (variant & 1) != 0
	if i == 2:
		var c: Vector2 = MOSA_BODY_CENTER[1 if action else 0]
		return Vector2(c.x - 128.0 if mirrored else 128.0 - c.x,128.0 - c.y)
	if i == 3 and not action:
		var c: float = PTERA_FLIGHT_CENTER[0]
		return Vector2(c - 128.0 if mirrored else 128.0 - c,128.0 - PTERA_FLIGHT_CENTER[1])
	var foot_x: float = DINO_ACTION_FOOT_CENTER_X[i] if action else DINO_IDLE_FOOT_CENTER_X[i]
	var bottom_y: int = DINO_ACTION_BOTTOM_Y[i] if action else DINO_IDLE_BOTTOM_Y[i]
	return Vector2(foot_x - 128.0 if mirrored else 128.0 - foot_x,127.0 - float(bottom_y))

func _reset_hub_swaps() -> void:
	for i: int in 10:
		dino_anim_state[i] = ANIM_IDLE
		dino_anim_elapsed[i] = 0.0
		dino_frame[i] = F_IDLE
		dino_step_mark[i] = 0
		dino_squash_x[i] = 1.0
		dino_squash_y[i] = 1.0

# v2.9.7 Variant-2 driver (historical name retained for the code-review/test contract).
# snap initialises from the current behaviour state; delta advances the zero-allocation FSM:
# IDLE -> WALK -> STOP -> TRANS_IN(0.16 s) -> ACTION -> TRANS_OUT(0.16 s) -> IDLE.
func _advance_hub_swaps(delta: float, snap: bool) -> void:
	if snap:
		for k: int in 8:
			var i: int = LAND_IDS[k]
			var st: int = dino_state[i]
			if st == HOME_S_WALK:
				dino_anim_state[i] = ANIM_WALK
				dino_anim_elapsed[i] = 0.0
				var local_now: float = dino_state_len[i] - dino_timer[i]
				dino_step_mark[i] = int(floor(local_now * DINO_STEP_HZ[i] * 2.0 + 0.000001))
			elif st == HOME_S_ACTION:
				dino_anim_state[i] = ANIM_ACTION
				dino_anim_elapsed[i] = ANIM_ACTION_RECOVER
			else:
				dino_anim_state[i] = ANIM_IDLE
				dino_anim_elapsed[i] = 0.0
		return
	if delta <= 0.0:
		return
	for k: int in 8:
		var i: int = LAND_IDS[k]
		if (int(save.data.rescued_mask) & (1 << i)) == 0:
			dino_anim_state[i] = ANIM_IDLE
			dino_anim_elapsed[i] = 0.0
			continue
		var st: int = dino_anim_state[i]
		var behavior: int = dino_state[i]
		var elapsed: float = dino_anim_elapsed[i] + delta
		match st:
			ANIM_IDLE:
				if behavior == HOME_S_WALK:
					st = ANIM_WALK
					elapsed = 0.0
				elif behavior == HOME_S_ACTION:
					st = ANIM_TRANS_IN
					elapsed = 0.0
			ANIM_WALK:
				if behavior != HOME_S_WALK:
					st = ANIM_STOP
					elapsed = 0.0
			ANIM_STOP:
				if elapsed >= ANIM_STOP_TIME:
					elapsed = 0.0
					if behavior == HOME_S_ACTION:
						st = ANIM_TRANS_IN
					elif behavior == HOME_S_WALK:
						st = ANIM_WALK
					else:
						st = ANIM_IDLE
			ANIM_TRANS_IN:
				if behavior != HOME_S_ACTION:
					st = ANIM_TRANS_OUT
					elapsed = 0.0
				elif elapsed >= ANIM_TRANS_TIME:
					st = ANIM_ACTION
					elapsed = 0.0
			ANIM_ACTION:
				if behavior != HOME_S_ACTION:
					st = ANIM_TRANS_OUT
					elapsed = 0.0
			ANIM_TRANS_OUT:
				if behavior == HOME_S_ACTION:
					st = ANIM_TRANS_IN
					elapsed = 0.0
				elif elapsed >= ANIM_TRANS_TIME:
					st = ANIM_IDLE
					elapsed = 0.0
		dino_anim_state[i] = st
		dino_anim_elapsed[i] = elapsed

func _calm_walk_ease(p: float) -> float:
	var q: float = clampf(p,0.0,1.0)
	var z: float = 1.0 - WALK_RAMP
	if q < WALK_RAMP:
		var u: float = q / WALK_RAMP
		return (WALK_RAMP * (u*u*u - 0.5*u*u*u*u)) / z
	if q > 1.0 - WALK_RAMP:
		var v: float = (1.0 - q) / WALK_RAMP
		return 1.0 - (WALK_RAMP * (v*v*v - 0.5*v*v*v*v)) / z
	return (WALK_RAMP * 0.5 + (q - WALK_RAMP)) / z

func rebuild_texts() -> void:
	phrase_lines.clear()
	exchange_lines.clear()
	desc_lines.clear()
	chip_lines.clear()
	park_hint_text = Loc.t(PARK_HINT_TEXT)
	var text_width: int = int(BUBBLE.size.x) - BUBBLE_PAD*2
	for phrase: String in INTRO_PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for phrase: String in PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for phrase: String in LEONID_PHRASES:
		phrase_lines.append(wrap_words(Loc.t(phrase),text_width,17))
	for task: Dictionary in TASKS:
		var pair: Array = task.lines
		exchange_lines.append([wrap_words(Loc.t(pair[0]),text_width,17),wrap_words(Loc.t(pair[1]),text_width,17)])
		desc_lines.append(wrap_words(Loc.t(task.desc),600,23))
	for i: int in TASKS.size():
		chip_lines.append(Loc.tf("ДЕЛО #%d",[i+1]))
	exchange = PackedStringArray()
	exchange_left = 0.0
	speech_left = 0.0
	speech_timer = 0.0
	speech_index = -1

# Warm the pooled dust path (emit + live advance + visible redraw) once on activation so the
# native canvas bookkeeping is already allocated before any hot-loop budget starts. No mote or
# counter survives this warm-up: clear() empties the fixed pool and stats/marks are restored.
func _warm_dust_path() -> void:
	if dust_pool == null:
		return
	var saved_mark: int = dino_step_mark[0]
	var saved_species_events: int = dino_dust_events[0]
	var saved_events: int = dust_events
	dino_step_mark[0] = 0
	_emit_home_land_steps(0,100000.0)
	dust_pool.advance(0.0)
	dust_pool.clear()
	dino_step_mark[0] = saved_mark
	dino_dust_events[0] = saved_species_events
	dust_events = saved_events

func activate() -> void:
	visible = true
	set_process(true)
	# Monotonic device uptime preserves natural phase; nothing is written to the profile.
	clock = Time.get_ticks_msec() * 0.001
	if art == null:
		art = ResourceLoader.load(SCENE_PATH,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)
	_prepare_dino_mirrors()
	if dust_pool != null:
		# Warm the visible dust layer's redraw slot before any measured hot loop can emit dust.
		dust_pool.visible = true
		dust_pool.clear()
		dust_pool.queue_redraw()
		dust_warm_ticks = 0
	speech_left = 0.0
	exchange_left = 0.0
	speech_timer = 0.0
	speech_index = -1
	dino_action_target.fill(0.0)
	dino_dive.fill(0.0)
	dino_graze.fill(0.0)
	dino_alert.fill(0.0)
	dino_roar_elapsed.fill(-1.0)
	dino_phase.fill(HOME_BREATH)
	dino_step_phase.fill(0.0)
	_init_home_behavior()
	_reset_hub_swaps()
	_warm_dust_path()
	for i: int in 10:
		if dino_sprites.size() == 10:
			dino_sprites[i].visible = false
			dino_sprites[i].modulate = Color.WHITE
			dino_sprites[i].texture = null
	evaluate_dino_poses(0.0,true)
	hub_backdrop.queue_redraw()
	_sync_hub_sprites()
	queue_redraw()

func deactivate() -> void:
	set_process(false)
	visible = false
	art = null
	if dust_pool != null:
		dust_pool.clear()
		dust_pool.visible = false
	dino_mirrored_art.clear()
	action_mirrored_art.clear()
	frame_tex.clear()
	frame_tex_mirrored.clear()
	frame_ext_present.fill(0)
	for i: int in 10:
		dino_action_target[i] = 0.0
		dino_dive[i] = 0.0
		dino_graze[i] = 0.0
		dino_alert[i] = 0.0
		dino_roar_elapsed[i] = -1.0
		if dino_sprites.size() == 10:
			dino_sprites[i].visible = false
			dino_sprites[i].modulate = Color.WHITE
			dino_sprites[i].texture = null
	_reset_hub_swaps()
	if hub_backdrop != null:
		hub_backdrop.queue_redraw()
	dino_drawn_mask = 0
	dino_drawn_count = 0
	speech_left = 0.0
	exchange_left = 0.0
	speech_timer = 0.0
	speech_index = -1

func season_color() -> Color:
	if save==null:
		return Mission.TINT[0]
	return Mission.TINT[clampi(floori(save.data.unlocked_stage/6.0),0,4)]

func next_task() -> int:
	if save==null:
		return -1
	var limit: int = mini(SaveManager.BASE_TASKS,save.base_tasks_unlocked())
	for i: int in limit:
		if not (int(save.data.base_tasks_mask)&(1<<i)):
			return i
	return -1

func unlocked_tasks() -> int:
	return save.base_tasks_unlocked() if save!=null else 0

func rescued_dinos() -> int:
	if save==null:
		return 0
	var total := 0
	for i: int in 10:
		if int(save.data.rescued_mask)&(1<<i):
			total += 1
	return total

func leonid_visible() -> bool:
	return save!=null and int(save.data.stage_stars[29])>0

func marker_rect(i: int) -> Rect2:
	var p: Vector2 = TASKS[i].point
	var box := Rect2(p-CHIP*0.5,CHIP)
	box.position.x = clampf(box.position.x,4.0,1280.0-CHIP.x-4.0)
	box.position.y = clampf(box.position.y,4.0,600.0-CHIP.y)
	for zone: Rect2 in UI_ZONES:
		if not box.intersects(zone):
			continue
		if zone.get_center().x<p.x:
			box.position.x = zone.end.x+4.0
		else:
			box.position.x = zone.position.x-CHIP.x-4.0
		box.position.x = clampf(box.position.x,4.0,1280.0-CHIP.x-4.0)
	return box

func task_hit(p: Vector2) -> bool:
	var i := next_task()
	if i<0:
		return false
	return marker_rect(i).grow(6.0).has_point(p)

func table_hit(p: Vector2) -> bool:
	return TABLE.has_point(p)

# v2.9.2: tapping the enclosure (or its compact PARK hint) opens Screen.PARK. Fixed dashboard,
# DINO-BASE control and the currently active ДЕЛО #N chip are carved out and never intercepted.
func park_hit(p: Vector2) -> bool:
	if not DINO_PARK.has_point(p) or TOP_GUARD.has_point(p) or BASE_BUTTON_GUARD.has_point(p):
		return false
	var task: int = next_task()
	if task >= 0 and marker_rect(task).grow(6.0).has_point(p):
		return false
	return true

func task_done(i: int) -> bool:
	return save!=null and i>=0 and i<SaveManager.BASE_TASKS and (int(save.data.base_tasks_mask)&(1<<i))!=0

func completed_tasks() -> int:
	if save==null:
		return 0
	var mask: int = int(save.data.base_tasks_mask)
	var total := 0
	for i: int in SaveManager.BASE_TASKS:
		if mask&(1<<i):
			total += 1
	return total

func medal_count() -> int:
	if save==null:
		return 0
	var mask: int = int(save.data.medals_mask)
	var total := 0
	for i: int in 12:
		if mask&(1<<i):
			total += 1
	return total

func later_phrases_visible() -> bool:
	return save!=null and (int(save.data.stats.bosses_defeated)>0 or save.stars()>=6)

func phrase_pool_size() -> int:
	var pool: int = INTRO_PHRASES.size()
	if later_phrases_visible():
		pool += PHRASES.size()
	if leonid_visible():
		pool += LEONID_PHRASES.size()
	return pool

func phrase_at(index: int) -> PackedStringArray:
	var cursor: int = clampi(index,0,maxi(0,phrase_pool_size()-1))
	if cursor < INTRO_PHRASES.size():
		return phrase_lines[cursor]
	cursor -= INTRO_PHRASES.size()
	if later_phrases_visible():
		if cursor < PHRASES.size():
			return phrase_lines[INTRO_PHRASES.size()+cursor]
		cursor -= PHRASES.size()
	var leonid_start: int = INTRO_PHRASES.size()+PHRASES.size()
	return phrase_lines[leonid_start+clampi(cursor,0,LEONID_PHRASES.size()-1)]

func bubble_clear(box: Rect2) -> bool:
	if box.intersects(OVEN) or box.intersects(GARDEN) or box.intersects(TABLE):
		return false
	for zone: Rect2 in UI_ZONES:
		if box.intersects(zone):
			return false
	var task := next_task()
	if task>=0 and box.intersects(marker_rect(task).grow(6.0)):
		return false
	return true

func bubble_rect() -> Rect2:
	if bubble_clear(BUBBLE):
		return BUBBLE
	# An active task chip can reach the table plate: slide it up, then up-left,
	# keeping it clear of CAMPAIGN, FREE, OVEN, TABLE, TOP and the footer row.
	for y: float in [BUBBLE.position.y-236.0,198.0]:
		for x: float in [BUBBLE.position.x,BUBBLE.position.x-202.0]:
			var box := Rect2(Vector2(x,y),BUBBLE.size)
			if bubble_clear(box):
				return box
	return BUBBLE

func speak() -> void:
	var pool: int = phrase_pool_size()
	if pool<=0:
		return
	exchange_left = 0.0
	speech_index = (speech_index+1)%pool
	speech_left = SPEECH_TIME
	speech_timer = 0.0

func show_exchange(a: String, b: String) -> void:
	exchange = PackedStringArray([Loc.t(a),Loc.t(b)])
	exchange_left = 5.2
	speech_left = 0.0
	speech_timer = 0.0

func complete_task(i: int) -> bool:
	if save==null or i<0 or i>=SaveManager.BASE_TASKS or i>=save.base_tasks_unlocked():
		return false
	if int(save.data.base_tasks_mask)&(1<<i):
		return false
	save.data.base_tasks_mask |= 1<<i
	save.data.coins += 40
	save.award_xp(40)
	if (i+1)%5==0:
		save.data.free_chests += 1
	save.save()
	var pair: Array = TASKS[i].lines
	show_exchange(pair[0],pair[1])
	spark_left = 0.7
	spark_at = TASKS[i].point
	return true

# Deterministic allocation-free evaluation from the one clock float. All buffers preallocated.
func evaluate_dino_poses(delta: float = 0.0, snap: bool = false) -> void:
	if delta > 0.0 and not snap and save != null:
		for k: int in 8:
			_advance_home_land_one(LAND_IDS[k],delta)
		_home_dispatch_walk()
	if save != null:
		_advance_hub_swaps(delta,snap)
	for i: int in 10:
		var kind: int = DINO_KINDS[i]
		if kind == 0:
			_evaluate_land_pose(i)
		elif kind == 1:
			_evaluate_mosa_pose(i)
		else:
			_evaluate_ptera_pose(i)
	_sort_land_dinos()

# ------------------------------- v2.9.6 autonomous home lawns --------------------------------
# Each of the eight land species runs its own calm LCG state machine on verified dry lawns.
func _rng_next(i: int) -> int:
	var v: int = (dino_rng[i] * 1664525 + 1013904223) & 0x7fffffff
	dino_rng[i] = v
	return v

func _rng_unit(i: int) -> float:
	return float(_rng_next(i)) / 2147483647.0

func _rng_range(i: int, lo: float, hi: float) -> float:
	return lo + (hi - lo) * _rng_unit(i)

# Strict point-in-polygon: boundary points are rejected. Works for the typed manual lawn arrays.
func _home_point_in_poly(x: float, y: float, poly: Array) -> bool:
	var inside: bool = false
	var n: int = poly.size()
	var j: int = n - 1
	for k: int in n:
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[j]
		var cross: float = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
		if absf(cross) <= 1e-7 and x >= minf(a.x,b.x) - 1e-7 and x <= maxf(a.x,b.x) + 1e-7 and y >= minf(a.y,b.y) - 1e-7 and y <= maxf(a.y,b.y) + 1e-7:
			return false
		if (a.y > y) != (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = k
	return inside

func _home_in_lawn(i: int, x: float, y: float) -> bool:
	if (HOME_RIGHT_MASK & (1 << i)) != 0:
		return _home_point_in_poly(x,y,HOME_LAWN_RIGHT)
	return _home_point_in_poly(x,y,HOME_LAWN_LEFT)

func _home_in_forbid(x: float, y: float) -> bool:
	return x >= HOME_BRIDGE_FORBID.position.x and x <= HOME_BRIDGE_FORBID.end.x and y >= HOME_BRIDGE_FORBID.position.y and y <= HOME_BRIDGE_FORBID.end.y

# True iff strictly inside the species' manual lawn polygon AND outside HOME_BRIDGE_FORBID.
# No decoded ground bitsets: this is the only runtime foothold predicate for starts/goals/routes.
func _home_anchor_active(i: int, x: float, y: float) -> bool:
	return _home_in_lawn(i,x,y) and not _home_in_forbid(x,y)

# Every 2 px chord sample (endpoints included) must be strictly inside the species polygon and
# outside the bridge ban. Pure geometry; anti-collision is checked separately below.
func _home_path_on_lawn(i: int, sx: float, sy: float, tx: float, ty: float) -> bool:
	var dx: float = tx - sx
	var dy: float = ty - sy
	var dist: float = sqrt(dx * dx + dy * dy)
	var steps: int = maxi(1,ceili(dist / 2.0))
	for k: int in range(0,steps + 1):
		var q: float = float(k) / float(steps)
		if not _home_anchor_active(i,sx + dx * q,sy + dy * q):
			return false
	return true

func _home_pair_safe(dx: float, dy: float) -> bool:
	var ax: float = absf(dx)
	var ay: float = absf(dy)
	if ay < HOME_KEEP_DY:
		return ax >= HOME_KEEP_DX
	return dx * dx + dy * dy >= HOME_KEEP_DIST * HOME_KEEP_DIST

func _home_clear_of_others(i: int, x: float, y: float) -> bool:
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j == i or (int(save.data.rescued_mask) & (1 << j)) == 0:
			continue
		if not _home_pair_safe(x - dino_anchor_x[j],y - dino_anchor_y[j]):
			return false
		if not _home_pair_safe(x - dino_target_x[j],y - dino_target_y[j]):
			return false
	return true

func _home_guard_pair(dx: float, dy: float) -> bool:
	# Inflated by 1.5 px to cover <=1 px chord sampling error for two simultaneous walkers.
	var ax: float = absf(dx)
	var ay: float = absf(dy)
	if ax >= HOME_KEEP_DX + 1.5:
		return true
	return ay >= HOME_KEEP_DY + 1.5 and dx * dx + dy * dy >= (HOME_KEEP_DIST + 1.5) * (HOME_KEEP_DIST + 1.5)

func _home_guard_moving(i: int, sx: float, sy: float, tx: float, ty: float) -> bool:
	# Swept-lane reservation against every already-moving neighbour's remaining chord, sampled
	# every 2 px. Inflated by 1.5 px to cover sampling error. Frame positions obey exact contract.
	var ndx: float = tx - sx
	var ndy: float = ty - sy
	var nsteps: int = maxi(1,ceili(sqrt(ndx * ndx + ndy * ndy) / 2.0))
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j == i or (int(save.data.rescued_mask) & (1 << j)) == 0 or dino_state[j] != HOME_S_WALK:
			continue
		var jx: float = dino_target_x[j] - dino_anchor_x[j]
		var jy: float = dino_target_y[j] - dino_anchor_y[j]
		var jsteps: int = maxi(1,ceili(sqrt(jx * jx + jy * jy) / 2.0))
		for a: int in range(0,nsteps + 1):
			var nq: float = float(a) / float(nsteps)
			var px: float = sx + ndx * nq
			var py: float = sy + ndy * nq
			for b: int in range(0,jsteps + 1):
				var jq: float = float(b) / float(jsteps)
				if not _home_guard_pair(px - (dino_anchor_x[j] + jx * jq),py - (dino_anchor_y[j] + jy * jq)):
					return false
	return true

func _home_path_clear(i: int, sx: float, sy: float, tx: float, ty: float) -> bool:
	# Every 2 px chord sample (endpoints included): manual polygon + bridge ban through
	# _home_path_on_lawn, stationary anchors/goals of every neighbour, and swept-lane guard.
	var dx: float = tx - sx
	var dy: float = ty - sy
	var dist: float = sqrt(dx * dx + dy * dy)
	var steps: int = maxi(1,ceili(dist / 2.0))
	for k: int in range(0,steps + 1):
		var q: float = float(k) / float(steps)
		var px: float = sx + dx * q
		var py: float = sy + dy * q
		if not _home_anchor_active(i,px,py):
			return false
		if not _home_clear_of_others(i,px,py):
			return false
	return _home_guard_moving(i,sx,sy,tx,ty)

# Same calm ease plus gait-locked forward impulse as Park (zero allocations).
func _home_walk_q(i: int, local_time: float, duration: float) -> float:
	var p: float = clampf(local_time / maxf(duration,0.001),0.0,1.0)
	var base: float = _calm_walk_ease(p)
	var env: float = sin(PI * p)
	var gait: float = sin(2.0 * TAU * DINO_STEP_HZ[i] * local_time)
	return clampf(base - STEP_IMPULSE_K * env * env * gait,0.0,1.0)

func _emit_home_land_steps(i: int, local_time: float) -> void:
	if dust_pool == null:
		return
	var marks: int = int(floor(local_time * DINO_STEP_HZ[i] * 2.0 + 0.000001))
	var old: int = dino_step_mark[i]
	if marks <= old:
		return
	if marks - old > 4:
		old = marks - 1
	while old < marks:
		old += 1
		dust_pool.emit_step(dino_anchor_x[i],dino_anchor_y[i],dino_facing[i],i,1 if (old & 1) == 1 else -1)
		dino_dust_events[i] += 1
		dust_events += 1
	dino_step_mark[i] = marks

func _home_begin_walk(i: int, initial_fraction: float = 0.0) -> bool:
	# Short gentle dashes 22..44 px. First pass samples only shallow angles |dy| <= 0.45|dx|;
	# any-direction pass is tried only if no shallow legal target was found. Every accepted route
	# has a strict interior target, 2 px geometric corridor, neighbour clearance and swept guard.
	var ax: float = dino_anchor_x[i]
	var ay: float = dino_anchor_y[i]
	for pass_index: int in 2:
		var flat_only: bool = pass_index == 0
		var tries: int = HOME_TARGET_FLAT_TRIES if flat_only else HOME_TARGET_ANY_TRIES
		for attempt: int in tries:
			var dist: float = _rng_range(i,HOME_WALK_MIN,HOME_WALK_MAX)
			var angle: float = 0.0
			if flat_only:
				angle = _rng_range(i,-HOME_FLAT_ANGLE,HOME_FLAT_ANGLE)
				if (_rng_next(i) & 1) != 0:
					angle += PI
			else:
				angle = _rng_range(i,-PI,PI)
			var tx: float = ax + cos(angle) * dist
			var ty: float = ay + sin(angle) * dist
			if not _home_anchor_active(i,tx,ty):
				continue
			var dx: float = tx - ax
			var dy: float = ty - ay
			var length: float = sqrt(dx * dx + dy * dy)
			if length < HOME_WALK_MIN - 0.0001 or length > HOME_WALK_MAX + 0.0001:
				continue
			if flat_only and absf(dy) > 0.45 * absf(dx) + 0.000001:
				continue
			if not _home_clear_of_others(i,tx,ty):
				continue
			if not _home_path_clear(i,ax,ay,tx,ty):
				continue
			dino_state[i] = HOME_S_WALK
			dino_pending[i] = 0
			dino_start_x[i] = ax
			dino_start_y[i] = ay
			dino_target_x[i] = tx
			dino_target_y[i] = ty
			dino_action_kind[i] = 0
			var duration: float = length / HOME_SPEED[i]
			dino_state_len[i] = duration
			var frac: float = initial_fraction if initial_fraction > 0.0 else 1.0
			dino_timer[i] = duration * frac
			var local_time: float = duration * (1.0 - frac)
			dino_step_mark[i] = int(floor(local_time * DINO_STEP_HZ[i] * 2.0 + 0.000001))
			if absf(dx) > 0.01:
				dino_facing[i] = 1 if dx > 0.0 else -1
			if initial_fraction > 0.0:
				var q: float = _home_walk_q(i,local_time,duration)
				dino_anchor_x[i] = ax + dx * q
				dino_anchor_y[i] = ay + dy * q
			routes_chosen += 1
			if absf(dy) <= 0.45 * absf(dx) + 0.000001:
				flat_routes_chosen += 1
			return true
	return false

func _home_action_duration(i: int) -> float:
	if i >= 5:
		return _rng_range(i,HOME_GRAZE_MIN_TIME,HOME_GRAZE_MAX_TIME)
	return _rng_range(i,HOME_ROAR_MIN_TIME,HOME_ROAR_MAX_TIME)

func _home_other_grazers(i: int) -> int:
	var n: int = 0
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j != i and dino_state[j] == HOME_S_ACTION and dino_action_kind[j] == ACT_GRAZE:
			n += 1
	return n

func _home_enter_action(i: int, initial_fraction: float = 1.0) -> bool:
	if i >= 5 and _home_other_grazers(i) >= HOME_MAX_GRAZERS:
		return false
	dino_state[i] = HOME_S_ACTION
	dino_pending[i] = 0
	dino_action_kind[i] = ACT_GRAZE if i >= 5 else ACT_ROAR
	var duration: float = _home_action_duration(i)
	dino_state_len[i] = duration
	dino_timer[i] = duration * initial_fraction
	dino_target_x[i] = dino_anchor_x[i]
	dino_target_y[i] = dino_anchor_y[i]
	return true

func _home_idle_expired(i: int) -> void:
	var roll: int = _rng_next(i) % 1000
	if roll < HOME_WALK_CHANCE:
		dino_pending[i] = 1
		return
	if roll < HOME_ACTION_CHANCE:
		if _home_enter_action(i):
			return
	dino_facing[i] = -dino_facing[i]
	dino_timer[i] = _rng_range(i,HOME_TURN_IDLE_MIN,HOME_TURN_IDLE_MAX)

func _advance_home_land_one(i: int, delta: float) -> void:
	if (int(save.data.rescued_mask) & (1 << i)) == 0:
		return
	if dino_state[i] == HOME_S_IDLE:
		dino_timer[i] -= delta
		if dino_timer[i] <= 0.0:
			dino_timer[i] = 0.0
			if dino_pending[i] == 0:
				_home_idle_expired(i)
	elif dino_state[i] == HOME_S_WALK:
		dino_timer[i] -= delta
		var local_time: float = dino_state_len[i] - maxf(dino_timer[i],0.0)
		_emit_home_land_steps(i,local_time)
		if dino_timer[i] <= 0.0:
			dino_anchor_x[i] = dino_target_x[i]
			dino_anchor_y[i] = dino_target_y[i]
			dino_state[i] = HOME_S_IDLE
			dino_state_len[i] = 0.0
			dino_action_kind[i] = 0
			dino_timer[i] = _rng_range(i,HOME_AFTER_WALK_IDLE_MIN,HOME_AFTER_WALK_IDLE_MAX)
		else:
			var q: float = _home_walk_q(i,local_time,dino_state_len[i])
			dino_anchor_x[i] = lerpf(dino_start_x[i],dino_target_x[i],q)
			dino_anchor_y[i] = lerpf(dino_start_y[i],dino_target_y[i],q)
	else:
		dino_timer[i] -= delta
		if dino_timer[i] <= 0.0:
			dino_state[i] = HOME_S_IDLE
			dino_state_len[i] = 0.0
			dino_action_kind[i] = 0
			dino_timer[i] = _rng_range(i,HOME_AFTER_ACTION_IDLE_MIN,HOME_AFTER_ACTION_IDLE_MAX)
			dino_target_x[i] = dino_anchor_x[i]
			dino_target_y[i] = dino_anchor_y[i]

func _home_dispatch_walk() -> void:
	var moving: int = 0
	for k: int in 8:
		var i: int = LAND_IDS[k]
		if (int(save.data.rescued_mask) & (1 << i)) != 0 and dino_state[i] == HOME_S_WALK:
			moving += 1
	if moving >= HOME_MAX_WALKERS:
		return
	# Up to two independent walkers. Admission rotates across pending species. A failed draw is
	# cleared with a calm retry pause rather than resampling 288 targets on every single frame.
	for s_index: int in 8:
		if moving >= HOME_MAX_WALKERS:
			return
		var k: int = (walk_cursor + s_index) % 8
		var i: int = LAND_IDS[k]
		if dino_pending[i] != 0 and dino_state[i] == HOME_S_IDLE:
			if _home_begin_walk(i):
				walk_cursor = (k + 1) % 8
				moving += 1
			else:
				dino_pending[i] = 0
				dino_facing[i] = -dino_facing[i]
				dino_timer[i] = _rng_range(i,HOME_RETRY_IDLE_MIN,HOME_RETRY_IDLE_MAX)

func _init_home_behavior() -> void:
	var base: int = behavior_seed_override if behavior_seed_override >= 0 else int(Time.get_ticks_msec())
	for i: int in DINO_COUNT:
		var seed_value: int = ((base & 0x7fffffff) + (i + 1) * 0x9E3779B9) & 0x7fffffff
		dino_rng[i] = seed_value if seed_value != 0 else 0x296a
		dino_state[i] = HOME_S_IDLE
		dino_action_kind[i] = 0
		dino_pending[i] = 0
		dino_anchor_x[i] = HOME_START_X[i]
		dino_anchor_y[i] = HOME_START_Y[i]
		dino_start_x[i] = dino_anchor_x[i]
		dino_start_y[i] = dino_anchor_y[i]
		dino_target_x[i] = dino_anchor_x[i]
		dino_target_y[i] = dino_anchor_y[i]
		dino_timer[i] = 0.0
		dino_state_len[i] = 0.0
		dino_step_mark[i] = 0
		dino_dust_events[i] = 0
	dust_events = 0
	routes_chosen = 0
	flat_routes_chosen = 0
	walk_cursor = 0
	var walker_slot: int = posmod(base,8)
	for k: int in 8:
		var i: int = LAND_IDS[k]
		var rel: int = posmod(k - walker_slot,8)
		dino_facing[i] = 1 if (_rng_next(i) & 1) == 0 else -1
		if rel == 0:
			var fraction: float = _rng_range(i,0.25,0.88)
			if not _home_begin_walk(i,fraction):
				dino_timer[i] = _rng_range(i,HOME_INITIAL_IDLE_MIN,HOME_INITIAL_IDLE_MAX)
		elif rel == 2 or rel == 4 or rel == 6:
			var action_fraction: float = _rng_range(i,0.25,0.90)
			if not _home_enter_action(i,action_fraction):
				dino_timer[i] = _rng_range(i,HOME_INITIAL_IDLE_MIN,HOME_INITIAL_IDLE_MAX)
		else:
			dino_timer[i] = _rng_range(i,HOME_INITIAL_IDLE_MIN,HOME_INITIAL_IDLE_MAX)

func _evaluate_land_pose(i: int) -> void:
	var anchor_x: float = dino_anchor_x[i]
	var anchor_y: float = dino_anchor_y[i]
	var facing: int = dino_facing[i]
	var side: float = DINO_SIDES[i]
	var base_scale: float = side / 256.0 * HOME_ART_SCALE
	var breath: float = sin(TAU * clock / DINO_BREATH_PERIOD[i] + float(i) * 0.61)
	var breath_y: float = 1.0 + BREATH_NORM * breath
	var anim_state: int = dino_anim_state[i]
	var anim_elapsed: float = dino_anim_elapsed[i]
	var step_phase: float = 0.0
	var weight: float = 0.0
	var bob: float = 0.0
	var angle: float = 0.0
	var walk_comp: float = 0.0
	if dino_state[i] == HOME_S_WALK:
		var local_time: float = dino_state_len[i] - dino_timer[i]
		var p: float = clampf(local_time / maxf(dino_state_len[i],0.001),0.0,1.0)
		step_phase = TAU * DINO_STEP_HZ[i] * local_time
		weight = smoothstep(0.0,WALK_RAMP,p) * (1.0 - smoothstep(1.0 - WALK_RAMP,1.0,p))
		if anim_state == ANIM_WALK:
			var hop: float = absf(sin(step_phase))
			bob = -hop * HOME_BOUNCE_PX[i] * weight
			angle = sin(step_phase) * HOME_ROLL_RAD[i] * weight
			walk_comp = weight * (1.0 - smoothstep(0.0,1.0,hop))
	var phase_code: int = HOME_WALK if (dino_state[i] == HOME_S_WALK and anim_state == ANIM_WALK) else HOME_BREATH
	var action_target: float = 0.0
	var graze: float = 0.0
	var alert: float = 0.0
	var roar_elapsed: float = -1.0
	var action_comp: float = 0.0
	var frame: int = F_IDLE
	match anim_state:
		ANIM_WALK:
			frame = F_WALK1 if (int(floor(step_phase / PI)) & 1) == 0 else F_WALK2
		ANIM_STOP:
			frame = F_STOP
		ANIM_TRANS_IN:
			frame = F_TRANS_IN
			if (frame_ext_present[i] & (1 << F_TRANS_IN)) != 0:
				action_comp = sin(PI * clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0)) * 0.5
			else:
				action_comp = smoothstep(0.0,1.0,clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0))
		ANIM_ACTION:
			frame = F_ACTION
			action_target = 1.0
			if dino_action_kind[i] == ACT_GRAZE:
				var gp: float = clampf((dino_state_len[i] - dino_timer[i]) / maxf(dino_state_len[i],0.001),0.0,1.0)
				graze = smoothstep(0.0,0.20,gp) * (1.0 - smoothstep(0.80,1.0,gp))
				angle += float(facing) * GRAZE_NOD_RAD * graze * sin(TAU * float(HOME_CHEWS[i]) * gp)
				phase_code = HOME_GRAZE
			else:
				roar_elapsed = dino_state_len[i] - dino_timer[i]
				var rp: float = clampf(roar_elapsed / maxf(dino_state_len[i],0.001),0.0,1.0)
				alert = smoothstep(0.0,0.12,rp) * (1.0 - smoothstep(0.82,1.0,rp))
				angle += -float(facing) * HOME_ROAR_RAD * alert
				phase_code = HOME_ROAR
			action_comp = 1.0 - smoothstep(0.0,1.0,clampf(anim_elapsed / ANIM_ACTION_RECOVER,0.0,1.0))
		ANIM_TRANS_OUT:
			action_target = 1.0
			if (frame_ext_present[i] & (1 << F_TRANS_OUT)) != 0:
				frame = F_TRANS_OUT
				action_comp = sin(PI * clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0)) * 0.5
			else:
				var half: float = ANIM_TRANS_TIME * 0.5
				if anim_elapsed < half:
					frame = F_ACTION
					action_comp = clampf(anim_elapsed / half,0.0,1.0)
				else:
					frame = F_IDLE
					action_comp = 1.0 - clampf((anim_elapsed - half) / half,0.0,1.0)
		_:
			frame = F_IDLE
	dino_x[i] = anchor_x
	dino_y[i] = anchor_y
	dino_bob[i] = bob
	dino_angle[i] = angle
	dino_scale_x[i] = base_scale
	dino_scale_y[i] = base_scale * breath_y
	dino_breath_y[i] = breath_y
	dino_walk_weight[i] = weight
	dino_width_factor[i] = 1.0
	dino_facing[i] = facing
	dino_mirror[i] = 0 if facing == DINO_NATIVE_FACING[i] else 1
	dino_graze[i] = graze
	dino_alert[i] = alert
	dino_roar_elapsed[i] = roar_elapsed if alert > 0.0001 else -1.0
	dino_dive[i] = 0.0
	dino_phase[i] = phase_code
	dino_step_phase[i] = step_phase
	dino_action_target[i] = action_target
	dino_frame[i] = frame
	var comp: float = maxf(walk_comp,action_comp)
	dino_squash_y[i] = 1.0 - (1.0 - SQUASH_LOW) * comp
	dino_squash_x[i] = 1.0 + (SQUASH_HIGH - 1.0) * comp

# Home Mosasaurus: tiny calm 8 px crossing inside the mini pond, with one short breach ACTION.
func _evaluate_mosa_pose(i: int) -> void:
	var period: float = HOME_MOSA_PERIOD
	var t: float = fposmod(clock + HOME_MOSA_PHASE,period)
	var x: float = HOME_MOSA_X0
	var facing: int = 1
	var action_target: float = 0.0
	var lift: float = 0.0
	var anim_state: int = M_SURFACE
	var frame: int = F_IDLE if (int(floor(clock / HOME_MOSA_SWIM_HALF)) & 1) == 0 else F_SWIM
	if t < 3.5:
		x = HOME_MOSA_X0
		facing = 1
	elif t < 4.5:
		var q: float = (t - 3.5)
		x = lerpf(HOME_MOSA_X0,HOME_MOSA_X1,smoothstep(0.0,1.0,q))
		facing = 1
		frame = F_SWIM
	elif t < 7.5:
		x = HOME_MOSA_X1
		facing = 1
		if t >= HOME_MOSA_LEAP_START and t < HOME_MOSA_LEAP_START + HOME_MOSA_LEAP_TIME:
			var q: float = (t - HOME_MOSA_LEAP_START) / HOME_MOSA_LEAP_TIME
			action_target = 1.0
			lift = HOME_MOSA_LEAP_PX * sin(PI * q)
			if q < HOME_MOSA_BREACH_END:
				anim_state = M_BREACH
				frame = F_BREACH
			elif q < HOME_MOSA_PEAK_END:
				anim_state = M_PEAK
				frame = F_PEAK
			else:
				anim_state = M_SPLASH_DIVE
				frame = F_SPLASH_DIVE
	elif t < 8.5:
		var q: float = (t - 7.5)
		x = lerpf(HOME_MOSA_X1,HOME_MOSA_X0,smoothstep(0.0,1.0,q))
		facing = -1
		frame = F_SWIM
	else:
		x = HOME_MOSA_X0
		facing = -1
	var bob: float = HOME_MOSA_BOB_PX * sin(clock * 1.7)
	var base_scale: float = DINO_SIDES[i] / 256.0 * HOME_ART_SCALE
	dino_x[i] = x
	dino_y[i] = HOME_MOSA_Y + bob - lift
	dino_anchor_x[i] = x
	dino_anchor_y[i] = HOME_MOSA_Y + bob - lift
	dino_bob[i] = 0.0
	dino_angle[i] = 0.0
	dino_scale_x[i] = base_scale
	dino_scale_y[i] = base_scale
	dino_breath_y[i] = 1.0
	dino_facing[i] = facing
	dino_mirror[i] = 0 if facing == DINO_NATIVE_FACING[i] else 1
	dino_walk_weight[i] = 0.25 if (t >= 3.5 and t < 4.5) or (t >= 7.5 and t < 8.5) else 0.0
	dino_width_factor[i] = 1.0
	dino_graze[i] = 0.0
	dino_alert[i] = 0.0
	dino_roar_elapsed[i] = -1.0
	dino_dive[i] = 0.0
	dino_phase[i] = anim_state
	dino_anim_state[i] = anim_state
	dino_anim_elapsed[i] = 0.0
	dino_frame[i] = frame
	dino_step_phase[i] = 0.0
	dino_action_target[i] = action_target
	dino_squash_x[i] = 1.0
	dino_squash_y[i] = 1.0

# Home Pteranodon: serene compact 12 px sky hover over the right terrace. No ACTION in flight.
func _evaluate_ptera_pose(i: int) -> void:
	var u: float = fposmod(clock / HOME_PTERA_PERIOD + HOME_PTERA_PHASE,1.0)
	var x: float = HOME_PTERA_CX + HOME_PTERA_AX * sin(TAU * u)
	var y: float = HOME_PTERA_CY + HOME_PTERA_AY * sin(2.0 * TAU * u)
	var flap_s: float = sin(clock * HOME_PTERA_FLAP_RATE)
	var factor_y: float = HOME_PTERA_FLAP_LOW + HOME_PTERA_FLAP_SPAN * (0.5 + 0.5 * flap_s)
	var base_scale: float = DINO_SIDES[i] / 256.0 * HOME_ART_SCALE
	var facing: int = 1 if cos(TAU * u) >= 0.0 else -1
	dino_x[i] = x
	dino_y[i] = y
	dino_anchor_x[i] = x
	dino_anchor_y[i] = y
	dino_bob[i] = 0.0
	dino_angle[i] = HOME_PTERA_BANK_RAD * sin(TAU * u)
	dino_scale_x[i] = base_scale
	dino_scale_y[i] = base_scale * factor_y
	dino_breath_y[i] = factor_y
	dino_walk_weight[i] = 0.35
	dino_width_factor[i] = 1.0
	dino_facing[i] = facing
	dino_mirror[i] = 0 if facing == DINO_NATIVE_FACING[i] else 1
	dino_graze[i] = 0.0
	dino_alert[i] = 0.0
	dino_roar_elapsed[i] = -1.0
	dino_dive[i] = 0.0
	dino_phase[i] = P_CRUISE
	dino_anim_state[i] = P_CRUISE
	dino_anim_elapsed[i] = 0.0
	dino_frame[i] = F_FLIGHT_UP if flap_s >= 0.0 else F_FLIGHT_DOWN
	dino_step_phase[i] = 0.0
	dino_action_target[i] = 0.0
	dino_squash_x[i] = 1.0
	dino_squash_y[i] = 1.0

# Painter's order for the eight land species: ascending planted-feet Y. Fixed ten-slot
# PackedInt32Array plus in-place insertion sort. No Array.sort/range/lambda allocations.
func _sort_land_dinos() -> void:
	dino_order[0] = 0
	dino_order[1] = 1
	dino_order[2] = 4
	dino_order[3] = 5
	dino_order[4] = 6
	dino_order[5] = 7
	dino_order[6] = 8
	dino_order[7] = 9
	dino_order[8] = -1
	dino_order[9] = -1
	for k: int in range(1, 8):
		var key: int = dino_order[k]
		var j: int = k - 1
		while j >= 0 and dino_y[dino_order[j]] > dino_y[key]:
			dino_order[j + 1] = dino_order[j]
			j -= 1
		dino_order[j + 1] = key

func _process(dt: float) -> void:
	if not visible:
		return
	clock += dt
	if spark_left>0:
		spark_left = maxf(0.0,spark_left-dt)
	if speech_left>0:
		speech_left = maxf(0.0,speech_left-dt)
	if exchange_left>0:
		exchange_left = maxf(0.0,exchange_left-dt)
	if dust_pool != null:
		dust_pool.advance(dt)
		# Keep the fixed-pool dust layer in the redraw set during the first three seconds of a
		# visit, even before its first paw contact, so its native canvas bookkeeping is warmed
		# before any steady-state allocation budget begins. Afterwards only live dust redraws.
		dust_warm_ticks += 1
		if dust_warm_ticks <= DUST_REDRAW_WARM_TICKS:
			dust_pool.queue_redraw()
	evaluate_dino_poses(dt)
	if hub_backdrop != null:
		hub_backdrop.queue_redraw()
	# Speech appears only from a table tap or a completed reconstruction task.
	queue_redraw()

func draw_center(tex: Texture2D, pos: Vector2, angle: float, width: float, color: Color) -> void:
	var h: float = width*tex.get_height()/tex.get_width()
	draw_set_transform(pos,angle,Vector2.ONE)
	draw_texture_rect(tex,Rect2(-width*0.5,-h*0.5,width,h),false,color)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_text_center(text: String, x: float, y: float, w: float, px: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var size: int = mini(px,floori(px*w/maxf(width,1)))
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER,w,size,color)

func bubble(lines: PackedStringArray, accent: Color, alpha: float) -> void:
	var box := bubble_rect()
	bubble_style.bg_color = Color(0.027,0.047,0.11,0.93*alpha)
	bubble_style.border_color = Color(accent,alpha)
	var tail_color := Color(0.027,0.047,0.11,0.93*alpha)
	if box.position==BUBBLE.position:
		draw_colored_polygon(bubble_tail,tail_color)
	else:
		draw_set_transform(box.position-BUBBLE.position,0,Vector2.ONE)
		draw_colored_polygon(bubble_tail,tail_color)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_style_box(bubble_style,box)
	var font: Font = ThemeDB.fallback_font
	var total_h: float = lines.size()*22.0
	var y: float = box.position.y+(box.size.y-total_h)*0.5+16.0
	for row: String in lines:
		draw_string(font,Vector2(box.position.x+BUBBLE_PAD,y),row,HORIZONTAL_ALIGNMENT_LEFT,box.size.x-BUBBLE_PAD*2,17,Color(0.965,0.984,1.0,alpha))
		y += 22.0

func key_icon(center: Vector2, s: float, color: Color) -> void:
	var ring := center+Vector2(-s*0.30,0)
	draw_arc(ring,s*0.34,0,TAU,16,color,s*0.19,true)
	draw_line(ring+Vector2(s*0.34,0),center+Vector2(s*0.5,0),color,s*0.19,true)
	draw_line(center+Vector2(s*0.34,0),center+Vector2(s*0.34,s*0.30),color,s*0.19,true)
	draw_line(center+Vector2(s*0.16,0),center+Vector2(s*0.16,s*0.24),color,s*0.19,true)

# v2.9.3: creatures live in a persistent Sprite2D pool at negative Z above HubBackdrop. This
# parent list carries ripples, oven/portal ambience, speech, chips and the clean PARK plaque.
func _draw_water_ripples(center_x: float, center_y: float) -> void:
	for ring: int in MOSA_RIPPLES:
		var age: float = fposmod(clock * MOSA_RIPPLE_RATE + float(ring) / 3.0, 1.0)
		var radius: float = 10.0 + 24.0 * age
		var alpha: float = (1.0 - age) * (0.46 + 0.12 * sin(clock * 2.3 + float(ring) * 1.7))
		alpha *= 0.76 + 0.42 * dino_dive[2]
		draw_set_transform(Vector2(center_x,center_y + 6.0),0.0,Vector2(1.0,0.24))
		draw_arc(Vector2.ZERO,radius,0.0,TAU,40,Color(0.76,0.98,1.0,alpha),2.2,true)

func _draw_mosa_bubbles(center_x: float, center_y: float, depth: float) -> void:
	# Five small translucent bubbles drift up while Mosasaurus dips beneath the waterline.
	for j: int in MOSA_BUBBLES:
		var rise: float = fposmod(clock * 0.64 + float(j) * 0.191,1.0)
		var bx: float = center_x + (float(j) - 2.0) * 3.1 + sin(clock * 1.8 + float(j) * 1.7) * 1.8
		var by: float = center_y + 3.0 - rise * 23.0
		var radius: float = 1.5 + float(j % 3) * 0.65
		var alpha: float = depth * (1.0 - rise) * (0.42 + 0.34 * sin(rise * PI))
		draw_circle(Vector2(bx,by),radius,Color(0.82,1.0,1.0,alpha))
		if alpha > 0.24:
			draw_circle(Vector2(bx - 0.55,by - 0.55),radius * 0.36,Color(1.0,1.0,1.0,alpha * 0.82))

func _draw_park_hint() -> void:
	# Compact inviting pill in the park's free upper-left corner. Always present so the player
	# can visit even an empty park. Text is just «ПАРК ›» / «PARK ›»; the tiny magnifier is true
	# vector ink (draw_arc lens + draw_line handle), so no fallback font can ever draw tofu here.
	draw_style_box(park_hint_style,PARK_HINT_RECT)
	var gold := Color("ffe9a6")
	var lens_center := Vector2(PARK_HINT_RECT.position.x + 17.0,PARK_HINT_RECT.get_center().y - 1.0)
	draw_arc(lens_center,4.35,0.0,TAU,24,gold,1.8,true)
	draw_arc(lens_center + Vector2(-1.15,-1.15),2.05,PI * 0.86,PI * 1.57,10,Color(1.0,0.97,0.78,0.55),0.9,true)
	draw_line(lens_center + Vector2(3.25,3.25),lens_center + Vector2(7.25,7.25),gold,2.25,true)
	draw_text_center(park_hint_text,PARK_HINT_RECT.position.x + 30.0,PARK_HINT_RECT.get_center().y + 5.8,PARK_HINT_RECT.size.x - 36.0,17,gold)

func _sync_hub_sprites() -> void:
	## One persistent, plain, material-free Sprite2D per species, alpha 1.0, positive scale.
	## Variant-2 frame codes resolve through the preallocated table; absent extended art uses
	## the corresponding base idle/action slot. Zero allocations inside this hot path.
	if dino_sprites.size() != 10 or dino_mirrored_art.size() != 10 or action_mirrored_art.size() != 10 or frame_tex.size() != DINO_COUNT * F_COUNT or frame_tex_mirrored.size() != DINO_COUNT * F_COUNT:
		return
	dino_drawn_mask = 0
	dino_drawn_count = 0
	if save == null or not visible:
		for i: int in 10:
			dino_sprites[i].visible = false
		return
	var rescued: int = int(save.data.rescued_mask)
	for i: int in 10:
		var sprite: Sprite2D = dino_sprites[i]
		if (rescued & (1 << i)) == 0:
			if sprite.visible:
				sprite.visible = false
			continue
		dino_drawn_mask |= 1 << i
		dino_drawn_count += 1
		var base_z: int = HUB_Z_DINO_BACK
		if DINO_KINDS[i] == 0:
			for slot: int in 8:
				if dino_order[slot] == i:
					base_z = HUB_Z_DINO_BACK + 2 + slot * 2
					break
		elif i == 3:
			base_z = HUB_Z_DINO_BACK + 18
		var frame: int = dino_frame[i]
		if frame < 0 or frame >= F_COUNT:
			frame = F_IDLE
		var mirrored: bool = dino_mirror[i] != 0
		var tex: Texture2D = _frame_texture(i,frame,mirrored)
		if sprite.texture != tex:
			sprite.texture = tex
		var off: Vector2 = _frame_anchor_offset(i,frame,mirrored)
		if sprite.offset != off:
			sprite.offset = off
		var pose_mult: float = _frame_pose_multiplier(i,frame)
		sprite.position = Vector2(dino_x[i],dino_y[i] + dino_bob[i])
		sprite.rotation = dino_angle[i]
		sprite.scale = Vector2(dino_scale_x[i] * dino_squash_x[i] * pose_mult,dino_scale_y[i] * dino_squash_y[i] * pose_mult)
		if sprite.z_index != base_z:
			sprite.z_index = base_z
		if sprite.modulate != Color.WHITE:
			sprite.modulate = Color.WHITE
		if not sprite.visible:
			sprite.visible = true

func _draw_home_roar_rings() -> void:
	for k: int in 3:
		var i: int = HOME_ROARERS[k]
		var active: bool = (dino_drawn_mask & (1 << i)) != 0 and dino_roar_elapsed[i] >= 0.0
		var side: float = DINO_SIDES[i]
		var e: float = dino_roar_elapsed[i] if active else 0.0
		var mx: float = dino_x[i] + float(dino_facing[i]) * side * 0.30
		var my: float = dino_y[i] + dino_bob[i] - side * 0.46
		for j: int in 10:
			var age: float = e - float(j) * 0.20
			var on: bool = active and age >= 0.0 and age <= 0.78
			var radius: float = side * 0.10 + maxf(age,0.0) * side * 0.95 if on else 1.0
			var fade: float = maxf(0.0,1.0 - age / 0.78) if on else 0.0
			var alpha: float = fade * (0.58 + 0.10 * dino_alert[i]) if on else 0.0
			var thick: float = lerpf(2.2,0.7,clampf(age / 0.78,0.0,1.0)) if on else 0.7
			draw_arc(Vector2(mx,my),radius,0.0,TAU,28,Color(1.0,0.86,0.42,alpha),thick,true)

# Two tiny tender green leaves drift up by each grazing herbivore; deterministic clock only.
# Same fixed-command discipline: five herbs x two leaves are always emitted, dormant ones clear.
func _draw_home_graze_leaves() -> void:
	for h: int in 5:
		var i: int = 5 + h
		var grazing: bool = (dino_drawn_mask & (1 << i)) != 0 and dino_graze[i] > 0.06
		var side: float = DINO_SIDES[i]
		var facing: int = dino_facing[i]
		for j: int in 2:
			var p: float = fposmod(clock * (1.08 + float(j) * 0.08) + float(j) * 0.31 + float(i) * 0.17,1.0)
			var s: float = smoothstep(0.0,0.70,p)
			var sx: float = dino_x[i] + float(facing) * side * (0.17 + 0.07 * float(j))
			var tx: float = dino_x[i] + float(facing) * side * 0.24
			var px: float = lerpf(sx,tx,s) + sin(p * TAU + float(j) * 1.7) * side * 0.035 * (1.0 - p)
			var py: float = lerpf(dino_y[i] - 2.0,dino_y[i] - side * 0.22,s) - sin(PI * p) * side * 0.085
			var alpha: float = sin(PI * p) * minf(1.0,dino_graze[i]) * 0.90 if grazing else 0.0
			var col := Color(0.48,0.79,0.28,alpha) if j == 0 else Color(0.78,0.88,0.34,alpha)
			draw_set_transform(Vector2(px,py),p * TAU * 1.2 + float(j) * 0.8,Vector2(1.0,0.47))
			draw_circle(Vector2.ZERO,side * 0.038,col)
			draw_circle(Vector2(-side * 0.009,0.0),side * 0.027,col)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _draw_park_dinos() -> void:
	dino_drawn_mask = 0
	dino_drawn_count = 0
	if save != null:
		evaluate_dino_poses()
		var rescued_mask: int = int(save.data.rescued_mask)
		_sync_hub_sprites()
		# Gentle water rings, predator mouth rings and two grazing leaves are top-plane VFX.
		if (rescued_mask & (1 << 2)) != 0:
			_draw_water_ripples(dino_x[2],dino_y[2])
		_draw_home_roar_rings()
		_draw_home_graze_leaves()
	else:
		_sync_hub_sprites()
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	_draw_park_hint()

func _draw() -> void:
	# The illustration and ground shadows are painted by HubBackdrop at z=-100. This parent list
	# stays at z=0 above all twenty creature sprites and carries the interface uninterrupted.
	# Readability plate under the top dashboard and the footer row.
	draw_rect(Rect2(0,0,1280,128),Color(0.02,0.045,0.11,0.74))
	draw_rect(Rect2(0,600,1280,120),Color(0.02,0.045,0.11,0.82))
	var tint := season_color()
	# Portal energy rings behind the buttons.
	draw_center(RING,PORTAL,-clock*0.36,330.0,Color(tint.lightened(0.15),0.40+0.16*sin(clock*1.1)))
	draw_center(RING,PORTAL,clock*0.58,250.0+8.0*sin(clock*1.8),Color(tint,0.62+0.24*sin(clock*1.6)))
	for k: int in 3:
		var start: float = clock*(0.35+k*0.12)+k*1.3
		draw_arc(PORTAL,126.0+k*14.0,start,start+1.7,40,Color(tint,0.34-k*0.08),4,true)
	var task_mask: int = int(save.data.base_tasks_mask) if save else 0
	# Rescued park life is emitted later, after ambient light effects, by _draw_park_dinos().
	# Two strictly vertical waterfalls from the illustration: 8 + 4 down streaks and 3 + 2 foam puffs.
	var foam: float = 0.5+0.5*sin(clock*3.2)
	for i: int in 8:
		var t_a: float = fposmod(clock*0.62+float(i)/8.0,1.0)
		var x_a: float = WATERFALL_A_TOP.x+(float(i)-3.5)*WATERFALL_A_SPREAD
		var y_a: float = lerpf(WATERFALL_A_TOP.y,WATERFALL_A_BOTTOM.y,t_a)
		var alpha_a: float = 0.35+0.30*sin(t_a*PI)
		draw_line(Vector2(x_a,y_a-4.5),Vector2(x_a,y_a+4.5),Color(0.68,0.95,1.0,alpha_a),2.4,true)
		draw_circle(Vector2(x_a,y_a+4.0),1.8,Color(0.88,0.99,1.0,alpha_a))
	for i: int in 3:
		var splash_a: Vector2 = Vector2(WATERFALL_A_BOTTOM.x+(i-1)*6.0+sin(clock*2.0+i)*1.5,WATERFALL_A_BOTTOM.y+2.0+sin(clock*2.5+i)*1.0)
		draw_circle(splash_a,5.0+2.0*foam,Color(0.82,0.97,1.0,0.35+0.30*foam))
	for i: int in 4:
		var t_b: float = fposmod(clock*0.72+float(i)/4.0,1.0)
		var x_b: float = WATERFALL_B_TOP.x+(float(i)-1.5)*WATERFALL_B_SPREAD
		var y_b: float = lerpf(WATERFALL_B_TOP.y,WATERFALL_B_BOTTOM.y,t_b)
		var alpha_b: float = 0.38+0.30*sin(t_b*PI)
		draw_line(Vector2(x_b,y_b-3.5),Vector2(x_b,y_b+3.5),Color(0.72,0.96,1.0,alpha_b),1.8,true)
		draw_circle(Vector2(x_b,y_b+3.0),1.4,Color(0.9,1.0,1.0,alpha_b))
	for i: int in 2:
		var splash_b: Vector2 = Vector2(WATERFALL_B_BOTTOM.x+(i-0.5)*6.0+sin(clock*1.8+i)*1.2,WATERFALL_B_BOTTOM.y+2.0+sin(clock*2.3+i)*0.8)
		draw_circle(splash_b,3.5+1.2*foam,Color(0.82,0.97,1.0,0.34+0.28*foam))
	# Laboratory: soft pulsing screens, scan lines and six bubbles in two culture tubes (no reticles).
	var lab_boost: float = 1.0
	if task_mask&1: lab_boost += 0.35
	if task_mask&256: lab_boost += 0.35
	var lab_pulse: float = 0.5+0.5*sin(clock*1.8)
	draw_circle(Vector2(1005,184),58.0+3.0*lab_pulse,Color(0.25,1.0,0.9,0.10*lab_boost*(0.7+0.3*lab_pulse)))
	draw_circle(Vector2(1005,184),42.0,Color(0.3,1.0,0.9,0.15*lab_boost*(0.75+0.25*lab_pulse)))
	draw_rect(LAB_SCREEN,Color(0.35,1.0,0.9,0.12*lab_boost*(0.7+0.3*lab_pulse)))
	var scan_y: float = LAB_SCREEN.position.y+LAB_SCREEN.size.y*fposmod(clock*0.27,1.0)
	draw_rect(Rect2(LAB_SCREEN.position.x+3.0,scan_y,LAB_SCREEN.size.x-6.0,1.5),Color(0.68,1.0,0.95,clampf(0.40*lab_boost,0.0,0.72)))
	draw_circle(Vector2(1065,191),20.0,Color(0.3,1.0,0.9,0.12*lab_boost*(0.8+0.2*lab_pulse)))
	draw_rect(LAB_SMALL,Color(0.4,1.0,0.9,0.14*lab_boost*(0.75+0.25*lab_pulse)))
	var scan_small: float = LAB_SMALL.position.y+LAB_SMALL.size.y*fposmod(clock*0.31+0.4,1.0)
	draw_rect(Rect2(LAB_SMALL.position.x+1.0,scan_small,LAB_SMALL.size.x-2.0,1.0),Color(0.7,1.0,0.96,0.40*lab_boost))
	for i: int in 2:
		var center: Vector2 = LAB_FLASKS[i]
		var pulse: float = 0.5+0.5*sin(clock*1.45+i*1.9)
		draw_circle(center,32.0+2.0*pulse,Color(0.3,1.0,0.9,0.11*lab_boost*(0.7+0.3*pulse)))
		draw_circle(center,22.0,Color(0.35,1.0,0.9,0.16*lab_boost*(0.7+0.3*pulse)))
		draw_rect(Rect2(center.x-11.0,center.y-24.0,22.0,52.0),Color(0.4,1.0,0.9,0.11*lab_boost*(0.7+0.3*pulse)))
		for b: int in 3:
			var rise: float = fposmod(clock*(0.42+b*0.05)+float(b)/3.0+i*0.23,1.0)
			var bubble := Vector2(center.x+(-7.0+b*7.0)+sin(clock*1.7+b+i)*2.0,center.y+23.0-rise*48.0)
			var bubble_alpha: float = clampf((0.45+0.40*sin(rise*PI))*lab_boost,0.45,0.85)
			draw_circle(bubble,2.4+1.2*(1.0-rise),Color(0.74,1.0,0.97,bubble_alpha))
			draw_circle(bubble+Vector2(-0.8,-0.8),0.9,Color(1.0,1.0,1.0,bubble_alpha*0.85))
	# Oven: three warm flickering flame layers in the firebox, arch reflection and six smoke puffs plus sparks.
	var oven_boost: float = 1.0+(0.25 if task_mask&(1<<4) else 0.0)
	var breath: float = 0.5+0.5*sin(clock*2.3)
	draw_circle(OVEN_FIRE+Vector2(0,5),36.0+4.0*breath,Color(1.0,0.48,0.16,0.20+0.10*breath))
	draw_arc(OVEN_FIRE+Vector2(0,4),30.0+2.0*breath,PI+0.25,TAU-0.25,28,Color(1.0,0.60,0.25,0.30+0.20*breath),4.0,true)
	for layer: int in 3:
		var layer_pulse: float = 0.5+0.5*sin(clock*(4.4+layer*1.1)+layer*1.8)
		var layer_alpha: float = clampf((0.28+0.37*layer_pulse)*oven_boost,0.28,0.65)
		var layer_scale: float = 1.28-0.20*layer+0.10*layer_pulse
		for t: int in 3:
			var fx: float = (t-1)*7.5+sin(clock*5.0+t*1.7+layer)*2.0
			draw_set_transform(OVEN_FIRE+Vector2(fx,7.0),0.08*sin(clock*6.0+t+layer),Vector2.ONE*layer_scale)
			draw_colored_polygon(flame_shape,Color(1.0,0.40+0.17*layer,0.10+0.10*layer,layer_alpha))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var smoke_boost: float = 1.2 if task_mask&(1<<4) else 0.85
	for j: int in 6:
		var rise: float = fposmod(clock*0.18+float(j)/6.0,1.0)
		var pos: Vector2 = CHIMNEY+Vector2(sin(clock*1.2+j*1.8)*12.0*rise-5.0*rise,-rise*84.0)
		var smoke_alpha: float = 0.18+0.16*sin(rise*PI)
		var smoke_radius: float = 5.0+(5.0+2.0*smoke_boost)*rise
		draw_circle(pos,smoke_radius,Color(0.86,0.74,0.62,smoke_alpha))
		draw_circle(pos+Vector2(4.0*rise,2.0),smoke_radius*0.72,Color(0.74,0.62,0.52,smoke_alpha*0.65))
		var spark_rise: float = fposmod(clock*0.52+float(j)/6.0,1.0)
		var spark: Vector2 = CHIMNEY+Vector2(sin(clock*2.4+j*2.1)*15.0*spark_rise-4.0*spark_rise,-spark_rise*82.0)
		var spark_alpha: float = clampf(0.55+0.30*sin(spark_rise*PI),0.55,0.85)
		draw_circle(spark,1.7+1.0*(1.0-spark_rise),Color(1.0,0.84,0.38,spark_alpha))
	# Upper terrace garland: nine strong warm bulbs with halos and task boosts.
	var garland_boost: float = 1.0
	if task_mask&(1<<5): garland_boost += 0.2
	if task_mask&(1<<13): garland_boost += 0.2
	for j: int in GARLAND.size():
		var glow_at: Vector2 = GARLAND[j]
		var pulse: float = 0.5+0.5*sin(clock*2.1+j*0.82)
		var bulb_alpha: float = clampf(0.45+0.40*pulse+0.10*(garland_boost-1.0),0.45,0.85)
		draw_circle(glow_at,11.0+2.0*pulse,Color(1.0,0.72,0.30,0.16+0.14*pulse))
		draw_circle(glow_at,5.2,Color(1.0,0.90,0.55,bulb_alpha))
		draw_circle(glow_at,2.4,Color(1.0,1.0,0.82,bulb_alpha*0.90))
	# Trophy showcase: bright beam, eight drifting gold motes and warm banner highlights.
	var trophy_light: float = clampf(0.65+0.035*medal_count()+0.022*completed_tasks(),0.65,1.35)
	var beam_pulse: float = 0.5+0.5*sin(clock*1.7)
	draw_rect(Rect2(TROPHY.x-34.0,TROPHY_BEAM_TOP,68.0,TROPHY.y-TROPHY_BEAM_TOP),Color(1.0,0.81,0.36,0.16+0.08*beam_pulse))
	draw_rect(Rect2(TROPHY.x-20.0,TROPHY_BEAM_TOP+4.0,40.0,TROPHY.y-TROPHY_BEAM_TOP-4.0),Color(1.0,0.86,0.46,0.18+0.08*beam_pulse))
	draw_rect(Rect2(TROPHY.x-8.0,TROPHY_BEAM_TOP+8.0,16.0,TROPHY.y-TROPHY_BEAM_TOP-8.0),Color(1.0,0.93,0.64,0.20+0.08*beam_pulse))
	draw_circle(TROPHY+Vector2(0,4),38.0,Color(1.0,0.8,0.35,0.20*trophy_light*beam_pulse))
	for j: int in 8:
		var rise: float = fposmod(clock*0.11+float(j)/8.0,1.0)
		var mote := Vector2(TROPHY.x+(float(j)-3.5)*8.0+sin(clock*0.8+j*1.5)*7.0,TROPHY.y+2.0-rise*(TROPHY.y-TROPHY_BEAM_TOP))
		var mote_alpha: float = clampf(0.70+0.25*sin(rise*PI),0.70,0.95)
		draw_circle(mote,1.8+0.8*float(j%2),Color(1.0,0.86,0.42,mote_alpha))
	for j: int in 2:
		var banner: Rect2 = BANNERS[j]
		var pulse: float = 0.5+0.5*sin(clock*2.0+j*1.9)
		draw_circle(banner.get_center(),44.0,Color(1.0,0.84,0.38,0.14*trophy_light*(0.7+0.3*pulse)))
		draw_rect(banner,Color(1.0,0.86,0.46,0.28*trophy_light*(0.5+0.5*pulse)))
	# Living park: immediate textured quads, above the scene and all ambience, below controls.
	_draw_park_dinos()
	# Completion sparks.
	if spark_left>0:
		var t: float = 1.0-spark_left/0.7
		for j: int in 20:
			var dir := Vector2.from_angle(j*TAU/20.0)
			var pos: Vector2 = spark_at+dir*(18.0+96.0*t)
			draw_center(GEM,pos,j*0.7,16.0+10.0*t,Color(GOLD if j%2==0 else Color("fff3b0"),spark_left/0.7))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# Live speech plate from the table/garden: hidden by default, fades out after 3.5 s.
	var left: float = exchange_left if exchange_left>0.0 else speech_left
	if left>0.0 and (exchange_left>0.0 or speech_index>=0):
		var lines: PackedStringArray = exchange if exchange_left>0.0 else phrase_at(speech_index)
		bubble(lines,GOLD if exchange_left>0.0 else Color("4fffe1"),clampf(left/FADE_TIME,0.0,1.0))
	# Active reconstruction task: compact pulsing gold chip (key + short number).
	var task := next_task()
	if task>=0:
		var box := marker_rect(task)
		var pulse: float = 0.5+0.5*sin(clock*5.2)
		draw_style_box(chip_style,box)
		pulse_style.border_color = Color(1.0,0.946,0.69,0.35+0.5*pulse)
		draw_style_box(pulse_style,box.grow(2.0+2.0*pulse))
		key_icon(Vector2(box.position.x+19,box.get_center().y),15.0,Color("071229"))
		draw_text_center(chip_lines[task],box.position.x+30,box.get_center().y+5.5,box.size.x-38,15,Color("071229"))

