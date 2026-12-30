class_name ArenaFX
extends Node2D

const ROLES: Array[String] = ["Охотник","Собиратель","Гигант"]
# Floating combat text: one fixed pool of 16 world-space Labels, no nodes are created in battle.
const FLOAT_POOL := 16
const FLOAT_LIFE := 0.85
const FLOAT_POP_TIME := 0.15
const FLOAT_RISE := 84.0
const FLOAT_START_Y := -46.0
const FLOAT_WIDTH := 360.0
const FLOAT_HEIGHT := 48.0
const FLOAT_FONT_SIZE := 30
const FLOAT_RU: Array[String] = ["ХВОСТ!","ХРУМ!","КОЛЬЦО ×2!","−1 БРОНЯ!","БАРЬЕР!","ТУРЕЛЬ!","КУРЬЕР! +25","КЛАД!","УРОВЕНЬ UP!","ВЫБЫЛ!"]
const FLOAT_COLORS: Array[Color] = [Color("ffe35a"),Color("ffae4a"),Color("68f4ff"),Color("ff8b78"),Color("8be9ff"),Color("ffd166"),Color("74ffd2"),Color("ffe35a"),Color("b8ff6c"),Color("ff7892")]
# Sixteen slots, each Label keeps one pre-shaped localized token for the whole battle.
# Extra copies cover events that can fire several times inside one 0.85 s lifetime.
const FLOAT_SLOT_KIND: Array[int] = [0,1,2,3,4,5,6,7,8,9,0,1,2,4,9,9]
var float_labels: Array[Label] = []
var float_texts := PackedStringArray()
var float_age := PackedFloat32Array()
var float_origin := PackedVector2Array()
var float_tint := PackedColorArray()
var float_kind := PackedByteArray()
var ring: Sprite2D
var crown: Sprite2D
var target: Sprite2D
var egg: Sprite2D
var gauge: Sprite2D
var tech: Array[Sprite2D] = []
# Change draw visibility without asking Label to shape text again.
class Tag:
	var label: Node2D
	var visible: bool = true:
		set(value):
			if visible != value:
				visible = value
				RenderingServer.canvas_item_set_visible(label.get_canvas_item(),value)
	func _init(node: Node2D) -> void:
		label = node
var tags: Array[Tag] = []
const PROPS := preload("res://assets/arena/v2_props.svg")
var courier: Sprite2D
const ENEMIES := preload("res://assets/arena/enemies_v2.svg")
var obstacles: Array[Sprite2D] = []
var mines: Array[Sprite2D] = []
var markers: Array[Sprite2D] = []
var nets: Array[Sprite2D] = []
var captures: Array[Sprite2D] = []
var dots: Array[Polygon2D] = []
var levels: Array[Readout] = []
var glow: Sprite2D
var traps: Array[Sprite2D] = []

func icon(tex: Texture2D, width: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.scale = Vector2.ONE*(width/tex.get_width())
	add_child(sprite)
	return sprite

func enemy_icon(frame: int, width: float) -> Sprite2D:
	var item := icon(ENEMIES,width*4)
	item.hframes = 4
	item.frame = frame
	item.modulate.a = 0
	return item

func _ready() -> void:
	for k: int in ArenaPowers.OBSTACLE_CAP:
		var item := icon(preload("res://assets/arena/obstacles.svg"),768)
		item.hframes = 6
		item.modulate.a = 0
		obstacles.append(item)
	for k: int in 12:
		mines.append(enemy_icon(1,62))
	for i: int in 4:
		var chip: Sprite2D = icon(preload("res://assets/arena/capsules.svg"),180)
		chip.hframes = 4
		chip.frame = i
		chip.modulate = ArenaPowers.COLORS[i]
		tech.append(chip)
	ring = icon(preload("res://assets/arena/halo.svg"),116)
	target = icon(preload("res://assets/arena/mark.svg"),100)
	egg = icon(preload("res://assets/arena/egg.svg"),88)
	gauge = icon(preload("res://assets/arena/halo.svg"),144)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/gauge.gdshader")
	gauge.material = mat
	crown = icon(preload("res://assets/arena/crown.svg"),46)
	for i: int in 3:
		var trap := icon(preload("res://assets/arena/mark.svg"),78)
		trap.position = Simulation.TRAPS[i]
		traps.append(trap)
	glow = icon(preload("res://assets/arena/halo.svg"),110)
	courier = icon(PROPS,340)
	courier.hframes = 4
	courier.frame = 2
	for i: int in ArenaPowers.AGENTS:
		var circle := icon(preload("res://assets/arena/halo.svg"),145)
		circle.modulate = Color("53eeff",0)
		captures.append(circle)
		markers.append(enemy_icon(0,82))
		var net := icon(PROPS,384)
		net.hframes = 4
		net.frame = 3
		net.modulate.a = 0
		nets.append(net)
		var anchor := Node2D.new()
		tags.append(Tag.new(anchor))
		add_child(anchor)
		for rim: int in 2:
			var disc := Polygon2D.new()
			var points := PackedVector2Array()
			for j: int in 32:
				points.append(Vector2.from_angle(j*TAU/32)*(21-3*rim))
			disc.polygon = points
			disc.color = Color.WHITE if rim else Color("071830")
			anchor.add_child(disc)
			if rim:
				dots.append(disc)
		var level := Readout.new(1,0.68,Color("071830"),true)
		level.position = Vector2.ZERO
		anchor.add_child(level)
		levels.append(level)
	setup_floats()

# Localize the fixed battle vocabulary once and pre-create every Label of the pool.
# Each Label is shaped exactly once in _ready; battle only animates position, scale and modulate.
func setup_floats() -> void:
	float_texts.resize(FLOAT_RU.size())
	for k: int in FLOAT_RU.size():
		float_texts[k] = Loc.t(FLOAT_RU[k])
	float_age.resize(FLOAT_POOL)
	float_origin.resize(FLOAT_POOL)
	float_tint.resize(FLOAT_POOL)
	float_kind.resize(FLOAT_POOL)
	for i: int in FLOAT_POOL:
		var kind: int = FLOAT_SLOT_KIND[i]
		var tint: Color = FLOAT_COLORS[kind]
		var label := Label.new()
		label.text = float_texts[kind]
		label.size = Vector2(FLOAT_WIDTH,FLOAT_HEIGHT)
		label.pivot_offset = Vector2(FLOAT_WIDTH,FLOAT_HEIGHT)*0.5
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",FLOAT_FONT_SIZE)
		label.add_theme_color_override("font_color",Color("fffdf2"))
		label.add_theme_color_override("font_outline_color",Color("06112b"))
		label.add_theme_constant_override("outline_size",9)
		label.z_index = 4
		label.modulate = Color(tint.r,tint.g,tint.b,0.0)
		add_child(label)
		float_labels.append(label)
		float_age[i] = FLOAT_LIFE
		float_origin[i] = Vector2.ZERO
		float_tint[i] = tint
		float_kind[i] = kind
	warm_floats()

# One silent full-life animation pass through every kind in _ready fills GDScript call caches and Label buffers.
func warm_floats() -> void:
	for k: int in ArenaPowers.FLOAT_KINDS:
		float_spawn(k,Vector2.ZERO)
	for step: int in 60:
		animate_floats(1.0/60.0)
	for i: int in FLOAT_POOL:
		if float_age[i] < FLOAT_LIFE:
			float_age[i] = FLOAT_LIFE
			float_labels[i].modulate.a = 0.0

# A free slot of this kind is taken first; when all its copies are live the oldest is overwritten.
func float_slot_for(kind: int) -> int:
	var oldest: int = -1
	var oldest_age: float = -1.0
	for i: int in FLOAT_POOL:
		if int(float_kind[i]) != kind:
			continue
		var age: float = float_age[i]
		if age >= FLOAT_LIFE:
			return i
		if age > oldest_age:
			oldest_age = age
			oldest = i
	return oldest

func float_spawn(kind: int, at: Vector2) -> int:
	var k: int = clampi(kind,0,ArenaPowers.FLOAT_KINDS-1)
	var slot: int = float_slot_for(k)
	if slot < 0:
		return -1
	var label: Label = float_labels[slot]
	var tint: Color = float_tint[slot]
	float_origin[slot] = at
	float_age[slot] = 0.0
	label.scale = Vector2(0.70,0.70)
	label.position = Vector2(at.x-FLOAT_WIDTH*0.5,at.y-FLOAT_HEIGHT*0.5+FLOAT_START_Y)
	label.modulate = Color(tint.r,tint.g,tint.b,1.0)
	return slot

func animate_floats(dt: float) -> void:
	for i: int in FLOAT_POOL:
		var age: float = float_age[i]
		if age >= FLOAT_LIFE:
			continue
		var label: Label = float_labels[i]
		age += dt
		if age >= FLOAT_LIFE:
			float_age[i] = FLOAT_LIFE
			label.modulate.a = 0.0
			continue
		float_age[i] = age
		var u: float = age / FLOAT_LIFE
		var inv: float = 1.0 - u
		var rise: float = FLOAT_RISE * (1.0 - inv*inv)
		var tint: Color = float_tint[i]
		label.position = Vector2(float_origin[i].x-FLOAT_WIDTH*0.5,float_origin[i].y-FLOAT_HEIGHT*0.5+FLOAT_START_Y-rise)
		var pop: float = 1.0
		if age < FLOAT_POP_TIME:
			var p: float = age / FLOAT_POP_TIME
			pop = 0.70 + 0.30*p + 0.22*sin(PI*p)
		label.scale = Vector2(pop,pop)
		label.modulate = Color(tint.r,tint.g,tint.b,clampf(inv,0.0,1.0))

func drain_floats(sim: Simulation) -> void:
	var pending: int = mini(sim.fx_count,ArenaPowers.FX_QUEUE_CAP)
	for j: int in pending:
		var index: int = (sim.fx_head+j) % ArenaPowers.FX_QUEUE_CAP
		float_spawn(sim.fx_kind[index],sim.fx_pos[index])
	if pending > 0:
		sim.fx_clear()

# Class slots and obstacle types stay fixed across respawns. Bind atlas
# frames before the first draw so visibility changes need no redraw.
func setup_field(sim: Simulation) -> void:
	for k: int in sim.obs_count:
		obstacles[k].position = sim.obs_pos[k]
		obstacles[k].frame = sim.obs_kind[k]
	for i: int in range(1,sim.actors):
		markers[i-1].frame = 3 if sim.trails[i].enemy_class==Trail.EnemyClass.SCOUT else 0

func paint(sim: Simulation, zoom: float, dt: float = 0.0) -> void:
	animate_floats(dt)
	drain_floats(sim)
	var pulse := 1.1+0.22*sin(sim.tick*0.095)
	for k: int in sim.obs_count:
		var item := obstacles[k]
		var offset := (sim.obs_pos[k]-sim.cam_center).abs()
		if sim.obs_alive[k] and offset.x<sim.cam_half.x+80 and offset.y<sim.cam_half.y+80:
			item.modulate = Color(pulse,pulse,pulse) if item.frame==5 else Color.WHITE
		else:
			item.modulate.a = 0
	for k: int in 12:
		mines[k].modulate.a = 1 if sim.enemy_mines.pool.used[k] else 0
		mines[k].position = sim.enemy_mines.xy[k]
	courier.position = sim.courier_pos
	courier.rotation = sim.courier_vel.angle()
	courier.modulate.a = 1 if sim.courier_ticks else 0
	var hero: Trail = sim.trails[0]
	var n: int = 0
	var factor: float = hero.girth*(1.48 if sim.mega_ticks else 1.0)
	for i: int in 3:
		traps[i].modulate.a = (0.85+0.15*sin(sim.tick*0.16)) if not sim.mission and sim.tick>=sim.trap_ready[i] else 0
		traps[i].rotation = sim.tick*0.03
	glow.position = hero.body[0]
	glow.scale = Vector2.ONE*factor*0.75
	glow.modulate = Color("ffcd36") if hero.level>=6 else Color("4bffed")
	glow.modulate.a = (0.8+0.2*sin(sim.tick*0.16)) if hero.level>=4 else 0.0
	for i: int in 4:
		tech[i].modulate.a = 1 if sim.modules[i] else 0
		if sim.modules[i]:
			tech[i].position = hero.body[mini(hero.count-1,3+3*n)]
			tech[i].scale = Vector2.ONE*0.47*factor
			n += 1
	ring.position = hero.body[0]
	ring.scale = Vector2.ONE*0.91*factor
	ring.modulate = Color("ffac32") if sim.mega_ticks else Color("fff489")
	if not sim.mega_ticks and not sim.modules[ArenaPowers.Module.SHIELD]:
		ring.modulate = Color(0.35,0.93,1.0,0.65 if hero.grace>0 else 0.0)
	var crowned: int = sim.arena_champion if sim.arena_champion>=0 else sim.ranks[0]
	if crowned>=0 and crowned<sim.actors:
		crown.position = sim.trails[crowned].body[0]-Vector2(0,54+4.0*sin(sim.tick*0.18) if crowned==sim.arena_champion else (51 if crowned==0 else 39))
		crown.modulate = Color(1.15,1.05,0.78,1.0) if crowned==sim.arena_champion else Color.WHITE
	else:
		crown.modulate.a = 0
	target.modulate.a = 1 if sim.event==ArenaPowers.Event.HUNT else 0
	target.position = sim.event_pos
	egg.modulate.a = 1 if sim.event==ArenaPowers.Event.EGG else 0
	gauge.modulate = Color(0.38,1,0.7,egg.modulate.a) if sim.wrapped else Color(1,0.83,0.25,egg.modulate.a)
	egg.position = sim.event_pos
	gauge.position = egg.position
	gauge.material.set_shader_parameter(&"charge",sim.egg_progress/150.0)
	for i: int in tags.size():
		var id := (i+1)%ArenaPowers.AGENTS
		if id==0 or id>=sim.actors or not sim.is_active(id):
			markers[i].modulate.a = 0
			tags[i].visible = false
			captures[i].modulate.a = 0
			nets[i].modulate.a = 0
			continue
		var snake: Trail = sim.trails[id]
		var marker := markers[i]
		var shield := snake.enemy_class==Trail.EnemyClass.SHIELDED
		var scout := snake.enemy_class==Trail.EnemyClass.SCOUT and hero.level>snake.level
		marker.modulate.a = 1 if shield or scout else 0
		if shield or scout:
			marker.rotation = snake.angle if shield else 0.0
			marker.position = snake.body[0]+Vector2.from_angle(snake.angle)*snake.hit_radius if shield else snake.body[0]
		captures[i].position = snake.body[0]
		nets[i].position = snake.body[0]
		nets[i].modulate.a = 1 if snake.trapped else 0
		nets[i].scale = Vector2.ONE*lerpf(1.35,0.72,snake.trap_ratio)
		captures[i].modulate.a = 0.7+0.3*sin(sim.tick*0.18) if snake.trapped else 0
		var delta: Vector2 = (snake.body[0]-sim.cam_center).abs()
		tags[i].visible = delta.x<=sim.cam_half.x and delta.y<=sim.cam_half.y
		if not tags[i].visible:
			continue
		var badge := tags[i].label
		levels[i].show_number(snake.level)
		dots[i].modulate = Color("35e67a") if hero.level>snake.level else (Color("ff465a") if snake.level>hero.level else Color("ffe98a"))
		badge.scale = Vector2.ONE/zoom
		badge.position = snake.body[0]-Vector2(0,30*snake.girth+(68.0 if (sim.ranks[0]==id or sim.arena_champion==id) else 37.0)/zoom)
