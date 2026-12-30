extends Node2D

const PROFILE = preload("res://src/bonus_profile.gd")
const CARD := preload("res://src/perk_card.gd")
const DINO_ART: Array[Texture2D] = [
	preload("res://assets/ui/dino/dino_00_raptor.webp"),preload("res://assets/ui/dino/dino_01_spino.webp"),
	preload("res://assets/ui/dino/dino_02_mosa.webp"),preload("res://assets/ui/dino/dino_03_ptera.webp"),
	preload("res://assets/ui/dino/dino_04_trex.webp"),preload("res://assets/ui/dino/dino_05_trice.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo.webp"),preload("res://assets/ui/dino/dino_07_stego.webp"),
	preload("res://assets/ui/dino/dino_08_brachio.webp"),preload("res://assets/ui/dino/dino_09_diplo.webp")]
# A 256 px owner WebP companion is drawn at 62.4 px in the arena, matching the old 96 px
# vector frame at 0.65. One precomputed scalar keeps paint() allocation-free.
const BUDDY_SCALE := 62.4/256.0
const GEAR := preload("res://assets/arena/gear.svg")
const ORB_MINE := preload("res://assets/arena/orb_mine.svg")
const HALO := preload("res://assets/arena/halo.svg")
const GEM := preload("res://assets/arena/gem.svg")
var gear: Array[Sprite2D] = []
var icons: Array[Sprite2D] = []
var cards: Array[Node2D] = []
var traps: Array[Sprite2D] = []
var rays: Array[Sprite2D] = []
var high := true
var wake: Array[Sprite2D] = []
var orb: Sprite2D
var pulse: Sprite2D
var buddy: Sprite2D
var titles: Array[Label] = []
var modal := CARD.new()
var bar := Node2D.new()

func make(tex: Texture2D,n: int,id: int,parent: Node2D,tint: Color = Color.WHITE) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.hframes = n
	sprite.frame = maxi(0,id)
	sprite.modulate = tint
	parent.add_child(sprite)
	return sprite

func setup(layer: CanvasLayer,b: PROFILE) -> void:
	layer.add_child(bar)
	layer.add_child(modal)
	modal.modulate.a = 0
	for msg: String in CARD.TITLES:
		var title := Label.new()
		title.text = Loc.t(msg)
		title.add_theme_font_size_override("font_size",45)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.size = Vector2(1280,76)
		title.position.y = 63
		title.modulate = Color("ffcb58")
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		modal.add_child(title)
		titles.append(title)
	for i: int in 6:
		var card := CARD.new()
		card.id = i
		modal.add_child(card)
		cards.append(card)
		var icon := make(CARD.ICONS,6,i,bar,Color("ffcf53"))
		icon.scale = Vector2.ONE*0.49
		icons.append(icon)
	for i: int in 9:
		wake.append(make(HALO,1,0,self,GearCatalog.COLORS[b.skin]))
	for i: int in 22:
		var node := make(GEM,1,0,self,Color("ff772a")) if i<16 else make(ORB_MINE,2,1,self)
		node.scale = Vector2.ONE*(19.0/GEM.get_width() if i<16 else 44.0/96.0)
		traps.append(node)
	pulse = make(preload("res://assets/arena/ring.svg"),1,0,self,Color("ffab38"))
	orb = make(ORB_MINE,2,0,self)
	orb.scale = Vector2.ONE*38/96.0
	buddy = make(DINO_ART[clampi(b.companion,0,DINO_ART.size()-1)],1,0,self,Color("ffde70"))
	buddy.scale = Vector2.ONE*BUDDY_SCALE
	buddy.modulate.a = 1.0 if b.companion>=0 else 0.0
	for i: int in 4:
		var piece := make(GEAR,12,b.slots[i],self,Color.WHITE)
		piece.modulate.a = 1 if b.slots[i]>=0 else 0
		gear.append(piece)
	for i: int in 5:
		var bolt := make(preload("res://assets/arena/bolt.svg"),1,0,self,Color("8affff"))
		rays.append(bolt)

func layout(safe: Rect2) -> void:
	bar.position = safe.position+Vector2(53,311)
	modal.scale = Vector2.ONE*minf(safe.size.x/1280,safe.size.y/720)
	modal.position = safe.get_center()-Vector2(640,360)*modal.scale

func show_offer(d: PerkDeck) -> void:
	titles[0].modulate.a = 1 if d.tier==3 else 0
	titles[1].modulate.a = 1 if d.tier==5 else 0
	for i: int in 6:
		var idx := d.choices.find(i)
		cards[i].modulate.a = 0 if idx<0 else 1
		cards[i].position = Vector2(59+397*idx,166)
	modal.modulate.a = 1

func selection(p: Vector2) -> int:
	var local := (p-modal.position)/modal.scale
	for i: int in 3:
		if Rect2(59+397*i,166,367,399).has_point(local):
			return i
	return -1

func paint(s: Simulation) -> void:
	var d := s.deck
	var b := s.bonus
	var t := s.trails[0]
	var p := t.body[0]
	var dir := Vector2.from_angle(t.angle)
	var n := 0
	for i: int in 6:
		var on := (d.mask&(1<<i))!=0
		icons[i].modulate.a = 1 if on else 0
		icons[i].position.x = 53*n
		n += int(on)
	for i: int in 9:
		wake[i].position = t.body[maxi(0,t.count-1-i)]
		wake[i].scale = Vector2.ONE*63*t.girth/HALO.get_width()
		wake[i].modulate.a = 0.28-0.017*i if high else 0
	for i: int in 22:
		var pool := d.fire if i<16 else d.mines
		var idx := i if i<16 else i-16
		traps[i].modulate.a = 1 if pool.pool.used[idx] else 0
		traps[i].position = pool.xy[idx]
		traps[i].rotation = 0.05*s.tick
	orb.position = d.orbit
	orb.modulate.a = 1 if d.mask&32 else 0
	buddy.position = d.buddy
	buddy.scale.x = -BUDDY_SCALE if dir.x<0.0 else BUDDY_SCALE
	pulse.position = d.wave_center
	pulse.scale = Vector2.ONE*2.0*d.wave_size*(1-d.pulse/24.0)/pulse.texture.get_width()
	pulse.modulate.a = d.pulse/24.0
	for i: int in 5:
		rays[i].modulate.a = d.zap/16.0
		if d.zap:
			rays[i].position = p.lerp(d.bolt,(i+0.5)/5.0)
			rays[i].rotation = (d.bolt-p).angle()-PI/2
			rays[i].scale = Vector2(0.55,(p.distance_to(d.bolt)*0.32)/rays[i].texture.get_height())
	var on := b.reach>0 and (s.boosting or s.mega_ticks>0)
	var length := float(b.reach) if on else 49.0*t.girth
	gear[0].position = p+dir*(length*0.52+18*t.girth)
	gear[0].scale = Vector2(length*1.22,56*t.girth)/96
	gear[0].rotation = t.angle
	if b.reach:
		gear[0].modulate = Color(1.35,1.35,1.18) if on else Color.WHITE
	# All four attachments stay in native material colours. Armor sits behind
	# the neck and core on the chest links, clear of the face at body[0].
	gear[1].position = t.body[mini(7,t.count-1)]
	gear[2].position = t.body[t.count-1]
	gear[3].position = t.body[mini(3,t.count-1)]
	for i: int in range(1,4):
		gear[i].scale = Vector2.ONE*t.girth*(0.39+0.05*sin(s.tick*0.13) if i==3 else 0.57)
		gear[i].rotation = (t.body[t.count-2]-gear[i].position).angle() if i==2 else t.angle
