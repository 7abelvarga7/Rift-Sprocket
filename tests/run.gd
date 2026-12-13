extends SceneTree
const Budget = preload("res://tests/budget.gd")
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
	g.transient = true
	root.add_child(g)
	check(g.mode=="home" and not g.playground.active,"start at home with exploration available")
	g.arrive(1)
	check(g.battle.targets.size()==3 and g.ship.crew.size()==3,"optional canyon cast and encounter")
	g.battle.fire(g.battle.targets[0].position,Vector3.FORWARD,false,3)
	g.battle.tick(0.001,g.ship.position,true)
	check(g.battle.kills==1,"projectile collision")
	g.home()
	check(not g.yard.can_step(Vector3(19,0,2)),"door collision")
	g.walker.position = Vector3(19,0,3)
	g.update_hint()
	g.use_spot()
	g.yard.tick(1)
	check(g.yard.opened and g.yard.can_step(Vector3(19,0,2)),"garage opens")
	g.walker.position = Vector3(8,0,-0.6)
	for i in 106:
		g.walker.step(1.0/60,Vector2.UP,false,false,g.yard,g.camera)
	check(is_equal_approx(g.walker.position.y,4),"stairs to the upstairs landing")
	g.walker.position = Vector3(18,0,-0.7)
	g.update_hint()
	g.use_spot()
	check(g.panel=="designer","yard terminal")
	for i in 9:
		g.slot = i
		g.designer_key(KEY_RIGHT)
	check(g.ship.top_speed>28 and g.ship.turn_rate>1.65 and g.parts.reach()==18,"all parts and handling")
	g.designer_key(KEY_ENTER)
	var batches := Budget.batches(g.world)
	print("Oakhaven geometry instances: ",batches)
	check(batches<220,"bounded Oakhaven geometry")
	check(ProjectSettings.get_setting("display/window/vsync/vsync_mode")==DisplayServer.VSYNC_ENABLED,"VSync default")
	g.yard.wrecked = true
	g.focus = "Reset"
	g.use_spot()
	check(not g.yard.wrecked,"town reset")
	for i in range(1,5):
		g.travel(i)
		check(g.mode=="transit" and g.planet.gates.size()==7,"highway")
		g.transit(6)
		g.mission_tick(1.7)
		check(g.mode=="flight" and g.planet.id==i and g.ship.position.y==7,"descent to %d"%i)
		check(g.planet.pickups.size()==5 and g.battle.targets.size()==3,"cargo and patrols")
		await process_frame
	g.travel(0)
	g.transit(6)
	check(g.mode=="home" and g.yard.opened,"return to Earth")
	check(g.story.choose(0,0) and not g.story.choose(0,1),"one choice per episode")
	check(g.story.choices==["free"] and g.story.speaker=="Toby","reactive line and flag")
	check(g.sound.library.size()==10 and g.sound.library["rift"].data.size()>20000,"PCM effects")
	g.story = Game.Episodes.new()
	g.setup_campaign()
	g.focus = "Garage"
	g.use_spot()
	g.focus = "Tarp"
	g.use_spot()
	check(g.benny.mood=="scanning","scan")
	g.use_spot()
	check(g.benny.mood=="rogue","wifi")
	g.walker.position = Game.Yard.PLAZA
	g.arena(0.1)
	g.battle.fire(g.battle.targets[0].position,Vector3.FORWARD,false,30)
	g.arena(0.01)
	check(g.story.wrecked and g.story.stage=="patch","goo defeated")
	g.use_spot()
	g.focus = "Shelf"
	g.use_spot()
	g.use_spot()
	check(g.walker.position.y==-12,"vault lift")
	g.focus = "Vault"
	g.use_spot()
	check(g.panel=="choice","ledger")
	g.commit_branch(0)
	var saved := Game.Save.encode(g.story,g.parts,2,13,1)
	var restored := Game.Save.decode(saved)
	check(restored.story.choices==["free"] and restored.parts.items==g.parts.items and restored.story.wrecked,"save round trip")
	check(Game.Save.decode(saved.replace("free","bad")).is_empty(),"reject unknown flag")
	check(g.story.reset_town() and not g.story.reset_town(),"reset once")
	var endings := {}
	for route in 16:
		var story := Game.Episodes.new()
		story.stage = "anchors"
		story.suspicion += 17
		for i in 4:
			story.choose(i,(route>>i)&1)
		story.finish()
		endings[story.ending] = true
	check(endings.size()==3,"three reachable endings")
	var playground := preload("res://tests/playground.gd").new()
	await playground.run(g,check)
	var routes := preload("res://tests/routes.gd").new()
	routes.run(g,check)
	var core := preload("res://tests/core_regressions.gd").new()
	core.run(g,check)
	var characters := preload("res://tests/characters.gd").new()
	characters.run(root,check)
	var mission := preload("res://tests/mission.gd").new()
	await mission.run(g,check)
	var controls := preload("res://tests/controller_dialogue.gd").new()
	await controls.run(g,check)
	g.queue_free()
	await process_frame
	print("%d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
