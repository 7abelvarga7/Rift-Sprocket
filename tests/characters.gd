extends RefCounted
## Guard the rig interfaces used by gameplay, generated geometry, and shared resources.
const Actor = preload("res://scripts/cast.gd")
const Budget = preload("res://tests/budget.gd")

func run(parent: Node, assert_ok: Callable) -> void:
	var heights := {}
	var widest := 0.0
	var narrowest := 10.0
	var peak_triangles := 0
	for who in ["Alex","Otto","Toby","Maya","Claire","Greg","Benny","Clerk"]:
		var actor := Actor.new()
		parent.add_child(actor)
		actor.build(who)
		assert_ok.call(Budget.batches(actor)==11,"Characters / eleven batched surfaces for "+who)
		assert_ok.call(actor.limbs.size()==4 and actor.joints.size()==4,"Characters / cutscene limb contract for "+who)
		assert_ok.call(actor.limbs[0].position.y<actor.limbs[1].position.y and actor.limbs[0].position.x<0 and actor.limbs[2].position.x>0,"Characters / authored limb ordering for "+who)
		var vertices := inspect_meshes(actor)
		assert_ok.call(vertices.valid and vertices.triangles<18000,"Characters / finite bounded generated geometry for "+who)
		peak_triangles = maxi(peak_triangles,vertices.triangles)
		if who not in ["Benny","Clerk"]:
			heights[actor.stature] = true
			widest = maxf(widest,actor.torso.mesh.get_aabb().size.x)
			narrowest = minf(narrowest,actor.torso.mesh.get_aabb().size.x)
		actor.head.rotation = Vector3(-0.25,0.8,0.1)
		actor.animate(0.2,4.5)
		assert_ok.call(actor.head.rotation.is_equal_approx(Vector3(-0.25,0.8,0.1)),"Characters / authored head pose survives animation for "+who)
		actor.pose_seated()
		actor.animate(0.2,0)
		assert_ok.call(is_equal_approx(actor.limbs[0].rotation.x,-PI/2) and is_equal_approx(actor.joints[0].rotation.x,PI/2),"Characters / knees bend in persistent seat pose for "+who)
		actor.pose_seated(false)
		actor.airborne = true
		actor.animate(0.2,4.5)
		assert_ok.call(actor.joints[0].rotation.x>0.3 and actor.joints[1].rotation.x<0,"Characters / tucked airborne pose for "+who)
		actor.scale = Vector3.ONE*0.63
		actor.build(who)
		assert_ok.call(actor.scale.is_equal_approx(Vector3.ONE*0.63) and actor.get_child_count()==1 and Budget.batches(actor)==11,"Characters / rebuild preserves caller scale without duplicate rig for "+who)
		actor.free()
	assert_ok.call(heights.size()==6 and widest>narrowest*1.15,"Characters / distinct main cast stature and body silhouettes")
	var first := Actor.new()
	var second := Actor.new()
	parent.add_child(first)
	parent.add_child(second)
	first.build("Alex",1)
	second.build("Alex",1)
	assert_ok.call(first.torso.mesh==second.torso.mesh and first.head_model.mesh==second.head_model.mesh,"Characters / repeated cast shares generated meshes")
	assert_ok.call(first.eyes.mesh==second.eyes.mesh,"Characters / repeated cast shares expression meshes")
	second.build("Alex",2)
	assert_ok.call(first.torso.mesh!=second.torso.mesh and Actor.coat("Alex",1)!=Actor.coat("Alex",2),"Characters / outfit remains visibly distinct")
	var neutral := first.eyes.mesh
	first.talking = true
	first.phase = 0
	first.animate(0.05,0)
	assert_ok.call(first.eyes.mesh!=neutral and Budget.batches(first)==11,"Characters / talking expression swaps a shared mesh without adding draws")
	assert_ok.call(Actor.face(false,"friendly",0)==Actor.face(false,"friendly",0),"Characters / UI portrait API stays cached")
	assert_ok.call(Actor.coat("Alex",-1)==Actor.coat("Alex",3),"Characters / appearance index wraps safely")
	emotions_and_gaze(first,assert_ok)
	grounding(first,assert_ok)
	portraits(assert_ok)
	first.free()
	second.free()
	print("Character peak triangles: ",peak_triangles,"; eleven surfaces per actor")

func inspect_meshes(node: Node) -> Dictionary:
	var result := {"valid":true,"triangles":0}
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				result.valid = result.valid and point.is_finite()
			for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
				result.valid = result.valid and normal.is_finite() and normal.length_squared()>0.9
			result.triangles += arrays[Mesh.ARRAY_INDEX].size()/3
	for child in node.get_children():
		var sample := inspect_meshes(child)
		result.valid = result.valid and sample.valid
		result.triangles += sample.triangles
	return result

func emotions_and_gaze(actor: Node3D, check: Callable) -> void:
	actor.talking = false
	actor.phase = 0
	var faces := {}
	for emotion in ["neutral","happy","worried","surprised"]:
		actor.set_expression(emotion)
		faces[actor.eyes.mesh] = true
		check.call(actor.expression==emotion and Budget.batches(actor)==11,"Characters / "+emotion+" is applied without adding geometry instances")
	check.call(faces.size()==4,"Characters / four conversation emotions have distinct modeled features")
	actor.set_expression("invalid")
	check.call(actor.expression=="neutral","Characters / unknown emotions safely return to neutral")
	var neutral: Mesh = actor.eyes.mesh
	actor.phase = 3.45+float(absi(actor.who.hash())%6)*0.13-0.05
	actor.animate(0,0)
	check.call(actor.eyes.mesh!=neutral,"Characters / a natural blink changes the visible eye geometry")
	actor.phase = 0
	actor.talking = true
	var speech_shapes := {}
	for phase in [0.0,0.1,0.3]:
		actor.phase = phase
		actor.animate(0,0)
		speech_shapes[actor.eyes.mesh] = true
	check.call(speech_shapes.size()==3,"Characters / speech cycles through closed, half-open and open mouth shapes")
	actor.talking = false
	actor.head.rotation = Vector3(0.11,0.38,-0.07)
	actor.look_toward(actor.head.to_global(Vector3(5,2,4)),1)
	for i in 60: actor.animate(1.0/60,0)
	check.call(actor.head_model.rotation.y>0.1 and actor.head_model.rotation.y<=0.441 and actor.head_model.rotation.x<0,"Characters / gaze follows a nearby conversation partner with bounded neck movement")
	check.call(actor.head.rotation.is_equal_approx(Vector3(0.11,0.38,-0.07)),"Characters / conversational gaze preserves the authored head pivot")
	actor.clear_gaze()
	for i in 60: actor.animate(1.0/60,0)
	check.call(absf(actor.head_model.rotation.y)<0.005,"Characters / ending a conversation smoothly releases head gaze")
	actor.look_toward(actor.head.to_global(Vector3(0,0,-4)),1)
	for i in 20: actor.animate(1.0/60,0)
	check.call(absf(actor.head_model.rotation.y)<0.005,"Characters / a target behind the character cannot twist its head backwards")
	actor.clear_gaze()

func grounding(actor: Node3D, check: Callable) -> void:
	actor.head.rotation = Vector3.ZERO
	actor.scale = Vector3.ONE
	actor.pose_seated(false)
	actor.airborne = false
	for speed in [0.0,5.4,8.9]:
		var planted := true
		for frame in 48:
			actor.animate(1.0/30,speed)
			var lowest := INF
			for leg in [0,2]:
				var mesh: Mesh = actor.joints[leg].mesh
				var transform: Transform3D = actor.global_transform.affine_inverse()*actor.joints[leg].global_transform
				for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: lowest = minf(lowest,(transform*point).y)
			planted = planted and lowest>=-0.002 and lowest<0.012
		check.call(planted,"Characters / actual shoe geometry stays grounded at speed %.1f"%speed)

func portraits(check: Callable) -> void:
	var identities := {}
	for who in ["Alex","Otto","Toby","Maya","Claire","Greg","Benny"]:
		var texture := Actor.portrait(who,"neutral",0)
		var img := texture.get_image()
		identities[hash(img.get_data())] = true
		check.call(img.get_size()==Vector2i(256,256) and img.get_pixel(0,0).a==0 and img.get_pixel(128,128).a>0.9,"Characters / "+who+" portrait has a transparent margin and visible face")
		check.call(texture==Actor.portrait(who,"neutral",0),"Characters / "+who+" portrait is reused from cache")
	check.call(identities.size()==7,"Characters / principal cast and robot have distinct dialogue portraits")
	var emotions := {}
	for emotion in ["neutral","happy","worried","surprised"]:
		emotions[hash(Actor.portrait("Alex",emotion,0).get_image().get_data())] = true
	check.call(emotions.size()==4,"Characters / dialogue portraits show all four conversation emotions")
	check.call(hash(Actor.portrait("Benny","rogue",0).get_image().get_data())!=hash(Actor.portrait("Benny","scanning",0).get_image().get_data()),"Characters / robot portrait status colors remain distinct")
