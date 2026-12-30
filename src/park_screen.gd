class_name ParkScreen
extends Node2D
## v2.9.4 DEF-18d: interactive full-screen Dinosaur Park (Screen.PARK).
## The 1280x720 owner illustration is loaded lazily with CACHE_MODE_IGNORE on entry and released
## on exit. All ten animated species use the same owner WebPs plus ten pre-mirrored ImageTextures
## created on entry and freed on exit. Animation, VFX and UI drawing are allocation-free hot loops:
## every buffer below is allocated once in setup(), every displayed string is cached in rebuild_texts().

signal navigation_requested(destination: StringName)

# v2.9.5 DEF-18e: the painting lives on a dedicated layer below the single plain Sprite2D per species.
# Ground shadows use the same planted-foot origin; no dinosaur has a shader or material override.
class ParkBackdrop extends Node2D:
	var host = null
	func _draw() -> void:
		if host == null or not host.active:
			return
		if host.art != null:
			draw_texture_rect(host.art,Rect2(0.0,0.0,1280.0,720.0),false)
		else:
			draw_rect(Rect2(0.0,0.0,1280.0,720.0),Color("173a3c"))
		var mask: int = int(host.rescued_mask)
		if (mask & (1 << 3)) != 0:
			draw_set_transform(Vector2(host.dino_anchor_x[3],host.dino_anchor_y[3] + host.PTERA_SHADOW_DY),0.0,Vector2(1.0,0.33))
			draw_circle(Vector2.ZERO,host.PTERA_SHADOW_RADIUS,Color(0.03,0.09,0.09,host.dino_shadow_alpha[3]))
			draw_circle(Vector2.ZERO,host.PTERA_SHADOW_RADIUS * 0.58,Color(0.03,0.09,0.08,host.dino_shadow_alpha[3] * 0.7))
		for slot: int in 8:
			var i: int = host.dino_order[slot]
			if (mask & (1 << i)) == 0 or host.DINO_KINDS[i] != 0:
				continue
			var side: float = host.DINO_SIDES[i]
			# The oval never follows the lifted sprite: it stays at the planted ground anchor and
			# only compresses slightly as the body rises to the apex of a springy step.
			var lift: float = clampf((host.dino_anchor_y[i] - host.dino_y[i]) / host.PARK_BOUNCE_MAX,0.0,1.0)
			draw_set_transform(Vector2(host.dino_anchor_x[i],host.dino_anchor_y[i] + 0.5),0.0,Vector2(1.0,0.34))
			draw_circle(Vector2.ZERO,side * 0.32 * (1.0 - 0.11 * lift),Color(0.02,0.055,0.045,0.16))
			draw_circle(Vector2.ZERO,side * 0.22 * (1.0 - 0.09 * lift),Color(0.02,0.055,0.04,0.15))
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

const SCENE_PATH := "res://assets/scenes/scene_11_dino_park.webp"
# v2.9.5 DEF-18e: one plain Sprite2D per dinosaur. Geometry below is measured from RGBA alpha >= 0.15.
const Z_BACKDROP := -100
const Z_DUST := -60
const Z_DINO_BACK := -50
const DINO_COUNT := 10
# Compact shared illustration scale: leaves verified dry margins for the calm patrol corridors.
const PARK_ART_SCALE := 0.85
const DINO_ART := [
	preload("res://assets/ui/dino/dino_00_raptor.webp"),preload("res://assets/ui/dino/dino_01_spino.webp"),
	preload("res://assets/ui/dino/dino_02_mosa.webp"),preload("res://assets/ui/dino/dino_03_ptera.webp"),
	preload("res://assets/ui/dino/dino_04_trex.webp"),preload("res://assets/ui/dino/dino_05_trice.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo.webp"),preload("res://assets/ui/dino/dino_07_stego.webp"),
	preload("res://assets/ui/dino/dino_08_brachio.webp"),preload("res://assets/ui/dino/dino_09_diplo.webp")]
const DINO_ACTION_ART := [
	preload("res://assets/ui/dino/dino_00_raptor_action.webp"),preload("res://assets/ui/dino/dino_01_spino_action.webp"),
	preload("res://assets/ui/dino/dino_02_mosa_action.webp"),preload("res://assets/ui/dino/dino_03_ptera_action.webp"),
	preload("res://assets/ui/dino/dino_04_trex_action.webp"),preload("res://assets/ui/dino/dino_05_trice_action.webp"),
	preload("res://assets/ui/dino/dino_06_ankylo_action.webp"),preload("res://assets/ui/dino/dino_07_stego_action.webp"),
	preload("res://assets/ui/dino/dino_08_brachio_action.webp"),preload("res://assets/ui/dino/dino_09_diplo_action.webp")]
const DINO_SIDES: Array[float] = [96.0,138.0,132.0,148.0,146.0,116.0,108.0,112.0,142.0,136.0]
const DINO_KINDS: Array[int] = [0,0,1,2,0,0,0,0,0,0] # 0 land, 1 water, 2 air
const DINO_NATIVE_FACING: Array[int] = [1,1,1,1,1,1,1,1,1,1]
# ------------------------------- v2.9.7 DEF-18g Variant-2 animation tables -----------------------
# Every species owns a full row of frame slots. F_IDLE/F_ACTION are the two owner base WebPs;
# all other slots ask the optional extended-frame table for <slug>_<frame>.webp (or .png) under
# assets/ui/dino/. Missing files silently resolve to the documented base idle/action slot.
const F_IDLE := 0
const F_WALK1 := 1
const F_WALK2 := 2
const F_STOP := 3
const F_TRANS_IN := 4
const F_TRANS_OUT := 5
const F_ACTION := 6
const F_TAKEOFF := 7
const F_FLIGHT_UP := 8
const F_FLIGHT_DOWN := 9
const F_LANDING := 10
const F_SWIM := 11
const F_BREACH := 12
const F_PEAK := 13
const F_SPLASH_DIVE := 14
const F_COUNT := 15
const EXT_FRAME_SLUGS: Array[String] = ["", "walk1", "walk2", "stop", "trans", "trans", "", "takeoff", "flight_up", "flight_down", "landing", "swim", "breach", "peak", "splash_dive"]
const FRAME_FALLBACK_ACTION: Array[int] = [0,0,0,0,0,1,1,0,0,0,0,0,1,1,1]
const DINO_SLUGS: Array[String] = ["dino_00_raptor","dino_01_spino","dino_02_mosa","dino_03_ptera","dino_04_trex","dino_05_trice","dino_06_ankylo","dino_07_stego","dino_08_brachio","dino_09_diplo"]
# Variant-2 behavioural states for the eight land species. Ptera uses P_* and Mosa uses M_*.
const ANIM_IDLE := 0
const ANIM_WALK := 1
const ANIM_STOP := 2
const ANIM_TRANS_IN := 3
const ANIM_ACTION := 4
const ANIM_TRANS_OUT := 5
const ANIM_TRANS_TIME := 0.16
const ANIM_STOP_TIME := 0.14
const ANIM_ACTION_RECOVER := 0.12
# v2.9.7 Step B2 calm measured stride. Each land species keeps its own gentle lift and roll:
# lift stays in 1.4..2.0 px (PARK_BOUNCE_MAX = 2.0) and roll in 0.024..0.036 rad (~1.4..2.1 deg).
# Contact squash is derived from the step phase, never from an elastic sprite.
const DINO_BOUNCE_PX: Array[float] = [1.85,1.80,0.0,0.0,2.00,1.70,1.75,1.80,1.85,1.90]
const DINO_ROLL_RAD: Array[float] = [0.034,0.032,0.0,0.0,0.036,0.030,0.031,0.032,0.033,0.034]
const PARK_BOUNCE_MAX := 2.0
const DUST_REDRAW_WARM_TICKS := 180
const STEP_IMPULSE_K := 0.012
# --- Measured alpha silhouettes (all twenty files, threshold alpha > 0.15) ----------------------
# bottom_y_px is the lowest opaque pixel row (zero-based, inclusive).
# foot_center_x_px is the boundary-coordinate centre of the lowest 12% band of the opaque
# silhouette: (min_x + max_x + 1) / 2. The patrol anchors below are planted at this point.
const DINO_IDLE_BOTTOM_Y: Array[int] = [210,236,211,230,236,233,231,204,243,236]
const DINO_ACTION_BOTTOM_Y: Array[int] = [231,236,238,240,246,208,231,204,196,236]
const DINO_IDLE_FOOT_CENTER_X: Array[float] = [114.0,124.0,144.5,150.5,121.0,126.0,134.0,139.0,130.0,137.0]
const DINO_ACTION_FOOT_CENTER_X: Array[float] = [125.0,124.0,91.5,144.5,122.0,133.0,140.5,159.5,156.5,156.0]
# Torso/leg scale of ACTION relative to IDLE, fitted to lower-body opaque stroke widths.
# Five grazing edits and the two sauropods: the core body is already the same size or slightly
# different. Raptor/T-Rex actions are ~3.5% larger; Triceratops is ~15% smaller; Brachio core is
# ~3.2% smaller. Mosa and Ptera keep the same body scale (pose changes are pure articulation).
const ACTION_SCALE_MULT: Array[float] = [0.965,1.000,1.000,1.000,0.963,1.150,1.000,1.000,1.032,1.000]
# Non-land anchors: Mosa is centred on its opaque body box in both poses. Ptera is centred in
# flight (IDLE) and hangs from its claw/foot anchor in the perched ACTION portrait.
const MOSA_BODY_CENTER: Array[Vector2] = [Vector2(127.5,128.0),Vector2(126.5,130.5)]
const PTERA_FLIGHT_CENTER: Array[float] = [125.0,129.0] # idle opaque bbox centre in pixels
# --- Pure squash-swap animation -----------------------------------------------------------------
const SWAP_HALF_TIME := 0.07
const SWAP_TIME := 0.14
const SQUASH_LOW := 0.94
const SQUASH_HIGH := 1.05
const BREATH_NORM := 0.012
const WALK_RAMP := 0.15
const WALK_BOB_PX := 1.8
const WALK_SWAY_RAD := 0.025
const GRAZE_NOD_RAD := 0.025
const DINO_STEP_HZ: Array[float] = [0.95,0.84,0.0,0.0,0.88,0.72,0.74,0.72,0.79,0.82]
const DINO_BREATH_PERIOD: Array[float] = [3.20,3.60,0.0,0.0,3.88,3.45,4.10,4.30,3.75,4.45]
const CAPTION_TIME := 3.5
const ROAR_TIME := 1.40
const HERB_JOY_TIME := 1.05
const SPLASH_TIME := 1.35
const PTERA_CALL_TIME := 3.0
const PARK_IDLE := 0
const PARK_WALK := 1
const PARK_GRAZE := 2
const PARK_ROAR := 3

# ------------------------------- v2.9.6 autonomous park life --------------------------------
# Each species owns its state, timer and LCG stream. No shared clock/period drives behaviour.
const LAND_IDS: Array[int] = [0,1,4,5,6,7,8,9]
const PRED_ROARERS: Array[int] = [0,1,4]
const PARK_CHEWS: Array[int] = [0,0,0,0,0,3,4,3,4,4]
const PRED_ROAR_RAD := 0.022
const S_IDLE := 0
const S_WALK := 1
const S_ACTION := 2
const ACT_GRAZE := 1
const ACT_ROAR := 2
# v2.9.7 Step B2 measured calm stroll: slower speeds (-21..-24%), long quiet pauses and unhurried grazing.
const PARK_SPEED: Array[float] = [29.0,19.0,0.0,0.0,18.0,21.0,20.0,22.0,17.0,17.0]
const PARK_INITIAL_IDLE_MIN := 3.5
const PARK_INITIAL_IDLE_MAX := 9.5
const PARK_AFTER_WALK_IDLE_MIN := 4.5
const PARK_AFTER_WALK_IDLE_MAX := 9.5
const PARK_AFTER_ACTION_IDLE_MIN := 4.0
const PARK_AFTER_ACTION_IDLE_MAX := 8.5
const PARK_TURN_IDLE_MIN := 3.5
const PARK_TURN_IDLE_MAX := 7.5
const PARK_RETRY_IDLE_MIN := 3.5
const PARK_RETRY_IDLE_MAX := 7.5
const PARK_GRAZE_MIN_TIME := 4.0
const PARK_GRAZE_MAX_TIME := 7.0
const PARK_ROAR_MIN_TIME := 1.4
const PARK_ROAR_MAX_TIME := 1.9
const PARK_WALK_CHANCE := 320
const PARK_ACTION_CHANCE := 860
const PARK_MAX_GRAZERS := 3
const PARK_WALK_MIN := 45.0
const PARK_WALK_MAX := 105.0
const PARK_FLAT_ANGLE := 0.4228539261
const PARK_TARGET_FLAT_TRIES := 384
const PARK_TARGET_ANY_TRIES := 256
const PARK_TARGET_TRIES := 512
const PARK_KEEP_DX := 88.0
const PARK_KEEP_DY := 42.0
const PARK_KEEP_DIST := 72.0
const HERB_HOP_TIME := 0.62
const HERB_HOP_PX := 0.12
# Non-land timers.
const MOSA_CX := 347.0
const MOSA_CY := 552.0
const MOSA_AX := 74.0
const MOSA_AY := 8.0
const MOSA_ORBIT_PERIOD := 28.0
const MOSA_SURFACE_PHASE := 0.7
const MOSA_BOB_PX := 2.4
const MOSA_LEAP_TIME := 2.0
const MOSA_LEAP_PX := 24.0
const MOSA_PAUSE_MIN := 1.2
const MOSA_PAUSE_MAX := 4.2
const MOSA_COOLDOWN_MIN := 11.0
const MOSA_COOLDOWN_MAX := 19.0
const MOSA_RIPPLES := 3
const MOSA_DROPLETS := 14
const M_SURFACE := 0
const M_BREACH := 1
const M_PEAK := 2
const M_SPLASH_DIVE := 3
const M_REACT := 4
const MOSA_BREACH_END := 0.32
const MOSA_PEAK_END := 0.58
const MOSA_SWIM_HALF := 0.62
const PTERA_FLIGHT_CX := 900.0
const PTERA_FLIGHT_CY := 138.0
const PTERA_FLIGHT_AX := 160.0
const PTERA_FLIGHT_AY := 22.0
const PTERA_U_START := 0.73
const PTERA_BANK_RAD := 0.060
const PTERA_FLAP_LOW := 0.93
const PTERA_FLAP_SPAN := 0.12
const PTERA_FLAP_RATE := 4.8
const PTERA_PERCH_POS := Vector2(386.0,157.0)
const PTERA_PERCH_SCALE := 1.0
const PTERA_ORBIT_TIME := 18.0
const PTERA_CRUISE_MIN := 10.5
const PTERA_CRUISE_MAX := 17.0
const PTERA_PERCH_MIN := 6.0
const PTERA_PERCH_MAX := 12.0
const PTERA_TAKEOFF_TIME := 2.0
const PTERA_LANDING_TIME := 2.0
const PTERA_SHADOW_DY := 176.0
const PTERA_SHADOW_RADIUS := 32.0
const PTERA_SHADOW_ALPHA := 0.17
const P_PERCH := 0
const P_TAKEOFF := 1
const P_CRUISE := 2
const P_LANDING := 3
const P_CALL := 4

# v2.9.7 Step B2: at most two land walkers at once; the rest keep resting or grazing.
const PARK_MAX_WALKERS := 2
# v2.9.6 Step A-bis: ONE shared dry meadow bitmap for all seven right-meadow species, extended
# to the real clean-grass edge under the fence (y=275..600, x=780..1160; approved cells exist
# from y=275). Validated from the opaque planted-foot band (bottom 24% rows) of IDLE/ACTION x
# both facings: dry G/g/Y painted ground only (never water/stone/wood/deep bushes/fence),
# eroded 1 px. All seven use this common meadow. Trike keeps its separate warm stone/grass
# terrace. Both are exact zlib-compressed bitmaps; runtime keeps 2 decoded buffers (15526 and
# 1081 bytes) instead of 8 separate masks. Base64: 126384 -> 1780 chars (71.0x smaller).
# ------------------------------- v2.9.7: approved hand-authored safe meadow --------------------
# ONE explicit strict convexity-checked polygon for all eight land species (#0,#1,#4,#5,#6,#7,#8,#9,
# including Triceratops #5). Runtime never samples HSV or painted colour: starts, targets and every
# 2 px sample of every straight route must be strictly inside this polygon and outside the bridge.
const PARK_MEADOW_POLY: Array[Vector2] = [
	Vector2(975.0,315.0),Vector2(1085.0,315.0),Vector2(1120.0,380.0),Vector2(1130.0,445.0),
	Vector2(1095.0,505.0),Vector2(1040.0,565.0),Vector2(990.0,590.0),Vector2(845.0,590.0),
	Vector2(775.0,545.0),Vector2(780.0,505.0),Vector2(875.0,460.0),Vector2(895.0,415.0),
	Vector2(950.0,370.0),Vector2(965.0,340.0)]
const PARK_MEADOW_X0 := 775
const PARK_MEADOW_Y0 := 315
const PARK_MEADOW_W := 356
const PARK_MEADOW_H := 276
# Hard bridge/rail exclusion: zero anchors, zero goals and zero sampled route points inside.
const PARK_BRIDGE_FORBID := Rect2(480.0,300.0,360.0,195.0)
const LANTERN_COUNT := 4
const LANTERN_X: Array[float] = [482.0,826.0,1170.0,1164.0]
const LANTERN_Y: Array[float] = [391.0,424.0,352.0,590.0]
const BACK_BTN := Rect2(24.0,22.0,184.0,48.0)
const BASE_BTN := Rect2(1054.0,22.0,202.0,48.0)
const STATUS_RECT := Rect2(892.0,29.0,148.0,34.0)
const CAPTION_RECT := Rect2(160.0,610.0,960.0,88.0)
const EMPTY_RECT := Rect2(300.0,278.0,680.0,178.0)
const EMPTY_TEXT_RU := "Парк готов к заселению! Спасай динозавров в Кампании и из Золотых яиц."
const HEART_GLYPH := "!"
const REPLIES_RU: Array[String] = [
	"Артём: Он первый встречает меня у мостика и радостно машет хвостом!",
	"Профессор Ирина: Наш парусник любит тёплый ветер и свежую рыбу.",
	"Артём: Смотри, как он пускает пузыри — будто тихонько смеётся под водой!",
	"Профессор Ирина: С высоты он первым видит, где мы оставили чай и печенье.",
	"Артём: Грозный снаружи, а для нас бережёт самое уютное место у костра.",
	"Профессор Ирина: Наш рогатый садовник очень аккуратно подстригает луг.",
	"Артём: Его панцирь крепкий, как любимая чашка, и всегда защитит друзей.",
	"Профессор Ирина: Он тихонько шуршит пластинами, когда слушает наши сказки.",
	"Артём: С его длинной шеи удобнее всего смотреть закат — почти с облака!",
	"Профессор Ирина: Он доставляет всем приветы с другого конца луга."]
const REPLIES_EN: Array[String] = [
	"Artyom: He is always first to greet me at the bridge and wag his tail!",
	"Professor Irina: Our little sailor loves a warm breeze and fresh fish.",
	"Artyom: Look at his bubbles — it sounds like he is giggling underwater!",
	"Professor Irina: From up high he is first to spot where we left tea and cookies.",
	"Artyom: Fierce on the outside, but he saves the coziest seat by our campfire.",
	"Professor Irina: Our horned gardener trims the meadow with wonderful care.",
	"Artyom: His armour is as sturdy as a favourite mug and always keeps friends safe.",
	"Professor Irina: His plates rustle softly whenever he listens to our bedtime stories.",
	"Artyom: His long neck is the best place to watch the sunset — almost from a cloud!",
	"Professor Irina: He carries warm hellos from one end of the meadow to the other."]

var save: SaveManager = null
var clock := 0.0
var audio: SoundRack = null
var active := false
var art: Texture2D = null
var dino_drawn_mask := 0
var dino_drawn_count := 0
var rescued_mask := 0
var rescued_count := 0
var mirrored_art: Array[Texture2D] = []
var action_mirrored_art: Array[Texture2D] = []
var backdrop: ParkBackdrop = null
var dust_pool: DinoDust = null
var dino_sprites: Array[Sprite2D] = []
# Fixed-size per-visit buffers. Evaluators only assign existing slots; nothing allocates per frame.
var dino_x := PackedFloat32Array()
var dino_y := PackedFloat32Array()
var dino_angle := PackedFloat32Array()
var dino_scale_x := PackedFloat32Array()
var dino_scale_y := PackedFloat32Array()
var dino_width_factor := PackedFloat32Array()
var dino_breath_y := PackedFloat32Array()
var dino_squash_x := PackedFloat32Array()
var dino_squash_y := PackedFloat32Array()
var dino_walk_weight := PackedFloat32Array()
var dino_graze := PackedFloat32Array()
var dino_roar_env := PackedFloat32Array()
var dino_roar_elapsed := PackedFloat32Array()
var dino_herb_elapsed := PackedFloat32Array()
var dino_mouth_x := PackedFloat32Array()
var dino_mouth_y := PackedFloat32Array()
var dino_hit_x := PackedFloat32Array()
var dino_hit_y := PackedFloat32Array()
var dino_hit_hw := PackedFloat32Array()
var dino_hit_hh := PackedFloat32Array()
var dino_shadow_alpha := PackedFloat32Array()
var dino_shadow_y := PackedFloat32Array()
var dino_facing := PackedInt32Array()
var dino_mirror := PackedInt32Array()
var dino_phase := PackedInt32Array()
var dino_order := PackedInt32Array()
var dino_z := PackedInt32Array()
var dino_action_target := PackedFloat32Array()
var dino_step_phase := PackedFloat32Array()
var dino_frame := PackedInt32Array()
var dino_anim_state := PackedInt32Array()
var dino_anim_elapsed := PackedFloat32Array()
var dino_step_mark := PackedInt32Array()
var dino_dust_events := PackedInt32Array()
var frame_tex: Array[Texture2D] = []
var frame_tex_mirrored: Array[Texture2D] = []
var frame_ext_present := PackedInt32Array()
var routes_chosen := 0
var flat_routes_chosen := 0
var dust_events := 0
var dust_warm_ticks := 0
var react_time := PackedFloat32Array()
var dino_anchor_x := PackedFloat32Array()
var dino_anchor_y := PackedFloat32Array()
var dino_start_x := PackedFloat32Array()
var dino_start_y := PackedFloat32Array()
var dino_target_x := PackedFloat32Array()
var dino_target_y := PackedFloat32Array()
var dino_state := PackedInt32Array()
var dino_action_kind := PackedInt32Array()
var dino_pending := PackedInt32Array()
var dino_rng := PackedInt32Array()
var dino_timer := PackedFloat32Array()
var dino_state_len := PackedFloat32Array()
var dino_react_base_x := PackedFloat32Array()
var dino_react_base_y := PackedFloat32Array()
var walk_cursor := 0
# -1 uses monotonic uptime; tests may set a fixed non-negative seed before activate().
var behavior_seed_override: int = -1
var mosa_theta := 0.0
var mosa_next_extreme := 0.0
var mosa_paused := 0
var mosa_pause_left := 0.0
var mosa_leap_left := 0.0
var mosa_leap_total := 0.0
var mosa_cooldown := 0.0
var mosa_base_x := 0.0
var mosa_base_y := 0.0
var ptera_mode := P_PERCH
var ptera_timer := 0.0
var ptera_total := 0.0
var ptera_u := 0.0
var back_label := ""
var base_label := ""
var status_text := ""
var bonus_prefix := ""
var empty_title := ""
var empty_lines := PackedStringArray()
var caption_titles: Array[String] = []
var caption_replies: Array[String] = []
var caption_index := -1
var caption_time := 0.0
var heart_shape := PackedVector2Array()
var btn_style := StyleBoxFlat.new()
var pill_style := StyleBoxFlat.new()
var caption_style := StyleBoxFlat.new()
var empty_style := StyleBoxFlat.new()

func setup(storage: SaveManager, sound: SoundRack) -> void:
	save = storage
	audio = sound
	visible = false
	set_process(false)
	heart_shape = PackedVector2Array([Vector2(-0.52,0.06),Vector2(0.52,0.06),Vector2(0.0,0.74)])
	btn_style.bg_color = Color(0.035,0.07,0.14,0.82)
	btn_style.border_color = Color(0.95,0.80,0.38,0.82)
	btn_style.set_corner_radius_all(16)
	btn_style.set_border_width_all(1.6)
	btn_style.shadow_color = Color(0.01,0.03,0.06,0.28)
	btn_style.shadow_size = 4
	pill_style.bg_color = Color(0.035,0.075,0.13,0.76)
	pill_style.border_color = Color(0.55,0.88,0.84,0.54)
	pill_style.set_corner_radius_all(15)
	pill_style.set_border_width_all(1.3)
	pill_style.shadow_color = Color(0.01,0.03,0.06,0.22)
	pill_style.shadow_size = 3
	caption_style.bg_color = Color(0.028,0.06,0.12,0.86)
	caption_style.border_color = Color(0.96,0.82,0.44,0.82)
	caption_style.set_corner_radius_all(20)
	caption_style.set_border_width_all(1.6)
	caption_style.shadow_color = Color(0.01,0.025,0.05,0.32)
	caption_style.shadow_size = 6
	empty_style.bg_color = Color(0.04,0.075,0.13,0.88)
	empty_style.border_color = Color(0.95,0.82,0.48,0.84)
	empty_style.set_corner_radius_all(24)
	empty_style.set_border_width_all(1.8)
	empty_style.shadow_color = Color(0.01,0.025,0.05,0.35)
	empty_style.shadow_size = 8
	caption_titles.resize(10)
	caption_replies.resize(10)
	_allocate_buffers()
	_build_sprite_pool()
	rebuild_texts()

func _build_sprite_pool() -> void:
	backdrop = ParkBackdrop.new()
	backdrop.host = self
	backdrop.name = "ParkBackdrop"
	backdrop.z_index = Z_BACKDROP
	backdrop.visible = false
	add_child(backdrop)
	dust_pool = DinoDust.new()
	dust_pool.z_index = Z_DUST
	dust_pool.visible = false
	add_child(dust_pool)
	for i: int in DINO_COUNT:
		var sprite := Sprite2D.new()
		sprite.name = "Dino_%02d" % i
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.visible = false
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE
		sprite.z_index = Z_DINO_BACK
		sprite.modulate = Color.WHITE
		# material stays null: plain RGBA texture in one Sprite2D; no material override, no shader.
		add_child(sprite)
		dino_sprites.append(sprite)

func _allocate_buffers() -> void:
	dino_x.resize(10); dino_y.resize(10); dino_angle.resize(10); dino_scale_x.resize(10); dino_scale_y.resize(10)
	dino_width_factor.resize(10); dino_breath_y.resize(10); dino_squash_x.resize(10); dino_squash_y.resize(10)
	dino_walk_weight.resize(10); dino_graze.resize(10)
	dino_roar_env.resize(10); dino_roar_elapsed.resize(10); dino_herb_elapsed.resize(10)
	dino_mouth_x.resize(10); dino_mouth_y.resize(10); dino_hit_x.resize(10); dino_hit_y.resize(10); dino_hit_hw.resize(10); dino_hit_hh.resize(10)
	dino_shadow_alpha.resize(10); dino_shadow_y.resize(10); react_time.resize(10)
	dino_anchor_x.resize(10); dino_anchor_y.resize(10); dino_start_x.resize(10); dino_start_y.resize(10); dino_target_x.resize(10); dino_target_y.resize(10)
	dino_timer.resize(10); dino_state_len.resize(10); dino_react_base_x.resize(10); dino_react_base_y.resize(10)
	dino_x.fill(0.0); dino_y.fill(0.0); dino_angle.fill(0.0); dino_scale_x.fill(1.0); dino_scale_y.fill(1.0)
	dino_width_factor.fill(1.0); dino_breath_y.fill(1.0); dino_squash_x.fill(1.0); dino_squash_y.fill(1.0)
	dino_walk_weight.fill(0.0); dino_graze.fill(0.0); dino_roar_env.fill(0.0); dino_roar_elapsed.fill(-1.0); dino_herb_elapsed.fill(-1.0)
	dino_mouth_x.fill(0.0); dino_mouth_y.fill(0.0); dino_hit_x.fill(0.0); dino_hit_y.fill(0.0); dino_hit_hw.fill(0.0); dino_hit_hh.fill(0.0)
	dino_shadow_alpha.fill(0.0); dino_shadow_y.fill(0.0); react_time.fill(0.0)
	dino_anchor_x.fill(0.0); dino_anchor_y.fill(0.0); dino_start_x.fill(0.0); dino_start_y.fill(0.0); dino_target_x.fill(0.0); dino_target_y.fill(0.0)
	dino_timer.fill(0.0); dino_state_len.fill(0.0); dino_react_base_x.fill(0.0); dino_react_base_y.fill(0.0)
	dino_facing.resize(10); dino_mirror.resize(10); dino_phase.resize(10); dino_order.resize(10)
	dino_state.resize(10); dino_action_kind.resize(10); dino_pending.resize(10); dino_rng.resize(10)
	dino_facing.fill(1); dino_mirror.fill(0); dino_phase.fill(0); dino_order.fill(0)
	dino_state.fill(S_IDLE); dino_action_kind.fill(0); dino_pending.fill(0); dino_rng.fill(1)
	dino_z.resize(10); dino_z.fill(Z_DINO_BACK)
	dino_action_target.resize(10); dino_action_target.fill(0.0)
	dino_step_phase.resize(10); dino_step_phase.fill(0.0)
	dino_frame.resize(10); dino_anim_state.resize(10); dino_anim_elapsed.resize(10); dino_step_mark.resize(10); dino_dust_events.resize(10)
	dino_frame.fill(F_IDLE); dino_anim_state.fill(ANIM_IDLE); dino_anim_elapsed.fill(0.0); dino_step_mark.fill(0); dino_dust_events.fill(0)
	frame_ext_present.resize(10); frame_ext_present.fill(0)
	frame_tex.clear(); frame_tex_mirrored.clear()
	routes_chosen = 0; flat_routes_chosen = 0; dust_events = 0

# ------------------------------- v2.9.7 Variant-2 frame table engine -----------------------------
# Step A2: 30 owner frames are delivered. Each extended slot probes <slug>_<suffix>.webp/.png once
# on activation; present files resolve to the real art, while frames without owner art (STOP,
# LANDING, BREACH) keep their documented base idle/action fallback. No probing in _process/_draw.
# v2.9.7 Step A2 measured anchors/scales for the 30 delivered extended WebPs (256x256, RGBA,
# opaque = alpha/255 > 0.15). Index = species * F_COUNT + frame. Only loaded ext slots read these
# tables; absent slots and the original base IDLE/ACTION art keep the A1 tables above.
# EXT_FRAME_ANCHOR_X/Y: boundary coordinates (foot_center_x,bottom_y+1) for land; opaque bbox
# boundary centre (cx,cy) for Mosa #02 and Ptera #03. EXT_FRAME_SCALE_MULT: pose multiplier
# normalising the measured drawing to IDLE body scale (spino walk2 = 1.210); trans copies the
# action-family correction of its own species. F_TRANS_IN and F_TRANS_OUT share one trans art.
# Extended-frame anchor X in 256px texture boundary coordinates: land foot_center_x; #02/#03 opaque bbox centre x. Index = species * F_COUNT + frame.
const EXT_FRAME_ANCHOR_X: Array[float] = [
	0.0, 119.5, 112.0, 0.0, 125.0, 125.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #00
	0.0, 116.0, 121.5, 0.0, 124.0, 124.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #01
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 128.0, 0.0, 128.5, 129.0, # #02
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 127.5, 127.5, 127.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #03
	0.0, 112.0, 74.0, 0.0, 122.0, 122.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #04
	0.0, 124.5, 125.5, 0.0, 112.0, 112.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #05
	0.0, 133.0, 133.0, 0.0, 134.0, 134.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #06
	0.0, 138.5, 142.0, 0.0, 139.0, 139.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #07
	0.0, 130.0, 136.0, 0.0, 126.0, 126.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #08
	0.0, 139.0, 143.0, 0.0, 137.0, 137.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 # #09
]
# Extended-frame anchor Y in boundary coordinates: land bottom_y + 1 (bottom edge of last opaque row); #02/#03 opaque bbox centre y. Index = species * F_COUNT + frame.
const EXT_FRAME_ANCHOR_Y: Array[float] = [
	0.0, 210.0, 211.0, 0.0, 232.0, 232.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #00
	0.0, 237.0, 217.0, 0.0, 237.0, 237.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #01
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 128.5, 0.0, 132.5, 129.5, # #02
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 137.0, 114.5, 142.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #03
	0.0, 237.0, 237.0, 0.0, 247.0, 247.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #04
	0.0, 234.0, 234.0, 0.0, 209.0, 209.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #05
	0.0, 232.0, 232.0, 0.0, 232.0, 232.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #06
	0.0, 205.0, 205.0, 0.0, 205.0, 205.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #07
	0.0, 244.0, 244.0, 0.0, 197.0, 197.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, # #08
	0.0, 237.0, 237.0, 0.0, 237.0, 237.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 # #09
]
# Measured pose multiplier for loaded extended frames only: spino walk2 = 1.210 (raw drawing ~0.826x IDLE); trans uses the action-family correction of its species (raptor .965, T-Rex .963, Triceratops 1.150, Brachio 1.032); all other delivered frames are already at IDLE scale 1.0.
const EXT_FRAME_SCALE_MULT: Array[float] = [
	1.0, 1.000, 1.000, 1.0, 0.965, 0.965, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #00
	1.0, 1.000, 1.210, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #01
	1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.000, 1.0, 1.000, 1.000, # #02
	1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.000, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, # #03
	1.0, 1.000, 1.000, 1.0, 0.963, 0.963, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #04
	1.0, 1.000, 1.000, 1.0, 1.150, 1.150, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #05
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #06
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #07
	1.0, 1.000, 1.000, 1.0, 1.032, 1.032, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, # #08
	1.0, 1.000, 1.000, 1.0, 1.000, 1.000, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0 # #09
]
func _try_load_extended_frame(slug: String, suffix: String) -> Texture2D:
	var path: String = "res://assets/ui/dino/%s_%s.webp" % [slug,suffix]
	if ResourceLoader.exists(path,"Texture2D"):
		var res: Resource = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_REUSE)
		if res is Texture2D:
			return res as Texture2D
	path = "res://assets/ui/dino/%s_%s.png" % [slug,suffix]
	if ResourceLoader.exists(path,"Texture2D"):
		var res_png: Resource = ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_REUSE)
		if res_png is Texture2D:
			return res_png as Texture2D
	return null

func _frame_applies(i: int, frame: int) -> bool:
	if DINO_KINDS[i] == 0:
		return frame >= F_WALK1 and frame <= F_TRANS_OUT
	if DINO_KINDS[i] == 1:
		return frame == F_SWIM or (frame >= F_BREACH and frame <= F_SPLASH_DIVE)
	if DINO_KINDS[i] == 2:
		return frame >= F_TAKEOFF and frame <= F_LANDING
	return false

func _prepare_extended_frames() -> void:
	frame_tex.clear()
	frame_tex_mirrored.clear()
	frame_ext_present.fill(0)
	for i: int in DINO_COUNT:
		for frame: int in F_COUNT:
			var fb_action: bool = FRAME_FALLBACK_ACTION[frame] != 0
			var plain: Texture2D = DINO_ACTION_ART[i] if fb_action else DINO_ART[i]
			var mir: Texture2D = action_mirrored_art[i] if fb_action else mirrored_art[i]
			var suffix: String = EXT_FRAME_SLUGS[frame]
			if not suffix.is_empty() and _frame_applies(i,frame):
				var ext: Texture2D = _try_load_extended_frame(DINO_SLUGS[i],suffix)
				if ext != null:
					plain = ext
					var img: Image = ext.get_image().duplicate()
					img.flip_x()
					mir = ImageTexture.create_from_image(img)
					frame_ext_present[i] |= 1 << frame
			frame_tex.append(plain)
			frame_tex_mirrored.append(mir)

func _frame_pose_multiplier(i: int, frame: int) -> float:
	# Loaded owner frame: its own measured scale, never ACTION_SCALE_MULT.
	if (frame_ext_present[i] & (1 << frame)) != 0:
		return EXT_FRAME_SCALE_MULT[i * F_COUNT + frame]
	# Absent slot only: the original A1 fallback rule (idle scale 1.0 or base ACTION correction).
	if FRAME_FALLBACK_ACTION[frame] != 0:
		return ACTION_SCALE_MULT[i]
	return 1.0

func _frame_texture(i: int, frame: int, mirrored: bool) -> Texture2D:
	var idx: int = i * F_COUNT + frame
	return frame_tex_mirrored[idx] if mirrored else frame_tex[idx]

func _frame_anchor_offset(i: int, frame: int, mirrored: bool) -> Vector2:
	if (frame_ext_present[i] & (1 << frame)) != 0:
		# Loaded owner frame: its own measured anchor; FRAME_FALLBACK_ACTION is irrelevant here.
		var ext_idx: int = i * F_COUNT + frame
		var ext_x: float = EXT_FRAME_ANCHOR_X[ext_idx]
		return Vector2(ext_x - 128.0 if mirrored else 128.0 - ext_x,128.0 - EXT_FRAME_ANCHOR_Y[ext_idx])
	# Absent slot only: base idle/action art through the original A1 fallback geometry.
	var action_bit: int = 2 if FRAME_FALLBACK_ACTION[frame] != 0 else 0
	return _anchor_offset(i,action_bit + (1 if mirrored else 0))

# Reset only transition timing. Snapshots use this through evaluate_poses(..., true).
func _reset_dino_swaps() -> void:
	for i: int in DINO_COUNT:
		dino_anim_state[i] = ANIM_IDLE
		dino_anim_elapsed[i] = 0.0
		dino_frame[i] = F_IDLE
		dino_step_mark[i] = 0
		dino_squash_x[i] = 1.0
		dino_squash_y[i] = 1.0

# Variant-2 state machine driver for the eight land species. All branches and buffers are fixed;
# there is no Array/Dictionary/String creation in this hot path.
func _advance_dino_swaps(delta: float, snap: bool) -> void:
	if snap:
		for k: int in 8:
			var i: int = LAND_IDS[k]
			var st: int = dino_state[i]
			if st == S_WALK:
				dino_anim_state[i] = ANIM_WALK
				dino_anim_elapsed[i] = 0.0
				var local_now: float = dino_state_len[i] - dino_timer[i]
				dino_step_mark[i] = int(floor(local_now * DINO_STEP_HZ[i] * 2.0 + 0.000001))
			elif st == S_ACTION:
				dino_anim_state[i] = ANIM_ACTION
				dino_anim_elapsed[i] = ANIM_ACTION_RECOVER
			else:
				dino_anim_state[i] = ANIM_IDLE
				dino_anim_elapsed[i] = 0.0
		return
	if delta <= 0.0:
		return
	for k: int in 8:
		var i: int = LAND_IDS[k]
		if (rescued_mask & (1 << i)) == 0:
			dino_anim_state[i] = ANIM_IDLE
			dino_anim_elapsed[i] = 0.0
			continue
		var st: int = dino_anim_state[i]
		var behavior: int = dino_state[i]
		var elapsed: float = dino_anim_elapsed[i] + delta
		match st:
			ANIM_IDLE:
				if behavior == S_WALK:
					st = ANIM_WALK
					elapsed = 0.0
				elif behavior == S_ACTION:
					st = ANIM_TRANS_IN
					elapsed = 0.0
			ANIM_WALK:
				if behavior != S_WALK:
					st = ANIM_STOP
					elapsed = 0.0
			ANIM_STOP:
				if elapsed >= ANIM_STOP_TIME:
					elapsed = 0.0
					if behavior == S_ACTION:
						st = ANIM_TRANS_IN
					elif behavior == S_WALK:
						st = ANIM_WALK
					else:
						st = ANIM_IDLE
			ANIM_TRANS_IN:
				if behavior != S_ACTION:
					st = ANIM_TRANS_OUT
					elapsed = 0.0
				elif elapsed >= ANIM_TRANS_TIME:
					st = ANIM_ACTION
					elapsed = 0.0
			ANIM_ACTION:
				if behavior != S_ACTION:
					st = ANIM_TRANS_OUT
					elapsed = 0.0
			ANIM_TRANS_OUT:
				if behavior == S_ACTION:
					st = ANIM_TRANS_IN
					elapsed = 0.0
				elif elapsed >= ANIM_TRANS_TIME:
					st = ANIM_IDLE
					elapsed = 0.0
		dino_anim_state[i] = st
		dino_anim_elapsed[i] = elapsed

func _texture_for_variant(i: int, variant: int) -> Texture2D:
	if (variant >> 1) == 0:
		return mirrored_art[i] if (variant & 1) != 0 else DINO_ART[i]
	return action_mirrored_art[i] if (variant & 1) != 0 else DINO_ACTION_ART[i]

# Texture-space translation mapping the measured anchor (in boundary coordinates) to local
# Vector2.ZERO. The mirrored ImageTexture is the exact flip of the owner file, so its anchor
# coordinate becomes 256 - u and only offset.x changes sign around zero. No negative scales.
func _anchor_offset(i: int, variant: int) -> Vector2:
	var action: bool = (variant >> 1) != 0
	var mirrored: bool = (variant & 1) != 0
	if i == 2:
		var c: Vector2 = MOSA_BODY_CENTER[1 if action else 0]
		return Vector2(c.x - 128.0 if mirrored else 128.0 - c.x,128.0 - c.y)
	if i == 3 and not action:
		var c: float = PTERA_FLIGHT_CENTER[0]
		return Vector2(c - 128.0 if mirrored else 128.0 - c,128.0 - PTERA_FLIGHT_CENTER[1])
	var foot_x: float = (DINO_ACTION_FOOT_CENTER_X[i] if action else DINO_IDLE_FOOT_CENTER_X[i])
	var bottom_y: int = (DINO_ACTION_BOTTOM_Y[i] if action else DINO_IDLE_BOTTOM_Y[i])
	return Vector2(foot_x - 128.0 if mirrored else 128.0 - foot_x,127.0 - float(bottom_y))

func _calm_walk_ease(p: float) -> float:
	var q: float = clampf(p,0.0,1.0)
	var z: float = 1.0 - WALK_RAMP
	if q < WALK_RAMP:
		var u: float = q / WALK_RAMP
		return (WALK_RAMP * (u*u*u - 0.5*u*u*u*u)) / z
	if q > 1.0 - WALK_RAMP:
		var v: float = (1.0 - q) / WALK_RAMP
		return 1.0 - (WALK_RAMP * (v*v*v - 0.5*v*v*v*v)) / z
	return (WALK_RAMP * 0.5 + (q - WALK_RAMP)) / z



func _wrap_cached(text: String, max_width: float, font_size: int) -> PackedStringArray:
	var rows := PackedStringArray()
	var current := ""
	for word: String in text.split(" ",false):
		var trial: String = word if current.is_empty() else current+" "+word
		if current.is_empty() or ThemeDB.fallback_font.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x <= max_width:
			current = trial
		else:
			rows.append(current)
			current = word
	if not current.is_empty():
		rows.append(current)
	return rows

func _count_rescued() -> int:
	var n := 0
	for i: int in 10:
		if (rescued_mask & (1 << i)) != 0:
			n += 1
	return n

# All RU/EN strings used by _draw are produced here, only on entry or a language change.
func rebuild_texts() -> void:
	back_label = Loc.t("‹ НА БАЗУ")
	base_label = Loc.t("ДИНО-БАЗА ›")
	bonus_prefix = Loc.t("Бонус: ")
	var mask: int = int(save.data.rescued_mask) if save != null else 0
	rescued_mask = mask
	rescued_count = _count_rescued()
	status_text = Loc.tf("ПАРК: %d / 10",[rescued_count])
	empty_title = Loc.t("Профессор Ирина").to_upper()
	empty_lines = _wrap_cached(Loc.t(EMPTY_TEXT_RU),604.0,24)
	for i: int in 10:
		caption_titles[i] = Loc.t(GearCatalog.DINOS[i]) + "   ·   " + bonus_prefix + Loc.t(GearCatalog.PASSIVE[i])
		caption_replies[i] = REPLIES_EN[i] if Loc.is_en() else REPLIES_RU[i]

func activate() -> void:
	active = true
	# Monotonic device uptime keeps arrivals varied and never writes to the owner profile.
	clock = Time.get_ticks_msec() * 0.001
	caption_index = -1
	caption_time = 0.0
	rescued_mask = int(save.data.rescued_mask) if save != null else 0
	react_time.fill(0.0)
	dino_roar_elapsed.fill(-1.0)
	dino_herb_elapsed.fill(-1.0)
	dino_action_target.fill(0.0)
	dino_step_phase.fill(0.0)
	_init_park_behavior()
	_reset_dino_swaps()
	for i: int in DINO_COUNT:
		if dino_sprites.size() == DINO_COUNT:
			dino_sprites[i].visible = false
			dino_sprites[i].modulate = Color.WHITE
			dino_sprites[i].texture = null
	# HARD INVARIANT: lazy load, never preload. IGNORE ensures the texture is owned by this visit.
	art = ResourceLoader.load(SCENE_PATH,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	mirrored_art.clear()
	action_mirrored_art.clear()
	for i: int in DINO_COUNT:
		var mirrored: Image = DINO_ART[i].get_image().duplicate()
		mirrored.flip_x()
		mirrored_art.append(ImageTexture.create_from_image(mirrored))
		var mirrored_action: Image = DINO_ACTION_ART[i].get_image().duplicate()
		mirrored_action.flip_x()
		action_mirrored_art.append(ImageTexture.create_from_image(mirrored_action))
	_prepare_extended_frames()
	backdrop.visible = true
	backdrop.queue_redraw()
	dust_pool.visible = true
	dust_pool.clear()
	dust_warm_ticks = 0
	rebuild_texts()
	visible = true
	set_process(true)
	evaluate_poses(0.0,true)
	_sync_dino_sprites()
	queue_redraw()

func deactivate() -> void:
	active = false
	set_process(false)
	visible = false
	art = null
	mirrored_art.clear()
	action_mirrored_art.clear()
	frame_tex.clear()
	frame_tex_mirrored.clear()
	frame_ext_present.fill(0)
	if backdrop != null:
		backdrop.visible = false
		backdrop.queue_redraw()
	if dust_pool != null:
		dust_pool.clear()
		dust_pool.visible = false
	for i: int in DINO_COUNT:
		react_time[i] = 0.0
		dino_action_target[i] = 0.0
		dino_pending[i] = 0
		dino_roar_elapsed[i] = -1.0
		dino_herb_elapsed[i] = -1.0
		if dino_sprites.size() == DINO_COUNT:
			dino_sprites[i].visible = false
			dino_sprites[i].modulate = Color.WHITE
			dino_sprites[i].texture = null
	_reset_dino_swaps()
	dino_drawn_mask = 0
	dino_drawn_count = 0
	caption_index = -1
	caption_time = 0.0

func _exit_tree() -> void:
	if active:
		deactivate()

func tick(delta: float) -> void:
	if active:
		_process(delta)

func _process(delta: float) -> void:
	if not active:
		return
	clock += delta
	for i: int in DINO_COUNT:
		if react_time[i] > 0.0:
			react_time[i] = maxf(0.0,react_time[i]-delta)
	if caption_time > 0.0:
		caption_time = maxf(0.0,caption_time-delta)
		if caption_time <= 0.0:
			caption_index = -1
	if dust_pool != null:
		dust_pool.advance(delta)
		dust_warm_ticks += 1
		if dust_warm_ticks <= DUST_REDRAW_WARM_TICKS:
			dust_pool.queue_redraw()
	evaluate_poses(delta)
	if backdrop != null:
		backdrop.queue_redraw()
	queue_redraw()

func evaluate_poses(delta: float = 0.0, snap: bool = false) -> void:
	rescued_mask = int(save.data.rescued_mask) if save != null else 0
	if delta > 0.0 and not snap:
		_advance_mosa_state(delta)
		_advance_ptera_state(delta)
		for k: int in 8:
			_advance_land_one(LAND_IDS[k],delta)
		_land_dispatch_walk()
	_advance_dino_swaps(delta,snap)
	for i: int in DINO_COUNT:
		if DINO_KINDS[i] == 0:
			_evaluate_land(i)
		elif i == 2:
			_evaluate_mosa()
		else:
			_evaluate_ptera()
	_sort_land()
	_update_hitboxes()

func _rng_next(i: int) -> int:
	var v: int = (dino_rng[i] * 1664525 + 1013904223) & 0x7fffffff
	dino_rng[i] = v
	return v

func _rng_unit(i: int) -> float:
	return float(_rng_next(i)) / 2147483647.0

func _rng_range(i: int, lo: float, hi: float) -> float:
	return lo + (hi - lo) * _rng_unit(i)

# Strict point-in-polygon: boundary points are rejected, interior only. No allocations.
func _park_point_in_poly(x: float, y: float) -> bool:
	var inside: bool = false
	var n: int = PARK_MEADOW_POLY.size()
	var j: int = n - 1
	for k: int in n:
		var a: Vector2 = PARK_MEADOW_POLY[k]
		var b: Vector2 = PARK_MEADOW_POLY[j]
		var cross: float = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
		if absf(cross) <= 1e-7 and x >= minf(a.x,b.x) - 1e-7 and x <= maxf(a.x,b.x) + 1e-7 and y >= minf(a.y,b.y) - 1e-7 and y <= maxf(a.y,b.y) + 1e-7:
			return false
		if (a.y > y) != (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = k
	return inside

func _park_in_forbid(x: float, y: float) -> bool:
	return x >= PARK_BRIDGE_FORBID.position.x and x <= PARK_BRIDGE_FORBID.end.x and y >= PARK_BRIDGE_FORBID.position.y and y <= PARK_BRIDGE_FORBID.end.y

# Every land species, including blue Triceratops #5, shares this one manual meadow polygon.
func _park_anchor_dry(_i: int, x: float, y: float) -> bool:
	return _park_point_in_poly(x,y) and not _park_in_forbid(x,y)

func _park_pair_safe(dx: float, dy: float) -> bool:
	var ax: float = absf(dx)
	var ay: float = absf(dy)
	if ay < PARK_KEEP_DY:
		return ax >= PARK_KEEP_DX
	return dx * dx + dy * dy >= PARK_KEEP_DIST * PARK_KEEP_DIST

func _park_guard_pair(dx: float, dy: float) -> bool:
	# Inflated 2 px for sampled swept-lane checks; actual frame positions obey exact contract.
	var ax: float = absf(dx)
	var ay: float = absf(dy)
	if ax >= PARK_KEEP_DX + 2.0:
		return true
	return ay >= PARK_KEEP_DY + 2.0 and dx * dx + dy * dy >= (PARK_KEEP_DIST + 2.0) * (PARK_KEEP_DIST + 2.0)

func _park_guard_moving(i: int, sx: float, sy: float, tx: float, ty: float) -> bool:
	var ndx: float = tx - sx
	var ndy: float = ty - sy
	var nsteps: int = maxi(1,ceili(sqrt(ndx * ndx + ndy * ndy)))
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j == i or (rescued_mask & (1 << j)) == 0 or dino_state[j] != S_WALK:
			continue
		var jx: float = dino_target_x[j] - dino_anchor_x[j]
		var jy: float = dino_target_y[j] - dino_anchor_y[j]
		var jsteps: int = maxi(1,ceili(sqrt(jx * jx + jy * jy)))
		for a: int in range(0,nsteps + 1):
			var nq: float = float(a) / float(nsteps)
			var px: float = sx + ndx * nq
			var py: float = sy + ndy * nq
			for b: int in range(0,jsteps + 1):
				var jq: float = float(b) / float(jsteps)
				if not _park_guard_pair(px - (dino_anchor_x[j] + jx * jq),py - (dino_anchor_y[j] + jy * jq)):
					return false
	return true

func _land_clear_of_others(i: int, x: float, y: float) -> bool:
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j == i or (rescued_mask & (1 << j)) == 0:
			continue
		if not _park_pair_safe(x - dino_anchor_x[j],y - dino_anchor_y[j]):
			return false
		if not _park_pair_safe(x - dino_target_x[j],y - dino_target_y[j]):
			return false
	return true

# Every 2 px sample of the straight route (endpoints included) must be strictly inside the
# manual meadow polygon, outside PARK_BRIDGE_FORBID, and clear of every other land species.
func _land_path_clear(i: int, sx: float, sy: float, tx: float, ty: float) -> bool:
	var dx: float = tx - sx
	var dy: float = ty - sy
	var dist: float = sqrt(dx * dx + dy * dy)
	var steps: int = maxi(1,ceili(dist / 2.0))
	for k: int in range(0,steps + 1):
		var q: float = float(k) / float(steps)
		var px: float = sx + dx * q
		var py: float = sy + dy * q
		if not _park_anchor_dry(i,px,py):
			return false
		if not _land_clear_of_others(i,px,py):
			return false
	return _park_guard_moving(i,sx,sy,tx,ty)

# Step-impulse progress: calm ease PLUS a gait-locked forward impulse. Push/mid-flight speeds up
# (cos(2*phase) = -1), light deceleration lands with the paw (cos = +1). Envelope is zero at both
# ends so every route starts and finishes exactly on its anchors. Monotone for all species.
func _land_walk_q(i: int, local_time: float, duration: float) -> float:
	var p: float = clampf(local_time / maxf(duration,0.001),0.0,1.0)
	var base: float = _calm_walk_ease(p)
	var env: float = sin(PI * p)
	var gait: float = sin(2.0 * TAU * DINO_STEP_HZ[i] * local_time)
	return clampf(base - STEP_IMPULSE_K * env * env * gait,0.0,1.0)

# Exactly one pooled emission per paw contact, locked to the same half-cycle that alternates
# walk1/walk2 and lifts the spring. Integer-only counters; zero heap allocations.
func _emit_land_steps(i: int, local_time: float) -> void:
	if dust_pool == null:
		return
	var marks: int = int(floor(local_time * DINO_STEP_HZ[i] * 2.0 + 0.000001))
	var old: int = dino_step_mark[i]
	if marks <= old:
		return
	if marks - old > 4:
		old = marks - 1
	while old < marks:
		old += 1
		dust_pool.emit_step(dino_anchor_x[i],dino_anchor_y[i],dino_facing[i],i,1 if (old & 1) == 1 else -1)
		dino_dust_events[i] += 1
		dust_events += 1
	dino_step_mark[i] = marks

func _land_begin_walk(i: int, initial_fraction: float = 0.0) -> bool:
	# Short gentle dashes: 45..105 px along the manual meadow. Pass 1 samples only shallow
	# angles (|dy| <= 0.45|dx|). Only when no shallow legal route exists after its tries do we
	# fall back to any direction. Starts, targets and every 2 px chord sample are validated.
	var ax: float = dino_anchor_x[i]
	var ay: float = dino_anchor_y[i]
	for pass_index: int in 2:
		var flat_only: bool = pass_index == 0
		var tries: int = PARK_TARGET_FLAT_TRIES if flat_only else PARK_TARGET_ANY_TRIES
		for attempt: int in tries:
			var dist: float = _rng_range(i,PARK_WALK_MIN,PARK_WALK_MAX)
			var angle: float = 0.0
			if flat_only:
				angle = _rng_range(i,-PARK_FLAT_ANGLE,PARK_FLAT_ANGLE)
				if (_rng_next(i) & 1) != 0:
					angle += PI
			else:
				angle = _rng_range(i,-PI,PI)
			var tx: float = ax + cos(angle) * dist
			var ty: float = ay + sin(angle) * dist
			if not _park_anchor_dry(i,tx,ty):
				continue
			var dx: float = tx - ax
			var dy: float = ty - ay
			var length: float = sqrt(dx * dx + dy * dy)
			if length < PARK_WALK_MIN - 0.0001 or length > PARK_WALK_MAX + 0.0001:
				continue
			if flat_only and absf(dy) > 0.45 * absf(dx) + 0.000001:
				continue
			if not _land_clear_of_others(i,tx,ty):
				continue
			if not _land_path_clear(i,ax,ay,tx,ty):
				continue
			dino_state[i] = S_WALK
			dino_pending[i] = 0
			dino_start_x[i] = ax
			dino_start_y[i] = ay
			dino_target_x[i] = tx
			dino_target_y[i] = ty
			dino_action_kind[i] = 0
			var duration: float = length / PARK_SPEED[i]
			dino_state_len[i] = duration
			var frac: float = initial_fraction if initial_fraction > 0.0 else 1.0
			dino_timer[i] = duration * frac
			var local_time: float = duration * (1.0 - frac)
			dino_step_mark[i] = int(floor(local_time * DINO_STEP_HZ[i] * 2.0 + 0.000001))
			if absf(dx) > 0.01:
				dino_facing[i] = 1 if dx > 0.0 else -1
			if initial_fraction > 0.0:
				var q: float = _land_walk_q(i,local_time,duration)
				dino_anchor_x[i] = ax + dx * q
				dino_anchor_y[i] = ay + dy * q
			routes_chosen += 1
			if absf(dy) <= 0.45 * absf(dx) + 0.000001:
				flat_routes_chosen += 1
			return true
	return false

func _land_action_duration(i: int) -> float:
	if i >= 5:
		return _rng_range(i,PARK_GRAZE_MIN_TIME,PARK_GRAZE_MAX_TIME)
	return _rng_range(i,PARK_ROAR_MIN_TIME,PARK_ROAR_MAX_TIME)

func _park_other_grazers(i: int) -> int:
	var n: int = 0
	for k: int in 8:
		var j: int = LAND_IDS[k]
		if j != i and (rescued_mask & (1 << j)) != 0 and dino_state[j] == S_ACTION and dino_action_kind[j] == ACT_GRAZE:
			n += 1
	return n

func _land_enter_action(i: int, initial_fraction: float = 1.0) -> bool:
	# Soft cap keeps grazing naturally staggered; it is not a shared schedule.
	if i >= 5 and _park_other_grazers(i) >= PARK_MAX_GRAZERS:
		return false
	dino_state[i] = S_ACTION
	dino_pending[i] = 0
	dino_action_kind[i] = ACT_GRAZE if i >= 5 else ACT_ROAR
	var duration: float = _land_action_duration(i)
	dino_state_len[i] = duration
	dino_timer[i] = duration * initial_fraction
	dino_target_x[i] = dino_anchor_x[i]
	dino_target_y[i] = dino_anchor_y[i]
	return true

func _land_idle_expired(i: int) -> void:
	var roll: int = _rng_next(i) % 1000
	if roll < PARK_WALK_CHANCE:
		dino_pending[i] = 1
		return
	if roll < PARK_ACTION_CHANCE:
		if _land_enter_action(i):
			return
	# Calm look-around: a single new heading, then an independent IDLE interval.
	dino_facing[i] = -dino_facing[i]
	dino_timer[i] = _rng_range(i,PARK_TURN_IDLE_MIN,PARK_TURN_IDLE_MAX)

func _advance_land_one(i: int, delta: float) -> void:
	if (rescued_mask & (1 << i)) == 0:
		return
	if i >= 5 and react_time[i] > 0.0:
		return
	if dino_state[i] == S_IDLE:
		dino_timer[i] -= delta
		if dino_timer[i] <= 0.0:
			dino_timer[i] = 0.0
			if dino_pending[i] == 0:
				_land_idle_expired(i)
	elif dino_state[i] == S_WALK:
		dino_timer[i] -= delta
		var local_time: float = dino_state_len[i] - maxf(dino_timer[i],0.0)
		_emit_land_steps(i,local_time)
		if dino_timer[i] <= 0.0:
			dino_anchor_x[i] = dino_target_x[i]
			dino_anchor_y[i] = dino_target_y[i]
			dino_state[i] = S_IDLE
			dino_state_len[i] = 0.0
			dino_action_kind[i] = 0
			dino_timer[i] = _rng_range(i,PARK_AFTER_WALK_IDLE_MIN,PARK_AFTER_WALK_IDLE_MAX)
		else:
			var q: float = _land_walk_q(i,local_time,dino_state_len[i])
			dino_anchor_x[i] = lerpf(dino_start_x[i],dino_target_x[i],q)
			dino_anchor_y[i] = lerpf(dino_start_y[i],dino_target_y[i],q)
	else:
		dino_timer[i] -= delta
		if dino_timer[i] <= 0.0:
			dino_state[i] = S_IDLE
			dino_state_len[i] = 0.0
			dino_action_kind[i] = 0
			dino_timer[i] = _rng_range(i,PARK_AFTER_ACTION_IDLE_MIN,PARK_AFTER_ACTION_IDLE_MAX)
			dino_target_x[i] = dino_anchor_x[i]
			dino_target_y[i] = dino_anchor_y[i]

func _land_dispatch_walk() -> void:
	var moving: int = 0
	for k: int in 8:
		var i: int = LAND_IDS[k]
		if (rescued_mask & (1 << i)) != 0 and dino_state[i] == S_WALK:
			moving += 1
	if moving >= PARK_MAX_WALKERS:
		return
	# Up to two independent walkers (PARK_MAX_WALKERS). Admission rotates through pending species; each newcomer
	# reserves clearance against stationary/planned positions and the whole remaining swept chord
	# of every already-moving neighbour. A failed draw is dropped with a calm retry pause instead
	# of retrying 512 samples every frame.
	for s_index: int in 8:
		if moving >= PARK_MAX_WALKERS:
			return
		var k: int = (walk_cursor + s_index) % 8
		var i: int = LAND_IDS[k]
		if dino_pending[i] != 0 and dino_state[i] == S_IDLE:
			if _land_begin_walk(i):
				walk_cursor = (k + 1) % 8
				moving += 1
			else:
				dino_pending[i] = 0
				dino_facing[i] = -dino_facing[i]
				dino_timer[i] = _rng_range(i,PARK_RETRY_IDLE_MIN,PARK_RETRY_IDLE_MAX)

func _seed_for(i: int, base: int) -> int:
	var s: int = ((base & 0x7fffffff) + (i + 1) * 0x9E3779B9) & 0x7fffffff
	return s if s != 0 else 0x296a

func _init_park_behavior() -> void:
	var base: int = behavior_seed_override if behavior_seed_override >= 0 else int(Time.get_ticks_msec())
	for i: int in DINO_COUNT:
		dino_rng[i] = _seed_for(i,base)
		dino_state[i] = S_IDLE
		dino_action_kind[i] = 0
		dino_pending[i] = 0
		dino_anchor_x[i] = 0.0
		dino_anchor_y[i] = 0.0
		dino_target_x[i] = 0.0
		dino_target_y[i] = 0.0
		dino_start_x[i] = 0.0
		dino_start_y[i] = 0.0
		dino_timer[i] = 0.0
		dino_state_len[i] = 0.0
		dino_react_base_x[i] = 0.0
		dino_react_base_y[i] = 0.0
		dino_step_mark[i] = 0
		dino_dust_events[i] = 0
	dust_events = 0
	routes_chosen = 0
	flat_routes_chosen = 0
	# Seeded, manual-polygon-filtered, non-overlapping starts for all eight land species.
	# The decoded dry-anchor masks and the Trike slot are gone: every candidate is tested against
	# the one approved PARK_MEADOW_POLY and PARK_BRIDGE_FORBID only.
	var placed_mask: int = 0
	for k_slot: int in 8:
		var i: int = LAND_IDS[k_slot]
		var found: bool = false
		for attempt: int in 60000:
			var tx: float = float(PARK_MEADOW_X0 + _rng_next(i) % PARK_MEADOW_W)
			var ty: float = float(PARK_MEADOW_Y0 + _rng_next(i) % PARK_MEADOW_H)
			if not _park_anchor_dry(i,tx,ty):
				continue
			var clear: bool = true
			for m_slot: int in 8:
				var j: int = LAND_IDS[m_slot]
				if (placed_mask & (1 << j)) != 0 and not _park_pair_safe(tx - dino_anchor_x[j],ty - dino_anchor_y[j]):
					clear = false
					break
			if clear:
				dino_anchor_x[i] = tx
				dino_anchor_y[i] = ty
				found = true
				break
		if not found:
			# Deterministic grid recovery for an extraordinarily unlucky stream.
			for yy: int in range(PARK_MEADOW_Y0,PARK_MEADOW_Y0 + PARK_MEADOW_H):
				for xx: int in range(PARK_MEADOW_X0,PARK_MEADOW_X0 + PARK_MEADOW_W):
					if not _park_anchor_dry(i,float(xx),float(yy)):
						continue
					var clear_grid: bool = true
					for m_slot: int in 8:
						var j: int = LAND_IDS[m_slot]
						if (placed_mask & (1 << j)) != 0 and not _park_pair_safe(float(xx) - dino_anchor_x[j],float(yy) - dino_anchor_y[j]):
							clear_grid = false
							break
					if clear_grid:
						dino_anchor_x[i] = float(xx)
						dino_anchor_y[i] = float(yy)
						found = true
						break
				if found:
					break
		placed_mask |= 1 << i
		dino_start_x[i] = dino_anchor_x[i]
		dino_start_y[i] = dino_anchor_y[i]
		dino_target_x[i] = dino_anchor_x[i]
		dino_target_y[i] = dino_anchor_y[i]
	# Mixed opening tableau rotated by the time seed: one walker, three actions, four calm.
	walk_cursor = 0
	var walker_slot: int = posmod(base,8)
	for k: int in 8:
		var i: int = LAND_IDS[k]
		var rel: int = posmod(k - walker_slot,8)
		dino_facing[i] = 1 if (_rng_next(i) & 1) == 0 else -1
		if rel == 0:
			var fraction: float = _rng_range(i,0.25,0.88)
			if not _land_begin_walk(i,fraction):
				dino_timer[i] = _rng_range(i,PARK_INITIAL_IDLE_MIN,PARK_INITIAL_IDLE_MAX)
		elif rel == 2 or rel == 4 or rel == 6:
			if not _land_enter_action(i,_rng_range(i,0.25,0.90)):
				dino_timer[i] = _rng_range(i,PARK_INITIAL_IDLE_MIN,PARK_INITIAL_IDLE_MAX)
		else:
			dino_timer[i] = _rng_range(i,PARK_INITIAL_IDLE_MIN,PARK_INITIAL_IDLE_MAX)
	# Mosa: seeded place on its own closed lagoon circuit, calm pause and rare breach timer.
	mosa_theta = _rng_range(2,0.0,TAU)
	mosa_next_extreme = (floorf(mosa_theta / PI) + 0.5) * PI
	if mosa_next_extreme <= mosa_theta + 0.0001:
		mosa_next_extreme += PI
	mosa_paused = 1 if (_rng_next(2) % 100) < 34 else 0
	mosa_pause_left = _rng_range(2,MOSA_PAUSE_MIN,MOSA_PAUSE_MAX) if mosa_paused != 0 else 0.0
	mosa_leap_left = 0.0
	mosa_leap_total = 0.0
	mosa_cooldown = _rng_range(2,8.0,16.0)
	mosa_base_x = MOSA_CX
	mosa_base_y = MOSA_CY
	# Ptera: seeded perch/cruise/transition starting point with independent durations.
	ptera_u = _rng_range(3,0.0,1.0)
	var p_roll: int = _rng_next(3) % 100
	if p_roll < 45:
		ptera_mode = P_PERCH
		ptera_total = _rng_range(3,PTERA_PERCH_MIN,PTERA_PERCH_MAX)
		ptera_timer = ptera_total * _rng_range(3,0.20,0.95)
	elif p_roll < 82:
		ptera_mode = P_CRUISE
		ptera_total = _rng_range(3,PTERA_CRUISE_MIN,PTERA_CRUISE_MAX)
		ptera_timer = ptera_total * _rng_range(3,0.20,0.95)
	elif p_roll < 91:
		ptera_mode = P_TAKEOFF
		ptera_total = PTERA_TAKEOFF_TIME
		ptera_timer = ptera_total * _rng_range(3,0.20,0.80)
	else:
		ptera_mode = P_LANDING
		ptera_total = PTERA_LANDING_TIME
		ptera_timer = ptera_total * _rng_range(3,0.20,0.80)

func _ptera_entry_at(u: float) -> Vector2:
	return Vector2(PTERA_FLIGHT_CX + PTERA_FLIGHT_AX * sin(TAU * u),PTERA_FLIGHT_CY + PTERA_FLIGHT_AY * sin(2.0 * TAU * u))

func _advance_mosa_state(delta: float) -> void:
	if react_time[2] > 0.0:
		return
	if mosa_leap_left > 0.0:
		mosa_leap_left = maxf(0.0,mosa_leap_left - delta)
		return
	mosa_cooldown -= delta
	if mosa_cooldown <= 0.0:
		mosa_leap_left = MOSA_LEAP_TIME
		mosa_leap_total = MOSA_LEAP_TIME
		mosa_cooldown = _rng_range(2,MOSA_COOLDOWN_MIN,MOSA_COOLDOWN_MAX)
		return
	if mosa_paused != 0:
		mosa_pause_left -= delta
		if mosa_pause_left <= 0.0:
			mosa_paused = 0
		return
	mosa_theta += (TAU / MOSA_ORBIT_PERIOD) * delta
	if mosa_theta >= mosa_next_extreme:
		mosa_theta = mosa_next_extreme
		mosa_next_extreme += PI
		mosa_paused = 1
		mosa_pause_left = _rng_range(2,MOSA_PAUSE_MIN,MOSA_PAUSE_MAX)

func _advance_ptera_state(delta: float) -> void:
	if react_time[3] > 0.0:
		return
	ptera_timer -= delta
	if ptera_mode == P_PERCH:
		if ptera_timer <= 0.0:
			ptera_mode = P_TAKEOFF
			ptera_total = PTERA_TAKEOFF_TIME
			ptera_timer = ptera_total
	elif ptera_mode == P_TAKEOFF:
		if ptera_timer <= 0.0:
			ptera_mode = P_CRUISE
			ptera_total = _rng_range(3,PTERA_CRUISE_MIN,PTERA_CRUISE_MAX)
			ptera_timer = ptera_total
	elif ptera_mode == P_CRUISE:
		ptera_u += delta / PTERA_ORBIT_TIME
		if ptera_timer <= 0.0:
			ptera_mode = P_LANDING
			ptera_total = PTERA_LANDING_TIME
			ptera_timer = ptera_total
	else:
		if ptera_timer <= 0.0:
			ptera_mode = P_PERCH
			ptera_total = _rng_range(3,PTERA_PERCH_MIN,PTERA_PERCH_MAX)
			ptera_timer = ptera_total

# ------------------------------- land pose from its own state ---------------------------------
func _evaluate_land(i: int) -> void:
	var anchor_x: float = dino_anchor_x[i]
	var anchor_y: float = dino_anchor_y[i]
	var facing: int = dino_facing[i]
	var side: float = DINO_SIDES[i]
	var base_scale: float = side / 256.0 * PARK_ART_SCALE
	var breath: float = sin(TAU * clock / DINO_BREATH_PERIOD[i] + float(i) * 0.73)
	var breath_y: float = 1.0 + BREATH_NORM * breath
	var anim_state: int = dino_anim_state[i]
	var anim_elapsed: float = dino_anim_elapsed[i]
	var step_phase: float = 0.0
	var weight: float = 0.0
	var bob: float = 0.0
	var angle: float = 0.0
	var walk_comp: float = 0.0
	if dino_state[i] == S_WALK:
		var local_time: float = dino_state_len[i] - dino_timer[i]
		var p: float = clampf(local_time / maxf(dino_state_len[i],0.001),0.0,1.0)
		step_phase = TAU * DINO_STEP_HZ[i] * local_time
		weight = smoothstep(0.0,WALK_RAMP,p) * (1.0 - smoothstep(1.0 - WALK_RAMP,1.0,p))
		if anim_state == ANIM_WALK:
			var hop: float = absf(sin(step_phase))
			bob = -hop * DINO_BOUNCE_PX[i] * weight
			angle = sin(step_phase) * DINO_ROLL_RAD[i] * weight
			# Broad, smooth contact pulse: exactly full at the paw-down frame (hop 0), zero at apex.
			walk_comp = weight * (1.0 - smoothstep(0.0,1.0,hop))
	var action_target: float = 0.0
	var graze: float = 0.0
	var roar_env: float = 0.0
	var roar_elapsed: float = -1.0
	var herb_elapsed: float = -1.0
	var phase_code: int = PARK_WALK if (dino_state[i] == S_WALK and anim_state == ANIM_WALK) else PARK_IDLE
	var action_comp: float = 0.0
	var frame: int = F_IDLE
	match anim_state:
		ANIM_WALK:
			frame = F_WALK1 if (int(floor(step_phase / PI)) & 1) == 0 else F_WALK2
		ANIM_STOP:
			frame = F_STOP
		ANIM_TRANS_IN:
			frame = F_TRANS_IN
			if (frame_ext_present[i] & (1 << F_TRANS_IN)) != 0:
				action_comp = sin(PI * clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0)) * 0.5
			else:
				action_comp = smoothstep(0.0,1.0,clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0))
		ANIM_ACTION:
			frame = F_ACTION
			action_target = 1.0
			if dino_action_kind[i] == ACT_GRAZE:
				var gp: float = clampf((dino_state_len[i] - dino_timer[i]) / maxf(dino_state_len[i],0.001),0.0,1.0)
				graze = smoothstep(0.0,0.18,gp) * (1.0 - smoothstep(0.82,1.0,gp))
				angle += float(facing) * GRAZE_NOD_RAD * graze * sin(TAU * float(PARK_CHEWS[i]) * gp)
				phase_code = PARK_GRAZE
			else:
				roar_elapsed = dino_state_len[i] - dino_timer[i]
				var rp: float = clampf(roar_elapsed / maxf(dino_state_len[i],0.001),0.0,1.0)
				roar_env = smoothstep(0.0,0.12,rp) * (1.0 - smoothstep(0.82,1.0,rp))
				angle += -float(facing) * PRED_ROAR_RAD * roar_env
				phase_code = PARK_ROAR
			action_comp = 1.0 - smoothstep(0.0,1.0,clampf(anim_elapsed / ANIM_ACTION_RECOVER,0.0,1.0))
		ANIM_TRANS_OUT:
			action_target = 1.0
			if (frame_ext_present[i] & (1 << F_TRANS_OUT)) != 0:
				frame = F_TRANS_OUT
				action_comp = sin(PI * clampf(anim_elapsed / ANIM_TRANS_TIME,0.0,1.0)) * 0.5
			else:
				# Clean A1 fallback: the action base holds while compressed for the first half,
				# then the idle base releases the squash during the second half. No hard pop.
				var half: float = ANIM_TRANS_TIME * 0.5
				if anim_elapsed < half:
					frame = F_ACTION
					action_comp = clampf(anim_elapsed / half,0.0,1.0)
				else:
					frame = F_IDLE
					action_comp = 1.0 - clampf((anim_elapsed - half) / half,0.0,1.0)
		_:
			frame = F_IDLE
	# Tap reactions. Predator ROAR VFX start exactly when the ACTION frame is reached; herb joy
	# keeps the planted ground anchor, hops with the idle base art and pauses its AI timer.
	if react_time[i] > 0.0:
		if i < 5:
			if anim_state == ANIM_ACTION:
				action_target = 1.0
				graze = 0.0
				herb_elapsed = -1.0
				var tap_elapsed: float = ROAR_TIME - react_time[i]
				roar_elapsed = tap_elapsed
				var tap_rp: float = clampf(tap_elapsed / ROAR_TIME,0.0,1.0)
				roar_env = smoothstep(0.0,0.12,tap_rp) * (1.0 - smoothstep(0.82,1.0,tap_rp))
				angle += -float(facing) * PRED_ROAR_RAD * roar_env
				phase_code = PARK_ROAR
		else:
			herb_elapsed = HERB_JOY_TIME - react_time[i]
			action_target = 0.0
			graze = 0.0
			roar_env = 0.0
			roar_elapsed = -1.0
			phase_code = PARK_IDLE
			var hop_q: float = clampf(herb_elapsed / HERB_HOP_TIME,0.0,1.0)
			var joy_hop: float = sin(PI * hop_q) * side * HERB_HOP_PX
			anchor_x = dino_react_base_x[i]
			anchor_y = dino_react_base_y[i]
			angle = float(facing) * 0.045 * sin(PI * hop_q)
			bob = 0.0
			weight = 0.0
			walk_comp = 0.0
			action_comp = 0.0
			frame = F_IDLE
			dino_y[i] = anchor_y - joy_hop
	dino_x[i] = anchor_x
	if not (react_time[i] > 0.0 and i >= 5):
		dino_y[i] = anchor_y + bob
	dino_mouth_x[i] = anchor_x + float(facing) * side * 0.28
	dino_mouth_y[i] = anchor_y - side * 0.43
	dino_angle[i] = angle
	dino_scale_x[i] = base_scale
	dino_scale_y[i] = base_scale * breath_y
	dino_breath_y[i] = breath_y
	dino_width_factor[i] = 1.0
	dino_walk_weight[i] = weight
	dino_graze[i] = graze
	dino_step_phase[i] = step_phase
	dino_roar_env[i] = roar_env
	dino_roar_elapsed[i] = roar_elapsed if phase_code == PARK_ROAR else -1.0
	dino_herb_elapsed[i] = herb_elapsed
	dino_facing[i] = facing
	dino_mirror[i] = 0 if facing == DINO_NATIVE_FACING[i] else 1
	dino_action_target[i] = action_target
	dino_phase[i] = phase_code
	dino_frame[i] = frame
	var comp: float = maxf(walk_comp,action_comp)
	dino_squash_y[i] = 1.0 - (1.0 - SQUASH_LOW) * comp
	dino_squash_x[i] = 1.0 + (SQUASH_HIGH - 1.0) * comp
	dino_shadow_alpha[i] = 0.0
	dino_shadow_y[i] = 0.0

# ------------------------------- Mosasaurus: own lagoon circuit and rare breach ---------------
# surface/swim (idle <-> swim alternation) -> breach -> peak -> splash_dive -> surface.
func _evaluate_mosa() -> void:
	var side: float = DINO_SIDES[2]
	var base_scale: float = side / 256.0 * PARK_ART_SCALE
	var px: float = MOSA_CX + MOSA_AX * sin(mosa_theta)
	var py: float = MOSA_CY + MOSA_AY * sin(2.0 * mosa_theta + MOSA_SURFACE_PHASE)
	var facing: int = 1 if cos(mosa_theta) >= 0.0 else -1
	dino_anchor_x[2] = px
	dino_anchor_y[2] = py
	var bob: float = MOSA_BOB_PX * sin(clock * 1.7)
	var action_target: float = 0.0
	var anim_state: int = M_SURFACE
	var frame: int = F_IDLE if (int(floor(clock / MOSA_SWIM_HALF)) & 1) == 0 else F_SWIM
	var lift: float = 0.0
	if mosa_leap_left > 0.0:
		action_target = 1.0
		var q: float = clampf(1.0 - mosa_leap_left / mosa_leap_total,0.0,1.0)
		if q < MOSA_BREACH_END:
			anim_state = M_BREACH
			frame = F_BREACH
		elif q < MOSA_PEAK_END:
			anim_state = M_PEAK
			frame = F_PEAK
		else:
			anim_state = M_SPLASH_DIVE
			frame = F_SPLASH_DIVE
		lift = MOSA_LEAP_PX * sin(PI * q)
	if react_time[2] > 0.0:
		action_target = 1.0
		anim_state = M_REACT
		px = dino_react_base_x[2]
		py = dino_react_base_y[2]
		var e: float = clampf((SPLASH_TIME - react_time[2]) / SPLASH_TIME,0.0,1.0)
		if e < MOSA_BREACH_END:
			frame = F_BREACH
		elif e < MOSA_PEAK_END:
			frame = F_PEAK
		else:
			frame = F_SPLASH_DIVE
		lift = (MOSA_LEAP_PX + 3.0) * sin(PI * e)
	dino_x[2] = px
	dino_y[2] = py + bob - lift
	dino_angle[2] = 0.0
	dino_scale_x[2] = base_scale
	dino_scale_y[2] = base_scale
	dino_breath_y[2] = 1.0
	dino_width_factor[2] = 1.0
	dino_walk_weight[2] = 0.25 if (anim_state == M_SURFACE and mosa_paused == 0) else 0.0
	dino_graze[2] = 0.0
	dino_step_phase[2] = 0.0
	dino_facing[2] = facing
	dino_mirror[2] = 0 if facing == DINO_NATIVE_FACING[2] else 1
	dino_phase[2] = anim_state
	dino_anim_state[2] = anim_state
	dino_anim_elapsed[2] = 0.0
	dino_frame[2] = frame
	dino_action_target[2] = action_target
	dino_roar_env[2] = 0.0
	dino_roar_elapsed[2] = -1.0
	dino_herb_elapsed[2] = -1.0
	dino_shadow_alpha[2] = 0.0
	dino_shadow_y[2] = 0.0
	dino_squash_x[2] = 1.0
	dino_squash_y[2] = 1.0
	dino_mouth_x[2] = px
	dino_mouth_y[2] = py

# ------------------------------- Pteranodon: own flight/perch timer, tap P_CALL ----------------
# perch (action) -> takeoff -> cruise (flight_up <-> flight_down on the wing beat) -> landing.
func _evaluate_ptera() -> void:
	var side: float = DINO_SIDES[3]
	var base_scale: float = side / 256.0 * PARK_ART_SCALE
	var x: float = PTERA_PERCH_POS.x
	var y: float = PTERA_PERCH_POS.y
	var factor_x: float = 1.0
	var factor_y: float = 1.0
	var angle: float = 0.0
	var facing: int = 1
	var state: int = P_PERCH
	var shadow: float = 0.0
	var action_target: float = 0.0
	var frame: int = F_ACTION
	var cruising: bool = ptera_mode == P_CRUISE
	if ptera_mode == P_PERCH:
		state = P_PERCH
		factor_x = PTERA_PERCH_SCALE
		factor_y = PTERA_PERCH_SCALE * (1.0 + BREATH_NORM * sin(clock * TAU / 3.6))
		angle = 0.010 * sin(TAU * clock / 4.2)
		facing = 1
		action_target = 1.0
		frame = F_ACTION
	elif ptera_mode == P_TAKEOFF:
		var q: float = clampf(1.0 - ptera_timer / maxf(ptera_total,0.001),0.0,1.0)
		var s: float = smoothstep(0.0,1.0,q)
		var entry: Vector2 = _ptera_entry_at(ptera_u)
		var pos: Vector2 = PTERA_PERCH_POS.lerp(entry,s)
		pos.y -= 24.0 * sin(PI * s)
		x = pos.x
		y = pos.y
		var sc: float = lerpf(PTERA_PERCH_SCALE,1.0,s)
		factor_x = sc
		factor_y = sc
		angle = -0.05 * sin(PI * s)
		facing = 1 if entry.x >= PTERA_PERCH_POS.x else -1
		state = P_TAKEOFF
		frame = F_TAKEOFF
	elif ptera_mode == P_CRUISE:
		x = PTERA_FLIGHT_CX + PTERA_FLIGHT_AX * sin(TAU * ptera_u)
		y = PTERA_FLIGHT_CY + PTERA_FLIGHT_AY * sin(2.0 * TAU * ptera_u)
		angle = -PTERA_BANK_RAD * sin(TAU * ptera_u)
		var flap_rate: float = PTERA_FLAP_RATE * (1.65 if react_time[3] > 0.0 else 1.0)
		var flap_s: float = sin(clock * flap_rate)
		factor_y = PTERA_FLAP_LOW + PTERA_FLAP_SPAN * (0.5 + 0.5 * flap_s)
		frame = F_FLIGHT_UP if flap_s >= 0.0 else F_FLIGHT_DOWN
		state = P_CRUISE
		facing = 1 if cos(TAU * ptera_u) >= 0.0 else -1
		shadow = PTERA_SHADOW_ALPHA
		cruising = true
	else:
		var q: float = clampf(1.0 - ptera_timer / maxf(ptera_total,0.001),0.0,1.0)
		var s: float = 1.0 - smoothstep(0.0,1.0,q)
		var entry: Vector2 = _ptera_entry_at(ptera_u)
		var pos: Vector2 = PTERA_PERCH_POS.lerp(entry,s)
		pos.y -= 24.0 * sin(PI * s)
		x = pos.x
		y = pos.y
		var sc: float = lerpf(PTERA_PERCH_SCALE,1.0,s)
		factor_x = sc
		factor_y = sc
		angle = 0.045 * sin(PI * q)
		facing = 1 if entry.x >= PTERA_PERCH_POS.x else -1
		state = P_LANDING
		frame = F_LANDING
	# An interaction freezes P_TAKEOFF/P_LANDING/P_CRUISE/P_PERCH and overlays P_CALL for 3 s.
	# Perched calls keep the folded ACTION base and nod; flying calls beat faster and rock.
	if react_time[3] > 0.0:
		state = P_CALL
		var call_e: float = PTERA_CALL_TIME - react_time[3]
		if ptera_mode == P_PERCH:
			action_target = 1.0
			frame = F_ACTION
			factor_y *= 1.0 + 0.045 * sin(call_e * TAU / 0.42)
			angle += 0.035 * sin(call_e * TAU / 0.84)
		else:
			action_target = 0.0
			angle += 0.055 * sin(call_e * TAU / 0.56)
	dino_anchor_x[3] = x
	dino_anchor_y[3] = y
	dino_x[3] = x
	dino_y[3] = y
	dino_angle[3] = angle
	dino_scale_x[3] = base_scale * factor_x
	dino_scale_y[3] = base_scale * factor_y
	dino_breath_y[3] = factor_y
	dino_width_factor[3] = factor_x
	dino_walk_weight[3] = 0.35 if cruising else 0.0
	dino_graze[3] = 0.0
	dino_step_phase[3] = 0.0
	dino_facing[3] = facing
	dino_mirror[3] = 0 if facing == DINO_NATIVE_FACING[3] else 1
	dino_phase[3] = state
	dino_anim_state[3] = state
	dino_anim_elapsed[3] = 0.0
	dino_frame[3] = frame
	dino_action_target[3] = action_target
	dino_roar_env[3] = 0.0
	dino_roar_elapsed[3] = -1.0
	dino_herb_elapsed[3] = -1.0
	dino_shadow_alpha[3] = shadow
	dino_shadow_y[3] = y + PTERA_SHADOW_DY
	dino_mouth_x[3] = x + float(facing) * side * 0.30
	dino_mouth_y[3] = y - side * 0.22
	dino_squash_x[3] = 1.0
	dino_squash_y[3] = 1.0


func _sort_land() -> void:
	dino_order[0] = 0
	dino_order[1] = 1
	dino_order[2] = 4
	dino_order[3] = 5
	dino_order[4] = 6
	dino_order[5] = 7
	dino_order[6] = 8
	dino_order[7] = 9
	dino_order[8] = -1
	dino_order[9] = -1
	for k: int in range(1,8):
		var key: int = dino_order[k]
		var j: int = k - 1
		while j >= 0 and dino_y[dino_order[j]] > dino_y[key]:
			dino_order[j+1] = dino_order[j]
			j -= 1
		dino_order[j+1] = key

func _update_hitboxes() -> void:
	for i: int in 10:
		dino_hit_x[i] = 0.0
		dino_hit_y[i] = 0.0
		dino_hit_hw[i] = 0.0
		dino_hit_hh[i] = 0.0
		if (rescued_mask & (1 << i)) == 0:
			continue
		var side: float = DINO_SIDES[i]
		if DINO_KINDS[i] == 0:
			var f: float = dino_width_factor[i]
			dino_hit_x[i] = dino_x[i]
			dino_hit_y[i] = dino_y[i] - side * 0.37 * f
			dino_hit_hw[i] = side * 0.47 * f
			dino_hit_hh[i] = side * 0.46 * f
		else:
			var f: float = dino_width_factor[i]
			dino_hit_x[i] = dino_x[i]
			dino_hit_y[i] = dino_y[i]
			dino_hit_hw[i] = side * 0.47 * f
			dino_hit_hh[i] = side * 0.47 * f

# Nearest-to-viewer priority: among hit sprites choose the largest current Y-sort depth.
func hit_test(point: Vector2) -> int:
	var best: int = -1
	var best_depth: float = -1000000.0
	for i: int in 10:
		if (rescued_mask & (1 << i)) == 0:
			continue
		if absf(point.x - dino_hit_x[i]) <= dino_hit_hw[i] and absf(point.y - dino_hit_y[i]) <= dino_hit_hh[i]:
			var depth: float = dino_y[i]
			if depth > best_depth:
				best_depth = depth
				best = i
	return best

func press(point: Vector2) -> bool:
	if not active:
		return false
	if BACK_BTN.has_point(point):
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.UI)
		navigation_requested.emit(&"home")
		return true
	if BASE_BTN.has_point(point):
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.UI)
		navigation_requested.emit(&"base")
		return true
	var i: int = hit_test(point)
	if i < 0:
		return false
	if i == 2:
		dino_react_base_x[2] = dino_anchor_x[2]
		dino_react_base_y[2] = dino_anchor_y[2]
		react_time[2] = SPLASH_TIME
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.SPLASH)
	elif i == 3:
		react_time[3] = PTERA_CALL_TIME
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.ROAR,1.58)
	elif i == 0 or i == 1 or i == 4:
		# Real interrupt: a walking predator stops on its current ground point and enters ROAR.
		dino_pending[i] = 0
		dino_target_x[i] = dino_anchor_x[i]
		dino_target_y[i] = dino_anchor_y[i]
		dino_state[i] = S_ACTION
		dino_action_kind[i] = ACT_ROAR
		dino_state_len[i] = ROAR_TIME
		dino_timer[i] = ROAR_TIME
		react_time[i] = ROAR_TIME
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.ROAR,1.0 if i == 4 else (1.08 if i == 1 else 1.16))
	else:
		# The AI state/timer is paused for the hop; the saved ground anchor never drifts.
		dino_react_base_x[i] = dino_anchor_x[i]
		dino_react_base_y[i] = dino_anchor_y[i]
		react_time[i] = HERB_JOY_TIME
		if audio != null:
			audio.play_cue(ArenaPowers.Sound.MUNCH,1.0 if i != 6 else 1.08)
	caption_index = i
	caption_time = CAPTION_TIME
	evaluate_poses(0.0,false)
	_sync_dino_sprites()
	return true

# ------------------------------- drawing: environment ----------------------------------------
func _draw_centered(text: String, rect: Rect2, px: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var tw: float = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var size: int = mini(px,floori(float(px) * maxf(rect.size.x - 8.0,1.0) / maxf(tw,1.0)))
	draw_string(font,Vector2(rect.position.x,rect.position.y + rect.size.y * 0.5 + float(size) * 0.34),text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,size,color)

func _draw_atmosphere() -> void:
	# Warm sun haze in the upper-right sky and drifting luminous pollen motes over the meadow.
	var breathe: float = 0.5 + 0.5 * sin(clock * 0.23)
	draw_circle(Vector2(1018.0,96.0),186.0,Color(1.0,0.90,0.64,0.038 + 0.014 * breathe))
	draw_circle(Vector2(1018.0,96.0),124.0,Color(1.0,0.93,0.71,0.040 + 0.016 * breathe))
	draw_circle(Vector2(736.0,424.0),118.0,Color(0.63,0.94,0.79,0.024 + 0.012 * (1.0 - breathe)))
	for j: int in 18:
		var speed: float = 4.0 + float(j % 5) * 1.35
		var mx: float = 84.0 + fposmod(float(j) * 67.3 + clock * speed,1116.0)
		var my: float = 202.0 + float(j % 7) * 54.0 + sin(clock * (0.52 + float(j % 4) * 0.11) + float(j) * 1.37) * 15.0
		var tw: float = 0.5 + 0.5 * sin(clock * (1.15 + float(j % 3) * 0.27) + float(j) * 2.1)
		var radius: float = 1.3 + float(j % 3) * 0.55
		var col: Color = Color(1.0,0.94,0.68,0.09 + 0.20 * tw) if j % 3 != 0 else Color(0.77,1.0,0.83,0.08 + 0.16 * tw)
		draw_circle(Vector2(mx,my),radius,col)

func _draw_waterfall() -> void:
	# Animated falling threads following the real waterfall ribbon (top ~x170,y104 into lagoon).
	var pulse: float = 0.5 + 0.5 * sin(clock * 1.3)
	draw_circle(Vector2(205.0,420.0),54.0,Color(0.78,0.96,1.0,0.028 + 0.014 * pulse))
	draw_circle(Vector2(202.0,430.0),31.0,Color(0.88,0.99,1.0,0.036 + 0.016 * pulse))
	for j: int in 11:
		var speed: float = 0.23 + 0.021 * float(j % 4)
		var phase: float = fposmod(clock * speed + float(j) * 0.137,1.0)
		var y: float = lerpf(104.0,432.0,phase)
		var cx: float = lerpf(172.0,204.0,phase) + sin(phase * 11.0 + float(j) * 1.9) * 4.6
		var length: float = lerpf(38.0,72.0,0.5 + 0.5 * sin(float(j) * 1.3))
		var width: float = 2.1 + float(j % 3) * 1.05
		var alpha: float = sin(PI * phase) * (0.25 + 0.20 * (float(j % 3) / 2.0))
		draw_line(Vector2(cx,y),Vector2(cx + 4.2,y + length),Color(0.89,0.985,1.0,alpha),width,true)
	# Foam blossoms where the streams meet the lagoon, plus tiny source sparkles at the lip.
	for j: int in 9:
		var phase: float = fposmod(clock * (0.54 + float(j % 3) * 0.07) + float(j) * 0.119,1.0)
		var fx: float = 184.0 + (float(j) - 4.0) * 5.4 + sin(clock * 0.9 + float(j) * 1.6) * 4.0
		var fy: float = 424.0 + (float(j % 3) - 1.0) * 5.0 + cos(clock * 0.8 + float(j)) * 2.0
		var radius: float = 3.0 + phase * 10.5
		draw_circle(Vector2(fx,fy),radius,Color(0.90,1.0,1.0,(1.0 - phase) * 0.17))
		draw_circle(Vector2(fx - 1.0,fy - 1.0),maxf(1.2,radius * 0.36),Color(1.0,1.0,1.0,(1.0 - phase) * 0.22))
	for j: int in 5:
		var phase: float = fposmod(clock * 0.71 + float(j) * 0.203,1.0)
		draw_circle(Vector2(169.0 + float(j) * 3.4 + sin(clock * 2.0 + float(j)) * 1.8,106.0 - phase * 13.0),1.3 + phase * 1.9,Color(0.93,1.0,1.0,(1.0 - phase) * 0.30))

func _draw_lanterns() -> void:
	# Four warm garden lanterns: quiet bronze posts with softly flickering golden light.
	for j: int in LANTERN_COUNT:
		var pos := Vector2(LANTERN_X[j],LANTERN_Y[j])
		var flick: float = 0.82 + 0.15 * sin(clock * (2.35 + float(j) * 0.53) + float(j) * 1.77) + 0.05 * sin(clock * 6.7 + float(j) * 2.3)
		flick = clampf(flick,0.58,1.05)
		draw_line(pos + Vector2(0.0,7.0),pos + Vector2(0.0,29.0),Color(0.17,0.12,0.08,0.76),2.2,true)
		draw_line(pos + Vector2(-4.0,7.0),pos + Vector2(4.0,7.0),Color(0.19,0.14,0.09,0.72),2.0,true)
		draw_circle(pos,23.0 + 3.0 * flick,Color(1.0,0.66,0.25,0.065 * flick))
		draw_circle(pos,13.0 + 1.8 * flick,Color(1.0,0.73,0.31,0.15 * flick))
		draw_circle(pos,6.3,Color(1.0,0.83,0.46,0.78 * flick))
		draw_circle(pos - Vector2(1.2,1.35),2.5,Color(1.0,0.98,0.83,0.93 * flick))

# ------------------------------- drawing: creatures ------------------------------------------
func _draw_mosa_rings(cx: float, cy: float) -> void:
	for j: int in MOSA_RIPPLES:
		var age: float = fposmod(clock * 0.52 + float(j) / 3.0,1.0)
		var radius: float = 25.0 + age * 76.0
		var alpha: float = (1.0 - age) * (0.34 + 0.10 * sin(clock * 2.1 + float(j) * 1.7))
		draw_set_transform(Vector2(cx,cy + 10.0),0.0,Vector2(1.0,0.31))
		draw_arc(Vector2.ZERO,radius,0.0,TAU,40,Color(0.82,0.98,0.97,alpha),2.5 - age * 0.9,true)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _draw_mosa_splash(cx: float, cy: float, progress: float) -> void:
	var p: float = clampf(progress,0.0,1.0)
	if p <= 0.0 or p >= 1.0:
		return
	# Bright expanding surface burst plus a fountain of pale droplets tracing ballistic arcs.
	var burst: float = sin(PI * p)
	draw_set_transform(Vector2(cx,cy + 12.0),0.0,Vector2(1.0,0.30))
	draw_arc(Vector2.ZERO,32.0 + p * 96.0,0.0,TAU,40,Color(0.87,1.0,1.0,burst * 0.58),3.4 - p * 1.2,true)
	draw_arc(Vector2.ZERO,20.0 + p * 62.0,0.0,TAU,32,Color(1.0,1.0,1.0,burst * 0.42),2.2,true)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	for j: int in MOSA_DROPLETS:
		var delay: float = float(j % 4) * 0.045
		var q: float = (p - delay) / (1.0 - delay)
		if q <= 0.0 or q >= 1.0:
			continue
		var spread: float = (float(j) - float(MOSA_DROPLETS - 1) * 0.5) / float(MOSA_DROPLETS - 1)
		var dx: float = cx + spread * 22.0 + spread * 150.0 * q
		var dy: float = cy + 10.0 - (150.0 + float(j % 5) * 24.0) * q + 228.0 * q * q
		var alpha: float = sin(PI * q) * (0.90 - 0.25 * q)
		var radius: float = 3.6 - 2.0 * q + float(j % 3) * 0.24
		draw_circle(Vector2(dx,dy),radius,Color(0.82,1.0,1.0,alpha))
		if j % 3 == 0:
			draw_circle(Vector2(dx - 0.8,dy - 0.8),radius * 0.42,Color(1.0,1.0,1.0,alpha * 0.86))

func _sync_dino_sprites() -> void:
	## One persistent, plain, material-free Sprite2D per species; exactly one opaque silhouette,
	## alpha 1.0, strictly positive scale. The Variant-2 frame code resolves through the
	## preallocated table; loaded owner frames use their own measured anchor and scale, while
	## absent frames resolve to the documented base idle/action slot.
	if not active or dino_sprites.size() != DINO_COUNT or mirrored_art.size() != DINO_COUNT or action_mirrored_art.size() != DINO_COUNT or frame_tex.size() != DINO_COUNT * F_COUNT or frame_tex_mirrored.size() != DINO_COUNT * F_COUNT:
		return
	dino_drawn_mask = 0
	dino_drawn_count = 0
	dino_z[2] = Z_DINO_BACK
	for slot: int in 8:
		dino_z[dino_order[slot]] = Z_DINO_BACK + 2 + slot * 2
	dino_z[3] = Z_DINO_BACK + 18
	for i: int in DINO_COUNT:
		var sprite: Sprite2D = dino_sprites[i]
		if (rescued_mask & (1 << i)) == 0:
			if sprite.visible:
				sprite.visible = false
			continue
		dino_drawn_mask |= 1 << i
		dino_drawn_count += 1
		var frame: int = dino_frame[i]
		if frame < 0 or frame >= F_COUNT:
			frame = F_IDLE
		var mirrored: bool = dino_mirror[i] != 0
		var tex: Texture2D = _frame_texture(i,frame,mirrored)
		if sprite.texture != tex:
			sprite.texture = tex
		var off: Vector2 = _frame_anchor_offset(i,frame,mirrored)
		if sprite.offset != off:
			sprite.offset = off
		var pose_mult: float = _frame_pose_multiplier(i,frame)
		var sx: float = dino_scale_x[i] * dino_squash_x[i] * pose_mult
		var sy: float = dino_scale_y[i] * dino_squash_y[i] * pose_mult
		sprite.position = Vector2(dino_x[i],dino_y[i])
		sprite.rotation = dino_angle[i]
		sprite.scale = Vector2(sx,sy)
		if sprite.z_index != dino_z[i]:
			sprite.z_index = dino_z[i]
		if sprite.modulate != Color.WHITE:
			sprite.modulate = Color.WHITE
		if not sprite.visible:
			sprite.visible = true

func _draw_creatures() -> void:
	_sync_dino_sprites()
	if (rescued_mask & (1 << 2)) != 0:
		var bx: float = dino_anchor_x[2]
		var by: float = dino_anchor_y[2]
		if react_time[2] > 0.0:
			bx = dino_react_base_x[2]
			by = dino_react_base_y[2]
		_draw_mosa_rings(bx,by)
		if dino_phase[2] == M_REACT and react_time[2] > 0.0:
			var e: float = SPLASH_TIME - react_time[2]
			_draw_mosa_splash(bx,by,clampf(e / SPLASH_TIME,0.0,1.0))
		elif mosa_leap_left > 0.0 and (dino_phase[2] == M_BREACH or dino_phase[2] == M_PEAK or dino_phase[2] == M_SPLASH_DIVE):
			_draw_mosa_splash(bx,by,clampf(1.0 - mosa_leap_left / maxf(mosa_leap_total,0.001),0.0,1.0))

# Friendly answer to a tap: golden/aqua call rings ripple from the beak in flight or on the cliff.
func _draw_ptera_call() -> void:
	if (rescued_mask & (1 << 3)) == 0 or react_time[3] <= 0.0 or dino_phase[3] != P_CALL:
		return
	var side: float = DINO_SIDES[3]
	var e: float = PTERA_CALL_TIME - react_time[3]
	var mx: float = dino_mouth_x[3]
	var my: float = dino_mouth_y[3]
	for j: int in 4:
		var age: float = e - float(j) * 0.19
		if age < 0.0 or age > 0.92:
			continue
		var fade: float = 1.0 - age / 0.92
		var radius: float = side * 0.10 + age * side * 0.52
		draw_arc(Vector2(mx,my),radius,0.0,TAU,30,Color(1.0,0.90,0.48,0.72 * fade),3.0 - 1.6 * age,true)
		draw_arc(Vector2(mx,my),radius - 4.0,0.0,TAU,26,Color(0.62,0.97,1.0,0.46 * fade),1.8,true)

func _draw_roar_rings() -> void:
	for k: int in 3:
		var i: int = PRED_ROARERS[k]
		if (rescued_mask & (1 << i)) == 0 or dino_roar_elapsed[i] < 0.0:
			continue
		var side: float = DINO_SIDES[i]
		var e: float = dino_roar_elapsed[i]
		var mx: float = dino_mouth_x[i]
		var my: float = dino_mouth_y[i]
		# A new golden ring leaves the open mouth every 0.20 s throughout the full 2.4 s roar.
		for j: int in 10:
			var age: float = e - float(j) * 0.20
			if age < 0.0 or age > 0.78:
				continue
			var radius: float = side * 0.10 + age * (side * 0.95)
			var fade: float = 1.0 - age / 0.78
			var alpha: float = fade * (0.58 + 0.10 * dino_roar_env[i])
			var thick: float = lerpf(3.4,1.0,age / 0.78)
			draw_arc(Vector2(mx,my),radius,0.0,TAU,32,Color(1.0,0.86,0.42,alpha),thick,true)

# Call-ring helper is emitted above; leaf/heart helpers below serve the herb tap confetti.
func _draw_leaf(px: float, py: float, angle: float, size: float, color: Color) -> void:
	draw_set_transform(Vector2(px,py),angle,Vector2(1.0,0.47))
	draw_circle(Vector2.ZERO,size,color)
	draw_circle(Vector2(-size * 0.18,0.0),size * 0.68,color)

func _draw_heart(px: float, py: float, size: float, color: Color) -> void:
	draw_set_transform(Vector2(px,py),0.0,Vector2(size,size))
	draw_circle(Vector2(-0.24,-0.08),0.30,color)
	draw_circle(Vector2(0.24,-0.08),0.30,color)
	draw_colored_polygon(heart_shape,color)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _draw_herb_vfx() -> void:
	for h: int in 5:
		var i: int = 5 + h
		if (rescued_mask & (1 << i)) == 0:
			continue
		var side: float = DINO_SIDES[i]
		var facing: int = dino_facing[i]
		# A little carousel of tender green leaves floats up to the mouth during every grazing bend.
		if react_time[i] <= 0.0 and dino_phase[i] == PARK_GRAZE and dino_graze[i] > 0.025:
			for j: int in 2:
				var p: float = fposmod(clock * (1.12 + float(j) * 0.065) + float(j) * 0.263 + float(i) * 0.117,1.0)
				var s: float = smoothstep(0.0,0.68,p)
				var start_x: float = dino_x[i] + float(facing) * side * (0.16 + 0.095 * float(j)) + sin(float(j) * 2.1 + clock * 1.3) * side * 0.035
				var start_y: float = dino_y[i] - 2.0 - float(j % 2) * 4.0
				var target_x: float = dino_x[i] + float(facing) * side * 0.255
				var target_y: float = dino_y[i] - side * 0.245
				var px: float = lerpf(start_x,target_x,s) + sin(p * TAU + float(j) * 1.7) * side * 0.036 * (1.0 - p)
				var py: float = lerpf(start_y,target_y,s) - sin(PI * p) * side * 0.105
				var alpha: float = sin(PI * p) * dino_graze[i] * 0.95
				var col: Color = Color(0.45,0.77,0.23,alpha) if j % 2 == 0 else Color(0.70,0.86,0.30,alpha)
				_draw_leaf(px,py,p * TAU * 1.35 + float(j) * 0.9,side * (0.043 + 0.012 * float(j % 2)),col)
		if react_time[i] <= 0.0:
			continue
		# Tap: happy hop with warm hearts and a confetti of leaves.
		var e: float = HERB_JOY_TIME - react_time[i]
		for j: int in 6:
			var age: float = e - float(j) * 0.052
			if age < 0.0 or age > 0.88:
				continue
			var k: float = age / 0.88
			var hx: float = dino_x[i] + float(facing) * side * (0.06 + 0.115 * float(j)) + sin(age * 7.5 + float(j) * 1.8) * side * 0.055
			var hy: float = dino_y[i] - side * 0.50 - age * side * 0.78 + cos(age * 5.0 + float(j)) * side * 0.03
			var col: Color = Color(1.0,0.42,0.55,(1.0 - k) * 0.95) if j % 2 == 0 else Color(1.0,0.62,0.68,(1.0 - k) * 0.95)
			_draw_heart(hx,hy,side * (0.046 + 0.016 * float(j % 3)),col)
		for j: int in 8:
			var age: float = e - float(j) * 0.038
			if age < 0.0 or age > 0.82:
				continue
			var k: float = age / 0.82
			var side_sign: float = -1.0 if j % 2 == 0 else 1.0
			var lx: float = dino_x[i] + side_sign * (side * 0.20 + age * side * (0.32 + 0.04 * float(j % 3))) + sin(age * 8.0 + float(j)) * side * 0.05
			var ly: float = dino_y[i] - side * 0.42 - age * side * 0.62 + age * age * side * 0.42
			var col: Color = Color(0.48,0.79,0.26,(1.0 - k) * 0.95) if j % 2 == 0 else Color(0.92,0.76,0.26,(1.0 - k) * 0.95)
			_draw_leaf(lx,ly,age * 5.0 + float(j) * 0.8,side * (0.042 + 0.012 * float(j % 3)),col)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

# ------------------------------- drawing: UI --------------------------------------------------
func _draw_ui() -> void:
	draw_style_box(btn_style,BACK_BTN)
	_draw_centered(back_label,BACK_BTN,23,Color("ffe9a6"))
	draw_style_box(btn_style,BASE_BTN)
	_draw_centered(base_label,BASE_BTN,23,Color("ffe9a6"))
	draw_style_box(pill_style,STATUS_RECT)
	_draw_centered(status_text,STATUS_RECT,20,Color("a9f5e4"))

func _draw_empty_card() -> void:
	draw_style_box(empty_style,EMPTY_RECT)
	var title_rect := Rect2(EMPTY_RECT.position.x + 24.0,EMPTY_RECT.position.y + 20.0,EMPTY_RECT.size.x - 48.0,38.0)
	_draw_centered(empty_title,title_rect,25,Color("ffd976"))
	var font: Font = ThemeDB.fallback_font
	var y: float = EMPTY_RECT.position.y + 92.0
	for row: String in empty_lines:
		draw_string(font,Vector2(EMPTY_RECT.position.x + 34.0,y),row,HORIZONTAL_ALIGNMENT_CENTER,EMPTY_RECT.size.x - 68.0,24,Color("f2fbff"))
		y += 31.0

func _draw_caption() -> void:
	if caption_time <= 0.0 or caption_index < 0 or caption_index >= 10:
		return
	var fade: float = clampf(caption_time / 0.24,0.0,1.0)
	draw_style_box(caption_style,CAPTION_RECT)
	_draw_centered(caption_titles[caption_index],Rect2(CAPTION_RECT.position.x + 24.0,CAPTION_RECT.position.y + 10.0,CAPTION_RECT.size.x - 48.0,32.0),23,Color(1.0,0.87,0.50,fade))
	_draw_centered(caption_replies[caption_index],Rect2(CAPTION_RECT.position.x + 26.0,CAPTION_RECT.position.y + 43.0,CAPTION_RECT.size.x - 52.0,34.0),21,Color(0.95,0.985,1.0,fade))

func _draw() -> void:
	if not active:
		return
	# The opaque painting and grounded shadows are emitted by the ParkBackdrop child (z=-100).
	# Dust lives at z=-60; each creature is one plain Sprite2D at Z_DINO_BACK and above. This
	# parent draw list is the upper lighting/VFX/UI plane at z=0 and owns no world occluder.
	_draw_atmosphere()
	_draw_waterfall()
	_draw_lanterns()
	dino_drawn_mask = 0
	dino_drawn_count = 0
	_draw_creatures()
	_draw_roar_rings()
	_draw_ptera_call()
	_draw_herb_vfx()
	_draw_ui()
	if rescued_count == 0:
		_draw_empty_card()
	_draw_caption()
