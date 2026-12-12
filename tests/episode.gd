extends RefCounted
const Episode = preload("res://src/episodes/ep1_cost_of_being_someone/episode.gd")
const Rules = preload("res://src/episodes/ep1_cost_of_being_someone/rules.gd")
const Budget = preload("res://tests/budget.gd")
var assert_ok: Callable

func check(value: bool, description: String) -> void:
	assert_ok.call(value,"Episode 1 / "+description)

func unit() -> void:
	var rules := Rules.new()
	check(not rules.distract_all_npcs(Vector3(21,0,0)),"out of broadcast range")
	check(rules.distract_all_npcs(Rules.HYDRANT),"DistractAllNPCs")
	check(rules.crowd.size()==70 and not rules.cameras_on,"20 guards and 50 drivers")
	check(not rules.distract_all_npcs(Rules.HYDRANT),"one broadcast")
	for i in 3:
		rules.silence(5.99,false)
		rules.answer(i+1)
		check(not rules.reboot and rules.idle_timer==0,"answer resets silence")
	check(rules.wanted==9,"2 + 3 + 4 wanted stars")
	rules.silence(9,true)
	check(not rules.reboot and rules.idle_timer==0,"held input")
	rules.silence(5.99,false)
	check(not rules.reboot,"early silence")
	rules.silence(0.01,false)
	check(rules.reboot,"six seconds of silence")
	rules.digest(19.99)
	check(not rules.battery and not rules.ram(0,30,true),"battery stays protected")
	rules.digest(0.01)
	check(rules.battery and not rules.ram(0,2,true) and not rules.ram(0,20,false),"battery at twenty seconds, truck required")
	check(rules.ram(1,11,true) and rules.blooming and not rules.ram(1,11,true),"single glass break")
	rules.rng.seed = 43
	var offsets := {}
	for i in 10:
		var point := rules.aim(Vector2.ZERO,1)
		offsets[point] = true
		rules.toss(point,true)
	check(offsets.size()==10 and rules.misses==10,"focus variance and misses")
	check(rules.toss(rules.aim(Vector2.ZERO,0),false),"relaxed control")
	rules.cruise(1.1)
	check(rules.hud_alpha>0 and rules.hud_alpha<1,"gradual fade")
	rules.cruise(1.2)
	check(rules.hud_alpha==0 and not rules.receipt_shown,"clean cruise")
	rules.cruise(9)
	check(rules.receipt_shown and rules.receipt_alpha==1,"one receipt")
	rules.cruise(20)
	check(rules.receipt_alpha==0 and rules.hud_alpha==0,"permanent clean HUD")

func press(g: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	g._unhandled_input(event)
	event.pressed = false
	g._unhandled_input(event)

func visit(g: Node, where: Vector3) -> void:
	g.walker.position = where
	if g.mode=="home": g.update_hint()
	press(g,KEY_E)

func sample(ep: Episode) -> void:
	var n := Budget.batches(ep.set_piece)
	print("Stop ",ep.stop," geometry instances: ",n)
	check(n<180,"shared geometry / stop %d"%ep.stop)

func journey(g: Node) -> void:
	var ep: Episode = g.episode
	g.panel = ""
	g.selected = 0
	g.home()
	visit(g,Episode.TABLE+Vector3(0,0,1.8))
	check(ep.stage=="breakfast" and g.mode=="episode","kitchen starts story")
	for i in ep.data.events.breakfast.size():
		press(g,KEY_ENTER)
		g._physics_process(0.01)
	check(ep.stage=="garage" and g.walker.visible,"breakfast to garage")
	visit(g,g.yard.spots.Launch)
	check(ep.stage=="launch" and g.ship.crew.size()==5,"board crew")
	g.ship.position = Episode.MARKS.launch
	ep.tick(0.02)
	check(ep.stage=="van","launch into fracture")
	await g.get_tree().process_frame
	sample(ep)
	visit(g,Episode.MARKS.van)
	press(g,KEY_SPACE)
	check(ep.stage=="broadcast","van range")
	ep.set_piece.car.position = Rules.HYDRANT
	press(g,KEY_SPACE)
	ep.tick(0.01)
	check(ep.stage=="take" and not ep.set_piece.props.recording.visible,"roundabout unlocked")
	ep.set_piece.rush(ep.rules,g.camera,7)
	check(ep.set_piece.positions[0].origin.distance_to(ep.rules.crowd[0])<0.05,"guards converge")
	check(ep.set_piece.positions[69].origin.distance_to(ep.rules.crowd[69])<0.05,"drivers converge")
	visit(g,Episode.MARKS.take)
	check(ep.flags.capacitor and ep.stage=="next","capacitor")
	visit(g,Episode.MARKS.next)
	await g.get_tree().process_frame
	sample(ep)
	g.walker.position = Episode.MARKS.cross
	ep.tick(0.01)
	press(g,KEY_1)
	press(g,KEY_2)
	press(g,KEY_3)
	press(g,KEY_4)
	check(ep.stage=="silence" and ep.rules.wanted==9 and not ep.rules.reboot,"fourth key cannot bypass")
	ep.tick(5.98)
	check(ep.set_piece.props.laser.visible,"barrier held")
	ep.tick(0.03)
	check(ep.stage=="coil" and not ep.set_piece.props.laser.visible,"barrier released")
	visit(g,Episode.MARKS.coil)
	visit(g,Episode.MARKS.next)
	await g.get_tree().process_frame
	sample(ep)
	visit(g,Episode.MARKS.hog)
	ep.tick(19.9)
	check(ep.stage=="digest" and ep.set_piece.tiles.visible,"real wait")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	g._unhandled_input(click)
	check(g.notice==ep.data.warning and not ep.rules.battery,"blast warning")
	ep.tick(0.11)
	visit(g,Episode.MARKS.truck)
	ep.set_piece.car.position = Rules.DOME
	ep.speed = 11
	ep.tick(0.01)
	check(ep.stage=="next" and not ep.set_piece.bubble.visible and not ep.set_piece.tiles.visible and ep.set_piece.flowers.visible,"glass to flowers")
	visit(g,Episode.MARKS.next)
	await g.get_tree().process_frame
	sample(ep)
	visit(g,Episode.MARKS.chalk)
	var color := ep.set_piece.ink.get_pixel(384,192)
	ep.draw_at(ep.chalk_rect().get_center())
	check(ep.drawing and ep.set_piece.ink.get_pixel(384,192)!=color,"chalk input")
	press(g,KEY_ENTER)
	visit(g,Episode.MARKS.rings)
	for i in 10:
		ep.strain = 1
		ep.projected = ep.rules.aim(Vector2.ZERO,1)
		press(g,KEY_SPACE)
		ep.tick(0.73)
	check(ep.stage=="greg","ten throws")
	for i in 76: ep.tick(0.1)
	check(ep.stage=="next" and ep.rules.greg_hits==3,"Greg lands three")
	visit(g,Episode.MARKS.next)
	await g.get_tree().process_frame
	sample(ep)
	visit(g,Episode.MARKS.crate)
	check(ep.stage=="song","milk crate scene")
	for i in ep.data.events.song.size():
		press(g,KEY_ENTER)
		g._physics_process(0.01)
	check(ep.stage=="pickup" and ep.arrived,"unsigned drawing")
	visit(g,Episode.MARKS.pickup)
	await g.get_tree().process_frame
	sample(ep)
	ep.tick(3)
	press(g,KEY_E)
	check(ep.stage=="drive" and ep.rules.hud_alpha==0,"no early exit")
	ep.tick(15)
	press(g,KEY_E)
	check(ep.stage=="credits","credits after free cruise")
	ep.tick(4.1)
	await g.get_tree().process_frame
	check(ep.stage=="school" and ep.set_piece.cast.has("Principal Finkler"),"school")
	ep.tick(13.1)
	await g.get_tree().process_frame
	check(ep.stage=="ants" and ep.set_piece.ants.instance_count==12,"driveway")
	ep.tick(9.1)
	check(g.mode=="home" and g.episode.stage=="","back to hub")
