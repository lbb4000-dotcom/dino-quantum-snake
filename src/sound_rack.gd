class_name SoundRack
extends Node

const CUES: Array[AudioStream] = [
	preload("res://assets/audio/sfx/gem.wav"), preload("res://assets/audio/sfx/coin.wav"),
	preload("res://assets/audio/sfx/module.wav"), preload("res://assets/audio/sfx/dash.wav"),
	preload("res://assets/audio/sfx/mega.wav"), preload("res://assets/audio/sfx/shield.wav"),
	preload("res://assets/audio/sfx/boom.wav"), preload("res://assets/audio/sfx/egg.wav"),
	preload("res://assets/audio/sfx/ui.wav"), preload("res://assets/audio/sfx/siren.wav"),
	preload("res://assets/audio/sfx/boss_hit.wav"), preload("res://assets/audio/sfx/victory.wav"),
	preload("res://assets/audio/sfx/cut.wav"), preload("res://assets/audio/sfx/ring.wav"),
	preload("res://assets/audio/sfx/glitch.wav"), preload("res://assets/audio/sfx/overdrive.wav"),
	preload("res://assets/audio/sfx/laser.wav"), preload("res://assets/audio/sfx/shatter.wav"),
	preload("res://assets/audio/sfx/fanfare.wav"), preload("res://assets/audio/sfx/star_pop.wav"),
	preload("res://assets/audio/sfx/firework.wav"), preload("res://assets/audio/sfx/level_up.wav"),
	preload("res://assets/audio/sfx/chest_open.wav"), preload("res://assets/audio/sfx/boss_warn.wav"),
	preload("res://assets/audio/sfx/roar.wav"), preload("res://assets/audio/sfx/splash.wav"),
	preload("res://assets/audio/sfx/munch.wav")]
var volume := 0.90:
	set(value):
		volume = clampf(value,0,1)
		if is_node_ready():
			apply_volume()
var muted: bool:
	get: return volume<=0.001
	set(value): volume = 0.0 if value else 0.90

func apply_volume() -> void:
	var bus := AudioServer.get_bus_index(&"SFX")
	AudioServer.set_bus_mute(bus,muted)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(volume,0.0001))-7.0)

var vibration: bool = true
var cursor: int = 0
var last_cue := -1
var played: int = 0
var last_pitch: float = 1.0
var voices: Array[AudioStreamPlayer] = []
var silent_driver: bool = false

func _ready() -> void:
	apply_volume()
	silent_driver = DisplayServer.get_name()=="headless"
	for i: int in 12:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		voices.append(voice)

func play_cue(id: int, pitch: float = 1.0) -> void:
	if id==ArenaPowers.Sound.MEGA:
		vibe(130)
	elif id==ArenaPowers.Sound.SHIELD or id==ArenaPowers.Sound.MODULE or id==ArenaPowers.Sound.EGG:
		vibe(80)
	if muted:
		return
	last_pitch = clampf(pitch,0.5,2.0)
	last_cue = id
	played += 1
	if silent_driver:
		return
	var voice: AudioStreamPlayer = voices[cursor]
	voice.stream = CUES[id]
	voice.pitch_scale = last_pitch
	voice.play()
	cursor = (cursor+1)%voices.size()

func cue(id: int, combo: int = 1) -> void:
	play_cue(id, 1.0 + 0.045*clampi(combo-1,0,9) if id==ArenaPowers.Sound.GEM else 1.0)

func consume(mask: int, combo: int, drive_pitch: float = 0.0) -> void:
	for i: int in CUES.size():
		if mask & (1<<i):
			if drive_pitch > 0.0 and (i==ArenaPowers.Sound.OVERDRIVE or i==ArenaPowers.Sound.GEM):
				play_cue(i,drive_pitch)
			else:
				cue(i,combo)

var vibration_events: int = 0

var last_ms := 0
var last_amp := 0.0

func vibe(ms: int,amp: float = 1.0) -> void:
	if not vibration:
		return
	vibration_events += 1
	last_ms = ms
	last_amp = amp
	if not silent_driver and OS.has_feature("android"):
		Input.vibrate_handheld(ms,amp)

func hit() -> void:
	vibe(75)
