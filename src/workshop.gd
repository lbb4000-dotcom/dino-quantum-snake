extends "res://src/meta_screen.gd"
const G = preload("res://src/gear_catalog.gd")
# Batch 4: ten owner-painted RGBA dinosaur portraits. Dino Base draws only these WebP textures;
# the old 96 px vector atlas is not loaded by this screen or referenced by its drawing code.
const DINO_ART := [
	preload("res://assets/ui/dino/dino_00_raptor.webp"),preload("res://assets/ui/dino/dino_01_spino.webp"),
	preload("res://assets/ui/dino/dino_02_mosa.webp"),preload("res://assets/ui/dino/dino_03_ptera.webp"),
	preload("res://assets/ui/dino/dino_04_trex.webp"),preload("res://assets/ui/dino/dino_05_trice.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo.webp"),preload("res://assets/ui/dino/dino_07_stego.webp"),
	preload("res://assets/ui/dino/dino_08_brachio.webp"),preload("res://assets/ui/dino/dino_09_diplo.webp")]
# Variant A illustrated UI pool. Equipment and rewards use these RGBA WebP textures directly;
# the legacy gear.svg atlas is no longer part of Workshop, medals or reward presentation.
const GEAR_ART := [
	preload("res://assets/ui/gear_00_fangs.webp"),preload("res://assets/ui/gear_01_cryo.webp"),
	preload("res://assets/ui/gear_02_blade.webp"),preload("res://assets/ui/gear_03_carbon.webp"),
	preload("res://assets/ui/gear_04_ankylo.webp"),preload("res://assets/ui/gear_05_aegis.webp"),
	preload("res://assets/ui/gear_06_raptor.webp"),preload("res://assets/ui/gear_07_turbine.webp"),
	preload("res://assets/ui/gear_08_supernova.webp"),preload("res://assets/ui/gear_09_greed.webp"),
	preload("res://assets/ui/gear_10_magnet.webp"),preload("res://assets/ui/gear_11_metatron.webp")]
const TALENT_ART := [
	preload("res://assets/ui/talent_0_length.webp"),preload("res://assets/ui/talent_1_dash.webp"),
	preload("res://assets/ui/talent_2_magnet.webp"),preload("res://assets/ui/talent_3_charge.webp"),
	preload("res://assets/ui/talent_4_guard.webp"),preload("res://assets/ui/talent_5_coins.webp")]
const CHEST_ART := [preload("res://assets/ui/chest_common.webp"),preload("res://assets/ui/chest_gold.webp")]
const RELIC_ART_SIZE := 206.0
const REVEAL_ART_SIZE := 208.0
const PRIZE_ART_SIZE := 200.0
const SLOT_ART_SIZE := 36.0
const CELL_ART_SIZE := 76.0
const SERPENT_TEXTURE := preload("res://assets/ui/hangar_dino.webp")
const SKIN_SHADER := preload("res://src/skin.gdshader")
# The artistic sprite owns the central band of DIAGRAM. Its full 640x415 texture is scaled uniformly
# into this rectangle: 8 px clear of the upper cards and 8 px clear of the lower cards.
const SERPENT_RECT := Rect2(55,292,438,284)
# Compact full-colour skin previews: 68 px tall preserves the 640x415 art ratio (about
# 105 px wide). Centred at y=40 the sprite occupies card y=6..74, inside the upper preview
# zone and above the full ascent box of the title baseline at y=100, far from the price.
const SKIN_PREVIEW_HEIGHT := 68.0
const SKIN_PREVIEW_CENTER_Y := 40.0
const EQUIP := Rect2(526,612,222,60)
const BOOST := Rect2(758,612,226,60)
const MERGE := Rect2(994,612,242,60)
const DREAM := Rect2(854,196,204,34)
const LEFT := Rect2(1088,196,42,34)
const RIGHT := Rect2(1194,196,42,34)
const PET_SIDE := 128.0
const PET_COLS := 5
const PET_X := 40.0
const PET_Y := 124.0
const PET_W := 232.0
const PET_H := 182.0
const PET_STEP_X := 242.0
const PET_STEP_Y := 190.0
const PET_LOCKED := Color(0.14,0.20,0.28,0.72)
const PET_FRAME := Rect2(48,508,1184,188)
const PET_ART := Vector2(112,602)
const PET_ART_SIDE := 92.0
const PET := Rect2(936,570,266,64)
const OKAY := Rect2(406,512,468,75)
const TABS := ["АРСЕНАЛ","СУНДУКИ","ТАЛАНТЫ","СКИНЫ"]
const DIAGRAM := Rect2(32,196,484,476)
const DETAIL := Rect2(526,496,710,108)
const NOTICE := Rect2(200,680,880,32)
# Gold update pill shares the Dino Base top bar with the pinned HANGAR_BACK control: Back at
# x=812..996, the compact notification to its right at x=1010..1236 (same 54 px header band).
const UPDATE_PILL := Rect2(1010,52,226,38)
# [nose, armor, tail, core] on the owner's painted sprite. Coordinates are in the 1280x720 layout;
# each path is start -> knee -> anchor with a vertical first lead and an exact 45-degree diagonal.
const SLOT_ANCHORS: Array[Vector2] = [Vector2(470,398),Vector2(219,427),Vector2(77,473),Vector2(381,512)]
const SLOT_STARTS: Array[Vector2] = [Vector2(482,284),Vector2(190,284),Vector2(100,584),Vector2(398,584)]
const SLOT_KNEES: Array[Vector2] = [Vector2(482,386),Vector2(190,398),Vector2(100,496),Vector2(398,529)]
var tab := 0
var selected := 0
var animal := 0
var gallery := false
var reveal := -1
var flash := 0.0
var notice := ""
var drag_index := -1
var drag_active := false
var drag_start := Vector2.ZERO
var drag_pos := Vector2.ZERO
var hover_slot := -1
var serpent_sprite: Sprite2D = null
var serpent_material: ShaderMaterial = null
var arsenal_overlay: Node2D = null
var updater := preload("res://src/update_manager.gd").new()

func update_pill_text() -> String:
	if not updater.update_available or updater.available_version.is_empty():
		return ""
	return Loc.tf("ОБНОВЛЕНИЕ v%s ›",[updater.available_version])

# Compact clickable gold pill in the Dino Base top bar; clear of title, cards, back and footer.
func update_pill_view() -> void:
	var text: String = update_pill_text()
	if text.is_empty():
		return
	panel(UPDATE_PILL,GOLD,Color("fff2b0"),19,false)
	line(text,UPDATE_PILL.position.x+12,UPDATE_PILL.get_center().y+19*0.34,UPDATE_PILL.size.x-24,19,INK)

func reset_shop() -> void:
	clear_drag()
	tab = 0
	page = 0
	selected = maxi(0,save.data.inventory.size()-1)
	hover_slot = -1
	page = selected/8
	gallery = false
	reveal = -1
	animal = maxi(0,save.data.active_companion)
	notice = ""

func tab_box(j: int) -> Rect2:
	return Rect2(32+304*j,125,292,60)

func cell(j: int) -> Rect2:
	return Rect2(526+(j%4)*180,238+floori(j/4.0)*130,170,120)

func socket(j: int) -> Rect2:
	# Four 208x60 cards: 28 px outer insets on every side of DIAGRAM, equal 12 px column gap.
	match j:
		0: return Rect2(280,224,208,60)
		1: return Rect2(60,224,208,60)
		2: return Rect2(60,584,208,60)
		_: return Rect2(280,584,208,60)

func training(j: int) -> Rect2:
	return Rect2(51+(j%3)*396,204+floori(j/3.0)*188,377,172)

func talent_button(j: int) -> Rect2:
	var r := training(j)
	# Compact purchase affordance: gold when affordable, outlined pale when short on coins.
	return Rect2(r.position.x+233,r.position.y+110,132,48)

func skin_box(j: int) -> Rect2:
	return Rect2(52+j%4*297,206+floori(j/4.0)*181,278,162)

func chest_box(j: int) -> Rect2:
	return Rect2(75+586*j,198,544,446)

func chest_button(j: int) -> Rect2:
	var r := chest_box(j)
	# Below the always-visible key counter, drop odds and XP/pity lines with breathing room.
	# Measured with Godot's real fallback font at 60 Hz: every glyph box is separated.
	return Rect2(r.position.x+48,r.position.y+CHEST_BUTTON_DY,448,64)

# DEF-19 chest UI geometry, relative to each 544x446 chest card. Baselines are placed from the
# real Noto fallback-font ascenders/descenders (23 px -> 25/7, 22 px -> 24/7): key counter box
# 259..291, drop odds 297..329, XP/pity 332..363, button 372..436. Footer glyph boxes sit below
# the cards (bottom 644): Relics 646..673 and key-source hint 677..703, with zero intersections.
const CHEST_KEY_DY := 284.0
const CHEST_ODDS_DY := 322.0
const CHEST_PITY_DY := 356.0
const CHEST_BUTTON_DY := 372.0
const CHEST_FOOTER_RELICS_Y := 667.0
const CHEST_FOOTER_KEYS_Y := 697.0
const CHEST_FOOTER_RELICS_PX := 19
const CHEST_FOOTER_KEYS_PX := 18
const CHEST_KEYS_RU := "Ключи дают награды за звёзды, кубки, дела Базы, 5/10/15/20 ур. Пилота и 3 победы в Турнире"

func chest_key_line(free: int, _gold: bool = false) -> String:
	# Key stock is always shown on every chest card, coloured by ownership in chests().
	if free>0:
		return Loc.tf("Ключей: %d (бесплатно)",[free])
	return Loc.t("Ключей: 0")

func relic_box(j: int) -> Rect2:
	# Below the gallery Back control: four large displays with 206 px gear art above name/perk/recipe.
	return Rect2(48+j*302,244,282,440)

func gear_texture(id: int) -> Texture2D:
	return GEAR_ART[clampi(id,0,GEAR_ART.size()-1)] as Texture2D

func draw_gear_art(id: int, center: Vector2, side: float) -> void:
	draw_texture_rect(gear_texture(id),Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false)

func pet_box(j: int) -> Rect2:
	return Rect2(PET_X+(j%PET_COLS)*PET_STEP_X,PET_Y+floori(j/float(PET_COLS))*PET_STEP_Y,PET_W,PET_H)

func dino_art(j: int) -> Texture2D:
	return DINO_ART[clampi(j,0,DINO_ART.size()-1)] as Texture2D

func dino_owned(d: Dictionary, j: int) -> bool:
	return j>=0 and j<10 and (int(d.rescued_mask)&(1<<j))!=0

func dino_active(d: Dictionary, j: int) -> bool:
	return dino_owned(d,j) and int(d.active_companion)==j

func dino_action_text(d: Dictionary, j: int) -> String:
	if dino_owned(d,j):
		return Loc.t("В БОЮ") if dino_active(d,j) else Loc.t("ВЫБРАТЬ В БОЙ")
	if j<5:
		return Loc.tf("Победи босса %d-6",[j+1])
	# DEF-20: egg dinosaurs arrive season by season, one per Golden Egg.
	return Loc.tf("Яйцо в Сезоне %d",[j-4])

func dino_condition_text(j: int) -> String:
	# Full, unwrapped condition shown on the Dino Base card and inspector.
	return Loc.tf("Яйцо / Сезон %d",[j-4]) if j>=5 else Loc.tf("Босс %d-6",[j+1])

func dino_condition_lines(j: int) -> PackedStringArray:
	var condition: String = dino_condition_text(j)
	if j>=5:
		# Two tidy centred rows inside the 80 px locked-card column: "Яйцо /" + "Сезон N".
		var parts := condition.split(" / ",false)
		if parts.size()==2:
			return PackedStringArray([parts[0]+" /",parts[1]])
	return condition.split(" ",false)

func draw_pet_lock(center: Vector2) -> void:
	# Small padlock badge in the free upper-right corner of a locked card.
	draw_circle(center,15.0,Color("10263e"))
	draw_arc(center,14.0,0,TAU,24,Color("8ca9c8"),1.4,true)
	draw_arc(center+Vector2(0,-3),5.1,PI,TAU,14,Color("c4d8ee"),2.3,true)
	draw_rect(Rect2(center+Vector2(-7.0,-2.0),Vector2(14.0,11.0)),Color("bcd2e8"))
	draw_circle(center+Vector2(0,3.0),1.8,Color("10263e"))
	draw_line(center+Vector2(0,3.5),center+Vector2(0,6.5),Color("10263e"),1.6,true)

func wrapped_name(text: String, width: float, font_size: int) -> Array[String]:
	var rows: Array[String] = []
	var current := ""
	for word: String in text.split(" "):
		var trial: String = word if current.is_empty() else current+" "+word
		if current.is_empty() or ThemeDB.fallback_font.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=width:
			current = trial
		else:
			rows.append(current)
			current = word
	if not current.is_empty():
		rows.append(current)
	if rows.size()>2:
		var merged: Array[String] = [rows[0],rows[1]]
		for i: int in range(2,rows.size()):
			merged[1] += " "+rows[i]
		return merged
	return rows

func selected_slot() -> int:
	if selected<0 or selected>=save.data.inventory.size():
		return -1
	return G.slot_of(save.data.inventory[selected])

func equip_action_text(d: Dictionary, index: int) -> String:
	if index<0 or index>=d.inventory.size() or not G.valid(d.inventory[index]):
		return Loc.t("НАДЕТЬ")
	var item: Dictionary = d.inventory[index]
	var slot: int = G.slot_of(item)
	if int(d.equipped[slot])==index:
		return Loc.t("СНЯТЬ")
	var other: Variant = d.inventory[int(d.equipped[slot])] if int(d.equipped[slot])>=0 and int(d.equipped[slot])<d.inventory.size() else null
	if G.valid(other):
		return Loc.tf("ЗАМЕНИТЬ: %s",[Loc.t(G.TYPE[slot])])
	return Loc.tf("НАДЕТЬ: %s",[Loc.t(G.TYPE[slot])])

func slot_callout(j: int) -> PackedVector2Array:
	return PackedVector2Array([SLOT_STARTS[j],SLOT_KNEES[j],SLOT_ANCHORS[j]])

func draw_blueprint() -> void:
	panel(DIAGRAM,Color("07142b"),Color("2c6388"),22)
	for gx: int in range(68,510,44):
		draw_line(Vector2(gx,DIAGRAM.position.y+36),Vector2(gx,DIAGRAM.end.y-8),Color(0.24,0.58,0.78,0.07),1.0)
	for gy: int in range(252,674,40):
		draw_line(Vector2(DIAGRAM.position.x+12,gy),Vector2(DIAGRAM.end.x-12,gy),Color(0.24,0.58,0.78,0.07),1.0)
	# Leave the upper-left brace its own quiet corner; the heading still clears the drag hint.
	line("СХЕМА ДИНО-ЗМЕЯ",60,218,286,22,GOLD,true)
	line("ПЕРЕТАЩИ НА СЛОТ",326,218,164,13,CYAN,false)

func merge_action_text(d: Dictionary, index: int) -> String:
	if index<0 or index>=d.inventory.size() or not G.valid(d.inventory[index]):
		return Loc.t("СЛИЯНИЕ (1/3)")
	var item: Dictionary = d.inventory[index]
	if int(item.rarity)>=3:
		return Loc.t("МАКС. РАНГ")
	var copies: int = G.group(d,index).size()
	if copies>=3:
		return Loc.t("СЛИЯНИЕ 3→1!")
	return Loc.tf("СЛИЯНИЕ (%d/3)",[copies])

func draw_inventory_cell(j: int, k: int, item: Dictionary, pulse: float) -> void:
	var d := save.data
	var r := cell(j)
	var x: float = r.position.x
	var y: float = r.position.y
	var slot: int = G.slot_of(item)
	var slot_color: Color = G.SLOT_COLORS[slot]
	var rarity: Color = G.TINT[int(item.rarity)]
	var chosen: bool = k==selected
	var equipped: bool = k in d.equipped
	var glow: float = 0.12+0.07*pulse if chosen else 0.055
	# Bag cells are dense working cards: no corner braces on either frame, so the type plaque,
	# illustration and stat rails own all of their pixels.
	panel(r.grow(3.0),Color(rarity,glow),Color(rarity,0.74 if chosen else 0.30),17,false)
	panel(r,INK.lerp(rarity,0.20 if chosen else 0.075),rarity,14,false)
	if chosen:
		draw_rect(r.grow(1.3),Color("fff3b0").lerp(Color.WHITE,0.35*pulse),false,2.2)
	panel(Rect2(x+7,y+7,77,23),slot_color,slot_color,10,false)
	line(G.TYPE[slot],x+10,y+23,71,16,Color("061229"),true)
	# Illustrated 256px gear asset fitted cleanly into the left rail of the 170x120 bag cell.
	draw_circle(Vector2(x+45,y+76),35,Color(rarity,0.075))
	draw_texture_rect(gear_texture(int(item.id)),Rect2(x+45-CELL_ART_SIZE*0.5,y+76-CELL_ART_SIZE*0.5,CELL_ART_SIZE,CELL_ART_SIZE),false)
	draw_line(Vector2(x+86,y+39),Vector2(x+86,y+107),Color(rarity,0.18),1.0,true)
	# Open Sans SemiBold 20 px renders "Ур.N" 43 px wide. It ends at x+134, while the equipped
	# medallion starts at x+139.5: a measured 5.5 px gap keeps the level and green tick apart.
	line(Loc.t("Ур.")+str(int(item.level)),x+91,y+66,54,20,FONT_COLOR,true)
	if equipped:
		draw_circle(Vector2(x+150,y+59),10.5,Color("0d3327"))
		draw_arc(Vector2(x+150,y+59),10.0,0,TAU,20,Color("62ff9c"),1.4,true)
		line("✓",x+140,y+66,20,20,Color("62ff9c"))
	if G.stronger(d,k):
		draw_circle(Vector2(x+147,y+19),13.0,Color("103d2a"))
		draw_arc(Vector2(x+147,y+19),12.0,0,TAU,24,Color("62ff9c"),1.4,true)
		line("▲",x+135,y+26,24,17,Color("74ffae"))
	line(Loc.t(G.RANK[int(item.rarity)]),x+91,y+88,70,14,rarity,true)
	line("★".repeat(int(item.rarity)+1),x+91,y+109,70,18,rarity,true)

func arsenal() -> void:
	var d := save.data
	var pulse: float = 0.5+0.5*sin(float(Time.get_ticks_msec())*0.006)
	button(DREAM,"‹ К АРСЕНАЛУ" if gallery else "РЕЛИКВИИ ›",GOLD,false,18)
	if gallery:
		clear_drag()
		# RELICS: four legendary exhibits with large 206 px illustrated gear WebPs and the same
		# unlock recipe that the bag and chests use. No vector equipment glyphs remain here.
		for j: int in 4:
			var id := 2+3*j
			var r := relic_box(j)
			var x := r.position.x
			var y := r.position.y
			panel(r.grow(3.0),Color(GOLD,0.075),Color(GOLD,0.42),23)
			panel(r,Color("07142b").lerp(GOLD,0.075),Color(GOLD,0.70),21)
			var halo := Vector2(x+141,y+126)
			draw_circle(halo,100,Color(GOLD,0.075))
			draw_arc(halo,105,PI*0.12,PI*0.88,36,Color(GOLD,0.30),1.6,true)
			draw_arc(halo,116,PI*1.10,PI*1.90,36,Color(CYAN,0.20),1.4,true)
			draw_gear_art(id,halo,RELIC_ART_SIZE)
			draw_line(Vector2(x+34,y+254),Vector2(x+248,y+254),Color(GOLD,0.28),1.0,true)
			line(G.NAMES[id],x+10,y+286,262,25,GOLD)
			line(["Режет лёд и дронов","Сердце и волна","Мини-мины при рывке","Волна и +1,5 с Мега"][j],x+9,y+323,264,22,FONT_COLOR)
			line(["35★ или золотой","1000 кубков дают эпик","65★ или золотой сундук","1500 кубков"][j],x+9,y+362,264,22,CYAN)
			line(["На легенде ест равных","Слей 3 эпика в легенду","Или слей 3 эпика","Или золотой сундук"][j],x+9,y+393,264,20,PALE)
			line("ЛЕГЕНДАРНАЯ РЕЛИКВИЯ",x+9,y+421,264,14,GOLD)
		return
	var slot: int = selected_slot()
	var dragging: bool = drag_active and drag_index>=0 and drag_index<d.inventory.size() and G.valid(d.inventory[drag_index])
	var dragging_valid: bool = dragging and G.slot_of(d.inventory[drag_index])==hover_slot
	var active_slot: int = hover_slot if dragging_valid else slot
	draw_blueprint()
	line("СУМКА МАСТЕРА",526,223,300,24,GOLD,true)
	button(LEFT,"‹",CYAN,false,34)
	button(RIGHT,"›",CYAN,false,34)
	if not d.inventory.is_empty():
		line("%d / %d"%[page+1,ceili(d.inventory.size()/8.0)],1130,222,64,19,PALE)
	if d.inventory.is_empty():
		line("Первый предмет ждёт в сундуке!",542,322,676,32,GOLD,true)
		line("Заработай монеты в бою или забери награды за звёзды и кубки.",542,370,676,24,PALE,true)
		return
	for j: int in 8:
		var k := page*8+j
		if k>=d.inventory.size():
			break
		var cell_item: Variant = d.inventory[k]
		if G.valid(cell_item):
			draw_inventory_cell(j,k,cell_item,pulse)
	var item: Variant = d.inventory[selected]
	if not G.valid(item):
		return
	var c: Color = G.TINT[int(item.rarity)]
	var cost: int = G.cost(item)
	var ready: bool = G.group(d,selected).size()==3
	panel(DETAIL,Color("0a1a34"),Color(c,0.62),16)
	# Clear the compact DETAIL braces by a full heading indent on both RU and EN names.
	line(G.NAMES[item.id],556,524,666,28,c,true)
	line(Loc.tf("%s   •   Ур. %d / 5   •   %s",[Loc.t(G.RANK[int(item.rarity)]),int(item.level),Loc.t(G.TYPE[slot])]),540,549,682,20,G.SLOT_COLORS[slot],true)
	line(G.detail(item),540,573,682,19,FONT_COLOR,true)
	var comparison: String = G.compare_item(d,selected)
	if comparison.is_empty():
		line("Нажми или перетащи модуль на слот змея",540,595,682,17,PALE,true)
	else:
		line(comparison,540,595,682,17,Color("ff8795") if comparison.ends_with("▼") else CYAN,true)
	button(EQUIP,equip_action_text(d,selected),CYAN,true,23)
	button(BOOST,Loc.t("УЛУЧШИТЬ · ")+str(cost) if cost>0 else Loc.t("МАКС. УРОВЕНЬ"),GOLD if cost>0 and d.coins>=cost else PALE,false,22)
	button(MERGE,merge_action_text(d,selected),GOLD if ready else PALE,ready,23)

func chest_text(free: int, gold: bool) -> String:
	return Loc.t("ОТКРЫТЬ КЛЮЧОМ ×")+str(free) if free else Loc.t("ОТКРЫТЬ · 500" if gold else "ОТКРЫТЬ · 200")

func open_chest(gold: bool, roll: int = -1) -> bool:
	var index: int = save.chest(gold,roll)
	if index < 0:
		notice = "Недостаточно монет"
		return false
	reveal = index
	save.save()
	sound.play_cue(ArenaPowers.Sound.CHEST_OPEN)
	var item: Dictionary = save.data.inventory[index]
	if int(item.rarity) >= 2:
		music.play_jingle(MusicRack.Track.JINGLE_CHEST)
		celebrate_fireworks(3)
	flash = 1.0
	create_tween().tween_method(animate,1.0,0.0,0.45)
	return true

func chests() -> void:
	var d := save.data
	for j: int in 2:
		var r := chest_box(j)
		var x := r.position.x
		var y := r.position.y
		var c := GOLD if j else CYAN
		panel(r,Color("07142b").lerp(c,0.075),Color(c,0.82),23)
		line("ЗОЛОТОЙ КВАНТОВЫЙ СУНДУК" if j else "ОБЫЧНЫЙ КВАНТОВЫЙ СУНДУК",x+12,y+42,520,30,c)
		# Owner illustration 256x256 WebP, drawn at 200 px; halo belongs to the stage, not a placeholder.
		var focus := Vector2(x+272,y+156)
		draw_circle(focus,107,Color(c,0.075))
		draw_arc(focus,111,PI*0.10,PI*0.90,32,Color(c,0.26),1.6,true)
		draw_arc(focus,118,PI*1.08,PI*1.92,32,Color(CYAN,0.14),1.4,true)
		draw_texture_rect(CHEST_ART[j],Rect2(x+172,y+54,200,200),false)
		# DEF-19: the key stock is permanent information, never hidden at zero. With free keys it
		# takes the chest accent (CYAN common / GOLD premium); at zero it is quiet PALE.
		var free: int = d.gold_chests if j else d.free_chests
		line(chest_key_line(free),x+14,y+CHEST_KEY_DY,516,23,c if free>0 else PALE)
		line("55% редкий · 37% эпик · 8% легенда" if j else "70% обычный · 27% редкий · 3% эпик",x+13,y+CHEST_ODDS_DY,518,23,FONT_COLOR)
		line(Loc.tf("+60 XP · Эпик или лучше на 5-м · %d/5",[d.chest_pity]) if j else Loc.t("+25 XP за открытие"),x+14,y+CHEST_PITY_DY,516,22,PALE)
		button(chest_button(j),chest_text(free,j==1),c,true,27)
	# Two calm footer lines under the cards, clear of the Relics note and the Back button.
	line("Реликвии — только в золотом сундуке на ранге эпик и выше",390,CHEST_FOOTER_RELICS_Y,828,CHEST_FOOTER_RELICS_PX,GOLD)
	line(Loc.t(CHEST_KEYS_RU),24,CHEST_FOOTER_KEYS_Y,1232,CHEST_FOOTER_KEYS_PX,CYAN)
	if reveal>=0:
		var item: Dictionary = d.inventory[reveal]
		var c: Color = G.TINT[item.rarity]
		draw_rect(Rect2(-640,-360,2560,1440),Color("040921ef"))
		var center := Vector2(640,266)
		for j: int in 24:
			var v := Vector2.from_angle(j*TAU/24)
			draw_line(center+v*123,center+v*(180 if j%2 else 228),Color(c,0.28),6,true)
		draw_circle(center,130,Color(c,0.14))
		draw_arc(center,132,0,TAU,64,Color(c,0.54),2.0,true)
		draw_arc(center,140,0,TAU,64,Color(c,0.22),1.3,true)
		draw_gear_art(int(item.id),center,REVEAL_ART_SIZE)
		line(Loc.t(G.RANK[item.rarity]).to_upper()+Loc.t(" ПРЕДМЕТ"),50,98,1180,42,c)
		line(G.NAMES[item.id],100,421,1080,39,c)
		line(G.detail(item),100,458,1080,25)
		var comparison := G.compare_item(d,reveal)
		line(comparison,100,492,1080,22,Color("ff687b") if comparison.ends_with("▼") else CYAN)
		button(OKAY,"В АРСЕНАЛ  ›",c,true)
		draw_rect(Rect2(-640,-360,2560,1440),Color(c,flash))

func base_view() -> void:
	var d := save.data
	for j: int in 10:
		var r := pet_box(j)
		var owned := dino_owned(d,j)
		var active := dino_active(d,j)
		var chosen := j==animal
		var accent := GOLD if active else (CYAN if owned else Color("6780a2"))
		if active:
			# Double techno rim: turquoise halo outside, solid gold border inside.
			panel(r.grow(4.0),Color(GOLD,0.10),Color(CYAN,0.86),23,false)
			panel(r,INK.lerp(GOLD,0.20),GOLD,19,false)
			panel(r.grow(-2.0),Color(0,0,0,0),Color(CYAN,0.44),17,false)
		else:
			if chosen:
				panel(r.grow(3.0),Color(accent,0.06),Color(accent,0.46),22,false)
			panel(r,INK.lerp(accent,0.10 if chosen and owned else (0.065 if owned else 0.035)),Color(accent.lightened(0.18) if chosen and owned else accent,0.96 if owned else 0.58),19,false)
		# One intact owner-painted WebP per card, always a square: 128 px in the grid and 92 px
		# in the inspector. Locked portraits use only modulate, never a replacement silhouette.
		var art_rect := Rect2(r.position+Vector2(8,8),Vector2(PET_SIDE,PET_SIDE))
		if owned:
			draw_circle(art_rect.get_center(),60.0,Color(accent,0.055))
		draw_texture_rect(DINO_ART[j],art_rect,false,Color.WHITE if owned else PET_LOCKED)
		var name_color: Color = GOLD if active else (Color("eaf9ff") if owned else Color("7891b1"))
		line(G.DINOS[j],r.position.x+8,r.position.y+164,r.size.x-16,24,name_color)
		var info_x: float = r.position.x+144.0
		var info_w: float = 80.0
		if active:
			var badge := Rect2(info_x,r.position.y+11.0,info_w,28.0)
			panel(badge,GOLD,Color("92ffee"),13,false)
			line(Loc.t("В БОЮ"),badge.position.x+2.0,badge.position.y+20.0,badge.size.x-4.0,17,INK)
		elif owned:
			var tick_center := Vector2(info_x+info_w*0.5,r.position.y+29.0)
			draw_circle(tick_center,15.0,Color("0d3327"))
			draw_arc(tick_center,14.0,0,TAU,24,Color("62ff9c"),1.5,true)
			line("✓",info_x+20.0,r.position.y+37.0,info_w-40.0,22,Color("6cffb0"))
			line(Loc.t("Спасён"),info_x,r.position.y+70.0,info_w,17,Color("79f6d5"))
		else:
			draw_pet_lock(Vector2(info_x+info_w*0.5,r.position.y+29.0))
			var condition := dino_condition_lines(j)
			for row: int in mini(condition.size(),2):
				line(condition[row],info_x,r.position.y+(67.0 if condition.size()==1 else (60.0+18.0*row)),info_w,17,Color("a8bed8"))
	var owned_now := dino_owned(d,animal)
	var active_now := dino_active(d,animal)
	var current := GOLD if active_now else (CYAN if owned_now else Color("6884a3"))
	# Lower inspector: one tidy horizontal techno-card, mirroring Arsenal DETAIL.
	panel(PET_FRAME,Color("0a1a34"),Color(current,0.68),17)
	draw_circle(PET_ART,51.0,Color(current,0.075))
	draw_arc(PET_ART,52.5,PI*0.12,PI*0.88,30,Color(current,0.32),1.6,true)
	draw_texture_rect(DINO_ART[animal],Rect2(PET_ART-Vector2.ONE*PET_ART_SIDE*0.5,Vector2.ONE*PET_ART_SIDE),false,Color.WHITE if owned_now else PET_LOCKED)
	draw_line(Vector2(178,530),Vector2(178,674),Color(current,0.24),1.2,true)
	line(G.DINOS[animal],202,PET_FRAME.position.y+42.0,692,32,current,true)
	line(Loc.t("Пассивный бонус: ")+Loc.t(G.PASSIVE[animal]),202,PET_FRAME.position.y+83.0,692,24,CYAN,true)
	line(Loc.t("Активный навык: ")+Loc.t(G.TASK[G.ROLES[animal]]),202,PET_FRAME.position.y+122.0,692,22,FONT_COLOR,true)
	button(PET,dino_action_text(d,animal),GOLD if active_now else (CYAN if owned_now else PALE),owned_now,23)

func draw_talent_segments(at: Vector2, lv: int) -> void:
	# Five small cyan lamps with a two-layer halo; inactive segments keep a thin lit outline.
	for i: int in 5:
		var seg := Rect2(at.x+i*20.0,at.y,16,10)
		if i<lv:
			draw_rect(seg.grow(3.2),Color(CYAN,0.085))
			draw_rect(seg.grow(1.5),Color(CYAN,0.21))
			draw_rect(seg,CYAN)
			draw_circle(Vector2(seg.position.x+4.5,seg.position.y+2.2),1.15,Color("e7fffb"))
			draw_line(Vector2(seg.position.x+1.0,seg.position.y+1.2),Vector2(seg.end.x-1.0,seg.position.y+1.2),Color(1,1,1,0.48),1.1,true)
		else:
			draw_rect(seg,Color("07152a"))
			draw_rect(seg,Color(CYAN,0.38),false,1.25)

func workshop(base: bool) -> void:
	var d := save.data
	draw_texture_rect(RadioFeed.FACES[6 if base else 4],Rect2(50,14,99,99),false)
	# Dino Base reserves the top-right HANGAR_BACK slot for В МЕНЮ, so its title and subtitle
	# auto-fit the wider-free left header. Hangar keeps the accepted x=173/760 px heading.
	line("ДИНО-БАЗА ПРОФЕССОРА ИРИНЫ" if base else "АНГАР ДОКТОРА ЕКАТЕРИНЫ",164 if base else 173,72,620 if base else 760,40,CYAN,true)
	
	if base:
		line("Пассивные бонусы работают от всех спасённых сразу. Выбери 1 Спутника в бой!",164,111,620,20,GOLD,true)
		base_view()
		# Gold update notification remains reachable to the right of В МЕНЮ.
		if not update_pill_text().is_empty():
			update_pill_view()
		return
	for j: int in 4:
		button(tab_box(j),TABS[j],CYAN,j==tab,25)
	match tab:
		0: arsenal()
		1: chests()
		2:
			# Talents: large illustrated icon, current/next effect, five cyan level lamps and a compact priced buy button.
			for j: int in 6:
				var r := training(j)
				var lv: int = d.talents[j]
				var x := r.position.x
				var y := r.position.y
				var maxed: bool = lv>=5
				var tint: Color = GOLD if maxed else CYAN
				var can_buy: bool = not maxed and d.coins>=G.TRAIN[lv]
				panel(r,Color("07142b").lerp(tint,0.075),Color(tint,0.76),20)
				draw_circle(Vector2(x+61,y+70),48,Color(CYAN,0.085))
				draw_arc(Vector2(x+61,y+70),48,PI*0.12,PI*0.88,24,Color(CYAN,0.24),1.4,true)
				draw_texture_rect(TALENT_ART[j],Rect2(x+15,y+24,92,92),false)
				line(G.TALENTS[j],x+120,y+35,244,26,tint,true)
				line(Loc.t("Сейчас: ")+G.talent(j,lv),x+120,y+62,244,20,FONT_COLOR,true)
				if maxed:
					line(Loc.t("МАКС. УРОВЕНЬ"),x+120,y+86,244,18,GOLD,true)
				else:
					line(Loc.tf("Далее: %s",[G.talent(j,lv+1)]),x+120,y+86,244,18,PALE,true)
				line(Loc.tf("УР. %d / 5",[lv]),x+120,y+127,100,16,CYAN,true)
				draw_talent_segments(Vector2(x+121,y+135),lv)
				button(talent_button(j),Loc.t("МАКС.") if maxed else Loc.t("КУПИТЬ · ")+str(G.TRAIN[lv]),GOLD if can_buy else PALE,can_buy,20)
		3:
			for j: int in 8:
				var r := skin_box(j)
				var c: Color = G.COLORS[j]
				var price := str(G.PRICES[j])+Loc.t(" мон.")
				if j in [1,2,7]:
					price += Loc.t(" или ")+("2-6" if j==1 else ("3-6" if j==2 else "5-6"))
				panel(r,INK.lerp(c,0.13),c)
				line(G.SKINS[j],r.position.x+6,r.position.y+100,266,24)
				line(("ВЫБРАН ✓" if d.active_skin==j else "ВЫБРАТЬ") if d.unlocked_skins&(1<<j) else price,r.position.x+6,r.end.y-19,266,21,GOLD)
	if tab==3:
		line("Облик твоей змеи и цвет шлейфа в бою",397,628,807,26,CYAN)
	if reveal<0 and (save.failed or not notice.is_empty()):
		var message: String = "Ошибка записи прогресса" if save.failed else notice
		panel(NOTICE,Color("071229f2"),GOLD,16)
		line(message,NOTICE.position.x+16,702,NOTICE.size.x-32,18,GOLD)

func sync_arsenal_layers(active: bool) -> void:
	if serpent_sprite==null or arsenal_overlay==null:
		return
	arsenal_overlay.visible = active
	arsenal_overlay.position = origin
	arsenal_overlay.scale = Vector2.ONE*factor
	serpent_sprite.visible = active
	if not active:
		return
	serpent_sprite.position = origin+SERPENT_RECT.get_center()*factor
	serpent_sprite.scale = Vector2(SERPENT_RECT.size.x/SERPENT_TEXTURE.get_width(),SERPENT_RECT.size.y/SERPENT_TEXTURE.get_height())*factor
	var skin: int = clampi(int(save.data.active_skin),0,G.COLORS.size()-1)
	if skin==0:
		serpent_sprite.material = null
	else:
		if serpent_material==null:
			serpent_material = ShaderMaterial.new()
			serpent_material.shader = SKIN_SHADER
		serpent_material.set_shader_parameter("dye",G.COLORS[skin])
		serpent_material.set_shader_parameter("flip",false)
		serpent_material.set_shader_parameter("preserve_warm",true)
		serpent_sprite.material = serpent_material
	arsenal_overlay.queue_redraw()

func animate(value: float) -> void:
	flash = value
	queue_redraw()

func select_item(k: int) -> void:
	selected = k
	page = k/8
	gallery = false
	tab = 0

func close_chest() -> void:
	music.stop_jingle()
	select_item(reveal)
	reveal = -1
	queue_redraw()

func clear_drag() -> void:
	drag_index = -1
	drag_active = false
	hover_slot = -1

func begin_drag(k: int, p: Vector2) -> void:
	drag_index = k
	drag_active = false
	drag_start = p
	drag_pos = p
	hover_slot = -1

func shop_drag(p: Vector2) -> void:
	if drag_index<0:
		return
	drag_pos = p
	if not drag_active and p.distance_squared_to(drag_start)>=49.0:
		drag_active = true
	hover_slot = -1
	if drag_active:
		for j: int in 4:
			if socket(j).has_point(p):
				hover_slot = j
				break
	queue_redraw()

func drop_slot_at(p: Vector2) -> int:
	for j: int in 4:
		if socket(j).has_point(p):
			return j
	return -1

func shop_release(p: Vector2, canceled: bool = false) -> void:
	if drag_index<0:
		return
	var k: int = drag_index
	var moved: bool = drag_active or p.distance_squared_to(drag_start)>=49.0
	drag_pos = p
	hover_slot = drop_slot_at(p) if moved else -1
	var target: int = hover_slot
	var was_active: bool = drag_active or moved
	var d := save.data
	clear_drag()
	if canceled or not was_active:
		queue_redraw()
		return
	if target<0:
		queue_redraw()
		return
	if k<0 or k>=d.inventory.size() or not G.valid(d.inventory[k]):
		queue_redraw()
		return
	if G.equip(d,k,target):
		selected = k
		page = k/8
		gallery = false
		tab = 0
		notice = ""
		sound.cue(ArenaPowers.Sound.EGG)
		save.save()
	else:
		notice = "Этот модуль не подходит к этому слоту."
		sound.cue(ArenaPowers.Sound.UI)
	queue_redraw()

func shop_input(p: Vector2,base: bool) -> void:
	var d := save.data
	if reveal>=0:
		if OKAY.has_point(p):
			ui()
			close_chest()
		return
	notice = ""
	clear_drag()
	queue_redraw()
	if base:
		for j: int in 10:
			if pet_box(j).has_point(p):
				ui()
				animal = j
		if PET.has_point(p) and dino_owned(d,animal):
			ui()
			if int(d.active_companion)!=animal:
				d.active_companion = animal
				save.save()
		return
	for j: int in 4:
		if tab_box(j).has_point(p):
			ui()
			tab = j
			gallery = false
			return
	match tab:
		0:
			if DREAM.has_point(p):
				ui()
				gallery = not gallery
				return
			for j: int in 4:
				if socket(j).has_point(p):
					ui()
					var worn: int = int(d.equipped[j])
					if worn>=0 and worn<d.inventory.size() and G.valid(d.inventory[worn]):
						select_item(worn)
					else:
						var candidate: int = G.first_for_slot(d,j)
						if candidate>=0:
							select_item(candidate)
					return
			if gallery or d.inventory.is_empty():
				return
			var pages := ceili(d.inventory.size()/8.0)
			if LEFT.has_point(p) or RIGHT.has_point(p):
				ui()
				select_item(8*posmod(page+(1 if RIGHT.has_point(p) else -1),pages))
				return
			for j: int in 8:
				if cell(j).has_point(p) and page*8+j<d.inventory.size():
					var picked: int = page*8+j
					if G.valid(d.inventory[picked]):
						ui()
						select_item(picked)
						begin_drag(picked,p)
					return
			if not G.valid(d.inventory[selected]):
				return
			if EQUIP.has_point(p):
				ui()
				G.toggle(d,selected)
			elif BOOST.has_point(p):
				ui()
				if not G.upgrade(d,selected):
					notice = "Уже Ур. 5" if d.inventory[selected].level>=5 else "Недостаточно монет"
					return
			elif MERGE.has_point(p):
				ui()
				var result := G.fuse(d,selected)
				if result<0:
					notice = "Нужны три одинаковые вещи одной редкости ниже легендарной"
					return
				sound.cue(ArenaPowers.Sound.EGG)
				select_item(result)
				notice = "Слияние успешно! Сохранён лучший уровень."
			else:
				return
			save.save()
		1:
			for j: int in 2:
				if chest_button(j).has_point(p):
					ui()
					open_chest(j==1)
					return
		2:
			for j: int in 6:
				if talent_button(j).has_point(p):
					ui()
					if G.train(d,j):
						save.save()
					else:
						notice = "Уже Ур. 5" if d.talents[j]==5 else "Недостаточно монет"
					return
		3:
			for j: int in 8:
				if skin_box(j).has_point(p):
					ui()
					if G.recolor(d,j):
						save.save()
					else:
						notice = "Недостаточно монет"
					return
const PRIZE_GO := Rect2(367,505,546,82)
const PRIZE_OK := Rect2(500,607,280,64)
var prize := false
var prize_item := -1
var prize_coins := 0
var prize_chest := 0
var previews := Node2D.new()

func stage_skins() -> void:
	add_child(previews)
	previews.hide()
	# Exactly eight gallery previews, one per skin card. Each is the real owner serpent
	# texture scaled uniformly inside the card's upper band; only the dye material differs.
	var preview_scale: float = SKIN_PREVIEW_HEIGHT/SERPENT_TEXTURE.get_height()
	for id: int in 8:
		var part := Sprite2D.new()
		part.name = "skin_preview_%d" % id
		part.texture = SERPENT_TEXTURE
		var card: Rect2 = skin_box(id)
		part.position = card.position+Vector2(card.size.x*0.5,SKIN_PREVIEW_CENTER_Y)
		part.scale = Vector2.ONE*preview_scale
		if id==0:
			part.material = null
		else:
			var mat := ShaderMaterial.new()
			mat.shader = SKIN_SHADER
			mat.set_shader_parameter("dye",G.COLORS[id])
			mat.set_shader_parameter("preserve_warm",true)
			part.material = mat
		previews.add_child(part)
	serpent_sprite = Sprite2D.new()
	serpent_sprite.name = "serpent_sprite"
	serpent_sprite.texture = SERPENT_TEXTURE
	serpent_sprite.centered = true
	serpent_sprite.z_index = 1
	serpent_sprite.visible = false
	add_child(serpent_sprite)
	arsenal_overlay = ArsenalOverlay.new()
	arsenal_overlay.name = "ArsenalOverlay"
	arsenal_overlay.host = self
	arsenal_overlay.z_index = 2
	arsenal_overlay.visible = false
	add_child(arsenal_overlay)

func celebrate(coins: int, chest_id: int, item_index: int, medal: bool = false) -> void:
	prize = true
	prize_coins = coins
	prize_chest = chest_id
	prize_item = item_index
	sound.cue(ArenaPowers.Sound.WIN if medal else ArenaPowers.Sound.EGG)
	flash = 1.0
	create_tween().tween_method(animate,1.0,0.0,0.4)
	queue_redraw()

func award(j: int, stellar: bool) -> void:
	var d := save.data
	var before: int = d.coins
	var items: int = d.inventory.size()
	var free: int = d.free_chests
	var gold: int = d.gold_chests
	if claim(stellar,j):
		celebrate(d.coins-before,2 if d.gold_chests>gold else (1 if d.free_chests>free else 0),items if items<d.inventory.size() else -1)

func presentation() -> void:
	draw_rect(Rect2(-640,-360,2560,1440),Color("050c20fb"))
	var item: Dictionary = save.data.inventory[prize_item] if prize_item>=0 else {}
	var c: Color = G.TINT[item.rarity] if prize_item>=0 else (CYAN if prize_chest==1 else GOLD)
	line("НАГРАДА ПОЛУЧЕНА!",98,91,1084,48,c)
	var center := Vector2(640,245)
	for j: int in 30:
		var v := Vector2.from_angle(j*TAU/30)
		draw_line(center+v*103,center+v*(134 if j%2 else 176),Color(c,0.36),7,true)
	draw_circle(center,100,Color(c,0.15))
	draw_arc(center,108,0,TAU,48,Color(c,0.28),1.4,true)
	var title := Loc.tf("+%d монет",[prize_coins]) if prize_coins else ""
	var sub := ""
	if prize_item>=0:
		# Star/trophy reward popup: the new RGBA gear illustration at 200 px, never the old atlas.
		draw_gear_art(int(item.id),center,PRIZE_ART_SIZE)
		title = Loc.t(G.NAMES[item.id])
		sub = Loc.t(G.RANK[item.rarity])+" • "+G.detail(item)
		if prize_coins:
			title += Loc.tf("  +%d монет",[prize_coins])
	elif prize_chest:
		draw_texture_rect(CHEST_ART[clampi(prize_chest-1,0,1)],Rect2(center-Vector2(94,94),Vector2(188,188)),false)
		title = Loc.t("Обычный ключ" if prize_chest==1 else "Золотой ключ")+(Loc.t(" и ")+title if title else "")
		sub = "Бесплатное открытие во вкладке «Сундуки»"
	else:
		draw_texture_rect(preload("res://assets/arena/coin.svg"),Rect2(564,169,152,152),false)
		sub = "Монеты зачислены в кошелёк"
	line(title,75,402,1130,40,c)
	line(sub,62,460,1156,26)
	button(PRIZE_GO,"В АРСЕНАЛ ›" if prize_item>=0 else ("ОТКРЫТЬ В АНГАРЕ ›" if prize_chest else "ОТЛИЧНО!"),c,true,30)
	if prize_item>=0 or prize_chest:
		button(PRIZE_OK,"ОТЛИЧНО!",PALE)
	draw_rect(Rect2(-640,-360,2560,1440),Color(c,flash))

class ArsenalOverlay extends Node2D:
	# Lightweight foreground layer above serpent_sprite: engineering callouts, four slot cards,
	# then the dragged module. It owns no save state or timers; host is the production menu.
	var host: Node2D = null
	var _box := StyleBoxFlat.new()

	func _panel(r: Rect2, color: Color, outline: Color, radius: int = 18) -> void:
		_box.bg_color = color
		_box.border_color = outline
		_box.set_corner_radius_all(radius)
		_box.set_border_width_all(2)
		_box.shadow_color = Color("02051880")
		_box.shadow_size = 8
		draw_style_box(_box,r)
		# Match the Screen techno language on this separate z=2 canvas: upper vertex-gradient
		# sheen, hairline top rim, dark lower chamfer, opposite corner braces and marker ticks.
		var w: float = r.size.x
		var h: float = r.size.y
		if w<18.0 or h<14.0:
			return
		var bi: float = minf(float(radius)*0.64+1.0,w*0.22)
		var top: float = r.position.y+2.6
		var bh: float = clampf(h*0.27,2.0,17.0)
		var bw: float = w-2.0*bi
		if bw>2.0 and h>=22.0:
			draw_polygon(PackedVector2Array([Vector2(r.position.x+bi,top),Vector2(r.position.x+bi,top+bh),Vector2(r.end.x-bi,top+bh),Vector2(r.end.x-bi,top)]),PackedColorArray([Color(1,1,1,0.15),Color(1,0.98,0.91,0.075),Color(1,1,1,0.0),Color(1,1,1,0.0)]))
			draw_line(Vector2(r.position.x+float(radius)*0.72,r.position.y+1.6),Vector2(r.end.x-float(radius)*0.72,r.position.y+1.6),Color(outline.lightened(0.46),0.58),1.0,true)
		draw_line(Vector2(r.position.x+float(radius)*0.78,r.end.y-1.6),Vector2(r.end.x-float(radius)*0.78,r.end.y-1.6),Color(0.01,0.025,0.075,0.36),1.0,true)
		if w>=74.0 and h>=34.0:
			var accent: Color = outline.lightened(0.30)
			accent.a = 0.84
			var inset: float = clampf(float(radius)*0.39,4.5,8.5)
			var arm: float = clampf(minf(w,h)*0.18,7.0,13.0)
			draw_polyline(PackedVector2Array([Vector2(r.position.x+inset,r.position.y+inset+arm),Vector2(r.position.x+inset,r.position.y+inset),Vector2(r.position.x+inset+arm,r.position.y+inset)]),accent,1.3,true)
			draw_polyline(PackedVector2Array([Vector2(r.end.x-inset-arm,r.end.y-inset),Vector2(r.end.x-inset,r.end.y-inset),Vector2(r.end.x-inset,r.end.y-inset-arm)]),Color(accent,0.62),1.3,true)

	func _line(s: String, x: float, y: float, w: float, px: int, color: Color, left: bool = false) -> void:
		s = Loc.t(s)
		var font: Font = ThemeDB.fallback_font
		var width: float = font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var size: int = mini(px,floori(px*w/maxf(width,1)))
		draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER,w,size,color)

	func _draw() -> void:
		if host==null:
			return
		var pulse: float = 0.5+0.5*sin(float(Time.get_ticks_msec())*0.006)
		var d: Dictionary = host.save.data
		var slot: int = host.selected_slot()
		var dragging: bool = host.drag_active and host.drag_index>=0 and host.drag_index<d.inventory.size() and GearCatalog.valid(d.inventory[host.drag_index])
		var dragging_valid: bool = dragging and GearCatalog.slot_of(d.inventory[host.drag_index])==host.hover_slot
		var active_slot: int = host.hover_slot if dragging_valid else slot
		_draw_callouts(pulse,active_slot)
		for j: int in 4:
			_draw_slot(j,pulse,slot,dragging,dragging_valid)
		_draw_ghost(d)

	func _draw_callouts(pulse: float, active_slot: int) -> void:
		for j: int in 4:
			var color: Color = GearCatalog.SLOT_COLORS[j]
			var hot: bool = j==active_slot
			var path: PackedVector2Array = host.slot_callout(j)
			if hot:
				draw_polyline(path,Color(color,0.20+0.16*pulse),11.0+3.0*pulse,true)
			draw_polyline(path,Color("04101f"),5.2,true)
			draw_polyline(path,color.lightened(0.24) if hot else Color(color,0.92),2.6 if hot else 2.1,true)
			# Knee ferrule makes the engineered bend explicit.
			draw_circle(path[1],3.6,Color("04101f"))
			draw_arc(path[1],3.4,0.0,TAU,20,color.lightened(0.15),1.3,true)
		for j: int in 4:
			var color: Color = GearCatalog.SLOT_COLORS[j]
			var hot: bool = j==active_slot
			var anchor: Vector2 = host.SLOT_ANCHORS[j]
			var fitted_k: int = int(host.save.data.equipped[j])
			var fitted: bool = fitted_k>=0 and fitted_k<host.save.data.inventory.size() and GearCatalog.valid(host.save.data.inventory[fitted_k])
			if hot:
				draw_circle(anchor,13.5+3.0*pulse,Color(color,0.14+0.08*pulse))
				draw_arc(anchor,13.0+2.6*pulse,0.0,TAU,32,Color(color,0.52+0.28*pulse),1.9,true)
				draw_arc(anchor,17.0+3.6*pulse,0.0,TAU,32,Color(color,0.20+0.12*pulse),1.2,true)
			draw_circle(anchor,8.6,Color("04101f"))
			draw_arc(anchor,8.3,0.0,TAU,32,color.lightened(0.10),1.5,true)
			draw_arc(anchor,5.7,0.0,TAU,28,Color(color.lightened(0.30),0.94),1.05,true)
			if fitted:
				draw_circle(anchor,3.5,color.lightened(0.38))
				draw_circle(anchor-Vector2(0.9,0.9),1.25,Color(1,1,1,0.85))
			else:
				draw_circle(anchor,1.5,Color(color,0.55))

	func _draw_slot(j: int, pulse: float, active_slot: int, dragging: bool, dragging_valid: bool) -> void:
		var d: Dictionary = host.save.data
		var r: Rect2 = host.socket(j)
		var k: int = int(d.equipped[j])
		var item: Variant = d.inventory[k] if k>=0 and k<d.inventory.size() else null
		var ok: bool = GearCatalog.valid(item)
		var slot_color: Color = GearCatalog.SLOT_COLORS[j]
		var hover_valid: bool = dragging and host.hover_slot==j and dragging_valid
		var wrong_hover: bool = dragging and host.hover_slot==j and not dragging_valid
		var hot: bool = (not dragging and active_slot==j) or hover_valid
		if hot:
			_panel(r.grow(4.0+2.0*pulse),Color(slot_color,0.10+0.13*pulse),Color("ffe36e" if hover_valid else slot_color,0.60+0.36*pulse),16)
		var edge: Color = Color(GearCatalog.TINT[int(item.rarity)],0.86) if ok else Color(slot_color,0.78)
		_panel(r,Color("09172f").lerp(slot_color,0.14 if hot else 0.055),edge,12)
		if hot:
			draw_rect(r.grow(1.5),Color("ffe36e").lerp(Color.WHITE,pulse*0.55),false,2.4)
		elif wrong_hover:
			draw_rect(r.grow(1.5),Color("ff4d64"),false,2.4)
		var x: float = r.position.x
		var y: float = r.position.y
		# Strict two-line 60 px card: slot name on the top rail, status/name on the bottom rail.
		# The logo sits in its own left column and never shares pixels with either label.
		if ok:
			draw_circle(Vector2(x+27,y+30),18.5,Color(slot_color,0.10))
			draw_texture_rect(host.gear_texture(int(item.id)),Rect2(x+9,y+12,host.SLOT_ART_SIZE,host.SLOT_ART_SIZE),false)
			_line(GearCatalog.TYPE[j],x+54,y+23,144,18,slot_color,true)
			_line(GearCatalog.NAMES[item.id],x+54,y+44,144,16,Color("edf6ff"),true)
		else:
			var center := Vector2(x+27,y+30)
			draw_circle(center,16.5,Color(slot_color,0.09))
			draw_arc(center,16.5,0,TAU,32,Color(slot_color,0.82),1.8,true)
			draw_line(center+Vector2(-7.5,0),center+Vector2(7.5,0),slot_color,2.2,true)
			draw_line(center+Vector2(0,-7.5),center+Vector2(0,7.5),slot_color,2.2,true)
			_line(GearCatalog.TYPE[j],x+54,y+23,144,18,slot_color,true)
			_line("Свободно",x+54,y+44,144,16,slot_color.lightened(0.28),true)

	func _draw_ghost(d: Dictionary) -> void:
		if not host.drag_active or host.drag_index<0 or host.drag_index>=d.inventory.size() or not GearCatalog.valid(d.inventory[host.drag_index]):
			return
		var item: Dictionary = d.inventory[host.drag_index]
		var slot: int = GearCatalog.slot_of(item)
		var tint: Color = GearCatalog.SLOT_COLORS[slot]
		var drag_pos: Vector2 = host.drag_pos
		var shadow: Vector2 = drag_pos+Vector2(0,7)
		draw_circle(shadow,45,Color(0.01,0.03,0.08,0.52))
		draw_circle(drag_pos,43,Color("0b1a32ef"))
		draw_arc(drag_pos,43,0,TAU,40,tint,3.2,true)
		draw_arc(drag_pos,48,0,TAU,40,Color(tint,0.26),3.0,true)
		draw_texture_rect(host.gear_texture(int(item.id)),Rect2(drag_pos-Vector2(38,38),Vector2(76,76)),false)
