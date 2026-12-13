extends RefCounted
## Regressions for camera clearance, stopped motion, rebuilding and modal pause.
const Save = preload("res://scripts/checkpoint.gd")
const Story = preload("res://scripts/episodes.gd")
const Parts = preload("res://scripts/parts.gd")

func press(g: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	g._unhandled_input(event)

func run(g: Node, check: Callable) -> void:
	g.set_physics_process(false)
	g.playground.active = false
	g.panel = ""
	g.home()
	var w: Node3D = g.walker
	w.position = Vector3(5,0,17)
	w.pitch = -0.5
	w.step(0,Vector2.ZERO,false,false,g.yard,g.camera)
	check.call(g.camera.position.y>=0.24,"camera stays above outdoor ground at lowest pitch")
	w.position = Vector3(23,-12,-14)
	w.step(0,Vector2.ZERO,false,false,g.yard,g.camera)
	check.call(g.camera.position.y>=-11.76 and g.camera.position.y< -6.6,"camera keeps basement floor and ceiling clearance")
	# The shutter remains a camera obstacle while its opening animation runs.
	g.yard.opened = true
	g.yard.gate.position = g.Yard.DOOR+Vector3.UP*2.5
	g.yard.gate.visible = true
	var limited: Vector3 = g.yard.camera_limit(Vector3(19,1.47,4),Vector3(19,1.47,0))
	check.call(limited.z>2.2,"opening shutter still blocks the camera")
	w.position = Vector3(-3.9,0,-1)
	w.yaw = 0
	w.reset_motion()
	var before: Vector3 = w.position
	w.step(1.0/60,Vector2.UP,false,false,g.yard,g.camera)
	check.call(w.position.is_equal_approx(before) and not w.moving,"blocked movement stops stride and footsteps")
	w.position = Vector3(3,0,14)
	w.reset_motion()
	var left_floor := false
	for i in 120:
		w.step(1.0/60,Vector2.ZERO,false,true,g.yard,g.camera)
		left_floor = left_floor or w.position.y>0.1
	check.call(left_floor and is_zero_approx(w.position.y),"held jump lands without repeatedly jumping")
	w.step(1.0/60,Vector2.ZERO,false,false,g.yard,g.camera)
	w.step(1.0/60,Vector2.ZERO,false,true,g.yard,g.camera)
	check.call(w.position.y>0 and w.velocity_y>0,"releasing and pressing jump starts the next jump")
	check.call(w.avatar.airborne,"jump drives the airborne character pose")
	w.reset_motion()
	check.call(is_zero_approx(w.velocity_y) and not w.moving and not w.jump_held and not w.avatar.airborne,"teleports reset inherited motion")
	var old_avatar: Node3D = w.avatar
	w.build(1)
	check.call(old_avatar.get_parent()==null and w.avatar.get_parent()==w,"outfit rebuild detaches the previous model immediately")
	var old_ship: Node3D = g.ship
	g.rebuild_ship()
	check.call(old_ship.get_parent()==null and g.ship.get_parent()==g.world,"ship rebuild removes the old geometry in the same frame")
	g.ship.step(0.25,0,0,0,false,false)
	var crew_seated := true
	for i in g.ship.crew.size():
		var actor: Node3D = g.ship.crew[i]
		crew_seated = crew_seated and actor.seated and is_equal_approx(actor.limbs[0].rotation.x,-PI/2)
		check.call(is_equal_approx(actor.head.rotation.y,PI if i!=1 else 0.0),"seated crew animation preserves head orientation %d"%i)
	check.call(crew_seated,"ship crew retain a seated pose while animated")
	for previous: String in ["choice","ending"]:
		g.panel = previous
		press(g,KEY_ESCAPE)
		check.call(g.panel=="pause","Escape opens pause from "+previous)
		g._process(0)
		check.call(g.sound.paused,"pause suspends the sound bed")
		press(g,KEY_ESCAPE)
		check.call(g.panel==previous,"resuming preserves the "+previous+" panel")
	g.panel = ""
	g._process(0)
	check.call(not g.sound.paused,"audio resumes with the game")
	saves(check)

func write_raw(path: String, text: String) -> bool:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file: return false
	file.store_string(text)
	file.close()
	return true

func saves(check: Callable) -> void:
	# Unique disposable paths keep the player's real checkpoint and concurrent
	# verification processes completely separate.
	var path := "user://core_checkpoint_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var story := Story.new()
	var parts := Parts.new()
	var first := Save.encode(story,parts,0,7,0)
	var decoded: Dictionary = JSON.parse_string(first)
	for version: Variant in [2,1.5,true,"1",null]:
		decoded.version = version
		check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject unsupported checkpoint version "+str(version))
	decoded.version = 1
	decoded.look = true
	check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject boolean appearance index")
	decoded.look = 0
	decoded.salvage = 1.5
	check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject fractional salvage count")
	decoded.salvage = 7
	decoded.parts[0] = 99
	check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject invalid installed ship part")
	decoded.parts[0] = 0
	decoded.stage = "anchors"
	for flag: Variant in [true,1,null,{},[]]:
		decoded.flags = [flag]
		check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject invalid choice flag type "+str(typeof(flag)))
	decoded.stage = true
	check.call(Save.decode(JSON.stringify(decoded)).is_empty(),"reject non-text checkpoint stage")
	check.call(Save.write_save(first,path),"write initial checkpoint")
	story.stage = "wake"
	var second := Save.encode(story,parts,1,12,1)
	check.call(Save.write_save(second,path),"replace checkpoint atomically")
	var loaded := Save.read_save(path)
	check.call(loaded.get("salvage")==12 and loaded.get("look")==1,"read the latest valid checkpoint")
	check.call(FileAccess.get_file_as_string(path+".bak")==first,"replacement preserves previous valid checkpoint")
	check.call(write_raw(path,"{\"version\":1,"),"simulate interrupted checkpoint write")
	loaded = Save.read_save(path)
	check.call(loaded.get("salvage")==7 and loaded.get("look")==0,"truncated primary checkpoint recovers the previous valid save")
	var third := Save.encode(story,parts,2,20,2)
	check.call(Save.write_save(third,path),"recover by writing a new valid checkpoint")
	check.call(FileAccess.get_file_as_string(path+".bak")==first,"corrupt primary never overwrites the good backup")
	check.call(not Save.write_save("{broken",path) and FileAccess.get_file_as_string(path)==third,"reject invalid replacement without changing saved progress")
	var blocked := DirAccess.make_dir_absolute(path+".tmp")==OK
	check.call(blocked,"simulate an unavailable temporary save path")
	if blocked:
		check.call(not Save.write_save(second,path) and FileAccess.get_file_as_string(path)==third,"failed temporary write preserves the current checkpoint")
		DirAccess.remove_absolute(path+".tmp")
	DirAccess.remove_absolute(path)
	loaded = Save.read_save(path)
	check.call(loaded.get("salvage")==7,"missing primary can still load the backup")
	check.call(write_raw(path+".bak","not a checkpoint") and Save.read_save(path).is_empty(),"unusable saves return no progress without inventing values")
	for candidate: String in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(candidate): DirAccess.remove_absolute(candidate)
