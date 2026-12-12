extends RefCounted
## Use held physical inputs and fixed steps to verify the connections between interactions.
var g: Node
var verify: Callable

func hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func move(code: Key, frames: int) -> void:
	hold(code,true)
	for i in frames:
		g._physics_process(1.0/60)
	hold(code,false)

func walk(goals: Array[Vector2]) -> bool:
	for point in goals:
		for i in 500:
			var w: Node3D = g.walker
			var dir := point-Vector2(w.position.x,w.position.z)
			if dir.length()<0.16: break
			w.yaw = atan2(-dir.x,-dir.y)
			var p := w.position
			g._physics_process(1.0/60)
			if p.is_equal_approx(w.position):
				print("Blocked going to ",point," at ",p)
				hold(KEY_W,false)
				return false
	return true

func route(path: Array[Vector2], target: String) -> void:
	hold(KEY_W,true)
	var valid := walk(path)
	hold(KEY_W,false)
	verify.call(valid and g.focus==target,"walk to "+target+" focus "+g.focus)

func run(game: Node, check: Callable) -> void:
	g = game
	verify = check
	g.set_physics_process(false)
	g.set_process_unhandled_input(false)
	g.story = g.Episodes.new()
	g.selected = 1
	g.home()
	route([Vector2(2.5,5),Vector2(2.5,-9.6),Vector2(-0.79,-10.6),Vector2(-2.4,-10.6)],"Breakfast")
	g.use_spot()
	g.episode.finish_meal()
	route([Vector2(2.5,-9.25),Vector2(2.5,4),Vector2(19,4)],"Garage")
	g.use_spot()
	for i in 50: g._physics_process(1.0/60)
	route([Vector2(19,0.3),Vector2(18,-0.7)],"Shipyard")
	route([Vector2(21,-0.44),Vector2(22.58,-3.1)],"Launch")
	g.use_spot()
	for i in 140: g._physics_process(1.0/60)
	verify.call(g.ship.position.z>12,"garage lift")
	move(KEY_W,128)
	verify.call(g.episode.stage=="van","fly out of driveway")
	if g.episode.stage!="van": return
	hold(KEY_W,true)
	var reached := walk([Vector2(-4,17.8)])
	hold(KEY_W,false)
	g.episode.interact()
	verify.call(reached and g.episode.stage=="broadcast","board van on foot")
	move(KEY_D,21)
	move(KEY_W,104)
	verify.call(g.episode.set_piece.car.position.distance_to(g.episode.Rules.HYDRANT)<5,"drive van to hydrant")
	g.episode.enter(3)
	g.episode.rules.digest(20)
	g.episode.change("truck")
	hold(KEY_W,true)
	reached = walk([Vector2(0,14)])
	hold(KEY_W,false)
	g.episode.interact()
	move(KEY_W,138)
	verify.call(reached and g.episode.rules.blooming,"accelerate truck to break glass")
	g.episode.enter(6)
	move(KEY_W,67)
	hold(KEY_W,true)
	move(KEY_D,23)
	hold(KEY_W,false)
	verify.call(g.episode.road_offset>3 and g.episode.set_piece.car.position.x>0,"drive pickup and steer")
