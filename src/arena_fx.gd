class_name ArenaFX
extends Node2D

const ROLES: Array[String] = ["Охотник","Собиратель","Гигант"]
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

# Class slots and obstacle types stay fixed across respawns. Bind atlas
# frames before the first draw so visibility changes need no redraw.
func setup_field(sim: Simulation) -> void:
	for k: int in sim.obs_count:
		obstacles[k].position = sim.obs_pos[k]
		obstacles[k].frame = sim.obs_kind[k]
	for i: int in range(1,sim.actors):
		markers[i-1].frame = 3 if sim.trails[i].enemy_class==Trail.EnemyClass.SCOUT else 0

func paint(sim: Simulation, zoom: float) -> void:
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
	crown.position = sim.trails[sim.ranks[0]].body[0]-Vector2(0,51 if sim.ranks[0]==0 else 39)
	target.modulate.a = 1 if sim.event==ArenaPowers.Event.HUNT else 0
	target.position = sim.event_pos
	egg.modulate.a = 1 if sim.event==ArenaPowers.Event.EGG else 0
	gauge.modulate = Color(0.38,1,0.7,egg.modulate.a) if sim.wrapped else Color(1,0.83,0.25,egg.modulate.a)
	egg.position = sim.event_pos
	gauge.position = egg.position
	gauge.material.set_shader_parameter(&"charge",sim.egg_progress/150.0)
	for i: int in tags.size():
		var id := (i+1)%ArenaPowers.AGENTS
		if id==0 or id>=sim.actors:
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
		badge.position = snake.body[0]-Vector2(0,30*snake.girth+(68.0 if sim.ranks[0]==id else 37.0)/zoom)
