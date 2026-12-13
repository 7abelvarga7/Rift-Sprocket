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
var selected := 0
var explore_selected := 0
var explore_return := ""
var salvage := 0
var scanned := false
var descent := 0.0
const Save = preload("res://scripts/checkpoint.gd")
const Synth = preload("res://scripts/synth.gd")
const Actor = preload("res://scripts/cast.gd")
const Controls = preload("res://scripts/controls.gd")
const Mission = preload("res://src/missions/sprocket_caper/mission.gd")
const SETTINGS_PATH := "user://display_settings.cfg"
var sound := Synth.new()
var controls := Controls.new()
var mission: Mission
var benny: Actor
var tarp: Node3D
var campaign_active := false
const Playground = preload("res://src/playground/playground.gd")
var playground: Playground
var camera := Camera3D.new()
var env := Environment.new()
var hud := Overlay.new()
var world: Node3D
var ship: Ship
var battle: Combat
var transient := DisplayServer.get_name()=="headless"
var mode := "home"
var panel := ""
var pause_return := ""
var title := "OAKHAVEN"
var help_text := ""
var notice := ""
var notice_time := 0.0
var timer := 60.0
var sync_index := 0
var profile := false
var clock := 0.0
var settings_selected := 0
var choice_selected := 0
var fullscreen := false
var controller_cursor := Vector2.ZERO
var camera_orbit := Vector2.ZERO
var input_context := ""
var dialogue_world := 0
var dialogue_cast: Array[Actor] = []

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
	playground = Playground.new(self)
	mission = Mission.new(self)
	home()
	load_display_settings()
	apply_sync()
	Input.joy_connection_changed.connect(controller_connection_changed)

func apply_sync() -> void:
	var modes := [DisplayServer.VSYNC_ENABLED,DisplayServer.VSYNC_ADAPTIVE,DisplayServer.VSYNC_DISABLED]
	DisplayServer.window_set_vsync_mode(modes[sync_index])

func controller_connection_changed(id: int, connected: bool) -> void:
	if not connected and controls.device==id:
		controls.clear_controller()
		if is_instance_valid(walker): walker.reset_motion()

func load_display_settings() -> void:
	if transient: return
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH)!=OK: return
	var saved: Variant = config.get_value("display","fullscreen",false)
	if typeof(saved)==TYPE_BOOL:
		fullscreen = saved
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	var saved_sync: Variant = config.get_value("display","vsync",sync_index)
	if typeof(saved_sync)==TYPE_INT and saved_sync>=0 and saved_sync<3: sync_index = saved_sync

func save_display_settings() -> void:
	if transient: return
	var config := ConfigFile.new()
	config.set_value("display","fullscreen",is_fullscreen())
	config.set_value("display","vsync",sync_index)
	if config.save(SETTINGS_PATH)!=OK: say("Display settings could not be saved.")

func is_fullscreen() -> bool:
	if DisplayServer.get_name()=="headless": return fullscreen
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	fullscreen = not is_fullscreen()
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	save_display_settings()
	hud.queue_redraw()

func settings_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = [
		{"id":"resume","title":"Resume","value":"Return to the game"},
		{"id":"fullscreen","title":"Fullscreen","value":"On" if is_fullscreen() else "Off"},
		{"id":"vsync","title":"VSync","value":["On","Adaptive","Off"][sync_index]},
		{"id":"locations","title":"Destinations","value":"Free exploration"}]
	if mission.active: items.append({"id":"reset","title":"Restart checkpoint","value":"The Great Sprocket Caper"})
	elif playground.active: items.append({"id":"reset","title":"Reset this location","value":"Restart its activities"})
	if mode in ["home","flight"] and story.stage in ["anchors","finished"]:
		items.append({"id":"chart","title":"Rift chart","value":"Benny's adventure"})
	items.append({"id":"diagnostics","title":"Performance overlay","value":"On" if profile else "Off"})
	items.append({"id":"quit","title":"Quit","value":"Close the game"})
	return items

func activate_setting(id: String) -> void:
	match id:
		"resume":
			panel = pause_return
			pause_return = ""
		"fullscreen": toggle_fullscreen()
		"vsync":
			sync_index = (sync_index+1)%3
			apply_sync()
			save_display_settings()
			checkpoint()
		"locations": open_exploration()
		"reset":
			panel = ""
			pause_return = ""
			if mission.active: mission.reset_current_checkpoint()
			else: playground.reset_location()
		"chart": open_map()
		"diagnostics": profile = not profile
		"quit":
			checkpoint()
			save_display_settings()
			get_tree().quit()
	controls.gate_held()

func force_pause() -> void:
	if panel=="pause": activate_setting("resume")
	else:
		pause_return = panel
		panel = "pause"
		settings_selected = 0
		controls.gate_held()

func advance_dialogue() -> void:
	if not story.has_dialogue(): return
	story.advance_dialogue()
	controls.gate_held()
	if story.has_dialogue(): sound.play("chirp")
	elif mission: mission.on_dialogue_finished()
	sync_input_context()

func say(line: String, seconds := 3.5) -> void:
	notice = line
	notice_time = seconds

func reset_world(sky: Color, clouds := true) -> void:
	camera_orbit = Vector2.ZERO
	dialogue_cast.clear()
	dialogue_world = 0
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

func deactivate_playground() -> void:
	if playground:
		playground.active = false
		playground.stop = 0
		playground.activity = ""
		playground.drawing = false
		playground.set_piece = null

func home() -> void:
	deactivate_playground()
	mode = "home"
	panel = ""
	pause_return = ""
	explore_return = ""
	focus = ""
	title = "OAKHAVEN"
	camera.fov = 62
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
	help_text = "WASD   Walk     Mouse   Look     Shift   Run     Space   Jump     M   Explore"
	say("Oakhaven   /   M   Free exploration",4)
	setup_campaign()
	if mission: mission.decorate_home()
	sync_input_context()

func key(code: Key) -> float:
	return controls.key_value(code,control_context())

func control_context() -> String:
	if mode=="flight": return "flight"
	if playground and playground.active:
		if playground.activity in ["van","truck","pickup","cruise"]: return "vehicle"
		if playground.activity=="rings": return "rings"
	return "walk"

func primary_pressed() -> bool:
	return controls.primary_pressed()

func secondary_pressed() -> bool:
	return controls.secondary_pressed()

func fly(dt: float) -> void:
	var throttle := key(KEY_W)-key(KEY_S)
	var vel := ship.step(dt,throttle,key(KEY_D)-key(KEY_A),key(KEY_SPACE)-key(KEY_CTRL),key(KEY_SHIFT)>0,secondary_pressed())
	var next := ship.position + vel*dt
	next.z = clampf(next.z,-325,325)
	next.y = clampf(next.y,2.2,96)
	var canyon := planet.id==1
	if not canyon:
		next.z = clampf(next.z,-141,141)
		next.x = clampf(next.x,-119,119)
		for obstacle in planet.obstacles:
			if next.distance_to(obstacle)<5:
				next = obstacle+(next-obstacle).normalized()*5.1
				if ship.damage(9) and not mission.flight_active(): story.cue("crash")
	var center := Gorge.river(next.z)
	if canyon and absf(next.x-center)>28 and next.y<53:
		next.x = center+signf(next.x-center)*28
		if ship.damage(8) and not mission.flight_active():
			story.cue("crash")
	next.x = clampf(next.x,-180,180)
	ship.position = next
	var facing := Vector3.FORWARD.rotated(Vector3.UP,ship.heading)
	if primary_pressed() and ship.cooldown<=0:
		var enemy := battle.nearest(next,facing)
		battle.fire(next,enemy.position-next if enemy else facing,false,1+parts.items[7])
		sound.play("zap")
		ship.cooldown = 0.23
	if battle.tick(dt,next,true):
		sound.play("hurt" if ship.damage(11) else "pop")
		say("Hold LT / right mouse to shield incoming fire.",1.6)
	if ship.hull<=0:
		ship.hull = 100
		ship.energy = 100
		say("Spare hull fitted. Flight restored.",2.5)
	camera.position = next-facing.rotated(Vector3.UP,camera_orbit.x)*11+Vector3.UP*(5.1+parts.items[0]*2.4+camera_orbit.y*4)
	camera.look_at(next+facing*4+Vector3.UP*1.3)

func _unhandled_input(event: InputEvent) -> void:
	handle_input(event)
	sync_input_context()

func handle_input(event: InputEvent) -> void:
	var fresh := controls.observe(event)
	if event is InputEventJoypadMotion: return
	if event is InputEventJoypadButton:
		if not fresh: return
		if event.button_index==JOY_BUTTON_START:
			force_pause()
			controls.consume(event)
			return
		var in_menu := panel!="" or story.has_dialogue() or (playground.active and playground.drawing)
		var code := Controls.button_key(event.button_index,in_menu)
		if panel=="" and not story.has_dialogue() and playground.active and playground.activity=="silence":
			match event.button_index:
				JOY_BUTTON_DPAD_LEFT: code = KEY_1
				JOY_BUTTON_DPAD_UP: code = KEY_2
				JOY_BUTTON_DPAD_RIGHT: code = KEY_3
		if code==KEY_NONE: return
		var translated := InputEventKey.new()
		translated.physical_keycode = code
		translated.pressed = true
		route_input(translated,event)
		return
	route_input(event,event)

func route_input(event: InputEvent, source: InputEvent) -> void:
	var pressed: bool = event is InputEventKey and event.pressed and not event.echo
	if pressed:
		if event.physical_keycode==KEY_ENTER and event.alt_pressed:
			toggle_fullscreen()
			controls.consume(source)
			return
		if event.physical_keycode in [KEY_M,KEY_F3] and panel=="" and playground.active and playground.activity=="silence":
			playground.rules.answer(0)
		if event.physical_keycode==KEY_F3:
			profile = not profile
			return
		if event.physical_keycode==KEY_M:
			if panel=="explore": close_exploration()
			else: open_exploration()
			controls.consume(source)
			return
	# Read every line before its choices. Menus may open and close without losing it.
	if story.has_dialogue() and panel in ["","choice","ending"]:
		if pressed and event.physical_keycode==KEY_ESCAPE:
			force_pause()
		elif (pressed and event.physical_keycode in [KEY_ENTER,KEY_SPACE]) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
			advance_dialogue()
			controls.consume(source)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and panel!="":
		var action: String = hud.menu_action_at(event.position)
		if action!="": activate_menu_action(action)
		controls.consume(source)
		return
	if panel!="":
		if pressed: menu_key(event.physical_keycode)
		return
	if mission.key_event(event): return
	if playground.active and playground.key_event(event): return
	if event is InputEventMouseMotion and mode=="home":
		walker.yaw -= event.relative.x*0.003
		walker.pitch = clampf(walker.pitch+event.relative.y*0.003,-0.5,1.12)
	if not pressed: return
	match event.physical_keycode:
		KEY_ESCAPE: force_pause()
		KEY_R:
			if mode in ["home","flight"] and story.stage in ["anchors","finished"]: open_map()
		KEY_E:
			if mode=="flight" and not mission.flight_active(): link_anchor()
			if mode=="home" and focus!="": use_spot()

func menu_key(code: Key) -> void:
	if code==KEY_ESCAPE:
		if panel=="explore": close_exploration()
		elif panel=="pause": activate_setting("resume")
		elif panel in ["choice","ending"]: force_pause()
		else:
			if panel=="designer": checkpoint()
			panel = ""
			controls.gate_held()
		return
	sound.play("click")
	match panel:
		"pause":
			var items := settings_items()
			match code:
				KEY_UP, KEY_W: settings_selected = posmod(settings_selected-1,items.size())
				KEY_DOWN, KEY_S: settings_selected = posmod(settings_selected+1,items.size())
				KEY_ENTER, KEY_SPACE: activate_setting(items[settings_selected].id)
				KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D:
					if items[settings_selected].id in ["fullscreen","vsync"]: activate_setting(items[settings_selected].id)
				KEY_V: activate_setting("vsync")
				KEY_Q: activate_setting("quit")
		"explore":
			match code:
				KEY_UP, KEY_W, KEY_LEFT, KEY_A: explore_selected = posmod(explore_selected-1,Playground.NAMES.size())
				KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D: explore_selected = posmod(explore_selected+1,Playground.NAMES.size())
				KEY_ENTER, KEY_SPACE: explore_destination(explore_selected)
		"map":
			match code:
				KEY_UP, KEY_W: selected = posmod(selected-1,5)
				KEY_DOWN, KEY_S: selected = posmod(selected+1,5)
				KEY_ENTER, KEY_SPACE: travel(selected)
		"choice":
			match code:
				KEY_UP, KEY_W, KEY_LEFT, KEY_A: choice_selected = 0
				KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D: choice_selected = 1
				KEY_ENTER, KEY_SPACE: commit_branch(choice_selected)
				KEY_1, KEY_2: commit_branch(code-KEY_1)
		"ending":
			if code in [KEY_ENTER,KEY_SPACE]: travel(0)
		"designer": designer_key(code)

func activate_menu_action(action: String) -> void:
	var fields := action.split(":")
	match fields[0]:
		"setting": activate_setting(fields[1])
		"explore": explore_destination(int(fields[1]))
		"map": travel(int(fields[1]))
		"choice": commit_branch(int(fields[1]))
		"home": travel(0)
		"designer":
			panel = ""
			checkpoint()
	controls.gate_held()

func current_input_context() -> String:
	return mode+"/"+panel+"/"+str(story.has_dialogue())+"/"+(playground.activity+str(playground.drawing) if playground.active else "")

func sync_input_context() -> void:
	var context := current_input_context()
	if context==input_context: return
	controls.gate_held()
	input_context = context
	camera_orbit = Vector2.ZERO

func controller_tick(dt: float) -> void:
	var aim := controls.look_axis()
	if playground.active and playground.drawing:
		var rect: Rect2 = playground.chalk_rect()
		if not rect.has_point(controller_cursor): controller_cursor = rect.get_center()
		var cursor_axis := controls.move_axis()+aim
		controller_cursor = (controller_cursor+cursor_axis.limit_length(1)*dt*650).clamp(rect.position+Vector2(2,2),rect.end-Vector2(2,2))
		if controls.trigger(JOY_AXIS_TRIGGER_RIGHT)>0.05:
			playground.draw_at(controller_cursor)
		elif controls.using_controller: playground.last = Vector2(-1,-1)
		return
	if playground.active and playground.activity=="rings":
		playground.aim = (playground.aim+aim*dt*1.35).limit_length(1.42)
	elif mode=="home" or (playground.active and playground.activity=="walk"):
		walker.yaw -= aim.x*dt*2.8
		walker.pitch = clampf(walker.pitch+aim.y*dt*1.8,-0.5,1.04)
	elif mode=="flight" or (playground.active and playground.activity in ["van","truck","pickup","cruise"]):
		camera_orbit.x = clampf(camera_orbit.x-aim.x*dt*2.0,-1.25,1.25)
		camera_orbit.y = clampf(camera_orbit.y+aim.y*dt, -0.65,0.9)

func controller_vehicle_camera() -> void:
	if not playground.active or playground.activity not in ["van","truck","pickup","cruise"]: return
	if camera_orbit.length_squared()<0.0001: return
	var car: Node3D = playground.set_piece.car
	var aim := car.position+Vector3.UP*1.2
	var offset := camera.position-aim
	camera.position = aim+offset.rotated(Vector3.UP,camera_orbit.x)+Vector3.UP*camera_orbit.y*4
	camera.look_at(aim)

func collect_dialogue_cast(node: Node) -> void:
	if node is Actor: dialogue_cast.append(node)
	for child in node.get_children(): collect_dialogue_cast(child)

func presentation_tick(dt: float) -> void:
	if mission.active:
		mission.animate_dialogue(dt)
		return
	if dialogue_world!=world.get_instance_id():
		dialogue_world = world.get_instance_id()
		dialogue_cast.clear()
		collect_dialogue_cast(world)
	for actor in dialogue_cast:
		if not is_instance_valid(actor): continue
		actor.talking = story.speaker.contains(actor.who)
		actor.animate(dt,0)

func _physics_process(dt: float) -> void:
	hud.queue_redraw()
	var context := current_input_context()
	if context!=input_context:
		input_context = context
		camera_orbit = Vector2.ZERO
	if panel!="":
		var direction := controls.menu_step(dt)
		if direction!=Vector2i.ZERO:
			var code: Key = (KEY_DOWN if direction.y>0 else KEY_UP) if direction.y!=0 else (KEY_RIGHT if direction.x>0 else KEY_LEFT)
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.pressed = true
			route_input(event,event)
		if story.has_dialogue() and panel in ["choice","ending"]:
			clock += dt
			presentation_tick(dt)
		return
	clock += dt
	story.tick(dt)
	if story.has_dialogue():
		presentation_tick(dt)
		return
	controller_tick(dt)
	if mode=="playground":
		notice_time -= dt
		playground.tick(dt)
		controller_vehicle_camera()
		mission.tick(dt)
		sync_input_context()
		return
	var at_home := mode=="home"
	var ambience := ("garage" if walker.position.distance_to(Yard.BAY)<10 else "") if at_home else "jet"
	sound.ambient(ambience,ship.speed,at_home and walker.moving,dt)
	notice_time -= dt
	if mode=="transit": transit(dt)
	elif mode=="flight":
		if mission.flight_active(): planet.tick(dt,ship.position)
		else: mission_tick(dt)
		if not story.has_dialogue(): fly(dt)
	elif mode=="home":
		for person in yard.people: person.talking = false
		yard.tick(dt)
		walker.yaw += (key(KEY_LEFT)-key(KEY_RIGHT))*dt*2.2
		var axis := Vector2(key(KEY_D)-key(KEY_A),key(KEY_S)-key(KEY_W))
		walker.step(dt,axis,key(KEY_SHIFT)>0,key(KEY_SPACE)>0,yard,camera)
		update_hint()
		arena(dt)
	mission.tick(dt)
	sync_input_context()

func update_hint() -> void:
	focus = ""
	var closest := 3.1
	for id: String in yard.spots:
		var dist := walker.position.distance_to(yard.spots[id])
		if id=="Garage" and yard.opened: continue
		if id=="Tarp" and not yard.opened: continue
		if dist<closest:
			closest = dist
			focus = id
	help_text = "WASD   Walk     Mouse   Look     Shift   Run     Space   Jump     M   Explore     Esc   Menu"
	if focus!="":
		help_text = "E    /    "+action_name()+"     M   Explore"

func action_name() -> String:
	match focus:
		"Mission": return ("Replay" if mission.completed else ("Resume" if mission.suspended else "Start"))+" The Great Sprocket Caper"
		"Garage": return "Sneak into the garage"
		"Launch": return "Open rift chart" if story.stage in ["anchors","finished"] else "Explore a destination"
		"Tarp": return {"wake":"Uncover Benny","wifi":"Connect Wi-Fi","patch":"Patch Benny"}.get(story.stage,"Benny")
		"TV": return "Switch channel"
		"Wardrobe": return "Change outfit"
		"Shelf": return "Take lift down" if yard.revealed else "Slide tool rack"
		"Reset": return "Use neural reset"
		"Shipyard": return "Design ship"
	return focus

func use_spot() -> void:
	match focus:
		"Mission": mission.start_or_resume()
		"Garage":
			yard.opened = true
			if story.stage=="garage": advance("wake")
		"Tarp":
			mission.suspend()
			campaign_active = true
			match story.stage:
				"wake": advance("wifi","wake")
				"wifi": advance("plaza","wifi")
				"patch": advance("shelf","fixed")
				_: story.speak("Benny","Co-pilot online.")
		"Vault":
			if story.stage=="vault":
				story.cue("vault",true)
				panel = "choice"
			else: story.speak("Otto","Archive secured.")
		"Claire","Greg","Maya": story.cue("dinner",true)
		"Shelf":
			if story.stage not in ["shelf","vault","anchors","finished"]:
				say("Benny’s firmware holds the access key.")
				return
			if story.stage=="shelf": advance("vault")
			if yard.revealed:
				walker.position = Vector3(23,-12,-14)
				walker.yaw = 0
				walker.reset_motion()
			yard.revealed = true
		"Return lift":
			walker.position = Vector3(23,0,-11)
			walker.reset_motion()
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
			if story.stage in ["anchors","finished"]: open_map()
			else: open_exploration()
		"Shipyard": panel = "designer"
		"Drain": story.speak("Drain","Please stop looking. We pay rent.")
		"Dot": story.speak("Dot","Those clouds are on a subscription.")
		"Mayor": story.speak("Mayor","We cut the ribbon. The budget was inside.")
		"Pip": story.speak("Pip","The pie is fresh. Time is relative.")
		"Toby": story.speak("Toby","The garage is locked. Morally, at least.")
		"Otto": story.speak("Otto","I retired here because nobody looks twice.")
		"Local": story.speak("Local","My virtual lawn is finally paid off.")
		_: say("OAKHAVEN   /   "+focus)

func rebuild_ship() -> void:
	var p := ship.position
	world.remove_child(ship)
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
	sound.pause_audio(panel!="")
	if panel=="designer":
		spin += dt*0.45
		camera.position = ship.position+Vector3(0,3.1,9.1).rotated(Vector3.UP,spin)
		camera.look_at(ship.position+Vector3.UP*0.53)
		camera.h_offset = -2.6
	else:
		camera.h_offset = 0
	if DisplayServer.get_name()!="headless":
		var capture := panel=="" and not story.has_dialogue() and (mode=="home" or (mode=="playground" and not playground.drawing))
		var wanted := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode!=wanted:
			Input.mouse_mode = wanted

func open_map() -> void:
	panel = "map"
	selected = clampi(story.choices.size(),1,4) if mode=="home" else 0
	controls.gate_held()

func open_exploration() -> void:
	if panel=="explore": return
	if panel=="pause" and pause_return=="explore":
		panel = "explore"
		pause_return = ""
		controls.gate_held()
		return
	if panel=="designer": checkpoint()
	explore_return = panel
	explore_selected = playground.stop if playground.active else 0
	panel = "explore"
	controls.gate_held()

func close_exploration() -> void:
	panel = explore_return
	explore_return = ""
	controls.gate_held()

func explore_destination(destination: int) -> void:
	if destination<0 or destination>=Playground.NAMES.size(): return
	mission.suspend()
	checkpoint()
	panel = ""
	pause_return = ""
	explore_return = ""
	if destination==0: playground.leave()
	else: playground.enter(destination)
	controls.gate_held()

func travel(destination: int) -> void:
	mission.suspend()
	deactivate_playground()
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
	sync_input_context()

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

func arrive(destination: int, with_dialogue := true) -> void:
	deactivate_playground()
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
	if with_dialogue: story.cue(str(destination),true)
	help_text = "F   Tractor     LMB   Fire     RMB   Shield     E   Link anchor     R   Chart     M   Explore"
	fly(0)
	sync_input_context()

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
		help_text = "E   Link Anchor Resonator      R   Chart     M   Explore"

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
	if transient: return
	if not Save.write_save(Save.encode(story,parts,look,salvage,sync_index)):
		say("Could not write checkpoint",5)

func setup_campaign() -> void:
	for member in ship.crew:
		member.visible = false
	yard.opened = story.stage!="garage"
	yard.revealed = story.stage in ["vault","anchors","finished"]
	yard.wrecked = story.wrecked
	yard.screen.text = "NEWS  /  81\n"+story.news
	yard.spots["Mission"] = Mission.CONSOLE
	var console := Art.new()
	console.box(Vector3(0,0.64,0),Vector3(1.1,1.28,0.72),Color("3d5061"))
	console.box(Vector3(0,1.24,0),Vector3(1.28,0.2,0.88),Color("ffd365"))
	console.box(Vector3(0,1.52,-0.24),Vector3(0.94,0.51,0.14),Color("232839"))
	console.box(Vector3(0,1.52,-0.15),Vector3(0.76,0.34,0.06),Color("66f5e5"))
	console.make(yard,Mission.CONSOLE)
	yard.sign_text(Mission.CONSOLE+Vector3(0,2.5,0),"THE GREAT SPROCKET CAPER\nSTART / RESUME",0.007)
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
	ship.step(dt,0,0,0,false,secondary_pressed())
	walker.force_field.visible = ship.guarded
	help_text = "VR GOO    /    LMB   Pulse      RMB   Hex shield      A D   Dodge"
	if primary_pressed() and ship.cooldown<=0:
		battle.fire(p,battle.targets[0].position-p)
		sound.play("zap")
		ship.cooldown = 0.26
	if battle.tick(dt,p,false):
		sound.play("hurt" if ship.damage(24) else "pop")
	if ship.hull<=0:
		ship.hull = 100
		walker.position = Vector3(2,0,25)
		walker.reset_motion()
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
	say(story.objective()+"   /   "+("Return to the launch pad" if mode=="home" else "R   Chart"),5)
	checkpoint()

func campaign_goal() -> Vector3:
	match story.stage:
		"garage": return Yard.DOOR
		"wake","wifi","patch": return benny.position
		"plaza": return Yard.PLAZA
		"shelf": return Yard.LIFT
		"vault": return Yard.VAULT if walker.position.y<0 else Yard.LIFT
	return yard.spots["Return lift"] if walker.position.y<0 else yard.spots.Launch
