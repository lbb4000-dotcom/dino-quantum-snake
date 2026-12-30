class_name BonusProfile
extends RefCounted

var slots := PackedInt32Array([-1,-1,-1,-1])
var rank := PackedInt32Array([0,0,0,0])
var start_mass := 15
var dash := 1.0
var turn := 1.0
var magnet := 0.0
var charge := 1.0
var guard := 0.0
var coins := 1.0
var points := 1.0
var gap := 1
var jaws := 0.0
var cold := 1.0
var period := 0
var wave := 0
var reach := 0
var mine_radius := 0
var mega_wave := 0
var skin := 0
var companion := -1
var role := -1
var rescued := 0
# DEF-20: highest season (0..4) whose Golden Egg may yield a seasonal egg dinosaur in arena play.
# Derived strictly from campaign progress: stages 0-5 -> season 0, 6-11 -> 1, ... 24-29 -> 4.
var max_egg_season := 0

func _init(d: Dictionary = {}) -> void:
	if d.is_empty():
		return
	max_egg_season = clampi(floori(int(d.unlocked_stage) / 6.0), 0, 4)
	var t: Array = d.talents
	var r := RunGoals.rank_for(d.trophies)
	start_mass += 2*t[0]
	dash += 0.06*t[1]+GearCatalog.DASH[r]*0.01
	magnet += 36*(0.12*t[2]+GearCatalog.PICKUP[r]*0.01)
	charge += 0.06*t[3]+GearCatalog.CHARGE[r]*0.01
	guard += 0.3*t[4]+GearCatalog.GUARD[r]*0.1
	coins += 0.06*t[5]+0.02*(d.pilot_level-1)
	skin = d.active_skin
	rescued = d.rescued_mask
	if d.active_companion>=0 and d.active_companion<10 and rescued&(1<<d.active_companion):
		companion = d.active_companion
		role = GearCatalog.ROLES[companion]
	for j: int in 10:
		if rescued&(1<<j):
			match j:
				0: dash += 0.03
				1: turn += 0.03
				2: charge += 0.05
				3: magnet += 3.6
				9: magnet += 4.32
				4: coins += 0.06
				5,6: guard += 0.15
				7,8: start_mass += 2
	for j: int in 4:
		var k: int = d.equipped[j]
		if k<0 or k>=d.inventory.size() or not GearCatalog.valid(d.inventory[k]):
			continue
		var item: Dictionary = d.inventory[k]
		if floori(item.id/3.0)!=j:
			continue
		slots[j] = item.id
		rank[j] = item.rarity
		var v := GearCatalog.stat(item.id,item.rarity,item.level)
		match slots[j]:
			0: jaws = v
			1: cold = 1-v
			2:
				reach = int(v)
				gap = 0 if rank[j]==3 else 1
			3: guard += v
			4: period = int(v)
			5: wave = int(v)
			6: dash += v
			7: turn += v
			8: mine_radius = int(v)
			9:
				points += v
				coins += v
			10: magnet += v
			11:
				charge += v
				mega_wave = roundi(230+700*(v-0.2))
