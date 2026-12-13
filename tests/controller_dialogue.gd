extends RefCounted
## Input edges, modal transitions and explicit conversations are player contracts.
const Controls = preload("res://scripts/controls.gd")
const Story = preload("res://scripts/episodes.gd")
var verify: Callable

func check(value: bool, message: String) -> void:
	verify.call(value,"Controls / dialogue / "+message)

func key(g: Node, code: Key, down := true, echo := false, physical := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	event.echo = echo
	if physical:
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	g._unhandled_input(event)

func tap(g: Node, code: Key) -> void:
	key(g,code)
	key(g,code,false)

func button(g: Node, index: JoyButton, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = index
	event.pressed = down
	g._unhandled_input(event)

func pad(g: Node, index: JoyButton) -> void:
	button(g,index)
	button(g,index,false)

func axis(g: Node, index: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = index
	event.axis_value = value
	g._unhandled_input(event)

func click(g: Node, point := Vector2.ZERO, down := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	g._unhandled_input(event)

func finish_dialogue(g: Node) -> void:
	for i in 100:
		if not g.story.has_dialogue(): break
		tap(g,KEY_ENTER)

func run(parent_game: Node, assert_ok: Callable) -> void:
	verify = assert_ok
	var story := Story.new()
	story.data.events["controls_test"] = [["Otto","First line."],["Toby","Second line."]]
	story.cue("controls_test")
	check(story.speaker=="Otto" and story.caption=="First line.","the first line appears immediately")
	story.tick(3600)
	check(story.speaker=="Otto" and story.lines.size()==1,"waiting never advances or removes a line")
	story.cue("boss")
	check(story.lines.size()==1,"ambient cues cannot flood an open conversation")
	story.advance_dialogue()
	check(story.speaker=="Toby" and story.caption=="Second line.","one advance shows exactly one next line")
	story.advance_dialogue()
	check(not story.has_dialogue() and story.lines.is_empty(),"the final explicit advance closes the conversation")
	check(Controls.stick(0.1,0.1)==Vector2.ZERO,"radial deadzone ignores resting-stick drift")
	check(is_equal_approx(Controls.stick(1,1).length(),1),"diagonal controller movement is normalized")
	check(Controls.button_key(JOY_BUTTON_A)==KEY_SPACE and Controls.button_key(JOY_BUTTON_A,true)==KEY_ENTER,"A has consistent jump and confirm contexts")
	check(Controls.button_key(JOY_BUTTON_X)==KEY_E and Controls.button_key(JOY_BUTTON_B)==KEY_ESCAPE,"X interacts and B returns")
	var g: Node = parent_game.get_script().new()
	g.transient = true
	parent_game.get_tree().root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.set_process_unhandled_input(false)
	g.notice_time = 0
	# A press immediately after a transition must work before the next frame.
	g.home()
	var before: Vector3 = g.walker.position
	key(g,KEY_W,true,false,true)
	g._physics_process(0.1)
	check(not g.walker.position.is_equal_approx(before),"a fresh key after home transition moves on its first frame")
	key(g,KEY_W,false,false,true)
	# Dialogue pauses physics, with facial presentation still alive.
	g.story.speak("Otto","First line.")
	g.story.lines.append(["Toby","Second line."])
	before = g.walker.position
	var gate_before: Vector3 = g.yard.gate.position
	var phase_before: float = g.walker.avatar.phase
	g._physics_process(20)
	check(g.story.caption=="First line." and g.walker.position.is_equal_approx(before) and g.yard.gate.position.is_equal_approx(gate_before),"dialogue freezes gameplay and world timers")
	check(g.walker.avatar.phase>phase_before,"idle and facial presentation animate while reading")
	key(g,KEY_SPACE,true,true)
	check(g.story.caption=="First line.","keyboard repeats never advance dialogue")
	button(g,JOY_BUTTON_A)
	check(g.story.caption=="Second line.","one controller A press advances one line")
	button(g,JOY_BUTTON_A)
	check(g.story.caption=="Second line.","duplicate held A events do not skip lines")
	button(g,JOY_BUTTON_A,false)
	button(g,JOY_BUTTON_A)
	g._physics_process(0.1)
	check(not g.story.has_dialogue() and is_zero_approx(g.walker.velocity_y),"closing dialogue with A does not also jump")
	check(not g.controls.button_down(JOY_BUTTON_A),"dialogue advance remains consumed until release")
	button(g,JOY_BUTTON_A,false)
	button(g,JOY_BUTTON_A)
	g._physics_process(0.05)
	check(g.walker.velocity_y>0,"a later fresh A press jumps normally")
	button(g,JOY_BUTTON_A,false)
	g.walker.position.y = 0
	g.walker.reset_motion()
	g.story.speak("Otto","A click stays a click.")
	click(g)
	check(not g.story.has_dialogue() and g.controls.blocked_mouse.has(MOUSE_BUTTON_LEFT),"the final dialogue click is consumed before gameplay")
	click(g,Vector2.ZERO,false)
	g.focus = "Otto"
	g.use_spot()
	g._physics_process(120)
	check(g.story.speaker=="Otto" and g.story.has_dialogue(),"direct NPC conversations also wait for input")
	finish_dialogue(g)
	# Narrative text owns input even when a choice is already queued behind it.
	g.story.stage = "vault"
	g.focus = "Vault"
	g.use_spot()
	var caption: String = g.story.caption
	tap(g,KEY_1)
	check(g.panel=="choice" and g.story.caption==caption and g.story.choices.is_empty(),"a pending choice cannot skip its manual conversation")
	check(g.hud.menu_action_at(g.hud.choice_rect(0).get_center())=="","choice clicks are disabled while dialogue is visible")
	finish_dialogue(g)
	pad(g,JOY_BUTTON_A)
	check(g.story.choices.size()==1 and g.story.has_dialogue(),"controller confirms a choice and opens its manual response")
	finish_dialogue(g)
	# Settings are real hit targets, reachable with either input device.
	g.force_pause()
	var full_before: bool = g.is_fullscreen()
	var point: Vector2 = g.hud.settings_rect(1).get_center()
	check(g.hud.menu_action_at(point)=="setting:fullscreen","the fullscreen button has a clickable hit target")
	click(g,point)
	click(g,point,false)
	check(g.is_fullscreen()!=full_before and g.panel=="pause","clicking fullscreen toggles it without closing settings")
	var sync_before: int = g.sync_index
	point = g.hud.settings_rect(2).get_center()
	click(g,point)
	click(g,point,false)
	check(g.sync_index==(sync_before+1)%3,"VSync is also a clickable setting")
	g.settings_selected = 0
	button(g,JOY_BUTTON_DPAD_DOWN)
	g._physics_process(0.01)
	check(g.settings_selected==1,"D-pad moves selection immediately")
	g._physics_process(0.1)
	check(g.settings_selected==1,"held menu input has a repeat delay")
	g._physics_process(0.25)
	check(g.settings_selected==2,"held menu input repeats after its delay")
	button(g,JOY_BUTTON_DPAD_DOWN,false)
	g._physics_process(0.01)
	g.settings_selected = 1
	full_before = g.is_fullscreen()
	pad(g,JOY_BUTTON_A)
	check(g.is_fullscreen()!=full_before,"controller A activates fullscreen")
	before = g.walker.position
	axis(g,JOY_AXIS_LEFT_Y,-1)
	g._physics_process(0.2)
	check(g.walker.position.is_equal_approx(before),"menu navigation cannot also move the character")
	pad(g,JOY_BUTTON_B)
	g._physics_process(0.2)
	check(g.walker.position.is_equal_approx(before),"a stick held through pause remains gated until centered")
	axis(g,JOY_AXIS_LEFT_Y,0)
	axis(g,JOY_AXIS_LEFT_Y,-0.8)
	g._physics_process(0.1)
	check(not g.walker.position.is_equal_approx(before),"centering and moving the stick restores analog movement")
	var yaw: float = g.walker.yaw
	axis(g,JOY_AXIS_RIGHT_X,0.8)
	g._physics_process(0.1)
	check(g.walker.yaw<yaw,"the right stick rotates the walking camera")
	g.controller_connection_changed(0,false)
	check(g.controls.move_axis()==Vector2.ZERO and g.controls.look_axis()==Vector2.ZERO,"disconnecting the pad clears held movement and look")
	# Start always pauses; B first resumes, then leaves the activity.
	g.playground.enter(1)
	g.walker.position = g.playground.set_piece.car.position
	pad(g,JOY_BUTTON_X)
	check(g.playground.activity=="van","controller X boards the news van")
	pad(g,JOY_BUTTON_START)
	check(g.panel=="pause" and g.playground.activity=="van","Start pauses a vehicle without leaving it")
	pad(g,JOY_BUTTON_B)
	check(g.panel=="" and g.playground.activity=="van","B resumes the same vehicle activity")
	axis(g,JOY_AXIS_TRIGGER_RIGHT,0.9)
	g._physics_process(0.15)
	check(g.playground.speed>0,"RT supplies analog vehicle acceleration")
	axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	pad(g,JOY_BUTTON_B)
	check(g.playground.activity=="walk" and g.walker.visible,"a later B press leaves the vehicle")
	before = g.walker.position
	key(g,KEY_W,true,false,true)
	g._physics_process(0.05)
	check(not g.walker.position.is_equal_approx(before),"a fresh walking press after exiting a vehicle works immediately")
	key(g,KEY_W,false,false,true)
	# Chalk has a complete analog route without a mouse.
	g.playground.enter(4)
	g.walker.position = g.playground.SPOTS[4].chalk
	pad(g,JOY_BUTTON_X)
	check(g.playground.drawing,"controller X opens the chalk wall")
	var ink_before: PackedByteArray = g.playground.set_piece.ink.get_data()
	axis(g,JOY_AXIS_RIGHT_X,0.8)
	axis(g,JOY_AXIS_TRIGGER_RIGHT,0.9)
	g._physics_process(0.1)
	check(g.playground.set_piece.ink.get_data()!=ink_before,"analog cursor and RT draw visible chalk")
	axis(g,JOY_AXIS_TRIGGER_RIGHT,0)
	axis(g,JOY_AXIS_RIGHT_X,0)
	pad(g,JOY_BUTTON_A)
	check(not g.playground.drawing and g.playground.paintings.has(4),"A finishes and preserves the controller drawing")
	g.playground.leave()
	g.mission.start_or_resume()
	caption = g.story.caption
	pad(g,JOY_BUTTON_Y)
	check(g.panel=="explore" and g.mission.active,"opening destinations only pauses the mission")
	pad(g,JOY_BUTTON_B)
	check(g.panel=="" and g.mission.active and g.story.caption==caption,"canceling destinations returns to the same manual line")
	pad(g,JOY_BUTTON_BACK)
	g.explore_selected = 7
	pad(g,JOY_BUTTON_A)
	check(g.playground.stop==7 and not g.mission.active and g.mission.suspended,"confirming a destination suspends the mission and travels")
	g.queue_free()
