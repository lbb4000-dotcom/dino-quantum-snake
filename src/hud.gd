class_name ArenaHUD
extends Node2D

const CYAN := Color("58f8ff")
const GOLD := Color("ffd963")
const INK := Color("06142eec")
const HUD_CORNER := Vector2(16,30)
const TUTORIAL_TEXTS: Array[String] = [
	"ОБУЧЕНИЕ 1/4 · Веди пальцем слева и собери 5 кристаллов!",
	"ОБУЧЕНИЕ 2/4 · Жми РЫВОК справа и разбей золотой кристалл!",
	"ОБУЧЕНИЕ 3/4 · Подрежь хвост зелёному врагу или съешь его!",
	"ОБУЧЕНИЕ 4/4 · Шкала полна — жми МЕГА-СИЛА!"
]
const TUTORIAL_SUCCESS := "ОТЛИЧНО, КОМАНДИР! Теперь выполни цель этапа!"
var level_value := Readout.new(1,0.8,Color("67fff1"))
var tutorial_labels: Array[Label] = []
var tutorial_success_label := Label.new()
var tutorial_progress := Readout.new(1,0.8,GOLD,true)
var tutorial_box := Rect2()
var tutorial_step := -1
var tutorial_success := false
var tutorial_steered := false
var growth := Polygon2D.new()
var notices: Array[Label] = []
var score := Readout.new(5, 0.69, Color.WHITE,true)
var fps := Readout.new(2, 0.54, CYAN)
var ms := Readout.new(3, 0.54, Color.WHITE)
var ram := Readout.new(3, 0.54, GOLD,true)
var safe := Rect2()
var pilot: PilotInput
var paused: bool = false
var stick := Sprite2D.new()
var thumb := Sprite2D.new()
var target := Sprite2D.new()
var fuel := Polygon2D.new()
var dots: Array[Polygon2D] = []
var resume_box := Rect2()
var monitor := Vector2.ZERO
var radar := Vector2.ZERO
var elapsed: int = 0
var frames: int = 0
var styles: Array[StyleBoxFlat] = []
var style_cursor: int = 0
var exit_box := Rect2()
var debug_hud := false
var graphics_mode := 0
var settings_box := Rect2()
var help_box := Rect2()
var last_rss: int = 0
var page_size_kib: int = 4
var statm_path: String = ""
var status_path: String = ""
var ram_label := Label.new()
var rss_prefix := "VmRSS:".to_ascii_buffer()
var hit_banner := Label.new()
var drive := Label.new()
var drive_value := Readout.new(1,0.60,GOLD,true)
var drive_time := Polygon2D.new()
var drive_plate := Polygon2D.new()
var drive_back := Polygon2D.new()
var cause_labels: Array[Label] = []

func setup(input: PilotInput) -> void:
	pilot = input
	for i: int in 16:
		var style := StyleBoxFlat.new()
		style.set_border_width_all(2)
		style.set_corner_radius_all(20)
		styles.append(style)
	if OS.has_feature("android"):
		var aux: FileAccess = FileAccess.open("/proc/self/auxv",FileAccess.READ)
		if aux:
			for i: int in 64:
				var key: int = aux.get_64() if OS.has_feature("64") else aux.get_32()
				var value: int = aux.get_64() if OS.has_feature("64") else aux.get_32()
				if key==0:
					break
				if key==6 and (value==4096 or value==16384 or value==65536):
					page_size_kib = value>>10
					break
			aux.close()
		statm_path = "/proc/self/statm"
		status_path = "/proc/self/status"
	ram_label.text = Loc.t("МБ")
	ram_label.add_theme_font_size_override("font_size",17)
	ram_label.modulate = GOLD
	ram_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ram_label)
	for item: Node2D in [score, fps, ms, ram, stick, thumb, target]:
		add_child(item)
	stick.texture = preload("res://assets/arena/ring.svg")
	thumb.texture = preload("res://assets/arena/gem.svg")
	thumb.modulate = CYAN
	target.texture = stick.texture
	target.scale = Vector2.ONE * 0.42
	stick.modulate.a = 0.0
	thumb.modulate.a = 0.0
	target.modulate.a = 0.0
	fuel.polygon = PackedVector2Array([Vector2.ZERO, Vector2(114,0), Vector2(114,7), Vector2(0,7)])
	fuel.modulate = GOLD
	fuel.antialiased = false
	add_child(fuel)
	for i: int in Simulation.AGENTS:
		var dot := Polygon2D.new()
		var r := 5.0 if i==0 else 2.5
		dot.polygon = PackedVector2Array([Vector2(-r,-r),Vector2(r,-r),Vector2(r,r),Vector2(-r,r)])
		dot.color = GOLD if i == 0 else Color("ff668b")
		dot.z_index = 1 if i == 0 else 0
		add_child(dot)
		dots.append(dot)
	add_child(level_value)
	growth.polygon = PackedVector2Array([Vector2.ZERO,Vector2(107,0),Vector2(107,7),Vector2(0,7)])
	growth.color = CYAN
	add_child(growth)
	for title: String in ["ХВОСТ ОТКУШЕН!","В КОЛЬЦО! ×2 ЛУТ!"]:
		var notice := Label.new()
		notice.text = Loc.t(title)
		notice.add_theme_font_size_override("font_size",29)
		notice.add_theme_constant_override("outline_size",7)
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.size = Vector2(420,50)
		notice.modulate = Color(GOLD,0)
		notices.append(notice)
		add_child(notice)
	hit_banner.text = Loc.t("-1 УРОВЕНЬ!")
	hit_banner.add_theme_font_size_override("font_size", 32)
	hit_banner.add_theme_color_override("font_color", GOLD)
	hit_banner.modulate.a = 0.0
	hit_banner.add_theme_color_override("font_outline_color",INK)
	hit_banner.add_theme_constant_override("outline_size",7)
	hit_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_banner.size = Vector2(460,45)
	add_child(hit_banner)
	drive.text = Loc.t("ДРАЙВ ×")
	drive.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drive.add_theme_font_size_override("font_size",20)
	drive.add_theme_constant_override("outline_size",5)
	drive.add_theme_color_override("font_color",GOLD)
	drive.modulate.a = 0
	drive_plate.polygon = PackedVector2Array([Vector2(0,0),Vector2(152,0),Vector2(152,46),Vector2(0,46)])
	drive_plate.color = Color("ffd963cc")
	drive_plate.modulate.a = 0
	drive_back.polygon = PackedVector2Array([Vector2(2,2),Vector2(150,2),Vector2(150,44),Vector2(2,44)])
	drive_back.color = Color("071229e6")
	drive_back.modulate.a = 0
	add_child(drive_plate)
	add_child(drive_back)
	add_child(drive)
	drive.add_child(drive_value)
	drive_value.position = Vector2(115,14)
	drive_time.color = GOLD
	drive_time.polygon = PackedVector2Array([Vector2(0,30),Vector2(130,30),Vector2(130,34),Vector2(0,34)])
	drive.add_child(drive_time)
	for reason: String in ArenaPowers.CAUSES:
		var caption_node := Label.new()
		caption_node.text = Loc.t(reason)
		caption_node.position = Vector2(0,42)
		caption_node.size = Vector2(460,40)
		caption_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption_node.add_theme_font_size_override("font_size",26)
		caption_node.add_theme_color_override("font_outline_color",INK)
		caption_node.add_theme_constant_override("outline_size",7)
		caption_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption_node.modulate.a = 0.0
		hit_banner.add_child(caption_node)
		cause_labels.append(caption_node)
	for text: String in TUTORIAL_TEXTS:
		var tip := Label.new()
		tip.text = Loc.t(text)
		tip.add_theme_font_size_override("font_size",18)
		tip.add_theme_color_override("font_color",Color.WHITE)
		tip.add_theme_color_override("font_outline_color",INK)
		tip.add_theme_constant_override("outline_size",5)
		tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.visible = false
		add_child(tip)
		tutorial_labels.append(tip)
	tutorial_success_label.text = Loc.t(TUTORIAL_SUCCESS)
	tutorial_success_label.add_theme_font_size_override("font_size",18)
	tutorial_success_label.add_theme_color_override("font_color",GOLD)
	tutorial_success_label.add_theme_color_override("font_outline_color",INK)
	tutorial_success_label.add_theme_constant_override("outline_size",5)
	tutorial_success_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tutorial_success_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_success_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_success_label.visible = false
	add_child(tutorial_success_label)
	tutorial_progress.visible = false
	add_child(tutorial_progress)
	elapsed = Time.get_ticks_usec()

func set_tutorial(step: int, progress: int, success: bool) -> void:
	var changed: bool = step!=tutorial_step or success!=tutorial_success
	tutorial_step = step
	tutorial_success = success
	if step == 0 and not success:
		tutorial_progress.show_number(clampi(progress,0,9))
	if changed:
		for i: int in tutorial_labels.size():
			tutorial_labels[i].visible = not success and step==i
		tutorial_success_label.visible = success
		tutorial_progress.visible = not success and step==0
		queue_redraw()

func debug(value: bool) -> void:
	debug_hud = value
	fps.visible = value
	ms.visible = value
	report_ram(memory_mb() if value else 0)
	queue_redraw()

func layout(bounds: Rect2) -> void:
	safe = bounds
	debug(debug_hud)
	level_value.position = safe.position+Vector2(82,62)
	growth.position = safe.position+Vector2(26,87)
	for notice: Label in notices:
		notice.position = safe.get_center()-Vector2(210,160)
	drive.position = safe.position+Vector2(388,86)
	drive_plate.position = drive.position+Vector2(-8,-8)
	drive_back.position = drive_plate.position+Vector2(2,2)
	score.position = safe.position + Vector2(178, 70)
	monitor = safe.position + Vector2(safe.size.x-199,195)
	fps.position = monitor + Vector2(-154, 0)
	ms.position = monitor + Vector2(-47, 0)
	ram.position = monitor + Vector2(78, 0)
	ram_label.position = monitor + Vector2(127,-12)
	radar = pilot.pause - Vector2(137,-40)
	fuel.position = pilot.boost + Vector2(-57, 48)
	resume_box = Rect2(safe.get_center()+Vector2(-219,-162),Vector2(438,85))
	settings_box = Rect2(resume_box.position+Vector2(0,100),resume_box.size)
	help_box = Rect2(resume_box.position+Vector2(0,200),resume_box.size)
	exit_box = Rect2(resume_box.position+Vector2(0,300),resume_box.size)
	hit_banner.position = safe.get_center() - Vector2(230,110)
	var box_w: float = minf(720.0,safe.size.x-16.0)
	tutorial_box = Rect2(safe.position.x+(safe.size.x-box_w)*0.5,safe.position.y+84.0,box_w,60.0)
	for tip: Label in tutorial_labels:
		tip.position = tutorial_box.position+Vector2(64,16)
		tip.size = Vector2(tutorial_box.size.x-120,28)
	tutorial_success_label.position = tutorial_box.position+Vector2(64,16)
	tutorial_success_label.size = Vector2(tutorial_box.size.x-76,28)
	tutorial_progress.position = tutorial_box.position+Vector2(tutorial_box.size.x-42,20)
	queue_redraw()

func panel(box: Rect2, tint: Color, edge: Color) -> void:
	var style: StyleBoxFlat = styles[style_cursor]
	style_cursor += 1
	style.bg_color = tint
	style.border_color = edge
	draw_style_box(style, box)

func caption(p: Vector2, width: float, text: String, size: int, tint: Color) -> void:
	draw_string(ThemeDB.fallback_font, p, Loc.t(text), HORIZONTAL_ALIGNMENT_CENTER, width, size, tint)

func _draw() -> void:
	if not pilot:
		return
	style_cursor = 0
	var corner: Vector2 = safe.position + Vector2(16, 30)
	panel(Rect2(corner, Vector2(245, 80)), INK, Color("257d98"))
	caption(corner+Vector2(7,41),43,"УР.",22,Color.WHITE)
	caption(corner+Vector2(79,41),39,"/ 6",22,Color.WHITE)
	draw_rect(Rect2(corner+Vector2(10,57),Vector2(107,7)),Color("345068"))
	draw_texture_rect(preload("res://assets/arena/gem.svg"), Rect2(corner+Vector2(119,23),Vector2(31,31)),false,CYAN)
	if debug_hud:
		panel(Rect2(monitor-Vector2(188,24),Vector2(376,48)),INK,Color("204560"))
		caption(monitor+Vector2(-129,7),50,"FPS",17,CYAN)
		caption(monitor+Vector2(-7,7),42,"мс",17,Color.WHITE)
		draw_circle(monitor+Vector2(-26,8),1.7,Color.WHITE)
	panel(Rect2(radar-Vector2(75,75),Vector2(150,150)),INK,Color("298498"))
	draw_arc(radar,51,0,TAU,48,Color("195473"),1.5,true)
	draw_line(radar-Vector2(68,0),radar+Vector2(68,0),Color("195473"))
	draw_line(radar-Vector2(0,68),radar+Vector2(0,68),Color("195473"))
	var b: Vector2 = pilot.boost
	draw_circle(b,91,Color("09132eea"))
	draw_circle(b,85,Color("ffb530"))
	draw_circle(b,80,Color("ac3026"))
	draw_circle(b-Vector2(0,4),76,Color("e84924"))
	draw_arc(b,79,3.8,5.63,38,Color("fff790"),4,true)
	draw_texture_rect(preload("res://assets/arena/bolt.svg"),Rect2(b-Vector2(25,65),Vector2(50,56)),false)
	caption(b+Vector2(-77,27),154,"РЫВОК",30,Color.WHITE)
	draw_rect(Rect2(b+Vector2(-57,48),Vector2(114,7)),Color("772137"))
	draw_circle(pilot.pause,37,INK)
	draw_arc(pilot.pause,37,0,TAU,48,CYAN,2,true)
	for x: int in [-12,4]:
		draw_rect(Rect2(pilot.pause+Vector2(x,-14),Vector2(8,28)),Color.WHITE)
	if tutorial_step>=0 or tutorial_success:
		panel(tutorial_box,Color("071229e6"),GOLD if tutorial_success else CYAN)
		draw_texture_rect(RadioFeed.FACES[2],Rect2(tutorial_box.position.x+8,tutorial_box.position.y+6,48,48),false)
	if paused:
		panel(Rect2(safe.get_center()-Vector2(252,255),Vector2(504,510)),Color("091833"),CYAN)
		caption(safe.get_center()+Vector2(-220,-191),440,"ПАУЗА",34,Color.WHITE)
		panel(resume_box,GOLD,GOLD)
		caption(resume_box.position+Vector2(0,54),438,"ЛЕТИМ!",33,INK)
		panel(settings_box,INK,CYAN)
		draw_texture_rect(preload("res://assets/arena/gear_ui.svg"),Rect2(settings_box.position+Vector2(65,18),Vector2(48,48)),false)
		caption(settings_box.position+Vector2(0,53),438,"      НАСТРОЙКИ",28,CYAN)
		panel(help_box,INK,CYAN)
		caption(help_box.position+Vector2(0,53),438,"? КАК ИГРАТЬ",28,CYAN)
		panel(exit_box,Color("3a2040"),Color("ff8183"))
		caption(exit_box.position+Vector2(0,53),438,"В МЕНЮ",28,Color.WHITE)

func field_value(data: PackedByteArray, offset: int) -> int:
	var value: int = 0
	for i: int in range(offset,data.size()):
		var c: int = data[i]
		if c == 32 or c == 9:
			if value:
				break
		elif c >= 48 and c <= 57:
			value = value*10+c-48
		else:
			break
	return value

func read_statm(file: FileAccess, page_kib: int = 4) -> int:
	file.seek(0)
	var data: PackedByteArray = file.get_buffer(128)
	for i: int in data.size():
		if data[i]==32 or data[i]==9:
			return roundi(field_value(data,i)*page_kib/1024.0)
	return 0

func memory_mb() -> int:
	if not statm_path.is_empty():
		var f: FileAccess = FileAccess.open(statm_path,FileAccess.READ)
		if f:
			var resident: int = read_statm(f,page_size_kib)
			f.close()
			if resident>0:
				return resident
	if not status_path.is_empty():
		var f: FileAccess = FileAccess.open(status_path,FileAccess.READ)
		if f:
			var data: PackedByteArray = f.get_buffer(8192)
			f.close()
			var matched: int = 0
			for c: int in range(data.size()):
				matched = matched+1 if data[c]==rss_prefix[matched] else 0
				if matched==rss_prefix.size():
					var mib: int = roundi(field_value(data,c+1)/1024.0)
					if mib>0:
						return mib
					break
	return roundi(OS.get_static_memory_usage()/1048576.0)

func report_ram(amount: int) -> void:
	ram.visible = debug_hud and amount>0
	ram_label.visible = debug_hud and amount>0
	if amount>0:
		ram.show_number(mini(amount,999))

func refresh(sim: Simulation) -> void:
	drive.modulate.a = 1 if sim.overdrive>=2 else 0
	drive_plate.modulate.a = drive.modulate.a
	drive_back.modulate.a = drive.modulate.a
	drive_value.show_number(sim.overdrive)
	drive_time.scale.x = maxf(0.001,sim.overdrive_ticks/300.0)
	var hero := sim.trails[0]
	level_value.show_number(hero.level)
	var lo: int = Trail.THRESHOLD[hero.level-1]
	growth.scale.x = 1.0 if hero.level==6 else maxf(0.001,float(hero.mass-lo)/(Trail.THRESHOLD[hero.level]-lo))
	notices[0].modulate.a = 1 if sim.cut_ticks and not sim.ring_ticks else 0
	notices[1].modulate.a = 1 if sim.ring_ticks else 0
	score.show_number(sim.score % 100000)
	hit_banner.modulate.a = minf(1.0,sim.loss_ticks/9.0)
	if sim.loss_ticks>0:
		for i: int in cause_labels.size():
			cause_labels[i].modulate.a = 1.0 if i==sim.cause else 0.0
	if tutorial_step==0 and pilot.steer_id!=PilotInput.NONE:
		tutorial_steered = true
	var hint: bool = (tutorial_step==0 and not tutorial_steered) or (tutorial_step<0 and sim.tick<300 and pilot.anchor==Vector2.ZERO)
	stick.modulate.a = 0.55 if hint else (1.0 if not pilot.tap and pilot.steer_id >= 0 else 0.0)
	thumb.modulate.a = stick.modulate.a
	stick.position = Vector2(safe.position.x+148,safe.end.y-130) if hint else pilot.anchor
	thumb.position = stick.position if hint else pilot.finger
	target.modulate.a = minf(1.0,pilot.marker*5.0) if pilot.tap else 0.0
	target.position = pilot.finger
	fuel.scale.x = maxf(0.001,sim.energy)
	fuel.modulate = CYAN if sim.boosting else GOLD
	for i: int in dots.size():
		if i>=sim.actors:
			dots[i].modulate.a = 0
			continue
		dots[i].position = radar - Vector2(67,67) + sim.trails[i].body[0] * (134.0/Simulation.WORLD)
	if not debug_hud:
		return
	frames += 1
	var now: int = Time.get_ticks_usec()
	if last_rss == 0 or now-last_rss >= 1000000:
		report_ram(memory_mb())
		last_rss = now
	var interval: int = now - elapsed
	if interval >= 500000:
		fps.show_number(mini(99,roundi(frames * 1000000.0 / interval)))
		ms.show_number(mini(999,roundi(interval / (100.0 * frames))))
		
		frames = 0
		elapsed = now
