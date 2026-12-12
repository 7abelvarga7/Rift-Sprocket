extends RefCounted
var data: Dictionary
var lines: Array = []
var speaker := ""
var caption := ""
var duration := 0.0
var last := {}
var time := 0.0
var choices: Array = []
var stability := 56
var suspicion := 9
var news := "All quiet. Suspiciously quiet."
var guests: Array = []

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/episodes.json"))

func cue(id: String, interrupt := false) -> void:
	if not data.events.has(id): return
	if interrupt:
		lines.clear()
		duration = 0
	elif time-last.get(id,-100.0)<12.0 or lines.size()>3:
		return
	last[id] = time
	lines.append_array(data.events[id])
	tick(0)

func tick(dt: float) -> bool:
	time += dt
	duration -= dt
	if duration>0: return false
	if lines.is_empty():
		speaker = ""
		caption = ""
		return false
	var line: Array = lines.pop_front()
	speaker = line[0]
	caption = line[1]
	duration = maxf(2.65,caption.length()*0.061)
	return true

func choose(index: int, option: int) -> bool:
	if index!=choices.size() or index>=data.choices.size() or option not in [0,1]:
		return false
	var effect: Dictionary = data.choices[index].options[option]
	choices.append(effect.flag)
	guests.append(effect.guest)
	stability = clampi(stability+effect.stability,0,100)
	suspicion = clampi(suspicion+effect.suspicion,0,100)
	news = effect.news
	cue("safe" if option==0 else "risk",true)
	return true
