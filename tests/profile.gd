extends SceneTree
## Run with a real display. A dummy renderer cannot provide frame timings or counts.
const Game = preload("res://scripts/game.gd")
var game: Game
var passed := true

func _initialize() -> void:
	measure.call_deferred()

func measure() -> void:
	if DisplayServer.get_name()=="headless":
		print("GPU profile skipped. A real rendering device is required.")
		quit()
		return
	game = Game.new()
	game.transient = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	print("Device ",RenderingServer.get_video_adapter_name(),"  Window ",DisplayServer.window_get_size())
	game.arrive(1)
	game.story.clear_dialogue()
	await sample("Verdant Gorge")
	game.home()
	await sample("Oakhaven")
	for i in range(1,9):
		game.playground.enter(i)
		if i==1:
			await sample("Applaudia parade")
			game.playground.rules.distract_all_npcs(game.Playground.Rules.HYDRANT)
		await sample(game.Playground.NAMES[i])
	game.mission.stage = "flight"
	game.mission.ring_index = 0
	game.mission.start_or_resume()
	while game.story.has_dialogue(): game.advance_dialogue()
	await sample("The Great Sprocket Caper flight")
	game.queue_free()
	await process_frame
	quit(0 if passed else 1)

func sample(label: String) -> void:
	var peak := 0
	var times: Array[int] = []
	var last := 0
	for i in 156:
		game._physics_process(1.0/60)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=36:
			times.append(now-last)
			peak = maxi(peak,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		last = now
	times.sort()
	var fps := 1000000.0*times.size()/float(times.reduce(func(a: int,b: int) -> int: return a+b,0))
	print("%s  %.2f FPS  %.2f ms p95  %d peak draws" % [label,fps,times[113]/1000.0,peak])
	if peak>=500 or peak<=0 or fps<59.5 or times[113]>18500:
		passed = false
