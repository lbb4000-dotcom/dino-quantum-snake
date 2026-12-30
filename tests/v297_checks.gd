extends Node
# v2.9.7 Step B2 regression gate — Defect #1: the victory screen's Base-task notice must match
# the real Home "ДЕЛО #N" chip. Every case below plays a real campaign battle through
# menu.play()/arena.sim -> menu.result(true) -> save.settle() (which writes the profile to disk)
# and then compares menu.victory_task_notice() with BaseHub.next_task() after returning Home.
# The chip is not probed through private state: the test taps the same marker_rect hit target
# that paints the chip and expects the task modal for exactly the announced task id/title.
var passed := 0
var failed := 0
var fixture_dir: String
var root: Window
const TITLE_TASK_3 := "Поставить кормушку Велоцираптору"
const TITLE_TASK_4 := "Поставить татами для дзюдо Артёму"

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS ", message)
	else:
		failed += 1
		push_error("FAIL " + message)

func _profile(m: Node2D) -> Dictionary:
	var d: Dictionary = m.save.blank()
	d.prologue_seen = true
	d.tutorial_done = true
	d.welcome_gift_done = true
	d.seasons_seen_mask = 31
	# Same visible dashboard counters as the live phone screenshot: Dino-Base 6/10.
	d.rescued_mask = 0b111111
	return d

func _win_stage(m: Node2D, sector: int, step: int) -> bool:
	m.home()
	m.sector = sector
	m.stage = step
	m.played_titan = false
	m.play(sector)
	await get_tree().process_frame
	if m.arena == null:
		return false
	m.arena.set_physics_process(false)
	var sim = m.arena.sim
	sim.tick = 2000
	sim.eggs = 1
	sim.mission.lives = 3
	sim.mission.phase = Mission.Phase.WON
	m.result(true)
	await get_tree().process_frame
	return m.screen == m.Screen.VICTORY and not m.payout.is_empty()

func run_checks() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var menu_src: String = FileAccess.get_file_as_string("res://src/menu.gd")
	var hub_src: String = FileAccess.get_file_as_string("res://src/base_hub.gd")
	var dir: String = fixture_dir.path_join("v297_notice")
	DirAccess.make_dir_recursive_absolute(dir)
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(dir)
	root.add_child(m)
	await get_tree().process_frame
	m.set_process(false)
	m.updater.manifest_url = ""
	m.updater.fallback_manifest_url = ""

	# --- Case 1: first clear of 2-1 (sector index 1, step 0) on a mixed 15-star season 1.
	# 6 cleared stages, 15 stars => 3 unlocked tasks; only #1/#2 are done, so an unfinished
	# unlocked task is really waiting when 2-1 is won.
	var d: Dictionary = _profile(m)
	var mixed: Array = [3,3,3,3,2,1]
	for i: int in 6:
		d.stage_stars[i] = mixed[i]
	d.unlocked_stage = 6
	d.base_tasks_mask = 0b011
	m.save.data = d
	m.home()
	var before_a: bool = m.base_hub.unlocked_tasks() == 3 and m.base_hub.next_task() == 2 and m.save.stars() == 15 and m.save.completed_stages() == 6
	var won_a: bool = await _win_stage(m, 1, 0)
	var notice_a: int = m.victory_task_notice()
	var next_a: int = m.base_hub.next_task()
	var disk_a := SaveManager.new(dir)
	disk_a.restore()
	var disk_a_ok: bool = not disk_a.failed and int(disk_a.data.stage_stars[6]) == 3 and disk_a.base_tasks_unlocked() == 3 and disk_a.stars() == 18 and disk_a.completed_stages() == 7 and int(disk_a.data.base_tasks_mask) == 0b011
	m.home()
	var home_a: bool = m.screen == m.Screen.HOME and m.base_hub.visible and m.base_hub.next_task() == notice_a
	m.press(m.base_hub.marker_rect(notice_a).get_center())
	var tap_a: bool = m.base_hub.task_hit(m.base_hub.TASKS[notice_a].point) and m.base_task == notice_a and String(m.base_hub.TASKS[m.base_task].title) == TITLE_TASK_3
	check(before_a and won_a and disk_a_ok and notice_a == 2 and next_a == notice_a and home_a and tap_a,
		"v2.9.7 B2 task#4 sync [2-1 first clear, older unfinished task]: after real settle+saving, Victory notice=%d == BaseHub.next_task()=%d on Home; chip hit rect opens the task modal id=%d title=%s; disk stage 2-1 stars=3, total stars=%d, unlocked=%d, mask=%d [before=%s won=%s disk=%s home=%s tap=%s]" % [notice_a,next_a,m.base_task,TITLE_TASK_3,disk_a.stars(),disk_a.base_tasks_unlocked(),int(disk_a.data.base_tasks_mask),str(before_a),str(won_a),str(disk_a_ok),str(home_a),str(tap_a)])

	# --- Case 2: first clear of 2-1 by a diligent player who already finished all 3 unlocked tasks.
	# 18 stars + 3 = 21, cleared 6 + 1 = 7 => still only 3 tasks unlocked and all are done:
	# next_task() == -1, so Victory must stay silent about a new Base task.
	d = _profile(m)
	for i: int in 6:
		d.stage_stars[i] = 3
	d.unlocked_stage = 6
	d.base_tasks_mask = 0b111
	m.save.data = d
	m.home()
	var before_b: bool = m.base_hub.unlocked_tasks() == 3 and m.base_hub.next_task() == -1 and m.save.stars() == 18
	var won_b: bool = await _win_stage(m, 1, 0)
	var notice_b: int = m.victory_task_notice()
	var next_b: int = m.base_hub.next_task()
	var disk_b := SaveManager.new(dir)
	disk_b.restore()
	var disk_b_ok: bool = disk_b.base_tasks_unlocked() == 3 and disk_b.stars() == 21 and disk_b.completed_stages() == 7 and int(disk_b.data.base_tasks_mask) == 0b111
	m.home()
	var home_b: bool = m.screen == m.Screen.HOME and m.base_hub.visible and m.base_hub.next_task() == -1 and not m.base_hub.task_hit(m.base_hub.TASKS[0].point)
	check(before_b and won_b and disk_b_ok and notice_b == -1 and next_b == -1 and home_b,
		"v2.9.7 B2 task#4 sync [2-1 first clear, all unlocked tasks done]: after real settle+saving Victory notice=%d (silent) == Home next_task()=%d (no ДЕЛО chip; task_hit=false); disk stars=%d, cleared stages=%d, unlocked=%d, mask=%d — no false promise of a new task [before=%s won=%s disk=%s home=%s]" % [notice_b,next_b,disk_b.stars(),disk_b.completed_stages(),disk_b.base_tasks_unlocked(),int(disk_b.data.base_tasks_mask),str(before_b),str(won_b),str(disk_b_ok),str(home_b)])

	# --- Case 3: next real clear, 2-2 (sector 1, step 1). This is the 8th cleared stage and
	# crosses 24 stars, so the 4th task "татами" genuinely unlocks. This is also the phone
	# screenshot profile: 24/90 campaign stars, Dino-Base 6/10.
	d = _profile(m)
	for i: int in 6:
		d.stage_stars[i] = 3
	d.stage_stars[6] = 3
	d.unlocked_stage = 7
	d.base_tasks_mask = 0b111
	m.save.data = d
	m.home()
	var before_c: bool = m.base_hub.unlocked_tasks() == 3 and m.base_hub.next_task() == -1 and m.save.stars() == 21 and m.save.completed_stages() == 7
	var won_c: bool = await _win_stage(m, 1, 1)
	var notice_c: int = m.victory_task_notice()
	var next_c: int = m.base_hub.next_task()
	var disk_c := SaveManager.new(dir)
	disk_c.restore()
	var disk_c_ok: bool = not disk_c.failed and disk_c.base_tasks_unlocked() == 4 and disk_c.stars() == 24 and disk_c.completed_stages() == 8 and int(disk_c.data.stage_stars[7]) == 3 and int(disk_c.data.base_tasks_mask) == 0b111
	# The notice helper is strictly scoped to a normal campaign VICTORY: never RETRY/TITAN/welcome gift.
	var g_titan: bool = false
	var g_retry: bool = false
	var g_gift: bool = false
	if notice_c == 3:
		m.played_titan = true
		g_titan = m.victory_task_notice() == -1
		m.played_titan = false
		m.screen = m.Screen.RETRY
		g_retry = m.victory_task_notice() == -1
		m.screen = m.Screen.VICTORY
		m.payout["welcome_gift"] = true
		g_gift = m.victory_task_notice() == -1
		m.payout.erase("welcome_gift")
	m.home()
	var home_c: bool = m.screen == m.Screen.HOME and m.base_hub.visible and m.base_hub.next_task() == notice_c and m.base_hub.task_hit(m.base_hub.TASKS[3].point)
	m.press(m.base_hub.marker_rect(notice_c).get_center())
	var tap_c: bool = m.base_task == notice_c and String(m.base_hub.TASKS[m.base_task].title) == TITLE_TASK_4
	var dash_c: int = m.total_dinos()
	check(before_c and won_c and disk_c_ok and notice_c == 3 and next_c == notice_c and g_titan and g_retry and g_gift and home_c and tap_c and dash_c == 6,
		"v2.9.7 B2 task#4 sync [2-2 clear unlocks Дело #4 «%s» on the phone profile]: real settle+saving yields stars=%d/90, cleared=%d, unlocked=%d, mask(first four bits)=%d; Victory notice=%d == Home next_task()=%d; chip hit rect opens modal id=%d with that exact title; helper stays silent for TITAN/RETRY/welcome-gift [before=%s won=%s disk=%s gates=%s/%s/%s home=%s tap=%s dino_base=%d/10]" % [TITLE_TASK_4,disk_c.stars(),disk_c.completed_stages(),disk_c.base_tasks_unlocked(),int(disk_c.data.base_tasks_mask),notice_c,next_c,m.base_task,str(before_c),str(won_c),str(disk_c_ok),str(g_titan),str(g_retry),str(g_gift),str(home_c),str(tap_c),dash_c])

	# --- Case 4: replay 2-1 with the task modal open on Home but Дело #4 not yet completed.
	# next_task() still returns 3 and the Victory notice must still offer exactly it.
	var won_r1: bool = await _win_stage(m, 1, 0)
	var notice_r1: int = m.victory_task_notice()
	var next_r1: int = m.base_hub.next_task()
	var disk_r1 := SaveManager.new(dir)
	disk_r1.restore()
	var disk_r1_ok: bool = disk_r1.base_tasks_unlocked() == 4 and disk_r1.stars() == 24 and int(disk_r1.data.base_tasks_mask) == 0b111
	m.home()
	m.press(m.base_hub.marker_rect(next_r1).get_center())
	var tap_r1: bool = m.base_hub.task_hit(m.base_hub.TASKS[3].point) and m.base_task == 3 and String(m.base_hub.TASKS[m.base_task].title) == TITLE_TASK_4
	check(won_r1 and disk_r1_ok and notice_r1 == 3 and next_r1 == notice_r1 and tap_r1,
		"v2.9.7 B2 task#4 sync [replay 2-1, Дело #4 still unfinished]: Victory notice=%d == Home next_task()=%d; 24/90 stars and mask=%d unchanged on disk; chip still opens modal id=%d «%s» [won=%s disk=%s tap=%s]" % [notice_r1,next_r1,int(disk_r1.data.base_tasks_mask),m.base_task,TITLE_TASK_4,str(won_r1),str(disk_r1_ok),str(tap_r1)])

	# Complete Дело #4 through the real modal button: mask becomes 0b1111, next_task() == -1.
	m.press(m.BASE_TASK_OK.get_center())
	var done4: bool = m.base_task == -1 and int(m.save.data.base_tasks_mask) == 0b1111 and m.base_hub.completed_tasks() == 4 and m.base_hub.next_task() == -1
	# --- Case 5: replay the very same 2-1 stage after Дело #4 is completed. The stage is already
	# 3★ and all four unlocked tasks are done, so next_task() == -1 and Victory must NOT announce.
	var won_r2: bool = await _win_stage(m, 1, 0)
	var notice_r2: int = m.victory_task_notice()
	var next_r2: int = m.base_hub.next_task()
	var disk_r2 := SaveManager.new(dir)
	disk_r2.restore()
	var disk_r2_ok: bool = disk_r2.base_tasks_unlocked() == 4 and disk_r2.stars() == 24 and disk_r2.completed_stages() == 8 and int(disk_r2.data.base_tasks_mask) == 0b1111
	m.home()
	var home_r2: bool = m.screen == m.Screen.HOME and m.base_hub.next_task() == -1 and not m.base_hub.task_hit(m.base_hub.TASKS[0].point)
	check(done4 and won_r2 and disk_r2_ok and notice_r2 == -1 and next_r2 == -1 and home_r2,
		"v2.9.7 B2 task#4 sync [replay 2-1 AFTER Дело #4 completed]: completing through modal gave mask=%d next_task=%d; replay adds no stars (fresh=0), disk stars=%d cleared=%d unlocked=%d mask=%d; Victory notice=%d (silent, old boss-style promise gone) == Home next_task()=%d with no chip/task_hit [done4=%s won=%s disk=%s home=%s]" % [int(m.save.data.base_tasks_mask),m.base_hub.next_task(),disk_r2.stars(),disk_r2.completed_stages(),disk_r2.base_tasks_unlocked(),int(disk_r2.data.base_tasks_mask),notice_r2,next_r2,str(done4),str(won_r2),str(disk_r2_ok),str(home_r2)])

	# --- Case 6: boss stage 1-6 (sector 0, step 5) genuinely unlocks the 3rd task:
	# 5 cleared stages, 15 stars => 2 unlocked (mask 0b11, both done, next=-1 before);
	# after the boss: 6 cleared, 18 stars => 3 unlocked => next_task() == 2.
	d = _profile(m)
	for i: int in 6:
		d.stage_stars[i] = 3 if i < 5 else 0
	d.unlocked_stage = 5
	d.base_tasks_mask = 0b11
	m.save.data = d
	m.home()
	var before_d: bool = m.base_hub.unlocked_tasks() == 2 and m.base_hub.next_task() == -1 and m.save.stars() == 15 and m.save.completed_stages() == 5
	var won_d: bool = await _win_stage(m, 0, 5)
	var notice_d: int = m.victory_task_notice()
	var next_d: int = m.base_hub.next_task()
	var disk_d := SaveManager.new(dir)
	disk_d.restore()
	var disk_d_ok: bool = not disk_d.failed and disk_d.base_tasks_unlocked() == 3 and disk_d.stars() == 18 and disk_d.completed_stages() == 6 and int(disk_d.data.base_tasks_mask) == 0b11 and disk_d.data.rescued_mask == (0b111111 | 1)
	m.home()
	var home_d: bool = m.screen == m.Screen.HOME and m.base_hub.visible and m.base_hub.next_task() == notice_d and m.base_hub.task_hit(m.base_hub.TASKS[2].point)
	m.press(m.base_hub.marker_rect(notice_d).get_center())
	var tap_d: bool = m.base_task == notice_d and String(m.base_hub.TASKS[m.base_task].title) == TITLE_TASK_3
	check(before_d and won_d and disk_d_ok and notice_d == 2 and next_d == notice_d and home_d and tap_d,
		"v2.9.7 B2 task sync [boss 1-6 really opens Дело #3]: before unlock=%d next=%d; after real settle+saving stars=%d cleared=%d unlocked=%d; Victory notice=%d == Home next_task()=%d; chip opens modal id=%d «%s» [screen title=%s before=%s won=%s disk=%s home=%s tap=%s]" % [2,-1,disk_d.stars(),disk_d.completed_stages(),disk_d.base_tasks_unlocked(),notice_d,next_d,m.base_task,TITLE_TASK_3,m.victory_title(),str(before_d),str(won_d),str(disk_d_ok),str(home_d),str(tap_d)])

	# Complete Дело #3 through the modal, then replay the already-cleared boss 1-6.
	m.press(m.BASE_TASK_OK.get_center())
	var done3: bool = m.base_task == -1 and int(m.save.data.base_tasks_mask) == 0b111 and m.base_hub.completed_tasks() == 3 and m.base_hub.next_task() == -1
	# --- Case 7: replay of the boss stage when every unlocked task is already done.
	# No fresh stars, no new unlock: next_task() == -1 => no "новое Дело" announcement.
	var won_e: bool = await _win_stage(m, 0, 5)
	var notice_e: int = m.victory_task_notice()
	var next_e: int = m.base_hub.next_task()
	var disk_e := SaveManager.new(dir)
	disk_e.restore()
	var disk_e_ok: bool = disk_e.base_tasks_unlocked() == 3 and disk_e.stars() == 18 and disk_e.completed_stages() == 6 and int(disk_e.data.base_tasks_mask) == 0b111 and bool(m.payout.get("fresh",-1)==0)
	m.home()
	var home_e: bool = m.screen == m.Screen.HOME and m.base_hub.next_task() == -1 and not m.base_hub.task_hit(m.base_hub.TASKS[0].point)
	check(done3 and won_e and disk_e_ok and notice_e == -1 and next_e == -1 and home_e,
		"v2.9.7 B2 task sync [boss 1-6 REPLAY after all unlocked tasks completed]: mask=%d, next=%d; replay fresh=%s adds nothing, disk stars=%d cleared=%d unlocked=%d mask=%d; Victory notice=%d (silent, no false «новое Дело») == Home next_task()=%d with no chip/task_hit [done3=%s won=%s disk=%s home=%s]" % [int(m.save.data.base_tasks_mask),m.base_hub.next_task(),str(m.payout.get("fresh","?")),disk_e.stars(),disk_e.completed_stages(),disk_e.base_tasks_unlocked(),int(disk_e.data.base_tasks_mask),notice_e,next_e,str(done3),str(won_e),str(disk_e_ok),str(home_e)])

	# --- Case 8: architecture guard: one source of truth, the same next_task() that paints the Home chip.
	var wired: bool = menu_src.contains("func victory_task_notice() -> int:") and menu_src.contains("return base_hub.next_task()") and menu_src.contains("var ready_task: int = victory_task_notice()") and menu_src.contains("elif ready_task >= 0:") and menu_src.contains("if base_hub and base_hub.next_task()>=0:") and hub_src.contains("var task := next_task()") and hub_src.contains("if task>=0:") and hub_src.contains("draw_text_center(chip_lines[task]")
	check(wired,
		"v2.9.7 B2 task notice is wired to one source of truth: menu.victory_task_notice() returns base_hub.next_task(); _draw reads var ready_task = victory_task_notice() and branches on ready_task >= 0 (never on boss_win alone); victory_return_target() and base_hub._draw paint the ДЕЛО #N chip from the same next_task() [menu_wired=%s hub_chip_wired=%s]" % [str(menu_src.contains("var ready_task: int = victory_task_notice()") and menu_src.contains("elif ready_task >= 0:")),str(hub_src.contains("var task := next_task()") and hub_src.contains("draw_text_center(chip_lines[task]"))])

	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Loc.locale_override = "ru"
	Loc.apply("ru")
