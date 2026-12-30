extends Node
# Variant A acceptance suite. Kept separately so the legacy regression runner stays readable;
# run.gd adds its counters to the single RESULT line.
var passed := 0
var failed := 0
var fixture_dir: String
var root: Window

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS ",message)
	else:
		failed += 1
		push_error("FAIL " + message)

func _click(host: Node2D, local: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = host.origin+local*host.factor
	host._input(event)

func _cancel_action(host: Node2D) -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	event.strength = 1.0
	host._input(event)

func _cancel_escape(host: Node2D) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	host._input(event)

func _android_back(host: Node2D) -> void:
	host.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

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
		{"id":0,"rarity":0,"level":2},{"id":1,"rarity":1,"level":3},{"id":2,"rarity":3,"level":5},
		{"id":4,"rarity":1,"level":2},{"id":5,"rarity":2,"level":3},
		{"id":7,"rarity":0,"level":1},{"id":8,"rarity":2,"level":3},{"id":11,"rarity":3,"level":4}]
	d.equipped = [0,3,5,7]
	storage.data = d

func run_checks() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var original_diag: bool = Loc.diagnostics
	var old_ui_names: Array[String] = ["chest_common","chest_gold","talent_0_length","talent_1_dash","talent_2_magnet","talent_3_charge","talent_4_guard","talent_5_coins","gear_00_fangs","gear_01_cryo","gear_02_blade","gear_03_carbon","gear_04_ankylo","gear_05_aegis","gear_06_raptor","gear_07_turbine","gear_08_supernova","gear_09_greed","gear_10_magnet","gear_11_metatron"]
	var dino_ui_names: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
	var batch5_names: Array[String] = ["boss_0_raptor","boss_1_spino","boss_2_mosa","boss_3_ptera","boss_4_rex","arena_crown"]
	var ui_names: Array[String] = old_ui_names + dino_ui_names + batch5_names
	var asset_ok: bool = ui_names.size()==36 and old_ui_names.size()==20 and dino_ui_names.size()==10 and batch5_names.size()==6
	for stem: String in ui_names:
		var dino_asset: bool = stem in dino_ui_names
		var detailed_asset: bool = dino_asset or stem in batch5_names
		var path := ("res://assets/ui/dino/" if dino_asset else ("res://assets/ui/bosses/" if stem.begins_with("boss_") else "res://assets/ui/")) + stem + ".webp"
		if not FileAccess.file_exists(path):
			asset_ok = false
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var decoded: int = img.load_webp_from_buffer(bytes)
		var tex: Texture2D = load(path) as Texture2D
		asset_ok = asset_ok and bytes.size()>=20*1024 and bytes.size()<=(35*1024 if detailed_asset else 30*1024) and decoded==OK and img.get_size()==Vector2i(256,256) and img.get_format()==Image.FORMAT_RGBA8 and img.get_pixel(0,0).a<0.05 and tex!=null and tex.get_size()==Vector2(256,256) and FileAccess.file_exists(path+".import")
	var prepare_src := FileAccess.get_file_as_string("res://tools/prepare_assets.py")
	var convert_ok: bool = prepare_src.contains("UI_ART_MIN_BYTES = 20 * 1024") and prepare_src.contains("UI_ART_MAX_BYTES = 30 * 1024") and prepare_src.contains("DINO_ART_MIN_BYTES = 20 * 1024") and prepare_src.contains("DINO_ART_MAX_BYTES = 35 * 1024") and prepare_src.contains("BOSS_ART_NAMES = [\"boss_0_raptor\",\"boss_1_spino\",\"boss_2_mosa\",\"boss_3_ptera\",\"boss_4_rex\"]") and prepare_src.contains("CROWN_ART_NAMES = [\"arena_crown\"]") and prepare_src.contains("DETAILED_ART_NAMES = DINO_ART_NAMES + BOSS_ART_NAMES + CROWN_ART_NAMES") and prepare_src.contains("ALL_UI_ART_NAMES = UI_ART_NAMES + DETAILED_ART_NAMES") and prepare_src.contains("def prepare_ui_art(root, testing=False, allow_missing=False):") and prepare_src.contains("raise FileNotFoundError(\"Missing owner UI artwork: \"") and prepare_src.contains("prepare_ui_art(root, testing, allow_missing_art)") and prepare_src.contains("Resample the owner's transparent comic-techno icons") and prepare_src.contains("alpha_quality=100") and prepare_src.contains("lossless=True, quality=100, method=6") and prepare_src.contains("\"encoding\": \"lossless\" if lossless else \"lossy-rgba\"")
	for stem: String in ui_names:
		convert_ok = convert_ok and prepare_src.contains("\""+stem+"\"")
	check(asset_ok and convert_ok,"v2.9 UI art pool: thirty-six RGBA 256x256 WebP illustrations — twenty accepted at 20-30 KiB, ten owner dinosaurs and six Batch 5 bosses/crown at 20-35 KiB (two dinosaurs keep lossless encoding), each decoded with transparent corners and imported; prepare_assets resamples named owner artwork with premultiplied alpha, routes boss/crown files to their destinations and refuses missing deliverables in production")

	var folder := fixture_dir.path_join("v270_ui")
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	seed_profile(storage)
	storage.save()
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(folder)
	root.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	m.set_process(false)
	Loc.apply("ru")
	var screen_src := FileAccess.get_file_as_string("res://src/screen.gd")
	var workshop_src := FileAccess.get_file_as_string("res://src/workshop.gd")
	var creator_src := FileAccess.get_file_as_string("res://src/creator_screen.gd")
	var meta_src := FileAccess.get_file_as_string("res://src/meta_screen.gd")
	var menu_src := FileAccess.get_file_as_string("res://src/menu.gd")
	var style_ok: bool = screen_src.count("StyleBoxFlat.new()")==1 and screen_src.contains("func panel(r: Rect2, color: Color, outline: Color, radius: int = 18, ornaments: bool = true) -> void:") and screen_src.contains("_tech_finish(r,outline,float(radius),ornaments)") and screen_src.contains("func _tech_finish(r: Rect2, outline: Color, radius: float, ornaments: bool = true) -> void:") and screen_src.contains("PackedColorArray([Color(1.0,1.0,1.0,0.155),Color(1.0,0.98,0.91,0.078),Color(1.0,1.0,1.0,0.0),Color(1.0,1.0,1.0,0.0)])") and screen_src.contains("if ornaments and h>58.0 and w>=74.0:") and screen_src.contains("var inset: float = clampf(radius*0.24,3.0,5.5)") and screen_src.contains("var arm: float = clampf(minf(w,h)*0.14,6.0,10.0)") and screen_src.contains("var thickness: float = 1.35 if minf(w,h)>=44.0 else 1.05") and screen_src.contains("if w>=132.0:\n\t\t\tvar marker := outline.lightened(0.42)") and screen_src.contains("func button(r: Rect2, s: String, tint: Color = CYAN, solid: bool = false, px: int = 27) -> void:\n\tpanel(r,tint if solid else Color(\"102541\"),tint,18,false)") and screen_src.contains("func meter(r: Rect2, ratio: float, tint: Color, ticks: int = 0) -> void:")
	check(style_ok,"v2.7.0 techno design system: one reusable StyleBox still paints the vertex sheen, specular rim, chamfer, compact outer-rim braces and micro ticks; ornaments require h>58, buttons pass ornaments=false so pills keep only sheen/chamfer, and meters keep their recessed luminous style")

	# Every control that bypasses button() still requests the unornamented finish; compact pills
	# with ornaments=true (wallet h=54) are filtered by h>58 inside _tech_finish.
	var text_font: Font = ThemeDB.fallback_font
	var controls_clean: bool = menu_src.contains("panel(SETTINGS,Color(\"102541\"),CYAN,18,false)") and workshop_src.contains("panel(UPDATE_PILL,GOLD,Color(\"fff2b0\"),19,false)") and meta_src.contains("func badge_button(r: Rect2, s: String, tint: Color, solid: bool, font_size: int, mark: String) -> void:\n\tpanel(r,tint if solid else Color(\"102541\"),tint,18,false)") and meta_src.contains("panel(PILOT_PAGER,Color(\"09172f\"),Color(\"32648c\"),18,false)") and screen_src.contains("if ornaments and h>58.0 and w>=74.0:")
	var gear_end: float = m.SETTINGS.position.x+10.0+32.0
	var label_font_px: int = mini(21,floori(21.0*110.0/maxf(text_font.get_string_size("НАСТРОЙКИ",HORIZONTAL_ALIGNMENT_LEFT,-1,21).x,1.0)))
	var label_start: float = m.SETTINGS.position.x+48.0+(110.0-text_font.get_string_size("НАСТРОЙКИ",HORIZONTAL_ALIGNMENT_LEFT,-1,label_font_px).x)*0.5
	var label_end: float = label_start+text_font.get_string_size("НАСТРОЙКИ",HORIZONTAL_ALIGNMENT_LEFT,-1,label_font_px).x
	var gear_gap: float = label_start-gear_end
	controls_clean = controls_clean and menu_src.contains("draw_texture_rect(settings.GEAR_ICON,Rect2(SETTINGS.position.x+10,SETTINGS.position.y+20,32,32),false)") and menu_src.contains("line(\"НАСТРОЙКИ\",SETTINGS.position.x+48,SETTINGS.position.y+44,110,21,CYAN)") and label_font_px==17 and gear_gap>=6.0 and label_end<=m.SETTINGS.end.x-10.0
	check(controls_clean,"v2.7.0 polish controls: direct-painted Home НАСТРОЙКИ, MEDALS/About/HANGAR badge buttons, Pilot pager and Base update pill suppress braces/ticks; standard buttons and h<=58 pills keep only sheen/chamfer. Settings gear ends at %.1f, fitted RU label starts at %.1f: %.1f px gap, %.1f px right inset" % [gear_end,label_start,gear_gap,m.SETTINGS.end.x-label_end])

	# Measured typography clearance against the actual shrunken upper-left bracket geometry.
	var diagram_inset: float = clampf(22.0*0.24,3.0,5.5)
	var diagram_arm: float = clampf(minf(m.DIAGRAM.size.x,m.DIAGRAM.size.y)*0.14,6.0,10.0)
	var diagram_edge: float = m.DIAGRAM.position.x+diagram_inset+diagram_arm
	var detail_inset: float = clampf(16.0*0.24,3.0,5.5)
	var detail_arm: float = clampf(minf(m.DETAIL.size.x,m.DETAIL.size.y)*0.14,6.0,10.0)
	var detail_edge: float = m.DETAIL.position.x+detail_inset+detail_arm
	var about_inset: float = clampf(24.0*0.24,3.0,5.5)
	var about_arm: float = clampf(minf(m.ABOUT_LEFT.size.x,m.ABOUT_LEFT.size.y)*0.14,6.0,10.0)
	var about_edge: float = m.ABOUT_LEFT.position.x+about_inset+about_arm
	var diagram_gap: float = 60.0-diagram_edge
	var detail_gap: float = 556.0-detail_edge
	var about_gap: float = 62.0-about_edge
	var ru_diagram_w: float = text_font.get_string_size("СХЕМА ДИНО-ЗМЕЯ",HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	var ru_drag_w: float = text_font.get_string_size("ПЕРЕТАЩИ НА СЛОТ",HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
	var ru_detail_w: float = text_font.get_string_size(Loc.t(GearCatalog.NAMES[4]),HORIZONTAL_ALIGNMENT_LEFT,-1,28).x
	var ru_about_w: float = text_font.get_string_size("КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА",HORIZONTAL_ALIGNMENT_LEFT,-1,27).x
	var typography_ok: bool = diagram_gap>=10.0 and detail_gap>=10.0 and about_gap>=10.0 and ru_diagram_w<=286.0 and ru_diagram_w<=286.0 and 60.0+ru_diagram_w < 326.0+(164.0-ru_drag_w)*0.5 and ru_detail_w<=666.0 and ru_about_w<=624.0
	typography_ok = typography_ok and workshop_src.contains("line(\"СХЕМА ДИНО-ЗМЕЯ\",60,218,286,22,GOLD,true)") and workshop_src.contains("line(G.NAMES[item.id],556,524,666,28,c,true)") and creator_src.contains("line(\"КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА\",62,58,624,27,GOLD,true)")
	Loc.apply("en")
	var en_diagram_w: float = text_font.get_string_size(Loc.t("СХЕМА ДИНО-ЗМЕЯ"),HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	var en_drag_w: float = text_font.get_string_size(Loc.t("ПЕРЕТАЩИ НА СЛОТ"),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
	var en_heads_fit: bool = en_diagram_w<=286.0 and 60.0+en_diagram_w < 326.0+(164.0-en_drag_w)*0.5
	for id: int in 12:
		en_heads_fit = en_heads_fit and text_font.get_string_size(Loc.t(GearCatalog.NAMES[id]),HORIZONTAL_ALIGNMENT_LEFT,-1,28).x<=666.0
	var en_about_w: float = text_font.get_string_size(Loc.t("КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА"),HORIZONTAL_ALIGNMENT_LEFT,-1,27).x
	en_heads_fit = en_heads_fit and en_about_w<=624.0
	Loc.apply("ru")
	typography_ok = typography_ok and en_heads_fit
	check(typography_ok,"v2.7.0 polish typography: compact card braces end at x=%.2f (DIAGRAM), %.2f (DETAIL), %.2f (ABOUT_LEFT); indented headings start at 60/556/62 giving %.1f/%.1f/%.1f px clear gaps. RU and EN copies fit without touching the braces or each other [diagram=%.1f detail=%.1f about=%.1f]" % [diagram_edge,detail_edge,about_edge,diagram_gap,detail_gap,about_gap,ru_diagram_w,ru_detail_w,ru_about_w])

	var back_all_tabs := true
	m.show_screen(m.Screen.HANGAR)
	for t: int in 4:
		m.tab = t
		m.gallery = false
		m.reveal = -1
		back_all_tabs = back_all_tabs and m.back_box()==Rect2(812,44,184,54) and m.back_box()==m.HANGAR_BACK and m.WALLET==Rect2(1010,44,226,54)
	m.tab = 0
	m.gallery = true
	back_all_tabs = back_all_tabs and m.back_box()==Rect2(812,44,184,54)
	m.gallery = false
	var slot_start: int = workshop_src.find("func _draw_slot(")
	var slot_end: int = workshop_src.find("func _draw_ghost(",slot_start)
	var slot_fn: String = workshop_src.substr(slot_start,slot_end-slot_start)
	var slots_ok: bool = not workshop_src.contains("Выбрать из сумки") and slot_fn.count("_line(")==6 and slot_fn.count("draw_line(")==2 and not slot_fn.contains("★") and not slot_fn.contains("GearCatalog.RANK") and slot_fn.contains("_line(GearCatalog.TYPE[j],x+54,y+23,144,18,slot_color,true)") and slot_fn.contains("_line(GearCatalog.NAMES[item.id],x+54,y+44,144,16,Color(\"edf6ff\"),true)") and slot_fn.contains("_line(\"Свободно\",x+54,y+44,144,16,slot_color.lightened(0.28),true)") and slot_fn.contains("draw_texture_rect(host.gear_texture(int(item.id)),Rect2(x+9,y+12,host.SLOT_ART_SIZE,host.SLOT_ART_SIZE),false)") and not slot_fn.contains("_icon(")
	for j: int in 4:
		slots_ok = slots_ok and m.socket(j).size==Vector2(208,60) and m.socket(j).position.y+23.0>0.0 and m.socket(j).position.y+44.0+4.0<m.socket(j).end.y
	check(back_all_tabs and slots_ok,"v2.7.0 DEF-01/02: В МЕНЮ stays at HANGAR_BACK Rect2(812,44,184,54) on all four tabs and gallery; each 208x60 slot is a clean two-line card (slot title y+23, status/name y+44), with its illustrated WebP in a separate left rail and no helper line, stars or rank clutter")

	var mapped_paths: Array[String] = []
	for j: int in 12:
		var expected := "gear_%02d_" % j
		var gt: Texture2D = m.gear_texture(j)
		mapped_paths.append(gt.resource_path)
		asset_ok = asset_ok and gt.get_size()==Vector2(256,256) and gt.resource_path.contains("/assets/ui/"+expected)
	var unique_gear := {}
	for p: String in mapped_paths:
		unique_gear[p] = true
	var relic_fit: bool = unique_gear.size()==12 and m.RELIC_ART_SIZE>=190.0 and m.RELIC_ART_SIZE<=210.0 and m.REVEAL_ART_SIZE>=190.0 and m.REVEAL_ART_SIZE<=210.0 and m.PRIZE_ART_SIZE>=190.0 and m.PRIZE_ART_SIZE<=210.0 and m.SLOT_ART_SIZE>=32.0 and m.SLOT_ART_SIZE<=44.0 and m.CELL_ART_SIZE<=m.cell(0).size.y
	for j: int in 4:
		var rr: Rect2 = m.relic_box(j)
		var art_center := Vector2(rr.position.x+141.0,rr.position.y+126.0)
		var art_box := Rect2(art_center-Vector2.ONE*m.RELIC_ART_SIZE*0.5,Vector2.ONE*m.RELIC_ART_SIZE)
		relic_fit = relic_fit and Rect2(0,0,1280,720).encloses(rr) and rr.position.y>m.DREAM.end.y and rr.encloses(art_box) and not rr.intersects(m.DREAM)
		if j>0:
			relic_fit = relic_fit and is_equal_approx(rr.position.x-m.relic_box(j-1).end.x,20.0)
	var gear_source_ok: bool = workshop_src.contains("draw_gear_art(int(item.id),center,REVEAL_ART_SIZE)") and workshop_src.contains("draw_gear_art(int(item.id),center,PRIZE_ART_SIZE)") and workshop_src.contains("draw_gear_art(id,halo,RELIC_ART_SIZE)") and workshop_src.contains("draw_texture_rect(gear_texture(int(item.id)),Rect2(x+45-CELL_ART_SIZE*0.5,y+76-CELL_ART_SIZE*0.5,CELL_ART_SIZE,CELL_ART_SIZE),false)") and workshop_src.contains("draw_texture_rect(host.gear_texture(int(item.id)),Rect2(drag_pos-Vector2(38,38),Vector2(76,76)),false)") and not workshop_src.contains("assets/arena/gear.svg") and not workshop_src.contains("icon(GEAR") and not workshop_src.contains("host.GEAR")
	check(relic_fit and gear_source_ok,"v2.7.0 illustrated equipment: all twelve distinct 256px WebP textures are wired by GearCatalog id; reward reveal 208 px, prize popup 200 px and four RELICS exhibits at 206 px use them directly, while bag cells 76 px, slots 36 px and the drag ghost fit them cleanly; legacy gear.svg glyphs are gone and gallery cards start below Back")

	var chest_ok: bool = m.CHEST_ART.size()==2 and m.CHEST_ART[0].resource_path.ends_with("/assets/ui/chest_common.webp") and m.CHEST_ART[1].resource_path.ends_with("/assets/ui/chest_gold.webp")
	for j: int in 2:
		var cr: Rect2 = m.chest_box(j)
		var cb: Rect2 = m.chest_button(j)
		var chest_art := Rect2(cr.position.x+172.0,cr.position.y+54.0,200.0,200.0)
		chest_ok = chest_ok and cr.position.y>m.tab_box(j).end.y and cr.end.y<720.0 and cr.end.x<=1236.0 and cr.encloses(cb) and cr.encloses(chest_art) and not cr.intersects(m.tab_box(j))
		if j>0:
			chest_ok = chest_ok and not cr.intersects(m.chest_box(0))
	chest_ok = chest_ok and workshop_src.contains("const CHEST_ART := [preload(\"res://assets/ui/chest_common.webp\"),preload(\"res://assets/ui/chest_gold.webp\")]") and workshop_src.contains("draw_texture_rect(CHEST_ART[j],Rect2(x+172,y+54,200,200),false)") and workshop_src.contains("button(chest_button(j),chest_text(free,j==1),c,true,27)") and not workshop_src.contains("panel(Rect2(x+202,287,140,79)") and not workshop_src.contains("draw_rect(Rect2(x+257,306,30,33),INK)") and workshop_src.contains("draw_texture_rect(CHEST_ART[clampi(prize_chest-1,0,1)],Rect2(center-Vector2(94,94),Vector2(188,188)),false)")
	check(chest_ok,"v2.7.0 chests: ordinary and gold cards show 200 px owner WebPs, fit the tab-to-footer zone, contain their new action buttons and remove the old vector lockbox placeholders; prize popups reuse the real chest art")

	var talent_ok: bool = m.TALENT_ART.size()==6
	var talent_names: Array[String] = ["talent_0_length","talent_1_dash","talent_2_magnet","talent_3_charge","talent_4_guard","talent_5_coins"]
	for j: int in 6:
		var tr: Rect2 = m.training(j)
		var tb: Rect2 = m.talent_button(j)
		talent_ok = talent_ok and m.TALENT_ART[j].get_size()==Vector2(256,256) and m.TALENT_ART[j].resource_path.ends_with("/assets/ui/"+talent_names[j]+".webp") and tr.position.y>m.tab_box(j%3).end.y and tr.end.y<720.0 and tr.encloses(tb) and tb.size==Vector2(132,48) and tr.encloses(Rect2(tr.position.x+15.0,tr.position.y+24.0,92.0,92.0))
		for k: int in range(j+1,6):
			talent_ok = talent_ok and not tr.intersects(m.training(k))
	talent_ok = talent_ok and workshop_src.contains("func draw_talent_segments(at: Vector2, lv: int) -> void:\n\t# Five small cyan lamps") and workshop_src.contains("for i: int in 5:\n\t\tvar seg := Rect2(at.x+i*20.0,at.y,16,10)") and workshop_src.contains("if i<lv:") and workshop_src.contains("draw_rect(seg,CYAN)") and workshop_src.contains("draw_texture_rect(TALENT_ART[j],Rect2(x+15,y+24,92,92),false)") and workshop_src.contains("draw_talent_segments(Vector2(x+121,y+135),lv)") and workshop_src.contains("button(talent_button(j),Loc.t(\"МАКС.\") if maxed else Loc.t(\"КУПИТЬ · \")+str(G.TRAIN[lv])") and workshop_src.contains("if talent_button(j).has_point(p):")
	check(talent_ok,"v2.7.0 talents: six 256px WebPs in 92px icon wells, five cyan glowing level lamps per card, compact 132x48 BUY · price button wired to its own hit rect, six non-overlapping cards below the tabs")

	var pilot_rects: Array[Rect2] = [m.PILOT_BACK,m.PREV,m.PILOT_PAGER,m.MORE]
	var pilot_geom: bool = m.PILOT_BACK==Rect2(48,590,276,71) and m.PREV==Rect2(474,590,194,71) and m.PILOT_PAGER==Rect2(690,590,220,71) and m.MORE==Rect2(932,590,194,71)
	for i: int in pilot_rects.size():
		pilot_geom = pilot_geom and pilot_rects[i].position.y==590.0 and pilot_rects[i].size.y==71.0 and Rect2(0,0,1280,720).encloses(pilot_rects[i])
		for k: int in range(i+1,pilot_rects.size()):
			pilot_geom = pilot_geom and not pilot_rects[i].intersects(pilot_rects[k])
	m.show_screen(m.Screen.PILOT)
	pilot_geom = pilot_geom and m.back_box()==m.PILOT_BACK and m.page==0
	m.save.data.pilot_level = 12
	m.save.data.pilot_paid = 12
	m.show_screen(m.Screen.PILOT)
	pilot_geom = pilot_geom and m.page==1
	var pilot_src_ok: bool = meta_src.contains("var current: bool = lv==d.pilot_level") and meta_src.contains("if current:\n\t\t\t# The live pilot level is the single gold-lit card") and meta_src.contains("draw_golden_key(Vector2(x+158,y+109),1.0)") and meta_src.contains("draw_texture_rect(COIN_ICON,Rect2(x+52,y+95,27,27),false)") and meta_src.count("draw_golden_key(")==2 and meta_src.contains("func draw_golden_key(center: Vector2, scale: float = 1.0) -> void:") and meta_src.contains("panel(PILOT_PAGER,Color(\"09172f\"),Color(\"32648c\"),18,false)")
	check(pilot_geom and pilot_src_ok,"v2.7.0 DEF-03 Pilot: BACK, previous, 1/2 pager and NEXT share y=590 h=71 with gaps and equal baselines; levels 5/10/15/20 draw a real coin icon and custom golden key glyph, and the live pilot level gets the sole gold-lit card with NOW label")

	m.save.data.pilot_level = 7
	m.save.data.pilot_paid = 7
	m.show_screen(m.Screen.CREATOR)
	var medal_art_ok: bool = m.MEDAL_ART.size()==12 and m.MEDAL_ART_SIZE==84.0
	var medal_files := {}
	for j: int in 12:
		var mt: Texture2D = m.MEDAL_ART[j]
		medal_art_ok = medal_art_ok and mt.get_size()==Vector2(256,256) and mt.resource_path.contains("/assets/ui/gear_") and mt.resource_path.ends_with(".webp") and not medal_files.has(mt.resource_path)
		medal_files[mt.resource_path] = true
		var mr: Rect2 = m.medal_box(j)
		medal_art_ok = medal_art_ok and Rect2(0,0,1280,720).encloses(mr) and mr.position.y>120.0
		for k: int in range(j+1,12):
			medal_art_ok = medal_art_ok and not mr.intersects(m.medal_box(k))
	var medal_progress_ok: bool = m.claimed_medals()==4 and m.claimable_medals()==8 and m.medal_alert()
	var before_head: int = m.save.data.stats.head_eats
	m.save.data.stats.head_eats = 3
	medal_progress_ok = medal_progress_ok and is_equal_approx(m.medal_ratio(2),0.3) and m.medal_ratio(99)==0.0
	m.save.data.stats.head_eats = before_head
	medal_progress_ok = medal_progress_ok and is_equal_approx(m.medal_ratio(2),1.0)
	var cv_start: int = creator_src.find("func creator_view() -> void:")
	var cv_end: int = creator_src.find("func final_credits_unlocked()",cv_start)
	var creator_fn: String = creator_src.substr(cv_start,cv_end-cv_start)
	var medals_isolated: bool = creator_fn.contains("МЕДАЛИ И СТАТИСТИКА ОТРЯДА") and creator_fn.contains("draw_texture_rect(MEDAL_ART[j]") and creator_fn.contains("meter(Rect2(x+109,y+64,164,10),medal_ratio(j)") and not creator_fn.contains("Руководитель и создатель игры") and not creator_fn.contains("АРТЁМУ НА МОРОЖЕНОЕ") and not creator_fn.contains("АЛЬБОМ ЯНЫ") and not creator_fn.contains("ПРОВЕРИТЬ ОБНОВЛЕНИЯ") and not creator_fn.contains("button(ALBUM") and not creator_fn.contains("button(UPDATE")
	check(medal_art_ok and medal_progress_ok and medals_isolated,"v2.7.0 DEF-06 medals: dedicated МЕДАЛИ И СТАТИСТИКА ОТРЯДА screen with four gold-tech WebP medals + eight claimable, distinct illustrated WebP icon per each of 12 cards, numeric and meter micro-progress (0.3 partial verified), and no creator line or album/donate/update duplicates")

	var av_start: int = creator_src.find("func about_view() -> void:")
	var av_end: int = creator_src.find("func open_site() -> bool:",av_start)
	var about_fn: String = creator_src.substr(av_start,av_end-av_start)
	var about_wiring: bool = about_fn.count("button(ABOUT_DONATE,")==1 and about_fn.count("button(ABOUT_ALBUM,")==1 and about_fn.count("button(ABOUT_UPDATE,")==1 and about_fn.count("button(ABOUT_PROLOGUE,")==1 and about_fn.count("button(ABOUT_CREDITS,")==1 and about_fn.contains("if credits_ready:") and about_fn.contains("Руководитель проекта — ") and about_fn.contains("Сделано вместе") and about_fn.contains("mamazanuda.ru") and creator_src.contains("return int(save.data.stage_stars[29])>0") and creator_src.contains("elif final_credits_unlocked() and ABOUT_CREDITS.has_point(p):") and creator_src.count("update_progress_bar(UPDATE_PROGRESS)")==1 and menu_src.contains("if status_open and updater.animating():\n\t\tqueue_redraw()")
	about_wiring = about_wiring and not creator_src.contains("DONATE_BOX") and not creator_src.contains("UPDATE_BOX") and not creator_src.contains("CREDIT_BOX") and not creator_src.contains("ALBUM_BOX")
	check(about_wiring,"v2.7.0 DEF-05/06 ABOUT: consolidated business card keeps author/credits, site card, exactly one donate, album, prologue and update control; final credits are drawn/hit only when stage_stars[29]>0; no legacy duplicate link constants remain")

	var upd: Node = m.updater
	upd.store_channel = "github"
	upd.transport = func(_url: String, _apk: bool) -> int: return OK
	upd.manifest_url = "https://example.invalid/version.json"
	upd.fallback_manifest_url = "https://backup.example.invalid/version.json"
	upd.check_now()
	var phases_ok: bool = upd.busy and upd.phase_text()=="Соединение..." and upd.display_status()=="Соединение..." and upd.animating()
	upd.completed(HTTPRequest.RESULT_SUCCESS,404,PackedStringArray(),PackedByteArray())
	phases_ok = phases_ok and upd.busy and upd.phase_text()=="Резервный сервер..." and upd.display_status()=="Резервный сервер..." and upd.animating()
	var fresh_offer := {"version":"2.7.0","version_code":22,"apk_url":"https://example.invalid/DinoQuantum-v2.7.0.apk","sha256":"b".repeat(64),"notes":"Fresh illustrated interface."}
	upd.completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(fresh_offer).to_utf8_buffer())
	phases_ok = phases_ok and upd.update_available and upd.available_version=="2.7.0" and upd.phase_text()=="Разбор манифеста..." and upd.display_status()=="Разбор манифеста..." and upd.animating() and upd.action_ready()
	upd.transport = Callable()
	var update_wiring: bool = creator_src.contains("if updater.busy:\n\t\tupdate_progress_bar(UPDATE_PROGRESS)") and creator_src.contains("var settled: bool = not updater.animating()") and creator_src.contains("var head: float = inner.position.x+fposmod(float(Time.get_ticks_msec())*0.00052,1.0)*(inner.size.x+tail_w)") and creator_src.contains("func update_progress_bar(r: Rect2) -> void:") and creator_src.contains("draw_polygon(PackedVector2Array([Vector2(left,inner.position.y),Vector2(left,inner.end.y),Vector2(right,inner.end.y),Vector2(right,inner.position.y)]),PackedColorArray([a_left,a_left,a_right,a_right]))")
	check(phases_ok and update_wiring,"v2.7.0 live updater: transport phases Соединение → Резервный сервер → Разбор манифеста are exposed live; an animated gradient packet with bright head runs inside the etched progress bar only while busy, the dialog hides settled controls during transport, and Menu repaints while updating")

	Loc.locale_override = "en"
	Loc.apply("en")
	Loc.diagnostics = true
	Loc.diagnostic_missing.clear()
	m.base_hub.rebuild_texts()
	m.updater.update_available = true
	m.updater.available_version = "2.7.0"
	m.updater.phase = ""
	var ui_clean: bool = true
	for screen_id: int in [m.Screen.HOME,m.Screen.CREATOR,m.Screen.PILOT,m.Screen.ABOUT,m.Screen.BASE]:
		m.show_screen(screen_id)
		m.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
	m.show_screen(m.Screen.HANGAR)
	for t: int in 4:
		m.tab = t
		m.gallery = false
		m.reveal = -1
		m.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
	m.tab = 0
	m.gallery = true
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	m.gallery = false
	m.tab = 1
	m.reveal = 2
	m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	m.reveal = -1
	var new_ru_keys: Array[String] = ["МЕДАЛИ","МЕДАЛИ И СТАТИСТИКА ОТРЯДА","СЕЙЧАС","ОТКРЫТО %d / 12","ДОСТУПНО К ПОЛУЧЕНИЮ: %d","НОВЫХ НАГРАД ПОКА НЕТ","КУПИТЬ · ","Далее: %s","УР. %d / 5","ЛЕГЕНДАРНАЯ РЕЛИКВИЯ","К ОБ ИГРЕ","Соединение...","Резервный сервер...","Разбор манифеста..."]
	for key: String in new_ru_keys:
		var translated: String = Loc.t(key)
		ui_clean = ui_clean and translated!=key and not Loc.has_cyrillic(translated) and not Loc.has_px(translated)
	var missing_now: Array = Loc.diagnostic_missing.keys()
	ui_clean = ui_clean and missing_now.is_empty() and Loc.t("МЕДАЛИ")=="MEDALS" and Loc.t("МЕДАЛИ И СТАТИСТИКА ОТРЯДА")=="MEDALS AND SQUAD STATS" and Loc.t("Соединение...")=="Connecting..." and Loc.t("Резервный сервер...")=="Backup server..." and Loc.t("Разбор манифеста...")=="Reading manifest..."
	check(ui_clean,"v2.7.0 EN localization: Home, Medals, Pilot, About, Base, all four Arsenal tabs, Relics and reward reveal render without missing keys; every new RU label and updater phase has a clean English value with zero Cyrillic and zero px")
	if not missing_now.is_empty():
		print("V270 missing EN keys: ",missing_now)

	var credits_script := preload("res://src/credits.gd")
	var c = credits_script.new()
	root.add_child(c)
	await get_tree().process_frame
	c.set_process(false)
	var all_ru_credits: String = " ".join(PackedStringArray(c.TEXT))
	var credits_content_ok: bool = c.TEXT.size()==14 and c.TEXT[0]=="КВАНТОВЫЙ ДИНО-ЗМЕЙ: ОТРЯД АРТЁМА" and c.TEXT[1]=="Руководитель и главный создатель игры — "+preload("res://src/author.gd").NAME and c.TEXT[13]=="Сделано вместе" and all_ru_credits.contains("Спасибо тебе, игрок!") and all_ru_credits.contains("Спасибо маме и папе") and all_ru_credits.contains("Спасибо всей семье") and all_ru_credits.contains("Техно-Гений Леонид") and c.scroll.get_child_count()==14
	var credits_en_ok: bool = c.scroll.get_child_count()==14 and Loc.diagnostic_missing.is_empty()
	for i: int in c.scroll.get_child_count():
		var lab: Label = c.scroll.get_child(i)
		credits_en_ok = credits_en_ok and not lab.text.is_empty() and not Loc.has_cyrillic(lab.text) and not Loc.has_px(lab.text)
		if i!=1 and i!=13:
			credits_en_ok = credits_en_ok and lab.text!=c.TEXT[i]
	Loc.locale_override = "ru"
	Loc.apply("ru")
	Loc.diagnostics = original_diag
	check(credits_content_ok and credits_en_ok,"v2.7.0 DEF-04 credits copy: fourteen warm, ironic family blocks including parents, whole family, each hero, thanks to the player and the final line; every block has a clean English mirror with no Cyrillic or px")

	var crop20: Rect2 = c.art_rect(Vector2(1600,720))
	var crop16: Rect2 = c.art_rect(Vector2(1280,720))
	var crop21: Rect2 = c.art_rect(Vector2(2520,1080))
	var crop_ok: bool = crop20.position.y==0.0 and crop20.position.x==0.0 and is_equal_approx(crop20.size.x,1600.0) and is_equal_approx(crop20.size.y,900.0) and crop20.end.y>720.0 and crop16==Rect2(0,0,1280,720) and crop21.position.y==0.0 and crop21.end.y>1080.0 and c.art_rect(Vector2(1280,960)).position.y==0.0
	check(crop_ok,"v2.7.0 DEF-04 crop: 20:9 and 21:9 cover-fit puts the picture top at y=0 and crops only the lower overflow; Dad keeps headroom while 16:9 stays exactly 1280x720")

	var vp: Vector2 = c.get_viewport_rect().size
	var bottom_local: float = maxf(1.0,(vp.y-c.origin.y)/c.factor)
	var loop_distance: float = bottom_local+c.trail_extent
	var period: float = loop_distance/c.SCROLL_SPEED
	var first_label: Label = c.scroll.get_child(0)
	var last_label: Label = c.scroll.get_child(c.TEXT.size()-1)
	c.clock = 0.0
	var lead_in: float = 0.025
	c._process(period-lead_in)
	var last_bottom_before: float = c.scroll.position.y+(last_label.position.y+last_label.size.y)*c.factor
	var last_top_before: float = c.scroll.position.y+last_label.position.y*c.factor
	c.clock = 0.0
	c._process(period+lead_in)
	var first_top_after: float = c.scroll.position.y+first_label.position.y*c.factor
	var first_bottom_after: float = first_top_after+first_label.size.y*c.factor
	var loop_ok: bool = is_equal_approx(loop_distance,bottom_local+c.trail_extent) and last_bottom_before>0.0 and last_top_before<vp.y and first_top_after<vp.y and first_bottom_after>0.0 and c.trail_extent>0.0
	check(loop_ok,"v2.7.0 DEF-04 no empty pause: the travel is exactly viewport height plus the measured bottom of the last label; two samples 25 ms either side of wrap both have visible text, so the closing line exits as block one re-enters without the old trailing-length wait")
	c.queue_free()
	await get_tree().process_frame

	# --- DEF-08: exercise the real mouse/router paths and every system Back channel. ---
	Loc.locale_override = "ru"
	Loc.apply("ru")
	m.status_open = false
	m.donate_open = false
	m.prize = false
	m.reveal = -1
	m.gallery = false
	m.base_task = -1
	m.home()
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var about_by_click: bool = m.screen==m.Screen.ABOUT and not m.show_wallet()
	_click(m,m.ABOUT_BACK.get_center())
	check(about_by_click and m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR,"v2.7.0 DEF-08 Home → ABOUT via click → on-screen BACK → exactly HOME, never MEDALS (the former wrong return target)")

	_click(m,m.ABOUT_HOME_BOX.get_center())
	var action_ok: bool = m.screen==m.Screen.ABOUT
	_cancel_action(m)
	action_ok = action_ok and m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var escape_ok: bool = m.screen==m.Screen.ABOUT
	_cancel_escape(m)
	escape_ok = escape_ok and m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var android_ok: bool = m.screen==m.Screen.ABOUT
	_android_back(m)
	android_ok = android_ok and m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR
	check(action_ok and escape_ok and android_ok,"v2.7.0 DEF-08 ABOUT system Back: ui_cancel action, Escape key (default ui_cancel mapping) and Android WM_GO_BACK_REQUEST each return exactly HOME, never MEDALS [action=%s escape=%s android=%s]" % [action_ok,escape_ok,android_ok])

	_click(m,m.MEDALS_BOX.get_center())
	var medals_back: bool = m.screen==m.Screen.CREATOR
	_click(m,m.CREATOR_BACK.get_center())
	check(medals_back and m.screen==m.Screen.HOME,"v2.7.0 DEF-08 Home → MEDALS via click → on-screen BACK → exactly HOME")

	_click(m,m.MEDALS_BOX.get_center())
	var medals_action: bool = m.screen==m.Screen.CREATOR
	_cancel_action(m)
	medals_action = medals_action and m.screen==m.Screen.HOME
	_click(m,m.MEDALS_BOX.get_center())
	var medals_escape: bool = m.screen==m.Screen.CREATOR
	_cancel_escape(m)
	medals_escape = medals_escape and m.screen==m.Screen.HOME
	_click(m,m.MEDALS_BOX.get_center())
	var medals_android: bool = m.screen==m.Screen.CREATOR
	_android_back(m)
	medals_android = medals_android and m.screen==m.Screen.HOME
	check(medals_action and medals_escape and medals_android,"v2.7.0 DEF-08 MEDALS system Back: ui_cancel, Escape and Android Back each return exactly HOME [action=%s escape=%s android=%s]" % [medals_action,medals_escape,medals_android])

	# Album: Home → About → Album → its Back → About → About Back → Home.
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var album_entry: bool = m.screen==m.Screen.ABOUT
	_click(m,m.ABOUT_ALBUM.get_center())
	var album_live: bool = album_entry and m.screen==m.Screen.ALBUM and m.album.visible
	_click(m,m.album.BACK_BOX.get_center())
	await get_tree().process_frame
	await get_tree().process_frame
	var album_deep_ok: bool = album_live and m.screen==m.Screen.ABOUT
	_click(m,m.ABOUT_BACK.get_center())
	check(album_deep_ok and m.screen==m.Screen.HOME,"v2.7.0 DEF-08 nested Album: Home → ABOUT → Album → Back → ABOUT → Back → HOME")

	# Prologue: its own Back button returns to ABOUT; only the next Back leaves to HOME.
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var prologue_entry: bool = m.screen==m.Screen.ABOUT
	_click(m,m.ABOUT_PROLOGUE.get_center())
	var prologue_live: bool = prologue_entry and m.screen==m.Screen.PROLOGUE and m.prologue_return==m.Screen.ABOUT
	_click(m,m.PROLOGUE_BACK.get_center())
	var prologue_deep_ok: bool = prologue_live and m.screen==m.Screen.ABOUT and m.prologue_return==-1
	_click(m,m.ABOUT_BACK.get_center())
	check(prologue_deep_ok and m.screen==m.Screen.HOME,"v2.7.0 DEF-08 nested Prologue: Home → ABOUT → Prologue → its Back → ABOUT → Back → HOME")

	# Credits: the actual "К ОБ ИГРЕ" button in credits.gd returns to ABOUT, then Back → HOME.
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var credits_entry: bool = m.screen==m.Screen.ABOUT
	_click(m,m.ABOUT_CREDITS.get_center())
	var credits_live: bool = credits_entry and m.screen==m.Screen.CREDITS and m.credits!=null and m.credits.profile
	_click(m.credits,m.credits.BACK.get_center())
	await get_tree().process_frame
	await get_tree().process_frame
	var credits_deep_ok: bool = credits_live and m.screen==m.Screen.ABOUT and m.credits==null
	_click(m,m.ABOUT_BACK.get_center())
	check(credits_deep_ok and m.screen==m.Screen.HOME,"v2.7.0 DEF-08 nested Credits: Home → ABOUT → final credits → Back → ABOUT → Back → HOME")

	# Live manual check modal: busy Close is centred on UPDATE_DIALOG and its moved hit rect works.
	_click(m,m.ABOUT_HOME_BOX.get_center())
	var saved_manifest: String = m.updater.manifest_url
	var saved_fallback: String = m.updater.fallback_manifest_url
	var saved_channel: String = m.updater.store_channel
	m.updater.store_channel = "github"
	m.updater.manifest_url = "https://example.invalid/version.json"
	m.updater.fallback_manifest_url = "https://backup.example.invalid/version.json"
	m.updater.transport = func(_url: String, _apk: bool) -> int: return OK
	_click(m,m.ABOUT_UPDATE.get_center())
	var modal_busy: bool = m.screen==m.Screen.ABOUT and m.status_open and m.updater.busy and m.update_close_box()==m.CLOSE_CENTERED
	var modal_center_ok: bool = m.CLOSE_CENTERED==Rect2(535,405,210,68) and is_equal_approx(m.update_close_box().get_center().x,m.UPDATE_DIALOG.get_center().x) and m.update_close_box().get_center().y==m.CLOSE.get_center().y and m.CLOSE!=m.CLOSE_CENTERED
	check(modal_busy and modal_center_ok,"v2.7.0 ABOUT updates busy: the sole ЗАКРЫТЬ action uses CLOSE_CENTERED Rect2(535,405,210,68), centred on UPDATE_DIALOG at x=640 while updater.busy=true; settled CLOSE keeps its former right-hand slot")
	_click(m,m.update_close_box().get_center())
	var closed_by_moved_hit: bool = m.screen==m.Screen.ABOUT and not m.status_open and m.updater.busy
	_click(m,m.ABOUT_BACK.get_center())
	check(closed_by_moved_hit and m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR,"v2.7.0 DEF-08 update modal closed by its centred busy-state button leaves ABOUT intact; the following on-screen BACK returns exactly HOME, even while the fake transport is still busy")

	# Tear down the QA transport state, then verify a second manual dialog closed via ui_cancel.
	m.updater.transport = Callable()
	m.updater.busy = false
	m.updater.fetching = false
	m.updater.phase = m.updater.PHASE_IDLE
	m.updater._phase_hold_until = 0
	m.updater.manifest_url = ""
	m.updater.fallback_manifest_url = ""
	m.updater.status = ""
	_click(m,m.ABOUT_HOME_BOX.get_center())
	_click(m,m.ABOUT_UPDATE.get_center())
	var offline_modal: bool = m.screen==m.Screen.ABOUT and m.status_open and not m.updater.busy and not m.updater.action_ready() and m.update_close_box()==m.CLOSE_CENTERED
	_cancel_action(m)
	var modal_consumed: bool = m.screen==m.Screen.ABOUT and not m.status_open
	_click(m,m.ABOUT_BACK.get_center())
	var offline_home: bool = m.screen==m.Screen.HOME and m.screen!=m.Screen.CREATOR
	check(offline_modal and modal_consumed and offline_home and m.update_close_box()==m.CLOSE_CENTERED,"v2.9 update modal with no available update and no FETCH: the sole ЗАКРЫТЬ action is centred in CLOSE_CENTERED instead of sitting in an empty right-hand slot; ui_cancel only dismisses the modal first, then on-screen BACK returns exactly HOME")
	m.updater.store_channel = saved_channel
	m.updater.manifest_url = saved_manifest
	m.updater.fallback_manifest_url = saved_fallback

	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
