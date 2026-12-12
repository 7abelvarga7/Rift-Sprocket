extends SceneTree
const Ship = preload("res://scripts/ship.gd")
const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var s := Ship.new()
	root.add_child(s)
	s.build()
	for i in 120:
		s.step(1.0/60,1,0,0,false,false)
	check(is_equal_approx(s.speed,28),"cruise speed")
	s.step(0.1,1,1,1,true,true)
	check(s.speed>28 and s.heading<0 and s.energy<100,"boost/turn")
	check(not s.damage(20) and s.hull==100,"shield")
	s.step(0.1,0,0,0,false,false)
	check(s.damage(20) and s.hull==80,"hull damage")
	s.free()
	var g := Game.new()
	root.add_child(g)
	check(g.battle.targets.size()==3 and g.ship.crew.size()==3,"cold open cast and encounter")
	g.battle.fire(g.battle.targets[0].position,Vector3.FORWARD,false,3)
	g.battle.tick(0.001,g.ship.position,true)
	check(g.battle.kills==1,"projectile collision")
	g.timer = 0.01
	g.fly(0.02)
	check(g.mode=="home","flashback")
	g.queue_free()
	await process_frame
	print("%d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
