extends RefCounted
const Set = preload("sets.gd")
const Rules = preload("rules.gd")
const Worlds = preload("res://scripts/worlds.gd")
const Actor = preload("res://scripts/cast.gd")
const Walker = preload("res://scripts/walker.gd")
const Yard = preload("res://scripts/yard.gd")
const FILE := "user://cost_of_being_someone.save"
const TABLE := Vector3(-5,0,-10.61)
const MARKS := {"van":Vector3(-4,0,15),"broadcast":Rules.HYDRANT,"take":Vector3(0,0,-17),
	"cross":Vector3(0,0,-2),"coil":Vector3(0,0,-17),"hog":Vector3(-4.7,0,6.29),
	"truck":Vector3(0,0,11),"ram":Rules.DOME,"chalk":Vector3(-5,0,2.31),
	"rings":Vector3(4,0,1),"crate":Vector3(0,0,1.17),"pickup":Vector3(6,0,8),
	"next":Vector3(8,0,-21),"launch":Vector3(19,8,52)}
var g: Node
var data: Dictionary
var set_piece: Set
var rules := Rules.new()
var stage := ""
var stop := 0
var age := 0.0
var speed := 0.0
var heading := 0.0
var aim := Vector2.ZERO
var projected := Vector2.ZERO
var strain := 0.0
var flight := 0.0
var start := Vector3.ZERO
var end := Vector3.ZERO
var bullseye := false
var drawing := false
var last := Vector2(-1,-1)
var marker := Vector3.ZERO
var action := ""
var resume_at := 0
var rain := 0.0
var road_offset := 0.0
var music := preload("song.gd").new()
var passage: Node3D
var flags := {"capacitor":false,"coil":false}
var artwork: Image
var arrived := false

func _init(game: Node) -> void:
	g = game
	data = JSON.parse_string(FileAccess.get_file_as_string("res://src/episodes/ep1_cost_of_being_someone/story.json"))
	for id: String in data.events:
		g.story.data.events["ep1_"+id] = data.events[id]
	if not g.transient and FileAccess.file_exists(FILE):
		resume_at = clampi(FileAccess.get_file_as_string(FILE).to_int(),0,6)

func record(which: int) -> void:
	resume_at = which
	if g.transient: return
	var f := FileAccess.open(FILE,FileAccess.WRITE)
	if f: f.store_string(str(which))
	else: g.say("Could not store episode checkpoint")

func dialogue(id: String) -> void:
	g.story.cue("ep1_"+id,true)
	g.sound.play("chirp")

func change(next: String, speak := true) -> void:
	stage = next
	age = 0
	action = ""
	g.help_text = ""
	if speak and data.events.has(next): dialogue(next)

func breakfast() -> void:
	if stage!="": return
	if resume_at>0:
		enter(resume_at)
		return
	g.panel = ""
	g.notice_time = 0
	g.mode = "episode"
	g.title = "THE PERMANENT LEDGER"
	var family := {"Toby":Vector3(-5.1,0,-12.33),"Maya":Vector3(-6.5,0,-12.38),
		"Claire":Vector3(-3.6,0,-12.34),"Greg":Vector3(-7.54,0,-10.5),"Otto":Vector3(-2.5,0,-10.5)}
	for actor in g.yard.people:
		if family.has(actor.who):
			actor.position = family[actor.who]
			actor.rotation.y = atan2(TABLE.x-actor.position.x,TABLE.z-actor.position.z)
			g.yard.spots[actor.who] = actor.position
			if actor.who=="Toby":
				var band := Set.Art.new()
				band.box(Vector3.ZERO,Vector3(0.18,0.13,0.21),Set.PINK)
				props_band = band.make(actor.limbs[1],Vector3(-0.07,-0.4,0))
	g.walker.visible = false
	g.camera.fov = 76
	g.camera.position = Vector3(-5,2.5,-7.74)
	g.camera.look_at(Vector3(-5,1.43,-11.62))
	change("breakfast")

var props_band: Node3D

func finish_meal() -> void:
	g.camera.fov = 62
	g.mode = "home"
	g.title = "OAKHAVEN"
	g.walker.visible = true
	g.walker.position = Vector3(-1,0,-9.28)
	g.walker.yaw = PI
	g.walker.pitch = 0.24
	change("garage")
	g.say("E   Shipyard to customize   /   E   Launch to board",5)

func board_ship() -> void:
	g.checkpoint()
	g.mode = "episode"
	g.panel = ""
	g.walker.visible = false
	g.yard.opened = true
	g.yard.gate.visible = false
	g.ship.position = Yard.BAY+Vector3.UP*1.33
	g.ship.heading = PI
	g.ship.rotation.y = PI
	g.ship.speed = 0
	for a in g.ship.crew:
		a.visible = a.who!="Benny"
	for i in 2:
		var a := Actor.new()
		g.ship.add_child(a)
		a.build(["Maya","Toby"][i])
		a.position = Vector3(0.64 if i==0 else 0.09,0.48,0.57 if i==0 else 0.79)
		a.scale *= 0.56
		g.ship.crew.append(a)
	var r := Worlds.new()
	g.world.add_child(r)
	passage = r.rift(MARKS.launch,3.6)
	g.title = "GARAGE LAUNCH"
	change("launch")
	launch_tick(0)

func launch_tick(dt: float) -> void:
	if g.ship.position.distance_to(MARKS.launch)<8.3:
		enter(1)
		return
	if age<2.25 and g.key(KEY_W)==0:
		var t := smoothstep(0.0,2.25,age)
		g.ship.position = (Yard.BAY+Vector3.UP*1.33).lerp(Vector3(19,3,12.9),t)
		g.ship.position.y += sin(t*PI)*0.72
		g.camera.position = Vector3(23,3.68,10.3).lerp(Vector3(24.3,5.73,19.1),t)
		g.camera.look_at(g.ship.position+Vector3.UP*0.66)
		g.help_text = "Shipyard lift    /    W   Take control"
		return
	age = maxf(age,2.25)
	var velocity: Vector3 = g.ship.step(dt,g.key(KEY_W)-g.key(KEY_S),g.key(KEY_D)-g.key(KEY_A),g.key(KEY_SPACE)-g.key(KEY_CTRL),g.key(KEY_SHIFT)>0,false)
	g.ship.position = (g.ship.position+velocity*dt).clamp(Vector3(-4,2.4,12.9),Vector3(42,18,63))
	var facing: Vector3 = Vector3.FORWARD.rotated(Vector3.UP,g.ship.heading)
	g.camera.position = g.ship.position-facing*10+Vector3.UP*4.57
	g.camera.position.z = maxf(2.8,g.camera.position.z)
	g.camera.position.y -= 0.84
	g.camera.look_at(g.ship.position+facing*4+Vector3.UP)
	passage.rotation.z += dt*0.18
	g.help_text = "W   Thrust     A D   Turn     Space / Ctrl   Altitude     Shift   Boost"
	if g.ship.position.distance_to(MARKS.launch)<8.3: enter(1)

func enter(which: int) -> void:
	g.mode = "episode"
	g.panel = ""
	stop = which
	speed = 0
	heading = 0
	g.notice_time = 0
	g.title = data.titles[stop].to_upper()
	g.reset_world(Color(Set.SKY[stop]),stop<=3 or stop==7)
	g.ship.visible = false
	g.sound.play("rift")
	set_piece = Set.new()
	g.world.add_child(set_piece)
	set_piece.make_set(stop)
	g.walker = Walker.new()
	g.world.add_child(g.walker)
	g.walker.build(g.look)
	g.walker.position = Vector3(0,0,21 if which<5 else 12)
	g.walker.step(0,Vector2.ZERO,false,false,set_piece,g.camera)
	if which<=6: record(which)
	flags.capacitor = which>=2
	flags.coil = which>=3
	change(["","van","cross","hog","chalk","crate","drive","school","ants"][stop])
	if which==5 and artwork:
		set_piece.ink = artwork
		set_piece.chalk_tex.update(artwork)
	if which==6:
		g.walker.visible = false
		drive_tick(0)
	if which>=7:
		g.walker.visible = false
		stinger(0)

func waypoint() -> Vector3:
	if stage=="garage": return g.yard.spots.Launch if g.yard.opened else Yard.DOOR
	return MARKS.get(stage,Vector3.ZERO)

func near_goal() -> bool:
	return g.walker.position.distance_to(waypoint())<3.6

func key_event(event: InputEvent) -> bool:
	if stage=="" or stage=="garage" or g.panel!="": return false
	if event is InputEventMouseMotion:
		if drawing:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): draw_at(event.position)
		elif stage=="toss":
			aim = (aim+event.relative*0.003).limit_length(1.4)
		elif stage in ["van","take","cross","coil","hog","digest","truck","chalk","rings","crate","pickup","next"]:
			g.walker.yaw -= event.relative.x*0.003
			g.walker.pitch = clampf(g.walker.pitch+event.relative.y*0.003,-0.5,1.04)
	if event is InputEventMouseButton and event.pressed:
		if drawing and event.button_index==MOUSE_BUTTON_LEFT:
			last = Vector2(-1,-1)
			draw_at(event.position)
		elif stage=="digest" and event.button_index==MOUSE_BUTTON_LEFT:
			g.say(data.warning,2.2)
		elif stage=="silence": rules.answer(0)
	if not event is InputEventKey: return true
	var code: Key = event.physical_keycode
	if not event.pressed:
		return true
	if event.echo: return true
	if stage=="silence":
		var slot := int(code)-KEY_1+1
		rules.answer(slot)
		if slot in [1,2,3]:
			g.say(data.answers[slot-1][1]+"    +%d ★"%(slot+1),2.6)
			g.sound.play("hurt")
		return code!=KEY_ESCAPE
	if code==KEY_F3: return false
	if code==KEY_ESCAPE:
		if drawing: close_chalk()
		else: return false
		return true
	if stage=="credits":
		if code==KEY_ENTER: enter(7)
		return true
	if stage=="drive":
		if age>=17 and code==KEY_E: change("credits")
		return true
	if code==KEY_ENTER:
		if drawing: close_chalk()
		else: g.story.duration = 0
		return true
	if code==KEY_SPACE:
		if stage=="broadcast":
			if rules.distract_all_npcs(set_piece.car.position):
				exit_vehicle()
				change("take",false)
				dialogue("broadcast")
				g.sound.play("pop")
			else: g.say("Park within 5 m of the bare hydrant")
		elif stage=="toss" and flight<=0: throw_ring()
	if code==KEY_E and not drawing:
		interact()
	return true

func interact() -> void:
	if not near_goal(): return
	match stage:
		"van","truck":
			g.walker.visible = false
			speed = 0
			heading = 0
			change("broadcast" if stage=="van" else "ram",false)
		"take","coil":
			set_piece.item.visible = false
			flags["capacitor" if stage=="take" else "coil"] = true
			if stage=="take": dialogue("take")
			g.sound.play("pop")
			open_fracture()
		"next": enter(stop+1)
		"hog": change("digest")
		"chalk":
			drawing = true
			last = Vector2(-1,-1)
			rain = 0
		"rings":
			g.walker.visible = false
			g.camera.position = Vector3(5.2,3.43,3.3)
			g.camera.look_at(Vector3(6,0.76,-7))
			change("toss")
			dialogue("rings")
		"crate":
			g.walker.visible = false
			change("song")
		"pickup": enter(6)

func open_fracture() -> void:
	set_piece.fracture.visible = true
	change("next")

func exit_vehicle() -> void:
	g.walker.visible = true
	g.walker.position = set_piece.car.position+Vector3.RIGHT*2.55
	g.walker.yaw = 0
	g.walker.pitch = 0.24

func vehicle_tick(dt: float) -> void:
	var car := set_piece.car
	speed = move_toward(speed,13*(g.key(KEY_W)-g.key(KEY_S)),dt*10)
	heading += (g.key(KEY_A)-g.key(KEY_D))*dt*1.65
	car.rotation.y = heading
	var facing := Vector3.FORWARD.rotated(Vector3.UP,heading)
	car.position = (car.position+facing*speed*dt).clamp(Vector3(-18,0,-27),Vector3(18,0,27))
	g.camera.position = car.position-facing*9.6+Vector3.UP*5.3
	g.camera.look_at(car.position+facing*2)
	if stage=="broadcast":
		g.help_text = "W S   Drive     A D   Turn     Space   Broadcast within 5 m"
		if rules.cameras_on and car.position.distance_to(Vector3(0,0,-17))<9:
			car.position.z = -7.9
			speed = 0
	else:
		g.help_text = "W   Accelerate     A D   Steer     Break the glass at 6 m/s or faster"
		var distance := car.position.distance_to(Vector3(0,0,-17))-5.5
		if rules.ram(distance,speed,true):
			set_piece.grow_garden()
			g.sound.play("rift")
			dialogue("bloom")
			exit_vehicle()
			open_fracture()
		elif distance<2.4:
			car.position = Vector3(0,0,5)
			speed = 0
			g.say("Get a running start")

func chalk_rect() -> Rect2:
	var center: Vector2 = g.hud.size*0.5
	return Rect2(center-Vector2(640,320),Vector2(1280,640))

func draw_at(p: Vector2) -> void:
	var rect := chalk_rect()
	if not rect.has_point(p):
		last.x = -1
		return
	var point := (p-rect.position)/rect.size*Vector2(768,384)
	set_piece.stroke(point if last.x<0 else last,point,Color("83faff"))
	last = point

func close_chalk() -> void:
	artwork = set_piece.ink.duplicate()
	drawing = false
	change("rings",false)

func throw_ring() -> void:
	var focused := strain>=0.3
	bullseye = rules.toss(projected,focused)
	start = Vector3(4.31,1.43,0)
	end = set_piece.pins[1]+Vector3(projected.x,0,projected.y)
	if focused and projected.length()<0.18: end.x += 0.61
	flight = 0.72
	g.sound.play("pop")

func ring_tick(dt: float) -> void:
	var greg := stage=="greg"
	var ring := set_piece.rings[mini(2,rules.greg_hits) if greg else 0]
	if greg:
		set_piece.cast.Greg.position.x = 12.8-age*1.17
		if rules.greg_hits>=3:
			if age>6:
				gravel_done()
			return
		if flight<=0 and age>0.64+rules.greg_hits*1.3:
			start = set_piece.cast.Greg.position+Vector3.UP*1.3
			end = set_piece.pins[rules.greg_hits]
			flight = 0.72
	else:
		strain = move_toward(strain,1.0 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or g.key(KEY_SHIFT)>0 else 0.0,dt*2)
		aim = (aim+Vector2(g.key(KEY_D)-g.key(KEY_A),g.key(KEY_S)-g.key(KEY_W))*dt).limit_length(1.42)
		projected = rules.aim(aim,strain)
		g.help_text = "Mouse / WASD   Aim     Shift / RMB   Focus     Space   Throw     Try letting go"
	if flight>0:
		flight = maxf(flight-dt,0)
		var t := 1-flight/0.72
		ring.position = start.lerp(end,t)+Vector3.UP*(sin(t*PI)*2.43+0.19)
		if flight<=0:
			if greg:
				rules.greg_hits += 1
				g.sound.play("pop",1.4)
			elif bullseye or rules.misses>=10:
				change("greg")
			else: g.say("Miss   /   %d"%rules.misses,0.65)

func gravel_done() -> void:
	g.walker.visible = true
	var r := Worlds.new()
	set_piece.add_child(r)
	set_piece.fracture = r.rift(MARKS.next+Vector3.UP*2,1)
	open_fracture()


func walk_tick(dt: float) -> void:
	var w: Walker = g.walker
	w.yaw += (g.key(KEY_LEFT)-g.key(KEY_RIGHT))*dt*2.1
	var axis := Vector2(g.key(KEY_D)-g.key(KEY_A),g.key(KEY_S)-g.key(KEY_W))
	w.step(dt,axis,g.key(KEY_SHIFT)>0,g.key(KEY_SPACE)>0,set_piece,g.camera)
	g.help_text = "WASD   Walk     Shift   Run     Mouse   Look     E   Interact"
	if near_goal():
		g.help_text = "E    /    "+data.objectives[stage]
	if stage=="cross" and (w.position.z<=-1 or near_goal()):
		w.position = Vector3(0,0,-2.5)
		w.yaw = 0
		w.pitch = 0.23
		w.step(0,Vector2.ZERO,false,false,set_piece,g.camera)
		change("silence")
	elif stage=="digest":
		rules.digest(dt)
		if rules.wait>=9 and rules.wait-dt<9: dialogue("scanner")
		if rules.battery:
			g.sound.play("pop")
			change("truck")

func drive_tick(dt: float) -> void:
	rules.cruise(dt)
	var car := set_piece.car
	speed = move_toward(speed,(g.key(KEY_W)-g.key(KEY_S))*27,dt*11)
	var steer: float = g.key(KEY_D)-g.key(KEY_A)
	car.position.x = clampf(car.position.x+steer*speed*dt*0.32,-5.44,5.44)
	car.rotation.y = lerp_angle(car.rotation.y,-steer*0.17,dt*5)
	road_offset = fposmod(road_offset+speed*dt,320)
	for i in set_piece.road.instance_count:
		var z := fposmod(road_offset+i*20,320)-270
		set_piece.road.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0,0,z)))
	g.camera.position = Vector3(car.position.x*0.78,3.95,10.8)
	g.camera.look_at(Vector3(car.position.x,1,-5))
	g.help_text = "W S   Drive     A D   Steer     E   Finish any time after the receipt"
	g.sound.ambient("jet",speed,false,dt)

func song_tick(dt: float) -> void:
	var left: int = g.story.lines.size()
	var c := set_piece.comet
	c.position = Vector3(-23+age*3.9,36-age*0.51,-46)
	c.scale = Vector3.ONE*clampf((13-age)*0.22,0.001,1)
	var otto: Actor = set_piece.cast.Otto
	for friend in set_piece.people:
		friend.head.rotation.x = lerpf(friend.head.rotation.x,-0.28 if age<10 else 0.0,dt*2)
		if friend!=otto or left>2:
			for leg in [0,2]:
				friend.limbs[leg].rotation.x = -0.73
			friend.position.y = -0.12
	if left<=2:
		otto.position = otto.position.move_toward(Vector3(1.73,0,-5.34),dt*2.4)
		otto.rotation.y = PI
		otto.limbs[1].rotation.x = 1.32+0.33*sin(age*10)
		if left<=1 and not arrived:
			arrived = true
			set_piece.doodle(Vector2(379,244),25,Color.WHITE)
		g.camera.position = Vector3(0.3,2.24,-1.97)
		g.camera.look_at(Vector3(0.4,1.87,-6))
	else:
		g.camera.position = Vector3(0,1.91,6.4 if age<12 else 4.13)
		g.camera.look_at(Vector3(0,3.64 if age<12 else 1.3,-0.54))
	if g.story.speaker=="":
		g.walker.visible = true
		g.walker.position = Vector3(0,0,3)
		g.walker.yaw = PI
		change("pickup")

func stinger(dt: float) -> void:
	if stop==7:
		g.camera.position = Vector3(0,2.1,6.83)
		g.camera.look_at(Vector3(0,1.7,0))
		var coat: Node3D = set_piece.props.coat
		coat.visible = age>4.5
		var paper: Node3D = set_piece.props.paper
		paper.position.x = lerpf(-0.64,1.12,clampf((age-2)*0.25,0,1))
		paper.position.z = lerpf(0.39,1.17,clampf((age-4)*0.5,0,1))
		paper.position.y = 1.21-clampf((age-6)*1.6,0,1)
		paper.visible = age<6.46
		if age>4.5:
			set_piece.cast.Toby.mood = "smile"
			set_piece.cast.Alex.mood = "smile"
		if age>7:
			for id in ["Alex","Toby"]:
				var actor: Actor = set_piece.cast[id]
				actor.rotation.y = 0.64
				actor.position += Vector3(0.83,0,0.62)*dt
				actor.animate(dt,4)
		if age>13: enter(8)
	else:
		g.camera.position = Vector3(1.45,1.48,4.61)
		g.camera.look_at(Vector3(0,0.61,2))
		for i in set_piece.ants.instance_count:
			var x := fposmod(age*0.29+0.29*i,2.01)-0.7
			var h := 0.11+maxf(0,x-0.8)*0.74
			set_piece.ants.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,h,2+0.054*sin(i+age))))
		for leg in [0,2]: set_piece.cast.Greg.limbs[leg].rotation.x = 1.48
		if age>9:
			record(0)
			stage = ""
			g.selected = 0
			g.home()
			g.say("The Cost of Being Someone   /   Complete",5)
			g.episode = get_script().new(g)

func tick(dt: float) -> void:
	age += dt
	if stage=="breakfast":
		for actor in g.yard.people:
			actor.talking = g.story.speaker.contains(actor.who)
			if actor.who in ["Claire","Maya","Greg","Otto"]:
				var angle := wrapf(atan2(g.camera.position.x-actor.position.x,g.camera.position.z-actor.position.z)-actor.rotation.y,-PI,PI)
				actor.head.rotation.y = lerp_angle(actor.head.rotation.y,angle*0.74,dt*4)
			actor.animate(dt,0)
			if actor.who=="Toby":
				actor.limbs[1].rotation.x = -1.49+sin(age*22)*0.06
				actor.scale.y = 1.0+sin(age*9)*0.041
				props_band.visible = sin(age*24)>-0.51
		if g.story.speaker=="": finish_meal()
		return
	if stage=="credits":
		if age>=4: enter(7)
		return
	if stage=="launch":
		launch_tick(dt)
		return
	set_piece.time += dt
	for actor in set_piece.people:
		actor.talking = actor.who==g.story.speaker
		actor.animate(dt,3 if stage=="greg" and actor.who=="Greg" else 0)
	match stop:
		1: set_piece.rush(rules,g.camera,dt)
		2: set_piece.wardens_tick(rules,g.walker.position,stage=="silence",dt)
		3:
			set_piece.rain_tick()
			set_piece.props.scanner.visible = stage=="digest" and age>=7
			var cell: Node3D = set_piece.props.battery
			if stage=="digest":
				cell.position = cell.position.move_toward(Vector3(-4.7,0.75,6.81),dt*3)
				cell.visible = age<1
			if rules.battery:
				cell.visible = true
				cell.position = Vector3(-4.4,0.31,7.8)
		4:
			for i in set_piece.drops.instance_count:
				var p := Vector3(sin(i*3.8)*11,fposmod(i*2.33-set_piece.time*4,7),cos(i*5.44)*8)
				set_piece.drops.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
			set_piece.props.chain.position.y = move_toward(set_piece.props.chain.position.y,0.13,dt)
			if not drawing and artwork and rain<384:
				rain += dt*48
				set_piece.ink.fill_rect(Rect2i(0,0,768,mini(384,int(rain))),Color("263958"))
				set_piece.chalk_tex.update(set_piece.ink)
	if stop in [4,5]:
		music.tick(g.sound,dt,stage=="song" and g.story.lines.size()<=6)
	if set_piece.item: set_piece.item.rotation.y += dt*1.35
	if drawing: return
	match stage:
		"broadcast","ram": vehicle_tick(dt)
		"silence":
			var held := Input.is_anything_pressed()
			rules.silence(dt,held)
			if rules.reboot:
				set_piece.wardens_tick(rules,g.walker.position,false,dt)
				g.sound.play("pop")
				change("coil")
		"toss","greg": ring_tick(dt)
		"song": song_tick(dt)
		"drive": drive_tick(dt)
		"school","ants": stinger(dt)
		_: walk_tick(dt)


func overlay(h: Control) -> void:
	var mid := h.size/2
	if stage=="drive":
		if rules.receipt_alpha>0:
			h.card(Rect2(mid.x-258,mid.y-165,516,305),h.PAPER,4)
			for i in 4: h.center(Vector2(mid.x,mid.y-97+i*60),data.receipt[i],27,h.INK)
		elif rules.hud_alpha>0:
			h.center(Vector2(mid.x,h.size.y-74),g.help_text,25)
		return
	if stage=="credits":
		h.draw_rect(Rect2(Vector2.ZERO,h.size),h.INK)
		h.center(mid-Vector2(0,80),"RIFT & SPROCKET",32,h.CYAN)
		h.center(mid,data.title,55,h.PAPER)
		h.center(mid+Vector2(0,82),"ALEX     TOBY     MAYA     OTTO     CLAIRE     GREG",23,h.SUN)
		return
	if stage in ["school","ants"]:
		h.center(Vector2(mid.x,86),"OAKWOOD HIGH   /   MONDAY" if stage=="school" else "VANCE DRIVEWAY",31,h.PAPER)
		return
	if stage=="":
		if not g.campaign_active or resume_at>0:
			h.target(TABLE+Vector3.UP*2.3,h.SUN,"Breakfast   /   Episode 1" if resume_at==0 else "Resume Episode 1")
		return
	if drawing:
		h.card(chalk_rect().grow(9),h.PAPER)
		h.draw_texture_rect(set_piece.chalk_tex,chalk_rect(),false)
		h.center(Vector2(mid.x,mid.y+382),"Drag to draw     Enter   Leave it to the rain",27,h.PAPER)
		return
	if stage=="breakfast":
		h.card(Rect2(mid.x-386,39,772,110),h.INK)
		h.center(Vector2(mid.x,81),"EPISODE  01      /      THE PERMANENT LEDGER",28,h.CYAN)
		h.center(Vector2(mid.x,122),data.title,29)
		h.center(Vector2(mid.x,h.size.y-55),"Enter   Next line",23)
		return
	if stage=="song": return
	var objective: String = data.objectives[stage]
	h.card(Rect2(32,28,533,104),h.INK,18)
	h.label(Vector2(58,70),data.titles[stop].to_upper(),22,h.SUN,true)
	h.label(Vector2(58,109),objective,24,h.PAPER,true)
	if stage in MARKS or stage=="garage":
		h.target(waypoint()+Vector3.UP*2.11,h.CYAN,objective)
	if rules.wanted>0:
		h.card(Rect2(h.size.x-308,32,272,58),h.INK)
		h.center(Vector2(h.size.x-172,71),"WANTED    "+str(rules.wanted)+"   ★",24,h.SUN)
	if stage=="silence":
		h.card(Rect2(mid-Vector2(606,116),Vector2(1212,388)),h.INK)
		h.center(mid-Vector2(0,53),data.events.silence[0][1],26,h.SUN)
		for i in 4:
			h.label(mid+Vector2(-556,10+53*i),"[%d]    "%(i+1)+data.answers[i][0],25,h.CYAN if i==3 else h.PAPER)
		h.draw_rect(Rect2(mid.x-552,mid.y+215,1104,11),Color("675774"))
		h.draw_rect(Rect2(mid.x-552,mid.y+215,1104*rules.idle_timer/6.0,11),h.CYAN)
	elif stage=="digest":
		h.card(Rect2(h.size.x-375,30,340,68),h.INK)
		h.center(Vector2(h.size.x-205,75),"DIGESTING   %02d s"%ceili(20-rules.wait),27,h.SUN)
		if age>6.5:
			h.card(Rect2(mid.x-603,167,1206,241),h.INK)
			for i in 4:
				h.label(Vector2(mid.x-565,220+i*49),data.scanner[i],23,h.CYAN if i==0 else h.PAPER,i==0)
	elif stage=="toss":
		var aim_pos: Vector2 = g.camera.unproject_position(set_piece.pins[1]+Vector3(projected.x,1.2,projected.y))
		h.draw_arc(aim_pos,17,0,TAU,48,h.SUN,4,true)
		h.center(Vector2(mid.x,94),"Focus  %d%%      Misses  %d / 10" % [strain*100,rules.misses],25,h.INK)
	elif stage=="greg":
		h.center(Vector2(mid.x,94),"Greg   %d / 3"%rules.greg_hits,31,h.PAPER)
