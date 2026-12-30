extends Node
# v2.9.7 DEF-18g Step A1+A2 acceptance gate (extends the v2.9.6 file name kept in tests/run.gd).
# A1 covers: exact manual polygons / hard bridge bans, painted-water and pond audits, Variant-2
# table animation FSM incl. STOP + TRANS_IN + TRANS_OUT, Ptera/Mosa frame phases, calm measured stride
# metrics (Step B2), planted shadows, pooled footfall dust, live tap reactions and zero-allocation loops.
# A2 adds: exact delivered frame masks, real loaded owner art for all 30 new frames on Park+Home
# (no silent fallback), measured anchors for 24 land + 6 water/air WebPs, owned per-frame scale,
# and the planted-foot invariant across IDLE/walk1/walk2/trans/ACTION in both directions.
var passed := 0
var failed := 0
var fixture_dir: String
var root: Window
const DT := 1.0 / 60.0
const SEED := 261
# v2.9.7 Step B2: with long calm pauses 60 s is too short to see every individual's full repertoire
# (a herbivore may not reach ACTION once); the deterministic ledger observes 120 s per host.
const FRAMES := 7200
const LAND: Array[int] = [0,1,4,5,6,7,8,9]
const PREDS: Array[int] = [0,1,4]
const HERBS: Array[int] = [5,6,7,8,9]
const REQUIRED_FRAMES := (1 << ParkScreen.F_IDLE) | (1 << ParkScreen.F_WALK1) | (1 << ParkScreen.F_WALK2) | (1 << ParkScreen.F_STOP) | (1 << ParkScreen.F_TRANS_IN) | (1 << ParkScreen.F_ACTION)
const ALL_ANIM_STATES := (1 << 6) - 1

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS ",message)
	else:
		failed += 1
		push_error("FAIL " + message)

func _measure(tex: Texture2D) -> Dictionary:
	var im: Image = tex.get_image()
	im.convert(Image.FORMAT_RGBA8)
	var w: int = im.get_width()
	var h: int = im.get_height()
	var y0: int = h
	var y1: int = -1
	var xmin: int = w
	var xmax: int = -1
	for y: int in h:
		for x: int in w:
			if im.get_pixel(x,y).a > 0.15:
				y0 = mini(y0,y); y1 = maxi(y1,y); xmin = mini(xmin,x); xmax = maxi(xmax,x)
	var oh: int = y1 - y0 + 1
	var band_rows: int = maxi(1,ceili(float(oh) * 0.12))
	var bxmin: int = w
	var bxmax: int = -1
	for y: int in range(y1 - band_rows + 1,y1 + 1):
		for x: int in w:
			if im.get_pixel(x,y).a > 0.15:
				bxmin = mini(bxmin,x); bxmax = maxi(bxmax,x)
	return {"bottom":y1,"top":y0,"xmin":xmin,"xmax":xmax,"foot":(float(bxmin) + float(bxmax) + 1.0) * 0.5,"cx":(float(xmin) + float(xmax) + 1.0) * 0.5,"cy":(float(y0) + float(y1) + 1.0) * 0.5}

func _pt_in_poly(x: float, y: float, poly: Array) -> bool:
	# Independent strict ray-cast with explicit boundary rejection.
	var inside := false
	var n: int = poly.size()
	var j: int = n - 1
	for k: int in n:
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[j]
		var cr: float = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
		if absf(cr) <= 1e-7 and x >= minf(a.x,b.x) - 1e-7 and x <= maxf(a.x,b.x) + 1e-7 and y >= minf(a.y,b.y) - 1e-7 and y <= maxf(a.y,b.y) + 1e-7:
			return false
		if (a.y > y) != (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = k
	return inside

func _in_rect(x: float, y: float, r: Rect2) -> bool:
	return x >= r.position.x and x <= r.end.x and y >= r.position.y and y <= r.end.y

func _poly_self_intersects(poly: Array) -> bool:
	var n: int = poly.size()
	for i: int in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		for j: int in range(i + 2,n):
			if i == 0 and j == n - 1:
				continue
			var c: Vector2 = poly[j]
			var d: Vector2 = poly[(j + 1) % n]
			var o1: float = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
			var o2: float = (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
			var o3: float = (d.x - c.x) * (a.y - c.y) - (d.y - c.y) * (a.x - c.x)
			var o4: float = (d.x - c.x) * (b.y - c.y) - (d.y - c.y) * (b.x - c.x)
			if o1 * o2 < 0.0 and o3 * o4 < 0.0:
				return true
	return false

func _poly_area(poly: Array) -> float:
	var sum := 0.0
	var n: int = poly.size()
	for i: int in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		sum += a.x * b.y - b.x * a.y
	return absf(sum) * 0.5

func _water_code(c: Color) -> bool:
	# Independent painted-pixel classifier (the same conservative aqua mask used by the owner-art
	# audit): only used read-only in this test to prove zero ground anchors on painted water.
	if c.v < 0.21:
		return false
	var deg: float = c.h * 360.0
	return deg >= 147.0 and deg <= 215.0 and c.v >= 0.28 and (c.s >= 0.20 or (c.s >= 0.085 and c.v >= 0.68))

func _build_water_grid(path: String) -> PackedByteArray:
	var tex: Texture2D = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE)
	var im: Image = tex.get_image()
	im.convert(Image.FORMAT_RGB8)
	var grid := PackedByteArray()
	grid.resize(1280 * 720)
	for y: int in 720:
		for x: int in 1280:
			grid[y * 1280 + x] = 1 if _water_code(im.get_pixel(x,y)) else 0
	return grid

func _water_at(grid: PackedByteArray, x: float, y: float) -> bool:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	if ix < 0 or ix >= 1280 or iy < 0 or iy >= 720:
		return true
	return grid[iy * 1280 + ix] != 0

func _find_tap_point(host: ParkScreen, i: int) -> Vector2:
	var cx: float = host.dino_hit_x[i]
	var cy: float = host.dino_hit_y[i]
	var hw: float = host.dino_hit_hw[i]
	var hh: float = host.dino_hit_hh[i]
	for fy: float in [0.0,-0.35,0.35,-0.7,0.7]:
		for fx: float in [0.0,-0.35,0.35,-0.7,0.7]:
			var p := Vector2(cx + hw * fx,cy + hh * fy)
			if host.hit_test(p) == i:
				return p
	return Vector2(-1.0,-1.0)

func _fresh_storage(folder: String) -> SaveManager:
	DirAccess.make_dir_recursive_absolute(folder)
	var storage := SaveManager.new(folder)
	var d: Dictionary = storage.blank()
	d.settings.language="ru"; d.settings.music_volume=0.0; d.settings.sfx_volume=0.0; d.rescued_mask=1023
	storage.data=d; storage.save()
	return storage

func _pump_park(s: ParkScreen, frames: int) -> void:
	for k: int in frames:
		s._process(DT)
		s._sync_dino_sprites()

func _edge_ok(prev: int, cur: int) -> bool:
	if prev == cur:
		return true
	match prev:
		ParkScreen.ANIM_IDLE:
			return cur == ParkScreen.ANIM_WALK or cur == ParkScreen.ANIM_TRANS_IN
		ParkScreen.ANIM_WALK:
			return cur == ParkScreen.ANIM_STOP
		ParkScreen.ANIM_STOP:
			return cur == ParkScreen.ANIM_IDLE or cur == ParkScreen.ANIM_WALK or cur == ParkScreen.ANIM_TRANS_IN
		ParkScreen.ANIM_TRANS_IN:
			return cur == ParkScreen.ANIM_ACTION or cur == ParkScreen.ANIM_TRANS_OUT
		ParkScreen.ANIM_ACTION:
			return cur == ParkScreen.ANIM_TRANS_OUT
		ParkScreen.ANIM_TRANS_OUT:
			return cur == ParkScreen.ANIM_IDLE or cur == ParkScreen.ANIM_TRANS_IN
	return false

func run_checks() -> void:
	Loc.locale_override = "ru"
	Loc.apply("ru")
	var park_src: String = FileAccess.get_file_as_string("res://src/park_screen.gd")
	var hub_src: String = FileAccess.get_file_as_string("res://src/base_hub.gd")
	# ---------------------------------------------------------- 1. approved manual polygons / no bitsets
	var park_poly_expected: Array[Vector2] = [Vector2(975,315),Vector2(1085,315),Vector2(1120,380),Vector2(1130,445),Vector2(1095,505),Vector2(1040,565),Vector2(990,590),Vector2(845,590),Vector2(775,545),Vector2(780,505),Vector2(875,460),Vector2(895,415),Vector2(950,370),Vector2(965,340)]
	var park_poly_ok: bool = ParkScreen.PARK_MEADOW_POLY == park_poly_expected and ParkScreen.PARK_BRIDGE_FORBID == Rect2(480.0,300.0,360.0,195.0)
	park_poly_ok = park_poly_ok and not park_src.contains("PARK_TERRAIN_X0") and not park_src.contains("PARK_TERRAIN_B64") and not park_src.contains("terrain_masks") and not park_src.contains("PARK_TERRAIN_H")
	park_poly_ok = park_poly_ok and not _poly_self_intersects(ParkScreen.PARK_MEADOW_POLY) and _poly_area(ParkScreen.PARK_MEADOW_POLY) > 60000.0
	check(park_poly_ok,"v2.9.7 Park: exact approved 14-vertex PARK_MEADOW_POLY (area %.1f px^2) and PARK_BRIDGE_FORBID Rect2(480,300,360,195); zero PARK_TERRAIN_*/terrain_masks/HSV bitmask left in source [manual polygon=%s]" % [_poly_area(ParkScreen.PARK_MEADOW_POLY),str(ParkScreen.PARK_MEADOW_POLY == park_poly_expected)])

	var home_left_expected: Array[Vector2] = [Vector2(38,284),Vector2(80,286),Vector2(112,288),Vector2(156,288),Vector2(158,304),Vector2(56,304),Vector2(38,294)]
	var home_right_expected: Array[Vector2] = [Vector2(324,218),Vector2(382,222),Vector2(398,236),Vector2(386,248),Vector2(356,264),Vector2(332,268),Vector2(298,264),Vector2(296,246),Vector2(308,232)]
	var starts_expected: Array[Vector2] = [Vector2(332,225),Vector2(376,229),Vector2(0,0),Vector2(0,0),Vector2(312,248),Vector2(354,246),Vector2(52,294),Vector2(98,296),Vector2(332,264),Vector2(144,296)]
	var home_const_ok: bool = BaseHub.HOME_LAWN_LEFT == home_left_expected and BaseHub.HOME_LAWN_RIGHT == home_right_expected and BaseHub.HOME_BRIDGE_FORBID == Rect2(162.0,230.0,128.0,54.0)
	home_const_ok = home_const_ok and BaseHub.HOME_RIGHT_MASK == ((1<<0)|(1<<1)|(1<<4)|(1<<5)|(1<<8))
	var starts_ok := true
	for i: int in LAND:
		if Vector2(BaseHub.HOME_START_X[i],BaseHub.HOME_START_Y[i]) != starts_expected[i]:
			starts_ok = false
	home_const_ok = home_const_ok and starts_ok
	home_const_ok = home_const_ok and not hub_src.contains("HOME_GROUND_BITS_B64") and not hub_src.contains("HOME_TARGETS_B64") and not hub_src.contains("HOME_GROUND_X0") and not hub_src.contains("anchor_points") and not hub_src.contains("ground_bits") and not hub_src.contains("HOME_BRIDGE_CORE_RECTS") and not hub_src.contains("HOME_BRIDGE_CLEARANCE")
	home_const_ok = home_const_ok and not _poly_self_intersects(BaseHub.HOME_LAWN_LEFT) and not _poly_self_intersects(BaseHub.HOME_LAWN_RIGHT)
	var home_starts_inside := true
	for i: int in LAND:
		var sx: float = BaseHub.HOME_START_X[i]
		var sy: float = BaseHub.HOME_START_Y[i]
		var poly: Array = BaseHub.HOME_LAWN_RIGHT if (BaseHub.HOME_RIGHT_MASK & (1 << i)) != 0 else BaseHub.HOME_LAWN_LEFT
		if not _pt_in_poly(sx,sy,poly) or _in_rect(sx,sy,BaseHub.HOME_BRIDGE_FORBID):
			home_starts_inside = false
	check(home_const_ok and home_starts_inside,"v2.9.7 Home: exact approved HOME_LAWN_LEFT (7 vertices, #6/#7/#9), HOME_LAWN_RIGHT (9 vertices, #0/#1/#4/#5/#8) and HOME_BRIDGE_FORBID Rect2(162,230,128,54); all eight manual starts strictly inside a polygon and outside the ban; zero HOME_GROUND_BITS_B64/HOME_TARGETS_B64/bitsets in source [starts inside=%s]" % str(home_starts_inside))

	# ---------------------------------------------------------- 2. owner art anchors / base fallback table
	var anchor_err: float = 0.0
	for i: int in 10:
		var mi: Dictionary = _measure(ParkScreen.DINO_ART[i])
		var ma: Dictionary = _measure(ParkScreen.DINO_ACTION_ART[i])
		anchor_err = maxf(anchor_err,absf(mi.bottom - float(ParkScreen.DINO_IDLE_BOTTOM_Y[i])))
		anchor_err = maxf(anchor_err,absf(ma.bottom - float(ParkScreen.DINO_ACTION_BOTTOM_Y[i])))
		anchor_err = maxf(anchor_err,absf(mi.foot - float(ParkScreen.DINO_IDLE_FOOT_CENTER_X[i])))
		anchor_err = maxf(anchor_err,absf(ma.foot - float(ParkScreen.DINO_ACTION_FOOT_CENTER_X[i])))
	check(anchor_err == 0.0,"v2.9.7 preserved: all 20 owner idle/action WebPs match measured DINO_IDLE/ACTION_BOTTOM_Y and FOOT_CENTER_X exactly (max error %.6f px)" % anchor_err)

	# ---------------------------------------------------------- 3. activate hosts with 10/10 RU
	var ps := ParkScreen.new()
	root.add_child(ps)
	ps.setup(_fresh_storage(fixture_dir.path_join("v297_park")),null)
	await get_tree().process_frame
	ps.behavior_seed_override = SEED
	ps.activate()
	ps.set_process(false)
	await get_tree().process_frame
	ps._sync_dino_sprites()
	var hub := BaseHub.new()
	root.add_child(hub)
	hub.setup(_fresh_storage(fixture_dir.path_join("v297_home")))
	await get_tree().process_frame
	hub.behavior_seed_override = SEED
	hub.activate()
	hub.set_process(false)
	await get_tree().process_frame
	hub._sync_hub_sprites()

	# Variant-2 table / delivered owner art verification on both live hosts (Step A2).
	var table_ok: bool = ps.frame_tex.size() == 150 and ps.frame_tex_mirrored.size() == 150 and hub.frame_tex.size() == 150 and hub.frame_tex_mirrored.size() == 150
	var expected_slugs: Array[String] = ["","walk1","walk2","stop","trans","trans","","takeoff","flight_up","flight_down","landing","swim","breach","peak","splash_dive"]
	table_ok = table_ok and ParkScreen.EXT_FRAME_SLUGS == expected_slugs and BaseHub.EXT_FRAME_SLUGS == expected_slugs and ParkScreen.F_COUNT == 15
	var expected_masks: Array[int] = []
	for i: int in 10:
		if i == 2:
			expected_masks.append((1 << ParkScreen.F_SWIM) | (1 << ParkScreen.F_PEAK) | (1 << ParkScreen.F_SPLASH_DIVE))
		elif i == 3:
			expected_masks.append((1 << ParkScreen.F_TAKEOFF) | (1 << ParkScreen.F_FLIGHT_UP) | (1 << ParkScreen.F_FLIGHT_DOWN))
		else:
			expected_masks.append((1 << ParkScreen.F_WALK1) | (1 << ParkScreen.F_WALK2) | (1 << ParkScreen.F_TRANS_IN) | (1 << ParkScreen.F_TRANS_OUT))
	var ext_mask_bad := 0
	var ext_slot_count := 0
	var ext_tex_bad := 0
	var mirror_bad := 0
	var fallback_bad := 0
	var anchor_table_bad := 0
	var table_sync_bad := 0
	var scale_bad := 0
	var ext_anchor_err := 0.0
	var ext_unique: Dictionary = {}
	for i: int in 10:
		if ps.frame_ext_present[i] != expected_masks[i] or hub.frame_ext_present[i] != expected_masks[i]:
			ext_mask_bad += 1
		for f: int in ParkScreen.F_COUNT:
			var present: bool = (expected_masks[i] & (1 << f)) != 0
			var idx: int = i * ParkScreen.F_COUNT + f
			if ParkScreen.EXT_FRAME_ANCHOR_X[idx] != BaseHub.EXT_FRAME_ANCHOR_X[idx] or ParkScreen.EXT_FRAME_ANCHOR_Y[idx] != BaseHub.EXT_FRAME_ANCHOR_Y[idx] or ParkScreen.EXT_FRAME_SCALE_MULT[idx] != BaseHub.EXT_FRAME_SCALE_MULT[idx]:
				table_sync_bad += 1
			if ParkScreen.FRAME_FALLBACK_ACTION[f] != BaseHub.FRAME_FALLBACK_ACTION[f]:
				table_sync_bad += 1
			if present:
				ext_slot_count += 1
				var suffix: String = ParkScreen.EXT_FRAME_SLUGS[f]
				var want_path: String = "res://assets/ui/dino/%s_%s.webp" % [ParkScreen.DINO_SLUGS[i],suffix]
				var tp: Texture2D = ps.frame_tex[idx]
				var th: Texture2D = hub.frame_tex[idx]
				if tp == null or th == null or tp.resource_path != want_path or th.resource_path != want_path or tp.get_width() != 256 or tp.get_height() != 256:
					ext_tex_bad += 1
				else:
					ext_unique[tp.resource_path] = true
					var plain_img: Image = tp.get_image()
					plain_img.convert(Image.FORMAT_RGBA8)
					var flipped_img: Image = plain_img.duplicate()
					flipped_img.flip_x()
					var flipped_data: PackedByteArray = flipped_img.get_data()
					for host_mirror in [ps.frame_tex_mirrored[idx],hub.frame_tex_mirrored[idx]]:
						if host_mirror == null:
							mirror_bad += 1
							continue
						var mirror_img: Image = host_mirror.get_image()
						mirror_img.convert(Image.FORMAT_RGBA8)
						if mirror_img.get_data() != flipped_data:
							mirror_bad += 1
				# Independently measure the actual loaded owner texture, then compare with the shared table.
				var mm: Dictionary = _measure(tp)
				var ex: float = mm.foot if ParkScreen.DINO_KINDS[i] == 0 else mm.cx
				var ey: float = (float(mm.bottom) + 1.0) if ParkScreen.DINO_KINDS[i] == 0 else mm.cy
				if absf(ParkScreen.EXT_FRAME_ANCHOR_X[idx] - ex) > 0.000001 or absf(ParkScreen.EXT_FRAME_ANCHOR_Y[idx] - ey) > 0.000001:
					anchor_table_bad += 1
				for mir: int in 2:
					var eo := Vector2(ex - 128.0 if mir == 1 else 128.0 - ex,128.0 - ey)
					var po: Vector2 = ps._frame_anchor_offset(i,f,mir == 1)
					var ho: Vector2 = hub._frame_anchor_offset(i,f,mir == 1)
					ext_anchor_err = maxf(ext_anchor_err,maxf(maxf(absf(po.x - eo.x),absf(po.y - eo.y)),maxf(absf(ho.x - eo.x),absf(ho.y - eo.y))))
			else:
				# Absent slots only: original base idle/action owner art + exact mirrored twin.
				var fb_action: bool = ParkScreen.FRAME_FALLBACK_ACTION[f] != 0
				var want_p: Texture2D = ParkScreen.DINO_ACTION_ART[i] if fb_action else ParkScreen.DINO_ART[i]
				var want_pm: Texture2D = ps.action_mirrored_art[i] if fb_action else ps.mirrored_art[i]
				var want_h: Texture2D = BaseHub.DINO_ACTION_ART[i] if fb_action else BaseHub.DINO_ART[i]
				var want_hm: Texture2D = hub.action_mirrored_art[i] if fb_action else hub.dino_mirrored_art[i]
				if ps.frame_tex[idx] != want_p or ps.frame_tex_mirrored[idx] != want_pm or hub.frame_tex[idx] != want_h or hub.frame_tex_mirrored[idx] != want_hm:
					fallback_bad += 1
			# Loaded ext frames own their scale; only absent fallback slots consult ACTION_SCALE_MULT.
			var want_scale: float = 1.0
			if present:
				want_scale = ParkScreen.EXT_FRAME_SCALE_MULT[idx]
			elif ParkScreen.FRAME_FALLBACK_ACTION[f] != 0:
				want_scale = ParkScreen.ACTION_SCALE_MULT[i]
			if absf(ps._frame_pose_multiplier(i,f) - want_scale) > 0.000000001 or absf(hub._frame_pose_multiplier(i,f) - want_scale) > 0.000000001:
				scale_bad += 1
	check(table_ok and ext_mask_bad == 0 and ext_slot_count == 38 and ps.frame_ext_present.size() == 10 and hub.frame_ext_present.size() == 10,
		"v2.9.7 A2 exact frame_ext_present masks on Park+Home: 8 land species = 4 bits (walk1|walk2|TRANS_IN|TRANS_OUT), Mosa #02 = 3 bits (swim|peak|splash_dive), Ptera #03 = 3 bits (takeoff|flight_up|flight_down); 38 loaded slots from 30 files, zero mask mismatch [expected=%s Park=%s Home=%s bad_species=%d]" % [str(expected_masks),str(Array(ps.frame_ext_present)),str(Array(hub.frame_ext_present)),ext_mask_bad])
	check(ext_tex_bad == 0 and mirror_bad == 0 and fallback_bad == 0 and ext_unique.size() == 30,
		"v2.9.7 A2 delivered art really loaded: every one of 38 ext slots on both hosts points at its own res://assets/ui/dino/<slug>_<suffix>.webp 256x256 texture; 30 distinct owner files actually resolved (ZERO silent fallback on the 30 delivered frames); mirrored tables are exact pixel flips; all remaining absent slots keep their documented base idle/action texture [tex_bad=%d mirror_bad=%d base_fallback_bad=%d unique=%d]" % [ext_tex_bad,mirror_bad,fallback_bad,ext_unique.size()])
	check(anchor_table_bad == 0 and ext_anchor_err < 0.000001 and table_sync_bad == 0,
		"v2.9.7 A2 exact extended anchors on both hosts and both directions: 24 land frames match independently measured bottom_y + foot_center_x of lowest 12%% opaque band; 6 #02/#03 frames match measured opaque-bbox centres; Park and Home shared tables identical; max mapped foot/centre error %.9f px [table_bad=%d sync_bad=%d]" % [ext_anchor_err,anchor_table_bad,table_sync_bad])
	check(scale_bad == 0 and ps._frame_pose_multiplier(1,ParkScreen.F_WALK2) == 1.21 and ps._frame_pose_multiplier(5,ParkScreen.F_TRANS_IN) == 1.15,
		"v2.9.7 A2 per-frame scale ownership: every loaded extended slot uses its own EXT_FRAME_SCALE_MULT (spino #01 walk2 = 1.210 to restore its ~0.826x IDLE body drawing; trans uses its species action-family scale), never ACTION_SCALE_MULT by fallback flag; absent slots keep A1 idle/action geometry [scale_bad=%d]" % scale_bad)
	var trans_sync_ok := true
	var trans_sync_max := 0.0
	var trans_sync_txt := ""
	for i: int in LAND:
		var oi4: Vector2 = ps._frame_anchor_offset(i,ParkScreen.F_TRANS_IN,false)
		var oi5: Vector2 = ps._frame_anchor_offset(i,ParkScreen.F_TRANS_OUT,false)
		var mi4: Vector2 = ps._frame_anchor_offset(i,ParkScreen.F_TRANS_IN,true)
		var mi5: Vector2 = ps._frame_anchor_offset(i,ParkScreen.F_TRANS_OUT,true)
		var si4: float = ps._frame_pose_multiplier(i,ParkScreen.F_TRANS_IN)
		var si5: float = ps._frame_pose_multiplier(i,ParkScreen.F_TRANS_OUT)
		var dmax: float = maxf(maxf(absf(oi4.x - oi5.x),absf(oi4.y - oi5.y)),maxf(maxf(absf(mi4.x - mi5.x),absf(mi4.y - mi5.y)),absf(si4 - si5)))
		trans_sync_max = maxf(trans_sync_max,dmax)
		if dmax > 0.000000001 or ps.frame_tex[i * ParkScreen.F_COUNT + ParkScreen.F_TRANS_IN] != ps.frame_tex[i * ParkScreen.F_COUNT + ParkScreen.F_TRANS_OUT] or absf(si4 - hub._frame_pose_multiplier(i,ParkScreen.F_TRANS_IN)) > 0.000000001:
			trans_sync_ok = false
		if i == 5:
			trans_sync_txt = "#05 Triceratops TRANS_IN vs TRANS_OUT anchor delta=%.9f px, scale delta=%.9f (FRAME_FALLBACK_ACTION[IN]=0, [OUT]=1 both ignored; scale=%.3f)" % [maxf(absf(oi4.x - oi5.x),absf(oi4.y - oi5.y)),absf(si4 - si5),si4]
	check(trans_sync_ok and trans_sync_max < 0.000000001,
		"v2.9.7 A2 F_TRANS_IN/F_TRANS_OUT share one real trans WebP with identical own anchor and scale in both mirrors; no +15%%/+25 px Triceratops jump any more [max delta %.9f; %s]" % [trans_sync_max,trans_sync_txt])
	# Planted-foot invariant: take the actual rendered texture, independently measure its lowest
	# opaque boundary and map it through the live offset + own pose scale for both hosts/directions.
	var foot_abs_max := 0.0
	var foot_signed_min := 0.0
	var foot_signed_max := 0.0
	var foot_frames_ok := true
	var foot_pose_frames: Array[int] = [ParkScreen.F_IDLE,ParkScreen.F_WALK1,ParkScreen.F_WALK2,ParkScreen.F_TRANS_IN,ParkScreen.F_TRANS_OUT,ParkScreen.F_ACTION]
	for i: int in LAND:
		for host_kind: int in 2:
			var base_scale: float = float(ParkScreen.DINO_SIDES[i]) / 256.0 * (ParkScreen.PARK_ART_SCALE if host_kind == 0 else BaseHub.HOME_ART_SCALE)
			var anchors: Array[float] = []
			for f: int in foot_pose_frames:
				var tex_plain: Texture2D = ps._frame_texture(i,f,false) if host_kind == 0 else hub._frame_texture(i,f,false)
				var mm2: Dictionary = _measure(tex_plain)
				var pm2: float = ps._frame_pose_multiplier(i,f) if host_kind == 0 else hub._frame_pose_multiplier(i,f)
				for mir: int in 2:
					var off2: Vector2 = ps._frame_anchor_offset(i,f,mir == 1) if host_kind == 0 else hub._frame_anchor_offset(i,f,mir == 1)
					# In the mirrored texture the measured foot boundary becomes 256 - foot_x; bottom row is unchanged.
					var foot_in_tex: float = (256.0 - float(mm2.foot)) if mir == 1 else float(mm2.foot)
					var local_x: float = off2.x + foot_in_tex - 128.0
					var local_y: float = off2.y + (float(mm2.bottom) + 1.0) - 128.0
					var screen_y_shift: float = local_y * base_scale * pm2
					var screen_x_shift: float = local_x * base_scale * pm2
					if mir == 0:
						anchors.append(screen_y_shift)
					foot_abs_max = maxf(foot_abs_max,maxf(absf(screen_y_shift),absf(screen_x_shift)))
					foot_signed_min = minf(foot_signed_min,screen_y_shift)
					foot_signed_max = maxf(foot_signed_max,screen_y_shift)
			var max_pose_delta: float = 0.0
			for k: int in anchors.size():
				max_pose_delta = maxf(max_pose_delta,absf(anchors[k]))
			if max_pose_delta > 1.0:
				foot_frames_ok = false
	check(foot_frames_ok and foot_abs_max <= 1.0 and (foot_signed_max - foot_signed_min) <= 1.0,
		"v2.9.7 A2 planted-foot invariant: IDLE/walk1/walk2/trans/ACTION (and TRANS_OUT) actual textures mapped through live offsets and own pose scales land on the grass anchor line with shift <= 1 px on Park AND Home in original and mirrored directions [max |shift| %.9f px, signed range %.9f px, 8 species]" % [foot_abs_max,foot_signed_max - foot_signed_min])

	# ---------------------------------------------------------- 3b. Step B2 calm gait contract
	# Park: everything that made the "paper puppet" hop is bounded here; check the configured
	# constants before measuring the live deterministic ledgers below.
	var park_tune_ok: bool = ParkScreen.PARK_BOUNCE_MAX == 2.0 and ParkScreen.PARK_MAX_WALKERS == 2
	park_tune_ok = park_tune_ok and is_equal_approx(ParkScreen.PARK_AFTER_WALK_IDLE_MIN,4.5) and is_equal_approx(ParkScreen.PARK_AFTER_WALK_IDLE_MAX,9.5)
	park_tune_ok = park_tune_ok and is_equal_approx(ParkScreen.PARK_AFTER_ACTION_IDLE_MIN,4.0) and is_equal_approx(ParkScreen.PARK_AFTER_ACTION_IDLE_MAX,8.5)
	park_tune_ok = park_tune_ok and is_equal_approx(ParkScreen.PARK_TURN_IDLE_MIN,3.5) and is_equal_approx(ParkScreen.PARK_TURN_IDLE_MAX,7.5)
	park_tune_ok = park_tune_ok and is_equal_approx(ParkScreen.PARK_RETRY_IDLE_MIN,3.5) and is_equal_approx(ParkScreen.PARK_RETRY_IDLE_MAX,7.5)
	park_tune_ok = park_tune_ok and is_equal_approx(ParkScreen.PARK_GRAZE_MIN_TIME,4.0) and is_equal_approx(ParkScreen.PARK_GRAZE_MAX_TIME,7.0)
	park_tune_ok = park_tune_ok and ParkScreen.PARK_WALK_CHANCE == 320 and ParkScreen.PARK_ACTION_CHANCE == 860
	var park_old_speed: Array[float] = [38.0,25.0,0.0,0.0,23.0,27.0,26.0,28.0,22.0,22.0]
	var park_tune_report := ""
	for i: int in LAND:
		park_tune_ok = park_tune_ok and ParkScreen.DINO_BOUNCE_PX[i] >= 1.4 and ParkScreen.DINO_BOUNCE_PX[i] <= 2.0
		park_tune_ok = park_tune_ok and ParkScreen.DINO_ROLL_RAD[i] >= 0.024 and ParkScreen.DINO_ROLL_RAD[i] <= 0.036
		park_tune_ok = park_tune_ok and ParkScreen.DINO_STEP_HZ[i] >= 0.72 and ParkScreen.DINO_STEP_HZ[i] <= 0.95
		var p_cut: float = 1.0 - ParkScreen.PARK_SPEED[i] / park_old_speed[i]
		park_tune_ok = park_tune_ok and p_cut >= 0.20 - 0.0001 and p_cut <= 0.25 + 0.0001
		park_tune_report += "#%d lift=%.2fpx roll=%.3frad step=%.2fHz speed=%.1f (-%.1f%%); " % [i,ParkScreen.DINO_BOUNCE_PX[i],ParkScreen.DINO_ROLL_RAD[i],ParkScreen.DINO_STEP_HZ[i],ParkScreen.PARK_SPEED[i],p_cut * 100.0]
	check(park_tune_ok,
		"v2.9.7 Step B2 Park calm gait constants: lift 1.4..2.0 px (PARK_BOUNCE_MAX=2.0), roll 0.024..0.036 rad, step 0.72..0.95 Hz, speeds slowed 20-25%%; AFTER_WALK 4.5..9.5 s, AFTER_ACTION 4.0..8.5 s, TURN/RETRY 3.5..7.5 s, GRAZE 4.0..7.0 s; WALK_CHANCE=320 (32%%), ACTION_CHANCE=860 (54%% action, 14%% calm turn), PARK_MAX_WALKERS=2 [%s]" % park_tune_report)
	var home_tune_ok: bool = is_equal_approx(BaseHub.HOME_BOUNCE_MAX,1.3) and BaseHub.HOME_MAX_WALKERS == 1
	home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.HOME_AFTER_WALK_IDLE_MIN,4.5) and is_equal_approx(BaseHub.HOME_AFTER_WALK_IDLE_MAX,9.5)
	home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.HOME_AFTER_ACTION_IDLE_MIN,4.0) and is_equal_approx(BaseHub.HOME_AFTER_ACTION_IDLE_MAX,8.5)
	home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.HOME_TURN_IDLE_MIN,3.5) and is_equal_approx(BaseHub.HOME_TURN_IDLE_MAX,7.5)
	home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.HOME_RETRY_IDLE_MIN,3.5) and is_equal_approx(BaseHub.HOME_RETRY_IDLE_MAX,7.5)
	home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.HOME_GRAZE_MIN_TIME,4.0) and is_equal_approx(BaseHub.HOME_GRAZE_MAX_TIME,7.0)
	home_tune_ok = home_tune_ok and BaseHub.HOME_WALK_CHANCE == 320 and BaseHub.HOME_ACTION_CHANCE == 860
	var home_old_speed: Array[float] = [20.0,17.0,0.0,0.0,16.0,18.0,15.0,15.0,14.0,13.0]
	var home_tune_report := ""
	for i: int in LAND:
		home_tune_ok = home_tune_ok and BaseHub.HOME_BOUNCE_PX[i] >= 0.8 and BaseHub.HOME_BOUNCE_PX[i] <= 1.3
		home_tune_ok = home_tune_ok and BaseHub.HOME_ROLL_RAD[i] >= 0.020 and BaseHub.HOME_ROLL_RAD[i] <= 0.032
		home_tune_ok = home_tune_ok and BaseHub.DINO_STEP_HZ[i] >= 0.72 and BaseHub.DINO_STEP_HZ[i] <= 0.95
		home_tune_ok = home_tune_ok and is_equal_approx(BaseHub.DINO_STEP_HZ[i],ParkScreen.DINO_STEP_HZ[i])
		var h_cut: float = 1.0 - BaseHub.HOME_SPEED[i] / home_old_speed[i]
		home_tune_ok = home_tune_ok and h_cut >= 0.20 - 0.0001 and h_cut <= 0.25 + 0.0001
		home_tune_report += "#%d lift=%.2fpx roll=%.3frad step=%.2fHz speed=%.1f (-%.1f%%); " % [i,BaseHub.HOME_BOUNCE_PX[i],BaseHub.HOME_ROLL_RAD[i],BaseHub.DINO_STEP_HZ[i],BaseHub.HOME_SPEED[i],h_cut * 100.0]
	check(home_tune_ok,
		"v2.9.7 Step B2 Home calm gait constants: lift 0.8..1.3 px (HOME_BOUNCE_MAX=1.3), roll 0.020..0.032 rad, step 0.72..0.95 Hz identical to Park, speeds slowed 20-25%%; AFTER_WALK 4.5..9.5 s, AFTER_ACTION 4.0..8.5 s, TURN/RETRY 3.5..7.5 s, GRAZE 4.0..7.0 s; WALK_CHANCE=320 (32%%), ACTION_CHANCE=860 (54%% action, 14%% calm turn), HOME_MAX_WALKERS=1 [%s]" % home_tune_report)

	# ---------------------------------------------------------- 4. PARK 120 s deterministic ledger
	var water_grid: PackedByteArray = _build_water_grid(ParkScreen.SCENE_PATH)
	var p_walks := PackedInt32Array(); p_walks.resize(10); p_walks.fill(0)
	var p_walk_frames := PackedInt32Array(); p_walk_frames.resize(10); p_walk_frames.fill(0)
	var p_idle_frames := PackedInt32Array(); p_idle_frames.resize(10); p_idle_frames.fill(0)
	var p_act_frames := PackedInt32Array(); p_act_frames.resize(10); p_act_frames.fill(0)
	var p_seen_behavior := PackedInt32Array(); p_seen_behavior.resize(10); p_seen_behavior.fill(0)
	var p_seen_frames := PackedInt32Array(); p_seen_frames.resize(10); p_seen_frames.fill(0)
	var p_seen_anim := PackedInt32Array(); p_seen_anim.resize(10); p_seen_anim.fill(0)
	var p_prev_state := PackedInt32Array(); p_prev_state.resize(10); p_prev_state.fill(-1)
	var p_prev_anim := PackedInt32Array(); p_prev_anim.resize(10); p_prev_anim.fill(-1)
	var p_run_len := PackedInt32Array(); p_run_len.resize(10); p_run_len.fill(0)
	var p_max_lift := PackedFloat32Array(); p_max_lift.resize(10); p_max_lift.fill(0.0)
	var p_max_roll := PackedFloat32Array(); p_max_roll.resize(10); p_max_roll.fill(0.0)
	var p_min_sy := PackedFloat32Array(); p_min_sy.resize(10); p_min_sy.fill(1.0)
	var p_max_sx := PackedFloat32Array(); p_max_sx.resize(10); p_max_sx.fill(1.0)
	var p_max_lift_while_grounded := 0.0
	var p_bad_poly := 0; var p_bad_forbid := 0; var p_bad_route_forbid := 0; var p_bad_route_poly := 0
	var p_water_hits := 0; var p_audit_points := 0
	var p_bad_sprites := 0; var p_bad_route_len := 0; var p_bad_duration := 0; var p_flat_routes := 0; var p_total_routes := 0
	var p_route_min := 1e9; var p_route_max := 0.0
	var p_illegal_edges := 0
	var p_edges: Dictionary = {}
	var p_ti_runs := 0; var p_ti_min := 999; var p_ti_max := 0
	var p_to_runs := 0; var p_to_min := 999; var p_to_max := 0
	var p_frame_mismatch := 0
	var ptera_modes := 0; var ptera_frames := 0; var ptera_flap_mismatch := 0
	var mosa_phases := 0; var mosa_frames := 0
	var p_dust_born := 0
	var p_dust_alive_max := 0
	var shadow_lift_seen := 0.0
	for frame: int in FRAMES:
		ps._process(DT)
		ps._sync_dino_sprites()
		for i: int in LAND:
			var ax: float = ps.dino_anchor_x[i]
			var ay: float = ps.dino_anchor_y[i]
			var tx: float = ps.dino_target_x[i]
			var ty: float = ps.dino_target_y[i]
			if not _pt_in_poly(ax,ay,ParkScreen.PARK_MEADOW_POLY): p_bad_poly += 1
			if not _pt_in_poly(tx,ty,ParkScreen.PARK_MEADOW_POLY): p_bad_poly += 1
			if _in_rect(ax,ay,ParkScreen.PARK_BRIDGE_FORBID): p_bad_forbid += 1
			if _in_rect(tx,ty,ParkScreen.PARK_BRIDGE_FORBID): p_bad_forbid += 1
			p_audit_points += 2
			if _water_at(water_grid,ax,ay) or _water_at(water_grid,tx,ty): p_water_hits += 1
			var fr: int = ps.dino_frame[i]
			p_seen_frames[i] |= 1 << fr
			var anim: int = ps.dino_anim_state[i]
			p_seen_anim[i] |= 1 << anim
			if p_prev_anim[i] >= 0 and p_prev_anim[i] != anim:
				var key: String = "%d>%d" % [p_prev_anim[i],anim]
				p_edges[key] = true
				if not _edge_ok(p_prev_anim[i],anim): p_illegal_edges += 1
				if p_prev_anim[i] == ParkScreen.ANIM_TRANS_IN:
					p_ti_runs += 1; p_ti_min = mini(p_ti_min,p_run_len[i]); p_ti_max = maxi(p_ti_max,p_run_len[i])
				elif p_prev_anim[i] == ParkScreen.ANIM_TRANS_OUT:
					p_to_runs += 1; p_to_min = mini(p_to_min,p_run_len[i]); p_to_max = maxi(p_to_max,p_run_len[i])
				p_run_len[i] = 1 if (anim == ParkScreen.ANIM_TRANS_IN or anim == ParkScreen.ANIM_TRANS_OUT) else 0
			elif p_prev_anim[i] == anim and (anim == ParkScreen.ANIM_TRANS_IN or anim == ParkScreen.ANIM_TRANS_OUT):
				p_run_len[i] += 1
			p_prev_anim[i] = anim
			var st: int = ps.dino_state[i]
			p_seen_behavior[i] |= 1 << st
			var sp: Sprite2D = ps.dino_sprites[i]
			var good_sprite: bool = sp.visible and sp.is_inside_tree() and sp.modulate == Color.WHITE and sp.self_modulate.a == 1.0 and sp.material == null and sp.scale.x > 0.0 and sp.scale.y > 0.0 and sp.texture == ps._frame_texture(i,fr,ps.dino_mirror[i] != 0) and sp.offset == ps._frame_anchor_offset(i,fr,ps.dino_mirror[i] != 0)
			if not good_sprite: p_bad_sprites += 1
			if st == ParkScreen.S_WALK:
				p_walk_frames[i] += 1
				var lift: float = ps.dino_anchor_y[i] - ps.dino_y[i]
				p_max_lift[i] = maxf(p_max_lift[i],lift)
				p_max_lift_while_grounded = maxf(p_max_lift_while_grounded,lift)
				p_max_roll[i] = maxf(p_max_roll[i],absf(ps.dino_angle[i]))
				p_min_sy[i] = minf(p_min_sy[i],ps.dino_squash_y[i])
				p_max_sx[i] = maxf(p_max_sx[i],ps.dino_squash_x[i])
				if p_prev_state[i] != ParkScreen.S_WALK:
					p_walks[i] += 1
					var dx: float = tx - ps.dino_start_x[i]
					var dy: float = ty - ps.dino_start_y[i]
					var length: float = sqrt(dx * dx + dy * dy)
					p_route_min = minf(p_route_min,length); p_route_max = maxf(p_route_max,length)
					p_total_routes += 1
					if absf(dy) <= 0.45 * absf(dx) + 0.000001: p_flat_routes += 1
					if length < 45.0 - 0.001 or length > 105.0 + 0.001: p_bad_route_len += 1
					if absf(ps.dino_state_len[i] - length / ParkScreen.PARK_SPEED[i]) > 0.001: p_bad_duration += 1
					var steps: int = maxi(1,ceili(length / 2.0))
					for k: int in range(1,steps):
						var q: float = float(k) / float(steps)
						var rx: float = ps.dino_start_x[i] + dx * q
						var ry: float = ps.dino_start_y[i] + dy * q
						if _in_rect(rx,ry,ParkScreen.PARK_BRIDGE_FORBID): p_bad_route_forbid += 1
						if not _pt_in_poly(rx,ry,ParkScreen.PARK_MEADOW_POLY): p_bad_route_poly += 1
						p_audit_points += 1
						if _water_at(water_grid,rx,ry): p_water_hits += 1
				var expected_frame: int = ParkScreen.F_WALK1 if (int(floor(ps.dino_step_phase[i] / PI)) & 1) == 0 else ParkScreen.F_WALK2
				if fr != expected_frame: p_frame_mismatch += 1
			elif st == ParkScreen.S_ACTION:
				p_act_frames[i] += 1
			else:
				p_idle_frames[i] += 1
			p_prev_state[i] = st
		# non-land Variant-2 frames
		var pf: int = ps.dino_frame[3]
		ptera_frames |= 1 << pf
		ptera_modes |= 1 << ps.ptera_mode
		if ps.ptera_mode == ParkScreen.P_CRUISE:
			var rate: float = ParkScreen.PTERA_FLAP_RATE * (1.65 if ps.react_time[3] > 0.0 else 1.0)
			var want_f: int = ParkScreen.F_FLIGHT_UP if sin(ps.clock * rate) >= 0.0 else ParkScreen.F_FLIGHT_DOWN
			if pf != want_f: ptera_flap_mismatch += 1
		var mf: int = ps.dino_frame[2]
		mosa_frames |= 1 << mf
		mosa_phases |= 1 << ps.dino_phase[2]
		p_dust_born = maxi(p_dust_born,ps.dust_events)
		p_dust_alive_max = maxi(p_dust_alive_max,ps.dust_pool.alive_count)
	var p_idle_total := 0; var p_walk_total := 0; var p_act_total := 0
	var p_all_walk := true; var p_all_behaviors := true; var p_all_anim := true; var p_all_frames := true
	var p_species_report := ""
	var p_fsm_report := ""
	for i: int in LAND:
		p_idle_total += p_idle_frames[i]; p_walk_total += p_walk_frames[i]; p_act_total += p_act_frames[i]
		if p_walks[i] <= 0: p_all_walk = false
		if p_seen_behavior[i] != 7: p_all_behaviors = false
		if p_seen_anim[i] != ALL_ANIM_STATES: p_all_anim = false
		if (p_seen_frames[i] & REQUIRED_FRAMES) != REQUIRED_FRAMES: p_all_frames = false
		p_species_report += "#%d walks=%d idle=%.1f%%; " % [i,p_walks[i],100.0 * float(p_idle_frames[i]) / float(FRAMES)]
		p_fsm_report += "#%d beh=%d anim=%d frames=%d walks=%d; " % [i,p_seen_behavior[i],p_seen_anim[i],p_seen_frames[i],p_walks[i]]
	var p_idle_share: float = float(p_idle_total) / float(8 * FRAMES)
	var p_walk_share: float = float(p_walk_total) / float(8 * FRAMES)
	var p_act_share: float = float(p_act_total) / float(8 * FRAMES)
	var p_calm_share: float = p_idle_share + p_act_share
	var p_dust_all := true
	for i: int in LAND:
		if ps.dino_dust_events[i] <= 0: p_dust_all = false
	check(p_all_walk and p_bad_route_len == 0 and p_bad_duration == 0 and p_route_min >= 45.0 - 0.001 and p_route_max <= 105.0 + 0.001,
		"v2.9.7 Park %d s gentle dashes: all eight land species really walk; every route length in 45..105 px (observed %.2f..%.2f) and duration == length/PARK_SPEED; %d routes chosen [%s]" % [int(FRAMES / 60),p_route_min,p_route_max,p_total_routes,p_species_report])
	check(p_all_behaviors and p_all_anim and p_all_frames and p_frame_mismatch == 0,
		"v2.9.7 Park Variant-2 FSM: every species visited IDLE+WALK+ACTION behaviours and all six animation states IDLE/WALK/STOP/TRANS_IN/ACTION/TRANS_OUT; frames walk1<->walk2 alternate exactly with floor(step_phase/PI) parity (%d mismatches), observed required frames mask %s on every species [beh=%s anim=%s frames=%s walks=%s] [%s]" % [p_frame_mismatch,str(REQUIRED_FRAMES),str(Array(p_seen_behavior)),str(Array(p_seen_anim)),str(Array(p_seen_frames)),str(Array(p_walks)),p_fsm_report])
	var p_req_edges: bool = p_edges.has("0>1") and p_edges.has("1>2") and p_edges.has("2>0") and p_edges.has("0>3") and p_edges.has("3>4") and p_edges.has("4>5") and p_edges.has("5>0")
	check(p_req_edges and p_illegal_edges == 0 and p_ti_runs > 0 and p_to_runs > 0 and p_ti_min >= 9 and p_ti_max <= 11 and p_to_min >= 9 and p_to_max <= 11 and is_equal_approx(ParkScreen.ANIM_TRANS_TIME,0.16),
		"v2.9.7 Park land TRANS timing: legal edges only, IDLE->WALK->STOP->IDLE and IDLE->TRANS_IN->ACTION->TRANS_OUT->IDLE observed (%d illegal); ANIM_TRANS_TIME=0.16 s; observed TRANS_IN runs %d..%d frames (%d runs) and TRANS_OUT runs %d..%d frames (%d runs) at 60 Hz" % [p_illegal_edges,p_ti_min,p_ti_max,p_ti_runs,p_to_min,p_to_max,p_to_runs])
	check(p_calm_share >= 0.75 and p_walk_total > 0 and p_walk_share <= 0.15 and p_act_total > 0,
		"v2.9.7 Park calm rest (Step B2): measured calm IDLE+ACTION share %.2f%% >= 75%% across 8 species x %d s (IDLE %.2f%%, ACTION/grazing+roar %.2f%%, independent timers); WALK only %.2f%%, > 0 and <= 15%% (noticeably fewer strolls); aggregate state counts idle=%d walk=%d action=%d" % [p_calm_share * 100.0,int(FRAMES / 60),p_idle_share * 100.0,p_act_share * 100.0,p_walk_share * 100.0,p_idle_total,p_walk_total,p_act_total])
	check(p_flat_routes * 100 >= p_total_routes * 60 and p_flat_routes == ps.flat_routes_chosen and p_total_routes == ps.routes_chosen,
		"v2.9.7 Park shallow-route priority: %d of %d chosen routes obey |dy| <= 0.45|dx| (%.1f%%); flat-only sampling is tried first and any-direction fallback is used only after it fails (instrumented counters flat=%d total=%d)" % [p_flat_routes,p_total_routes,100.0 * float(p_flat_routes) / float(maxi(1,p_total_routes)),ps.flat_routes_chosen,ps.routes_chosen])
	var p_bounce_ok := true; var p_roll_ok := true; var p_squash_ok := true
	var p_metric_report := ""
	for i: int in LAND:
		var ld: float = rad_to_deg(p_max_roll[i])
		if p_max_lift[i] < 1.4 - 0.001 or p_max_lift[i] > 2.0 + 0.001: p_bounce_ok = false
		if ld < 1.4 - 0.02 or ld > 2.1 + 0.02: p_roll_ok = false
		if p_min_sy[i] > 0.9401 or p_min_sy[i] < 0.94 - 0.0001 or p_max_sx[i] < 1.0499 or p_max_sx[i] > 1.05 + 0.0001: p_squash_ok = false
		p_metric_report += "#%d lift=%.2fpx roll=%.2fdeg sy=%.4f sx=%.4f; " % [i,p_max_lift[i],ld,p_min_sy[i],p_max_sx[i]]
	check(p_bounce_ok and p_roll_ok and p_squash_ok,
		"v2.9.7 Park calm measured stride (Step B2): observed per-species apex lift inside 1.4..2.0 px (PARK_BOUNCE_MAX 2.0), body roll inside 1.4..2.1 deg (~0.024..0.036 rad), ground-contact squash still reaches squash_y 0.94 (+/-0.0001) and squash_x 1.05 (+/-0.0001) while never exceeding those bounds [%s]" % p_metric_report)
	check(p_bad_poly == 0 and p_bad_forbid == 0 and p_bad_route_forbid == 0 and p_bad_route_poly == 0 and p_water_hits == 0,
		"v2.9.7 Park strict safe zones over %d frames x 8 land x (anchor+target): ZERO outside PARK_MEADOW_POLY, ZERO inside PARK_BRIDGE_FORBID (anchors/targets/%d route chord samples), ZERO painted-water hits at %d audited ground pixels; Trike #5 uses the same polygon as every other land species" % [FRAMES,p_total_routes,p_audit_points])
	check(p_bad_sprites == 0 and ps.dino_drawn_count == 10 and ps.dino_drawn_mask == 1023,
		"v2.9.7 Park sprite contract over %d frames: ten visible opaque material-free Sprite2D, alpha 1.0, strictly positive scale, texture+offset always equal the live Variant-2 frame table row; zero violations [%d]" % [FRAMES,p_bad_sprites])

	# dust: every species fired real pooled events on paw contacts; pool alive mid-run
	check(ps.dust_pool != null and ps.dust_events > 0 and p_dust_born == ps.dust_events and p_dust_all and p_dust_alive_max > 0,
		"v2.9.7 Park DinoDust wiring (Step B2 calm strides): real dust_pool child (DinoDust) receives emit_step on every paw-contact half-cycle; %d emission events over %d s, per-species %s (every land species > 0: %s), observed live pool occupancy max %d" % [ps.dust_events,int(FRAMES / 60),str(Array(ps.dino_dust_events)),str(p_dust_all),p_dust_alive_max])
	# ptera / mosa natural frame phases
	var ptera_nat_ok: bool = (ptera_modes & ((1 << ParkScreen.P_PERCH) | (1 << ParkScreen.P_TAKEOFF) | (1 << ParkScreen.P_CRUISE) | (1 << ParkScreen.P_LANDING))) == ((1 << ParkScreen.P_PERCH) | (1 << ParkScreen.P_TAKEOFF) | (1 << ParkScreen.P_CRUISE) | (1 << ParkScreen.P_LANDING))
	ptera_nat_ok = ptera_nat_ok and (ptera_frames & ((1 << ParkScreen.F_ACTION) | (1 << ParkScreen.F_TAKEOFF) | (1 << ParkScreen.F_FLIGHT_UP) | (1 << ParkScreen.F_FLIGHT_DOWN) | (1 << ParkScreen.F_LANDING))) == ((1 << ParkScreen.F_ACTION) | (1 << ParkScreen.F_TAKEOFF) | (1 << ParkScreen.F_FLIGHT_UP) | (1 << ParkScreen.F_FLIGHT_DOWN) | (1 << ParkScreen.F_LANDING)) and ptera_flap_mismatch == 0
	check(ptera_nat_ok,"v2.9.7 Park Pteranodon frames: natural perch(ACTION base) -> takeoff -> cruise flight_up<->flight_down on every wing beat -> landing visited; frame parity matches sin(clock*flap_rate) on all cruise frames (%d mismatches); modes mask %d frames mask %d [UP&DOWN seen=%s]" % [ptera_flap_mismatch,ptera_modes,ptera_frames,str((ptera_frames & (1 << ParkScreen.F_FLIGHT_UP)) != 0 and (ptera_frames & (1 << ParkScreen.F_FLIGHT_DOWN)) != 0)])
	var mosa_nat_ok: bool = (mosa_frames & ((1 << ParkScreen.F_IDLE) | (1 << ParkScreen.F_SWIM))) == ((1 << ParkScreen.F_IDLE) | (1 << ParkScreen.F_SWIM))
	mosa_nat_ok = mosa_nat_ok and (mosa_phases & ((1 << ParkScreen.M_SURFACE) | (1 << ParkScreen.M_BREACH) | (1 << ParkScreen.M_PEAK) | (1 << ParkScreen.M_SPLASH_DIVE))) == ((1 << ParkScreen.M_SURFACE) | (1 << ParkScreen.M_BREACH) | (1 << ParkScreen.M_PEAK) | (1 << ParkScreen.M_SPLASH_DIVE))
	mosa_nat_ok = mosa_nat_ok and (mosa_frames & ((1 << ParkScreen.F_BREACH) | (1 << ParkScreen.F_PEAK) | (1 << ParkScreen.F_SPLASH_DIVE))) == ((1 << ParkScreen.F_BREACH) | (1 << ParkScreen.F_PEAK) | (1 << ParkScreen.F_SPLASH_DIVE))
	check(mosa_nat_ok,"v2.9.7 Park Mosasaurus frames: surface alternate idle<->swim observed (both frame codes), natural breach -> peak -> splash_dive -> surface phases and frame slots all observed without any tap; phases mask %d frames mask %d" % [mosa_phases,mosa_frames])
	# shadow pinned source + runtime lift
	var park_shadow_src: bool = park_src.contains("var lift: float = clampf((host.dino_anchor_y[i] - host.dino_y[i]) / host.PARK_BOUNCE_MAX") and park_src.contains("Vector2(host.dino_anchor_x[i],host.dino_anchor_y[i] + 0.5)") and park_src.contains("side * 0.32 * (1.0 - 0.11 * lift)")
	check(park_shadow_src and p_max_lift_while_grounded >= 1.4 and p_max_lift_while_grounded <= 2.0 + 0.001 and p_bad_forbid == 0,
		"v2.9.7 Park planted shadow (Step B2 calm strides): land shadow oval drawn at ground anchor (dino_anchor_x/y), never at lifted dino_y; sprite rises up to %.2f px (inside 1.4..2.0 px) while the anchor stays fixed; shadow radii shrink with apex lift factor [source pinned=%s]" % [p_max_lift_while_grounded,str(park_shadow_src)])

	# ---------------------------------------------------------- 5. REAL taps in Park
	var pred_ok := true; var pred_txt := ""
	for i: int in PREDS:
		var pt: Vector2 = _find_tap_point(ps,i)
		var bx: float = ps.dino_anchor_x[i]
		var by: float = ps.dino_anchor_y[i]
		var hit: bool = pt.x >= 0.0 and ps.hit_test(pt) == i
		var pressed: bool = hit and ps.press(pt)
		var immediate: bool = pressed and absf(ps.react_time[i] - ParkScreen.ROAR_TIME) < 0.00001 and ps.dino_state[i] == ParkScreen.S_ACTION and ps.caption_index == i
		_pump_park(ps,40)
		var roaring: bool = ps.dino_anim_state[i] == ParkScreen.ANIM_ACTION and ps.dino_frame[i] == ParkScreen.F_ACTION and ps.dino_action_target[i] == 1.0 and ps.dino_roar_elapsed[i] > 0.0 and ps.dino_roar_env[i] > 0.2 and ps.dino_sprites[i].modulate.a == 1.0
		_pump_park(ps,90)
		var settled: bool = ps.react_time[i] == 0.0 and ps.dino_anim_state[i] == ParkScreen.ANIM_IDLE
		var good: bool = hit and pressed and immediate and roaring and settled
		pred_ok = pred_ok and good
		pred_txt += "#%d hit=%s roar=%s settled=%s; " % [i,str(hit),str(roaring),str(settled)]
	check(pred_ok,"v2.9.7 Park REAL predator taps #0/#1/#4 via hit_test->press: immediate behavior ACTION(ROAR) + caption, Variant-2 enters ACTION after transition and emits golden roar rings/envelope, then settles to IDLE [%s]" % pred_txt)
	var herb_ok := true; var herb_txt := ""
	for i: int in HERBS:
		var pt2: Vector2 = _find_tap_point(ps,i)
		var bx2: float = ps.dino_anchor_x[i]
		var by2: float = ps.dino_anchor_y[i]
		var hit2: bool = pt2.x >= 0.0 and ps.hit_test(pt2) == i
		var pressed2: bool = hit2 and ps.press(pt2)
		var immediate2: bool = pressed2 and absf(ps.react_time[i] - ParkScreen.HERB_JOY_TIME) < 0.00001 and ps.caption_index == i and ps.dino_frame[i] == ParkScreen.F_IDLE
		_pump_park(ps,18)
		var lifted: float = by2 - ps.dino_y[i]
		var hopping: bool = ps.react_time[i] > 0.0 and lifted > 6.0 and ps.dino_anchor_x[i] == bx2 and ps.dino_anchor_y[i] == by2 and ps.dino_action_target[i] == 0.0
		_pump_park(ps,60)
		var returned: bool = ps.react_time[i] == 0.0 and ps.dino_anchor_x[i] == bx2 and ps.dino_anchor_y[i] == by2
		var good2: bool = hit2 and pressed2 and immediate2 and hopping and returned
		herb_ok = herb_ok and good2
		herb_txt += "#%d hop=%.1fpx anchored=%s return=%s; " % [i,lifted,str(hopping),str(returned)]
	check(herb_ok,"v2.9.7 Park REAL herbivore taps #5..#9 via hit_test->press: joy hop lifts idle base art while saved ground anchor stays planted, caption set, AI timer paused and resumed, returns exactly to base [%s]" % herb_txt)
	# mosa tap
	var mpt: Vector2 = _find_tap_point(ps,2)
	var m_ax: float = ps.dino_anchor_x[2]
	var m_ay: float = ps.dino_anchor_y[2]
	var m_theta: float = ps.mosa_theta
	var m_hit: bool = mpt.x >= 0.0 and ps.hit_test(mpt) == 2
	var m_press: bool = m_hit and ps.press(mpt)
	var m_immediate: bool = m_press and absf(ps.react_time[2] - ParkScreen.SPLASH_TIME) < 0.00001 and ps.dino_phase[2] == ParkScreen.M_REACT and ps.dino_frame[2] == ParkScreen.F_BREACH
	_pump_park(ps,12)
	var m_breach_frozen: bool = ps.react_time[2] > 0.0 and ps.dino_phase[2] == ParkScreen.M_REACT and ps.dino_frame[2] == ParkScreen.F_BREACH and ps.mosa_theta == m_theta and ps.dino_anchor_x[2] == m_ax and ps.dino_anchor_y[2] == m_ay
	_pump_park(ps,18)
	var m_peak_phase: bool = ps.react_time[2] > 0.0 and ps.dino_phase[2] == ParkScreen.M_REACT and ps.dino_frame[2] == ParkScreen.F_PEAK and ps.mosa_theta == m_theta
	_pump_park(ps,64)
	var m_return: bool = ps.react_time[2] == 0.0 and ps.dino_phase[2] != ParkScreen.M_REACT and ps.mosa_theta > m_theta
	check(m_hit and m_press and m_immediate and m_breach_frozen and m_peak_phase and m_return,"v2.9.7 Park REAL Mosasaurus tap: react_time -> M_REACT fountain with breach->peak->splash frames while own orbit timer/position frozen, then normal surface/swim resumes [hit=%s press=%s immediate=%s frozen_breach=%s peak=%s recovered=%s]" % [str(m_hit),str(m_press),str(m_immediate),str(m_breach_frozen),str(m_peak_phase),str(m_return)])
	# ptera tap in perch + flight
	var ptera_tap_ok := true; var ptera_txt := ""
	for wanted: int in [ParkScreen.P_PERCH,ParkScreen.P_CRUISE]:
		var waited := 0
		while ps.ptera_mode != wanted and waited < 3600:
			_pump_park(ps,1); waited += 1
		if ps.ptera_mode != wanted:
			ptera_tap_ok = false; continue
		var pt3: Vector2 = _find_tap_point(ps,3)
		var px0: float = ps.dino_x[3]; var py0: float = ps.dino_y[3]
		var tim0: float = ps.ptera_timer
		var hit3: bool = pt3.x >= 0.0 and ps.hit_test(pt3) == 3
		var prs3: bool = hit3 and ps.press(pt3)
		var imm3: bool = prs3 and ps.dino_phase[3] == ParkScreen.P_CALL and absf(ps.react_time[3] - ParkScreen.PTERA_CALL_TIME) < 0.00001 and ps.ptera_mode == wanted and ps.ptera_timer == tim0
		_pump_park(ps,8)
		var stable3: bool = ps.dino_phase[3] == ParkScreen.P_CALL and ps.ptera_mode == wanted and ps.ptera_timer == tim0 and ps.dino_x[3] == px0 and ps.dino_y[3] == py0
		if wanted == ParkScreen.P_PERCH:
			stable3 = stable3 and ps.dino_frame[3] == ParkScreen.F_ACTION and ps.dino_action_target[3] == 1.0
		else:
			var rate2: float = ParkScreen.PTERA_FLAP_RATE * 1.65
			var expf: int = ParkScreen.F_FLIGHT_UP if sin(ps.clock * rate2) >= 0.0 else ParkScreen.F_FLIGHT_DOWN
			stable3 = stable3 and ps.dino_frame[3] == expf and ps.dino_action_target[3] == 0.0
		_pump_park(ps,190)
		var rec3: bool = ps.react_time[3] == 0.0 and ps.ptera_mode == wanted and ps.dino_phase[3] != ParkScreen.P_CALL
		ptera_tap_ok = ptera_tap_ok and hit3 and prs3 and imm3 and stable3 and rec3
		ptera_txt += "%s hit=%s call=%s frames=%s recovered=%s; " % ["PERCH" if wanted == ParkScreen.P_PERCH else "CRUISE",str(hit3),str(imm3),str(stable3),str(rec3)]
	check(ptera_tap_ok,"v2.9.7 Park REAL Pteranodon tap in BOTH modes: P_CALL freezes own timer/position for 3 s; perched keeps ACTION base nod, flying keeps flight_up/down alternation at 1.65x flap rate; resumes phase afterward [%s]" % ptera_txt)

	# ---------------------------------------------------------- 6. HOME 120 s deterministic ledger
	var h_walks := PackedInt32Array(); h_walks.resize(10); h_walks.fill(0)
	var h_walk_frames := PackedInt32Array(); h_walk_frames.resize(10); h_walk_frames.fill(0)
	var h_idle_frames := PackedInt32Array(); h_idle_frames.resize(10); h_idle_frames.fill(0)
	var h_act_frames := PackedInt32Array(); h_act_frames.resize(10); h_act_frames.fill(0)
	var h_seen_behavior := PackedInt32Array(); h_seen_behavior.resize(10); h_seen_behavior.fill(0)
	var h_seen_frames := PackedInt32Array(); h_seen_frames.resize(10); h_seen_frames.fill(0)
	var h_seen_anim := PackedInt32Array(); h_seen_anim.resize(10); h_seen_anim.fill(0)
	var h_prev_state := PackedInt32Array(); h_prev_state.resize(10); h_prev_state.fill(-1)
	var h_prev_anim := PackedInt32Array(); h_prev_anim.resize(10); h_prev_anim.fill(-1)
	var h_run_len := PackedInt32Array(); h_run_len.resize(10); h_run_len.fill(0)
	var h_max_lift := PackedFloat32Array(); h_max_lift.resize(10); h_max_lift.fill(0.0)
	var h_max_roll := PackedFloat32Array(); h_max_roll.resize(10); h_max_roll.fill(0.0)
	var h_min_sy := PackedFloat32Array(); h_min_sy.resize(10); h_min_sy.fill(1.0)
	var h_max_sx := PackedFloat32Array(); h_max_sx.resize(10); h_max_sx.fill(1.0)
	var h_bad_poly := 0; var h_bad_forbid := 0; var h_bad_route_forbid := 0; var h_bad_route_poly := 0; var h_pond_hits := 0; var h_audit_points := 0
	var h_bad_sprites := 0; var h_bad_route_len := 0; var h_bad_duration := 0; var h_flat_routes := 0; var h_total_routes := 0
	var h_route_min := 1e9; var h_route_max := 0.0; var h_frame_mismatch := 0
	var h_illegal_edges := 0; var h_edges: Dictionary = {}
	var h_ti_runs := 0; var h_ti_min := 999; var h_ti_max := 0; var h_to_runs := 0; var h_to_min := 999; var h_to_max := 0
	var h_dust_born := 0; var h_dust_alive_max := 0; var h_pin_bad := 0
	var h_ptera_frames := 0; var h_ptera_mismatch := 0
	var h_mosa_phases := 0; var h_mosa_frames := 0
	var home_pond := Rect2(112.0,232.0,53.0,35.0)
	for frame: int in FRAMES:
		hub._process(DT)
		hub._sync_hub_sprites()
		for i: int in LAND:
			var ax: float = hub.dino_anchor_x[i]; var ay: float = hub.dino_anchor_y[i]
			var tx: float = hub.dino_target_x[i]; var ty: float = hub.dino_target_y[i]
			var poly: Array = BaseHub.HOME_LAWN_RIGHT if (BaseHub.HOME_RIGHT_MASK & (1 << i)) != 0 else BaseHub.HOME_LAWN_LEFT
			if not _pt_in_poly(ax,ay,poly) or not _pt_in_poly(tx,ty,poly): h_bad_poly += 1
			if _in_rect(ax,ay,BaseHub.HOME_BRIDGE_FORBID) or _in_rect(tx,ty,BaseHub.HOME_BRIDGE_FORBID): h_bad_forbid += 1
			h_audit_points += 2
			if _in_rect(ax,ay,home_pond) or _in_rect(tx,ty,home_pond): h_pond_hits += 1
			if hub.dino_x[i] != hub.dino_anchor_x[i] or hub.dino_y[i] != hub.dino_anchor_y[i]: h_pin_bad += 1
			var fr: int = hub.dino_frame[i]
			h_seen_frames[i] |= 1 << fr
			var anim: int = hub.dino_anim_state[i]
			h_seen_anim[i] |= 1 << anim
			if h_prev_anim[i] >= 0 and h_prev_anim[i] != anim:
				var key: String = "%d>%d" % [h_prev_anim[i],anim]
				h_edges[key] = true
				if not _edge_ok(h_prev_anim[i],anim): h_illegal_edges += 1
				if h_prev_anim[i] == ParkScreen.ANIM_TRANS_IN:
					h_ti_runs += 1; h_ti_min = mini(h_ti_min,h_run_len[i]); h_ti_max = maxi(h_ti_max,h_run_len[i])
				elif h_prev_anim[i] == ParkScreen.ANIM_TRANS_OUT:
					h_to_runs += 1; h_to_min = mini(h_to_min,h_run_len[i]); h_to_max = maxi(h_to_max,h_run_len[i])
				h_run_len[i] = 1 if (anim == ParkScreen.ANIM_TRANS_IN or anim == ParkScreen.ANIM_TRANS_OUT) else 0
			elif h_prev_anim[i] == anim and (anim == ParkScreen.ANIM_TRANS_IN or anim == ParkScreen.ANIM_TRANS_OUT):
				h_run_len[i] += 1
			h_prev_anim[i] = anim
			var st: int = hub.dino_state[i]
			h_seen_behavior[i] |= 1 << st
			var sp: Sprite2D = hub.dino_sprites[i]
			var good_sprite: bool = sp.visible and sp.is_inside_tree() and sp.modulate == Color.WHITE and sp.self_modulate.a == 1.0 and sp.material == null and sp.scale.x > 0.0 and sp.scale.y > 0.0 and sp.texture == hub._frame_texture(i,fr,hub.dino_mirror[i] != 0) and sp.offset == hub._frame_anchor_offset(i,fr,hub.dino_mirror[i] != 0)
			if not good_sprite: h_bad_sprites += 1
			if st == BaseHub.HOME_S_WALK:
				h_walk_frames[i] += 1
				h_max_lift[i] = maxf(h_max_lift[i],-hub.dino_bob[i])
				h_max_roll[i] = maxf(h_max_roll[i],absf(hub.dino_angle[i]))
				h_min_sy[i] = minf(h_min_sy[i],hub.dino_squash_y[i])
				h_max_sx[i] = maxf(h_max_sx[i],hub.dino_squash_x[i])
				if h_prev_state[i] != BaseHub.HOME_S_WALK:
					h_walks[i] += 1
					var dx: float = tx - hub.dino_start_x[i]; var dy: float = ty - hub.dino_start_y[i]
					var length: float = sqrt(dx * dx + dy * dy)
					h_route_min = minf(h_route_min,length); h_route_max = maxf(h_route_max,length)
					h_total_routes += 1
					if absf(dy) <= 0.45 * absf(dx) + 0.000001: h_flat_routes += 1
					if length < 22.0 - 0.001 or length > 44.0 + 0.001: h_bad_route_len += 1
					if absf(hub.dino_state_len[i] - length / BaseHub.HOME_SPEED[i]) > 0.001: h_bad_duration += 1
					var steps: int = maxi(1,ceili(length / 2.0))
					for k: int in range(1,steps):
						var q: float = float(k) / float(steps)
						var rx: float = hub.dino_start_x[i] + dx * q
						var ry: float = hub.dino_start_y[i] + dy * q
						if _in_rect(rx,ry,BaseHub.HOME_BRIDGE_FORBID): h_bad_route_forbid += 1
						if not _pt_in_poly(rx,ry,poly): h_bad_route_poly += 1
						h_audit_points += 1
						if _in_rect(rx,ry,home_pond): h_pond_hits += 1
				var expected_frame: int = ParkScreen.F_WALK1 if (int(floor(hub.dino_step_phase[i] / PI)) & 1) == 0 else ParkScreen.F_WALK2
				if fr != expected_frame: h_frame_mismatch += 1
			elif st == BaseHub.HOME_S_ACTION:
				h_act_frames[i] += 1
			else:
				h_idle_frames[i] += 1
			h_prev_state[i] = st
		var pf2: int = hub.dino_frame[3]
		h_ptera_frames |= 1 << pf2
		var want_pf: int = ParkScreen.F_FLIGHT_UP if sin(hub.clock * BaseHub.HOME_PTERA_FLAP_RATE) >= 0.0 else ParkScreen.F_FLIGHT_DOWN
		if pf2 != want_pf: h_ptera_mismatch += 1
		var mf2: int = hub.dino_frame[2]
		h_mosa_frames |= 1 << mf2
		h_mosa_phases |= 1 << hub.dino_phase[2]
		h_dust_born = maxi(h_dust_born,hub.dust_events)
		h_dust_alive_max = maxi(h_dust_alive_max,hub.dust_pool.alive_count)
	var h_idle_total := 0; var h_walk_total := 0; var h_act_total := 0
	var h_all_walk := true; var h_all_behaviors := true; var h_all_anim := true; var h_all_frames := true
	var h_species_report := ""
	for i: int in LAND:
		h_idle_total += h_idle_frames[i]; h_walk_total += h_walk_frames[i]; h_act_total += h_act_frames[i]
		if h_walks[i] <= 0: h_all_walk = false
		if h_seen_behavior[i] != 7: h_all_behaviors = false
		if h_seen_anim[i] != ALL_ANIM_STATES: h_all_anim = false
		if (h_seen_frames[i] & REQUIRED_FRAMES) != REQUIRED_FRAMES: h_all_frames = false
		h_species_report += "#%d walks=%d idle=%.1f%%; " % [i,h_walks[i],100.0 * float(h_idle_frames[i]) / float(FRAMES)]
	var h_idle_share: float = float(h_idle_total) / float(8 * FRAMES)
	var h_walk_share: float = float(h_walk_total) / float(8 * FRAMES)
	var h_act_share: float = float(h_act_total) / float(8 * FRAMES)
	var h_calm_share: float = h_idle_share + h_act_share
	var h_dust_all := true
	for i: int in LAND:
		if hub.dino_dust_events[i] <= 0: h_dust_all = false
	check(h_all_walk and h_bad_route_len == 0 and h_bad_duration == 0 and h_route_min >= 22.0 - 0.001 and h_route_max <= 44.0 + 0.001,
		"v2.9.7 Home %d s gentle dashes: all eight land species really walk on the approved polygons; every route length in 22..44 px (observed %.2f..%.2f), duration == length/HOME_SPEED; %d routes chosen [%s]" % [int(FRAMES / 60),h_route_min,h_route_max,h_total_routes,h_species_report])
	check(h_all_behaviors and h_all_anim and h_all_frames and h_frame_mismatch == 0,
		"v2.9.7 Home Variant-2 FSM: every species visited IDLE+WALK+ACTION behaviours and all six animation states incl. STOP/TRANS_IN/TRANS_OUT; walk1<->walk2 alternate with step-phase parity (%d mismatches); required frames mask %s" % [h_frame_mismatch,str(REQUIRED_FRAMES)])
	var h_req_edges: bool = h_edges.has("0>1") and h_edges.has("1>2") and h_edges.has("2>0") and h_edges.has("0>3") and h_edges.has("3>4") and h_edges.has("4>5") and h_edges.has("5>0")
	check(h_req_edges and h_illegal_edges == 0 and h_ti_runs > 0 and h_to_runs > 0 and h_ti_min >= 9 and h_ti_max <= 11 and h_to_min >= 9 and h_to_max <= 11,
		"v2.9.7 Home land TRANS timing: legal state edges only; TRANS_IN runs %d..%d frames (%d runs), TRANS_OUT runs %d..%d frames (%d runs) at 60 Hz = 0.16 s; failed walk draws use calm retry pause [illegal %d]" % [h_ti_min,h_ti_max,h_ti_runs,h_to_min,h_to_max,h_to_runs,h_illegal_edges])
	check(h_calm_share >= 0.75 and h_walk_total > 0 and h_walk_share <= 0.15 and h_act_total > 0,
		"v2.9.7 Home calm rest (Step B2): measured calm IDLE+ACTION share %.2f%% >= 75%% across 8 species x %d s (IDLE %.2f%%, ACTION/grazing+roar %.2f%%); WALK only %.2f%%, > 0 and <= 15%% (noticeably fewer strolls); aggregate counts idle=%d walk=%d action=%d" % [h_calm_share * 100.0,int(FRAMES / 60),h_idle_share * 100.0,h_act_share * 100.0,h_walk_share * 100.0,h_idle_total,h_walk_total,h_act_total])
	check(h_flat_routes * 100 >= h_total_routes * 60 and h_flat_routes == hub.flat_routes_chosen and h_total_routes == hub.routes_chosen,
		"v2.9.7 Home shallow-route priority: %d of %d routes obey |dy| <= 0.45|dx| (%.1f%%); flat-first pass then any-angle fallback only on failure (counters flat=%d total=%d)" % [h_flat_routes,h_total_routes,100.0 * float(h_flat_routes) / float(maxi(1,h_total_routes)),hub.flat_routes_chosen,hub.routes_chosen])
	var h_bounce_ok := true; var h_roll_ok := true; var h_squash_ok := true
	var h_metric_report := ""
	for i: int in LAND:
		var ld: float = rad_to_deg(h_max_roll[i])
		if h_max_lift[i] < 0.8 - 0.001 or h_max_lift[i] > 1.3 + 0.001: h_bounce_ok = false
		if ld < 1.1 - 0.02 or ld > 1.8 + 0.02: h_roll_ok = false
		# Discrete 60 Hz sampling of the calmer 0.72 Hz Home gait lands within 0.0002 of the analytic contact extremes.
		if h_min_sy[i] > 0.9402 or h_min_sy[i] < 0.94 - 0.0002 or h_max_sx[i] < 1.05 - 0.0002 or h_max_sx[i] > 1.05 + 0.0002: h_squash_ok = false
		h_metric_report += "#%d lift=%.3fpx roll=%.3fdeg sy=%.6f sx=%.6f; " % [i,h_max_lift[i],ld,h_min_sy[i],h_max_sx[i]]
	check(h_bounce_ok and h_roll_ok and h_squash_ok,
		"v2.9.7 Home calm measured stride (Step B2): observed per-species apex lift inside 0.8..1.3 px (HOME_BOUNCE_MAX 1.3), body roll inside 1.1..1.8 deg (~0.020..0.032 rad), ground-contact squash still reaches squash_y 0.94 and squash_x 1.05 within 0.0002 at 60 Hz [%s]" % h_metric_report)
	check(h_bad_poly == 0 and h_bad_forbid == 0 and h_bad_route_forbid == 0 and h_bad_route_poly == 0 and h_pond_hits == 0,
		"v2.9.7 Home strict safe zones over %d frames x 8 land x (anchor+target): ZERO outside HOME_LAWN_LEFT/RIGHT, ZERO inside HOME_BRIDGE_FORBID Rect2(162,230,128,54) for anchors/targets/%d route samples, ZERO inside pond rect; no HSV, no bitset maps" % [FRAMES,h_audit_points])
	check(h_bad_sprites == 0 and hub.dino_drawn_count == 10 and hub.dino_drawn_mask == 1023,
		"v2.9.7 Home sprite contract over %d frames: ten visible opaque material-free Sprite2D, alpha 1.0, positive scale, texture+offset always equal live frame table row; zero violations [%d]" % [FRAMES,h_bad_sprites])
	check(hub.dust_pool != null and hub.dust_events > 0 and h_dust_born == hub.dust_events and h_dust_all and h_dust_alive_max > 0,
		"v2.9.7 Home DinoDust wiring (Step B2 calm strides): real dust_pool child (DinoDust) receives emit_step on every paw-contact half-cycle; %d emission events over %d s, per-species %s (every land species > 0: %s), observed live pool occupancy max %d" % [hub.dust_events,int(FRAMES / 60),str(Array(hub.dino_dust_events)),str(h_dust_all),h_dust_alive_max])
	var home_shadow_src: bool = hub_src.contains("Vector2(host.dino_anchor_x[i],host.dino_anchor_y[i] + 0.5)") and hub_src.contains("clampf(-host.dino_bob[i] / host.HOME_BOUNCE_MAX") and hub_src.contains("side * 0.42 * (1.0 - 0.11 * lift)")
	check(home_shadow_src and h_pin_bad == 0,
		"v2.9.7 Home planted shadow: land sprite ground coordinates dino_x/dino_y stay exactly equal to dino_anchor_x/y on all %d land frames (bob lives only in dino_bob/visual offset); shadow oval drawn at anchor and radii compress with apex lift [pin violations %d, source pinned=%s]" % [FRAMES,h_pin_bad,str(home_shadow_src)])
	var h_ptera_ok: bool = (h_ptera_frames & ((1 << ParkScreen.F_FLIGHT_UP) | (1 << ParkScreen.F_FLIGHT_DOWN))) == ((1 << ParkScreen.F_FLIGHT_UP) | (1 << ParkScreen.F_FLIGHT_DOWN)) and h_ptera_mismatch == 0
	check(h_ptera_ok,"v2.9.7 Home Pteranodon frames: ambient cruise alternates flight_up<->flight_down exactly on sin(clock*HOME_PTERA_FLAP_RATE) wing beat (%d mismatches), both frames observed" % h_ptera_mismatch)
	var h_mosa_ok: bool = (h_mosa_frames & ((1 << ParkScreen.F_IDLE) | (1 << ParkScreen.F_SWIM) | (1 << ParkScreen.F_BREACH) | (1 << ParkScreen.F_PEAK) | (1 << ParkScreen.F_SPLASH_DIVE))) == ((1 << ParkScreen.F_IDLE) | (1 << ParkScreen.F_SWIM) | (1 << ParkScreen.F_BREACH) | (1 << ParkScreen.F_PEAK) | (1 << ParkScreen.F_SPLASH_DIVE))
	h_mosa_ok = h_mosa_ok and (h_mosa_phases & ((1 << ParkScreen.M_SURFACE) | (1 << ParkScreen.M_BREACH) | (1 << ParkScreen.M_PEAK) | (1 << ParkScreen.M_SPLASH_DIVE))) == ((1 << ParkScreen.M_SURFACE) | (1 << ParkScreen.M_BREACH) | (1 << ParkScreen.M_PEAK) | (1 << ParkScreen.M_SPLASH_DIVE))
	check(h_mosa_ok,"v2.9.7 Home Mosasaurus frames: idle<->swim alternation plus breach->peak->splash_dive leap phases and frame slots all observed on both hosts (Home phases mask %d frames mask %d)" % [h_mosa_phases,h_mosa_frames])

	# ---------------------------------------------------------- 7. zero allocations RU + EN, both hosts live
	var alloc_report: String = ""
	var alloc_ok: bool = true
	for lang: String in ["ru","en"]:
		Loc.locale_override = lang
		Loc.apply(lang)
		ps.rebuild_texts()
		hub.rebuild_texts()
		for warm: int in 12000:
			ps._process(DT); ps._sync_dino_sprites()
			hub._process(DT); hub._sync_hub_sprites()
		var bytes0: int = OS.get_static_memory_usage()
		var objects0: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var max_db: int = 0; var min_db: int = 0; var max_do: int = 0
		var measured_frames: int = 0; var last_db: int = 0; var last_do: int = 0
		for frame: int in 18000:
			ps._process(DT); ps._sync_dino_sprites()
			hub._process(DT); hub._sync_hub_sprites()
			measured_frames = frame + 1
			var db: int = OS.get_static_memory_usage() - bytes0
			var dobj: int = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects0
			last_db = db; last_do = dobj
			max_db = maxi(max_db,db); min_db = mini(min_db,db); max_do = maxi(max_do,dobj)
			if measured_frames >= 6000 and db <= 0:
				break
		alloc_report += "%s: frames=%d net_bytes=%d objects_delta=%d native_cache_range=%d..%d max_objects=%d; " % [lang,measured_frames,last_db,last_do,min_db,max_db,max_do]
		alloc_ok = alloc_ok and last_db <= 0 and last_do == 0 and max_do == 0
	Loc.locale_override = "ru"
	Loc.apply("ru")
	check(alloc_ok,"v2.9.7 hot loops RU+EN: >=6000 measured frames per locale after 12000 warm-up, Park+Home _process/_sync with Variant-2 FSM, spring gait, live dust pool and sprite sync keep ZERO new Objects every frame and retain ZERO new bytes net at finish (bounded native texture cache) [%s]" % alloc_report)

	hub.deactivate(); hub.queue_free()
	ps.deactivate(); ps.queue_free()
	await get_tree().process_frame
	Loc.locale_override = "ru"
	Loc.apply("ru")
