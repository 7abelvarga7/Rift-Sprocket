extends Node3D
## Original cast with cached meshes, modelled features and an eleven-surface rig.
const Art = preload("res://scripts/ink_mesh.gd")
const Tailor = preload("res://scripts/character_mesh.gd")
const Portrait = preload("res://scripts/character_portrait.gd")
const BLACK := Color("29283e")
const COATS := {"Alex":"ff6953","Otto":"ecac32","Toby":"24c3ba","Claire":"5368ba",
	"Greg":"eb8253","Maya":"bd69da","Mayor":"844394","Pip":"4ab6df","Dot":"e7c055",
	"Agent Claire":"304668","Benny":"f8e6bf","Clerk":"dfa9ee","Puck":"85dc99","Principal Finkler":"6c558b","Maren":"cc684f","Krell":"92a2ba","Old local":"b867a6"}
const SKINS := {"Alex":"c98259","Otto":"f1b690","Toby":"eeb17a","Claire":"bc774f",
	"Agent Claire":"bc774f","Greg":"97523a","Maya":"d8946d","Puck":"b6eb74"}
const MOODS := {"friendly":"ffbc39","scanning":"45eeff","rogue":"ff393e","dizzy":"ffa743"}
var who := ""
var mood := "friendly"
var outfit := 0
var talking := false
var expression := "neutral"
var gaze_enabled := false
var gaze_target := Vector3.ZERO
var gaze_weight := 0.65
var foot_contacts: Array[PackedVector3Array] = []
## Keep the public ordering used by cutscenes: left leg, left arm, right leg, right arm.
var limbs: Array[Node3D] = []
var joints: Array[Node3D] = []
var head: Node3D
var eyes: MeshInstance3D
var rig: Node3D
var head_model: MeshInstance3D
var torso: MeshInstance3D
var seated := false
var airborne := false
var phase := 0.0
var gait := 0.0
var motion := 0.0
var face_frame := ""
var skin := Color.WHITE
var stature := 1.0
var head_home := Vector3(0,1.66,0)
static var faces: Dictionary = {}

static func coat(person: String, look := 0) -> Color:
	if person == "Alex": return Color(["ff6953","7265e5","3dbc86","ffb732"][posmod(look,4)])
	return Color(COATS.get(person,"50c7cd"))

static func portrait(person: String, emotion := "neutral", frame := 0, look := 0) -> ImageTexture:
	var state := normalize_expression(emotion)
	if person in ["Benny","Clerk"] and MOODS.has(emotion): state = emotion
	var profile := Tailor.profile(person)
	return Portrait.make(person,Color(SKINS.get(person,"efae7e")),coat(person,look),Color(Tailor.HAIR.get(person,"493345")),profile.iris,state,clampi(frame,0,3))

static func normalize_expression(value: String) -> String:
	if value in ["happy","smile","friendly"]: return "happy" if value!="friendly" else "neutral"
	return value if value in ["neutral","worried","surprised"] else "neutral"

static func oval(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for dy in range(-h,h+1):
		var r := roundi(w*sqrt(maxf(0,1.0-float(dy*dy)/maxi(h*h,1))))
		img.fill_rect(Rect2i(x-r,y+dy,2*r+1,1),color)

## Compact UI portrait kept independent of the volumetric world-space face.
static func face(robot: bool, state: String, frame: int) -> ImageTexture:
	var key := str(robot,state,frame)
	if faces.has(key): return faces[key]
	var img := Image.create(128,96,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var blink := frame==2
	var open := frame==1
	if robot:
		img.fill(Color("1a1a32"))
		var color := Color(MOODS.get(state,"ffbc39"))
		for x in [38,90]:
			if state=="dizzy":
				for i in 80:
					var t := i*0.14
					img.fill_rect(Rect2i(x+int(cos(t)*i*0.24),39+int(sin(t)*i*0.24),4,4),color)
			else:
				img.fill_rect(Rect2i(x-8,32 if blink else 18,16,5 if blink else 34),color)
				if state=="rogue":
					for i in 20: img.fill_rect(Rect2i(x-10+i,10+(i if x<60 else 20-i),2,9),Color("1a1a32"))
		img.fill_rect(Rect2i(47,68,34,12 if open else 4),color)
	else:
		for x in [40,88]:
			oval(img,x,40,21,3 if blink else 25,BLACK)
			if not blink:
				oval(img,x,40,18,22,Color("fff0d2"))
				oval(img,x+2,41,8,11,Color("6b684f"))
				oval(img,x+2,41,5,8,BLACK)
				oval(img,x,37,2,3,Color.WHITE)
			img.fill_rect(Rect2i(x-17,7 if x<60 or not open else 3,32,4),BLACK)
		if open:
			oval(img,64,80,14,9,BLACK)
			oval(img,64,84,8,3,Color("e69185"))
		else:
			for j in 30: img.fill_rect(Rect2i(49+j,80-int(pow((j-15)/6.5,2)),2,3),BLACK)
	var texture := ImageTexture.create_from_image(img)
	faces[key] = texture
	return texture

func part(parent: Node3D, mesh: ArrayMesh, at := Vector3.ZERO) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	view.position = at
	return view

func build(person: String, look := 0, state := "friendly") -> void:
	# Rebuilding replaces the internal rig while preserving the caller's transform.
	if is_instance_valid(rig):
		remove_child(rig)
		rig.free()
	limbs.clear()
	joints.clear()
	foot_contacts.clear()
	who = person
	mood = state
	expression = normalize_expression(state)
	gaze_enabled = false
	outfit = posmod(look,4)
	face_frame = ""
	motion = 0
	gait = 0
	seated = false
	airborne = false
	phase = float(absi(person.hash())%97)*0.037
	skin = Color(SKINS.get(person,"efae7e"))
	var data := Tailor.meshes(person,coat(person,outfit),skin)
	var p: Dictionary = data.profile
	stature = p.height
	rig = Node3D.new()
	rig.name = "CharacterRig"
	add_child(rig)
	rig.scale = Vector3.ONE*stature
	torso = part(rig,data.body)
	for i in 4:
		var side := -1.0 if i<2 else 1.0
		var arm := i%2==1
		var at := Vector3(side*(0.266 if arm else 0.132)*float(p.width),1.205 if arm else 0.68,0)
		var upper := part(rig,data.limbs[i],at)
		upper.name = ["LeftThigh","LeftUpperArm","RightThigh","RightUpperArm"][i]
		limbs.append(upper)
		var lower := part(upper,data.lower[i],Vector3(side*0.035,-0.265,0) if arm else Vector3(0,-0.29,0))
		lower.name = "Elbow" if arm else "Knee"
		joints.append(lower)
		if not arm:
			var contacts := PackedVector3Array()
			for point: Vector3 in lower.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if point.y<=-0.33 and not contacts.has(point): contacts.append(point)
			foot_contacts.append(contacts)
	head = Node3D.new()
	head.name = "HeadPivot"
	rig.add_child(head)
	head_home = Vector3(0,1.61 if p.style=="robot" else 1.66,0.035 if person=="Otto" else 0)
	head.position = head_home
	head_model = part(head,data.head)
	head_model.scale = p.head
	eyes = part(head_model,Tailor.expression(who,skin,mood,0,expression))
	eyes.name = "Expression"
	animate(0,0)

func set_expression(value: String) -> void:
	expression = normalize_expression(value)
	update_face()

func look_toward(world_target: Vector3, weight := 0.65) -> void:
	if not world_target.is_finite():
		clear_gaze()
		return
	gaze_target = world_target
	gaze_weight = clampf(weight,0,1)
	gaze_enabled = gaze_weight>0

func clear_gaze() -> void:
	gaze_enabled = false

func update_face() -> void:
	if not is_instance_valid(eyes): return
	var interval := 3.45+float(absi(who.hash())%6)*0.13
	var blink := fmod(phase,interval)>interval-0.13
	var speech := sin(phase*14)
	var frame := 2 if blink else ((1 if speech>0.32 else (3 if speech> -0.35 else 0)) if talking else 0)
	var key := mood+expression+str(frame)
	if face_frame!=key:
		face_frame = key
		eyes.mesh = Tailor.expression(who,skin,mood,frame,expression)

func pose_seated(enabled := true) -> void:
	seated = enabled
	animate(0,0)

func animate(dt: float, speed: float) -> void:
	if not is_instance_valid(rig): return
	dt = maxf(dt,0)
	phase += dt
	var response := 1.0-exp(-13.0*dt)
	motion = lerpf(motion,clampf(absf(speed)/5.4,0,1.55),response)
	if dt==0: motion = clampf(absf(speed)/5.4,0,1.55)
	gait += dt*(7.2+motion*3.8)*minf(motion*3,1)
	var weight := minf(motion,1.0)
	var running := clampf((motion-0.9)/0.65,0,1)
	var stride := sin(gait)*(0.47+running*0.22)*weight
	for i in 4:
		var side := -1.0 if i<2 else 1.0
		if i%2==0:
			limbs[i].rotation.x = -PI/2 if seated else stride*side
			limbs[i].rotation.z = 0
			joints[i].rotation.x = PI/2 if seated else maxf(0,sin(gait+side*PI/2))*weight*(0.42+0.7*running)
		else:
			var gesture := (0.11+0.09*sin(phase*3.6+side))*float(talking)*(1-weight)
			limbs[i].rotation.x = -0.31 if seated else -stride*side*0.72-gesture
			limbs[i].rotation.z = -side*(0.04+gesture*0.24)
			joints[i].rotation.x = -0.69 if seated else -0.09-running*0.65-gesture*2
	if airborne and not seated:
		for i in 4:
			limbs[i].rotation.x = -0.19 if i%2==0 else -0.43
			joints[i].rotation.x = 0.42 if i%2==0 else -0.37
	rig.rotation.x = -0.035*running if not seated else 0
	rig.rotation.z = cos(gait)*0.012*weight if not seated else 0
	rig.position.y = 0
	if not airborne and not seated and weight>0.0001:
		# Plant the lowest sole on the floor instead of lifting both feet with a
		# decorative bob. This also keeps running toes from penetrating the ground.
		var support := INF
		for leg in 2:
			var index := leg*2
			var pose: Transform3D = Transform3D(rig.basis,Vector3.ZERO)*limbs[index].transform*joints[index].transform
			for point in foot_contacts[leg]: support = minf(support,(pose*point).y)
		if is_finite(support): rig.position.y = -support
	torso.scale.y = 1+0.003*sin(phase*2.4)*(1-weight)
	head.position = head_home+Vector3.UP*(0.008*sin(phase*2.4))
	var gaze := Vector2.ZERO
	if gaze_enabled and is_inside_tree():
		var local := head.to_local(gaze_target)
		if local.length_squared()>0.001:
			var strength := gaze_weight*smoothstep(-0.1,0.5,local.normalized().z)
			gaze.x = clampf(atan2(-local.y,Vector2(local.x,local.z).length()),-0.24,0.24)*strength
			gaze.y = clampf(atan2(local.x,local.z),-0.44,0.44)*strength
	var follow := 1.0-exp(-7*dt) if dt>0 else 1.0
	# Authored head pivots remain untouched; expression and gaze live inside them.
	head_model.rotation.x = lerp_angle(head_model.rotation.x,gaze.x+0.014*sin(phase*3.2)+float(talking)*0.027*sin(phase*7),follow)
	head_model.rotation.y = lerp_angle(head_model.rotation.y,gaze.y,follow)
	var tilt := -0.045 if expression=="worried" else (0.027 if expression=="happy" else 0.0)
	head_model.rotation.z = lerp_angle(head_model.rotation.z,tilt+0.011*sin(phase*1.7),follow)
	update_face()
