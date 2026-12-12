extends RefCounted
## A three-minute jukebox cue. Each eighth note reuses the same plucked PCM voice.
const SCORE := [0,4,7,11,9,7,4,2,0,4,9,12,11,7,4,-99,
	-3,0,4,7,4,0,-1,2,-5,2,4,7,6,2,0,-99]
const BASS := [-12,-15,-17,-19]
var play_time := 0.0
var note := -1
var finished := false

func tick(sound: Node, dt: float, fade := false) -> void:
	if finished: return
	play_time += dt
	var index := int(play_time/0.375)
	if fade or index>=480:
		sound.play("pluck",0.5)
		finished = true
		return
	if index==note: return
	note = index
	var semitone: int = SCORE[note%32]
	if semitone!=-99:
		sound.play("pluck",pow(2.0,(semitone+(3 if note%128>=96 else 0))/12.0))
	if note%4==0:
		sound.play("pluck",pow(2.0,BASS[int(note/8)%4]/12.0))
