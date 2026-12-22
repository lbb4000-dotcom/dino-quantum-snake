extends "res://src/screen.gd"
const ICONS := preload("res://assets/arena/perks.svg")
const TITLES := ["УРОВЕНЬ 3 ДОСТИГНУТ! ВЫБЕРИ НАВЫК","УРОВЕНЬ 5 ДОСТИГНУТ! ВЫБЕРИ НАВЫК"]
var id := -1
func _draw() -> void:
	if id<0:
		draw_rect(Rect2(-640,-360,2560,1440),Color("020919ed"))
		
		line("Бой на паузе. Коснись одной карты.",0,655,1280,28,PALE)
		return
	var c: Color = [Color("ff8953"),GOLD,CYAN,Color("be94ff"),Color("ff6f94"),Color("68bfff")][id]
	panel(Rect2(0,0,367,399),INK.lerp(c,0.12),c,30)
	draw_circle(Vector2(184,101),75,Color(c,0.12))
	draw_texture_rect_region(ICONS,Rect2(125,40,120,120),Rect2(96*id,0,96,96),c)
	line(PerkDeck.NAMES[id],11,213,345,31,c)
	line(PerkDeck.A[id],9,260,349,23)
	line(PerkDeck.B[id],9,294,349,23)
	button(Rect2(36,321,295,58),"ВЫБРАТЬ",c,true,23)
