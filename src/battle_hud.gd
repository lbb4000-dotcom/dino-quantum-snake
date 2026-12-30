class_name BattleHUD
extends Node2D

const GOLD := Color("ffdb57")
const CYAN := Color("54faff")
const MESSAGES: Array[String] = ["ДОЖДЬ КРИСТАЛЛОВ!", "ЗОЛОТОЕ ЯЙЦО!", "ОХОТА ЗА ГОЛОВОЙ ×3", "ЛИХОРАДКА РЫВКА!"]
const HINTS: Array[String] = ["Лети на метку радара за алмазами!","Держись рядом или обвей — получишь клад!","Победи бота с короной за ×3 монет!","Бесплатный рывок 10 секунд!"]
const TOASTS: Array[String] = ["РАПТОР-ПЛАЗМА — БЫСТРЫЙ БЕСПЛАТНЫЙ РЫВОК!","АНКИЛО-ЩИТ — ЗАЩИТА ОТ 1 УДАРА!","СТЕГО-МАГНИТ — ×2 ОЧКИ И МАГНИТ!","ПТЕРА-ВИХРЬ — РЕЗКИЙ ПОВОРОТ И ОБЗОР!","КЛАД ОТКРЫТ! +МОНЕТЫ, МОДУЛЬ И +25% ЗАРЯДА!"]
var toast := Node2D.new()
var tips: Array[Label] = []
var sub: Array[Label] = []
var campaign: bool = false
var radio := Node2D.new()
var faces: Array[Sprite2D] = []
var lines: Array[Label] = []
var contracts := Node2D.new()
var jobs: Array[Label] = []
var progress := Readout.new(2,0.54,Color.WHITE,true)
var cycle := Readout.new(1,0.54,CYAN,true)
var headlines: Array[Label] = []
var coins := Readout.new(5,0.65,GOLD,true)
var timers: Array[Readout] = []
var icons: Array[Sprite2D] = []
var names: Array[Label] = []
var points: Array[Readout] = []
var messages: Array[Label] = []
var panel_style := StyleBoxFlat.new()
var gauge: Sprite2D
var pulse: Sprite2D
var navigator: Sprite2D
var lead: Sprite2D
var mark: Sprite2D
var event_crown: Sprite2D
var arrow: Sprite2D
var arrow2: Sprite2D
var bounds := Rect2()
var glitch := Node2D.new()
var courier_mark: Sprite2D
var radar := Vector2.ZERO
var button := Vector2.ZERO
var banner := Node2D.new()
var backplate := Polygon2D.new()
var combo_label := Readout.new(2,0.6,CYAN,true)
var combo_title: Label
var mega_a := ""
var mega_b := ""
var last_rank_tick: int = -1

func sprite(tex: Texture2D, width: float, parent: Node = self) -> Sprite2D:
	var node := Sprite2D.new()
	node.texture = tex
	node.scale = Vector2.ONE*(width/tex.get_width())
	parent.add_child(node)
	return node

func label(text: String, size: int, tint: Color, parent: Node = self) -> Label:
	var item := Label.new()
	item.text = Loc.t(text)
	item.add_theme_color_override("font_color",tint)
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_constant_override("outline_size",4)
	item.add_theme_color_override("font_outline_color",Color("06112b"))
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func _ready() -> void:
	mega_a = Loc.t("МЕГА-")
	mega_b = Loc.t("СИЛА")
	add_child(glitch)
	glitch.modulate.a = 0
	for i: int in 5:
		var rim := Polygon2D.new()
		rim.color = Color(0.65,0.17,1.0,0.12 if i==0 else 0.7)
		var w := 0.006 if i>=3 else 1.0
		var h := 0.012 if i==1 or i==2 else 1.0
		rim.position = Vector2(1-w if i==4 else 0,1-h if i==2 else 0)
		rim.polygon = PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(0,h)])
		glitch.add_child(rim)
	courier_mark = sprite(preload("res://assets/arena/v2_props.svg"),108)
	courier_mark.hframes = 4
	courier_mark.frame = 2
	panel_style.bg_color = Color("06142edb")
	panel_style.border_color = Color("24728d")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(16)
	add_child(coins)
	for i: int in 4:
		var icon: Sprite2D = sprite(preload("res://assets/arena/capsules.svg"),188)
		icon.hframes = 4
		icon.frame = i
		icon.modulate = ArenaPowers.COLORS[i]
		icons.append(icon)
		var time_left := Readout.new(2,0.55,Color.WHITE,true)
		timers.append(time_left)
		add_child(time_left)
	for i: int in ArenaPowers.AGENTS:
		var tint: Color = GOLD if i==0 else Color.WHITE
		var nameplate: Label = label(ArenaPowers.NAMES[i],18,tint)
		nameplate.modulate.a = 0.0
		names.append(nameplate)
	for i: int in 5:
		var num := Readout.new(4,0.46,CYAN,true)
		add_child(num)
		points.append(num)
	gauge = sprite(preload("res://assets/arena/halo.svg"),190)
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = preload("res://src/gauge.gdshader")
	gauge.material = shader_mat
	gauge.modulate = GOLD
	pulse = sprite(preload("res://assets/arena/halo.svg"),194)
	pulse.modulate = GOLD
	lead = sprite(preload("res://assets/arena/crown.svg"),24)
	mark = sprite(preload("res://assets/arena/mark.svg"),33)
	event_crown = sprite(preload("res://assets/arena/crown.svg"),22)
	arrow = sprite(preload("res://assets/arena/arrow.svg"),52)
	arrow2 = sprite(preload("res://assets/arena/arrow.svg"),44)
	arrow2.modulate = CYAN
	combo_title = label("КОМБО ×",18,CYAN)
	add_child(combo_label)
	add_child(banner)
	backplate.polygon = PackedVector2Array([Vector2(-279,-44),Vector2(260,-44),Vector2(283,0),Vector2(260,44),Vector2(-279,44)])
	backplate.color = Color("171336ef")
	banner.add_child(backplate)
	navigator = sprite(preload("res://assets/portraits/yana.webp"),72,banner)
	navigator.position = Vector2(-235,0)
	for text: String in MESSAGES:
		var message: Label = label(text,25,GOLD,banner)
		message.position = Vector2(-180,-36)
		var hint: Label = label(HINTS[messages.size()],19,Color.WHITE,banner)
		hint.position = Vector2(-180,0)
		sub.append(hint)
		messages.append(message)
	add_child(toast)
	var strip := Polygon2D.new()
	strip.polygon = PackedVector2Array([Vector2(-355,0),Vector2(-339,-22),Vector2(339,-22),Vector2(355,0),Vector2(339,22),Vector2(-339,22)])
	strip.color = Color("061128f5")
	toast.add_child(strip)
	toast.modulate.a = 0
	for i: int in TOASTS.size():
		var item: Label = label(TOASTS[i],22,ArenaPowers.COLORS[i].lightened(0.35) if i<4 else GOLD,toast)
		item.modulate.a = 0
		tips.append(item)
	for i: int in range(5,10):
		var item := label(Loc.t("СПАСЁН ДИНОЗАВР: ")+Loc.t(GearCatalog.DINOS[i])+Loc.t("! Зайди в Дино-Базу!"),24,GOLD,toast)
		item.modulate.a = 0
		tips.append(item)
	banner.modulate.a = 0.0

	add_child(radio)
	var band := Polygon2D.new()
	band.polygon = PackedVector2Array([Vector2(-271,-50),Vector2(263,-50),Vector2(275,-32),Vector2(275,34),Vector2(263,50),Vector2(-271,50)])
	var rim := Polygon2D.new()
	rim.polygon = band.polygon
	rim.scale = Vector2(1.012,1.065)
	rim.color = CYAN
	radio.add_child(rim)
	band.color = Color("041024fc")
	radio.add_child(band)
	for i: int in 7:
		var face := sprite(RadioFeed.FACES[i],78,radio)
		face.position = Vector2(-233,0)
		faces.append(face)
	for i: int in RadioFeed.LINES.size():
		var line := label(Loc.t(RadioFeed.NAMES[RadioFeed.WHO[i]])+Loc.t("   •   РАЦИЯ"),20,GOLD,radio)
		line.position = Vector2(-182,-36)
		for j: int in 3:
			var words := label(RadioFeed.LINES[i][j],24,Color.WHITE,line)
			words.position = Vector2(0,30)
		lines.append(line)
	radio.modulate.a = 0
	add_child(contracts)
	var plate := Polygon2D.new()
	plate.polygon = PackedVector2Array([Vector2(-225,-33),Vector2(225,-33),Vector2(225,33),Vector2(-225,33)])
	plate.color = Color("08122fe8")
	contracts.add_child(plate)
	contracts.add_child(progress)
	progress.position = Vector2(135,12)
	contracts.add_child(cycle)
	cycle.position = Vector2(-87,-14)
	label("КОНТРАКТ",17,CYAN,contracts).position = Vector2(-210,-27)
	label("/3     +25 мон.   +10 куб.",17,GOLD,contracts).position = Vector2(-68,-27)
	for i: int in RunGoals.JOBS.size():
		var job := label(RunGoals.JOBS[i],19,Color.WHITE,contracts)
		job.position = Vector2(-210,0)
		label("/ "+str(RunGoals.TARGET[i]),19,CYAN,job).position = Vector2(374,0)
		jobs.append(job)
	for title: String in ["КВАНТОВОЕ СУЖЕНИЕ!","КОНТРАКТ ВЫПОЛНЕН! +25 МОНЕТ +10 КУБКОВ","КОРОЛЬ АРЕНЫ! +40 МОНЕТ, +20 КУБКОВ"]:
		var item := label(title,22,GOLD)
		item.modulate.a = 0
		headlines.append(item)

func layout(safe: Rect2, mega: Vector2, map: Vector2, story: bool = false) -> void:
	campaign = story
	bounds = safe
	glitch.position = safe.position
	glitch.scale = safe.size
	radar = map
	button = mega
	coins.position = safe.position+Vector2(321,70)
	gauge.position = mega
	pulse.position = mega
	banner.position = Vector2(safe.get_center().x,safe.position.y+130)
	toast.position = Vector2(safe.get_center().x,safe.position.y+157)
	radio.position = Vector2(minf(safe.get_center().x,mega.x-370),safe.end.y-68)
	contracts.position = Vector2(radio.position.x,safe.end.y-165)
	contracts.modulate.a = 0 if campaign else 1
	for item: Label in headlines:
		item.position = Vector2(safe.get_center().x-item.get_combined_minimum_size().x*0.5,safe.position.y+278)
	for tip: Label in tips:
		tip.position = Vector2(-tip.get_combined_minimum_size().x*0.5,-tip.get_combined_minimum_size().y*0.5)
	combo_title.position = safe.position+Vector2(232,114)
	combo_label.position = safe.position+Vector2(336,127)
	for j: int in 5:
		points[j].modulate.a = 0.0 if campaign else 1.0
		points[j].position = safe.position + Vector2(157,133+28*j)
	queue_redraw()

func _draw() -> void:
	var origin: Vector2 = bounds.position
	draw_style_box(panel_style,Rect2(origin+Vector2(268,36),Vector2(137,66)))
	draw_texture_rect(preload("res://assets/arena/coin.svg"),Rect2(origin+Vector2(270,48),Vector2(42,42)),false)
	if not campaign:
		draw_style_box(panel_style,Rect2(origin+Vector2(16,108),Vector2(203,160)))
		for i: int in 5:
			draw_string(ThemeDB.fallback_font,origin+Vector2(29,140+i*28),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,28,18,GOLD)
	draw_circle(button,84,Color("141036"))
	draw_circle(button,75,Color("55279f"))
	draw_arc(button,75,0,TAU,64,Color("bd84ff"),3,true)
	draw_texture_rect(preload("res://assets/arena/crown.svg"),Rect2(button-Vector2(24,62),Vector2(48,35)),false)
	draw_string(ThemeDB.fallback_font,button+Vector2(-75,5),mega_a,HORIZONTAL_ALIGNMENT_CENTER,150,26,Color.WHITE)
	draw_string(ThemeDB.fallback_font,button+Vector2(-75,36),mega_b,HORIZONTAL_ALIGNMENT_CENTER,150,26,Color.WHITE)

func aim_arrow(item: Sprite2D, target: Vector2, cam: Vector2, zoom: float) -> void:
	var delta: Vector2 = (target-cam)*zoom
	var inner: Vector2 = bounds.size*0.5-Vector2(64,84)
	var ratio: float = maxf(absf(delta.x)/inner.x,absf(delta.y)/inner.y)
	if ratio <= 1.0:
		item.modulate.a = 0
		return
	item.modulate.a = 1
	item.position = bounds.get_center()+delta/ratio
	if item.position.distance_squared_to(button+Vector2(94,0))<55000:
		item.position.y = minf(item.position.y,button.y-130)
	item.position.y = maxf(item.position.y,bounds.position.y+138)
	item.rotation = delta.angle()

func update_rank(sim: Simulation) -> void:
	for item: Label in names:
		item.modulate.a = 0
	for i: int in 5:
		var index: int = sim.ranks[i]
		if index<0 or index>=sim.actors or not sim.is_active(index):
			points[i].modulate.a = 0
			continue
		points[i].modulate.a = 1
		names[index].position = bounds.position+Vector2(59,120+28*i)
		names[index].modulate.a = 1
		points[i].show_number(mini(9999,sim.trails[index].mass))

func refresh(sim: Simulation, cam: Vector2, zoom: float) -> void:
	if not campaign and (last_rank_tick<0 or floori(sim.tick/30.0)!=floori(last_rank_tick/30.0)):
		last_rank_tick = sim.tick
		update_rank(sim)
	var cue := sim.radio.active
	var alarm := campaign and sim.mission.phase==Mission.Phase.SIREN
	radio.modulate.a = 1 if cue>=0 and not alarm else 0
	for i: int in lines.size():
		lines[i].modulate.a = 1 if cue==i else 0
	if cue>=0:
		for j: int in 3:
			lines[cue].get_child(j).modulate.a = 1.0 if j==sim.radio.variant else 0.0
	for i: int in 7:
		faces[i].modulate.a = 1 if cue>=0 and RadioFeed.WHO[cue]==i else 0
	var g := sim.goals
	headlines[0].modulate.a = 1 if g.storm_age>=0 and g.storm_age<165 and not g.notice and not g.royal else 0
	headlines[1].modulate.a = 1 if g.notice and not g.royal else 0
	headlines[2].modulate.a = 1 if g.royal else 0
	if not campaign:
		for i: int in jobs.size():
			jobs[i].modulate.a = 1 if g.job==i else 0
		progress.show_number(mini(g.progress,99))
		cycle.show_number(1+g.done%3)
	var beat: float = sin(sim.tick*0.14)
	coins.show_number((sim.run_coins+sim.battle_money)%100000)
	combo_title.modulate.a = 1.0 if not campaign and sim.combo_time and sim.combo>1 else 0.0
	combo_label.modulate.a = combo_title.modulate.a
	combo_label.show_number(sim.combo)
	var fraction: float = sim.mega_ticks/(420.0 if sim.bonus.mega_wave else 330.0) if sim.mega_ticks else sim.mega_charge/100.0
	gauge.material.set_shader_parameter(&"charge",fraction)
	pulse.modulate.a = 0.72+0.28*beat if sim.mega_charge==100 or sim.mega_ticks else 0.0
	pulse.scale = Vector2.ONE*(1.55+beat*0.08)
	var n: int = 0
	for i: int in 4:
		var active: bool = sim.modules[i]>0
		icons[i].modulate.a = 1.0 if active else 0.0
		timers[i].modulate.a = icons[i].modulate.a
		if active:
			icons[i].position = Vector2(bounds.get_center().x-98+92*n,bounds.position.y+106)
			timers[i].position = icons[i].position+Vector2(33,0)
			timers[i].show_number(ceili(sim.modules[i]/60.0))
			n += 1
	var map_origin: Vector2 = radar-Vector2(67,67)
	glitch.modulate.a = 0.65+0.35*sin(sim.tick*1.6) if sim.glitch_ticks else 0
	courier_mark.position = map_origin+sim.courier_pos*(134.0/ArenaPowers.WORLD)
	courier_mark.modulate.a = 1 if sim.courier_ticks else 0
	var leader: int = sim.arena_champion if sim.arena_champion>=0 else sim.ranks[0]
	lead.modulate.a = 0.0 if campaign or leader<0 or not sim.is_active(leader) else 1.0
	if lead.modulate.a>0.0:
		lead.position = map_origin+sim.trails[leader].body[0]*(134.0/Simulation.WORLD)-Vector2(0,8)
	var event_active: bool = sim.event!=0
	mark.modulate.a = 0.72+0.28*beat if event_active else 0.0
	mark.position = map_origin+sim.event_pos*(134.0/Simulation.WORLD)
	event_crown.position = mark.position-Vector2(0,12)
	event_crown.modulate.a = mark.modulate.a if sim.event==ArenaPowers.Event.HUNT else 0.0
	banner.modulate.a = clampf((195-sim.event_age)/30.0,0,1) if event_active and cue<0 and not alarm else 0.0
	toast.position.y = bounds.position.y+(205 if banner.modulate.a>0 or (campaign and sim.mission.impact_ticks>0) else 157)
	toast.modulate.a = 1.0 if sim.tip_ticks>0 or sim.treasure_ticks>0 else 0.0
	for i: int in messages.size():
		messages[i].modulate.a = 1 if sim.event==i+1 else 0
		sub[i].modulate.a = messages[i].modulate.a
	for i: int in tips.size():
		tips[i].modulate.a = 1.0 if (i==maxi(4,sim.deck.salvage) and sim.treasure_ticks>0) or (sim.treasure_ticks==0 and sim.tip_ticks>0 and sim.tip==i) else 0.0
	arrow.modulate.a = 0
	arrow2.modulate.a = 0
	if sim.modules[ArenaPowers.Module.VORTEX]:
		if event_active:
			aim_arrow(arrow,sim.event_pos,cam,zoom)
		if sim.cache_ticks>0:
			aim_arrow(arrow2,sim.cache_pos,cam,zoom)
