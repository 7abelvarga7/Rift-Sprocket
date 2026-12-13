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
		clear_dialogue()
	elif has_dialogue() or time-last.get(id,-100.0)<12.0:
		return
	last[id] = time
	lines.append_array(data.events[id])
	advance_dialogue()

func has_dialogue() -> bool:
	return speaker!="" or caption!=""

func clear_dialogue() -> void:
	lines.clear()
	speaker = ""
	caption = ""
	duration = 0

func speak(person: String, line: String) -> void:
	if has_dialogue(): return
	lines.append([person,line])
	advance_dialogue()

func tick(dt: float) -> bool:
	time += dt
	return false

func advance_dialogue() -> bool:
	if lines.is_empty():
		clear_dialogue()
		return false
	var line: Array = lines.pop_front()
	speaker = line[0]
	caption = line[1]
	duration = 0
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

const STAGES := ["garage","wake","wifi","plaza","patch","shelf","vault","anchors","finished"]
const OBJECTIVES := {
	"garage":"Sneak into the garage","wake":"Uncover the CRT","wifi":"Connect Benny to Wi-Fi",
	"plaza":"Stop the VR goo","patch":"Patch Benny","shelf":"Find the tool rack",
	"vault":"Read Otto’s vault log","finished":"Free exploration"}
const ENDINGS := [
	["Quiet Hours","The sky seals up. Benny gets Saturdays off. Otto teaches the toaster to apologize."],
	["Open House","The universe holds. Oakhaven is a tourist stop. Claire charges admission at the mailbox."],
	["Second Breakfast","Time folds in half. Alex has to spend the holidays here twice. The toast is perfect."]]
var stage := "garage"
var wrecked := false
var reset_used := false
var ending := -1

func objective() -> String:
	if stage=="anchors":
		return ["","Link the Gorge anchor","Link the Mire anchor","Link the Bazaar anchor","Seal the Edge"][choices.size()]
	return OBJECTIVES[stage]

func finish() -> void:
	if stage!="anchors" or choices.size()!=4: return
	ending = 2 if stability<50 else (1 if suspicion>=33 else 0)
	stage = "finished"

func reset_town() -> bool:
	if not wrecked or reset_used: return false
	wrecked = false
	reset_used = true
	suspicion = maxi(suspicion-7,0)
	return true

func restore(source: Dictionary) -> bool:
	var version: Variant = source.get("version")
	if typeof(version) not in [TYPE_INT,TYPE_FLOAT] or version!=1:
		return false
	if typeof(source.get("stage"))!=TYPE_STRING or source.stage not in STAGES:
		return false
	if typeof(source.get("flags"))!=TYPE_ARRAY or source.flags.size()>4:
		return false
	for flag: Variant in source.flags:
		if typeof(flag)!=TYPE_STRING: return false
	if (source.stage in ["anchors","finished"])!= (source.flags.size()>0):
		return false
	if source.stage=="finished" and source.flags.size()!=4:
		return false
	if typeof(source.get("reset"))!=TYPE_BOOL or (source.reset and STAGES.find(source.stage)<4):
		return false
	stage = source.stage
	if STAGES.find(stage)>=4:
		wrecked = true
		suspicion += 17
		if source.reset: reset_town()
	for i in source.flags.size():
		var index := -1
		for option in 2:
			if source.flags[i]==data.choices[i].options[option].flag: index = option
		if not choose(i,index): return false
	if stage=="finished":
		stage = "anchors"
		finish()
	lines.clear()
	speaker = ""
	caption = ""
	return true
