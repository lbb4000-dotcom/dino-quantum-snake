class_name MissionView
extends Node2D

# Round 28x28 "?" badge inside the goals panel: explicit circle frame plus centred glyph.
class HelpBadge extends Node2D:
	const FILL := Color("1c4a6b")
	const EDGE := Color("8effff")
	const RADIUS := 14.0
	var box := Rect2()
	func _draw() -> void:
		var c: Vector2 = box.get_center()
		draw_circle(c,RADIUS,FILL)
		draw_arc(c,RADIUS-1.0,0.0,TAU,32,EDGE,2.0,true)
		var font: Font = ThemeDB.fallback_font
		draw_string_outline(font,Vector2(box.position.x,c.y+7.0),"?",HORIZONTAL_ALIGNMENT_CENTER,box.size.x,20,4,Color("061332"))
		draw_string(font,Vector2(box.position.x,c.y+7.0),"?",HORIZONTAL_ALIGNMENT_CENTER,box.size.x,20,EDGE)

const BIOME_SHORT: Array[String] = ["ДЖУНГЛИ","КАНЬОН","ЛЁД","БУРИ","ЦИТАДЕЛЬ"]
const TITANS: Array[Texture2D] = [preload("res://assets/arena/boss1.svg"),preload("res://assets/arena/boss2.svg"),preload("res://assets/arena/boss3.svg"),preload("res://assets/arena/boss4.svg"),preload("res://assets/arena/boss5.svg")]
# Batch 5 owner portraits used for rescued hatchlings. Boss battle silhouettes above stay unchanged.
const DINO_ART: Array[Texture2D] = [
	preload("res://assets/ui/dino/dino_00_raptor.webp"),preload("res://assets/ui/dino/dino_01_spino.webp"),
	preload("res://assets/ui/dino/dino_02_mosa.webp"),preload("res://assets/ui/dino/dino_03_ptera.webp"),
	preload("res://assets/ui/dino/dino_04_trex.webp"),preload("res://assets/ui/dino/dino_05_trice.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo.webp"),preload("res://assets/ui/dino/dino_07_stego.webp"),
	preload("res://assets/ui/dino/dino_08_brachio.webp"),preload("res://assets/ui/dino/dino_09_diplo.webp")]
const HATCHLING_SIZE := 60.0
const HEART_SIZE := 32.0
const HEART_X := 36.0
const HEART_STEP := 34.0
const HEART_Y := 136.0
const RING := preload("res://assets/arena/halo.svg")
const SPARK := preload("res://assets/arena/gem.svg")
var body_mesh: MultiMesh
var armor_bar := Node2D.new()
var rage_label: Label
var hit_panel := Node2D.new()
var defeated := Node2D.new()
var badge := Node2D.new()
var aura: Sprite2D
var turrets: Array[Sprite2D] = []
var beams: Array[Polygon2D] = []
var cores: Array[Polygon2D] = []
var cars: Array[Sprite2D] = []
var portal: Sprite2D
var glow: Sprite2D
var baby: Sprite2D
var halo: Sprite2D
var shrink: Label
var titan: Sprite2D
var ring: Sprite2D
var zones: Array[Sprite2D] = []
var mines: Array[Sprite2D] = []
var ice: Array[Sprite2D] = []
var lava: Array[Sprite2D] = []
var drones: Array[Sprite2D] = []
var rays: Array[Polygon2D] = []
var panel := Node2D.new()
var prev_lives := Mission.HEARTS
var hits: Array[Label] = []
var goals: Array[Node2D] = []
var bars: Array[Polygon2D] = []
var ticks: Array[Label] = []
var values: Array[Readout] = []
var prev_count := 0
var blink := 0
var lives: Array[Sprite2D] = []
var armor: Array[Polygon2D] = []
var points := Readout.new(3,0.64,Color.WHITE,true)
var countdown: Label
var objective: Label
var boss_title: Label
var stage_label: Label
var biome_label: Label
var start_banner: Label
var alert := Node2D.new()
var mark: Sprite2D
var arrow: Sprite2D
var mist: Sprite2D
var zone_marks: Array[Sprite2D] = []
var zone_active: Array[Sprite2D] = []
const V2PROPS := preload("res://assets/arena/v2_props.svg")
var task_card := Node2D.new()
var task_title: Label
var task_goal_titles: Array[Label] = []
var task_goal_needs: Array[Label] = []
var task_goal_values: Array[Readout] = []
var task_hint: Label
var task_feature: Label
var task_note: Label
var task_button_label: Label
var task_open := false
var task_hit := Rect2()
const TASK_BUTTON := Rect2(440,560,400,76)
const GOALS_WIDTH := 318
const GOALS_PANEL := Rect2(16,107,318,190)
const HELP_BOX := Rect2(288,119,28,28)
var help_frame: HelpBadge

func sprite(parent: Node, tex: Texture2D, width: float, color: Color) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = tex
	item.scale = Vector2.ONE*(width/tex.get_width())
	item.modulate = color
	parent.add_child(item)
	return item

func label(parent: Node, text: String, p: Vector2, size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = Loc.t(text)
	item.position = p
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_constant_override("outline_size",5)
	item.add_theme_color_override("font_outline_color",Color("061332"))
	item.modulate = color
	parent.add_child(item)
	return item

func strip(parent: Node, p: Vector2, w: float, h: float, tint: Color) -> Polygon2D:
	var line := Polygon2D.new()
	line.polygon = PackedVector2Array([Vector2(0,-h/2),Vector2(w,-h/2),Vector2(w,h/2),Vector2(0,h/2)])
	line.position = p
	line.color = tint
	parent.add_child(line)
	return line

func setup(m: Mission, canvas: Node, mesh: MultiMesh) -> void:
	body_mesh = mesh
	var color: Color = Mission.TINT[m.sector]
	canvas.add_child(panel)
	for i: int in Mission.ZONES:
		var zone: Sprite2D = sprite(self,preload("res://assets/arena/zones.svg"),1130,Color.WHITE)
		zone.hframes = 5
		zone.frame = m.sector
		zone.position = m.zones.point[i]
		zones.append(zone)
		var pulse: Sprite2D = sprite(self,SPARK,208,color)
		pulse.position = zone.position
		zone_active.append(pulse)
		var symbol: Sprite2D = sprite(self,RING,224,color)
		symbol.position = zone.position
		zone_marks.append(symbol)
	for i: int in 3:
		mines.append(sprite(self,preload("res://assets/arena/mark.svg"),81,Color("ffff90")))
	for i: int in 16:
		lava.append(sprite(self,SPARK,157,Color("ff541b")))
	for i: int in 24:
		ice.append(sprite(self,preload("res://assets/arena/arrow.svg"),42,Color("50ffff")))
	for i: int in 8:
		drones.append(sprite(self,preload("res://assets/arena/bot.svg"),48,Color("ff7fff")))
	for i: int in 12:
		rays.append(strip(self,Vector2.ZERO,1020 if i==0 else 1600,12 if i==0 else 5,Color("ff304e") if i==0 else Color("75eaff")))
	for t: int in Mission.TURRET_CAP:
		var gun := sprite(self,preload("res://assets/arena/enemies_v2.svg"),440,Color.WHITE)
		gun.hframes = 4
		gun.frame = 2
		gun.position = m.turret_pos[t]
		turrets.append(gun)
		beams.append(strip(self,gun.position,780,1,Color("ff175d")))
		cores.append(strip(self,gun.position,780,6,Color("fff4ed")))
	for c: int in maxi(6,m.convoy_total):
		var car := sprite(self,V2PROPS,320,Color.WHITE)
		car.hframes = 4
		car.frame = 0
		cars.append(car)
	glow = sprite(self,RING,225,Color("65ffa1"))
	portal = sprite(self,V2PROPS,692,Color.WHITE)
	portal.hframes = 4
	portal.frame = 1
	halo = sprite(self,RING,112,Color("ffcc36"))
	baby = sprite(self,DINO_ART[5+m.sector],HATCHLING_SIZE,Color.WHITE)
	shrink = label(panel,"АРЕНА СУЖАЕТСЯ!",Vector2.ZERO,32,Color("ff9262"))
	aura = sprite(self,RING,260,Color("ff1c36"))
	titan = sprite(self,TITANS[m.sector],192 if m.sector==4 else 158,Color.WHITE)
	ring = sprite(self,RING,192,Color("ffef61"))
	add_child(badge)
	badge.z_index = 4
	strip(badge,Vector2(-67,0),134,44,Color("950f32"))
	var tag := label(badge,"СТРАЖ" if m.stage==4 else "БОСС",Vector2(-67,-19),27,Color.WHITE)
	tag.size = Vector2(134,40)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip(panel,Vector2(16,202),GOALS_WIDTH,190,Color("071327ed"))
	help_frame = HelpBadge.new()
	help_frame.box = HELP_BOX
	panel.add_child(help_frame)
	prev_lives = m.max_lives
	for i: int in m.max_lives:
		var life := sprite(panel,preload("res://assets/arena/heart.svg"),HEART_SIZE,Color.WHITE)
		life.position = Vector2(HEART_X+HEART_STEP*i,HEART_Y)
		lives.append(life)
	# Compact two-line identification to the right of the hearts: the longest RU biome
	# fits the 100 px gap before the "?" badge even with all five Titan Aegis hearts.
	stage_label = label(panel,str(m.sector+1)+"-"+str(m.stage+1),Vector2(196,108),21,Color("76fdf1"))
	biome_label = label(panel,BIOME_SHORT[m.sector],Vector2(196,139),11,Color("ffd76a"))
	start_banner = label(panel,Loc.tf("СЕЗОН %d · %s — %d-%d",[m.sector+1,Loc.t(Mission.BIOME[m.sector]),m.sector+1,m.stage+1]),Vector2(0,34),26,Color("fff1c2"))
	start_banner.size = Vector2(1280,40)
	start_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for j: int in 2:
		var goal := Node2D.new()
		goal.position = Vector2(29,162+63*j)
		panel.add_child(goal)
		goals.append(goal)
		var title: String = m.goal_title(j)
		var need: int = m.goal_need(j)
		var text := label(goal,title,Vector2.ZERO,21,Color.WHITE)
		if not j:
			objective = text
		if j==0 and m.boss_fight():
			var energy := sprite(goal,preload("res://assets/arena/bolt.svg"),23,Color("ffcc55"))
			energy.position = Vector2(231,15)
		var x := 135 if j==0 else 105
		var value := Readout.new(3,0.59,Color("8effff"),true)
		value.position = Vector2(x,15)
		goal.add_child(value)
		values.append(value)
		label(goal,"/"+str(need),Vector2(x+(48 if need>=100 else 32),0),21,Color("8effff"))
		strip(goal,Vector2(1,41),255,8,Color("263e62"))
		bars.append(strip(goal,Vector2(1,41),255,8,Color("ffbf30")))
		ticks.append(label(goal,"✓",Vector2(247,-5),29,Color("4bff84")))
	if m.goal_need(1)<=0:
		goals[1].modulate.a = 0
	countdown = label(panel,"УХОД ЧЕРЕЗ" if m.stage==1 else "ЕЩЁ ЧЕРЕЗ",Vector2(30,223),22,Color("ffc744"))
	label(countdown,"с",Vector2(218,0),22,Color("ffc744"))
	panel.add_child(points)
	points.position = Vector2(205,239)
	panel.add_child(hit_panel)
	strip(hit_panel,Vector2(-243,0),486,58,Color("ffd255"))
	strip(hit_panel,Vector2(-240,0),480,52,Color("0c1228"))
	for msg: String in ["ХВОСТ! -1 БРОНЯ!","МИНА! -1 БРОНЯ!","МЕГА-ТАРАН! -1 БРОНЯ!"]:
		var hit := label(hit_panel,msg,Vector2(-240,-21),31,Color("ffdc51"))
		hit.size = Vector2(480,44)
		hit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hits.append(hit)
	panel.add_child(armor_bar)
	strip(armor_bar,Vector2(-195,0),390,73,Color("240c31ee"))
	boss_title = label(armor_bar,"СТРАЖ" if m.stage==4 else Mission.BOSS[m.sector],Vector2(-183,-33),20,Color("ffce56"))
	rage_label = label(armor_bar,"ЯРОСТЬ!",Vector2(92,-33),20,Color("ff5230"))
	var width: float = 364.0/maxi(1,m.start_armor)
	for i: int in m.start_armor:
		strip(armor_bar,Vector2(-182+i*width,13),width-5,17,Color("542741"))
		armor.append(strip(armor_bar,Vector2(-182+i*width,13),width-5,17,Color("ff495d")))
	armor_bar.add_child(defeated)
	strip(defeated,Vector2(-195,0),390,73,Color("180e28"))
	var victory := label(defeated,"БОСС ПОВЕРЖЕН!",Vector2(-195,-23),34,Color("ffd450"))
	victory.size = Vector2(390,52)
	victory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark = sprite(panel,preload("res://assets/arena/mark.svg"),34,Color.WHITE)
	arrow = sprite(panel,preload("res://assets/arena/arrow.svg"),55,Color("ff896c"))
	panel.add_child(alert)
	strip(alert,Vector2(-279,0),558,92,Color("240f2bf2"))
	var portrait: Sprite2D = sprite(alert,preload("res://assets/portraits/yana.webp"),84,Color.WHITE)
	portrait.position.x = -231
	label(alert,"ЯНА  •  СТРАЖ НА ПОДХОДЕ!" if m.stage==4 else "ЯНА  •  БОСС НА ПОДХОДЕ!",Vector2(-167,-38),25,Color("ffce56"))
	label(alert,"Замани его на мину или подставь хвост!",Vector2(-167,-2),19,Color.WHITE)
	build_task(canvas,m)

func build_task(canvas: Node,m: Mission) -> void:
	canvas.add_child(task_card)
	task_card.visible = false
	var shade := Polygon2D.new()
	shade.polygon = PackedVector2Array([Vector2(-640,-360),Vector2(1920,-360),Vector2(1920,1080),Vector2(-640,1080)])
	shade.color = Color("050c20f2")
	task_card.add_child(shade)
	var frame := Polygon2D.new()
	frame.polygon = PackedVector2Array([Vector2(190,84),Vector2(1090,84),Vector2(1090,636),Vector2(190,636)])
	frame.color = Color("4fffe1")
	task_card.add_child(frame)
	var inner := Polygon2D.new()
	inner.polygon = PackedVector2Array([Vector2(196,90),Vector2(1084,90),Vector2(1084,630),Vector2(196,630)])
	inner.color = Color("0b1c38")
	task_card.add_child(inner)
	task_title = label(task_card,Loc.tf("ЗАДАЧА ЭТАПА %d-%d · %s",[m.sector+1,m.stage+1,Loc.t(Mission.STAGES[m.stage])]),Vector2(238,116),33,Color("ffcb58"))
	for j: int in 2:
		var y := 196+64*j
		task_goal_titles.append(label(task_card,m.goal_title(j),Vector2(244,y),26,Color("8effff")))
		var value := Readout.new(3,0.70,Color("ffbf30"),true)
		value.position = Vector2(430,y+4)
		task_card.add_child(value)
		task_goal_values.append(value)
		task_goal_needs.append(label(task_card,"/"+str(m.goal_need(j)),Vector2(490,y-2),24,Color.WHITE))
		if m.goal_need(j)<=0:
			task_goal_titles[j].modulate.a = 0
			task_goal_needs[j].modulate.a = 0
			value.modulate.a = 0
	task_hint = label(task_card,"КАК ВЫПОЛНИТЬ",Vector2(244,336),22,Color("ffcb58"))
	label(task_card,Mission.TASK_HINTS[m.stage],Vector2(244,372),27,Color.WHITE)
	task_feature = label(task_card,Loc.t("ЛАНДШАФТ БИОМА: ")+Loc.t(Mission.FEATURES[m.sector]),Vector2(244,430),22,Color("b4d7fa"))
	label(task_card,"3★: сохрани 3 сердца, открой яйцо или уложись во время этапа.",Vector2(244,474),20,Color("b4d7fa"))
	strip(task_card,Vector2(440,598),400,76,Color("4fffe1"))
	task_button_label = label(task_card,"ЛЕТИМ!",Vector2(440,572),34,Color("071229"))
	task_button_label.size = Vector2(400,50)
	task_button_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func layout_task(safe: Rect2) -> void:
	var fit: float = minf(safe.size.x/1280.0,safe.size.y/720.0)
	task_card.scale = Vector2.ONE*fit
	task_card.position = safe.get_center()-Vector2(640,360)*fit
	task_hit = Rect2(safe.position+GOALS_PANEL.position,GOALS_PANEL.size)

func task_button_rect() -> Rect2:
	return Rect2(task_card.position+TASK_BUTTON.position*task_card.scale,TASK_BUTTON.size*task_card.scale)

func refresh_task(sim: ArenaPowers, m: Mission) -> void:
	for j: int in 2:
		task_goal_values[j].show_number(maxi(0,m.goal_amount(sim,j)))

func pool_view(group: Mission.Actors, nodes: Array[Sprite2D]) -> void:
	for i: int in nodes.size():
		var on: bool = group.pool.used[i]!=0
		nodes[i].modulate.a = 1.0 if on else 0.0
		if on:
			nodes[i].position = group.xy[i]
			nodes[i].rotation = group.vel[i].angle()

func paint(sim: ArenaPowers, m: Mission, safe: Rect2, radar: Vector2, zoom: float) -> void:
	for t: int in Mission.TURRET_CAP:
		var state := m.turret_state[t] if m.phase<Mission.Phase.BURST else 0
		turrets[t].modulate.a = 1 if state else 0
		turrets[t].rotation = m.turret_angle[t]
		beams[t].rotation = m.turret_angle[t]
		cores[t].rotation = m.turret_angle[t]
		beams[t].scale.y = 18 if state==3 else 5
		beams[t].modulate.a = 1 if state==3 else (0.55+0.18*sin(sim.tick*0.5) if state==2 else 0.0)
		cores[t].modulate.a = 1 if state==3 else 0
	var fight: bool = m.phase==Mission.Phase.FIGHT
	var final := m.phase==Mission.Phase.BURST
	var wave: float = sin(sim.tick*0.19)
	var convoy := m.stage==1
	var rescue := m.escort_carrying or m.escort_waiting
	shrink.position = Vector2(safe.size.x*0.5-160,170)
	shrink.modulate.a = 1 if fight and m.shrink_ticks else 0
	for c: int in cars.size():
		var car := cars[c]
		car.modulate.a = 1 if convoy and c<m.convoy_alive.size() and m.convoy_alive[c] else 0
		if car.modulate.a:
			var segment := 6+c*4
			car.position = m.boss_trail.body[segment]
			car.rotation = (m.boss_trail.body[segment-1]-car.position).angle()
	baby.position = m.escort_pos
	halo.position = m.escort_pos
	baby.modulate.a = 1 if rescue else 0
	halo.modulate.a = (0.8+0.2*wave) if rescue else 0
	portal.position = m.portal_pos
	glow.position = m.portal_pos
	portal.rotation = sim.tick*0.028
	portal.modulate.a = 1 if rescue else 0
	glow.modulate.a = halo.modulate.a
	panel.position = safe.position
	start_banner.size = Vector2(safe.size.x,40)
	start_banner.visible = sim.tick<150
	start_banner.modulate.a = clampf(float(150-sim.tick)/40.0,0.0,1.0)
	alert.position = Vector2(safe.size.x/2,232)
	alert.modulate.a = 1.0 if m.phase==Mission.Phase.SIREN else 0.0
	if m.lives!=prev_lives:
		blink = sim.tick+75
		prev_lives = m.lives
	for i: int in lives.size():
		if i<m.lives:
			lives[i].modulate = Color(1.7,1.7,1.7,0.85+0.15*wave) if blink>sim.tick else Color.WHITE
		else:
			lives[i].modulate = Color(1,0,0,0.40 if i==m.lives and blink>sim.tick+62 else 0.09)
	for i: int in 3:
		hits[i].modulate.a = 1 if m.last_hit==i+1 else 0
		mines[i].modulate.a = 1.0 if fight and i<m.mine_count and not m.mine_cd[i] else 0.0
		mines[i].position = m.mines.point[i]
		mines[i].rotation = sim.tick*0.025
	armor_bar.position = Vector2(safe.size.x*0.5+7,49)
	armor_bar.modulate.a = 1 if fight or final else 0
	defeated.modulate.a = 1 if final else 0
	hit_panel.position = armor_bar.position+Vector2(0,70)
	hit_panel.modulate.a = 1 if final else (minf(1,m.impact_ticks/18.0) if fight else 0)
	rage_label.modulate.a = 1 if m.rage and not final else 0
	boss_title.modulate.a = 0 if final else 1
	for i: int in armor.size():
		armor[i].modulate.a = (0.85+wave*0.15 if m.rage else 1.0) if i<m.armor else 0.0
	var clock_on := (convoy or (m.stage==3 and m.next_egg_ticks>0)) and m.phase==Mission.Phase.GATHER
	countdown.modulate.a = 1 if clock_on else 0
	points.modulate.a = countdown.modulate.a
	points.show_number(ceili((m.convoy_timer if convoy else m.next_egg_ticks)/60.0))
	for j: int in 2:
		var target: int = m.goal_need(j)
		var amount: int = m.goal_amount(sim,j)
		values[j].show_number(mini(amount,target))
		bars[j].scale.x = clampf(float(amount)/maxi(1,target),0.001,1.0)
		bars[j].color = Color("48ff95") if amount>=target else Color("ffbf30")
		ticks[j].modulate.a = 1 if amount>=target and target>0 else 0
	refresh_task(sim,m)
	var target_pos := (m.escort_pos if m.escort_waiting else m.portal_pos) if rescue else m.boss
	var navigate := fight or convoy or rescue
	mark.modulate = Color("49ff91") if rescue else (Color("ffd039") if convoy else Color.WHITE)
	arrow.modulate = mark.modulate if convoy or rescue else Color("ff896c")
	mark.modulate.a = 1 if navigate or final else 0
	mark.position = radar-safe.position-Vector2(67,67)+target_pos*(134.0/4096.0)
	var d: Vector2 = (target_pos-sim.cam_center)*zoom
	var half: Vector2 = safe.size*0.5-Vector2(80,140)
	var ratio: float = maxf(absf(d.x)/half.x,absf(d.y)/half.y)
	arrow.modulate.a = 1.0 if navigate and ratio>1.0 else 0.0
	arrow.position = safe.size*0.5+d/maxf(1,ratio)
	var controls := safe.size-Vector2(226,120)
	if arrow.position.distance_squared_to(controls)<56000:
		arrow.position.y = minf(arrow.position.y,controls.y-142)
	arrow.rotation = d.angle()
	for i: int in Mission.ZONES:
		var state: int = m.zone_state(i,sim.tick)
		if m.sector==4:
			zones[i].modulate = Color("57ff97") if state==2 else (Color("ffd33a") if state==1 else Color("ff4334"))
			zone_marks[i].modulate = zones[i].modulate
		zones[i].modulate.a = 0.17 if state==0 else (0.52+0.48*sin(sim.tick*0.36) if state==1 else 0.88)
		zone_marks[i].modulate.a = zones[i].modulate.a
		zone_active[i].modulate.a = 0.85 if (m.sector==1 and state==2) or state==3 else 0.0
	var trail := m.boss_trail
	RenderingServer.multimesh_set_visible_instances(body_mesh.get_rid(),trail.count if convoy or fight or m.final_ticks>0 else 0)
	if convoy or fight or m.final_ticks>0:
		for j: int in range(1,trail.count+1):
			var pos := trail.body[j]
			var heading := (trail.body[j-1]-pos).angle()
			var scale_value := trail.girth*minf(1,0.64+(trail.count-j)*0.07)
			if m.final_ticks and j*84<=(84-m.final_ticks)*trail.count:
				scale_value = 0.001
			var tint: Color = Color("ff5039") if m.rage else Mission.TINT[m.sector]
			RenderingServer.multimesh_instance_set_color(body_mesh.get_rid(),j-1,Color(2.4,1.7,0.5) if m.final_ticks and (j+sim.tick)%5<3 else (tint if j%3 else tint.lightened(0.35)))
			RenderingServer.multimesh_instance_set_transform_2d(body_mesh.get_rid(),j-1,Transform2D(heading,Vector2.ONE*scale_value,0,pos))
	titan.position = m.boss+(Vector2.from_angle(sim.tick*2.6)*11 if final else Vector2.ZERO)
	aura.position = m.boss
	aura.modulate.a = 0.76+0.24*wave if fight or final else 0
	badge.position = m.boss-Vector2(0,108)
	badge.modulate.a = 1 if fight or final else 0
	titan.rotation = m.angle
	titan.modulate = (Color(6.0,6.0,6.0) if sim.tick%8<4 else Color(3.0,2.1,0.65)) if final else Color.WHITE
	titan.modulate.a = 1.0 if final else (0.6+0.35*wave if m.immunity else 1.0) if fight or convoy else 0.0
	ring.position = m.boss
	ring.modulate.a = 1.0 if fight and m.stun else 0.0
	for i: int in 12:
		var show_ray: bool = m.charges() if i==0 else (m.fires() if i<8 else m.drones())
		rays[i].modulate.a = 0.72+wave*0.27 if fight and m.attack==Mission.Attack.WARN and show_ray else 0.0
		rays[i].position = m.boss
		rays[i].rotation = m.angle if i==0 else m.angle+((i-4)*0.175 if i<8 else (i-9.5)*0.65)
	pool_view(m.ice,ice)
	pool_view(m.lava,lava)
	pool_view(m.swarm,drones)
