extends RefCounted
## Independent places and repeatable activities. There is no mission progression.
const Set = preload("sets.gd")
const Rules = preload("rules.gd")
const Song = preload("song.gd")
const Actor = preload("res://scripts/cast.gd")
const Walker = preload("res://scripts/walker.gd")
const NAMES := ["Oakhaven","Applaudia","Therapia-Prime","Humus-9","The Porch Without Mirrors",
	"Twilight Driveway","Open Road","Oakwood High","Garden Driveway"]
const SPOTS := {
	1:{"van":Vector3(-4,0,15),"part":Vector3(0,0,-17)},
	2:{"silence":Vector3(0,0,-2),"part":Vector3(0,0,-17)},
	3:{"truck":Vector3(0,0,11),"hog":Vector3(-4.7,0,6.29)},
	4:{"chalk":Vector3(-5,0,2.31),"rings":Vector3(4,0,1),"jukebox":Vector3(-10,0,-3)},
	5:{"seat":Vector3(0,0,1.17),"pickup":Vector3(6,0,8),"chalk":Vector3(0,0,-4.8),"jukebox":Vector3(-4.6,0,-5)},
	6:{"pickup":Vector3.ZERO}, 7:{}, 8:{"seat":Vector3(0,0,3)}}
const LABELS := {"van":"Drive the news van","truck":"Drive the beetle truck","pickup":"Drive the pickup",
	"part":"Collect the prototype","silence":"Try the silence challenge","hog":"Feed the moss-hog",
	"chalk":"Draw on the chalk wall","rings":"Play ring toss","jukebox":"Toggle the jukebox","seat":"Sit and watch"}
var g: Node
var active := false
var stop := 0
var set_piece: Set
var activity := ""
var drawing := false
var rules := Rules.new()
var focus := ""
var speed := 0.0
var heading := 0.0
var road_offset := 0.0
var aim := Vector2.ZERO
var projected := Vector2.ZERO
var strain := 0.0
var flight := 0.0
var throw_start := Vector3.ZERO
var throw_end := Vector3.ZERO
var bullseye := false
var last := Vector2(-1,-1)
var paintings: Dictionary = {}
var music := Song.new()
var music_on := false
var digesting := false

func _init(game: Node) -> void:
	g = game

func clear_dialogue() -> void:
	g.story.lines.clear()
	g.story.speaker = ""
	g.story.caption = ""
	g.story.duration = 0

func enter(which: int) -> void:
	if which==0:
		leave()
		return
	if which<1 or which>=NAMES.size(): return
	if active and drawing and is_instance_valid(set_piece): close_chalk()
	stop = which
	active = true
	activity = "walk"
	drawing = false
	focus = ""
	speed = 0
	heading = 0
	road_offset = 0
	aim = Vector2.ZERO
	projected = Vector2.ZERO
	strain = 0
	flight = 0
	music = Song.new()
	music_on = false
	digesting = false
	rules = Rules.new()
	clear_dialogue()
	g.mode = "playground"
	g.panel = ""
	g.notice_time = 0
	g.title = NAMES[stop].to_upper()
	g.camera.fov = 62
	g.reset_world(Color(Set.SKY[stop]),stop<=3 or stop==7)
	g.ship.visible = false
	set_piece = Set.new()
	g.world.add_child(set_piece)
	set_piece.make_set(stop)
	if is_instance_valid(set_piece.fracture): set_piece.fracture.visible = true
	if stop in [4,5] and paintings.has(stop):
		set_piece.ink = paintings[stop].duplicate()
		set_piece.chalk_tex.update(set_piece.ink)
	if stop==3:
		set_piece.props.scanner.visible = false
		set_piece.props.battery.visible = false
	g.walker = Walker.new()
	g.world.add_child(g.walker)
	g.walker.build(g.look)
	g.walker.position = Vector3(0,0,21 if stop<5 else 12)
	g.walker.step(0,Vector2.ZERO,false,false,set_piece,g.camera)
	if stop==6:
		activity = "cruise"
		g.walker.visible = false
		drive_tick(0)
	g.sound.play("rift")
	update_hint()
	g.sync_input_context()

func leave() -> void:
	if drawing: close_chalk()
	active = false
	stop = 0
	activity = ""
	drawing = false
	music_on = false
	clear_dialogue()
	g.home()
	g.sync_input_context()

func reset_location() -> void:
	if not active: return
	if drawing: close_chalk()
	paintings.erase(stop)
	enter(stop)
	g.say("Location reset. All activities are ready again.")
	g.sync_input_context()

func spot_position(id: String) -> Vector3:
	if id in ["van","truck","pickup"] and is_instance_valid(set_piece.car):
		return set_piece.car.position
	return SPOTS[stop].get(id,Vector3.ZERO)

func update_hint() -> void:
	focus = ""
	if not active: return
	if drawing:
		g.help_text = "LS / RS   Cursor     RT   Draw     A   Finish     B   Back" if g.controls.using_controller else "Drag to draw     Enter / Esc   Finish"
		return
	match activity:
		"van": g.help_text = "W S   Drive     A D   Turn     Space   Broadcast / reset     E   Get out"
		"truck": g.help_text = "W S   Drive     A D   Turn     Ram the glass at 6 m/s     E   Get out"
		"pickup","cruise": g.help_text = "W S   Drive     A D   Steer     E   Get out     M   Locations"
		"silence": g.help_text = "Release sticks, triggers and buttons     B   Leave     Start   Pause" if g.controls.using_controller else "Release all controls for six seconds     E / Esc   Leave challenge"
		"rings": g.help_text = "Mouse / WASD   Aim     Shift / RMB   Focus     Space   Throw     E / Esc   Leave"
		"seat": g.help_text = "E / Esc   Stand up     M   Locations"
		_:
			var closest := 3.6
			for id: String in SPOTS[stop]:
				if id=="part" and not set_piece.item.visible: continue
				var distance: float = g.walker.position.distance_to(spot_position(id))
				if distance<closest:
					closest = distance
					focus = id
			g.help_text = "WASD   Walk     Mouse   Look     E   Interact     M   Locations     R   Reset"
			if focus!="": g.help_text = "E   "+LABELS[focus]+"     M   Locations     R   Reset"

func interact() -> void:
	if not active or g.panel!="": return
	if drawing:
		close_chalk()
		return
	if activity!="walk":
		close_activity()
		return
	update_hint()
	match focus:
		"van","truck","pickup":
			activity = "cruise" if stop==6 else focus
			heading = set_piece.car.rotation.y
			speed = 0
			g.walker.reset_motion()
			g.walker.visible = false
		"part":
			set_piece.item.visible = false
			g.sound.play("pop")
			g.say("Prototype collected. R restores this location.")
		"silence":
			rules.reset_silence()
			activity = "silence"
			g.walker.reset_motion()
		"hog":
			digesting = true
			rules.wait = 0
			rules.battery = false
			set_piece.props.battery.visible = false
			set_piece.props.battery.position = Vector3(-4,1.1,4.47)
			g.say("The moss-hog needs twenty seconds. You can keep exploring.",5)
		"chalk":
			drawing = true
			last = Vector2(-1,-1)
			g.walker.reset_motion()
		"rings":
			activity = "rings"
			aim = Vector2.ZERO
			projected = Vector2.ZERO
			strain = 0
			flight = 0
			g.walker.reset_motion()
			g.walker.visible = false
			g.camera.position = Vector3(5.2,3.43,3.3)
			g.camera.look_at(Vector3(6,0.76,-7))
		"jukebox":
			music_on = not music_on
			if music_on: music = Song.new()
			g.say("Jukebox on" if music_on else "Jukebox off")
		"seat":
			activity = "seat"
			g.walker.reset_motion()
			g.walker.visible = false
			if stop==5:
				music_on = true
				if music.finished: music = Song.new()
			seat_camera()
	update_hint()
	g.sync_input_context()

func close_activity() -> void:
	if drawing:
		close_chalk()
		return
	if activity in ["van","truck","pickup","cruise"]:
		var offset := Vector3.RIGHT.rotated(Vector3.UP,set_piece.car.rotation.y)*2.55
		var exit := set_piece.car.position+offset
		if not set_piece.can_step(exit): exit = set_piece.car.position-offset
		g.walker.position = exit
		speed = 0
	activity = "walk"
	flight = 0
	g.walker.visible = true
	g.walker.reset_motion()
	g.walker.step(0,Vector2.ZERO,false,false,set_piece,g.camera)
	update_hint()
	g.sync_input_context()

func key_event(event: InputEvent) -> bool:
	if not active or g.panel!="": return false
	if event is InputEventKey:
		var code: Key = event.physical_keycode
		if code in [KEY_M,KEY_F3]: return false
		if not event.pressed or event.echo: return true
		if code==KEY_ESCAPE:
			if drawing or activity!="walk":
				close_activity()
				return true
			return false
		if code==KEY_R:
			reset_location()
			return true
		if code==KEY_E:
			interact()
			return true
		if drawing:
			if code==KEY_ENTER: close_chalk()
			return true
		if activity=="silence":
			rules.answer(int(code)-KEY_1+1)
			return true
		if code==KEY_SPACE:
			if activity=="van":
				if not rules.cameras_on:
					rules.reset_attention()
					g.say("Broadcast reset. The crowd returns to the street.")
				elif rules.distract_all_npcs(set_piece.car.position):
					g.sound.play("pop")
					g.say("Everyone is watching the hydrant.")
				else: g.say("Park within 5 m of the bare hydrant to broadcast.")
			elif activity=="rings" and flight<=0: throw_ring()
		return true
	if event is InputEventMouseMotion:
		if drawing:
			if g.primary_pressed(): draw_at(event.position)
		elif activity=="rings":
			aim = (aim+event.relative*0.003).limit_length(1.42)
		elif activity=="walk":
			g.walker.yaw -= event.relative.x*0.003
			g.walker.pitch = clampf(g.walker.pitch+event.relative.y*0.003,-0.5,1.04)
	if event is InputEventMouseButton and event.pressed:
		if drawing and event.button_index==MOUSE_BUTTON_LEFT:
			last = Vector2(-1,-1)
			draw_at(event.position)
		elif activity=="silence": rules.answer(0)
	return true

func walk_tick(dt: float) -> void:
	g.walker.yaw += (g.key(KEY_LEFT)-g.key(KEY_RIGHT))*dt*2.1
	var axis := Vector2(g.key(KEY_D)-g.key(KEY_A),g.key(KEY_S)-g.key(KEY_W))
	g.walker.step(dt,axis,g.key(KEY_SHIFT)>0,g.key(KEY_SPACE)>0,set_piece,g.camera)

func vehicle_tick(dt: float) -> void:
	var car := set_piece.car
	speed = move_toward(speed,13*(g.key(KEY_W)-g.key(KEY_S)),dt*10)
	heading += (g.key(KEY_A)-g.key(KEY_D))*dt*1.65
	car.rotation.y = heading
	var facing := Vector3.FORWARD.rotated(Vector3.UP,heading)
	car.position = (car.position+facing*speed*dt).clamp(Vector3(-18,0,-27),Vector3(18,0,27))
	g.camera.position = car.position-facing*9.6+Vector3.UP*5.3
	g.camera.look_at(car.position+facing*2)
	if activity=="truck" and not rules.blooming:
		var offset := car.position-Vector3(0,0,-17)
		var distance := offset.length()-5.5
		if rules.ram(distance,speed,true):
			set_piece.grow_garden()
			g.sound.play("rift")
			g.say("Glass shattered. R restores the dome whenever you want.",4)
		elif distance<2.4:
			car.position = Vector3(0,0,-17)+offset.normalized()*7.91
			speed = 0
			g.say("Build up at least 6 m/s before hitting the glass.")

func drive_tick(dt: float) -> void:
	var car := set_piece.car
	speed = move_toward(speed,(g.key(KEY_W)-g.key(KEY_S))*27,dt*11)
	var steer: float = g.key(KEY_D)-g.key(KEY_A)
	car.position.x = clampf(car.position.x+steer*speed*dt*0.32,-5.44,5.44)
	car.rotation.y = lerp_angle(car.rotation.y,-steer*0.17,1-exp(-5*dt))
	road_offset = fposmod(road_offset+speed*dt,320)
	for i in set_piece.road.instance_count:
		var z := fposmod(road_offset+i*20,320)-270
		set_piece.road.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0,0,z)))
	g.camera.position = Vector3(car.position.x*0.78,3.95,10.8)
	g.camera.look_at(Vector3(car.position.x,1,-5))

func chalk_rect() -> Rect2:
	var center: Vector2 = g.hud.size*0.5
	return Rect2(center-Vector2(640,320),Vector2(1280,640))

func draw_at(point: Vector2) -> void:
	var rect := chalk_rect()
	if not rect.has_point(point):
		last.x = -1
		return
	var pixel := (point-rect.position)/rect.size*Vector2(768,384)
	set_piece.stroke(pixel if last.x<0 else last,pixel,Color("83faff"))
	last = pixel

func close_chalk() -> void:
	paintings[stop] = set_piece.ink.duplicate()
	drawing = false
	last = Vector2(-1,-1)
	update_hint()
	g.sync_input_context()

func throw_ring() -> void:
	bullseye = rules.toss(projected,strain>=0.3)
	throw_start = Vector3(4.31,1.43,0)
	throw_end = set_piece.pins[1]+Vector3(projected.x,0,projected.y)
	flight = 0.72
	g.sound.play("pop")

func ring_tick(dt: float) -> void:
	strain = move_toward(strain,1.0 if g.secondary_pressed() or g.key(KEY_SHIFT)>0 else 0.0,dt*2)
	aim = (aim+Vector2(g.key(KEY_D)-g.key(KEY_A),g.key(KEY_S)-g.key(KEY_W))*dt).limit_length(1.42)
	projected = rules.aim(aim,strain)
	if flight<=0: return
	flight = maxf(flight-dt,0)
	var t := 1-flight/0.72
	set_piece.rings[0].position = throw_start.lerp(throw_end,t)+Vector3.UP*(sin(t*PI)*2.43+0.19)
	if flight<=0:
		g.say("Landed! Throw again whenever you like." if bullseye else "Miss. Relax your aim and try again.",2)
		if bullseye: g.sound.play("pop",1.4)

func seat_camera() -> void:
	if stop==8:
		g.camera.position = Vector3(1.45,1.48,4.61)
		g.camera.look_at(Vector3(0,0.61,2))
	else:
		g.camera.position = Vector3(0,2.24,4.9)
		g.camera.look_at(Vector3(0,1.3,-0.54))

func ambience_tick(dt: float) -> void:
	set_piece.time += dt
	for actor in set_piece.people:
		actor.talking = false
		actor.animate(dt,0)
	match stop:
		1: set_piece.rush(rules,g.camera,dt)
		2: set_piece.wardens_tick(rules,g.walker.position,activity=="silence",dt)
		3:
			set_piece.rain_tick()
			set_piece.props.scanner.visible = digesting and rules.wait>=7
			if digesting:
				rules.digest(dt)
				if rules.battery:
					digesting = false
					set_piece.props.battery.visible = true
					set_piece.props.battery.position = Vector3(-4.4,0.31,7.8)
					g.sound.play("pop")
					g.say("The battery is back. E at the moss-hog starts another round.",4)
		4:
			for i in set_piece.drops.instance_count:
				var p := Vector3(sin(i*3.8)*11,fposmod(i*2.33-set_piece.time*4,7),cos(i*5.44)*8)
				set_piece.drops.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
			set_piece.props.chain.position.y = move_toward(set_piece.props.chain.position.y,0.13,dt)
		5:
			var t := fmod(set_piece.time,45)
			set_piece.comet.visible = t<13
			set_piece.comet.position = Vector3(-23+t*3.9,36-t*0.51,-46)
			set_piece.comet.scale = Vector3.ONE*clampf((13-t)*0.22,0.001,1)
		8:
			for i in set_piece.ants.instance_count:
				var x := fposmod(set_piece.time*0.29+0.29*i,2.01)-0.7
				var height := 0.11+maxf(0,x-0.8)*0.74
				set_piece.ants.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,height,2+0.054*sin(i+set_piece.time))))
			for leg in [0,2]:
				set_piece.cast.Greg.limbs[leg].rotation.x = -0.95
				set_piece.cast.Greg.joints[leg].rotation.x = 1.75
	if is_instance_valid(set_piece.item): set_piece.item.rotation.y += dt*1.35
	if music_on: music.tick(g.sound,dt)

func tick(dt: float) -> void:
	if not active: return
	ambience_tick(dt)
	if not drawing:
		match activity:
			"van","truck","pickup": vehicle_tick(dt)
			"cruise": drive_tick(dt)
			"rings": ring_tick(dt)
			"silence":
				rules.silence(dt,Input.is_anything_pressed() or g.controls.any_input())
				if rules.reboot:
					set_piece.wardens_tick(rules,g.walker.position,false,dt)
					g.sound.play("pop")
					activity = "walk"
					g.say("Six seconds of silence. E here lets you try again.",4)
			"seat": seat_camera()
			_: walk_tick(dt)
	var driving := activity in ["van","truck","pickup","cruise"]
	g.sound.ambient("jet" if driving else "",absf(speed),activity=="walk" and g.walker.moving and not drawing,dt)
	update_hint()

func overlay(h: Control) -> void:
	if not active: return
	var mid := h.size*0.5
	if drawing:
		h.card(chalk_rect().grow(9),h.PAPER)
		h.draw_texture_rect(set_piece.chalk_tex,chalk_rect(),false)
		var hint := "LS / RS   Cursor     RT   Draw     A   Finish     B   Back" if g.controls.using_controller else "Drag to draw     Enter / Esc   Finish"
		h.center(Vector2(mid.x,mid.y+382),hint,27,h.PAPER)
		return
	if activity=="silence":
		h.card(Rect2(mid-Vector2(480,165),Vector2(960,330)),h.INK)
		h.center(mid-Vector2(0,94),"SILENCE CHALLENGE",31,h.SUN)
		h.center(mid-Vector2(0,34),"Release sticks, triggers and buttons for six seconds." if g.controls.using_controller else "Release every key and button for six seconds.",26,h.PAPER)
		h.center(mid+Vector2(0,26),"D-pad Left / Up / Right   Answer     B   Leave     Start   Pause" if g.controls.using_controller else "1 / 2 / 3   Answer the wardens     E / Esc   Leave",24,h.CYAN)
		h.center(mid+Vector2(0,82),"Noise   %d"%rules.wanted,24,h.PAPER)
		h.draw_rect(Rect2(mid.x-410,mid.y+119,820,12),Color("675774"))
		h.draw_rect(Rect2(mid.x-410,mid.y+119,820*clampf(rules.idle_timer/6.0,0,1),12),h.CYAN)
	elif activity=="rings":
		var p: Vector2 = g.camera.unproject_position(set_piece.pins[1]+Vector3(projected.x,1.2,projected.y))
		h.draw_arc(p,17,0,TAU,48,h.SUN,4,true)
		h.center(Vector2(mid.x,94),"Landed  %d     Throws  %d     Focus  %d%%"%[rules.attempts-rules.misses,rules.attempts,strain*100],26,h.PAPER)
	elif activity=="walk":
		for id: String in SPOTS[stop]:
			if id=="part" and not set_piece.item.visible: continue
			h.target(spot_position(id)+Vector3.UP*2.1,h.CYAN,LABELS[id])
	if digesting:
		h.card(Rect2(h.size.x-330,32,298,64),h.INK)
		h.center(Vector2(h.size.x-181,74),"MOSS-HOG   %02d s"%ceili(20-rules.wait),24,h.SUN)
