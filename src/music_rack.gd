class_name MusicRack
extends Node

enum Track { MENU, JUNGLE, LAVA, ICE, STORM, BOSS, FINAL, CREDITS, START, FAIL, HUB, JINGLE_WIN, JINGLE_BOSS, JINGLE_CHEST, JINGLE_ARENA }
const ONE_SHOT := [Track.FAIL, Track.JINGLE_WIN, Track.JINGLE_BOSS, Track.JINGLE_CHEST, Track.JINGLE_ARENA]
const TRACK_PATHS: Array[String] = [
	"res://assets/audio/music/bgm_menu.ogg","res://assets/audio/music/bgm_jungle.ogg",
	"res://assets/audio/music/bgm_lava.ogg","res://assets/audio/music/bgm_ice.ogg",
	"res://assets/audio/music/bgm_storm.ogg","res://assets/audio/music/bgm_boss.ogg",
	"res://assets/audio/music/bgm_final_boss.ogg","res://assets/audio/music/bgm_credits.ogg",
	"res://assets/audio/music/bgm_start.ogg","res://assets/audio/music/bgm_fail.ogg",
	"res://assets/audio/music/bgm_hub.ogg","res://assets/audio/music/jingle_victory.ogg",
	"res://assets/audio/music/jingle_boss_win.ogg","res://assets/audio/music/jingle_chest_legend.ogg",
	"res://assets/audio/music/jingle_fail.ogg"]
var voices: Array[AudioStreamPlayer] = []
var levels := PackedFloat32Array()
var current: int = -1
var jingle_voice: int = -1
var jingle_duck: bool = false
var volume := 0.85:
	set(value):
		volume = clampf(value,0,1)
		if is_node_ready():
			apply_volume()
var muted: bool:
	get: return volume<=0.001
	set(value): volume = 0.0 if value else 0.85

func apply_volume() -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_mute(bus,muted)
	AudioServer.set_bus_volume_db(bus,-8.0+linear_to_db(maxf(volume,0.0001)))

var ducked: bool = false
var hold: bool = false
var fade: float = 1.0
var silent: bool = false

func _ready() -> void:
	silent = DisplayServer.get_name()=="headless"
	apply_volume()
	levels.resize(TRACK_PATHS.size())
	for i: int in TRACK_PATHS.size():
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = -80
		if i in ONE_SHOT:
			player.finished.connect(_on_voice_finished.bind(i))
		add_child(player)
		voices.append(player)

func ensure_track(index: int) -> bool:
	if index<0 or index>=TRACK_PATHS.size() or index>=voices.size():
		return false
	if voices[index].stream!=null:
		return true
	var track: AudioStreamOggVorbis = ResourceLoader.load(TRACK_PATHS[index]) as AudioStreamOggVorbis
	if track==null:
		push_error(Loc.t("Не удалось загрузить трек ")+TRACK_PATHS[index])
		return false
	track.loop = index not in ONE_SHOT
	voices[index].stream = track
	return true

func track_stream(index: int) -> AudioStreamOggVorbis:
	if not ensure_track(index):
		return null
	return voices[index].stream as AudioStreamOggVorbis

func loaded_count() -> int:
	var total := 0
	for voice: AudioStreamPlayer in voices:
		if voice.stream!=null:
			total += 1
	return total

func _on_voice_finished(index: int) -> void:
	if index==jingle_voice:
		jingle_voice = -1
		jingle_duck = false
		levels[index] = 0.0

func _silence_others(keep: int) -> void:
	for k: int in voices.size():
		if k==keep:
			continue
		levels[k] = 0.0
		voices[k].stop()
		voices[k].volume_db = -80
	if jingle_voice>=0:
		jingle_voice = -1
		jingle_duck = false

func select(index: int, instant: bool = false) -> void:
	if index<0 or index>=TRACK_PATHS.size():
		return
	if not ensure_track(index):
		return
	var one_shot: bool = index in ONE_SHOT
	if index==current and not one_shot and not instant:
		return
	if instant:
		_silence_others(index)
		current = index
		levels[index] = 1.0
		fade = 1.0
		voices[index].stop()
		voices[index].volume_db = linear_to_db(maxf(0.0001,levels[index]*fade))
		if not silent:
			voices[index].play()
		return
	if jingle_voice>=0 and jingle_voice!=index:
		voices[jingle_voice].stop()
		levels[jingle_voice] = 0.0
		jingle_voice = -1
		jingle_duck = false
	if current>=0 and levels[current]==0 and voices[current].playing:
		voices[current].stop()
	current = index
	if one_shot:
		voices[current].stop()
		levels[current] = 1.0
		if not silent:
			voices[current].play()
		return
	if not silent and not voices[current].playing:
		voices[current].play()

func play_jingle(index: int = Track.JINGLE_CHEST) -> void:
	if index<0 or index>=TRACK_PATHS.size() or not (index in ONE_SHOT):
		return
	if not ensure_track(index):
		return
	if jingle_voice>=0 and jingle_voice!=index:
		voices[jingle_voice].stop()
		levels[jingle_voice] = 0.0
	jingle_voice = index
	jingle_duck = true
	voices[index].stream.loop = false
	voices[index].stop()
	levels[index] = 1.0
	voices[index].volume_db = linear_to_db(maxf(0.0001,levels[index]))
	if not silent:
		voices[index].play()

func stop_jingle() -> void:
	jingle_duck = false
	if jingle_voice>=0:
		voices[jingle_voice].stop()
		levels[jingle_voice] = 0.0
		jingle_voice = -1

static func tournament_track(biome: int) -> int:
	match clampi(biome,0,4):
		0: return Track.JUNGLE
		1: return Track.LAVA
		2: return Track.ICE
		3: return Track.STORM
		_: return Track.FINAL

func battle(index: int, boss: bool) -> void:
	if boss:
		select(Track.FINAL if index==4 else Track.BOSS)
	else:
		select(clampi(index+1,1,4))

func _process(dt: float) -> void:
	fade = move_toward(fade,0.0 if muted or hold else (0.25 if ducked or jingle_duck else 1.0),dt*4.0)
	for i: int in voices.size():
		if i==jingle_voice:
			if levels[i]==0 and not voices[i].playing:
				continue
			levels[i] = move_toward(levels[i],1.0,dt/0.15)
			voices[i].volume_db = linear_to_db(maxf(0.0001,levels[i]))
			if levels[i]==0 and voices[i].playing:
				voices[i].stop()
			continue
		if levels[i]==0 and current!=i:
			continue
		levels[i] = move_toward(levels[i],1.0 if i==current else 0.0,dt/0.4)
		voices[i].volume_db = linear_to_db(maxf(0.0001,levels[i]*fade))
		if levels[i]==0 and voices[i].playing:
			voices[i].stop()
