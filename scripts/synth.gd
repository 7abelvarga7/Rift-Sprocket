extends Node
## Small mono PCM clips are generated once. Reuse eight voices and one ambience loop.
const RATE := 22050
var library := {}
var voices: Array[AudioStreamPlayer] = []
var bed := AudioStreamPlayer.new()
var track := ""
var cursor := 0
var foot := 0.0
var paused := false

func _ready() -> void:
	add_child(bed)
	bed.volume_db = -20
	for i in 8:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voice.volume_db = -13
		voices.append(voice)
	for name_id: String in ["jet","garage","pop","zap","rift","chirp","step","click","hurt","pluck"]:
		library[name_id] = synthesize(name_id)

func synthesize(id: String) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	var loop := id in ["garage","jet"]
	var n := RATE if loop else int(RATE*float({"pop":0.21,"zap":0.19,"rift":0.91,"chirp":0.24,"step":0.09,"click":0.064,"hurt":0.34,"pluck":1.16}[id]))
	var bytes := PackedByteArray()
	bytes.resize(2*n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	var noise := 0.0
	for i in n:
		var f := float(i)/n
		var t := TAU*float(i)/RATE
		var a := 0.0
		noise = lerpf(noise,rng.randf_range(-1,1),0.24)
		match id:
			"jet": a = 0.47*sin(t*66)+0.2*sin(t*132)+0.27*noise
			"garage": a = 0.25*sin(t*85)+0.07*sin(t*170)+0.13*sin(t*260)*sin(t*2)
			"pop": a = sin(t*(810-375*f))*0.71
			"zap": a = sin(t*(1050-492*f))*0.62+noise*0.23
			"rift": a = 0.24*sin(t*(355+f*511))+0.27*sin(t*1220)*sin(t*8)+noise*0.54
			"chirp": a = sin(t*(404+44*floorf(f*4)))*absf(sin(PI*f*4))*0.49
			"step": a = noise+sin(107*t)*0.28
			"click": a = 0.53*sin(t*721)
			"pluck": a = (sin(t*329.63)*0.28+sin(t*659.45)*0.09+sin(t*991)*0.045)*exp(-3.3*f)
			"hurt": a = noise*0.57+sin(t*(160-f*65))*0.45
		var env := 1.0 if loop else minf(f*32,1)*pow(1.0-f,1.48)
		bytes.encode_s16(i*2,roundi(clampf(a*env,-1,1)*30500))
	sample.data = bytes
	if loop:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_end = n
	return sample

func play(id: String, pitch := 1.0) -> void:
	if DisplayServer.get_name()=="headless": return
	var voice := voices[cursor]
	cursor = (cursor+1)%voices.size()
	voice.stream = library[id]
	voice.pitch_scale = pitch
	voice.play()
	voice.stream_paused = paused

func pause_audio(value: bool) -> void:
	if value==paused: return
	paused = value
	bed.stream_paused = value
	for voice in voices:
		voice.stream_paused = value

func ambient(id: String, speed: float, walking: bool, dt: float) -> void:
	if DisplayServer.get_name()=="headless": return
	if id!=track:
		bed.stop()
		track = id
		if id!="":
			bed.stream = library[id]
			bed.play()
	bed.pitch_scale = 0.86+absf(speed)*0.019
	foot -= dt
	if walking and foot<=0:
		play("step",1.08 if cursor%2 else 0.92)
		foot = 0.32
