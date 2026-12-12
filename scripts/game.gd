extends Node3D
const Art = preload("res://scripts/ink_mesh.gd")
const Ship = preload("res://scripts/ship.gd")
const Gorge = preload("res://scripts/gorge.gd")
const Combat = preload("res://scripts/combat.gd")
const Overlay = preload("res://scripts/hud.gd")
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
	ship.build()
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
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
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
