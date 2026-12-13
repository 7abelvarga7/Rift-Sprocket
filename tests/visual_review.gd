extends SceneTree
## Capture the actual game renderer and cast. Run with a display, never headless.
## godot --path . --resolution 1920x1080 --script tests/visual_review.gd -- /absolute/output
const Game = preload("res://scripts/game.gd")
const Art = preload("res://scripts/ink_mesh.gd")
const Actor = preload("res://scripts/cast.gd")
var game: Game
var output := "user://visual_review"
var failures := 0

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Visual review requires a rendering device and display.")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	game = Game.new()
	game.transient = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.set_process_unhandled_input(false)
	game.hud.hide()
	game.world.hide()
	var stage := Node3D.new()
	root.add_child(stage)
	game.env.background_color = Color("ede9e2")
	var actors: Array[Node3D] = []
	var cast_script: Script = Actor
	if args.size() > 1:
		cast_script = load(args[1])
	var names := ["Alex", "Otto", "Toby", "Maya", "Claire", "Greg"]
	for i in names.size():
		var actor: Node3D = cast_script.new()
		stage.add_child(actor)
		actor.build(names[i])
		actor.position.x = (i - 2.5) * 1.65
		actors.append(actor)
		var label := Label3D.new()
		stage.add_child(label)
		label.position = actor.position + Vector3(0, -0.23, 0)
		label.text = names[i]
		label.font_size = 54
		label.pixel_size = 0.005
		label.modulate = Color("303246")
		label.outline_size = 0
	game.camera.position = Vector3(0, 2.7, 10)
	game.camera.fov = 35
	game.camera.look_at(Vector3(0, 1.0, 0))
	await snap("cast_front")
	for actor in actors:
		actor.rotation.y = 0.58
	await snap("cast_three_quarter")
	for actor in actors:
		actor.rotation.y = PI
	await snap("cast_back")
	stage.queue_free()
	game.world.show()
	game.hud.show()
	game.camera.fov = 62
	game.home()
	await snap("oakhaven")
	game.open_exploration()
	await snap("exploration_menu")
	game.close_exploration()
	game.playground.enter(1)
	await snap("applaudia")
	game.playground.enter(4)
	await snap("porch")
	game.playground.enter(5)
	game.walker.position = game.Playground.SPOTS[5].seat
	game.playground.interact()
	game.playground.tick(0)
	await snap("milk_crates")
	game.playground.enter(6)
	game.playground.tick(0)
	await snap("pickup")
	game.mission.start_or_resume()
	game._physics_process(0.12)
	await snap("mission_briefing")
	# The second line also exercises dialogue wrapping beside Otto's own portrait.
	game.advance_dialogue()
	game._physics_process(0.12)
	await snap("mission_briefing_otto")
	game.force_pause()
	await snap("settings")
	await review_fullscreen()
	game.activate_setting("resume")
	# Isolate the flight checkpoint without advancing the recorded adventure.
	# The transient Game never writes a player checkpoint or display preference.
	game.mission.suspend()
	game.mission.stage = "flight"
	game.mission.ring_index = 0
	game.mission.start_or_resume()
	var advances := 0
	while game.story.has_dialogue() and advances < 30:
		game.advance_dialogue()
		advances += 1
	if game.story.has_dialogue() or not game.mission.flight_active():
		push_error("Visual review did not reach the playable mission flight.")
		failures += 1
	game._physics_process(0)
	await snap("mission_flight")
	game.sound.bed.stop()
	game.sound.bed.stream = null
	for voice in game.sound.voices:
		voice.stop()
		voice.stream = null
	# Dummy audio still releases playback on its mixer thread. Give that thread a
	# cycle after detaching the streams before ending this unusually short run.
	await create_timer(0.15).timeout
	game.queue_free()
	game = null
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	quit(0 if failures == 0 else 1)

func display_state() -> Dictionary:
	var mode := DisplayServer.window_get_mode()
	var window_size := DisplayServer.window_get_size()
	return {"mode":mode,"mode_name":["windowed","minimized","maximized","fullscreen","exclusive_fullscreen"][mode],"size":[window_size.x,window_size.y],"fullscreen":game.is_fullscreen()}

func review_fullscreen() -> void:
	var original := display_state()
	var original_position := DisplayServer.window_get_position()
	game.toggle_fullscreen()
	await settle()
	var toggled := display_state()
	if toggled.fullscreen == original.fullscreen or toggled.mode == original.mode:
		push_error("The rendered DisplayServer did not change fullscreen mode.")
		failures += 1
	await snap("settings_fullscreen")
	game.toggle_fullscreen()
	await settle()
	# Preserve unusual initial states such as a maximized window as well.
	if DisplayServer.window_get_mode() != original.mode:
		DisplayServer.window_set_mode(original.mode)
	if not original.fullscreen:
		DisplayServer.window_set_size(Vector2i(original.size[0],original.size[1]))
		DisplayServer.window_set_position(original_position)
	await settle()
	game.fullscreen = game.is_fullscreen()
	var restored := display_state()
	if restored.mode != original.mode or restored.size != original.size:
		push_error("Visual review failed to restore the original window state.")
		failures += 1
	var report := {"display_server":DisplayServer.get_name(),"original":original,"toggled":toggled,"restored":restored}
	print("Visual review display: ",JSON.stringify(report))
	var file := FileAccess.open(output.path_join("display_review.json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report,"\t")+"\n")

func settle() -> void:
	for frame in 8:
		if is_instance_valid(game): game.hud.queue_redraw()
		await RenderingServer.frame_post_draw

func snap(id: String) -> void:
	await settle()
	var screenshot := root.get_texture().get_image()
	var path := output.path_join(id + ".png")
	var error := screenshot.save_png(path)
	print("Visual review: ", path, "  status=", error, "  draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if error != OK:
		failures += 1
