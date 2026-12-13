extends RefCounted
## Follow the new episode using the same interactions and manual dialogue as play.
const Checkpoint = preload("res://src/missions/sprocket_caper/checkpoint.gd")
var g: Node
var verify: Callable

func check(value: bool, message: String) -> void:
	verify.call(value,"Sprocket Caper / "+message)

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	g._unhandled_input(event)
	event.pressed = false
	g._unhandled_input(event)

func click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	g._unhandled_input(event)
	event.pressed = false
	g._unhandled_input(event)

func world_signs(node: Node) -> Array[Label3D]:
	var signs: Array[Label3D] = []
	if node is Label3D: signs.append(node)
	for child in node.get_children(): signs.append_array(world_signs(child))
	return signs

func finish_dialogue() -> void:
	var count := 0
	while g.story.has_dialogue() and count<100:
		press(KEY_ENTER)
		count += 1
	check(not g.story.has_dialogue(),"the conversation can be finished with explicit presses")

func interact_at(position: Vector3) -> void:
	g.walker.position = position
	g.walker.reset_motion()
	if g.mode=="home": g.update_hint()
	else: g.playground.update_hint()
	press(KEY_E)

func walk_interact(position: Vector3) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.keycode = KEY_W
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	g._unhandled_input(event)
	var reached := false
	for frame in 600:
		var direction := Vector2(position.x-g.walker.position.x,position.z-g.walker.position.z)
		if direction.length()<2:
			reached = true
			break
		g.walker.yaw = atan2(-direction.x,-direction.y)
		g._physics_process(1.0/60)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	g._unhandled_input(event)
	check(reached,"the current objective can be reached on foot: "+g.mission.stage)
	press(KEY_E)

func run(parent_game: Node, assert_ok: Callable) -> void:
	verify = assert_ok
	g = parent_game.get_script().new()
	g.transient = true
	parent_game.get_tree().root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.set_process_unhandled_input(false)
	var mission: RefCounted = g.mission
	check(mission.stage=="ready" and g.mode=="home","a new game offers the first mission at home")
	mission.start_or_resume()
	check(mission.stage=="briefing" and g.story.has_dialogue(),"starting opens the new episode briefing")
	var first_line: String = g.story.caption
	var before: Vector3 = g.walker.position
	g._physics_process(120)
	check(g.story.caption==first_line and mission.stage=="briefing" and g.walker.position.is_equal_approx(before),"waiting two minutes cannot advance dialogue or move the player")
	var signs := world_signs(g.world)
	check(not signs.is_empty() and signs.all(func(signpost: Label3D) -> bool: return not signpost.visible),"conversation staging hides intrusive world signs")
	mission.suspend()
	check(signs.any(func(signpost: Label3D) -> bool: return signpost.visible),"suspending a conversation restores its interaction signs")
	mission.start_or_resume()
	click()
	check(g.story.caption!=first_line and g.story.has_dialogue(),"one click advances one briefing line")
	finish_dialogue()
	check(mission.stage=="van" and g.playground.stop==1,"the accepted briefing starts the Applaudia objective")
	interact_at(g.playground.set_piece.car.position+Vector3.BACK*2)
	check(g.playground.activity=="van","the mission uses the playable news van")
	g.playground.set_piece.car.position = g.playground.Rules.HYDRANT
	press(KEY_SPACE)
	g._physics_process(0.02)
	check(mission.stage=="courier","broadcasting attracts the courier and updates the objective")
	finish_dialogue()
	press(KEY_E)
	walk_interact(mission.COURIER)
	check(mission.stage=="tag_found" and g.story.has_dialogue(),"meeting the courier starts the tracking-tag exchange")
	finish_dialogue()
	check(mission.stage=="truck" and g.playground.stop==3,"the clue sends the player to the beetle truck")
	# Free exploration is an intentional suspension, and resuming restores the task.
	press(KEY_M)
	g.explore_destination(7)
	var suspended_stage: String = mission.stage
	for i in 10: g._physics_process(1)
	check(g.playground.stop==7 and mission.stage==suspended_stage,"free exploration does not move the episode forward")
	g.home()
	mission.start_or_resume()
	finish_dialogue()
	check(mission.stage=="truck" and g.playground.stop==3,"resuming returns to the unfinished truck task")
	interact_at(g.playground.set_piece.car.position+Vector3.BACK*2)
	check(g.playground.activity=="truck","the beetle truck is available in the episode")
	g.playground.set_piece.car.position = Vector3(0,0,-10)
	g.playground.speed = 11
	g._physics_process(0.01)
	check(mission.stage=="parcel" and g.playground.rules.blooming,"breaking the glass exposes the parcel")
	finish_dialogue()
	press(KEY_E)
	walk_interact(mission.PARCEL)
	check(mission.stage=="parcel_found" and g.story.has_dialogue(),"opening the parcel gives the next clear clue")
	finish_dialogue()
	check(mission.stage=="alarm" and g.playground.stop==2,"the trail reaches the silent alarm")
	interact_at(mission.ALARM)
	check(g.playground.activity=="silence","the episode keeps the interactive silence activity")
	g._physics_process(5.5)
	check(mission.stage=="alarm","the alarm does not unlock early")
	g._physics_process(0.6)
	check(mission.stage=="sprocket" and g.playground.rules.reboot,"completing the silence activity opens access to the sprocket")
	finish_dialogue()
	walk_interact(mission.SPROCKET)
	check(mission.stage=="sprocket_found" and g.story.has_dialogue(),"recovering the sprocket starts its dialogue")
	finish_dialogue()
	check(mission.stage=="install" and g.mode=="home","the recovered part returns to the home garage")
	interact_at(mission.INSTALL)
	check(mission.stage=="installing" and g.story.has_dialogue(),"installation is an explicit interaction")
	finish_dialogue()
	check(mission.stage=="flight_ready","installation prepares a playable launch")
	check(world_signs(g.world).any(func(signpost: Label3D) -> bool: return signpost.visible),"finishing a conversation restores signs before walking")
	interact_at(mission.LAUNCH)
	finish_dialogue()
	check(mission.stage=="flight" and g.mode=="flight" and mission.ring_positions.size()==3,"launch starts the three-ring flight test")
	g.ship.position = mission.ring_positions[2]
	mission.tick(0.01)
	check(mission.ring_index==0,"flying to the last ring cannot skip the course")
	for index in 3:
		g.ship.position = mission.ring_positions[index]
		mission.tick(0.01)
	check(mission.stage=="flight_done" and g.story.has_dialogue(),"completing the flight course starts a manual debrief")
	finish_dialogue()
	check(mission.stage=="complete" and g.mode=="home","the full adventure ends back home")
	var finished_stage: String = mission.stage
	g._physics_process(120)
	check(mission.stage==finished_stage and not g.story.has_dialogue(),"completion does not restart the mission automatically")
	save_checks()
	for restored_stage in ["courier","parcel","sprocket","alarm","install","flight"]:
		mission.suspend()
		mission.active = false
		mission.stage = restored_stage
		mission.ring_index = 1 if restored_stage=="flight" else 0
		mission.start_or_resume()
		finish_dialogue()
		check(mission.stage==restored_stage and mission.active,"checkpoint restores an actionable "+restored_stage+" task")
		match restored_stage:
			"courier": check(not g.playground.rules.cameras_on,"resuming the courier preserves the completed broadcast")
			"parcel": check(g.playground.rules.blooming and not g.playground.set_piece.bubble.visible,"resuming the parcel preserves the broken glass")
			"sprocket": check(g.playground.rules.reboot and not g.playground.set_piece.props.laser.visible,"resuming the sprocket preserves the open gate")
			"alarm":
				interact_at(mission.BYPASS)
				check(mission.stage=="sprocket" and g.playground.rules.reboot,"the marked service lever is a working alternative to silence")
				finish_dialogue()
			"flight": check(mission.ring_index==1 and not mission.rings[0].visible and mission.rings[1].visible,"flight resumes from the next unfinished ring")
	mission.suspend()
	mission.stage = "complete"
	mission.ring_index = 3
	mission.start_or_resume()
	check(mission.stage=="briefing" and g.story.has_dialogue(),"the completed episode can be deliberately replayed")
	g.queue_free()
	await parent_game.get_tree().process_frame

func save_checks() -> void:
	for invalid in ["{broken",'{"version":true,"stage":"ready","ring":0}',
		'{"version":1,"stage":"missing","ring":0}',
		'{"version":1,"stage":"flight","ring":1.5}',
		'{"version":1,"stage":"flight","ring":3}',
		'{"version":1,"stage":"complete","ring":0}',
		'{"version":1,"stage":"parcel","ring":1}']:
		check(Checkpoint.decode(invalid).is_empty(),"invalid or inconsistent mission checkpoint is rejected")
	var path := "user://mission_check_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var first := Checkpoint.encode("courier",0)
	var second := Checkpoint.encode("parcel",0)
	check(Checkpoint.write_save(first,path) and Checkpoint.write_save(second,path),"mission checkpoints can be written and replaced")
	check(Checkpoint.read_save(path).get("stage")=="parcel","the most recent valid mission checkpoint loads")
	var broken := FileAccess.open(path,FileAccess.WRITE)
	broken.store_string("interrupted write")
	broken.close()
	var recovered := Checkpoint.read_save(path)
	check(recovered.get("stage")=="courier" and recovered.get("recovered",false),"a damaged mission checkpoint recovers its previous valid backup")
	check(not Checkpoint.write_save(Checkpoint.encode("flight",3),path),"invalid progress cannot replace the recovered mission save")
	for candidate: String in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(candidate): DirAccess.remove_absolute(candidate)
