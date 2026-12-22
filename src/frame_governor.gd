extends RefCounted

var mode := 0
var quality := 1
var frames := 0
var elapsed := 0.0
var recovery := 0.0
var samples := PackedFloat64Array()
var cursor := 0

func _init() -> void:
	samples.resize(120)

func set_mode(value: int) -> void:
	mode = value
	quality = 0 if mode==1 else 1
	reset()

func reset() -> void:
	cursor = 0
	samples.fill(0)
	frames = 0
	elapsed = 0.0
	recovery = 0.0

func frame(dt: float) -> void:
	if mode!=0 or dt<=0:
		return
	frames += 1
	elapsed += dt-samples[cursor]
	samples[cursor] = dt
	cursor = (cursor+1)%120
	if frames<120:
		return
	var mean := elapsed/120
	if quality and mean>0.0192:
		quality = 0
		reset()
		return
	if not quality:
		if mean<0.0155:
			recovery += elapsed if frames==120 else dt
			if recovery>=4.999999:
				quality = 1
				reset()
		else:
			recovery = 0
