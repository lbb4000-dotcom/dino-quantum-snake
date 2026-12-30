extends Node
# v2.8 acceptance: Batch 4 owner dinosaur art, Dino Base rework, animated WebP park,
# Star Chests explanation, packaging inventory and zero-drift Home frames.
var passed := 0
var failed := 0
var fixture_dir: String
var root: Window
const DINO_STEMS: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
const OLD_STEMS: Array[String] = ["chest_common.webp","chest_gold.webp","talent_0_length.webp","talent_1_dash.webp","talent_2_magnet.webp","talent_3_charge.webp","talent_4_guard.webp","talent_5_coins.webp","gear_00_fangs.webp","gear_01_cryo.webp","gear_02_blade.webp","gear_03_carbon.webp","gear_04_ankylo.webp","gear_05_aegis.webp","gear_06_raptor.webp","gear_07_turbine.webp","gear_08_supernova.webp","gear_09_greed.webp","gear_10_magnet.webp","gear_11_metatron.webp"]
const BATCH5_STEMS: Array[String] = ["boss_0_raptor","boss_1_spino","boss_2_mosa","boss_3_ptera","boss_4_rex","arena_crown"]
# v2.9.7 DEF-18g Step A2: thirty delivered Variant-2 animation frames appended after 46 accepted owner illustrations.
const ANIM_STEMS: Array[String] = ["dino_00_raptor_walk1","dino_00_raptor_walk2","dino_00_raptor_trans","dino_01_spino_walk1","dino_01_spino_walk2","dino_01_spino_trans","dino_04_trex_walk1","dino_04_trex_walk2","dino_04_trex_trans","dino_05_trice_walk1","dino_05_trice_walk2","dino_05_trice_trans","dino_06_ankylo_walk1","dino_06_ankylo_walk2","dino_06_ankylo_trans","dino_07_stego_walk1","dino_07_stego_walk2","dino_07_stego_trans","dino_08_brachio_walk1","dino_08_brachio_walk2","dino_08_brachio_trans","dino_09_diplo_walk1","dino_09_diplo_walk2","dino_09_diplo_trans","dino_02_mosa_swim","dino_02_mosa_peak","dino_02_mosa_splash_dive","dino_03_ptera_takeoff","dino_03_ptera_flight_up","dino_03_ptera_flight_down"]

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS ",message)
	else:
		failed += 1
		push_error("FAIL " + message)

func seed_profile(storage: SaveManager) -> void:
	var d: Dictionary = storage.blank()
	d.settings.language = "ru"
	d.settings.music_volume = 0.0
	d.settings.sfx_volume = 0.0
	d.prologue_seen = true
	d.tutorial_done = true
	d.welcome_gift_done = true
	d.coins = 1280
	d.xp = 1250
	d.pilot_level = 7
	d.pilot_paid = 7
	d.trophies = 450
	d.free_chests = 1
	d.rescued_mask = 1023
	d.active_companion = 4
	d.unlocked_stage = 29
	for i: int in 29:
		d.stage_stars[i] = 3
	d.stage_stars[29] = 1
	d.stats.runs = 1
	d.stats.crowns = 1
	d.stats.kills = 37
	d.stats.head_eats = 12
	d.stats.bosses_defeated = 2
	d.stats.eggs_cracked = 5
	d.stats.fusions = 1
	d.stats.contracts_done = 3
	d.stats.best_level = 10
	d.stats.best_score = 1234
	d.stats.fully_equipped = 4
	d.medals_mask = (1<<0)|(1<<2)|(1<<6)|(1<<8)
	d.talents = [3,5,2,4,0,1]
	d.active_skin = 0
	d.inventory = [
		{"id":0,"rarity":0,"level":2},{"id":4,"rarity":1,"level":2},
		{"id":7,"rarity":0,"level":1},{"id":11,"rarity":3,"level":4},
		{"id":6,"rarity":1,"level":3},{"id":8,"rarity":2,"level":3},
		{"id":9,"rarity":3,"level":2},{"id":10,"rarity":2,"level":1},
		{"id":1,"rarity":1,"level":3},{"id":2,"rarity":3,"level":5},
		{"id":3,"rarity":1,"level":2},{"id":5,"rarity":2,"level":3}]
	d.equipped = [0,1,2,3]
	storage.data = d

func _sync_hub_pose(hub: Node, t: float) -> void:
	hub.clock = t
	hub.evaluate_dino_poses()

func _webp_count(path: String) -> int:
	var total := 0
	var dir := DirAccess.open(path)
	if dir==null:
		return 0
	for name: String in dir.get_files():
		if name.to_lower().ends_with(".webp"):
			total += 1
	return total

func run_checks() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var original_diag: bool = Loc.diagnostics

	# --- 1. Provenance: 36 distinct owner originals (Batch 5 closes the set), SHA-256 of source and
	# output, strict budgets. Clean CI checkouts omit build/, so they verify an identical snapshot.
	var live_manifest := "res://build/v2.6.0-ui-art-provenance.json"
	var manifest_path: String = live_manifest if FileAccess.file_exists(live_manifest) else "res://tests/v290_owner_art_manifest.json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	var manifest: Dictionary = parsed if parsed is Dictionary else {}
	var entries: Array = manifest.get("entries",[])
	var expected_names: Array[String] = OLD_STEMS.duplicate()
	for stem_d: String in DINO_STEMS:
		expected_names.append(stem_d+".webp")
	for stem_b: String in BATCH5_STEMS:
		expected_names.append(stem_b+".webp")
	for stem_a: String in DINO_STEMS:
		expected_names.append(stem_a+"_action.webp")
	for stem_n: String in ANIM_STEMS:
		expected_names.append(stem_n+".webp")
	const MANIFEST_SHA256 := "8144c042da4c51ade65dd33f85acf833b37d8bed13d1fe5a8f4ebbe8600315c1"
	var raw_available: bool = FileAccess.file_exists("res://assets_raw/ui/dino/dino_00_raptor.png")
	var snapshot_ok: bool = raw_available or (FileAccess.file_exists(manifest_path) and FileAccess.get_sha256(manifest_path)==MANIFEST_SHA256)
	var owner_ok: bool = snapshot_ok and manifest.get("version","")=="2.6.0" and int(manifest.get("version_code",0))==21 and int(manifest.get("owner_count",0))==76 and int(manifest.get("fallback_count",-1))==0 and entries.size()==76
	var seen_names := {}
	var lossless_names: Array[String] = []
	for k: int in entries.size():
		var e: Dictionary = entries[k]
		var stem: String = String(e.get("name",""))
		var is_idle: bool = stem in [DINO_STEMS[0]+".webp",DINO_STEMS[1]+".webp",DINO_STEMS[2]+".webp",DINO_STEMS[3]+".webp",DINO_STEMS[4]+".webp",DINO_STEMS[5]+".webp",DINO_STEMS[6]+".webp",DINO_STEMS[7]+".webp",DINO_STEMS[8]+".webp",DINO_STEMS[9]+".webp"]
		var is_action: bool = stem.begins_with("dino_") and stem.ends_with("_action.webp")
		var is_anim: bool = stem in expected_names.slice(46)
		var is_dino: bool = is_idle or is_action or is_anim
		var is_boss: bool = stem.begins_with("boss_")
		var is_crown: bool = stem=="arena_crown.webp"
		var is_detailed: bool = is_idle or is_action or is_boss or is_crown
		var out_path: String = ("res://assets/ui/dino/" if is_dino else ("res://assets/ui/bosses/" if is_boss else "res://assets/ui/"))+stem
		var source_path: String = "res://"+String(e.get("source",""))
		var n: int = int(e.get("bytes",0))
		owner_ok = owner_ok and e.get("provenance","")=="owner" and not seen_names.has(stem) and stem==expected_names[k]
		var reported_size: Array = e.get("size",[0,0])
		owner_ok = owner_ok and e.get("mode","")=="RGBA" and reported_size.size()==2 and int(reported_size[0])==256 and int(reported_size[1])==256 and n>=(20*1024) and n<=(35*1024 if is_detailed else 30*1024)
		owner_ok = owner_ok and FileAccess.file_exists(out_path) and FileAccess.get_sha256(out_path)==String(e.get("sha256",""))
		if raw_available:
			owner_ok = owner_ok and FileAccess.file_exists(source_path) and FileAccess.get_sha256(source_path)==String(e.get("source_sha256",""))
		if is_idle:
			owner_ok = owner_ok and String(e.get("source",""))=="assets_raw/ui/dino/"+DINO_STEMS[k-20]+".png" and e.get("encoding","") in ["lossless","lossy-rgba"]
			if e.get("encoding","")=="lossless":
				lossless_names.append(stem)
		elif is_action:
			owner_ok = owner_ok and String(e.get("source",""))=="assets_raw/ui/dino/"+stem.get_basename()+".png" and e.get("encoding","") in ["lossless","lossy-rgba"]
			if e.get("encoding","")=="lossless":
				lossless_names.append(stem)
		elif is_anim:
			owner_ok = owner_ok and String(e.get("source",""))=="assets_raw/ui/dino/"+stem.get_basename()+".png" and e.get("encoding","") in ["lossy-rgba","lossless"]
		elif is_boss:
			owner_ok = owner_ok and String(e.get("source",""))=="assets_raw/ui/bosses/"+BATCH5_STEMS[k-30]+".png" and e.get("encoding","") in ["lossless","lossy-rgba"]
		elif is_crown:
			owner_ok = owner_ok and String(e.get("source",""))=="assets_raw/ui/arena_crown.png" and e.get("encoding","") in ["lossless","lossy-rgba"]
		else:
			owner_ok = owner_ok and e.get("encoding","")=="lossy-rgba"
		seen_names[stem] = true
	check(owner_ok and seen_names.size()==76 and lossless_names==["dino_00_raptor.webp","dino_08_brachio.webp","dino_08_brachio_action.webp"],"v2.9.7 A2 provenance: 76/76 distinct owner illustrations, 0 fallback; the accepted thirty-six keep their original order and SHA-256, ten action poses follow, then thirty delivered Variant-2 animation frames with verified source/output SHA-256. All are 256x256 RGBA (accepted files stay inside their original budgets; all 30 new frames are RGBA WebP inside 20-30 KiB, lossless where a simple silhouette needs it to reach the lower bound; the three slender lossless accepted files remain untouched: raptor, brachio and brachio_action)")

	var inventory: int = _webp_count("res://assets/ui")+_webp_count("res://assets/ui/dino")+_webp_count("res://assets/ui/bosses")+_webp_count("res://assets/portraits")+_webp_count("res://assets/scenes")+_webp_count("res://assets/brand")
	var pack_src := FileAccess.get_file_as_string("res://tools/package_android.py")
	var anim_pack_ok := true
	for stem_n: String in ANIM_STEMS:
		anim_pack_ok = anim_pack_ok and pack_src.contains(stem_n)
	var inventory_ok: bool = inventory==98 and _webp_count("res://assets/ui")==24 and _webp_count("res://assets/ui/dino")==50 and _webp_count("res://assets/ui/bosses")==5 and _webp_count("res://assets/scenes")==11 and pack_src.contains("webp_present != 98") and pack_src.contains("len(pictures) + len(scenes) + len(brand) != 98") and pack_src.contains("dino_00_raptor dino_01_spino dino_02_mosa dino_03_ptera dino_04_trex") and pack_src.contains("dino_05_trice dino_06_ankylo dino_07_stego dino_08_brachio dino_09_diplo") and pack_src.contains("dino_00_raptor_action") and pack_src.contains("dino_09_diplo_action") and pack_src.contains("boss_0_raptor boss_1_spino boss_2_mosa boss_3_ptera boss_4_rex arena_crown") and pack_src.contains("scene_11_dino_park") and pack_src.contains("98 WebP") and anim_pack_ok
	check(inventory_ok,"v2.9.7 A2 asset inventory and packager agree on 98 source WebP: 76 owner illustrations (20 icons +10 idle +6 boss/crown +10 action +30 Variant-2 frames) +7 portraits +11 scenes +3 characters/emblems +1 brand logo; the APK gate expects all 76 owner stems including thirty delivered animation frames [inventory=%d dino=%d anim_in_pack=%s]" % [inventory,_webp_count("res://assets/ui/dino"),str(anim_pack_ok)])

	# --- 2. Fresh menu fixture with all ten dinosaurs, active companion Tyrannosaurus.
	var folder := fixture_dir.path_join("v280_audit")
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	seed_profile(storage)
	if not storage.save():
		check(false,"v2.8 fixture save")
		return
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(folder)
	root.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	m.set_process(false)
	var base_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	var workshop_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var meta_src := FileAccess.get_file_as_string("res://src/meta_screen.gd")
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var bases: Array = m.DINO_ART

	# --- 3. Dino Base: real textures, no vector dinosaur code, large grid art + inspector art.
	var art_ok: bool = bases.size()==10
	for j: int in 10:
		art_ok = art_ok and bases[j] is Texture2D and (bases[j] as Texture2D).get_size()==Vector2(256,256) and (bases[j] as Texture2D).resource_path.ends_with("/assets/ui/dino/"+DINO_STEMS[j]+".webp")
	var base_clean: bool = not workshop_src.contains("assets/arena/dinos.svg") and not workshop_src.contains("const DINO :=") and not workshop_src.contains("func icon(tex") and not workshop_src.contains("draw_texture_rect_region(DINO") and not workshop_src.contains("icon(DINO") and not workshop_src.contains("DINO_ATLAS")
	var cards_visual: bool = workshop_src.contains("const PET_LOCKED := Color(0.14,0.20,0.28,0.72)") and workshop_src.contains("const PET_SIDE := 128.0") and workshop_src.contains("const PET_ART_SIDE := 92.0") and workshop_src.contains("draw_texture_rect(DINO_ART[j],art_rect,false,Color.WHITE if owned else PET_LOCKED)") and workshop_src.contains("panel(r.grow(4.0),Color(GOLD,0.10),Color(CYAN,0.86),23,false)") and workshop_src.contains("panel(r,INK.lerp(GOLD,0.20),GOLD,19,false)") and workshop_src.contains("panel(badge,GOLD,Color(\"92ffee\"),13,false)") and workshop_src.contains("line(Loc.t(\"В БОЮ\"),badge.position.x+2.0,badge.position.y+20.0,badge.size.x-4.0,17,INK)") and workshop_src.contains("draw_pet_lock(Vector2(info_x+info_w*0.5,r.position.y+29.0))") and workshop_src.contains("line(\"✓\",info_x+20.0,r.position.y+37.0,info_w-40.0,22,Color(\"6cffb0\"))") and workshop_src.contains("line(Loc.t(\"Спасён\"),info_x,r.position.y+70.0,info_w,17,Color(\"79f6d5\"))")
	check(art_ok and base_clean and cards_visual,"v2.8 DEF-09 removes the vector dinosaur atlas, icon() helper and procedural portraits from Dino Base; ten distinct 256px RGBA owner WebPs supply full-colour saved cards, the exact dark modulate for locked cards, gold+turquoise active frame and solid В БОЮ/ACTIVE badge, green saved tick and small vector padlock only as a corner icon")

	# Geometry of the 2-row/5-column grid and the lower horizontal techno-card.
	m.show_screen(m.Screen.BASE)
	var layout_ok: bool = m.back_box()==m.HANGAR_BACK and m.HANGAR_BACK==Rect2(812,44,184,54) and m.back_box()==Rect2(812,44,184,54)
	var grid_rects: Array[Rect2] = []
	for j: int in 10:
		var r: Rect2 = m.pet_box(j)
		layout_ok = layout_ok and r==Rect2(40+(j%5)*242.0,124+floori(j/5.0)*190.0,232,182) and not r.intersects(m.UPDATE_PILL) and not r.intersects(m.HANGAR_BACK) and not r.intersects(m.PET_FRAME) and not r.intersects(m.PET)
		var art_rect := Rect2(r.position+Vector2(8,8),Vector2(128,128))
		var status_rect := Rect2(r.position.x+144.0,r.position.y+11.0,80.0,28.0)
		layout_ok = layout_ok and r.encloses(art_rect) and r.encloses(status_rect) and art_rect.size.x==art_rect.size.y and art_rect.end.x<=status_rect.position.x and art_rect.end.x<r.end.x-8.0 and art_rect.end.y<r.position.y+164.0 and status_rect.end.x<=r.end.x-8.0 and status_rect.end.y<r.position.y+164.0
		for prior: Rect2 in grid_rects:
			layout_ok = layout_ok and not r.intersects(prior)
		grid_rects.append(r)
	var card_bottom: float = m.pet_box(5).end.y
	var inspector_art := Rect2(m.PET_ART-Vector2.ONE*m.PET_ART_SIDE*0.5,Vector2.ONE*m.PET_ART_SIDE)
	var inspector_ok: bool = m.PET_FRAME==Rect2(48,508,1184,188) and m.PET==Rect2(936,570,266,64) and m.PET_ART==Vector2(112,602) and m.PET_ART_SIDE==92.0 and m.PET_FRAME.position.y-card_bottom==12.0 and m.PET_FRAME.end.y<720.0 and m.PET_FRAME.encloses(m.PET) and m.PET_FRAME.encloses(inspector_art) and not m.PET.intersects(inspector_art) and inspector_art.position.x>=m.PET_FRAME.position.x+18.0 and m.PET.position.x>=m.PET_FRAME.position.x+888.0
	var inspector_src: bool = workshop_src.contains("const PET_FRAME := Rect2(48,508,1184,188)") and workshop_src.contains("const PET := Rect2(936,570,266,64)") and workshop_src.contains("panel(PET_FRAME,Color(\"0a1a34\"),Color(current,0.68),17)") and workshop_src.contains("draw_texture_rect(DINO_ART[animal],Rect2(PET_ART-Vector2.ONE*PET_ART_SIDE*0.5,Vector2.ONE*PET_ART_SIDE),false,Color.WHITE if owned_now else PET_LOCKED)") and workshop_src.contains("line(Loc.t(\"Пассивный бонус: \")+Loc.t(G.PASSIVE[animal]),202,PET_FRAME.position.y+83.0,692,24,CYAN,true)") and workshop_src.contains("line(Loc.t(\"Активный навык: \")+Loc.t(G.TASK[G.ROLES[animal]]),202,PET_FRAME.position.y+122.0,692,22,FONT_COLOR,true)") and workshop_src.contains("button(PET,dino_action_text(d,animal),GOLD if active_now else (CYAN if owned_now else PALE),owned_now,23)")
	check(layout_ok and inspector_ok and inspector_src,"v2.8 DEF-09 geometry: В МЕНЮ uses Hangar's pinned Rect2(812,44,184,54); ten non-overlapping 232x182 cards form two rows of five under the header; each holds a square 128px texture and a separate 80px status rail; the lower 1184x188 Arsenal-style DETAIL card holds a 92px preview, name, passive and active skill plus the 266x64 action button, with no overlaps")

	# All three card states and every action/condition in Russian and English.
	var d: Dictionary = m.save.data
	var mixed_mask: int = (1<<0)|(1<<1)|(1<<4)|(1<<6)|(1<<7)|(1<<9)
	d.rescued_mask = mixed_mask
	d.active_companion = 4
	m.show_screen(m.Screen.BASE)
	var empty := {"rescued_mask":0,"active_companion":-1}
	var ru_labels: bool = m.animal==4 and m.dino_owned(d,4) and m.dino_active(d,4) and m.dino_owned(d,0) and not m.dino_active(d,0) and not m.dino_owned(d,2) and m.dino_action_text(d,4)=="В БОЮ" and m.dino_action_text(d,0)=="ВЫБРАТЬ В БОЙ" and m.dino_action_text(d,2)=="Победи босса 3-6" and m.dino_action_text(d,8)=="Яйцо в Сезоне 4"
	for j: int in 5:
		var locked_label: String = m.dino_action_text(empty,j)
		ru_labels = ru_labels and locked_label==("Победи босса %d-6" % (j+1))
		var tokens: PackedStringArray = m.dino_condition_lines(j)
		ru_labels = ru_labels and tokens.size()==2 and tokens[0]=="Босс" and tokens[1]==("%d-6" % (j+1))
		ru_labels = ru_labels and not m.dino_owned(empty,j) and not m.dino_active(empty,j)
	for j: int in range(5,10):
		ru_labels = ru_labels and m.dino_action_text(empty,j)==("Яйцо в Сезоне %d" % (j-4))
		var egg_tokens: PackedStringArray = m.dino_condition_lines(j)
		ru_labels = ru_labels and egg_tokens.size()==2 and egg_tokens[0]=="Яйцо /" and egg_tokens[1]==("Сезон %d" % (j-4))
	check(ru_labels,"v2.8 DEF-09 RU states / v2.9.2 DEF-20: saved Tyrannosaurus reads В БОЮ, non-active ВЫБРАТЬ В БОЙ, bosses keep Победи босса X-6; seasonal egg dinosaurs read Яйцо в Сезоне 1..5 and wrap as Яйцо / + Сезон N")

	Loc.locale_override = "en"
	Loc.apply("en")
	var en_labels: bool = m.dino_action_text(d,4)=="ACTIVE" and m.dino_action_text(d,0)=="CHOOSE FOR BATTLE" and m.dino_action_text(d,2)=="Defeat boss 3-6" and m.dino_action_text(d,8)=="Egg in Season 4" and Loc.t(m.STAR_HINT)=="Earn ★ stars in Campaign — unlock chests with coins and keys"
	var boss_tokens: PackedStringArray = m.dino_condition_lines(2)
	var egg_en: PackedStringArray = m.dino_condition_lines(8)
	en_labels = en_labels and boss_tokens.size()==2 and boss_tokens[0]=="Boss" and boss_tokens[1]=="3-6" and egg_en.size()==2 and egg_en[0]=="Egg /" and egg_en[1]=="Season 4"
	var en_new_keys: Array[String] = ["В БОЮ","ВЫБРАТЬ В БОЙ","Спасён","Босс %d-6","Яйцо в Сезоне %d","Яйцо / Сезон %d","Пассивный бонус: ","Активный навык: ",m.STAR_HINT]
	for key: String in en_new_keys:
		var value: String = Loc.t(key) if key!="Босс %d-6" and key!="Яйцо в Сезоне %d" and key!="Яйцо / Сезон %d" else Loc.tf(key,[3])
		en_labels = en_labels and not value.is_empty() and value!=key and not Loc.has_cyrillic(value) and not Loc.has_px(value)
	en_labels = en_labels and Loc.t("Золотое яйцо")=="Golden Egg"
	check(en_labels,"v2.8 DEF-09 and EN localization / v2.9.2 DEF-20: ACTIVE / CHOOSE FOR BATTLE / RESCUED / Defeat boss X-6 / Egg in Season N / Egg / Season N / Passive bonus / Active skill and the star sentence are clean English with zero Cyrillic and zero px")

	# Real mouse path: inspect saved non-active, choose it, then try a locked card.
	Loc.locale_override = "ru"
	Loc.apply("ru")
	d.rescued_mask = mixed_mask
	d.active_companion = 4
	m.show_screen(m.Screen.BASE)
	m.press(m.pet_box(0).get_center())
	var inspect_saved: bool = m.animal==0 and int(d.active_companion)==4 and m.dino_action_text(d,0)=="ВЫБРАТЬ В БОЙ"
	m.press(m.PET.get_center())
	var chosen: bool = m.animal==0 and int(d.active_companion)==0 and m.dino_active(d,0) and not m.dino_active(d,4)
	m.press(m.pet_box(2).get_center())
	var locked_selected: bool = m.animal==2 and not m.dino_owned(d,2)
	m.press(m.PET.get_center())
	var blocked: bool = int(d.active_companion)==0 and m.animal==2 and not m.dino_owned(d,2) and m.dino_action_text(d,2)=="Победи босса 3-6"
	m.press(m.pet_box(4).get_center())
	m.press(m.PET.get_center())
	var restored_active: bool = int(d.active_companion)==4 and m.dino_active(d,4)
	check(inspect_saved and chosen and locked_selected and blocked and restored_active,"v2.8 DEF-09 interaction: clicking a saved non-active card only inspects it, the right-hand ВЫБРАТЬ В БОЙ commits the new active companion; clicking a locked card shows its dim portrait and padlock but the disabled action changes nothing; saved selection restores")

	# Render both real localized Dino Base variants while all states are on screen.
	Loc.diagnostics = true
	Loc.diagnostic_missing.clear()
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	Loc.locale_override = "en"
	Loc.apply("en")
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var base_missing: Array = Loc.diagnostic_missing.keys()
	check(base_missing.is_empty(),"v2.8 Dino Base renders mixed RU and EN states without one missing localization key [missing=%s]" % str(base_missing))
	Loc.diagnostics = original_diag
	Loc.locale_override = "ru"
	Loc.apply("ru")

	# --- 4. Home park: DEF-18 replaced the 2019-era linear back-and-forth with a living cycle.
	# Keep this legacy assertion count as a concise v2.8 regressions guard; exhaustive DEF-18
	# turn, bounds, breathing, sorting and drawability gates live in tests/v291_checks.gd.
	var hub: BaseHub = m.base_hub
	# The mirror pool is prepared on Home activation and released when another screen is active.
	m.show_screen(m.Screen.HOME)
	hub.clock = 0.0
	hub.evaluate_dino_poses()
	var arrays_ok: bool = hub.DINO_ART.size()==10 and hub.DINO_KINDS.size()==10 and hub.DINO_SIDES.size()==10 and hub.DINO_NATIVE_FACING.size()==10 and hub.DINO_PERIODS.size()==10 and hub.DINO_PHASES.size()==10 and hub.DINO_SPANS.size()==10 and hub.DINO_ANCHORS.size()==10 and hub.dino_mirrored_art.size()==10 and hub.dino_order.size()==10
	var kinds_ok: bool = hub.DINO_KINDS[2]==1 and hub.DINO_KINDS[3]==2
	for i: int in 10:
		arrays_ok = arrays_ok and (hub.DINO_ART[i] as Texture2D).get_size()==Vector2(256,256) and (hub.DINO_ART[i] as Texture2D).resource_path.ends_with("/assets/ui/dino/"+DINO_STEMS[i]+".webp") and hub.DINO_NATIVE_FACING[i]==1
		kinds_ok = kinds_ok and hub.DINO_KINDS[i]==(1 if i==2 else (2 if i==3 else 0))
	var home_src_ok: bool = not base_src.contains("assets/arena/dinos.svg") and not base_src.contains("DINO_ATLAS") and not base_src.contains("DINO_TINTS") and not base_src.contains("DINO_FLIP") and not base_src.contains("Vector2(facing*side") and not base_src.contains("draw_texture_rect_region(DINO_ART") and not base_src.contains("draw_texture_rect(dino_mirrored_art") and not base_src.contains("dino_" + "life.gdshader") and not base_src.contains("Shader" + "Material") and not base_src.contains("material_set_param") and base_src.contains("const DINO_NATIVE_FACING: Array[int] = [1,1,1,1,1,1,1,1,1,1]") and base_src.contains("const DINO_ACTION_ART := [") and base_src.contains("var idle_sprites: Array[Sprite2D] = []") and base_src.contains("_advance_hub_fades") and base_src.contains("_calm_walk_ease") and base_src.contains("class HubBackdrop extends Node2D") and base_src.contains("_draw_park_dinos()")
	check(arrays_ok and kinds_ok and home_src_ok,"v2.9.4 Home plain-sprite contract: material-free persistent pairs, ten IDLE + ten ACTION pre-mirrored RGBA ImageTextures, no UV shader/mirror sampler or stepped gait in source; typed pose tables, flat lawn routes and layered backdrop retained")
	var mirror_ok: bool = hub.dino_mirrored_art.size()==10 and hub.dino_order.size()==10
	for i: int in 10:
		var oi: Image = (hub.DINO_ART[i] as Texture2D).get_image()
		var mi: Image = hub.dino_mirrored_art[i].get_image()
		mirror_ok = mirror_ok and oi.get_size()==Vector2i(256,256) and mi.get_size()==Vector2i(256,256)
		for sy: int in [0,17,53,97,131,173,211,255]:
			for sx: int in [0,17,53,97,131,173,211,255]:
				var a: Color = oi.get_pixel(255-sx,sy)
				var b: Color = mi.get_pixel(sx,sy)
				# Fully transparent texels carry no visible RGB; opaque/AA texels must match after the 8-bit texture round-trip.
				mirror_ok = mirror_ok and absf(a.a-b.a)<0.0001 and (a.a<=0.0001 or (absf(a.r-b.r)<0.01 and absf(a.g-b.g)<0.01 and absf(a.b-b.b)<0.01))
	var pose_ok: bool = true
	for t: float in [0.0,1.25,hub.DINO_PERIODS[0]*0.485]:
		hub.clock = t
		hub.evaluate_dino_poses()
		var seen_mask := 0
		for slot: int in 8:
			var di: int = hub.dino_order[slot]
			seen_mask |= 1 << di
			pose_ok = pose_ok and hub.DINO_KINDS[di] == 0
			if slot > 0:
				pose_ok = pose_ok and hub.dino_y[hub.dino_order[slot-1]] <= hub.dino_y[di]
		pose_ok = pose_ok and seen_mask == 0x3F3 and hub.dino_order[8] == -1 and hub.dino_order[9] == -1
	check(mirror_ok and pose_ok,"v2.9.2 DEF-18b pre-mirrored textures are exact horizontal pixel flips of the untouched owner WebPs; the painter order is the dynamic ascending-foot-Y insertion sort over all eight land species (0,1,4,5,6,7,8,9), checked at three clock values")
	var live_on: bool = false
	d.rescued_mask = 1023
	d.active_companion = 4
	hub.clock = 0.0
	m.show_screen(m.Screen.HOME)
	await get_tree().process_frame
	live_on = hub.visible and hub.is_processing() and hub.art!=null and hub.rescued_dinos()==10 and m.save.data.active_companion==4
	m.set_process(true)
	Loc.diagnostics = original_diag
	Loc.locale_override = "ru"
	Loc.apply("ru")
	hub.rebuild_texts()
	hub.clock = 0.0
	m.queue_redraw()
	for i: int in 1800:
		await get_tree().process_frame
	var ru_mem: int = OS.get_static_memory_usage()
	var ru_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var ru_clock: float = hub.clock
	var ru_net: int = 0
	var ru_obj_net: int = 0
	var ru_stable_frames: bool = true
	var ru_max_abs: int = 0
	var ru_bad_frame: int = -1
	var ru_obj_max_abs: int = 0
	for i: int in 120:
		await get_tree().process_frame
		ru_net = OS.get_static_memory_usage()-ru_mem
		ru_obj_net = int(Performance.get_monitor(Performance.OBJECT_COUNT))-ru_obj
		ru_max_abs = maxi(ru_max_abs,absi(ru_net))
		ru_obj_max_abs = maxi(ru_obj_max_abs,absi(ru_obj_net))
		if (ru_net!=0 or ru_obj_net!=0) and ru_bad_frame<0:
			ru_bad_frame = i
		ru_stable_frames = ru_stable_frames and ru_net==0 and ru_obj_net==0
	var ru_advanced: float = hub.clock-ru_clock
	print("V291 HOME RU samples=120 net_bytes=",ru_net," objects=",ru_obj_net," max_abs_bytes=",ru_max_abs," max_abs_objects=",ru_obj_max_abs," clock_delta=",ru_advanced," live=",live_on)
	check(live_on and ru_stable_frames and ru_net==0 and ru_obj_net==0 and ru_advanced>1.5,"v2.9.1 DEF-18 Home live RU render with all 10 owner WebPs keeps exactly 0 static bytes and 0 objects of drift across each of 120 measured frames while the park clock advances %.3f s" % ru_advanced)
	Loc.locale_override = "en"
	Loc.apply("en")
	hub.rebuild_texts()
	hub.clock = 0.0
	m.queue_redraw()
	for i: int in 600:
		await get_tree().process_frame
	var en_mem: int = OS.get_static_memory_usage()
	var en_obj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var en_clock: float = hub.clock
	var en_net: int = 0
	var en_obj_net: int = 0
	var en_stable_frames: bool = true
	var en_max_abs: int = 0
	var en_obj_max_abs: int = 0
	for i: int in 120:
		await get_tree().process_frame
		en_net = OS.get_static_memory_usage()-en_mem
		en_obj_net = int(Performance.get_monitor(Performance.OBJECT_COUNT))-en_obj
		en_max_abs = maxi(en_max_abs,absi(en_net))
		en_obj_max_abs = maxi(en_obj_max_abs,absi(en_obj_net))
		en_stable_frames = en_stable_frames and en_net==0 and en_obj_net==0
	var en_advanced: float = hub.clock-en_clock
	print("V291 HOME EN samples=120 net_bytes=",en_net," objects=",en_obj_net," max_abs_bytes=",en_max_abs," max_abs_objects=",en_obj_max_abs," clock_delta=",en_advanced)
	check(ru_max_abs==0 and ru_obj_max_abs==0 and en_max_abs==0 and en_obj_max_abs==0,"v2.9.1 DEF-18 Home RU and EN 120-frame ledgers contain no transient allocation either: every sampled frame reports 0 bytes and 0 objects")
	check(en_stable_frames and en_net==0 and en_obj_net==0 and en_advanced>1.5,"v2.9.1 DEF-18 Home live EN render with all 10 owner WebPs keeps exactly 0 static bytes and 0 objects of drift across each of 120 measured frames while the park clock advances %.3f s" % en_advanced)
	Loc.locale_override = "ru"
	Loc.apply("ru")
	hub.rebuild_texts()

	# --- 5. Star Chests explanation: exact copy, measured position, owner chest art and clean render.
	var ru_hint: String = m.STAR_HINT
	var ru_hint_w: float = ThemeDB.fallback_font.get_string_size(Loc.t(ru_hint),HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
	Loc.locale_override = "en"
	Loc.apply("en")
	var en_hint: String = Loc.t(ru_hint)
	var en_hint_w: float = ThemeDB.fallback_font.get_string_size(en_hint,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var star_geom: bool = ru_hint=="Собирай звёзды ★ в Кампании — открывай сундуки с монетами и ключами" and en_hint=="Earn ★ stars in Campaign — unlock chests with coins and keys" and ru_hint_w<=1196.0 and en_hint_w<=1196.0 and m.STAR_HINT_Y==123.0 and m.STAR_ROW_Y==226.0 and m.STAR_ROW_STEP==86.0
	var star_rows: Array[Rect2] = []
	for j: int in 4:
		var rr: Rect2 = m.claim_box(true,j)
		star_geom = star_geom and rr==Rect2(1030,226+j*86.0,194,68) and rr.position.y>m.STAR_HINT_Y+65.0 and not rr.intersects(m.SUB_BACK)
		star_rows.append(rr)
	star_geom = star_geom and not star_rows[0].intersects(star_rows[1]) and not star_rows[1].intersects(star_rows[2]) and not star_rows[2].intersects(star_rows[3])
	var stars_src: bool = meta_src.contains("const STAR_HINT := \"Собирай звёзды ★ в Кампании — открывай сундуки с монетами и ключами\"") and meta_src.contains("line(Loc.t(STAR_HINT),42,STAR_HINT_Y,1196,25,FONT_COLOR)") and meta_src.contains("const STAR_ROW_Y := 226.0") and Loc.t("Собирай звёзды ★ в Кампании — открывай сундуки с монетами и ключами")==ru_hint
	Loc.diagnostics = true
	Loc.diagnostic_missing.clear()
	m.show_screen(m.Screen.STARS)
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var star_ru_missing: Array = Loc.diagnostic_missing.keys()
	Loc.locale_override = "en"
	Loc.apply("en")
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var star_en_missing: Array = Loc.diagnostic_missing.keys()
	Loc.diagnostics = original_diag
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var chest_owner: bool = workshop_src.contains("const CHEST_ART := [preload(\"res://assets/ui/chest_common.webp\"),preload(\"res://assets/ui/chest_gold.webp\")]") and workshop_src.contains("draw_texture_rect(CHEST_ART[j],Rect2(x+172,y+54,200,200),false)") and workshop_src.contains("draw_texture_rect(CHEST_ART[clampi(prize_chest-1,0,1)],Rect2(center-Vector2(94,94),Vector2(188,188)),false)") and not meta_src.contains("draw_texture_rect_region(CHEST") and not meta_src.contains("draw_polygon(CHEST")
	check(star_geom and stars_src and star_ru_missing.is_empty() and star_en_missing.is_empty() and chest_owner,"v2.8 Star Chests tab: exact RU/EN explanation sits directly under the tabs at y=123; both 25px lines fit inside 1196px; all four reward rows remain separate and clear of В МЕНЮ; native RU and EN renders have no missing keys; no legacy vector chest survives on the tab, while chest cards and reward popups still reuse owner chest_common/chest_gold WebPs [RU width %.1f, EN width %.1f]" % [ru_hint_w,en_hint_w])

	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
