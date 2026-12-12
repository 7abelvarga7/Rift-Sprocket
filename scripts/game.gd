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
const Worlds = preload("res://scripts/worlds.gd")
const Episodes = preload("res://scripts/episodes.gd")
var story := Episodes.new()
var planet: Worlds
var selected := 1
var salvage := 0
var scanned := false
var descent := 0.0
const Save = preload("res://scripts/checkpoint.gd")
const Synth = preload("res://scripts/synth.gd")
const Actor = preload("res://scripts/cast.gd")
var sound := Synth.new()
var benny: Actor
var tarp: Node3D
var campaign_active := false
const Episode = preload("res://src/episodes/ep1_cost_of_being_someone/episode.gd")
var episode: Episode
var camera := Camera3D.new()
var env := Environment.new()
var hud := Overlay.new()
var world: Node3D
var ship: Ship
var battle: Combat
var transient := DisplayServer.get_name()=="headless"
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
	add_child(sound)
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
	var saved := {} if transient else Save.read_save()
	if not saved.is_empty():
		story = saved.story
		parts = saved.parts
		look = saved.look
		salvage = saved.salvage
		sync_index = saved.sync
		campaign_active = story.stage not in ["garage","wake"]
		selected = 0
		home()
	else:
		start_intro()
	episode = Episode.new(self)
	apply_sync()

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
	story.cue("cold",true)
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
	if selected!=0:
		say("Earlier in Oakhaven…",5)
		story.cue("home",true)
	else:
		walker.position = Vector3(19,0,4)
		say("Oakhaven   /   Landing complete")
	setup_campaign()

func key(code: Key) -> float:
	return float(Input.is_physical_key_pressed(code))

func fly(dt: float) -> void:
	var throttle := key(KEY_W)-key(KEY_S)
	var vel := ship.step(dt,throttle,key(KEY_D)-key(KEY_A),key(KEY_SPACE)-key(KEY_CTRL),key(KEY_SHIFT)>0,Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	var next := ship.position + vel*dt
	next.z = clampf(next.z,-325,325)
	next.y = clampf(next.y,2.2,96)
	var canyon := mode=="intro" or planet.id==1
	if not canyon:
		next.z = clampf(next.z,-141,141)
		next.x = clampf(next.x,-119,119)
		for obstacle in planet.obstacles:
			if next.distance_to(obstacle)<5:
				next = obstacle+(next-obstacle).normalized()*5.1
				if ship.damage(9): story.cue("crash")
	var center := Gorge.river(next.z)
	if canyon and absf(next.x-center)>28 and next.y<53:
		next.x = center+signf(next.x-center)*28
		if ship.damage(8):
			story.cue("crash")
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
		battle.fire(next,enemy.position-next if enemy else facing,false,1+parts.items[7])
		sound.play("zap")
		ship.cooldown = 0.23
	if battle.tick(dt,next,true):
		sound.play("hurt" if ship.damage(11) else "pop")
		say("BENNY   /   Right click. The button with the shield.",1.6)
	if ship.hull<=0:
		ship.hull = 100
		ship.energy = 100
		say("OTTO   /   There goes the spare hull.",2.5)
	camera.position = next-facing*11+Vector3.UP*(5.1+parts.items[0]*2.4)
	camera.look_at(next+facing*4+Vector3.UP*1.3)

func _unhandled_input(event: InputEvent) -> void:
	if episode and episode.key_event(event): return
	if event is InputEventMouseMotion and mode=="home" and panel=="":
		walker.yaw -= event.relative.x*0.003
		walker.pitch = clampf(walker.pitch+event.relative.y*0.003,-0.5,1.12)
	if event is InputEventKey and event.pressed and not event.echo:
		sound.play("click")
		if panel=="choice":
			if event.physical_keycode in [KEY_1,KEY_2]: commit_branch(event.physical_keycode-KEY_1)
			return
		if panel=="ending":
			if event.physical_keycode==KEY_ENTER: travel(0)
			return
		if panel=="map" and event.physical_keycode!=KEY_ESCAPE:
			match event.physical_keycode:
				KEY_UP, KEY_W: selected = posmod(selected-1,5)
				KEY_DOWN, KEY_S: selected = posmod(selected+1,5)
				KEY_ENTER: travel(selected)
			return
		if panel=="designer" and event.physical_keycode!=KEY_ESCAPE:
			designer_key(event.physical_keycode)
			return
		match event.physical_keycode:
			KEY_M:
				if mode=="flight" and panel=="": open_map()
			KEY_E:
				if mode=="flight" and panel=="": link_anchor()
				if mode=="home" and panel=="" and focus!="":
					use_spot()
			KEY_F3: profile = not profile
			KEY_ESCAPE:
				if panel=="designer": checkpoint()
				panel = "" if panel!="" else "pause"
			KEY_V:
				if panel=="pause":
					sync_index = (sync_index+1)%3
					apply_sync()
					checkpoint()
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
	if story.tick(dt): sound.play("chirp",0.86 if story.speaker=="Otto" else 1.12)
	if mode=="episode":
		notice_time -= dt
		if episode.stage!="drive":
			sound.ambient("jet" if episode.stage in ["ram","launch","broadcast"] else "",ship.speed,walker.moving and walker.visible,dt)
		episode.tick(dt)
		return
	var at_home := mode=="home"
	var ambience := ("garage" if walker.position.distance_to(Yard.BAY)<10 else "") if at_home else "jet"
	sound.ambient(ambience,ship.speed,at_home and walker.moving,dt)
	notice_time -= dt
	if mode=="transit":
		transit(dt)
	elif mode=="flight":
		mission_tick(dt)
		fly(dt)
	elif mode=="intro":
		fly(dt)
	elif mode=="home":
		for person in yard.people:
			person.talking = person.who==story.speaker
		yard.tick(dt)
		walker.yaw += (key(KEY_LEFT)-key(KEY_RIGHT))*dt*2.2
		var axis := Vector2(key(KEY_D)-key(KEY_A),key(KEY_S)-key(KEY_W))
		walker.step(dt,axis,key(KEY_SHIFT)>0,key(KEY_SPACE)>0,yard,camera)
		update_hint()
		if episode.stage!="garage": arena(dt)

func update_hint() -> void:
	focus = ""
	var closest := 3.1
	for id: String in yard.spots:
		var dist := walker.position.distance_to(yard.spots[id])
		if id=="Garage" and yard.opened: continue
		if id=="Breakfast": continue
		if id=="Tarp" and (not yard.opened or episode.stage=="garage"): continue
		if dist<closest:
			closest = dist
			focus = id
	# Give the table priority over seated family members, only on the dining side.
	var p := walker.position
	if episode.stage=="" and absf(p.y)<1.5 and p.z< -7.7 and absf(p.z+10.61)<3.1 and absf(p.x+5)<3.46:
		focus = "Breakfast"
	elif focus=="Breakfast":
		focus = ""
	help_text = "WASD   Walk     Mouse   Look     Shift   Run     Space   Jump     Esc   Menu"
	if focus!="":
		help_text = "E    /    "+action_name()

func action_name() -> String:
	match focus:
		"Garage": return "Sneak into the garage"
		"Launch": return "Board for Applaudia" if episode.stage=="garage" else "Launch"
		"Breakfast": return "Resume Episode 1" if episode.resume_at else "The Cost of Being Someone"
		"Tarp": return {"wake":"Uncover Benny","wifi":"Connect Wi-Fi","patch":"Patch Benny"}.get(story.stage,"Benny")
		"TV": return "Switch channel"
		"Wardrobe": return "Change outfit"
		"Shelf": return "Take lift down" if yard.revealed else "Slide tool rack"
		"Reset": return "Use neural reset"
		"Shipyard": return "Design ship"
	return focus

func use_spot() -> void:
	match focus:
		"Breakfast": episode.breakfast()
		"Garage":
			yard.opened = true
			if story.stage=="garage": advance("wake")
		"Tarp":
			campaign_active = true
			match story.stage:
				"wake": advance("wifi","wake")
				"wifi": advance("plaza","wifi")
				"patch": advance("shelf","fixed")
				_: say("Benny   /   Co-pilot online")
		"Vault":
			if story.stage=="vault":
				story.cue("vault",true)
				panel = "choice"
			else: say("OTTO   /   Archive secured")
		"Claire","Greg","Maya": story.cue("dinner",true)
		"Shelf":
			if story.stage not in ["shelf","vault","anchors","finished"]:
				say("Benny’s firmware holds the access key.")
				return
			if story.stage=="shelf": advance("vault")
			if yard.revealed:
				walker.position = Vector3(23,-12,-14)
				walker.yaw = 0
			yard.revealed = true
		"Return lift": walker.position = Vector3(23,0,-11)
		"TV":
			channel = (channel+1)%3
			yard.screen.text = ["CHANNEL 81\nLOCAL NEWS","AD   /   RENT A MOON\nTides sold separately","NEWS  /  81\n"+story.news][channel]
			say(yard.screen.text.replace("\n","   •   "))
		"Wardrobe":
			look = (look+1)%4
			walker.build(look)
			rebuild_ship()
			checkpoint()
		"Reset":
			if story.reset_town(): checkpoint()
			yard.wrecked = false
			say("PLAZA   /   Short-term memory restored to factory settings.")
		"Launch":
			if episode.stage=="garage": episode.board_ship()
			elif story.stage in ["anchors","finished"]: open_map()
			else: say("Check the tarp or start breakfast in the kitchen.")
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
	for member in ship.crew: member.visible = false

func designer_key(code: Key) -> void:
	match code:
		KEY_UP, KEY_W: slot = posmod(slot-1,Parts.SLOTS.size())
		KEY_DOWN, KEY_S: slot = (slot+1)%Parts.SLOTS.size()
		KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
			parts.change(slot,-1 if code in [KEY_LEFT,KEY_A] else 1)
			rebuild_ship()
		KEY_ENTER:
			panel = ""
			checkpoint()

func _process(dt: float) -> void:
	if panel=="designer":
		spin += dt*0.45
		camera.position = ship.position+Vector3(0,3.1,9.1).rotated(Vector3.UP,spin)
		camera.look_at(ship.position+Vector3.UP*0.53)
		camera.h_offset = -2.6
	else:
		camera.h_offset = 0
	if DisplayServer.get_name()!="headless":
		var capture := panel=="" and (mode=="home" or (mode=="episode" and not episode.drawing))
		var wanted := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode!=wanted:
			Input.mouse_mode = wanted

func open_map() -> void:
	panel = "map"
	selected = clampi(story.choices.size(),1,4) if mode=="home" else 0

func travel(destination: int) -> void:
	selected = destination
	panel = ""
	mode = "transit"
	timer = parts.transit_time()
	title = "RIFT HIGHWAY"
	help_text = "Binding coordinates   /   "+Worlds.NAMES[destination]
	sound.play("rift")
	story.cue("jump",true)
	reset_world(Color("242046"),false)
	planet = Worlds.new()
	world.add_child(planet)
	planet.highway()
	transit(0)

func transit(dt: float) -> void:
	timer -= dt
	var progress := 1.0-timer/parts.transit_time()
	planet.tick(dt,ship.position)
	ship.position = Vector3(0,sin(progress*PI)*4,-progress*168)
	camera.position = ship.position+Vector3(0,4,11)
	camera.look_at(ship.position+Vector3.FORWARD*4)
	if timer<=0:
		if selected==0:
			home()
		else:
			arrive(selected)

func arrive(destination: int) -> void:
	mode = "flight"
	title = Worlds.NAMES[destination].to_upper()
	reset_world(Color(Worlds.SKY[destination]),destination<3)
	planet = Worlds.new()
	world.add_child(planet)
	planet.build(destination)
	ship.position = Vector3(Gorge.river(65) if destination==1 else 0,27,65)
	scanned = false
	descent = 1.6
	for i in 3:
		battle.spawn(planet.anchor.position+Vector3((i-1)*7,1+i*2,24-i*5),false,3)
	story.cue(str(destination),true)
	help_text = "F   Tractor     LMB   Fire     RMB   Shield     E   Link anchor     M   Chart"
	fly(0)

func mission_tick(dt: float) -> void:
	planet.tick(dt,ship.position)
	if descent>0:
		descent = maxf(descent-dt,0)
		ship.position.y = 7+20*pow(descent/1.6,2+parts.items[8])
	if key(KEY_F)>0:
		for cargo in planet.pickups:
			if cargo.position.distance_to(ship.position)<=parts.reach():
				cargo.position = cargo.position.move_toward(ship.position,dt*25)
				if cargo.position.distance_to(ship.position)<1.8:
					planet.pickups.erase(cargo)
					cargo.queue_free()
					salvage += 1
					ship.hull = minf(ship.hull+24,100)
					story.cue("salvage")
					say("SALVAGE   +1   /   Hull repaired",1.3)
					break
	if ship.position.distance_to(planet.anchor.position)<21 and battle.targets.is_empty():
		if not scanned:
			scanned = true
			story.cue("scan")
		help_text = "E   Link Anchor Resonator      M   Chart"

func link_anchor() -> void:
	if ship.position.distance_to(planet.anchor.position)>21:
		say("Move within 21 m of the resonator")
	elif not battle.targets.is_empty():
		say("Clear the Compliance patrol first")
	else:
		if story.stage!="anchors" or story.choices.size()!=planet.id:
			say(story.objective())
		elif planet.id==4:
			story.finish()
			checkpoint()
			panel = "ending"
		else:
			panel = "choice"

func checkpoint() -> void:
	if transient or mode=="intro": return
	if not Save.write_save(Save.encode(story,parts,look,salvage,sync_index)):
		say("Could not write checkpoint",5)

func setup_campaign() -> void:
	for member in ship.crew:
		member.visible = false
	yard.opened = story.stage!="garage"
	yard.revealed = story.stage in ["vault","anchors","finished"]
	yard.wrecked = story.wrecked
	yard.screen.text = "NEWS  /  81\n"+story.news
	yard.spots["Breakfast"] = Vector3(-5,0,-10.6)
	for i in story.guests.size():
		yard.npc(story.guests[i],Vector3(0.5+i*1.2,0,-8.3))
	var cloth := Art.new()
	cloth.tube(Vector3.ZERO,Vector3.UP*1.81,0.85,Color("899cd5"),0.53,9)
	tarp = cloth.make(yard,yard.spots.Tarp)
	benny = yard.npc("Benny",yard.spots.Tarp)
	yard.spots.erase("Benny")
	refresh_benny()

func refresh_benny() -> void:
	tarp.visible = story.stage in ["garage","wake"]
	benny.visible = not tarp.visible
	benny.mood = {"wifi":"scanning","plaza":"rogue","patch":"dizzy"}.get(story.stage,"friendly")
	if story.stage in ["plaza","patch"]:
		benny.position = Yard.PLAZA+Vector3(0,0,-6)
		yard.spots["Tarp"] = benny.position
		benny.rotation.y = PI
	else:
		benny.position = Vector3(14,0,-2.6)
		yard.spots["Tarp"] = benny.position
		benny.rotation.y = 0

func advance(stage: String, event := "") -> void:
	story.stage = stage
	if event!="": story.cue(event,true)
	refresh_benny()
	checkpoint()

func arena(dt: float) -> void:
	var p := walker.position+Vector3.UP
	if story.stage!="plaza" or p.distance_to(Yard.PLAZA)>27:
		walker.force_field.visible = false
		return
	if battle.targets.is_empty():
		battle.spawn(Yard.PLAZA+Vector3(0,2.4,4),true,22)
		story.cue("boss")
	ship.step(dt,0,0,0,false,Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	walker.force_field.visible = ship.guarded
	help_text = "VR GOO    /    LMB   Pulse      RMB   Hex shield      A D   Dodge"
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and ship.cooldown<=0:
		battle.fire(p,battle.targets[0].position-p)
		sound.play("zap")
		ship.cooldown = 0.26
	if battle.tick(dt,p,false):
		sound.play("hurt" if ship.damage(24) else "pop")
	if ship.hull<=0:
		ship.hull = 100
		walker.position = Vector3(2,0,25)
		say("Try again. The shield needs time to recharge.")
	elif battle.targets.is_empty():
		yard.wrecked = true
		story.wrecked = true
		story.suspicion += 17
		walker.force_field.visible = false
		advance("patch","patch")

func commit_branch(index: int) -> void:
	if not story.choose(story.choices.size(),index): return
	panel = ""
	story.stage = "anchors"
	if mode=="home":
		yard.screen.text = "NEWS  /  81\n"+story.news
		yard.npc(story.guests.back(),Vector3(0.5,0,-8.3))
	say(story.objective()+"   /   "+("Return to the launch pad" if mode=="home" else "M   Chart"),5)
	checkpoint()

func campaign_goal() -> Vector3:
	match story.stage:
		"garage": return Yard.DOOR
		"wake","wifi","patch": return benny.position
		"plaza": return Yard.PLAZA
		"shelf": return Yard.LIFT
		"vault": return Yard.VAULT if walker.position.y<0 else Yard.LIFT
	return yard.spots["Return lift"] if walker.position.y<0 else yard.spots.Launch
