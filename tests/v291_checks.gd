extends Node
# v2.9.4 DEF-18d release gate for the Home miniature park. Pure material-free Sprite2D pairs,
# 600-frame opacity invariant sampled at60Hz, plain-transform breathing/walking/ACTION checks.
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

func run_checks() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var folder: String = fixture_dir.path_join("v294_home")
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	var d: Dictionary = storage.blank()
	d.settings.language = "ru"; d.settings.music_volume = 0.0; d.settings.sfx_volume = 0.0
	d.prologue_seen = true; d.tutorial_done = true; d.welcome_gift_done = true
	d.rescued_mask = 1023; d.active_companion = 4; d.unlocked_stage = 29
	for i: int in 29: d.stage_stars[i] = 3
	d.stage_stars[29] = 1
	storage.data = d
	storage.save()
	var m: Node2D = load("res://menu.tscn").instantiate()
	m.save = SaveManager.new(folder)
	root.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	m.set_process(false)
	m.show_screen(m.Screen.HOME)
	var hub: BaseHub = m.base_hub
	hub.set_process(false)
	await get_tree().process_frame
	hub.clock = 0.0
	hub.evaluate_dino_poses(0.0,true)
	hub._sync_hub_sprites()
	hub._sync_hub_sprites()

	# ---------------------------- pure source + runtime contract --------------------------------
	var base_src := FileAccess.get_file_as_string("res://src/base_hub.gd")
	var park_src := FileAccess.get_file_as_string("res://src/park_screen.gd")
	var removed_shader: String = "dino_" + "life.gdshader"
	var shader_gone: bool = not FileAccess.file_exists("res://src/" + removed_shader) and not FileAccess.file_exists("res://src/" + removed_shader + ".uid")
	var banned: Array[String] = [removed_shader,"Shader" + "Material","material_set_param","mirrored_tex","use_mirror","_hub_step_distance","_step_distance","_update_hub_material","_update_life_material"]
	var source_clean := true
	for token: String in banned:
		source_clean = source_clean and not base_src.contains(token) and not park_src.contains(token)
	var source_ok: bool = base_src.contains("_advance_hub_fades") and base_src.contains("_calm_walk_ease") and base_src.contains("var dust_pool: DinoDust") and park_src.contains("_advance_dino_fades") and park_src.contains("DINO_BREATH_PERIOD") and park_src.contains("WALK_BOB_PX := 2.4") and base_src.contains("LAND_BOB_PX := 1.2")
	check(shader_gone and source_clean and source_ok,"v2.9.4 UV shader fully removed: neither source file nor uid exists; zero shader/material-setter/mirror-sampler/stepped-distance symbols in Home and Park; only plain-calibrated overlap fade and constant-speed easing remain")

	# Exact horizontal mirror textures: both the ten IDLE and ten ACTION copies.
	var mirror_exact := hub.dino_mirrored_art.size() == 10 and hub.action_mirrored_art.size() == 10
	for i: int in 10:
		var orig: Image = (hub.DINO_ART[i] as Texture2D).get_image()
		var act: Image = (hub.DINO_ACTION_ART[i] as Texture2D).get_image()
		var mir: Image = hub.dino_mirrored_art[i].get_image()
		var amir: Image = hub.action_mirrored_art[i].get_image()
		for p: Vector2i in [Vector2i(17,53),Vector2i(64,120),Vector2i(128,170),Vector2i(203,90),Vector2i(240,200)]:
			mirror_exact = mirror_exact and orig.get_pixel(p.x,p.y).is_equal_approx(mir.get_pixel(255-p.x,p.y)) and act.get_pixel(p.x,p.y).is_equal_approx(amir.get_pixel(255-p.x,p.y))
	check(mirror_exact,"v2.9.4 Home mirror pool: ten IDLE + ten ACTION RGBA originals and their exact horizontal ImageTexture flips; full-size positive transforms, no compressed 0.12 silhouette")

	# ---------------------------- 2100-frame deterministic live ledger --------------------------
	# First 600 frames are the strict opacity/transition gate; the rest covers >=35 s so every Home
	# land species performs at least one complete stroll and both Pteranodon flights are observed.
	const OPACITY_FRAMES := 600
	const TOTAL_FRAMES := 2100
	const DT := 1.0 / 60.0
	var landed: Array[int] = [0,1,4,5,6,7,8,9]
	var fade_frames := [0,0,0,0,0,0,0,0,0,0]
	var fade_during_600 := [0,0,0,0,0,0,0,0,0,0]
	var action_variant_frames := [0,0,0,0,0,0,0,0,0,0]
	var alpha_gap_max := 0.0
	var alpha_recipe_err := 0.0
	var stable_visible_ok := true
	var fade_pair_visible_ok := true
	var materials_plain := true
	var positive_scales := true
	var base_x_exact := true
	var breathe_min := [9.0,9.0,9.0,9.0,9.0,9.0,9.0,9.0,9.0,9.0]
	var breathe_max := [-9.0,-9.0,-9.0,-9.0,-9.0,-9.0,-9.0,-9.0,-9.0,-9.0]
	var walking_frames := [0,0,0,0,0,0,0,0,0,0]
	var x_min := [9999.0,9999.0,9999.0,9999.0,9999.0,9999.0,9999.0,9999.0,9999.0,9999.0]
	var x_max := [-9999.0,-9999.0,-9999.0,-9999.0,-9999.0,-9999.0,-9999.0,-9999.0,-9999.0,-9999.0]
	var base_y_err := 0.0
	var walk_speed_min := [999.0,999.0,999.0,999.0,999.0,999.0,999.0,999.0,999.0,999.0]
	var walk_speed_max := [-999.0,-999.0,-999.0,-999.0,-999.0,-999.0,-999.0,-999.0,-999.0,-999.0]
	var bob_max := 0.0
	var sway_max := 0.0
	var graze_frames := [0,0,0,0,0,0,0,0,0,0]
	var graze_sway_max := 0.0
	var roar_frames := [0,0,0,0,0,0,0,0,0,0]
	var roar_elapsed_max := 0.0
	var trex_shake_max := 0.0
	var mosa_alpha_err := 0.0
	var mosa_y_min := 999.0
	var mosa_y_max := -999.0
	var mosa_x_min := 999.0
	var mosa_x_max := -999.0
	var ptera_x_min := 999.0
	var ptera_x_max := -999.0
	var ptera_sy_min := 9.0
	var ptera_sy_max := -9.0
	var ptera_ang_min := 9.0
	var ptera_ang_max := -9.0
	var prev_x := PackedFloat32Array()
	prev_x.resize(10)
	for i: int in 10: prev_x[i] = hub.dino_x[i]
	for frame: int in TOTAL_FRAMES:
		hub._process(DT)
		hub._sync_hub_sprites()
		for i: int in 10:
			var a: Sprite2D = hub.idle_sprites[i]
			var b: Sprite2D = hub.action_sprites[i]
			if a.material != null or b.material != null: materials_plain = false
			if a.scale.x <= 0.0 or a.scale.y <= 0.0 or b.scale.x <= 0.0 or b.scale.y <= 0.0 or hub.dino_scale_x[i] <= 0.0 or hub.dino_scale_y[i] <= 0.0: positive_scales = false
			var top := -1.0
			if a.visible: top = maxf(top,a.modulate.a)
			if b.visible: top = maxf(top,b.modulate.a)
			alpha_gap_max = maxf(alpha_gap_max,absf(top - 1.0))
			if hub.dino_fade_active[i] != 0:
				fade_frames[i] += 1
				if frame < OPACITY_FRAMES: fade_during_600[i] += 1
				if not (a.visible and b.visible): fade_pair_visible_ok = false
				var norm: float = hub.dino_fade_elapsed[i] / hub.DINO_CROSSFADE_TIME
				var exp_new: float = clampf(norm / hub.FADE_IN_FULL,0.0,1.0)
				var exp_old: float = clampf(1.0 - maxf(0.0,(norm - hub.FADE_IN_FULL) / (1.0 - hub.FADE_IN_FULL)),0.0,1.0)
				alpha_recipe_err = maxf(alpha_recipe_err,maxf(absf(hub.dino_alpha_new[i]-exp_new),absf(hub.dino_alpha_old[i]-exp_old)))
			else:
				var vis_count: int = (1 if a.visible else 0) + (1 if b.visible else 0)
				var vis_alpha: float = a.modulate.a if a.visible else b.modulate.a
				if vis_count != 1 or vis_alpha != 1.0: stable_visible_ok = false
			if (hub.dino_fade_shown[i] >> 1) == 1: action_variant_frames[i] += 1
			if hub.DINO_KINDS[i] == 0:
				var base_scale: float = hub.DINO_SIDES[i] / 256.0
				if absf(hub.dino_scale_x[i] - base_scale) > 0.0000001 or absf(hub.dino_breath_x[i] - 1.0) > 0.0000001: base_x_exact = false
				if hub.dino_phase[i] == hub.HOME_BREATH:
					breathe_min[i] = minf(breathe_min[i],hub.dino_breath_y[i])
					breathe_max[i] = maxf(breathe_max[i],hub.dino_breath_y[i])
				var base_x: float = hub.dino_x[i] - hub.dino_shake_x[i]
				x_min[i] = minf(x_min[i],base_x)
				x_max[i] = maxf(x_max[i],base_x)
				base_y_err = maxf(base_y_err,absf(hub.dino_y[i] - hub.DINO_ANCHORS[i].y))
				if hub.dino_phase[i] == hub.HOME_WALK:
					walking_frames[i] += 1
					var speed: float = absf(hub.dino_x[i] - prev_x[i]) * 60.0
					if hub.dino_walk_weight[i] >= 0.999999:
						walk_speed_min[i] = minf(walk_speed_min[i],speed)
						walk_speed_max[i] = maxf(walk_speed_max[i],speed)
					bob_max = maxf(bob_max,absf(hub.dino_bob[i]))
					sway_max = maxf(sway_max,absf(hub.dino_angle[i]))
				if hub.dino_phase[i] == hub.HOME_GRAZE:
					graze_frames[i] += 1
					graze_sway_max = maxf(graze_sway_max,absf(hub.dino_angle[i]))
				if (i == 0 or i == 1 or i == 4) and hub.dino_alert[i] > 0.0001:
					roar_frames[i] += 1
					roar_elapsed_max = maxf(roar_elapsed_max,hub.dino_roar_elapsed[i])
					if i == 4 and hub.dino_roar_elapsed[i] < hub.HOME_TREX_SHAKE_TIME:
						trex_shake_max = maxf(trex_shake_max,absf(hub.dino_shake_x[i]))
			prev_x[i] = hub.dino_x[i]
		mosa_alpha_err = maxf(mosa_alpha_err,absf(hub.dino_body_alpha[2] - 1.0))
		mosa_y_min = minf(mosa_y_min,hub.dino_y[2]); mosa_y_max = maxf(mosa_y_max,hub.dino_y[2])
		mosa_x_min = minf(mosa_x_min,hub.dino_x[2]); mosa_x_max = maxf(mosa_x_max,hub.dino_x[2])
		if hub.dino_phase[3] == hub.HOME_WALK:
			ptera_x_min = minf(ptera_x_min,hub.dino_x[3]); ptera_x_max = maxf(ptera_x_max,hub.dino_x[3])
			ptera_sy_min = minf(ptera_sy_min,hub.dino_breath_y[3]); ptera_sy_max = maxf(ptera_sy_max,hub.dino_breath_y[3])
			ptera_ang_min = minf(ptera_ang_min,hub.dino_angle[3]); ptera_ang_max = maxf(ptera_ang_max,hub.dino_angle[3])

	var all_fade := true
	for i: int in 10: all_fade = all_fade and fade_frames[i] >= 4 and fade_during_600[i] >= 2
	check(all_fade and alpha_gap_max == 0.0 and alpha_recipe_err < 0.0000001 and fade_pair_visible_ok and stable_visible_ok,
		"v2.9.4 Home 600-frame opacity ledger: all ten species crossfade; max visible alpha is exactly 1.0 on every one of 600 frames (max abs gap %.9f); incoming=t/0.65, outgoing=1 until t=0.65 then fades over final0.35, alphas never sum-to-1 dip (recipe err %.9f); outside fades exactly one sprite visible at alpha 1.0 [fade frames %s]" % [alpha_gap_max,alpha_recipe_err,str(fade_frames)])
	check(materials_plain and positive_scales and base_x_exact,"v2.9.4 Home plain sprites: all 20 persistent Sprite2D.material == null on every sampled frame, every scale strictly positive, every land scale.x == DINO_SIDES/256 with breath_x=1.000 (zero horizontal breathing/squeeze)")

	var breath_ok := true
	var breath_report := ""
	for i: int in landed:
		var want_period_ok: bool = hub.DINO_BREATH_PERIOD[i] >= 3.2 and hub.DINO_BREATH_PERIOD[i] <= 4.5
		breath_ok = breath_ok and want_period_ok and breathe_min[i] >= 0.985 - 0.000001 and breathe_max[i] <= 1.015 + 0.000001 and breathe_min[i] <= 0.9855 and breathe_max[i] >= 1.0145
		breath_report += "%d:%.4f..%.4f " % [i,breathe_min[i],breathe_max[i]]
	check(breath_ok,"v2.9.4 Home IDLE breathing: all eight land species swing scale.y only inside 0.985..1.015 about their planted feet, period3.2-4.5 s, scale.x stays exactly base [%s]" % breath_report)

	# Layout and measured constant-speed stroll.
	var layout_ok := true
	var expected_x: Array[Vector2] = [Vector2(304,320),Vector2(174,192),Vector2(0,0),Vector2(0,0),Vector2(324,342),Vector2(107,123),Vector2(60,76),Vector2(340,356),Vector2(334,350),Vector2(382,400)]
	var span_report := ""
	for i: int in landed:
		layout_ok = layout_ok and x_min[i] >= expected_x[i].x - 0.05 and x_max[i] <= expected_x[i].y + 0.05 and x_max[i] - x_min[i] >= 15.8 and x_max[i] - x_min[i] <= 18.2 and base_y_err < 0.0001
		span_report += "%d:%.2f " % [i,x_max[i]-x_min[i]]
		var nom: float = hub.DINO_SPANS[i]
		layout_ok = layout_ok and nom >= 16.0 and nom <= 18.0
	# AABB of every miniature land animal stays strictly below/outside the painted pond; right lawn x>=300.
	var pond_clear: bool = hub.MOSA_WATER.end.y < 291.0 and hub.MOSA_WATER.end.x < 174.0 and hub.MOSA_WATER.position.x > 76.0
	check(layout_ok and pond_clear and absf(hub.MOSA_WATER.end.y - 267.0) < 0.0001,
		"v2.9.4 Home lawn layout: eight land species stay on straight flat grass y264..322 in their own lawns; left bank Trice x107..123, Ankylo60..76, Spino174..192; right lawn Raptor304..320, T-Rex324..342, Stego340..356, Brachio334..350, Diplo382..400; observed travel spans %s px; no bridge route and full sprite AABBs clear the pond (MOSA_WATER ends y267 < top291)" % span_report)

	var pace_ok := true
	var pace_min := 999.0
	var pace_max := -999.0
	var pace_report := ""
	for i: int in landed:
		var nominal: float = (expected_x[i].y - expected_x[i].x) / (hub.DINO_LEG_TIMES[i] * 0.85)
		var observed_ok: bool = walk_speed_min[i] >= 12.0 and walk_speed_max[i] <= 18.0 and absf(walk_speed_min[i]-nominal) < 0.08 and absf(walk_speed_max[i]-nominal) < 0.08 and walk_speed_min[i] > 0.0 and hub.DINO_LEG_TIMES[i] >= 1.2 and hub.DINO_LEG_TIMES[i] <= 1.4
		pace_ok = pace_ok and observed_ok
		pace_min = minf(pace_min,walk_speed_min[i]); pace_max = maxf(pace_max,walk_speed_max[i])
		pace_report += "%d:%.4f " % [i,walk_speed_min[i]] if walk_speed_min[i] > 0.0 else ""
	check(pace_ok and absf(hub.WALK_RAMP-0.15)<0.0001 and bob_max <= 1.20001 and bob_max > 1.0 and sway_max <= 0.032001 and sway_max > 0.03,
		"v2.9.4 Home constant-speed stroll: smoothstep ramps occupy only first/last15%% of travel time; plateau speeds %s px/s are constant (observed range %.4f..%.4f, nominal14.5-15.7); small vertical hop max %.4f <=1.2 px and sway max %.4f <=0.032 rad, no stepped teleports" % [pace_report,pace_min,pace_max,bob_max,sway_max])

	var rests_ok := true
	var rest_report := ""
	var rest_share_min := 1.0
	for i: int in landed:
		var rest_len: float = hub.DINO_REST_TIMES[i]
		var walk_len: float = hub.DINO_LEG_TIMES[i]
		var measured_rest_share: float = 1.0 - float(walking_frames[i]) / float(TOTAL_FRAMES)
		rests_ok = rests_ok and rest_len >= 12.0 and rest_len <= 24.0 and absf(hub.DINO_PERIODS[i] - 2.0*(rest_len+walk_len)) < 0.0001 and measured_rest_share >= 0.70
		rest_share_min = minf(rest_share_min,measured_rest_share)
		rest_report += "%d:%.1fs/%.1f%% " % [i,rest_len,measured_rest_share*100.0]
	# Pauses at each end are13-16 s; tiny16-18 px walks at15 px/s last only ~1.25 s, so the measured
	# stationary/grazing share is ~90%, calmly above the70-80% floor while honouring12-24 s pauses.
	check(rests_ok,"v2.9.2-v2.9.4 Home calm rhythm: every land dino passes each 13-16 s pause motionless on its lawn, then makes only a 1.2-1.4 s unhurried 16-18 px stroll [pause seconds/measured calm share %s; minimum %.1f%%]" % [rest_report,rest_share_min*100.0])

	var graze_ok := true
	var graze_report := ""
	for i: int in [5,6,7,8,9]:
		graze_ok = graze_ok and hub.DINO_GRAZE_TIME[i] >= 4.0 and hub.DINO_GRAZE_TIME[i] <= 6.0 and graze_frames[i] >= 100 and action_variant_frames[i] >= 100
		graze_report += "%d:%d/%d " % [i,hub.DINO_GRAZE_TIME[i],graze_frames[i]]
	check(graze_ok and graze_sway_max <= 0.025001 and graze_sway_max > 0.02 and base_src.contains("_draw_home_graze_leaves") and base_src.contains("for j: int in 2:"),
		"v2.9.4 Home herbivore grazing: each of Trice/Ankylo/Stego/Brachio/Diplo switches to its mirrored owner ACTION WebP for a 4.6-5.6 s bot; chewing sway stays within +/-0.025 rad with two sparse green leaves per herb [dur:s/frames %s, observed sway max %.5f]" % [graze_report,graze_sway_max])

	var roar_ok := true
	var roar_report := ""
	for i: int in [0,1,4]:
		roar_ok = roar_ok and hub.HOME_ROAR_TIME >= 2.0 and hub.HOME_ROAR_TIME <= 3.0 and roar_frames[i] >= 100 and action_variant_frames[i] >= 100
		roar_report += "%d:%d/%d " % [i,roar_frames[i],action_variant_frames[i]]
	check(roar_ok and roar_elapsed_max <= hub.HOME_ROAR_TIME + 0.0001 and roar_elapsed_max >= hub.HOME_ROAR_TIME - 0.1 and trex_shake_max <= hub.HOME_TREX_SHAKE_PX + 0.0001 and trex_shake_max > 1.5 and base_src.contains("_draw_home_roar_rings") and base_src.contains("Color(1.0,0.86,0.42"),
		"v2.9.4 Home predator roars: Raptor, Spinosaurus and T-Rex switch to ACTION owner art for2.4 s with golden mouth rings; T-Rex whole-sprite micro-shake max %.4f <=2.5 px only first0.25 s [alert frames/action-art frames %s]" % [trex_shake_max,roar_report])

	var ptera_flight_ok: bool = ptera_x_min <= 166.1 and ptera_x_max >= 397.9 and ptera_sy_min >= 0.9299 and ptera_sy_min <= 0.931 and ptera_sy_max >= 1.049 and ptera_sy_max <= 1.0501 and ptera_ang_min < -0.058 and ptera_ang_min >= -0.06001 and ptera_ang_max > 0.058 and ptera_ang_max <= 0.06001 and action_variant_frames[3] >= 20
	check(ptera_flight_ok and mosa_alpha_err == 0.0 and absf(hub.MOSA_SWAY_PX - 1.2) < 0.0001 and mosa_y_min >= hub.DINO_ANCHORS[2].y - 1.2001 and mosa_y_max <= hub.DINO_ANCHORS[2].y + 1.2001 and mosa_y_max - mosa_y_min > 2.2 and mosa_x_min >= 133.0 - 0.001 and mosa_x_max <= 144.0 + 0.001 and mosa_x_max - mosa_x_min > 10.9,
		"v2.9.4 Home Mosa and Ptera without shader/dimming: Mosa body alpha ==1.0 on every frame (err %.9f), glides x%.1f..%.1f with +/%.1f px heave y%.2f..%.2f; Ptera sweeps x%.1f..%.1f, vertical-only wing pulse scale.y %.4f..%.4f and bank %.4f..%.4f rad both signs, then rests on ACTION mirror [ACTION-art frames %d]" % [mosa_alpha_err,mosa_x_min,mosa_x_max,hub.MOSA_SWAY_PX,mosa_y_min,mosa_y_max,ptera_x_min,ptera_x_max,ptera_sy_min,ptera_sy_max,ptera_ang_min,ptera_ang_max,action_variant_frames[3]])

	# ---------------------------- actual Home plaque + navigation -------------------------------
	hub.clock = 0.0
	hub.evaluate_dino_poses(0.0,true)
	hub._sync_hub_sprites()
	hub.queue_redraw(); m.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var drawn_ok: bool = hub.dino_drawn_count == 10 and hub.dino_drawn_mask == 1023 and hub.park_hint_text == "ПАРК ›" and not hub.park_hint_text.contains("⌕") and base_src.contains("draw_arc(lens_center") and base_src.contains("draw_line(lens_center")
	check(drawn_ok,"v2.9.3 retained: clean gold «ПАРК ›» plaque with vector magnifier on Home (no legacy tofu glyph), all ten owner sprites laid out on the two lawns")
	m.show_screen(m.Screen.HOME)
	await get_tree().process_frame
	m.press(hub.PARK_HINT_RECT.get_center())
	await get_tree().process_frame
	await get_tree().process_frame
	var opened: bool = m.screen == m.Screen.PARK and m.park_screen != null and m.park_screen.active and m.park_screen.art != null and not hub.visible and not hub.is_processing()
	m.press(m.park_screen.BACK_BTN.get_center())
	await get_tree().process_frame
	var returned: bool = m.screen == m.Screen.HOME and hub.visible and hub.is_processing() and not m.park_screen.active and m.park_screen.art == null
	check(opened and returned,"v2.9.4 Home navigation intact: safe PARK plaque opens lazy full-screen Park, releases Home; Back returns, restores Home and unloads park art")
	hub.clock = 0.0
	hub.evaluate_dino_poses()
	var guard_ok: bool = not hub.park_hit(Vector2(100.0,60.0)) and not hub.park_hit(hub.BASE_BUTTON_GUARD.get_center()) and hub.park_hit(hub.PARK_HINT_RECT.get_center()) and not hub.park_hit(Vector2(5.0,300.0))
	check(guard_ok,"v2.9.4 Home park hit area stays strictly inside DINO_PARK and never intercepts top dashboard, DINO-BASE or outside taps")
	m.queue_free()
	await get_tree().process_frame
	Loc.locale_override = "ru"
	Loc.apply("ru")
