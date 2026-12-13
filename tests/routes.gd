extends RefCounted
## Held physical inputs exercise walkable connections and usable vehicle routes.
var g: Node
var verify: Callable

func hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	g._unhandled_input(event)

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	g._unhandled_input(event)
	event.pressed = false
	g._unhandled_input(event)

func move(code: Key, frames: int) -> void:
	hold(code,true)
	for i in frames: g._physics_process(1.0/60)
	hold(code,false)

func walk(goals: Array[Vector2]) -> bool:
	for point in goals:
		var reached := false
		for i in 500:
			var walker: Node3D = g.walker
			var direction := point-Vector2(walker.position.x,walker.position.z)
			if direction.length()<0.16:
				reached = true
				break
			walker.yaw = atan2(-direction.x,-direction.y)
			var before := walker.position
			g._physics_process(1.0/60)
			if before.is_equal_approx(walker.position):
				print("Blocked going to ",point," at ",before)
				hold(KEY_W,false)
				return false
		if not reached:
			hold(KEY_W,false)
			return false
	return true

func route(path: Array[Vector2], target: String) -> void:
	hold(KEY_W,true)
	var valid := walk(path)
	hold(KEY_W,false)
	verify.call(valid and g.focus==target,"physical route to "+target+" / focus "+g.focus)

func run(game: Node, check: Callable) -> void:
	g = game
	verify = check
	g.set_physics_process(false)
	g.set_process_unhandled_input(false)
	g.panel = ""
	g.story = g.Episodes.new()
	g.selected = 1
	g.playground.leave()
	# The kitchen is still physically accessible; its breakfast mission is gone.
	hold(KEY_W,true)
	var reached := walk([Vector2(2.5,5),Vector2(2.5,-9.6),Vector2(-0.79,-10.6),Vector2(-2.4,-10.6)])
	hold(KEY_W,false)
	verify.call(reached and g.mode=="home" and not g.playground.active and g.focus!="Breakfast","walk through the house without starting the removed mission")
	route([Vector2(2.5,-9.25),Vector2(2.5,4),Vector2(19,4)],"Garage")
	g.use_spot()
	for i in 50: g._physics_process(1.0/60)
	route([Vector2(19,0.3),Vector2(18,-0.7)],"Shipyard")
	route([Vector2(21,-0.44),Vector2(22.58,-3.1)],"Launch")

	g.playground.enter(1)
	hold(KEY_W,true)
	reached = walk([Vector2(-4,17.8)])
	hold(KEY_W,false)
	press(KEY_E)
	verify.call(reached and g.playground.activity=="van","walk to and board the news van")
	move(KEY_D,21)
	move(KEY_W,104)
	verify.call(g.playground.set_piece.car.position.distance_to(g.playground.Rules.HYDRANT)<5,"drive the news van to broadcast range with held inputs")
	press(KEY_SPACE)
	verify.call(not g.playground.rules.cameras_on and g.playground.stop==1,"broadcast works at the end of the driven route")
	press(KEY_E)
	verify.call(g.walker.visible and g.playground.activity=="walk","leave the driven van on foot")

	g.playground.enter(3)
	hold(KEY_W,true)
	reached = walk([Vector2(0,14)])
	hold(KEY_W,false)
	press(KEY_E)
	move(KEY_W,138)
	verify.call(reached and g.playground.rules.blooming,"walk to the truck and accelerate into the glass without mission prerequisites")
	press(KEY_E)
	verify.call(g.walker.visible and g.playground.stop==3,"leave the truck after breaking the glass")

	g.playground.enter(6)
	move(KEY_W,67)
	hold(KEY_W,true)
	move(KEY_D,23)
	hold(KEY_W,false)
	verify.call(g.playground.road_offset>3 and g.playground.set_piece.car.position.x>0,"drive and steer the highway pickup with held inputs")
	press(KEY_E)
	verify.call(g.walker.visible and g.playground.activity=="walk","highway driving is freely escapable")
	g.playground.leave()
