extends Node
# v2.9 final release gate: Batch 5 owner art, DEF-11..DEF-17 regressions, zero-drift companion.
var passed := 0
var failed := 0
var fixture_dir: String
var root: Window
const DINO_STEMS: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
const BATCH5_STEMS: Array[String] = ["boss_0_raptor","boss_1_spino","boss_2_mosa","boss_3_ptera","boss_4_rex","arena_crown"]
# v2.9.7 DEF-18g Step A2: thirty delivered Variant-2 animation frames appended after the 46 accepted illustrations.
const ANIM_STEMS: Array[String] = ["dino_00_raptor_walk1","dino_00_raptor_walk2","dino_00_raptor_trans","dino_01_spino_walk1","dino_01_spino_walk2","dino_01_spino_trans","dino_04_trex_walk1","dino_04_trex_walk2","dino_04_trex_trans","dino_05_trice_walk1","dino_05_trice_walk2","dino_05_trice_trans","dino_06_ankylo_walk1","dino_06_ankylo_walk2","dino_06_ankylo_trans","dino_07_stego_walk1","dino_07_stego_walk2","dino_07_stego_trans","dino_08_brachio_walk1","dino_08_brachio_walk2","dino_08_brachio_trans","dino_09_diplo_walk1","dino_09_diplo_walk2","dino_09_diplo_trans","dino_02_mosa_swim","dino_02_mosa_peak","dino_02_mosa_splash_dive","dino_03_ptera_takeoff","dino_03_ptera_flight_up","dino_03_ptera_flight_down"]

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS ",message)
	else:
		failed += 1
		push_error("FAIL " + message)

func _webp_count(path: String) -> int:
	var total := 0
	var dir := DirAccess.open(path)
	if dir==null:
		return 0
	for name: String in dir.get_files():
		if name.to_lower().ends_with(".webp"):
			total += 1
	return total

func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e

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
	d.stats.bosses_defeated = 2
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

func run_checks() -> void:
	var original_diag: bool = Loc.diagnostics
	Loc.locale_override = "ru"
	Loc.apply("ru")
	# --- 1. DEF-15: corrected manual, tournament teaching, comics, Metatron, Cyrillic detection.
	var S = load("res://src/screen.gd")
	var screen_src := FileAccess.get_file_as_string("res://src/screen.gd")
	var comic_src := FileAccess.get_file_as_string("res://src/comic_book.gd")
	var manual_ru: bool = S.GUIDE_TITLES==["БОЙ, ВРАГИ И БОССЫ","РОСТ, ЗВЁЗДЫ, КУБКИ И МЕДАЛИ","АНГАР, РЕЛИКВИИ И ДИНО-БАЗА","ТАКТИКА И КВАНТОВЫЙ ТУРНИР"] and S.TIPS.size()==16
	for page: int in 4:
		manual_ru = manual_ru and S.TIPS[page*4].size()==3
		for j: int in 4:
			manual_ru = manual_ru and S.TIPS[page*4+j].size()==3 and not S.TIPS[page*4+j][0].is_empty()
	manual_ru = manual_ru and S.TIPS[7][2]=="В разделе «Медали» ждут 12 наград отряда." and S.TIPS[12]==["Препятствия и барьеры","Колонны, скалы, лёд и пилоны: обходи или тарань.","Кристаллы: Разбей на Рывке, в Мега-Силе или с Ур. 4+."] and S.TIPS[13][2]=="Заходи в бок; мины обходи или сноси в Мега-Силе." and S.TIPS[14][0]=="Квантовый Турнир" and S.TIPS[14][1].contains("Разгон") and S.TIPS[14][1].contains("Отсев с сужением") and S.TIPS[14][1].contains("Финал с Чемпионом") and S.TIPS[14][2]=="Три победы подряд дают Обычный ключ." and S.TIPS[15][0]=="Турели Леонида"
	manual_ru = manual_ru and not screen_src.contains("БОЕВОЕ ЯДРО v2.2") and not screen_src.contains("Разбей хвостом") and not screen_src.contains("подрывай дроном") and not screen_src.contains("В профиле 12 медалей") and not screen_src.contains("Открой все яйца по очереди")
	check(manual_ru,"v2.9 DEF-15 RU manual: fourth page is ТАКТИКА И КВАНТОВЫЙ ТУРНИР with 4x4 cards; biome obstacles and crystals share Препятствия и барьеры; crystal, shield/miner and 12-medal wording corrected; Quantum Tournament explains Разгон, Отсев с сужением, Финал с Чемпионом and the three-win Обычный ключ")
	var ru_five_two: String = "Секретное оружие против\nАртёма! Восемь вагонов\nтушёной капусты! Ха-ха!"
	var ru_five_six: String = "МЕГА-ТЕХНО-РЕКС! Девять\nпластин брони, лава, лёд,\nдроны и сужение арены!"
	var story_ru: bool = comic_src.contains("Артёма! Восемь вагонов") and comic_src.contains("МЕГА-ТЕХНО-РЕКС! Девять") and not comic_src.contains("Шесть вагонов") and not comic_src.contains("Семь\\nпластин")
	Loc.locale_override = "en"
	Loc.apply("en")
	var en_five_two: String = Loc.t(ru_five_two)
	var en_five_six: String = Loc.t(ru_five_six)
	story_ru = story_ru and en_five_two.contains("Eight cars") and not en_five_two.contains("Six cars") and en_five_six.contains("Nine") and en_five_six.contains("armor plates") and not en_five_six.contains("Seven")
	check(story_ru,"v2.9 DEF-15 comics: chapter 5-2 says Восемь вагонов / Eight cars and chapter 5-6 says Девять пластин брони / Nine armor plates; old Six/Seven and Шесть/Семь counts are gone")
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var metatron_ru: String = GearCatalog.value_text({"id":11,"rarity":3,"level":4})
	Loc.locale_override = "en"
	Loc.apply("en")
	var metatron_en: String = GearCatalog.value_text({"id":11,"rarity":3,"level":4})
	var metatron_ok: bool = metatron_ru=="+38.8% · волна 20.1 зв." and metatron_en=="+38.8% · wave 20.1 seg." and not Loc.has_cyrillic(metatron_en) and not Loc.has_px(metatron_en) and FileAccess.get_file_as_string("res://src/gear_catalog.gd").contains('Loc.t("% · волна ")')
	check(metatron_ok,"v2.9 DEF-15 Heart of Metatron value text carries the percent sign in both languages: "+metatron_ru+" / "+metatron_en)
	var yo_ok: bool = Loc.has_cyrillic("Ё") and Loc.has_cyrillic("ё") and Loc.has_cyrillic("Ёжик") and Loc.has_cyrillic("ёлка") and Loc.has_cyrillic("Артём") and not Loc.has_cyrillic("Language / Language") and not Loc.has_cyrillic("EYO")
	check(yo_ok,"v2.9 DEF-15 Loc.has_cyrillic detects uppercase Ё (1025) and lowercase ё (1105) in addition to the basic Cyrillic range")
	var probes: Array[String] = [S.GUIDE_TITLES[3],"Выбирай этап, а режим Титана переключай справа","ДЕЛО НА БАЗЕ!",ru_five_two,ru_five_six,"В разделе «Медали» ждут 12 наград отряда."]
	for page: int in 4:
		probes.append(S.GUIDE_TITLES[page])
		for j: int in 4:
			probes.append_array(S.TIPS[page*4+j])
	Loc.diagnostics = true
	Loc.diagnostic_missing.clear()
	var en_copy_ok := true
	for key: String in probes:
		var value: String = Loc.t(key)
		if value==key or value.is_empty() or Loc.has_cyrillic(value) or Loc.has_px(value):
			en_copy_ok = false
	var copy_missing: Array = Loc.diagnostic_missing.keys()
	en_copy_ok = en_copy_ok and copy_missing.is_empty() and Loc.t(S.GUIDE_TITLES[3])=="TACTICS & QUANTUM TOURNAMENT" and Loc.t(S.TIPS[12][0])=="Obstacles & barriers" and Loc.t(S.TIPS[14][1])=="Three phases: Rush, narrowing Cut, Final with Champion." and Loc.t(S.TIPS[14][2])=="Three wins in a row award a Common Key." and Loc.t("Заходи в бок; мины обходи или сноси в Мега-Силе.")=="Flank them; avoid mines or sweep them in Mega Power."
	Loc.diagnostics = original_diag
	Loc.locale_override = "ru"
	Loc.apply("ru")
	check(en_copy_ok,"v2.9 DEF-15 EN manual and comics: every guide title, 16 boxes x3 lines, both corrected comics and action labels have genuine English; no missing diagnostics, no Cyrillic (including Ё/ё), no px [missing=%s]" % str(copy_missing))
	var flow_src := FileAccess.get_file_as_string("res://.github/workflows/build-android.yml")
	var donate_line := 'donate = os.environ.get("DONATE_URL", "").strip() or "https://mamazanuda.ru/dino-snake/"'
	check(flow_src.count(donate_line)==2 and flow_src.contains("sha512sum --check") and flow_src.contains("DONATE_URL: ${{ vars.DONATE_URL }}"),"v2.9 DEF-16 CI: both GitHub and RuStore profile steps default an empty vars.DONATE_URL to https://mamazanuda.ru/dino-snake/ while keeping URL validation and sha512sum --check of the Godot 4.4.1 template")

	# --- 2. Batch 5 on disk and static artwork wiring independent of a live menu.
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://build/v2.6.0-ui-art-provenance.json")) if FileAccess.file_exists("res://build/v2.6.0-ui-art-provenance.json") else {}
	var entries: Array = manifest.get("entries",[])
	var tail_names: Array[String] = []
	var lossy_new := true
	for k: int in range(30,min(36,entries.size())):
		var e: Dictionary = entries[k]
		tail_names.append(String(e.get("name","")))
		lossy_new = lossy_new and e.get("encoding","")=="lossy-rgba" and int(e.get("bytes",0))>=20*1024 and int(e.get("bytes",0))<=35*1024
	var expected_tail: Array[String] = []
	for stem: String in BATCH5_STEMS:
		expected_tail.append(stem+".webp")
	var expected_actions: Array[String] = []
	for stem: String in DINO_STEMS:
		expected_actions.append(stem+"_action.webp")
	var inventory_ok: bool = int(manifest.get("owner_count",0))==76 and int(manifest.get("fallback_count",-1))==0 and entries.size()==76 and tail_names==expected_tail and lossy_new
	# Clean CI has no build/ manifest: validate only when a complete 76-entry manifest exists.
	# The no-manifest branch below verifies the 98 shipped WebPs and the SHA-pinned clean-CI snapshot.
	var has_full_manifest: bool = entries.size() == 76
	var actions_ok: bool = has_full_manifest
	if has_full_manifest:
		for k: int in range(36,46):
			var ae: Dictionary = entries[k]
			actions_ok = actions_ok and String(ae.get("name",""))==expected_actions[k-36] and String(ae.get("source",""))=="assets_raw/ui/dino/"+DINO_STEMS[k-36]+"_action.png" and ae.get("encoding","") in ["lossy-rgba","lossless"] and int(ae.get("bytes",0))>=20*1024 and int(ae.get("bytes",0))<=35*1024
	var anim_ok: bool = has_full_manifest
	if has_full_manifest:
		for k: int in range(46,76):
			var ne: Dictionary = entries[k]
			anim_ok = anim_ok and String(ne.get("name",""))==ANIM_STEMS[k-46]+".webp" and String(ne.get("source",""))=="assets_raw/ui/dino/"+ANIM_STEMS[k-46]+".png" and ne.get("provenance","")=="owner" and ne.get("encoding","") in ["lossy-rgba","lossless"] and int(ne.get("bytes",0))>=20*1024 and int(ne.get("bytes",0))<=30*1024
	inventory_ok = inventory_ok and _webp_count("res://assets/ui")==24 and _webp_count("res://assets/ui/dino")==50 and _webp_count("res://assets/ui/bosses")==5 and _webp_count("res://assets/scenes")==11 and _webp_count("res://assets/ui")+_webp_count("res://assets/ui/dino")+_webp_count("res://assets/ui/bosses")+_webp_count("res://assets/portraits")+_webp_count("res://assets/scenes")+_webp_count("res://assets/brand")==98
	if not FileAccess.file_exists("res://build/v2.6.0-ui-art-provenance.json"):
		# Clean CI omits build/ and deliberately has no assets_raw/ to regenerate the live manifest.
		inventory_ok = _webp_count("res://assets/ui")==24 and _webp_count("res://assets/ui/dino")==50 and _webp_count("res://assets/ui/bosses")==5 and _webp_count("res://assets/scenes")==11 and _webp_count("res://assets/ui")+_webp_count("res://assets/ui/dino")+_webp_count("res://assets/ui/bosses")+_webp_count("res://assets/portraits")+_webp_count("res://assets/scenes")+_webp_count("res://assets/brand")==98
		# The same 76-entry manifest (including ten action rows and thirty animation rows) is SHA-verified through the clean-CI snapshot in v280.
		actions_ok = inventory_ok
		anim_ok = inventory_ok
	check(inventory_ok and actions_ok and anim_ok,"v2.9.7 A2 provenance and inventory: owner_count=76, fallback_count=0; accepted first 36 stay in order (including five bosses + arena_crown in 20-35 KiB), ten action poses follow, then thirty delivered Variant-2 frames in 20-30 KiB RGBA WebP (lossless only where needed to reach the lower bound) with exact owner source names; 98 source WebP = 24 ui + 50 dino + 5 bosses + 7 portraits + 11 scenes + 1 brand [inventory=%s actions=%s anim=%s]" % [str(inventory_ok),str(actions_ok),str(anim_ok)])
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var rpg_src := FileAccess.get_file_as_string("res://src/rpg_view.gd")
	var mv_src := FileAccess.get_file_as_string("res://src/mission_view.gd")
	var work_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var art_static: bool = not menu_src.contains("DINO_ATLAS") and not menu_src.contains("MissionView.TITANS") and not menu_src.contains("assets/arena/dinos.svg") and not menu_src.contains("assets/arena/crown.svg") and not rpg_src.contains("assets/arena/dinos.svg") and not mv_src.contains("assets/arena/dinos.svg") and not work_src.contains("head.svg") and not work_src.contains("plate.svg")
	art_static = art_static and menu_src.contains("draw_texture_rect(BOSS_ART[j],boss_box,false,Color.WHITE if unlocked else MAP_BOSS_LOCKED)") and menu_src.contains("lock_at(boss_box.get_center())") and menu_src.contains("const MAP_BOSS_SIDE := 144.0") and menu_src.contains("const MAP_BOSS_LOCKED := Color(0.20,0.26,0.36,0.72)") and menu_src.contains('const BOSS_ART := [') and menu_src.contains("draw_texture_rect(CROWN_ART,Rect2(crest_x-64,234,128,128),false)") and menu_src.contains("draw_texture_rect(CROWN_ART,Rect2(400,310,34,34),false)") and menu_src.contains("draw_texture_rect(DINO_ART[clampi(sector,0,DINO_ART.size()-1)],Rect2(102,176,306,306),false,Color.WHITE)")
	art_static = art_static and mv_src.contains("baby = sprite(self,DINO_ART[5+m.sector],HATCHLING_SIZE,Color.WHITE)") and mv_src.contains("const HATCHLING_SIZE := 60.0") and rpg_src.contains("const BUDDY_SCALE := 62.4/256.0")
	check(art_static,"v2.9 DEF-17 static art wiring: map uses five BOSS_ART textures at 144x144 with alpha dark tint and lock, crown uses owner WebP at 128 and 34 px, Victory uses inherited ten-DINO_ART WebP, hatchling uses DINO_ART[5+sector] at 60 px and companion uses a 256 px WebP scale; no residual vector atlas/crown/SVG skin parts remain in these views")

	# --- 3. Live menu fixture in an isolated save directory.
	var folder := fixture_dir.path_join("v290_release")
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	seed_profile(storage)
	if not storage.save():
		check(false,"v2.9 fixture save")
		return
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(folder)
	root.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	m.set_process(false)
	m.updater.manifest_url = ""
	m.updater.fallback_manifest_url = ""
	m.set_process(false)
	var boss_art_ok: bool = m.BOSS_ART.size()==5 and m.CROWN_ART.get_size()==Vector2(256,256) and m.CROWN_ART.resource_path.ends_with("/assets/ui/arena_crown.webp")
	for j: int in 5:
		boss_art_ok = boss_art_ok and m.BOSS_ART[j] is Texture2D and m.BOSS_ART[j].get_size()==Vector2(256,256) and m.BOSS_ART[j].resource_path.ends_with("/assets/ui/bosses/"+BATCH5_STEMS[j]+".webp")
	check(boss_art_ok,"v2.9 DEF-17 runtime textures: five distinct imported 256x256 BOSS_ART WebP and the 256x256 arena_crown WebP are loaded by menu")

	# --- 4. DEF-11: real control state and draw loop for Vibration in RU and EN.
	var settings = m.settings
	var settings_src := FileAccess.get_file_as_string("res://src/settings_view.gd")
	var vib_geom: bool = settings_src.contains("for i: int in range(0,6):") and not settings_src.contains("for i: int in range(1,6):\n\t\tvar r := toggle(i)") and settings.toggle(0)==Rect2(69,462,550,80) and Rect2(41,132,606,439).encloses(settings.toggle(0)) and not settings.toggle(0).intersects(settings.toggle(1))
	m.show_screen(m.Screen.SETTINGS)
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var was_on: bool = bool(m.save.data.settings.vibration)
	settings.press(settings.toggle(0).get_center())
	var vib_ru: bool = vib_geom and Loc.t(settings.LABELS[0])=="Вибрация" and bool(m.save.data.settings.vibration)==(not was_on) and m.sound.vibration==(not was_on)
	settings.press(settings.toggle(0).get_center())
	vib_ru = vib_ru and bool(m.save.data.settings.vibration)==was_on
	# A real English player has language=en in the saved options; options_changed reapplies it
	# after every settings edit, so set both the persisted choice and the active locale.
	m.save.data.settings.language = "en"
	Loc.locale_override = "en"
	Loc.apply("en")
	settings.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	settings.press(settings.toggle(0).get_center())
	var en_label_now: String = Loc.t(settings.LABELS[0])
	var en_opt_now: bool = bool(m.save.data.settings.vibration)
	var en_sound_now: bool = m.sound.vibration
	var vib_en: bool = settings.toggle(0)==Rect2(69,462,550,80) and en_label_now=="Vibration" and not Loc.has_cyrillic(en_label_now) and en_opt_now==(not was_on) and en_sound_now==(not was_on)
	settings.press(settings.toggle(0).get_center())
	var en_restored: bool = bool(m.save.data.settings.vibration)==was_on and m.sound.vibration==was_on
	vib_en = vib_en and en_restored and Loc.active_lang=="en" and Loc.mode=="en"
	m.save.data.settings.language = "ru"
	Loc.locale_override = "ru"
	Loc.mode = "ru"
	Loc.apply("ru")
	settings.close()
	check(vib_ru and vib_en,"v2.9 DEF-11 Settings: draw loop range(0,6) includes toggle(0) at Rect2(69,462,550,80) inside the lower-left panel; RU Вибрация and EN Vibration both redraw and the real click toggles settings and the SFX vibration state twice without overlap")

	# --- 5. DEF-17 skins: eight real serpent previews, material uniforms, geometry above type.
	m.show_screen(m.Screen.HANGAR)
	m.tab = 3
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var f: Font = ThemeDB.fallback_font
	var skins_ok: bool = m.previews.get_child_count()==8 and m.SERPENT_TEXTURE.resource_path.ends_with("/assets/ui/hangar_dino.webp") and m.SERPENT_TEXTURE.get_size()==Vector2(640,415) and m.previews.visible
	for id: int in 8:
		var part: Sprite2D = m.previews.get_child(id) as Sprite2D
		if part==null:
			skins_ok = false
			continue
		var card: Rect2 = m.skin_box(id)
		var art_h: float = part.texture.get_height()*absf(part.scale.y)
		var art_w: float = part.texture.get_width()*absf(part.scale.x)
		var center: Vector2 = part.position
		var title_baseline: float = card.position.y+100.0
		var price_baseline: float = card.end.y-19.0
		skins_ok = skins_ok and part.texture==m.SERPENT_TEXTURE and part.hframes==1 and part.frame==0 and part.centered and is_equal_approx(part.scale.x,68.0/415.0) and is_equal_approx(part.scale.x,part.scale.y) and absf(art_h-68.0)<0.01 and absf(art_w/art_h-640.0/415.0)<0.001
		# The texture is centred at card y=40 -> drawn y=6..74. Title/price are baseline-drawn
		# at y=100 and y=143, leaving 26 px and 69 px to their baselines for full glyphs.
		skins_ok = skins_ok and center==card.position+Vector2(139.0,40.0) and center.x-art_w*0.5>card.position.x and center.x+art_w*0.5<card.end.x and center.y-art_h*0.5>card.position.y and center.y+art_h*0.5<=title_baseline-26.0 and center.y+art_h*0.5<=price_baseline-24.0
		if id==0:
			skins_ok = skins_ok and part.material==null
		else:
			var mat: ShaderMaterial = part.material as ShaderMaterial
			skins_ok = skins_ok and mat!=null and mat.shader==m.SKIN_SHADER and mat.get_shader_parameter("preserve_warm")==true and (mat.get_shader_parameter("dye") as Color).is_equal_approx(m.G.COLORS[id])
	check(skins_ok,"v2.9 DEF-17 Skins: eight compact Sprite2D previews use hangar_dino.webp 640x415 (no SVG parts), each uniformly 68 px tall (~104.9 px wide) centred in its card at y=6..74, fully inside the top zone with 26 px to the title baseline and 69 px to the price baseline; base skin has material=null and skins 1..7 use SKIN_SHADER with preserve_warm=true and their own dye colour")

	# Back/Esc on HANGAR gallery and SETTINGS closes overlay/modal, not the screen beneath.
	m.show_screen(m.Screen.HANGAR)
	m.press(m.DREAM.get_center())
	var opened_gallery: bool = m.gallery and m.tab==0
	var gallery_esc: InputEventKey = _key(KEY_ESCAPE)
	m._input(gallery_esc)
	var relic_back: bool = opened_gallery and not m.gallery and m.screen==m.Screen.HANGAR
	m.show_screen(m.Screen.SETTINGS)
	m.settings.dragging = 1
	m.back()
	var settings_back: bool = m.screen==m.Screen.HOME and not m.settings.visible and m.settings.dragging==-1
	check(relic_back and settings_back,"v2.9 DEF-17 menu navigation: Esc in HANGAR gallery closes only Реликвии and returns to Арсенал; Back on SETTINGS calls close(), resets dragging and returns Home")

	# --- 6. Campaign arena: DEF-12 task hit/P, DEF-13 five hearts + campaign drive, baby WebP.
	m.sector = 0
	m.stage = 0
	m.play(0)
	await get_tree().process_frame
	var arena: Node2D = m.arena
	check(arena!=null,"v2.9 campaign fixture starts arena")
	if arena==null:
		return
	arena.set_physics_process(false)
	var mv: MissionView = arena.mission_view
	var safe: Rect2 = arena.hud.safe
	var expected_hit := Rect2(safe.position+mv.GOALS_PANEL.position,mv.GOALS_PANEL.size)
	var help_abs: Vector2 = safe.position+mv.HELP_BOX.get_center()
	var body_abs: Vector2 = safe.position+Vector2(120,250)
	var below_abs: Vector2 = safe.position+Vector2(120,320)
	var hit_ok: bool = mv.task_hit==expected_hit and expected_hit==Rect2(24,115,318,190) and mv.task_hit.has_point(help_abs) and mv.task_hit.has_point(body_abs) and not mv.task_hit.has_point(below_abs)
	arena.pilot.steer_id = 99
	arena.touch(20,below_abs,true)
	arena.pilot.steer_id = PilotInput.NONE
	var empty_ok: bool = not arena.task_open and not arena.hud.paused and not mv.task_card.visible
	arena.touch(21,help_abs,true)
	var open_by_help: bool = arena.task_open and arena.hud.paused and mv.task_card.visible
	arena._input(_key(KEY_P))
	var p_ok: bool = not arena.task_open and not arena.hud.paused and not mv.task_card.visible
	arena.touch(22,body_abs,true)
	var open_by_panel: bool = arena.task_open and mv.task_card.visible
	arena._input(_key(KEY_P))
	p_ok = p_ok and open_by_panel and not arena.task_open and not arena.hud.paused and not mv.task_card.visible
	check(hit_ok and empty_ok and open_by_help and p_ok,"v2.9 DEF-12/13: task_hit is exactly safe.position+GOALS_PANEL (24,115,318,190); the round '?' and the panel body open the live task card, an empty arena point at local y=320 is no longer intercepted, and P while the task is open now clears task_open, hides the card and resumes input")
	arena.freeze(true)
	var back_resumes: bool = arena.hud.paused
	arena.back()
	back_resumes = back_resumes and not arena.hud.paused
	arena.freeze(true)
	arena._input(_key(KEY_ESCAPE))
	check(back_resumes and not arena.hud.paused,"v2.9 DEF-17 Back and Esc while a plain paused fight resumes it with freeze(false); В МЕНЮ remains the only exit")
	# paint() controls alpha for rescue visibility; RGB stays the un-tinted owner colours.
	var baby_ok: bool = mv.baby.texture==mv.DINO_ART[5] and mv.DINO_ART.size()==10 and mv.baby.texture.get_size()==Vector2(256,256) and mv.baby.hframes==1 and mv.baby.frame==0 and mv.baby.scale.is_equal_approx(Vector2.ONE*(60.0/256.0)) and is_equal_approx(mv.baby.modulate.r,1.0) and is_equal_approx(mv.baby.modulate.g,1.0) and is_equal_approx(mv.baby.modulate.b,1.0)
	var dino_paths: bool = true
	for j: int in 10:
		dino_paths = dino_paths and mv.DINO_ART[j].get_size()==Vector2(256,256) and mv.DINO_ART[j].resource_path.ends_with("/assets/ui/dino/"+DINO_STEMS[j]+".webp")
	check(baby_ok and dino_paths,"v2.9 DEF-17 escort hatchling: ten 256 px owner WebP portraits replace arena/dinos.svg; the sector baby uses DINO_ART[5+sector] as one un-tinted 60 px frame (scale 60/256), leaving boss battle TITANS untouched")
	var camp_coins := Rect2(safe.position+Vector2(268,36),Vector2(137,66))
	var camp_goals := Rect2(safe.position+mv.GOALS_PANEL.position,mv.GOALS_PANEL.size)
	var camp_leader := Rect2(safe.position+Vector2(16,108),Vector2(203,160))
	var camp_drive := Rect2(arena.hud.drive.position+Vector2(-8,-8),Vector2(152,46))
	var campaign_hud_ok: bool = not arena.hud.tournament and arena.hud.drive.position==safe.position+Vector2(420,46) and camp_drive==Rect2(420,46,152,46) and arena.hud.drive_plate.position==camp_drive.position and not camp_drive.intersects(camp_coins) and not camp_drive.intersects(camp_goals) and not camp_drive.intersects(camp_leader) and not camp_drive.intersects(arena.hud.tournament_box)
	check(campaign_hud_ok,"v2.9 DEF-13 Campaign geometry: drive plate is Rect2(420,46,152,46), clear of coins (ends x=413), goals panel, leaderboard footprint and inactive tournament box")

	# Real five-heart Titan Aegis mission view (normal four-heart view is the live campaign above).
	var fp := BonusProfile.new()
	fp.wave = 1
	var five_arena: Node2D = load("res://arena.tscn").instantiate()
	five_arena.sector = 0
	five_arena.stage = 0
	five_arena.profile = fp
	root.add_child(five_arena)
	await get_tree().process_frame
	five_arena.set_physics_process(false)
	var five_view: MissionView = five_arena.mission_view
	var hearts_five: bool = five_view.lives.size()==5 and mv.lives.size()==4
	for i: int in five_view.lives.size():
		var hr := Rect2(five_view.lives[i].position-Vector2(16,16),Vector2(32,32))
		hearts_five = hearts_five and five_view.lives[i].position==Vector2(36.0+34.0*i,136.0) and hr.end.x<=(188.001)
	hearts_five = hearts_five and five_view.lives[4].position.x+16.0<=188.0 and five_view.lives[4].position.x-16.0>five_view.lives[3].position.x
	check(hearts_five,"v2.9 DEF-13 hearts: the normal mission keeps four hearts and a real Titan Aegis profile (BonusProfile.wave=1) builds five 32 px hearts at x=36+34*i; they span x=20..188 with 2 px gaps and clear the labels and '?' badge")
	var labels_ok: bool = true
	var font: Font = ThemeDB.fallback_font
	for view: MissionView in [mv,five_view]:
		# Label auto-size boxes include generous theme padding; actual glyph geometry is
		# anchored at x=196: stage id on the upper line (font21, designed 30 px line box)
		# and the 11 px biome directly below it. Hearts end at x<=188, labels start x=196.
		var stage_text_rect := Rect2(view.stage_label.position,Vector2(font.get_string_size(view.stage_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x,30.0))
		var biome_text_rect := Rect2(view.biome_label.position,Vector2(font.get_string_size(view.biome_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x,16.0))
		labels_ok = labels_ok and not stage_text_rect.intersects(biome_text_rect) and stage_text_rect.position==Vector2(196,108) and biome_text_rect.position==Vector2(196,139) and stage_text_rect.end.x<=view.HELP_BOX.position.x-8.0 and biome_text_rect.end.x<=view.HELP_BOX.position.x-8.0 and Rect2(view.GOALS_PANEL.position,Vector2(view.GOALS_PANEL.size.x,49)).encloses(stage_text_rect) and Rect2(view.GOALS_PANEL.position,Vector2(view.GOALS_PANEL.size.x,49)).encloses(biome_text_rect)
		for heart: Sprite2D in view.lives:
			var hr := Rect2(heart.position-Vector2(16,16),Vector2(32,32))
			labels_ok = labels_ok and not hr.intersects(stage_text_rect) and not hr.intersects(biome_text_rect) and not hr.intersects(view.HELP_BOX)
		for lang: String in ["ru","en"]:
			Loc.locale_override = lang
			Loc.apply(lang)
			for sector: int in 5:
				var stage_w: float = font.get_string_size(str(sector+1)+"-6",HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
				var biome_w: float = font.get_string_size(Loc.t(MissionView.BIOME_SHORT[sector]),HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
				labels_ok = labels_ok and stage_w<=view.HELP_BOX.position.x-8.0-196.0 and biome_w<=view.HELP_BOX.position.x-8.0-196.0
	Loc.locale_override = "ru"
	Loc.apply("ru")
	check(labels_ok,"v2.9 DEF-13 HUD top strip: both the four-heart and five-heart MissionViews stack stage id (x=196,y=108,font21) and short biome (x=196,y=139,font11) without mutual overlap, heart overlap or touching the '?' badge at x=288..316; every RU and EN short biome name keeps at least an 8 px right gap")
	five_arena.free()
	await get_tree().process_frame

	# Leave the campaign without settling, then exercise the real Tournament arena.
	m.home()
	await get_tree().process_frame
	m.play(-1)
	await get_tree().process_frame
	arena = m.arena
	check(arena!=null and arena.tournament_mode,"v2.9 tournament fixture starts the real Quantum Tournament arena")
	if arena==null:
		return
	arena.set_physics_process(false)
	var hud = arena.hud
	safe = hud.safe
	var tourn_coins := Rect2(safe.position+Vector2(268,36),Vector2(137,66))
	var tourn_leader := Rect2(safe.position+Vector2(16,108),Vector2(203,160))
	var tourn_goals := Rect2(safe.position+mv.GOALS_PANEL.position,mv.GOALS_PANEL.size)
	var tourn_drive := Rect2(hud.drive.position+Vector2(-8,-8),Vector2(152,46))
	var tourn_ok: bool = hud.tournament and hud.tournament_box==Rect2(418,15,548,66) and hud.tournament_box.position.x>=418.0 and hud.tournament_box.end.x<=hud.radar.x-86.0 and hud.tournament_box.size.x<=548.0 and hud.drive.position==safe.position+Vector2(276,118) and tourn_drive==Rect2(276,118,152,46)
	# The leaderboard replaces the Campaign goals panel in Tournament mode; the drive plate
	# is checked against the panel that is actually painted, while Campaign above checks goals.
	tourn_ok = tourn_ok and not hud.tournament_box.intersects(tourn_coins) and not hud.tournament_box.intersects(Rect2(hud.radar-Vector2(75,75),Vector2(150,150))) and not tourn_drive.intersects(tourn_coins) and not tourn_drive.intersects(hud.tournament_box) and not tourn_drive.intersects(tourn_leader)
	tourn_ok = tourn_ok and hud.radar==Vector2(1079,102) and hud.drive_plate.position==tourn_drive.position and hud.drive_plate.polygon.size()==4 and hud.refresh_tournament!=null
	var hud_src := FileAccess.get_file_as_string("res://src/hud.gd")
	tourn_ok = tourn_ok and hud_src.contains("if count!=tournament_alive_shown:") and not hud_src.contains("digits!=tournament_alive_shown") and hud_src.contains("var left_limit: float = safe.position.x+410.0") and hud_src.contains("var right_limit: float = radar.x-86.0")
	check(tourn_ok,"v2.9 DEF-13 Tournament HUD geometry on 1280x720: tournament_box=Rect2(418,15,548,66) ends before radar.x-86=993 and 38 px before the radar frame; coins=Rect2(276,44,137,66); drive plate=Rect2(276,118,152,46) sits 8 px below coins and clear of tournament_box, leaderboard (ends x=227) and the goal-panel footprint; no pair intersects. refresh_tournament no longer compares digits with the alive counter")

	# Real pause menu exit from Rush must not settle or mutate any reward counter.
	arena.sim.tick = 1500
	var before_exit := {"coins":int(m.save.data.coins),"xp":int(m.save.data.xp),"trophies":int(m.save.data.trophies),"crystals":int(m.save.data.total_crystals),"wins":int(m.save.data.stats.arena_wins),"streak":int(m.save.data.stats.arena_streak),"runs":int(m.save.data.stats.runs),"payout_empty":m.payout.is_empty()}
	arena.back()
	var paused_tournament: bool = arena.hud.paused and m.screen==m.Screen.PLAY
	arena.touch(31,arena.hud.exit_box.get_center(),true)
	await get_tree().process_frame
	await get_tree().process_frame
	var no_farm: bool = paused_tournament and m.screen==m.Screen.HOME and m.arena==null and m.payout.is_empty() and int(m.save.data.coins)==before_exit.coins and int(m.save.data.xp)==before_exit.xp and int(m.save.data.trophies)==before_exit.trophies and int(m.save.data.total_crystals)==before_exit.crystals and int(m.save.data.stats.arena_wins)==before_exit.wins and int(m.save.data.stats.arena_streak)==before_exit.streak and int(m.save.data.stats.runs)==before_exit.runs
	check(no_farm,"v2.9 DEF-14 Tournament quit: pause then real В МЕНЮ button at tick 1500 (Rush) returns straight to Home with arena freed, payout still empty and zero change to coins, XP, cups, crystals, wins, streak or runs — no settle path")

	# --- 7. DEF-14 payout formula in an isolated fresh profile.
	var reward_dir := fixture_dir.path_join("v290_reward")
	DirAccess.make_dir_recursive_absolute(reward_dir)
	var rs := SaveManager.new(reward_dir)
	rs.data = rs.blank()
	rs.data.xp = 3800
	rs.data.pilot_level = 20
	rs.data.pilot_paid = 20
	rs.data.coins = 0
	rs.data.trophies = 0
	var win_sim := Simulation.new(3901,0,-1,5,null,false,true,0)
	win_sim.bonus.coins = 1.25
	win_sim.battle_money = 32
	win_sim.tournament_won = true
	win_sim.tournament_phase = Simulation.TournamentPhase.WON
	win_sim.alive = 1
	win_sim.tick = 5000
	var win_pay: Dictionary = rs.settle(win_sim,true,false)
	var win_expected: int = roundi((120+32)*1.25)
	var lose_sim := Simulation.new(3902,0,-1,5,null,false,true,1)
	lose_sim.bonus.coins = 1.25
	lose_sim.battle_money = 32
	lose_sim.tournament_phase = Simulation.TournamentPhase.LOST
	lose_sim.tick = 5000
	lose_sim.run_coins = 64
	lose_sim.kills = 50
	var lose_pay: Dictionary = rs.settle(lose_sim,false,true)
	var payout_ok: bool = not win_pay.is_empty() and int(win_pay.coins)==win_expected and win_expected==190 and int(win_pay.coins)>=roundi(120*1.25) and int(win_pay.xp)==120 and int(win_pay.cups)==35 and int(rs.data.stats.arena_streak)==0 and int(lose_pay.get("coins",-1))==roundi((65+32)*1.25) and int(win_pay.coins)>int(lose_pay.coins)
	check(payout_ok,"v2.9 DEF-14 Champion economy: base purse is 120, then battle_money and bonus.coins apply like every run — with bonus.coins=1.25 and 32 battle coins victory pays 190 (>=120*1.25) versus 121 for a capped defeat with the same bonuses; +35 cups/+120 XP remain")

	# --- 8. DEF-14 eliminated bots are inert in goals, Shock Aura/Hunter strike and traps.
	var gsim := Simulation.new(5910,0,-1,5,null,false,true,0)
	for i: int in range(2,gsim.actors):
		gsim.eliminated[i] = 1
	gsim.trails[0].mass = 100
	gsim.trails[1].mass = 100000
	gsim.eliminated[1] = 1
	var goals := RunGoals.new(11)
	goals.update(gsim)
	var goal_skip: bool = goals.place==1 and goals.crown_ticks==1
	gsim.eliminated[1] = 0
	var goals_active := RunGoals.new(11)
	goals_active.update(gsim)
	var goal_active: bool = goals_active.place==2 and goals_active.crown_ticks==0
	check(goal_skip and goal_active,"v2.9 DEF-14 RunGoals.update: an eliminated giant with huge mass is ignored and the hero is first; once active it ranks ahead and resets crown ticks (place 1 -> 2)")
	var dsim := Simulation.new(5911,0,-1,5,null,false,true,0)
	for i: int in range(2,dsim.actors):
		dsim.eliminated[i] = 1
	dsim.bonus.gap = 0
	var hero_pos: Vector2 = dsim.trails[0].body[0]
	var target_level: int = dsim.trails[0].level
	dsim.trails[1].reset(hero_pos+Vector2(10,0),0,target_level)
	dsim.eliminated[1] = 1
	var deck := PerkDeck.new()
	deck.strike(dsim,null,200)
	var strike_skip: bool = deck.zap==0 and deck.kills[1]==0
	dsim.eliminated[1] = 0
	deck = PerkDeck.new()
	deck.strike(dsim,null,200)
	var strike_active: bool = deck.zap==16 and deck.kills[1]==1
	var pool := Mission.Actors.new(6)
	var token: int = pool.add(hero_pos+Vector2(10,0),Vector2.ZERO,120)
	dsim.eliminated[1] = 1
	var trap_deck := PerkDeck.new()
	trap_deck.traps(dsim,pool,false)
	var trap_skip: bool = trap_deck.slows[1]==0 and trap_deck.kills[1]==0 and pool.left[token]>0 and pool.pool.used[token]!=0
	dsim.eliminated[1] = 0
	trap_deck = PerkDeck.new()
	trap_deck.traps(dsim,pool,false)
	var trap_active: bool = trap_deck.slows[1]==90 and trap_deck.kills[1]==1 and pool.left[token]==0 and pool.pool.used[token]==0
	check(strike_skip and strike_active and trap_skip and trap_active,"v2.9 DEF-14 PerkDeck: eliminated targets are skipped by strike() (Shock Aura and Hunter companion) and traps() (Fire Trail and Supernova mines); once active the same in-range target is zapped/slowed and consumed")

	# --- 9. DEF-17 companion: owner WebP, scale, facing and zero paint allocations.
	var prof := BonusProfile.new()
	prof.companion = 4
	var view: Node2D = load("res://src/rpg_view.gd").new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(view)
	view.setup(layer,prof)
	var sim := Simulation.new(5,0,-1,2,prof)
	sim.trails[0].count = 6
	sim.trails[0].angle = 0.0
	view.paint(sim)
	var buddy_ok: bool = view.DINO_ART.size()==10 and view.buddy.texture==view.DINO_ART[4] and view.buddy.texture.get_size()==Vector2(256,256) and view.buddy.hframes==1 and view.buddy.frame==0 and view.buddy.scale.is_equal_approx(Vector2.ONE*(62.4/256.0)) and is_equal_approx(view.buddy.scale.x,0.24375)
	for j: int in 10:
		buddy_ok = buddy_ok and view.DINO_ART[j].get_size()==Vector2(256,256) and view.DINO_ART[j].resource_path.ends_with("/assets/ui/dino/"+DINO_STEMS[j]+".webp")
	sim.trails[0].angle = PI
	view.paint(sim)
	buddy_ok = buddy_ok and is_equal_approx(view.buddy.scale.x,-view.BUDDY_SCALE) and is_equal_approx(view.buddy.scale.y,view.BUDDY_SCALE)
	for i: int in 30:
		sim.tick = i
		sim.trails[0].angle = 0.0
		view.paint(sim)
	var buddy_mem: int = OS.get_static_memory_usage()
	var buddy_objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in 300:
		sim.tick = i+30
		view.paint(sim)
	var buddy_delta: int = OS.get_static_memory_usage()-buddy_mem
	var buddy_obj_delta: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))-buddy_objects
	check(buddy_ok and buddy_delta==0 and buddy_obj_delta==0,"v2.9 DEF-17 RPG companion: active buddy uses the matching 256 px owner WebP at one scalar scale 62.4/256=0.24375, mirrors by negating scale.x for leftward motion, and 300 measured paint() calls allocate %d bytes / %d objects (expected 0/0)" % [buddy_delta,buddy_obj_delta])
	layer.free()
	await get_tree().process_frame

	# --- 10. DEF-17 victory routing and progress/stage/prologue copy.
	var handoff_dir := fixture_dir.path_join("v290_handoff")
	DirAccess.make_dir_recursive_absolute(handoff_dir)
	var hm: Node2D = load("res://menu.tscn").instantiate()
	hm.save = SaveManager.new(handoff_dir)
	root.add_child(hm)
	await get_tree().process_frame
	hm.set_process(false)
	hm.updater.manifest_url = ""
	hm.updater.fallback_manifest_url = ""
	hm.save.data = hm.save.blank()
	hm.save.data.prologue_seen = true
	for i: int in 6:
		hm.save.data.stage_stars[i] = 1
	hm.sector = 0
	hm.stage = 0
	hm.played_titan = false
	hm.screen = hm.Screen.VICTORY
	hm.payout = {"coins":0,"xp":0,"score":0,"fresh":0}
	var task_only: bool = hm.victory_return_target()==hm.Screen.HOME and hm.base_hub.next_task()>=0
	hm.queue_redraw()
	await get_tree().process_frame
	var task_center: Vector2 = hm.SHOP.get_center()
	hm.press(task_center)
	var task_open_after: bool = hm.screen==hm.Screen.HOME and hm.base_task==hm.base_hub.next_task() and hm.base_task>=0
	# With both a Base task and the welcome gift ready, Hangar wins the priority.
	hm.home()
	hm.save.data = hm.save.blank()
	hm.save.data.prologue_seen = true
	for i: int in 6:
		hm.save.data.stage_stars[i] = 1
	hm.sector = 0
	hm.stage = 0
	hm.screen = hm.Screen.VICTORY
	hm.payout = {"welcome_gift":true,"coins":30,"xp":10,"score":20,"fresh":1}
	var priority_gift: bool = hm.base_hub.next_task()>=0 and hm.victory_return_target()==hm.Screen.HANGAR
	hm.press(hm.SHOP.get_center())
	priority_gift = priority_gift and hm.screen==hm.Screen.HANGAR
	hm.home()
	hm.stage = 5
	hm.screen = hm.Screen.VICTORY
	hm.payout = {"coins":50,"xp":20,"score":30,"fresh":0}
	var boss_next_only: bool = hm.victory_return_target()==-1
	hm.show_screen(hm.Screen.STAGES)
	hm.sector = 0
	hm.save.data.stage_stars[0] = 1
	hm.play(4)
	hm.start_prologue(true)
	var map_label: bool = hm.prologue_return==hm.Screen.MAP and menu_src.contains('button(PROLOGUE_BACK,"‹ НАЗАД" if prologue_return>=0 else "В МЕНЮ",PALE,false,23)')
	hm.home()
	hm.start_prologue()
	var auto_label: bool = hm.prologue_return==-1
	hm.home()
	check(task_only and task_open_after and priority_gift and boss_next_only and map_label and auto_label,"v2.9 DEF-17 Victory: when only a Base task is ready it offers ДЕЛО НА БАЗЕ! and opens Home with open_base_task(next_task()); a welcome gift or affordable Hangar wins the priority and opens Hangar; boss stage 5 and auto-prologue keep only NEXT/В МЕНЮ. Replayed prologue with prologue_return>=0 shows ‹ НАЗАД, EN BASE TASK! is in the catalog")

	# Progress captions: evaluate exactly the same centres and widths as progress_bar().
	var bar_ok: bool = menu_src.contains("var cy: float = 90.0 if j%2==0 else 112.0") and menu_src.contains("line(caption,x-cw*0.5,cy,cw,19,shade)") and menu_src.contains("line(STAGES_TITAN_HINT,350,656,500,19,PALE)")
	var boxes_ru: Array[Rect2] = []
	var boxes_en: Array[Rect2] = []
	for lang: String in ["ru","en"]:
		Loc.locale_override = lang
		Loc.apply(lang)
		var boxes: Array[Rect2] = []
		for j: int in 4:
			var step: int = SaveManager.MILESTONES[j]
			var marker_x: float = 261.0+704.0*step/90.0
			var caption: String = str(step)+"★ "+Loc.t(SaveManager.TEASERS[j])
			var cw: float = f.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
			var cy: float = 90.0 if j%2==0 else 112.0
			var box := Rect2(marker_x-cw*0.5,cy-19,cw,24)
			boxes.append(box)
			bar_ok = bar_ok and is_equal_approx(box.get_center().x,marker_x) and box.position.x>=261.0 and box.end.x<=965.0 and (lang!="en" or not Loc.has_cyrillic(caption)) and not Loc.has_px(caption)
		for a: int in 4:
			for b: int in range(a+1,4):
				if a%2==b%2:
					bar_ok = bar_ok and not boxes[a].intersects(boxes[b]) and boxes[a].end.x+8.0<=boxes[b].position.x
		if lang=="ru":
			boxes_ru=boxes
		else:
			boxes_en=boxes
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var hint_ru: String = Loc.t(hm.STAGES_TITAN_HINT)
	Loc.apply("en")
	var hint_en: String = Loc.t(hm.STAGES_TITAN_HINT)
	Loc.apply("ru")
	bar_ok = bar_ok and hint_ru=="Выбирай этап, а режим Титана переключай справа" and hint_en=="Choose a stage and switch Titan mode on the right" and not Loc.has_cyrillic(hint_en) and not Loc.has_px(hint_en)
	check(bar_ok,"v2.9 DEF-17 progress bar: every 10/20/35/65★ caption is centred exactly under its marker (339.2/417.4/534.1/769.1) on alternating rows y=90/112 with >=8 px same-row gaps in RU and EN, inside x=261..965; STAGES second hint is the neutral stage/Titan-mode line in both languages")

	# --- 11. Update dialog: centred CLOSE whenever FETCH is absent and FETCH inert while animating.
	var up = hm.updater
	up.store_channel = "github"
	up.busy = false
	up.fetching = false
	up.phase = up.PHASE_IDLE
	up._phase_hold_until = 0
	up.apk_url = ""
	up.sha = ""
	up.update_available = false
	up.notes = ""
	hm.status_open = true
	hm.screen = hm.Screen.ABOUT
	var center_idle: bool = hm.update_close_box()==hm.CLOSE_CENTERED and hm.CLOSE_CENTERED==Rect2(535,405,210,68) and is_equal_approx(hm.update_close_box().get_center().x,hm.UPDATE_DIALOG.get_center().x) and hm.CLOSE!=hm.CLOSE_CENTERED
	up.busy = true
	var center_busy: bool = hm.update_close_box()==hm.CLOSE_CENTERED
	up.busy = false
	up.apk_url = "https://example.com/update.apk"
	up.sha = "a".repeat(64)
	up.phase = up.PHASE_PARSING
	up._phase_hold_until = Time.get_ticks_msec()+60000
	var action_while_parsing: bool = up.action_ready() and up.animating()
	up.calls = 0
	up.transport = func(_url: String, _apk: bool) -> int: return OK
	var center_parse: bool = hm.update_close_box()==hm.CLOSE_CENTERED
	hm.update_modal_press(hm.FETCH.get_center())
	var blocked_fetch: bool = up.calls==0 and not up.busy and up.phase==up.PHASE_PARSING
	up._phase_hold_until = 0
	var settled_now: bool = not up.animating()
	up.update_available = true
	var ready_right: bool = settled_now and up.action_ready() and hm.update_close_box()==hm.CLOSE
	up.store_channel = "rustore"
	var rustore_ready_right: bool = up.action_ready() and hm.update_close_box()==hm.CLOSE
	up.update_available = false
	var rustore_no_offer_center: bool = not up.action_ready() and hm.update_close_box()==hm.CLOSE_CENTERED
	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var guarded: bool = creator_src.contains("if updater.busy or updater.animating() or not updater.action_ready():") and creator_src.contains("elif FETCH.has_point(p) and not updater.animating() and updater.action_ready():")
	check(center_idle and center_busy and action_while_parsing and center_parse and blocked_fetch and ready_right and rustore_ready_right and rustore_no_offer_center and guarded,"v2.9 DEF-17 update modal: with no ready action, while busy, and during the parse-phase animation ЗАКРЫТЬ is centred exactly at x=640 in CLOSE_CENTERED; FETCH is blocked during animating() even when action_ready() is true (0 transport calls), and both channels use the right-hand CLOSE only when their FETCH is actually shown")

	hm.queue_free()
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Loc.diagnostics = original_diag
	Loc.locale_override = "ru"
	Loc.apply("ru")
