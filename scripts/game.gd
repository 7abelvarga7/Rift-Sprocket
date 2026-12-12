extends Node3D
const Art = preload("res://scripts/ink_mesh.gd")
const Ship = preload("res://scripts/ship.gd")
const Gorge = preload("res://scripts/gorge.gd")
const Combat = preload("res://scripts/combat.gd")
const Overlay = preload("res://scripts/hud.gd")
const Parts = preload("res://scripts/parts.gd")
const Yard = preload("res://scripts/yard.gd")
const Walker = preload("res://scripts/walker.gd")
var parts := Parts.new()
var yard: Yard
var walker: Walker
var look := 0
var channel := 0
var focus := ""
var slot := 0
var spin := 0.0
var camera := Camera3D.new()
var env := Environment.new()
var hud := Overlay.new()
var world: Node3D
var ship: Ship
var battle: Combat
var mode := "intro"
var panel := ""
var title := "VERDANT GORGE"
var help_text := ""
var notice := ""
var notice_time := 0.0
var timer := 60.0
var sync_index := 0
var profile := false
var clock := 0.0

func _ready() -> void:
	add_child(camera)
	camera.current = true
	camera.fov = 62
	camera.near = 0.07
	camera.far = 820
	camera.environment = env
	env.background_mode = Environment.BG_COLOR
	env.ssao_enabled = false
	env.sdfgi_enabled = false
	var ink := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	ink.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ink.gdshader")
	mat.render_priority = 4
	ink.material_override = mat
	ink.extra_cull_margin = 16384
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(ink)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.game = self
	apply_sync()
	start_intro()

func apply_sync() -> void:
	var modes := [DisplayServer.VSYNC_ENABLED,DisplayServer.VSYNC_ADAPTIVE,DisplayServer.VSYNC_DISABLED]
	DisplayServer.window_set_vsync_mode(modes[sync_index])

func say(line: String, seconds := 3.5) -> void:
	notice = line
	notice_time = seconds

func reset_world(sky: Color, clouds := true) -> void:
	if world:
		remove_child(world)
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	battle = Combat.new()
	world.add_child(battle)
	ship = Ship.new()
	world.add_child(ship)
	ship.parts = parts
	ship.build(look)
	env.background_color = sky
	if clouds:
		var art := Art.new()
		for i in 24:
			var p := Vector3(241*cos(i*TAU/24),54+31*sin(i*3.8),241*sin(i*TAU/24))
			for j in 4:
				art.ball(p+Vector3(12*j,j%2*4,0),Vector3(16,6+j%3*3,11),Color("fff9e9"),10,6)
		art.make(world)

func start_intro() -> void:
	mode = "intro"
	timer = 60
	reset_world(Color("ffbf93"))
	Gorge.build(world)
	ship.position = Vector3(Gorge.river(106),10,106)
	ship.speed = 14
	help_text = "W S   Thrust    A D   Turn    Space / Ctrl   Altitude    Shift   Boost    LMB   Fire    RMB   Shield    Enter   Skip"
	say("BENNY   /   We have sixty seconds of warranty left.",5)
	fly(0.0)

func home() -> void:
	mode = "home"
	title = "OAKHAVEN"
	reset_world(Color("87e7ff"))
	yard = Yard.new()
	world.add_child(yard)
	yard.build()
	ship.position = Yard.BAY + Vector3.UP*1.33
	walker = Walker.new()
	world.add_child(walker)
	walker.build(look)
	walker.position = Vector3(5,0,17)
	walker.step(0,Vector2.ZERO,false,false,yard,camera)
	help_text = ""
	say("Earlier that summer in Oakhaven…",5)

func key(code: Key) -> float:
	return float(Input.is_physical_key_pressed(code))

func fly(dt: float) -> void:
	var throttle := key(KEY_W)-key(KEY_S)
	var vel := ship.step(dt,throttle,key(KEY_D)-key(KEY_A),key(KEY_SPACE)-key(KEY_CTRL),key(KEY_SHIFT)>0,Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	var next := ship.position + vel*dt
	next.z = clampf(next.z,-325,325)
	next.y = clampf(next.y,2.2,96)
	var center := Gorge.river(next.z)
	if absf(next.x-center)>28 and next.y<53:
		next.x = center+signf(next.x-center)*28
		if ship.damage(8):
			say("OTTO   /   Those cliffs have right of way.")
	next.x = clampf(next.x,-180,180)
	ship.position = next
	var facing := Vector3.FORWARD.rotated(Vector3.UP,ship.heading)
	if mode=="intro":
		timer = maxf(timer-dt,0)
		if battle.targets.is_empty() or battle.targets[0].position.distance_to(next)>85:
			for target in battle.targets:
				target.queue_free()
			battle.targets.clear()
			for i in 3:
				var p := next+facing*(25+i*9)+facing.cross(Vector3.UP)*(i-1)*7
				p.x = clampf(p.x,Gorge.river(p.z)-22,Gorge.river(p.z)+22)
				battle.spawn(p)
		if timer<=0:
			home()
			return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and ship.cooldown<=0:
		var enemy := battle.nearest(next,facing)
		battle.fire(next,enemy.position-next if enemy else facing)
		ship.cooldown = 0.23
	if battle.tick(dt,next,true) and ship.damage(11):
		say("BENNY   /   Right click. The button with the shield.",1.6)
	if ship.hull<=0:
		ship.hull = 100
		ship.energy = 100
		say("OTTO   /   There goes the spare hull.",2.5)
	camera.position = next-facing*11+Vector3.UP*5.1
	camera.look_at(next+facing*4+Vector3.UP*1.3)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mode=="home" and panel=="":
		walker.yaw -= event.relative.x*0.003
		walker.pitch = clampf(walker.pitch+event.relative.y*0.003,-0.5,1.12)
	if event is InputEventKey and event.pressed and not event.echo:
		if panel=="designer" and event.physical_keycode!=KEY_ESCAPE:
			designer_key(event.physical_keycode)
			return
		match event.physical_keycode:
			KEY_E:
				if mode=="home" and panel=="" and focus!="":
					use_spot()
			KEY_F3: profile = not profile
			KEY_ESCAPE: panel = "" if panel!="" else "pause"
			KEY_V:
				if panel=="pause":
					sync_index = (sync_index+1)%3
					apply_sync()
			KEY_Q:
				if panel=="pause":
					get_tree().quit()
			KEY_ENTER:
				if mode=="intro" and panel=="":
					home()

func _physics_process(dt: float) -> void:
	hud.queue_redraw()
	if panel!="":
		return
	clock += dt
	notice_time -= dt
	if mode=="intro":
		fly(dt)
	elif mode=="home":
		yard.tick(dt)
		walker.yaw += (key(KEY_LEFT)-key(KEY_RIGHT))*dt*2.2
		var axis := Vector2(key(KEY_D)-key(KEY_A),key(KEY_S)-key(KEY_W))
		walker.step(dt,axis,key(KEY_SHIFT)>0,key(KEY_SPACE)>0,yard,camera)
		update_hint()

func update_hint() -> void:
	focus = ""
	var closest := 3.1
	for id: String in yard.spots:
		var dist := walker.position.distance_to(yard.spots[id])
		if id=="Garage" and yard.opened: continue
		if dist<closest:
			closest = dist
			focus = id
	help_text = "WASD   Walk     Mouse   Look     Shift   Run     Space   Jump     Esc   Menu"
	if focus!="":
		help_text = "E    /    "+action_name()

func action_name() -> String:
	match focus:
		"Garage": return "Sneak into the garage"
		"TV": return "Switch channel"
		"Wardrobe": return "Change outfit"
		"Shelf": return "Take lift down" if yard.revealed else "Slide tool rack"
		"Reset": return "Use neural reset"
		"Shipyard": return "Design ship"
	return focus

func use_spot() -> void:
	match focus:
		"Garage": yard.opened = true
		"Shelf":
			if yard.revealed:
				walker.position = Vector3(23,-12,-14)
				walker.yaw = 0
			yard.revealed = true
		"Return lift": walker.position = Vector3(23,0,-11)
		"TV":
			channel = (channel+1)%3
			yard.screen.text = ["CHANNEL 81\nLOCAL NEWS","AD   /   RENT A MOON\nTides sold separately","NEWS   /   ALL QUIET\nSuspiciously quiet"][channel]
			say(yard.screen.text.replace("\n","   •   "))
		"Wardrobe":
			look = (look+1)%4
			walker.build(look)
			rebuild_ship()
		"Reset":
			yard.wrecked = false
			say("PLAZA   /   Short-term memory restored to factory settings.")
		"Shipyard": panel = "designer"
		"Drain": say("DRAIN   /   Please stop looking. We pay rent.")
		"Dot": say("DOT   /   Those clouds are on a subscription.")
		"Mayor": say("MAYOR   /   We cut the ribbon. The budget was inside.")
		"Pip": say("PIP   /   The pie is fresh. Time is relative.")
		"Toby": say("TOBY   /   The garage is locked. Morally, at least.")
		"Otto": say("OTTO   /   I retired here because nobody looks twice.")
		"Local": say("LOCAL   /   My virtual lawn is finally paid off.")
		_: say("OAKHAVEN   /   "+focus)

func rebuild_ship() -> void:
	var p := ship.position
	ship.queue_free()
	ship = Ship.new()
	world.add_child(ship)
	ship.parts = parts
	ship.build(look)
	ship.position = p

func designer_key(code: Key) -> void:
	match code:
		KEY_UP, KEY_W: slot = posmod(slot-1,Parts.SLOTS.size())
		KEY_DOWN, KEY_S: slot = (slot+1)%Parts.SLOTS.size()
		KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
			parts.change(slot,-1 if code in [KEY_LEFT,KEY_A] else 1)
			rebuild_ship()
		KEY_ENTER: panel = ""

func _process(dt: float) -> void:
	if panel=="designer":
		spin += dt*0.45
		camera.position = ship.position+Vector3(0,3.1,9.1).rotated(Vector3.UP,spin)
		camera.look_at(ship.position+Vector3.UP*0.53)
		camera.h_offset = -2.6
	else:
		camera.h_offset = 0
	if DisplayServer.get_name()!="headless":
		var capture := panel=="" and mode=="home"
		var wanted := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode!=wanted:
			Input.mouse_mode = wanted
