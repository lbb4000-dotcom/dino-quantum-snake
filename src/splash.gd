extends Node2D
signal loaded(scene: PackedScene)
const EMBLEM := preload("res://assets/ui/app_emblem.webp")
const AUTHOR := preload("res://src/author.gd")
const TICKER := "★ КВАНТОВЫЙ ДИНО-ЗМЕЙ ★ РУКОВОДИТЕЛЬ ПРОЕКТА — "
const TICKER_TAIL := " ★ ОТРЯД: АРТЁМ, ТЁМА-ЩИТ, ТИХОМИР И ЯНА ★ СПАСИ ДИНО-ЗЕМЛЮ! ★"
const SAVE_PATH := "user://save_v2.json"
const WARM: Array[String] = ["res://assets/portraits/yana.webp","res://assets/audio/music/bgm_menu.ogg","res://arena.tscn","res://menu.tscn"]
var ticker_text := ""
var title_text := ""
var loading_text := ""
var save_path := SAVE_PATH
var held: Array[Resource] = []
var elapsed: float = 0.0
var fraction: float = 0.0
var ticker := Label.new()
var logo := Sprite2D.new()
var ring := Node2D.new()
var bar := Polygon2D.new()
var fast: bool = false
var done: bool = false

func _ready() -> void:
	# Resolve the saved language before any text is built or drawn on this first scene.
	Loc.apply(_saved_language())
	ticker_text = Loc.t(TICKER)+AUTHOR.display_upper()+Loc.t(TICKER_TAIL)
	title_text = Loc.t("КВАНТОВЫЙ ДИНО-ЗМЕЙ")
	loading_text = Loc.t("ЗАГРУЗКА...")
	fast = OS.get_cmdline_user_args().has("--fast-start")
	logo.texture = EMBLEM
	logo.scale = Vector2.ONE*0.63
	add_child(logo)
	add_child(ring)
	for i: int in 3:
		var arc := Line2D.new()
		arc.width = 6.0
		arc.default_color = Color("47efff") if i!=1 else Color("ffc44a")
		arc.begin_cap_mode = Line2D.LINE_CAP_ROUND
		arc.end_cap_mode = Line2D.LINE_CAP_ROUND
		for j: int in 37:
			arc.add_point(Vector2.from_angle(i*TAU/3+j*0.045)*153)
		ring.add_child(arc)
	bar.polygon = PackedVector2Array([Vector2.ZERO,Vector2(494,0),Vector2(494,9),Vector2(0,9)])
	bar.color = Color("4fffe1")
	add_child(bar)
	ticker.text = ticker_text
	ticker.add_theme_font_size_override("font_size",24)
	ticker.modulate = Color("86eaff")
	add_child(ticker)
	layout()
	get_viewport().size_changed.connect(layout)
	for path: String in WARM:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var resource: Resource = load(path)
		if resource == null:
			push_error(path)
			return
		held.append(resource)

func _saved_language() -> String:
	if not FileAccess.file_exists(save_path):
		return "auto"
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path))!=OK or not json.data is Dictionary:
		return "auto"
	var settings: Variant = json.data.get("settings")
	if not settings is Dictionary:
		return "auto"
	var chosen: Variant = settings.get("language")
	return chosen if chosen is String and chosen in ["auto","ru","en"] else "auto"

func layout() -> void:
	var size: Vector2 = get_viewport_rect().size
	logo.position = size*0.5-Vector2(0,87)
	ring.position = logo.position
	bar.position = size*0.5+Vector2(-247,220)
	ticker.position = Vector2(size.x*0.68,size.y-65)
	queue_redraw()

func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO,size),Color("050816"))
	draw_circle(logo.position,163,Color("08213e"))
	draw_arc(logo.position,161,0,TAU,128,Color("1c6685"),2,true)
	draw_string(ThemeDB.fallback_font,Vector2(0,size.y*0.5+138),title_text,HORIZONTAL_ALIGNMENT_CENTER,size.x,47,Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(0,size.y*0.5+194),loading_text,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,Color("ffcf4c"))
	draw_rect(Rect2(bar.position,Vector2(494,9)),Color("173751"))

func _process(dt: float) -> void:
	elapsed += dt
	logo.modulate.a = minf(1,elapsed*3.2)
	ring.rotation += dt*2.7
	ticker.position.x -= dt*200
	var ratio: float = float(held.size())/WARM.size()
	fraction = minf(ratio,1.0 if fast else elapsed/1.82)
	bar.scale.x = maxf(0.001,fraction)
	if fast or elapsed>=2.0:
		finish()

func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey) and e.is_pressed():
		finish()

func finish() -> void:
	if done or held.size()!=WARM.size():
		return
	done = true
	var scene := held[-1] as PackedScene
	if loaded.has_connections():
		loaded.emit(scene)
	else:
		get_tree().change_scene_to_packed(scene)
