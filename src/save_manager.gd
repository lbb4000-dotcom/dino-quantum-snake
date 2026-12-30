class_name SaveManager
extends RefCounted

const MILESTONES := [10,20,35,65]
const TEASERS := ["Сундук","Эпик-Ядро","КЛИНОК","СВЕРХНОВАЯ"]
const MASKS := {"claimed_star_chests":15,"claimed_trophy_rewards":127,"rescued_mask":1023,"medals_mask":4095,"base_tasks_mask":32767,"seasons_seen_mask":31}
const STAGES := 30
const BASE_TASKS := 15
var data: Dictionary
var path: String
var failed := false
var future := false

func blank() -> Dictionary:
	return {
		"pilot_paid":1,"free_chests":0,"gold_chests":0,"losses":0,"schema":2,"coins":0,"total_crystals":0,"xp":0,"pilot_level":1,"trophies":0,
		"unlocked_stage":0,"stage_stars":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"prologue_seen":false,
		"tutorial_done":false,"welcome_gift_done":false,
		"titan_stars":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"titan_mode":false,
		"base_tasks_mask":0,"seasons_seen_mask":0,
		"claimed_star_chests":0,"claimed_trophy_rewards":0,"rescued_mask":0,"active_companion":-1,
		"talents":[0,0,0,0,0,0],"inventory":[],"equipped":[-1,-1,-1,-1],"chest_pity":0,
		"unlocked_skins":1,"active_skin":0,"medals_mask":0,
		"settings":{"music_volume":0.85,"sfx_volume":0.90,"graphics_mode":0,"season_mode":0,"tap":false,"music_muted":false,"sfx_muted":false,"vibration":true,"debug_hud":false,"language":"auto"},
		"stats":{"crowns":0,"fusions":0,"peak_cups":0,"fully_equipped":0,"kills":0,"head_eats":0,"bosses_defeated":0,"eggs_cracked":0,"contracts_done":0,"best_level":1,"best_score":0,"runs":0,"arena_wins":0,"arena_streak":0}
	}

func _init(folder: String = "user://") -> void:
	path = folder.path_join("save_v2.json")
	data = blank()

func read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file))!=OK or not json.data is Dictionary:
		return {}
	return json.data

func number(raw: Variant, fallback: int, low: int = 0, high: int = 2000000000) -> int:
	if raw is int or raw is float:
		return clampi(int(raw),low,high)
	return fallback

func valid(raw: Dictionary) -> bool:
	return number(raw.get("schema"),0)==2 and raw.get("stage_stars") is Array and raw.stage_stars.size() in [15,30] and raw.get("settings") is Dictionary and raw.get("stats") is Dictionary

# JSON numbers arrive as floats. Restore whole slot IDs and tiers recursively.
func item_value(v: Variant) -> Variant:
	if v is float and is_finite(v) and v==floor(v):
		return int(v)
	if v is Array:
		var list := []
		for part: Variant in v:
			list.append(item_value(part))
		return list
	if v is Dictionary:
		var obj := {}
		for key: String in v:
			obj[key] = item_value(v[key])
		return obj
	return v

func decode(raw: Dictionary) -> void:
	data = blank()
	var old_stars: Array = []
	if raw.get("stage_stars") is Array and raw.stage_stars.size()==15:
		old_stars = item_value(raw.stage_stars)
	for key: String in data:
		if not raw.has(key):
			continue
		var x: Variant = raw[key]
		if data[key] is int:
			data[key] = number(x,data[key],-1 if key=="active_companion" else 0)
		elif data[key] is bool:
			if x is bool:
				data[key] = x
		elif data[key] is Dictionary and x is Dictionary:
			for field: String in data[key]:
				if x.has(field):
					if key=="settings":
						if field=="language":
							var lang: Variant = x[field]
							data.settings[field] = lang if lang is String and lang in ["auto","ru","en"] else "auto"
						elif field=="graphics_mode" or field=="season_mode":
							data.settings[field] = number(x[field],0,0,2 if field=="graphics_mode" else 4)
						elif x[field] is bool:
							data[key][field] = x[field]
					else:
						data[key][field] = number(x[field],data[key][field])
		elif x is Array and data[key] is Array:
			if key=="inventory":
				data.inventory = item_value(x)
			else:
				for i: int in mini(x.size(),data[key].size()):
					var cap: int = 3 if key=="stage_stars" or key=="titan_stars" else (5 if key=="talents" else data.inventory.size()-1)
					data[key][i] = number(x[i],data[key][i],-1 if key=="equipped" else 0,cap)
	# v1.1.0 used 15 stages (3 per biome); v2.0.0 has 6 per biome.
	if not old_stars.is_empty():
		for key: String in data:
			if key=="stage_stars":
				data.stage_stars = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
		var unlock := 0
		var old_unlocked: int = clampi(number(raw.get("unlocked_stage"),0),0,14)
		if old_unlocked==14 and number(old_stars[14],0)>0:
			unlock = 29
		else:
			var old_sector: int = floori(old_unlocked/3.0)
			var old_step: int = old_unlocked%3
			unlock = old_sector*6+[0,3,5][old_step]
		for b: int in 5:
			for k: int in 3:
				data.stage_stars[b*6+[0,3,5][k]] = number(old_stars[b*3+k],0,0,3)
			if number(old_stars[b*3+2],0)>0:
				unlock = maxi(unlock,mini(29,(b+1)*6))
		data.unlocked_stage = clampi(unlock,0,29)
	var settings: Dictionary = raw.settings if raw.get("settings") is Dictionary else {}
	for channel: String in ["music","sfx"]:
		var key := channel+"_volume"
		var old: Variant = settings.get(key)
		if (old is float or old is int) and is_finite(old):
			data.settings[key] = clampf(old,0,1)
		elif data.settings[channel+"_muted"]:
			data.settings[key] = 0.0
		data.settings[channel+"_muted"] = data.settings[key]<=0.001
	# v1.0.0 used auto / plain / winter / spring, before volume sliders.
	if not settings.has("music_volume") and not settings.has("sfx_volume"):
		data.settings.season_mode = [0,0,1,2,4][data.settings.season_mode]
	data.schema = 2
	data.unlocked_stage = mini(29,data.unlocked_stage)
	data.active_companion = mini(9,data.active_companion)
	data.chest_pity %= 5
	data.pilot_paid = clampi(number(raw.get("pilot_paid"),data.pilot_level),1,20)
	data.stats.best_level = mini(6,data.stats.best_level)
	award_xp(0)
	data.unlocked_skins |= 1
	unlock_skins()
	if data.active_skin>7 or not (data.unlocked_skins & (1<<data.active_skin)):
		data.active_skin = 0
	for key: String in MASKS:
		data[key] &= MASKS[key]
	# Saves written before v2.2.0 may already have a cleared/started biome:
	# mark every season with stars or a cleared stage as seen so the map opens
	# its stage grid directly instead of replaying the title card.
	for s: int in 5:
		var progressed: bool = int(data.unlocked_stage)>s*6
		if not progressed:
			for k: int in 6:
				if int(data.stage_stars[s*6+k])>0:
					progressed = true
					break
		if progressed:
			data.seasons_seen_mask |= 1<<s
	data.seasons_seen_mask &= MASKS.seasons_seen_mask
	# Returning players keep their progress and never replay the first-battle tutorial.
	if stars()>0 or int(data.stats.runs)>0:
		data.tutorial_done = true
	if stars()>0 or not data.inventory.is_empty():
		data.welcome_gift_done = true

func restore() -> void:
	var raw := read(path)
	future = number(raw.get("schema"),0)>2
	if future:
		failed = true
		return
	if valid(raw):
		decode(raw)
		if data.xp!=raw.get("xp") or data.pilot_level!=raw.get("pilot_level") or data.pilot_paid!=raw.get("pilot_paid") or not raw.settings.has("music_volume") or not raw.settings.has("sfx_volume") or not raw.settings.has("language") or data.settings.language!=raw.settings.get("language") or not raw.has("prologue_seen") or not raw.stage_stars is Array or raw.stage_stars.size()!=30 or data.unlocked_stage!=raw.get("unlocked_stage") or not raw.has("titan_stars") or not raw.has("titan_mode") or not raw.has("base_tasks_mask") or not raw.has("seasons_seen_mask") or data.seasons_seen_mask!=raw.get("seasons_seen_mask") or not raw.has("tutorial_done") or not raw.has("welcome_gift_done") or not raw.stats.has("arena_wins") or not raw.stats.has("arena_streak"):
			save()
		return
	raw = read(path+".bak")
	if valid(raw):
		decode(raw)
	else:
		var old := path.get_base_dir().path_join("save_v1.json")
		raw = read(old) if not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".bak") else {}
		if raw.has("crystals") and not raw.has("total_crystals"):
			raw.total_crystals = raw.crystals
		decode(raw)
	save()

func write_temp(file: String, payload: Dictionary) -> bool:
	var tmp := file+".tmp"
	var stream := FileAccess.open(tmp,FileAccess.WRITE)
	if not stream:
		return false
	stream.store_string(JSON.stringify(payload))
	stream.flush()
	var ok := stream.get_error()==OK
	stream.close()
	if not ok or not valid(read(tmp)):
		return false
	return DirAccess.rename_absolute(tmp,file)==OK

func save() -> bool:
	failed = true
	if future:
		return false
	# Keep in-memory flags identical to the soft migration rules on reload.
	if stars()>0 or int(data.stats.runs)>0:
		data.tutorial_done = true
	if stars()>0 or not data.inventory.is_empty():
		data.welcome_gift_done = true
	var previous := read(path)
	if valid(previous):
		if not write_temp(path+".bak",previous):
			return false
	elif not valid(read(path+".bak")) and not write_temp(path+".bak",data):
		return false
	failed = not write_temp(path,data)
	return not failed

func stars() -> int:
	var total := 0
	for value: int in data.stage_stars:
		total += value
	return total

func titan_star_total() -> int:
	var total := 0
	for value: int in data.titan_stars:
		total += value
	return total

func completed_stages() -> int:
	var total := 0
	for value: int in data.stage_stars:
		if value>0:
			total += 1
	return total

func sector_stars(sector: int) -> int:
	var total := 0
	if sector<0 or sector>=5:
		return 0
	for k: int in 6:
		total += int(data.stage_stars[sector*6+k])
	return total

func base_tasks_unlocked() -> int:
	# Every two cleared campaign stages or every six campaign stars unlock one
	# reconstruction task; whichever comes first. A cleared profile has all 15.
	return clampi(maxi(floori(completed_stages()/2.0),floori(stars()/6.0)),0,BASE_TASKS)

func titan_unlocked(sector: int) -> bool:
	if sector<0 or sector>=5:
		return false
	return stars()>=30 or int(data.stage_stars[sector*6+5])>0

func any_titan() -> bool:
	for i: int in 5:
		if titan_unlocked(i):
			return true
	return false

func available(sector: int, stage: int, titan: bool = false) -> bool:
	if sector<0 or sector>=5 or stage<0 or stage>5:
		return false
	if titan and titan_unlocked(sector):
		return true
	return open(sector*6+stage)

func open(id: int) -> bool:
	return id>=0 and id<STAGES and id<=data.unlocked_stage

func unlock_skins() -> void:
	if data.stage_stars[11]:
		data.unlocked_skins |= 2
	if data.stage_stars[17]:
		data.unlocked_skins |= 4
	if data.stage_stars[29]:
		data.unlocked_skins |= 128

func award_xp(amount: int) -> void:
	data.xp = mini(3800,data.xp+amount)
	data.pilot_level = 1+floori(data.xp/200.0)
	while data.pilot_paid<data.pilot_level:
		data.pilot_paid += 1
		data.coins += 30
		if data.pilot_paid%5==0:
			data.gold_chests += 1

func settle(s: Simulation, won: bool, dead: bool) -> Dictionary:
	var g := s.goals
	var m := s.mission
	var titan: bool = m!=null and m.titan_mode
	var tournament: bool = s.tournament_mode
	if g.settled or (m and (((titan and not titan_unlocked(m.sector)) or (not titan and not open(m.number()))) or won!=(m.phase==Mission.Phase.WON))):
		return {}
	if tournament and ((won and s.tournament_phase!=Simulation.TournamentPhase.WON) or (not won and s.tournament_phase==Simulation.TournamentPhase.WON)):
		return {}
	g.settled = true
	var earned := 0
	var fresh := 0
	var money := 0
	var cups := 0
	var xp := 0
	var streak_bonus := false
	if m:
		if won:
			var id := m.number()
			earned = m.stars(s.tick,s.eggs)
			if titan:
				fresh = maxi(0,earned-int(data.titan_stars[id]))
				data.titan_stars[id] += fresh
			else:
				fresh = maxi(0,earned-int(data.stage_stars[id]))
				data.stage_stars[id] += fresh
				data.unlocked_stage = maxi(data.unlocked_stage,mini(29,id+1))
			if m.stage==5:
				data.rescued_mask |= 1<<m.sector
				unlock_skins()
				data.stats.bosses_defeated += 1
			money = (50+m.sector*10+mini(25,s.run_coins/5) if m.stage==5 else 20+4*m.sector+8*m.stage+mini(15,s.run_coins/4))+15*fresh
			xp = 35+m.stage*15+10*fresh
		else:
			money = mini(20,s.run_coins)
			xp = mini(20,s.score/4)
	elif tournament:
		if won:
			# Arena Champion: a higher base purse, then the same coin bonuses as every other run.
			money = 120
			cups = 35
			xp = 120
			data.stats.arena_wins += 1
			data.stats.arena_streak += 1
			streak_bonus = data.stats.arena_streak%3==0
			if streak_bonus:
				data.free_chests += 1
		else:
			data.stats.arena_streak = 0
			if s.tick>=1200:
				money = clampi(18+s.run_coins/4+s.kills,18,65)+g.bonus
				xp = 10+mini(90,s.score/6+3*s.kills+g.done*5)
				cups = g.delta(dead,s.tick)
			elif dead:
				cups = -10 if g.place>5 else 0
	else:
		if s.tick>=1200:
			money = clampi(18+s.run_coins/4+s.kills,18,65)+g.bonus
			xp = 10+mini(90,s.score/6+3*s.kills+g.done*5)
			cups = g.delta(dead,s.tick)
		elif dead:
			cups = -10 if g.place>5 else 0
	cups = maxi(-int(data.trophies),cups)
	data.stats.peak_cups = maxi(data.stats.peak_cups,maxi(data.trophies,data.trophies+cups))
	if not m and g.king:
		data.stats.crowns += 1
	data.trophies += cups
	if dead or (m and not won):
		data.losses += 1
	data.rescued_mask |= s.deck.collected
	money = roundi((money+s.battle_money)*s.bonus.coins)
	if titan:
		money = roundi(money*1.5)
		xp = roundi(xp*1.5)
	var before: int = data.coins
	data.coins += money
	data.total_crystals += s.score
	award_xp(xp)
	money = data.coins-before
	data.stats.runs += 1
	data.stats.kills += s.kills
	data.stats.head_eats += s.head_eats
	data.stats.eggs_cracked += s.eggs
	data.stats.contracts_done += g.done
	data.stats.best_level = maxi(data.stats.best_level,g.best)
	data.stats.best_score = maxi(data.stats.best_score,s.score)
	var gift := false
	if won and m and m.number()==0 and not bool(data.welcome_gift_done):
		data.welcome_gift_done = true
		data.free_chests += 1
		gift = true
	save()
	return {"dead":dead,"last_cause":s.last_cause,"coins":money,"xp":xp,"cups":cups,"stars":earned,"fresh":fresh,"place":g.place,"best":g.best,"kills":s.kills,"contracts":g.done,"score":s.score,"welcome_gift":gift,"tournament":tournament,"arena_won":tournament and won,"arena_wins":data.stats.arena_wins,"arena_streak":data.stats.arena_streak,"streak_bonus":streak_bonus,"survivors":s.alive}

const BASIC := [0,1,3,4,6,7,9,10]

func chest(gold: bool,roll: int = -1) -> int:
	var d := data
	var key := "gold_chests" if gold else "free_chests"
	var price := 500 if gold else 200
	if d[key]>0:
		d[key] -= 1
	elif d.coins<price:
		return -1
	else:
		d.coins -= price
	if roll<0:
		roll = randi_range(0,99)
	var rarity := 0 if roll<70 else (1 if roll<97 else 2)
	if gold:
		d.chest_pity = (d.chest_pity+1)%5
		rarity = 3 if roll>=92 else (2 if roll>=55 or d.chest_pity==0 else 1)
	var id: int = randi_range(0,11) if gold and rarity>=2 else BASIC[randi_range(0,7)]
	d.inventory.append({"id":id,"rarity":rarity,"level":1})
	award_xp(60 if gold else 25)
	return d.inventory.size()-1
