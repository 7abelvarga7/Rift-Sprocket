extends RefCounted
## An explicit, resumable adventure layered over the freely available playgrounds.
const Save = preload("checkpoint.gd")
const Art = preload("res://scripts/ink_mesh.gd")
const Actor = preload("res://scripts/cast.gd")
const Gorge = preload("res://scripts/gorge.gd")
const TITLE := "The Great Sprocket Caper"
const CONSOLE := Vector3(15.5,0,-0.8)
const COURIER := Vector3(9.4,0,7.7)
const PARCEL := Vector3(0,0,-17)
const ALARM := Vector3(0,0,-2)
const BYPASS := Vector3(5.5,0,-5.6)
const SPROCKET := Vector3(0,0,-17)
const INSTALL := Vector3(21.4,0,-5)
const LAUNCH := Vector3(22.5,0,-3.1)
const GATE := AABB(Vector3(-25,0,-8.25),Vector3(50,3.6,0.5))
const GOLD := Color("ffd365")
const AQUA := Color("66f5e5")
const DARK := Color("34334e")
var g: Node
var data: Dictionary
var active := false
var suspended := false
var completed := false
var stage := "ready"
var ring_index := 0
var ring_positions: Array[Vector3] = []
var rings: Array[Node3D] = []
var props_root: Node3D
var courier: Actor
var item: Node3D
var gate_set: Node3D
var dialogue_owned := false
var dialogue_labels: Array[Label3D] = []
var last_ship_position := Vector3.ZERO
var save_recovered := false

func _init(game: Node) -> void:
	g = game
	data = JSON.parse_string(FileAccess.get_file_as_string("res://src/missions/sprocket_caper/story.json"))
	register_dialogue()
	if not g.transient:
		var saved := Save.read_save()
		if not saved.is_empty():
			stage = saved.stage
			ring_index = saved.ring
			save_recovered = saved.get("recovered",false)
	completed = stage=="complete"
	suspended = stage not in ["ready","complete"]

func register_dialogue() -> void:
	for id: String in data.events:
		g.story.data.events["mission_sprocket_"+id] = data.events[id]

func record() -> void:
	if g.transient: return
	if not Save.write_save(Save.encode(stage,ring_index)):
		g.say("Mission checkpoint could not be saved",5)

func set_stage(next: String) -> void:
	stage = next
	completed = stage=="complete"
	record()

func cue(id: String) -> void:
	register_dialogue()
	dialogue_owned = true
	g.story.cue("mission_sprocket_"+id,true)
	restore_dialogue_labels()
	hide_dialogue_labels(g.world)
	g.sound.play("chirp")
	set_cast_expression("happy" if stage in ["sprocket_found","flight_done","finale"] else "neutral")

func hide_dialogue_labels(node: Node) -> void:
	if node is Label3D and node.visible:
		dialogue_labels.append(node)
		node.visible = false
	for child in node.get_children(): hide_dialogue_labels(child)

func restore_dialogue_labels() -> void:
	for label in dialogue_labels:
		if is_instance_valid(label): label.visible = true
	dialogue_labels.clear()

func clear_dialogue() -> void:
	restore_dialogue_labels()
	g.story.lines.clear()
	g.story.speaker = ""
	g.story.caption = ""
	g.story.duration = 0
	dialogue_owned = false

func start_or_resume() -> void:
	if active:
		g.say(objective(),4)
		return
	if stage in ["ready","complete"]:
		ring_index = 0
		set_stage("briefing")
	active = true
	suspended = false
	completed = false
	restore_stage()
	if save_recovered:
		g.say("Mission checkpoint recovered from backup",5)
		save_recovered = false

func suspend() -> void:
	if not active: return
	record()
	active = false
	suspended = stage!="complete"
	if dialogue_owned: clear_dialogue()
	if g.playground.active and g.playground.stop in [1,2] and is_instance_valid(g.playground.set_piece.item):
		g.playground.set_piece.item.visible = true
	cleanup_props()

func reset_current_checkpoint() -> void:
	if stage in ["ready","complete"]: return
	active = true
	suspended = false
	restore_stage()

func cleanup_props() -> void:
	if is_instance_valid(gate_set):
		gate_set.solids.erase(GATE)
	gate_set = null
	if is_instance_valid(props_root):
		props_root.get_parent().remove_child(props_root)
		props_root.queue_free()
	props_root = null
	courier = null
	item = null
	rings.clear()

func root_props() -> void:
	props_root = Node3D.new()
	props_root.name = "SprocketCaperProps"
	g.world.add_child(props_root)

func open_place(which: int) -> void:
	cleanup_props()
	g.playground.enter(which)
	# Populate crowd transforms before a manual conversation freezes gameplay.
	g.playground.ambience_tick(0)
	root_props()
	if is_instance_valid(g.playground.set_piece.item):
		g.playground.set_piece.item.visible = false

func open_home() -> void:
	cleanup_props()
	g.home()
	g.yard.opened = true
	g.yard.gate.position.y = 7.7
	g.yard.gate.visible = false
	g.walker.position = Vector3(19,0,0.2)
	g.walker.reset_motion()
	g.walker.step(0,Vector2.ZERO,false,false,g.yard,g.camera)
	root_props()
	decorate_home()

func restore_stage() -> void:
	clear_dialogue()
	match stage:
		"briefing":
			open_home()
			arrange_family(false)
			g.walker.position = Vector3(17.2,0,4.8)
			g.walker.avatar.rotation.y = 0.22
			g.camera.fov = 48
			g.camera.position = Vector3(19,2.8,11.4)
			g.camera.look_at(Vector3(19,1.22,4.5))
			cue("briefing")
		"van","courier","tag_found":
			open_place(1)
			if stage!="van":
				g.playground.rules.distract_all_npcs(g.playground.Rules.HYDRANT)
				g.playground.set_piece.rush(g.playground.rules,g.camera,7)
				add_courier()
				if stage=="tag_found": item.visible = false
				g.walker.position = COURIER+Vector3(0,0,3.1)
			cue("van_resume" if stage=="van" else ("tag_found" if stage=="tag_found" else "courier_arrival"))
		"truck","parcel","parcel_found":
			open_place(3)
			add_parcel()
			if stage!="truck":
				g.playground.rules.blooming = true
				g.playground.set_piece.grow_garden()
				if stage=="parcel_found": item.rotation.z = -0.12
				g.walker.position = PARCEL+Vector3(0,0,4)
			cue("truck_resume" if stage=="truck" else ("parcel_found" if stage=="parcel_found" else "glass"))
		"alarm","sprocket","sprocket_found":
			open_place(2)
			add_alarm_props()
			if stage=="alarm":
				gate_set = g.playground.set_piece
				gate_set.solids.append(GATE)
			else:
				g.playground.rules.reboot = true
				g.playground.set_piece.wardens_tick(g.playground.rules,g.walker.position,false,0)
				if stage=="sprocket_found": item.visible = false
				g.walker.position = SPROCKET+Vector3(0,0,4)
			cue("alarm_resume" if stage=="alarm" else ("sprocket_found" if stage=="sprocket_found" else "alarm_open"))
		"install","installing","flight_ready":
			open_home()
			g.walker.position = Vector3(21.5,0,-1.5)
			g.walker.yaw = 0
			g.walker.step(0,Vector2.ZERO,false,false,g.yard,g.camera)
			cue("install_resume" if stage=="install" else ("installing" if stage=="installing" else "flight_ready"))
		"flight","flight_done":
			build_flight()
			cue("flight_done" if stage=="flight_done" else "flight_resume")
		"finale":
			open_home()
			arrange_family(true)
			g.walker.position = Vector3(17.7,0,6.6)
			g.camera.position = Vector3(18,3.0,11)
			g.camera.look_at(Vector3(18,1.35,5.5))
			cue("finale")

func on_dialogue_finished() -> void:
	if not active or not dialogue_owned: return
	dialogue_owned = false
	restore_dialogue_labels()
	match stage:
		"briefing":
			set_stage("van")
			open_place(1)
		"tag_found":
			set_stage("truck")
			open_place(3)
			add_parcel()
		"parcel_found":
			set_stage("alarm")
			open_place(2)
			add_alarm_props()
			gate_set = g.playground.set_piece
			gate_set.solids.append(GATE)
		"sprocket_found":
			set_stage("install")
			open_home()
			g.walker.position = Vector3(21.5,0,-1.5)
		"installing":
			set_stage("flight_ready")
		"flight_done":
			set_stage("finale")
			restore_stage()
		"finale":
			set_stage("complete")
			active = false
			suspended = false
			g.walker.visible = true
			g.walker.reset_motion()
			g.walker.step(0,Vector2.ZERO,false,false,g.yard,g.camera)
			g.say("Mission complete! The Great Sprocket Caper. M opens free exploration.",7)
	if active and not g.story.has_dialogue():
		refresh_view()

func refresh_view() -> void:
	if g.mode=="playground" and g.playground.activity=="walk":
		g.walker.step(0,Vector2.ZERO,false,false,g.playground.set_piece,g.camera)
	elif g.mode=="home":
		g.walker.step(0,Vector2.ZERO,false,false,g.yard,g.camera)

func key_event(event: InputEvent) -> bool:
	if not active or g.panel!="" or g.story.has_dialogue(): return false
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.physical_keycode==KEY_R:
		reset_current_checkpoint()
		return true
	if event.physical_keycode!=KEY_E: return false
	if g.mode=="flight": return false
	if g.mode=="playground" and (g.playground.activity!="walk" or g.playground.drawing): return false
	var point: Vector3 = g.walker.position
	match stage:
		"courier":
			if point.distance_to(COURIER)<3.5:
				set_stage("tag_found")
				if is_instance_valid(item): item.visible = false
				cue("tag_found")
				return true
		"parcel":
			if point.distance_to(PARCEL)<3.5:
				set_stage("parcel_found")
				if is_instance_valid(item): item.rotation.z = -0.12
				cue("parcel_found")
				return true
		"alarm":
			if point.distance_to(BYPASS)<2.5:
				g.playground.rules.reboot = true
				open_alarm()
				return true
		"sprocket":
			if point.distance_to(SPROCKET)<3.5:
				set_stage("sprocket_found")
				if is_instance_valid(item): item.visible = false
				g.sound.play("pop")
				cue("sprocket_found")
				return true
		"install":
			if point.distance_to(INSTALL)<3.2:
				set_stage("installing")
				decorate_home()
				g.sound.play("pop")
				cue("installing")
				return true
		"flight_ready":
			if point.distance_to(LAUNCH)<3.2:
				set_stage("flight")
				build_flight()
				cue("flight_resume")
				return true
	return false

func open_alarm() -> void:
	if is_instance_valid(gate_set): gate_set.solids.erase(GATE)
	gate_set = null
	g.playground.set_piece.wardens_tick(g.playground.rules,g.walker.position,false,0)
	set_stage("sprocket")
	g.sound.play("pop")
	cue("alarm_open")

func tick(dt: float) -> void:
	if not active or g.panel!="" or g.story.has_dialogue(): return
	if is_instance_valid(courier):
		courier.animate(dt,0)
		if courier.has_method("look_toward"): courier.look_toward(g.walker.global_position+Vector3.UP*1.5)
	if is_instance_valid(item) and stage in ["courier","sprocket"]:
		item.rotation.y += dt*0.75
	match stage:
		"van":
			if g.mode=="playground" and g.playground.stop==1 and not g.playground.rules.cameras_on:
				g.playground.speed = 0
				set_stage("courier")
				add_courier()
				cue("courier_arrival")
		"truck":
			if g.mode=="playground" and g.playground.stop==3 and g.playground.rules.blooming:
				g.playground.speed = 0
				set_stage("parcel")
				cue("glass")
		"alarm":
			if g.mode=="playground" and g.playground.stop==2 and g.playground.rules.reboot: open_alarm()
		"flight": flight_tick(dt)
	if not g.story.has_dialogue() and stage in ["courier","parcel","sprocket","install","flight_ready"]:
		if g.mode!="flight" and g.walker.position.distance_to(waypoint())<3.5:
			g.help_text = "E   "+objective()+"     M   Free exploration / pause mission"

func flight_active() -> bool:
	return active and stage in ["flight","flight_done"] and g.mode=="flight"

func build_flight() -> void:
	cleanup_props()
	g.arrive(1,false)
	clear_dialogue()
	g.descent = 0
	g.scanned = true
	for target in g.battle.targets:
		target.get_parent().remove_child(target)
		target.queue_free()
	g.battle.targets.clear()
	for cargo in g.planet.pickups:
		cargo.visible = false
	g.planet.pickups.clear()
	g.planet.anchor.visible = false
	root_props()
	ring_positions.clear()
	for i in 3:
		var z := 38.0-i*44.0
		var center := Vector3(Gorge.river(z),11 if i!=1 else 13,z)
		ring_positions.append(center)
		var art := Art.new()
		for j in 40:
			var a := Vector3(sin(j*TAU/40),cos(j*TAU/40),0)*8.5
			var b := Vector3(sin((j+1)*TAU/40),cos((j+1)*TAU/40),0)*8.5
			art.tube(a,b,0.19,GOLD if j%5 else AQUA,-1,6)
		var ring := art.make(props_root,center)
		ring.visible = i>=ring_index
		rings.append(ring)
	var next := mini(ring_index,2)
	var start_z: float = ring_positions[next].z+30
	g.ship.position = Vector3(Gorge.river(start_z),ring_positions[next].y,start_z)
	g.ship.heading = 0
	g.ship.rotation = Vector3.ZERO
	g.ship.speed = 0
	g.ship.hull = 100
	g.ship.energy = 100
	decorate_home()
	last_ship_position = g.ship.position
	g.fly(0)
	g.help_text = "W   Thrust     A D   Turn     Space / Ctrl   Altitude     Fly through the gold rings in order"

func flight_tick(dt: float) -> void:
	if ring_index>=ring_positions.size(): return
	var center := ring_positions[ring_index]
	var current: Vector3 = g.ship.position
	var offset := current-center
	var crossed := absf(offset.z)<3 and Vector2(offset.x,offset.y).length()<7.3
	var delta := current-last_ship_position
	if not crossed and absf(delta.z)>0.001 and delta.length()<maxf(10,absf(g.ship.speed)*dt*1.8+2):
		var t := (center.z-last_ship_position.z)/delta.z
		if t>=0 and t<=1:
			var at := last_ship_position+delta*t-center
			crossed = Vector2(at.x,at.y).length()<7.3
	last_ship_position = current
	if not crossed: return
	rings[ring_index].visible = false
	ring_index += 1
	g.sound.play("pop",1+ring_index*0.15)
	if ring_index==3:
		set_stage("flight_done")
		cue("flight_done")
	else:
		record()
		g.say("Ring %d / 3 complete"%ring_index,2)

func gear() -> Art:
	var art := Art.new()
	art.tube(Vector3(0,0,-0.1),Vector3(0,0,0.1),0.43,GOLD,-1,20)
	for i in 10:
		var a := i*TAU/10
		art.box(Vector3(sin(a),cos(a),0)*0.48,Vector3(0.18,0.24,0.22),GOLD,Basis(Vector3.BACK,-a))
	art.tube(Vector3(0,0,0.105),Vector3(0,0,0.13),0.23,DARK,-1,16)
	art.tube(Vector3(0,0,0.135),Vector3(0,0,0.16),0.14,AQUA,-1,12)
	return art

func decorate_home() -> void:
	if stage not in ["installing","flight_ready","flight","flight_done","finale","complete"]: return
	if not is_instance_valid(g.ship) or g.ship.get_node_or_null("StarSprocketModule")!=null: return
	var module := gear().make(g.ship,Vector3(2.47,0.19,-0.26))
	module.name = "StarSprocketModule"
	module.scale *= 0.65
	module.rotation.y = PI/2

func add_courier() -> void:
	if is_instance_valid(courier): return
	courier = Actor.new()
	props_root.add_child(courier)
	courier.build("Dot")
	courier.position = COURIER
	courier.rotation.y = -0.5
	var tag := Art.new()
	tag.box(Vector3.ZERO,Vector3(0.38,0.47,0.055),GOLD)
	for i in 7:
		tag.box(Vector3(-0.13+i*0.043,0,0.033),Vector3(0.018,0.23,0.012),DARK)
	item = tag.make(props_root,COURIER+Vector3(0.62,1.3,0))

func add_parcel() -> void:
	var box := Art.new()
	box.box(Vector3(0,0.47,0),Vector3(1.1,0.94,0.92),Color("e89a60"))
	box.box(Vector3(0,0.48,0),Vector3(0.16,0.98,0.96),GOLD)
	box.box(Vector3(0.2,0.64,0.474),Vector3(0.42,0.28,0.025),Color("fff3d1"))
	box.box(Vector3(0.2,0.64,0.49),Vector3(0.28,0.045,0.012),DARK)
	item = box.make(props_root,PARCEL)

func add_alarm_props() -> void:
	item = gear().make(props_root,SPROCKET+Vector3.UP*1.52)
	var lever := Art.new()
	lever.box(Vector3(0,0.9,0),Vector3(0.76,1.8,0.54),DARK)
	lever.box(Vector3(0,1.27,0.29),Vector3(0.62,0.49,0.08),GOLD)
	lever.tube(Vector3(0,1.15,0.38),Vector3(0,1.60,0.57),0.056,Color("fff3d1"),-1,7)
	lever.ball(Vector3(0,1.60,0.57),Vector3.ONE*0.14,Color("ff785a"),9,6)
	lever.make(props_root,BYPASS)

func arrange_family(finale: bool) -> void:
	var places := {"Otto":Vector3(19,0,4.1),"Maya":Vector3(21,0,4.8)}
	if finale:
		places = {"Otto":Vector3(15.9,0,5.1),"Claire":Vector3(17.2,0,4.9),"Toby":Vector3(18.5,0,5),
			"Maya":Vector3(19.7,0,5.1),"Greg":Vector3(20.9,0,5.2)}
	for actor in g.yard.people:
		if not places.has(actor.who): continue
		actor.position = places[actor.who]
		actor.rotation.y = 0
		actor.pose_seated(false)
		g.yard.spots[actor.who] = actor.position
		if actor.has_method("set_expression"): actor.set_expression("happy" if finale else "neutral")

func cast_members() -> Array:
	var members: Array = []
	if g.mode=="home" and is_instance_valid(g.yard): members.append_array(g.yard.people)
	elif g.mode=="playground" and is_instance_valid(g.playground.set_piece): members.append_array(g.playground.set_piece.people)
	elif g.mode=="flight": members.append_array(g.ship.crew)
	if g.mode in ["home","playground"] and is_instance_valid(g.walker) and is_instance_valid(g.walker.avatar):
		members.append(g.walker.avatar)
	if is_instance_valid(courier): members.append(courier)
	return members

func set_cast_expression(expression: String) -> void:
	for actor in cast_members():
		if actor.has_method("set_expression"): actor.set_expression(expression)

func animate_dialogue(dt: float) -> void:
	for actor in cast_members():
		actor.talking = g.story.speaker.contains(actor.who)
		actor.animate(dt,0)
		if actor.has_method("look_toward"): actor.look_toward(g.camera.global_position,0.4)

func objective() -> String:
	match stage:
		"ready","briefing": return "Talk to Otto at the garage console"
		"van": return "Drive the news van to the hydrant and broadcast"
		"courier","tag_found": return "Get out and collect Dot's tracking tag"
		"truck": return "Drive the beetle truck through the glass dome"
		"parcel","parcel_found": return "Get out and inspect the marked parcel"
		"alarm": return "Silence the alarm, or use the yellow service lever"
		"sprocket","sprocket_found": return "Collect the gold Star Sprocket"
		"install","installing": return "Install the Star Sprocket beside the ship"
		"flight_ready": return "Board the ship for the three-ring flight test"
		"flight": return "Fly through gold ring %d / 3"%mini(ring_index+1,3)
		"flight_done": return "Return home with Otto"
		"finale": return "Tell the family about your adventure"
		"complete": return "Mission complete — free exploration is open"
	return ""

func waypoint() -> Vector3:
	match stage:
		"van":
			return g.playground.Rules.HYDRANT if g.playground.activity=="van" else g.playground.set_piece.car.position
		"courier","tag_found": return COURIER
		"truck":
			return Vector3(0,0,-10) if g.playground.activity=="truck" else g.playground.set_piece.car.position
		"parcel","parcel_found": return PARCEL
		"alarm": return ALARM
		"sprocket","sprocket_found": return SPROCKET
		"install","installing": return INSTALL
		"flight_ready": return LAUNCH
		"flight","flight_done":
			if not ring_positions.is_empty(): return ring_positions[mini(ring_index,2)]
	return CONSOLE

func progress_step() -> int:
	if stage in ["van","courier","tag_found"]: return 1
	if stage in ["truck","parcel","parcel_found"]: return 2
	if stage in ["alarm","sprocket","sprocket_found"]: return 3
	if stage in ["install","installing","flight_ready"]: return 4
	if stage in ["flight","flight_done"]: return 5
	if stage in ["finale","complete"]: return 6
	return 0

func overlay(h: Control) -> void:
	if not active: return
	h.card(Rect2(32,155,652,104),h.INK)
	h.label(Vector2(54,191),"CHAPTER 1  /  SPROCKET CAPER     %d / 6"%progress_step(),22,h.SUN,true)
	h.label(Vector2(54,231),objective(),21,h.PAPER,true)
	if g.story.has_dialogue(): return
	var point := waypoint()
	h.target(point if g.mode=="flight" else point+Vector3.UP*2.3,h.SUN,objective())
	if stage=="alarm":
		h.target(BYPASS+Vector3.UP*2.1,h.CYAN,"Optional service lever")
