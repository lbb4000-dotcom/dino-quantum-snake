extends SceneTree
# Проверка реальной миграции v1.1.0…v2.4.3 -> v2.5.0 -> v2.6.0 скомпилированным SaveManager из APK.
# Синтетические профили форматов v1.1.0 (15 этапов) и v2.0.0/v2.1.0/v2.2.0/v2.2.1/v2.3.0/v2.3.1/v2.4.0/v2.4.1/v2.4.2 (30 этапов) читаются кодом APK.

const EXPECTED := 47

var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
		passed += 1
	else:
		push_error("FAIL " + label)
		failed += 1

func write_text(path: String, text: String) -> void:
	var stream := FileAccess.open(path, FileAccess.WRITE)
	stream.store_string(text)
	stream.close()

func run() -> void:
	check(FileAccess.file_exists("res://src/save_manager.gdc") and not FileAccess.file_exists("res://src/save_manager.gd"), "migration runs compiled APK SaveManager")
	var folder := "user://apk_migration"
	for name: String in ["save_v2.json", "save_v2.json.bak", "save_v1.json"]:
		var old: String = ProjectSettings.globalize_path(folder.path_join(name))
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

	Loc.locale_override = "ru"
	Loc.apply("ru")
	var old_stars: Array = [3, 2, 1, 3, 0, 2, 1, 3, 0, 0, 0, 0, 2, 1, 0]
	var settings := {"music_volume": 0.35, "sfx_volume": 0.8, "graphics_mode": 1, "season_mode": 3, "tap": true, "music_muted": false, "sfx_muted": false, "vibration": false, "debug_hud": true}
	var migrated_settings: Dictionary = settings.duplicate(true)
	migrated_settings["language"] = "auto"
	var stats := {"crowns": 2, "fusions": 5, "peak_cups": 44, "fully_equipped": 1, "kills": 321, "head_eats": 12, "bosses_defeated": 3, "eggs_cracked": 7, "contracts_done": 4, "best_level": 6, "best_score": 1234, "runs": 33}
	var inventory := [{"id": 2, "rarity": 3, "level": 4}, {"id": 10, "rarity": 2, "level": 1}, {"id": 6, "rarity": 1, "level": 2}]
	# v2.6.0 adds Arena tournament counters to stats; older saves decode them as zero.
	var stats26: Dictionary = stats.duplicate(true)
	stats26["arena_wins"] = 0
	stats26["arena_streak"] = 0
	var raw := {
		"pilot_paid": 3, "free_chests": 2, "gold_chests": 1, "losses": 3, "schema": 2,
		"coins": 1450, "total_crystals": 777, "xp": 560, "pilot_level": 3, "trophies": 42,
		"unlocked_stage": 11, "stage_stars": old_stars.duplicate(),
		"claimed_star_chests": 3, "claimed_trophy_rewards": 5, "rescued_mask": 63,
		"active_companion": 3, "talents": [1, 2, 0, 3, 5, 0], "inventory": inventory.duplicate(true),
		"equipped": [0, 1, -1, 2], "chest_pity": 2, "unlocked_skins": 15, "active_skin": 2,
		"medals_mask": 2730, "settings": settings.duplicate(true), "stats": stats.duplicate(true)
	}
	var path: String = ProjectSettings.globalize_path(folder.path_join("save_v2.json"))
	write_text(path, JSON.stringify(raw))
	var before_bytes: int = FileAccess.get_file_as_bytes(path).size()

	var sm := SaveManager.new(folder)
	check(sm.valid(sm.read(path)) and sm.read(path).stage_stars.size() == 15, "synthetic v1.1.0 profile with 15 stages accepted")
	sm.restore()
	var expected: Array = [3, 0, 0, 2, 0, 1, 3, 0, 0, 0, 0, 2, 1, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 1, 0, 0]
	var mapped := true
	for j: int in 30:
		mapped = mapped and sm.data.stage_stars[j] == expected[j]
	check(mapped and sm.data.stage_stars.size() == 30 and sm.stars() == 18, "15 stars map to the 30-stage grid without losing any star")
	var old_open_ok := true
	for old_id: int in 12:
		var new_id: int = floori(old_id / 3.0) * 6 + [0, 3, 5][old_id % 3]
		old_open_ok = old_open_ok and sm.open(new_id)
	var biomes_ok: bool = sm.data.unlocked_stage == 23 and sm.open(23) and not sm.open(24)
	for b: int in 4:
		biomes_ok = biomes_ok and sm.open(b * 6)
	check(old_open_ok and biomes_ok, "no previously open stage or biome closes on migration")
	check(sm.data.coins == 1450 and sm.data.total_crystals == 777 and sm.data.free_chests == 2 and sm.data.gold_chests == 1 and sm.data.losses == 3 and sm.data.chest_pity == 2 and sm.data.xp == 560 and sm.data.pilot_level == 3 and sm.data.pilot_paid == 3, "wallet, crystals, chests and pilot XP kept without repeated payout")
	check(sm.data.inventory == inventory and sm.data.equipped == [0, 1, -1, 2] and sm.data.active_companion == 3 and sm.data.talents == [1, 2, 0, 3, 5, 0], "inventory, equipment, companion and talents preserved")
	check((sm.data.unlocked_skins & 15) == 15 and sm.data.active_skin == 2 and sm.data.medals_mask == 2730 and sm.data.rescued_mask == 63 and sm.data.claimed_star_chests == 3 and sm.data.claimed_trophy_rewards == 5, "skins, medals, rescues and claimed milestones preserved")
	var set_ok: bool = is_equal_approx(sm.data.settings.music_volume, 0.35) and is_equal_approx(sm.data.settings.sfx_volume, 0.8) and sm.data.settings.graphics_mode == 1 and sm.data.settings.season_mode == 3 and sm.data.settings.tap and not sm.data.settings.music_muted and not sm.data.settings.sfx_muted and not sm.data.settings.vibration and sm.data.settings.debug_hud
	check(set_ok, "settings preserved through migration")
	var stats_ok: bool = sm.data.stats.crowns == 2 and sm.data.stats.fusions == 5 and sm.data.stats.peak_cups == 44 and sm.data.stats.fully_equipped == 1 and sm.data.stats.kills == 321 and sm.data.stats.head_eats == 12 and sm.data.stats.bosses_defeated == 3 and sm.data.stats.eggs_cracked == 7 and sm.data.stats.contracts_done == 4 and sm.data.stats.best_level == 6 and sm.data.stats.best_score == 1234 and sm.data.stats.runs == 33
	check(stats_ok and not sm.data.prologue_seen and sm.data.schema == 2 and sm.data.tutorial_done and sm.data.welcome_gift_done, "stats preserved, new prologue flag defaults off, tutorial and gift flags set for a progressed v1.1.0 profile")
	check(sm.valid(sm.read(path)) and sm.read(path).stage_stars.size() == 30 and int(sm.read(path).coins) == 1450 and sm.read(path).has("prologue_seen") and sm.read(path).has("tutorial_done") and sm.read(path).has("welcome_gift_done") and int(sm.read(path).get("seasons_seen_mask", -1)) == 31 and not sm.failed and FileAccess.get_file_as_bytes(path).size() != before_bytes, "migrated profile is rewritten on disk after restore with v2.3.0 flags")
	check(sm.data.titan_stars.size() == 30 and sm.titan_star_total() == 0 and not sm.data.titan_mode and sm.data.base_tasks_mask == 0 and sm.data.seasons_seen_mask == 31 and sm.read(path).has("titan_stars") and sm.read(path).has("base_tasks_mask") and sm.read(path).has("seasons_seen_mask") and int(sm.read(path).seasons_seen_mask) == 31, "v1.1.0 profile gains v2.3.0 fields with defaults and auto-seen biomes")

	var again := SaveManager.new(folder)
	again.restore()
	var same: bool = again.data.stage_stars == sm.data.stage_stars and again.data.inventory == sm.data.inventory and again.data.settings == sm.data.settings and again.data.stats == sm.data.stats and again.data.coins == 1450 and again.data.unlocked_stage == 23 and again.data.talents == sm.data.talents
	check(same, "second load after save is clean and changes nothing")
	check(again.valid(again.read(path)) and again.read(path).stage_stars.size() == 30 and again.data.seasons_seen_mask == 31 and not again.failed, "repeated load keeps the 30-stage disk format and seen biomes")

	var folder20 := "user://apk_migration20"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old20: String = ProjectSettings.globalize_path(folder20.path_join(name))
		if FileAccess.file_exists(old20):
			DirAccess.remove_absolute(old20)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder20))
	var stars30 := []
	for j: int in 30:
		stars30.append(j % 4)
	var before_stars := 0
	for v: int in stars30:
		before_stars += v
	var raw20 := {
		"pilot_paid": 4, "free_chests": 1, "gold_chests": 2, "losses": 4, "schema": 2,
		"coins": 2345, "total_crystals": 999, "xp": 690, "pilot_level": 4, "trophies": 88,
		"unlocked_stage": 23, "stage_stars": stars30.duplicate(), "prologue_seen": true,
		"claimed_star_chests": 7, "claimed_trophy_rewards": 15, "rescued_mask": 1023,
		"active_companion": 5, "talents": [2, 2, 1, 3, 0, 4], "inventory": inventory.duplicate(true),
		"equipped": [0, 1, -1, 2], "chest_pity": 1, "unlocked_skins": 255, "active_skin": 4,
		"medals_mask": 4095, "settings": settings.duplicate(true), "stats": stats.duplicate(true)
	}
	var path20: String = ProjectSettings.globalize_path(folder20.path_join("save_v2.json"))
	write_text(path20, JSON.stringify(raw20))
	var sm20 := SaveManager.new(folder20)
	sm20.restore()
	var keep20: bool = sm20.valid(sm20.read(path20)) and sm20.stars() == before_stars and sm20.data.coins == 2345 and sm20.data.total_crystals == 999 and sm20.data.xp == 690 and sm20.data.pilot_level == 4 and sm20.data.pilot_paid == 4 and sm20.data.trophies == 88 and sm20.data.unlocked_stage == 23 and sm20.data.prologue_seen and sm20.data.inventory == inventory and sm20.data.equipped == [0, 1, -1, 2] and sm20.data.active_companion == 5 and sm20.data.talents == [2, 2, 1, 3, 0, 4] and sm20.data.medals_mask == 4095 and sm20.data.rescued_mask == 1023 and sm20.data.settings == migrated_settings and sm20.data.stats == stats26 and sm20.data.titan_stars.size() == 30 and sm20.titan_star_total() == 0 and not sm20.data.titan_mode and sm20.data.base_tasks_mask == 0 and sm20.data.seasons_seen_mask == 31 and sm20.data.tutorial_done and sm20.data.welcome_gift_done and not sm20.failed
	check(keep20, "v2.0.0 profile keeps stars, wallet, items, settings and stats, gains v2.3.0 defaults and auto-seen biomes")
	var read20 := sm20.read(path20)
	check(sm20.valid(read20) and read20.stage_stars.size() == 30 and int(read20.coins) == 2345 and read20.has("titan_stars") and read20.has("titan_mode") and read20.has("base_tasks_mask") and read20.has("seasons_seen_mask") and read20.has("tutorial_done") and read20.has("welcome_gift_done") and int(read20.seasons_seen_mask) == 31, "v2.0.0 profile is rewritten on disk with v2.3.0 fields")
	var again20 := SaveManager.new(folder20)
	again20.restore()
	var same20: bool = again20.data.stage_stars == sm20.data.stage_stars and again20.data.inventory == sm20.data.inventory and again20.data.settings == sm20.data.settings and again20.data.stats == sm20.data.stats and again20.data.coins == 2345 and again20.data.unlocked_stage == 23 and again20.data.titan_stars.size() == 30 and again20.data.seasons_seen_mask == 31 and not again20.failed
	check(same20, "second v2.3.0 load of migrated v2.0.0 profile is clean")

	var folder21 := "user://apk_migration21"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old21: String = ProjectSettings.globalize_path(folder21.path_join(name))
		if FileAccess.file_exists(old21):
			DirAccess.remove_absolute(old21)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder21))
	var stars21 := []
	var titan21 := []
	for j: int in 30:
		stars21.append(j % 4)
		titan21.append((j + 1) % 4)
	var raw21 := {
		"pilot_paid": 6, "free_chests": 3, "gold_chests": 2, "losses": 5, "schema": 2,
		"coins": 3456, "total_crystals": 1234, "xp": 1090, "pilot_level": 6, "trophies": 67,
		"unlocked_stage": 23, "stage_stars": stars21.duplicate(), "prologue_seen": true,
		"claimed_star_chests": 9, "claimed_trophy_rewards": 42, "rescued_mask": 1023,
		"active_companion": 7, "talents": [3, 3, 2, 2, 1, 1], "inventory": inventory.duplicate(true),
		"equipped": [0, 1, -1, 2], "chest_pity": 3, "unlocked_skins": 511, "active_skin": 7,
		"medals_mask": 4095, "settings": settings.duplicate(true), "stats": stats.duplicate(true),
		"titan_stars": titan21.duplicate(), "titan_mode": false, "base_tasks_mask": 32767,
		"seasons_seen_mask": 0
	}
	var path21: String = ProjectSettings.globalize_path(folder21.path_join("save_v2.json"))
	write_text(path21, JSON.stringify(raw21))
	var before21: int = FileAccess.get_file_as_bytes(path21).size()
	var sm21 := SaveManager.new(folder21)
	check(sm21.valid(sm21.read(path21)) and sm21.read(path21).has("seasons_seen_mask") and int(sm21.read(path21).seasons_seen_mask) == 0, "synthetic v2.1.0 profile with a zero seen mask accepted")
	sm21.restore()
	check(not sm21.failed and sm21.data.seasons_seen_mask == 31 and sm21.read(path21).has("seasons_seen_mask") and int(sm21.read(path21).seasons_seen_mask) == 31 and FileAccess.get_file_as_bytes(path21).size() != before21, "v2.1.0 migration auto-marks cleared biomes seen and rewrites disk")
	var keep21: bool = sm21.data.coins == 3456 and sm21.data.total_crystals == 1234 and sm21.data.xp == 1090 and sm21.data.pilot_level == 6 and sm21.data.pilot_paid == 6 and sm21.data.trophies == 67 and sm21.data.unlocked_stage == 23 and sm21.data.prologue_seen and sm21.data.stage_stars == stars21 and sm21.data.titan_stars == titan21 and sm21.data.base_tasks_mask == 32767 and sm21.data.free_chests == 3 and sm21.data.gold_chests == 2 and sm21.data.claimed_star_chests == 9 and sm21.data.claimed_trophy_rewards == 42 and sm21.data.rescued_mask == 1023 and sm21.data.inventory == inventory and sm21.data.equipped == [0, 1, -1, 2] and sm21.data.active_companion == 7 and sm21.data.talents == [3, 3, 2, 2, 1, 1] and sm21.data.unlocked_skins == 511 and sm21.data.active_skin == 7 and sm21.data.medals_mask == 4095 and sm21.data.settings == migrated_settings and sm21.data.stats == stats26 and sm21.data.tutorial_done and sm21.data.welcome_gift_done
	check(keep21, "v2.1.0 migration keeps wallet, stars, base tasks, trophies, gear, companion, skins, medals and settings without new payouts and sets tutorial/gift flags")
	var again21 := SaveManager.new(folder21)
	again21.restore()
	check(not sm21.failed and not again21.failed and again21.data == sm21.data and again21.data.coins == 3456 and again21.data.xp == 1090 and again21.data.free_chests == 3 and again21.data.gold_chests == 2 and again21.data.claimed_star_chests == 9 and again21.data.claimed_trophy_rewards == 42 and (int(again21.data.seasons_seen_mask) & 31) == 31 and int(again21.data.base_tasks_mask) == 32767, "second v2.3.0 load of migrated v2.1.0 profile is clean and pays nothing again")
	var menu21: Node2D = load("res://menu.tscn").instantiate()
	menu21.save = SaveManager.new(folder21)
	root.add_child(menu21)
	await process_frame
	menu21.press(menu21.CAMPAIGN.get_center())
	var map21: bool = menu21.screen == menu21.Screen.MAP and not menu21.save.failed
	menu21.press(menu21.region(2).get_center())
	check(map21 and menu21.screen == menu21.Screen.STAGES and menu21.sector == 2 and (int(menu21.save.data.seasons_seen_mask) & (1 << 2)) != 0, "cleared biome opens its stage grid directly after v2.1.0 migration")
	menu21.free()

	var folder22 := "user://apk_migration22"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old22: String = ProjectSettings.globalize_path(folder22.path_join(name))
		if FileAccess.file_exists(old22):
			DirAccess.remove_absolute(old22)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder22))
	var raw22: Dictionary = raw21.duplicate(true)
	raw22["coins"] = 4567
	raw22["base_tasks_mask"] = 16382
	raw22["seasons_seen_mask"] = 31
	var path22: String = ProjectSettings.globalize_path(folder22.path_join("save_v2.json"))
	write_text(path22, JSON.stringify(raw22))
	var sm22 := SaveManager.new(folder22)
	sm22.restore()
	var keep22: bool = not sm22.failed and sm22.data.coins == 4567 and sm22.data.xp == 1090 and sm22.data.pilot_level == 6 and sm22.data.pilot_paid == 6 and sm22.data.stage_stars == stars21 and sm22.data.titan_stars == titan21 and sm22.data.base_tasks_mask == 16382 and sm22.data.seasons_seen_mask == 31 and sm22.data.free_chests == 3 and sm22.data.gold_chests == 2 and sm22.data.claimed_star_chests == 9 and sm22.data.claimed_trophy_rewards == 42 and sm22.data.medals_mask == 4095 and sm22.data.rescued_mask == 1023 and sm22.data.inventory == inventory and sm22.data.equipped == [0, 1, -1, 2] and sm22.data.active_companion == 7 and sm22.data.talents == [3, 3, 2, 2, 1, 1] and sm22.data.unlocked_skins == 511 and sm22.data.active_skin == 7 and sm22.data.settings == migrated_settings and sm22.data.stats == stats26 and sm22.data.tutorial_done and sm22.data.welcome_gift_done
	check(keep22, "v2.2.0 profile opens in v2.3.0 with stars, titan stars, wallet, partial base tasks, gear, skins and settings, without payouts")
	var again22 := SaveManager.new(folder22)
	again22.restore()
	check(not sm22.failed and not again22.failed and again22.data == sm22.data and again22.data.coins == 4567 and again22.data.base_tasks_mask == 16382 and int(again22.read(path22).base_tasks_mask) == 16382, "second v2.3.0 load of v2.2.0 profile is clean and pays nothing again")

	var folder221 := "user://apk_migration221"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old221: String = ProjectSettings.globalize_path(folder221.path_join(name))
		if FileAccess.file_exists(old221):
			DirAccess.remove_absolute(old221)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder221))
	var raw221: Dictionary = raw22.duplicate(true)
	raw221["coins"] = 5678
	raw221["base_tasks_mask"] = 32767
	raw221["seasons_seen_mask"] = 31
	raw221.erase("tutorial_done")
	raw221.erase("welcome_gift_done")
	var path221: String = ProjectSettings.globalize_path(folder221.path_join("save_v2.json"))
	write_text(path221, JSON.stringify(raw221))
	var sm221 := SaveManager.new(folder221)
	sm221.restore()
	check(not sm221.failed and sm221.data.coins == 5678 and sm221.data.free_chests == 3 and sm221.data.gold_chests == 2 and sm221.data.stage_stars == stars21 and sm221.data.titan_stars == titan21 and sm221.data.base_tasks_mask == 32767 and sm221.data.seasons_seen_mask == 31 and sm221.data.tutorial_done and sm221.data.welcome_gift_done, "v2.2.1 profile migrates to v2.3.0 keeping wallet, stars, keys and tasks, with tutorial/gift flags and no payout")
	var again221 := SaveManager.new(folder221)
	again221.restore()
	check(not again221.failed and again221.data == sm221.data, "second v2.3.0 load of migrated v2.2.1 profile is clean")
	var menu221: Node2D = load("res://menu.tscn").instantiate()
	menu221.save = SaveManager.new(folder221)
	root.add_child(menu221)
	await process_frame
	var home221: bool = menu221.screen == menu221.Screen.HOME and menu221.save.data.prologue_seen and not menu221.save.failed
	menu221.play(0)
	var tutorial_off: bool = menu221.arena != null and not menu221.arena.tutorial_enabled
	check(home221 and tutorial_off and menu221.base_hub.leonid_visible() and menu221.base_hub.phrase_pool_size() == 20, "v2.2.1 migrated profile opens Home without replaying the prologue, skips the tutorial on 1-1 and unlocks the full Base pool")
	menu221.home()
	menu221.free()

	var folder230 := "user://apk_migration230"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old230: String = ProjectSettings.globalize_path(folder230.path_join(name))
		if FileAccess.file_exists(old230):
			DirAccess.remove_absolute(old230)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder230))
	var raw230: Dictionary = raw221.duplicate(true)
	raw230["coins"] = 6789
	raw230["prologue_seen"] = true
	raw230["tutorial_done"] = true
	raw230["welcome_gift_done"] = true
	var path230: String = ProjectSettings.globalize_path(folder230.path_join("save_v2.json"))
	write_text(path230, JSON.stringify(raw230))
	var sm230 := SaveManager.new(folder230)
	sm230.restore()
	check(not sm230.failed and sm230.data.coins == 6789 and sm230.data.stage_stars == stars21 and sm230.data.titan_stars == titan21 and sm230.data.base_tasks_mask == 32767 and sm230.data.seasons_seen_mask == 31 and sm230.data.prologue_seen and sm230.data.tutorial_done and sm230.data.welcome_gift_done and sm230.data.free_chests == 3 and sm230.data.gold_chests == 2, "v2.3.0 profile migrates to v2.3.1 keeping wallet, stars, keys, tasks and prologue/tutorial flags without payout")
	var again230 := SaveManager.new(folder230)
	again230.restore()
	check(not again230.failed and again230.data == sm230.data, "second v2.3.1 load of migrated v2.3.0 profile is clean")

	var folder231 := "user://apk_migration231"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old231: String = ProjectSettings.globalize_path(folder231.path_join(name))
		if FileAccess.file_exists(old231):
			DirAccess.remove_absolute(old231)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder231))
	var raw231: Dictionary = raw230.duplicate(true)
	raw231["coins"] = 7890
	raw231["trophies"] = 123
	raw231["free_chests"] = 2
	raw231["gold_chests"] = 1
	raw231["prologue_seen"] = true
	raw231["tutorial_done"] = true
	raw231["welcome_gift_done"] = true
	raw231["seasons_seen_mask"] = 31
	var path231: String = ProjectSettings.globalize_path(folder231.path_join("save_v2.json"))
	write_text(path231, JSON.stringify(raw231))
	var sm231 := SaveManager.new(folder231)
	sm231.restore()
	var keep231: bool = not sm231.failed and sm231.data.coins == 7890 and sm231.data.trophies == 123 and sm231.data.stage_stars == stars21 and sm231.data.titan_stars == titan21 and sm231.data.seasons_seen_mask == 31 and sm231.data.free_chests == 2 and sm231.data.gold_chests == 1 and sm231.data.inventory == inventory and sm231.data.settings == migrated_settings and sm231.data.stats == stats26 and sm231.data.prologue_seen and sm231.data.tutorial_done and sm231.data.welcome_gift_done
	check(keep231, "v2.3.1 profile opens in v2.4.0 with wallet, stars, keys, gear, settings and prologue/tutorial flags unchanged")
	var menu231: Node2D = load("res://menu.tscn").instantiate()
	menu231.save = SaveManager.new(folder231)
	root.add_child(menu231)
	await process_frame
	check(menu231.screen == menu231.Screen.HOME and not menu231.save.failed and menu231.ALBUM_SCRIPT.unlocked_count(menu231.save.data) == 10, "v2.3.1 migrated profile opens v2.4.0 Home without prologue and unlocks all ten Album cards")
	menu231.free()

	var folder240 := "user://apk_migration240"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old240: String = ProjectSettings.globalize_path(folder240.path_join(name))
		if FileAccess.file_exists(old240):
			DirAccess.remove_absolute(old240)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder240))
	var raw240: Dictionary = raw231.duplicate(true)
	raw240["coins"] = 8901
	raw240["trophies"] = 234
	raw240["free_chests"] = 3
	raw240["gold_chests"] = 2
	var path240: String = ProjectSettings.globalize_path(folder240.path_join("save_v2.json"))
	write_text(path240, JSON.stringify(raw240))
	var sm240 := SaveManager.new(folder240)
	sm240.restore()
	var keep240: bool = not sm240.failed and sm240.data.coins == 8901 and sm240.data.trophies == 234 and sm240.data.stage_stars == stars21 and sm240.data.titan_stars == titan21 and sm240.data.seasons_seen_mask == 31 and sm240.data.free_chests == 3 and sm240.data.gold_chests == 2 and sm240.data.inventory == inventory and sm240.data.settings == migrated_settings and sm240.data.stats == stats26 and sm240.data.prologue_seen and sm240.data.tutorial_done and sm240.data.welcome_gift_done
	check(keep240, "v2.4.0 profile opens in v2.4.3 with wallet, stars, keys, gear, settings and prologue/tutorial flags unchanged")
	var again240 := SaveManager.new(folder240)
	again240.restore()
	check(not again240.failed and again240.data == sm240.data and again240.data.coins == 8901, "second v2.4.3 load of migrated v2.4.0 profile is clean without payouts")
	var menu240: Node2D = load("res://menu.tscn").instantiate()
	menu240.save = SaveManager.new(folder240)
	root.add_child(menu240)
	await process_frame
	check(menu240.screen == menu240.Screen.HOME and not menu240.save.failed and menu240.music.current == MusicRack.Track.HUB and menu240.music.voices.size() == 15 and menu240.ALBUM_SCRIPT.unlocked_count(menu240.save.data) == 10, "v2.4.0 migrated profile opens v2.4.3 Home on the HUB theme with 15 tracks and ten Album cards")
	menu240.free()

	var folder241 := "user://apk_migration241"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old241: String = ProjectSettings.globalize_path(folder241.path_join(name))
		if FileAccess.file_exists(old241):
			DirAccess.remove_absolute(old241)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder241))
	var raw241: Dictionary = raw240.duplicate(true)
	raw241["coins"] = 9012
	raw241["trophies"] = 345
	raw241["free_chests"] = 4
	raw241["gold_chests"] = 3
	var path241: String = ProjectSettings.globalize_path(folder241.path_join("save_v2.json"))
	write_text(path241, JSON.stringify(raw241))
	var sm241 := SaveManager.new(folder241)
	sm241.restore()
	var keep241: bool = not sm241.failed and sm241.data.coins == 9012 and sm241.data.trophies == 345 and sm241.data.stage_stars == stars21 and sm241.data.titan_stars == titan21 and sm241.data.seasons_seen_mask == 31 and sm241.data.free_chests == 4 and sm241.data.gold_chests == 3 and sm241.data.inventory == inventory and sm241.data.settings == migrated_settings and sm241.data.stats == stats26 and sm241.data.prologue_seen and sm241.data.tutorial_done and sm241.data.welcome_gift_done
	check(keep241, "v2.4.1 profile opens in v2.4.3 with wallet, stars, keys, gear, settings and prologue/tutorial flags unchanged")
	var again241 := SaveManager.new(folder241)
	again241.restore()
	check(not again241.failed and again241.data == sm241.data and again241.data.coins == 9012, "second v2.4.3 load of migrated v2.4.1 profile is clean without payouts")
	var menu241: Node2D = load("res://menu.tscn").instantiate()
	menu241.save = SaveManager.new(folder241)
	root.add_child(menu241)
	await process_frame
	check(menu241.screen == menu241.Screen.HOME and not menu241.save.failed and menu241.music.current == MusicRack.Track.HUB and menu241.music.voices.size() == 15 and menu241.music.loaded_count() == 1 and menu241.arena_scene == null and menu241.ALBUM_SCRIPT.unlocked_count(menu241.save.data) == 10 and menu241.donate_url == "https://mamazanuda.ru/dino-snake/", "v2.4.1 migrated profile opens v2.4.3 Home on the HUB theme with 15 lazy tracks and the live donate page")
	menu241.free()

	var folder242 := "user://apk_migration242"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old242: String = ProjectSettings.globalize_path(folder242.path_join(name))
		if FileAccess.file_exists(old242):
			DirAccess.remove_absolute(old242)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder242))
	var raw242: Dictionary = raw241.duplicate(true)
	raw242["coins"] = 10123
	raw242["trophies"] = 456
	raw242["free_chests"] = 5
	raw242["gold_chests"] = 4
	var path242: String = ProjectSettings.globalize_path(folder242.path_join("save_v2.json"))
	write_text(path242, JSON.stringify(raw242))
	var sm242 := SaveManager.new(folder242)
	sm242.restore()
	var keep242: bool = not sm242.failed and sm242.data.coins == 10123 and sm242.data.trophies == 456 and sm242.data.stage_stars == stars21 and sm242.data.titan_stars == titan21 and sm242.data.seasons_seen_mask == 31 and sm242.data.free_chests == 5 and sm242.data.gold_chests == 4 and sm242.data.inventory == inventory and sm242.data.settings == migrated_settings and sm242.data.stats == stats26 and sm242.data.prologue_seen and sm242.data.tutorial_done and sm242.data.welcome_gift_done and sm242.data.medals_mask == 4095 and sm242.data.rescued_mask == 1023
	check(keep242, "v2.4.2 profile opens in v2.4.3 with wallet, stars, keys, gear, companion, settings and prologue/tutorial flags unchanged")
	var again242 := SaveManager.new(folder242)
	again242.restore()
	check(not again242.failed and again242.data == sm242.data and again242.data.coins == 10123, "second v2.4.3 load of migrated v2.4.2 profile is clean without payouts")
	var menu242: Node2D = load("res://menu.tscn").instantiate()
	menu242.save = SaveManager.new(folder242)
	root.add_child(menu242)
	await process_frame
	var channel242: String = str(ProjectSettings.get_setting("release/store_channel", "github"))
	check(menu242.screen == menu242.Screen.HOME and not menu242.save.failed and menu242.music.current == MusicRack.Track.HUB and menu242.music.voices.size() == 15 and menu242.music.loaded_count() == 1 and menu242.arena_scene == null and menu242.ALBUM_SCRIPT.unlocked_count(menu242.save.data) == 10 and menu242.updater.CODE == 21 and menu242.updater.VERSION == "2.6.0" and menu242.updater.store_channel == channel242 and menu242.donate_url == "https://mamazanuda.ru/dino-snake/", "v2.4.2 migrated profile opens v2.4.3 Home on the HUB theme with 15 lazy tracks, the compiled store channel and the live donate page")
	menu242.free()

	# Synthetic v2.4.3 save: no language field yet, all old settings/progress must survive.
	var folder243 := "user://apk_migration243"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old243: String = ProjectSettings.globalize_path(folder243.path_join(name))
		if FileAccess.file_exists(old243):
			DirAccess.remove_absolute(old243)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder243))
	var raw243: Dictionary = raw242.duplicate(true)
	raw243["coins"] = 11234
	raw243["trophies"] = 567
	raw243["free_chests"] = 6
	raw243["gold_chests"] = 5
	raw243.settings.erase("language")
	var path243: String = ProjectSettings.globalize_path(folder243.path_join("save_v2.json"))
	write_text(path243, JSON.stringify(raw243))
	var before243: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path243))
	var sm243 := SaveManager.new(folder243)
	sm243.restore()
	var disk243: Dictionary = sm243.read(path243)
	var keep243: bool = not sm243.failed and sm243.data.coins == 11234 and sm243.data.trophies == 567 and sm243.data.stage_stars == stars21 and sm243.data.titan_stars == titan21 and sm243.data.seasons_seen_mask == 31 and sm243.data.free_chests == 6 and sm243.data.gold_chests == 5 and sm243.data.inventory == inventory and sm243.data.equipped == [0, 1, -1, 2] and sm243.data.active_companion == 7 and sm243.data.talents == [3, 3, 2, 2, 1, 1] and sm243.data.unlocked_skins == 511 and sm243.data.active_skin == 7 and sm243.data.settings == migrated_settings and sm243.data.stats == stats26 and sm243.data.prologue_seen and sm243.data.tutorial_done and sm243.data.welcome_gift_done and sm243.data.medals_mask == 4095 and sm243.data.rescued_mask == 1023 and not before243.settings.has("language")
	check(keep243 and disk243.settings.language == "auto", "v2.4.3 profile without language migrates to v2.6.0: language=auto resaved to disk, all wallet, stars, keys, gear, equipped, skin, settings, medal, rescue and stats preserved")
	var again243 := SaveManager.new(folder243)
	again243.restore()
	check(not again243.failed and again243.data == sm243.data and again243.data.coins == 11234 and again243.data.settings.language == "auto", "second v2.6.0 load of migrated v2.4.3 profile is clean, keeps language=auto and pays nothing again")
	check(again243.read(path243).settings.language=="auto" and again243.valid(again243.read(path243)), "v2.6.0 migrated v2.4.3 disk save validates with persisted language mode")
	var menu243: Node2D = load("res://menu.tscn").instantiate()
	menu243.save = SaveManager.new(folder243)
	root.add_child(menu243)
	await process_frame
	var channel243: String = str(ProjectSettings.get_setting("release/store_channel", "github"))
	var old_menu243_ok: bool = menu243.screen == menu243.Screen.HOME and not menu243.save.failed and menu243.music.current == MusicRack.Track.HUB and menu243.music.loaded_count() == 1 and menu243.ALBUM_SCRIPT.unlocked_count(menu243.save.data) == 10 and menu243.updater.CODE == 21 and menu243.updater.VERSION == "2.6.0" and menu243.updater.store_channel == channel243 and menu243.donate_url == "https://mamazanuda.ru/dino-snake/" and Loc.mode == "auto" and Loc.active_lang == "ru" and not Loc.has_cyrillic(Loc.t("НАСТРОЙКИ")) == false
	# Explicit English selection on the migrated profile must update its disk mode.
	menu243.show_screen(menu243.Screen.SETTINGS)
	menu243.settings.press(menu243.settings.toggle(5).get_center())
	menu243.settings.press(menu243.settings.toggle(5).get_center())
	await process_frame
	old_menu243_ok = old_menu243_ok and Loc.active_lang == "en" and menu243.save.data.settings.language == "en" and SaveManager.new(folder243).read(path243).settings.language == "en" and not Loc.has_cyrillic(" ".join(menu243.base_hub.phrase_lines[0]))
	check(old_menu243_ok, "v2.4.3 profile opens v2.6.0 Home on auto→ru under ru locale, retains wallet/gear and can select English which persists to disk and rebuilds BaseHub")
	menu243.free()

	# Synthetic v2.5.0 save: language is already stored, Arena tournament counters do not exist yet.
	var folder250 := "user://apk_migration250"
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old250: String = ProjectSettings.globalize_path(folder250.path_join(name))
		if FileAccess.file_exists(old250):
			DirAccess.remove_absolute(old250)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder250))
	var raw250: Dictionary = raw243.duplicate(true)
	raw250["coins"] = 12345
	raw250["trophies"] = 678
	raw250["free_chests"] = 7
	raw250["gold_chests"] = 6
	raw250["settings"]["language"] = "en"
	var migrated_settings250: Dictionary = migrated_settings.duplicate(true)
	migrated_settings250["language"] = "en"
	var path250: String = ProjectSettings.globalize_path(folder250.path_join("save_v2.json"))
	write_text(path250, JSON.stringify(raw250))
	var before250: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path250))
	var sm250 := SaveManager.new(folder250)
	sm250.restore()
	var disk250: Dictionary = sm250.read(path250)
	var keep250: bool = not sm250.failed and sm250.data.coins == 12345 and sm250.data.trophies == 678 and sm250.data.stage_stars == stars21 and sm250.data.titan_stars == titan21 and sm250.data.seasons_seen_mask == 31 and sm250.data.free_chests == 7 and sm250.data.gold_chests == 6 and sm250.data.inventory == inventory and sm250.data.equipped == [0, 1, -1, 2] and sm250.data.active_companion == 7 and sm250.data.talents == [3, 3, 2, 2, 1, 1] and sm250.data.unlocked_skins == 511 and sm250.data.active_skin == 7 and sm250.data.settings == migrated_settings250 and sm250.data.stats == stats26 and sm250.data.prologue_seen and sm250.data.tutorial_done and sm250.data.welcome_gift_done and sm250.data.medals_mask == 4095 and sm250.data.rescued_mask == 1023 and sm250.data.base_tasks_mask == 32767
	var added250: bool = not before250.stats.has("arena_wins") and not before250.stats.has("arena_streak") and int(sm250.data.stats.arena_wins) == 0 and int(sm250.data.stats.arena_streak) == 0
	check(keep250 and added250, "v2.5.0 profile migrates to v2.6.0 keeping language=en plus all wallet, stars, keys, gear, equipped, companion, talents, skins, settings, medals, rescues, base tasks, flags and stats; stats gains arena_wins=0 and arena_streak=0")
	var disk250_ok: bool = int(disk250.get("stats", {}).get("arena_wins", -1)) == 0 and int(disk250.stats.get("arena_streak", -1)) == 0 and disk250.stats.has("arena_wins") and disk250.stats.has("arena_streak")
	disk250_ok = disk250_ok and sm250.valid(disk250) and str(disk250.settings.get("language", "")) == "en" and int(disk250.get("coins", -1)) == 12345 and disk250.get("stage_stars", []).size() == 30 and int(disk250.trophies) == 678 and int(disk250.free_chests) == 7 and int(disk250.gold_chests) == 6
	check(disk250_ok, "v2.6.0 migration rewrites the v2.5.0 save on disk with arena_wins/arena_streak zero and keeps language=en and all progress valid")
	var again250 := SaveManager.new(folder250)
	again250.restore()
	check(not again250.failed and again250.data == sm250.data and again250.data.coins == 12345 and again250.data.trophies == 678 and int(again250.data.stats.arena_wins) == 0 and int(again250.data.stats.arena_streak) == 0, "second v2.6.0 load of the migrated v2.5.0 profile is clean, idempotent and pays nothing again")
	var menu250: Node2D = load("res://menu.tscn").instantiate()
	menu250.save = SaveManager.new(folder250)
	root.add_child(menu250)
	await process_frame
	var channel250: String = str(ProjectSettings.get_setting("release/store_channel", "github"))
	var menu250_ok: bool = menu250.screen == menu250.Screen.HOME and not menu250.save.failed and menu250.music.current == MusicRack.Track.HUB and menu250.music.loaded_count() == 1 and menu250.arena_scene == null and menu250.updater.CODE == 21 and menu250.updater.VERSION == "2.6.0" and menu250.updater.store_channel == channel250 and menu250.donate_url == "https://mamazanuda.ru/dino-snake/" and menu250.updater.calls == 0 and Loc.active_lang == "en" and menu250.save.data.settings.language == "en" and int(menu250.save.data.stats.arena_wins) == 0 and int(menu250.save.data.stats.arena_streak) == 0
	check(menu250_ok, "v2.5.0 profile opens v2.6.0 Home with saved English language, compiled v2.6.0/21 updater, zero update calls in headless, live donate URL and zeroed Arena counters")
	menu250.home()
	menu250.free()
	Loc.locale_override = "ru"
	Loc.apply("ru")

	for name: String in ["save_v2.json", "save_v2.json.bak", "save_v1.json"]:
		var old: String = ProjectSettings.globalize_path(folder.path_join(name))
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old20: String = ProjectSettings.globalize_path(folder20.path_join(name))
		if FileAccess.file_exists(old20):
			DirAccess.remove_absolute(old20)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder20))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old21: String = ProjectSettings.globalize_path(folder21.path_join(name))
		if FileAccess.file_exists(old21):
			DirAccess.remove_absolute(old21)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder21))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old22: String = ProjectSettings.globalize_path(folder22.path_join(name))
		if FileAccess.file_exists(old22):
			DirAccess.remove_absolute(old22)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder22))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old221: String = ProjectSettings.globalize_path(folder221.path_join(name))
		if FileAccess.file_exists(old221):
			DirAccess.remove_absolute(old221)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder221))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old230: String = ProjectSettings.globalize_path(folder230.path_join(name))
		if FileAccess.file_exists(old230):
			DirAccess.remove_absolute(old230)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder230))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old231: String = ProjectSettings.globalize_path(folder231.path_join(name))
		if FileAccess.file_exists(old231):
			DirAccess.remove_absolute(old231)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder231))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old240: String = ProjectSettings.globalize_path(folder240.path_join(name))
		if FileAccess.file_exists(old240):
			DirAccess.remove_absolute(old240)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder240))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old241: String = ProjectSettings.globalize_path(folder241.path_join(name))
		if FileAccess.file_exists(old241):
			DirAccess.remove_absolute(old241)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder241))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old242: String = ProjectSettings.globalize_path(folder242.path_join(name))
		if FileAccess.file_exists(old242):
			DirAccess.remove_absolute(old242)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder242))
	for name: String in ["save_v2.json", "save_v2.json.bak", "save_v1.json"]:
		var old243: String = ProjectSettings.globalize_path(folder243.path_join(name))
		if FileAccess.file_exists(old243):
			DirAccess.remove_absolute(old243)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder243))
	for name: String in ["save_v2.json", "save_v2.json.bak"]:
		var old250c: String = ProjectSettings.globalize_path(folder250.path_join(name))
		if FileAccess.file_exists(old250c):
			DirAccess.remove_absolute(old250c)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder250))
	print("RESULT passed=", passed, " failed=", failed, " expected=", EXPECTED)
	quit(0 if failed == 0 and passed == EXPECTED else 1)
