extends RefCounted
## Exercise the location menu and optional activities without story-stage shortcuts.
const Actor = preload("res://scripts/cast.gd")
const Budget = preload("res://tests/budget.gd")
var verify: Callable
var game: Node

func check(ok: bool, description: String) -> void:
	verify.call(ok,"Free exploration / "+description)

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)
	event.pressed = false
	game._unhandled_input(event)

func look(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	game._unhandled_input(event)

func visit(where: Vector3) -> void:
	game.walker.position = where
	press(KEY_E)

func select_place(which: int) -> void:
	if game.panel!="explore": press(KEY_M)
	check(game.panel=="explore","M opens locations from the current place")
	for i in 9:
		if game.explore_selected==which: break
		press(KEY_DOWN)
	check(game.explore_selected==which,"location %d is selectable with the keyboard"%which)
	press(KEY_ENTER)

func run(g: Node, assert_ok: Callable) -> void:
	game = g
	verify = assert_ok
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	game.panel = ""
	game.selected = 0
	game.home()
	var controller: RefCounted = game.playground.get_script().new(game)
	game.playground = controller
	check(not controller.active and controller.stop==0,"a new controller has no pending story or checkpoint destination")
	check(not game.yard.spots.has("Breakfast"),"the kitchen has no mission-start interaction")
	game.walker.position = Vector3(-5,0,-10.6)
	game.update_hint()
	press(KEY_E)
	check(game.mode=="home" and not controller.active and game.focus!="Breakfast","the former breakfast position cannot start or resume a mission")
	var mission_dialogue := false
	for key: String in game.story.data.events:
		mission_dialogue = mission_dialogue or key.begins_with("ep1_")
	check(not mission_dialogue,"removed mission dialogue is not registered on the campaign")
	check(controller.NAMES.size()==9,"home and all eight retained locations are available")
	unit_rules(controller)
	# Visit in a deliberately non-narrative order through real menu input.
	for where in [8,3,6,1,7,4,2,5]:
		select_place(where)
		await game.get_tree().process_frame
		check(controller.active and controller.stop==where and game.mode=="playground" and game.panel=="","free travel reaches location %d without prerequisites"%where)
		sample(controller)
		var activity: String = controller.activity
		for i in 35: game._physics_process(1)
		check(controller.stop==where and controller.activity==activity and game.mode=="playground","waiting in location %d never starts a cutscene or changes location"%where)
		press(KEY_M)
		var before: Vector3 = game.walker.position
		game._physics_process(8)
		check(game.panel=="explore" and controller.stop==where and game.walker.position.is_equal_approx(before),"location menu freezes current exploration %d"%where)
		press(KEY_M)
		check(game.panel=="" and controller.activity==activity and controller.stop==where,"closing the menu restores the current place and activity %d"%where)
	select_place(0)
	check(game.mode=="home" and not controller.active and game.walker.visible,"home is directly reachable from the location menu")
	await activities(controller)
	select_place(0)
	check(game.mode=="home" and game.walker.visible and not controller.active,"all activities can return safely to the hub")

func unit_rules(controller: RefCounted) -> void:
	var rules: RefCounted = controller.Rules.new()
	check(not rules.distract_all_npcs(Vector3(21,0,0)),"broadcast cannot reach a distant hydrant")
	check(rules.distract_all_npcs(rules.HYDRANT),"broadcast reaches the crowd at the hydrant")
	check(rules.crowd.size()==70 and not rules.cameras_on,"twenty guards and fifty drivers share the distraction")
	check(not rules.distract_all_npcs(rules.HYDRANT),"a crowd does not duplicate while already distracted")
	rules.silence(5.9,false)
	rules.answer(0)
	check(not rules.reboot and is_zero_approx(rules.idle_timer),"input restarts the optional silence timer")
	rules.silence(9,true)
	check(not rules.reboot,"held input does not count as silence")
	rules.silence(5.99,false)
	check(not rules.reboot,"silence does not finish early")
	rules.silence(0.02,false)
	check(rules.reboot,"six seconds of stillness completes the local challenge")
	rules.rng.seed = 43
	var offsets := {}
	for i in 10:
		var point: Vector2 = rules.aim(Vector2.ZERO,1)
		offsets[point] = true
		rules.toss(point,true)
	check(offsets.size()==10 and rules.misses==10,"focused ring throws retain their intentional variation")
	check(rules.toss(rules.aim(Vector2.ZERO,0),false),"a relaxed centered throw still succeeds")

func activities(controller: RefCounted) -> void:
	select_place(1)
	await game.get_tree().process_frame
	visit(controller.set_piece.car.position+Vector3.BACK*2)
	check(controller.activity=="van" and not game.walker.visible,"E boards the van without a mission")
	press(KEY_SPACE)
	check(controller.rules.cameras_on,"broadcast range is enforced")
	controller.set_piece.car.position = controller.Rules.HYDRANT
	press(KEY_SPACE)
	game._physics_process(0.01)
	check(not controller.rules.cameras_on and not controller.set_piece.props.recording.visible and controller.activity=="van" and controller.stop==1,"broadcast changes the local crowd and leaves the player in control")
	controller.set_piece.rush(controller.rules,game.camera,7)
	check(controller.set_piece.positions[0].origin.distance_to(controller.rules.crowd[0])<0.05 and controller.set_piece.positions[69].origin.distance_to(controller.rules.crowd[69])<0.05,"both guards and drivers converge on the broadcast")
	press(KEY_SPACE)
	check(controller.rules.cameras_on,"broadcast can reset the local crowd")
	press(KEY_SPACE)
	check(not controller.rules.cameras_on,"broadcast can be repeated immediately")
	game.walker.velocity_y = 5
	press(KEY_E)
	check(controller.activity=="walk" and game.walker.visible and is_zero_approx(game.walker.velocity_y),"leaving the van restores grounded walking")
	press(KEY_R)
	await game.get_tree().process_frame
	check(controller.stop==1 and controller.activity=="walk" and controller.rules.cameras_on,"R resets the same location for another attempt")

	select_place(2)
	visit(Vector3(0,0,-2))
	check(controller.activity=="silence","the silence challenge starts only when chosen")
	game._physics_process(5.9)
	press(KEY_4)
	game._physics_process(5.9)
	check(not controller.rules.reboot and controller.set_piece.props.laser.visible,"keyboard input restarts silence without unlocking early")
	var diagnostics: bool = game.profile
	press(KEY_F3)
	check(game.profile!=diagnostics and is_zero_approx(controller.rules.idle_timer),"diagnostics remain available and count as silence input")
	press(KEY_F3)
	press(KEY_M)
	game._physics_process(7)
	check(not controller.rules.reboot,"an open menu cannot finish the silence challenge")
	press(KEY_M)
	game._physics_process(6.01)
	check(controller.rules.reboot and not controller.set_piece.props.laser.visible and controller.activity=="walk" and controller.stop==2,"silence releases the barrier without travel or a cutscene")
	visit(Vector3(0,0,-2))
	check(controller.activity=="silence" and not controller.rules.reboot,"the silence challenge is repeatable")
	press(KEY_ESCAPE)
	check(controller.activity=="walk" and game.panel=="","Escape leaves the optional silence challenge")

	select_place(3)
	visit(controller.set_piece.car.position+Vector3.BACK*2)
	check(controller.activity=="truck","the truck is immediately available without the former timed mission gate")
	controller.set_piece.car.position = Vector3(0,0,-10)
	controller.speed = 11
	game._physics_process(0.01)
	check(controller.rules.blooming and not controller.set_piece.bubble.visible and not controller.set_piece.tiles.visible and controller.set_piece.flowers.visible,"a fast truck strike breaks the glass and grows flowers")
	check(controller.activity=="truck" and controller.stop==3,"breaking the glass keeps free driving active")
	press(KEY_ESCAPE)
	check(controller.activity=="walk" and game.walker.visible,"Escape leaves the truck")
	press(KEY_R)
	await game.get_tree().process_frame
	check(controller.stop==3 and controller.set_piece.bubble.visible and not controller.rules.blooming,"reset restores glass for another run")

	select_place(4)
	visit(Vector3(-5,0,2.31))
	check(controller.drawing,"the chalk wall is available without story prerequisites")
	var pixel: Color = controller.set_piece.ink.get_pixel(384,192)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = controller.chalk_rect().get_center()
	game._unhandled_input(mouse)
	mouse.pressed = false
	game._unhandled_input(mouse)
	check(controller.set_piece.ink.get_pixel(384,192)!=pixel,"chalk input draws onto the retained wall")
	press(KEY_ENTER)
	check(not controller.drawing and controller.activity=="walk" and controller.stop==4,"closing chalk returns immediately to free walking")
	visit(Vector3(-5,0,2.31))
	check(controller.drawing and controller.set_piece.ink.get_pixel(384,192)!=pixel,"opening the wall again preserves the local drawing")
	select_place(7)
	await game.get_tree().process_frame
	check(controller.stop==7 and not controller.drawing,"changing destinations can close an active chalk session")
	select_place(4)
	await game.get_tree().process_frame
	check(controller.set_piece.ink.get_pixel(384,192)!=pixel,"traveling away with the chalk wall open preserves the drawing on return")
	visit(Vector3(-5,0,2.31))
	press(KEY_ESCAPE)
	check(not controller.drawing and game.panel=="","Escape closes chalk before opening pause")
	visit(Vector3(4,0,1))
	check(controller.activity=="rings","ring toss remains independently available")
	look(Vector2(200,200))
	game._physics_process(0.01)
	for i in 11:
		press(KEY_SPACE)
		game._physics_process(0.75)
	check(controller.rules.misses>=10 and controller.activity=="rings" and controller.stop==4,"ten missed throws do not force a demonstration or next location")
	press(KEY_E)
	check(controller.activity=="walk" and game.walker.visible,"E leaves ring toss immediately")
	press(KEY_R)
	await game.get_tree().process_frame
	visit(Vector3(4,0,1))
	press(KEY_SPACE)
	game._physics_process(0.75)
	check(controller.rules.attempts==1 and controller.rules.misses==0 and controller.activity=="rings","a reset allows a successful centered throw without ending the activity")
	press(KEY_ESCAPE)
	check(controller.activity=="walk" and game.panel=="","Escape leaves ring toss without a mission transition")
	visit(Vector3(-5,0,2.31))
	controller.draw_at(controller.chalk_rect().get_center())
	check(controller.drawing and controller.set_piece.ink.get_pixel(384,192)!=pixel,"the chalk reset test starts with an active edited wall")
	press(KEY_R)
	await game.get_tree().process_frame
	check(not controller.drawing and controller.stop==4 and controller.set_piece.ink.get_pixel(384,192)==pixel,"R discards the active drawing and restores the default wall")

	select_place(5)
	visit(Vector3(0,0,1.17))
	check(controller.activity=="seat","the milk-crate scene is an optional seating activity")
	for i in 40: game._physics_process(1)
	check(controller.stop==5 and controller.activity=="seat","sitting never advances into the removed song or pickup sequence")
	var toby: Actor = controller.set_piece.cast.Toby
	check(toby.seated and is_equal_approx(toby.limbs[0].global_position.y,0.70) and is_equal_approx(toby.joints[0].rotation.x,PI/2),"family hips remain on the milk crates with bent knees")
	press(KEY_E)
	check(controller.activity=="walk" and game.walker.visible,"E leaves the seating activity")
	visit(controller.set_piece.car.position+Vector3.BACK*2)
	check(controller.activity=="pickup" and controller.stop==5,"the driveway pickup can be used locally")
	press(KEY_ESCAPE)
	check(controller.activity=="walk" and game.walker.visible,"the local pickup can be exited immediately")

	select_place(6)
	await game.get_tree().process_frame
	check(controller.activity=="cruise","the highway remains directly playable")
	press(KEY_E)
	check(controller.activity=="walk" and game.walker.visible and controller.stop==6,"the cruise can be exited immediately without waiting for a receipt")
	visit(controller.set_piece.car.position+Vector3.BACK*2)
	check(controller.activity=="cruise","the highway pickup can be boarded again")
	for i in 40: game._physics_process(1)
	check(controller.stop==6 and controller.activity=="cruise","long cruising does not roll credits or start another scene")
	press(KEY_ESCAPE)
	check(controller.activity=="walk" and game.panel=="","Escape leaves highway driving before pause")
	select_place(8)
	visit(Vector3(0,0,3))
	check(controller.activity=="seat","the ant-view seating activity remains available")
	press(KEY_E)
	check(controller.activity=="walk" and controller.stop==8,"the ant view can be left freely")

func sample(controller: RefCounted) -> void:
	var count := Budget.batches(controller.set_piece)
	print("Location ",controller.stop," geometry instances: ",count)
	check(count<180,"bounded scene geometry at location %d"%controller.stop)
	if controller.stop==1:
		var crowd_mesh: Mesh = controller.set_piece.crowd.mesh
		var indices: PackedInt32Array = crowd_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		check(crowd_mesh.get_surface_count()==1 and indices.size()<1600*3,"detailed crowds retain one bounded shared mesh")
	if controller.stop==6:
		var cabin_top := -INF
		for passenger in controller.set_piece.car.get_children():
			if passenger is Actor:
				for i in 8:
					passenger.animate(0.1,0)
					cabin_top = maxf(cabin_top,highest_vertex(passenger,controller.set_piece.car))
		check(cabin_top<2.45,"animated pickup passengers remain below the roof")

func highest_vertex(node: Node3D, relative_to: Node3D) -> float:
	var highest := -INF
	if node is MeshInstance3D:
		var transform := relative_to.global_transform.affine_inverse()*node.global_transform
		for surface in node.mesh.get_surface_count():
			for point: Vector3 in node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				highest = maxf(highest,(transform*point).y)
	for child in node.get_children():
		if child is Node3D:
			highest = maxf(highest,highest_vertex(child,relative_to))
	return highest
