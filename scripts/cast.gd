extends Node3D
const Art = preload("res://scripts/ink_mesh.gd")
const BLACK := Color("241d32")
const COATS := {"Alex":"ff6953","Otto":"ecac32","Toby":"24c3ba","Claire":"5368ba",
	"Greg":"eb8253","Maya":"bd69da","Mayor":"844394","Pip":"4ab6df","Dot":"e7c055",
	"Agent Claire":"304668","Benny":"f8e6bf","Clerk":"dfa9ee","Puck":"85dc99","Principal Finkler":"6c558b","Maren":"cc684f","Krell":"92a2ba","Old local":"b867a6"}
const SKINS := {"Alex":"c98259","Otto":"f1b690","Toby":"eeb17a","Claire":"bc774f",
	"Greg":"97523a","Maya":"d8946d","Puck":"b6eb74"}
const MOODS := {"friendly":"ffbc39","scanning":"45eeff","rogue":"ff393e","dizzy":"ffa743"}
var who := ""
var mood := "friendly"
var outfit := 0
var talking := false
var limbs: Array[Node3D] = []
var head: Node3D
var eyes: Sprite3D
var phase := 0.0
var face_frame := ""
static var faces: Dictionary = {}

static func coat(person: String, look := 0) -> Color:
	if person == "Alex":
		return Color(["ff6953","7265e5","3dbc86","ffb732"][look%4])
	return Color(COATS.get(person,"50c7cd"))

static func oval(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for dy in range(-h,h+1):
		var r := roundi(w*sqrt(maxf(0,1.0-float(dy*dy)/(h*h))))
		img.fill_rect(Rect2(x-r,y+dy,2*r+1,1),c)

static func face(robot: bool, state: String, frame: int) -> ImageTexture:
	var key := str(robot,state,frame)
	if faces.has(key):
		return faces[key]
	var img := Image.create(128,96,false,Image.FORMAT_RGBA8)
	var blink := frame == 2
	var open := frame == 1
	if robot:
		img.fill(Color("1a1a32"))
		var color := Color(MOODS.get(state,"ffbc39"))
		for x in [38,90]:
			if state == "dizzy":
				for i in 80:
					var t := i*0.14
					img.fill_rect(Rect2(x+int(cos(t)*i*0.24),39+int(sin(t)*i*0.24),4,4),color)
			else:
				img.fill_rect(Rect2(x-8,32 if blink else 18,16,5 if blink else 34),color)
				if state == "rogue":
					for i in 20:
						img.fill_rect(Rect2(x-10+i,10+(i if x<60 else 20-i),2,9),Color("1a1a32"))
		img.fill_rect(Rect2(47,68,34,12 if open else 4),color)
	else:
		for x: int in [40,88]:
			oval(img,x,41,24,3 if blink else 28,BLACK)
			if not blink:
				oval(img,x,41,22,26,Color.WHITE)
				oval(img,x+3,41,7,10,BLACK)
				oval(img,x+5,38,2,2,Color.WHITE)
			for i in 29:
				img.fill_rect(Rect2(x-14+i,3+int(pow((i-14)/6.5,2))+(5 if open and x>60 else 0),2,4),BLACK)
		if state=="smile" and not open:
			for j in 34:
				img.fill_rect(Rect2(49+j,84-int(pow((j-17)/5.5,2)),2,4),BLACK)
		else: oval(img,66,81,16,10 if open else 2,BLACK)
		if open:
			oval(img,66,86,10,3,Color("ff8684"))
	var tex := ImageTexture.create_from_image(img)
	faces[key] = tex
	return tex

func build(person: String, look := 0, state := "friendly") -> void:
	who = person
	mood = state
	outfit = look
	var robot := person in ["Benny","Clerk"]
	var skin := Color(SKINS.get(who,"efae7e"))
	var cloth := coat(who,look)
	var b := Art.new()
	b.tube(Vector3(0,0.63,0),Vector3(0,1.24,0),0.25,cloth,0.21,16)
	b.box(Vector3(0,0.75,0.21),Vector3(0.29,0.12,0.06),cloth.darkened(0.16))
	b.tube(Vector3(0,1.15,0),Vector3(0,1.42,0),0.105,skin)
	if who == "Toby":
		b.ball(Vector3(0,1.21,-0.12),Vector3(0.37,0.23,0.31),cloth)
	if who == "Otto":
		b.ball(Vector3(-0.12,0.88,0.2),Vector3(0.074,0.094,0.018),Color("be782d"))
		b.tube(Vector3(0.34,0.67,0.1),Vector3(0.34,1.02,0.1),0.08,Color("762c47"))
		b.tube(Vector3(0.34,1,0.1),Vector3(0.34,1.06,0.1),0.085,BLACK)
	if who == "Alex":
		b.box(Vector3(0,1,-0.21),Vector3(0.35,0.44,0.2),Color("41496b"))
		b.box(Vector3(0,1,-0.32),Vector3(0.26,0.09,0.03),Color("ffe788"))
	if robot:
		b.box(Vector3(0,1,0),Vector3(0.53,0.53,0.38),cloth)
		b.box(Vector3(0,1,0.2),Vector3(0.37,0.07,0.04),BLACK)
	b.make(self)
	for s: int in [-1,1]:
		var leg := Art.new()
		leg.tube(Vector3.ZERO,Vector3(0,-0.56,0),0.093,Color("344264"),0.075)
		leg.ball(Vector3(0,-0.61,0.045),Vector3(0.113,0.077,0.18),BLACK)
		limbs.append(leg.make(self,Vector3(0.124*s,0.69,0)))
		var arm := Art.new()
		arm.tube(Vector3.ZERO,Vector3(0.07*s,-0.42,0),0.1,cloth,0.081)
		arm.ball(Vector3(0.07*s,-0.48,0),Vector3(0.088,0.1,0.09),BLACK if robot else skin)
		limbs.append(arm.make(self,Vector3(0.23*s,1.16,0)))
	var h := Art.new()
	if robot:
		h.box(Vector3.ZERO,Vector3(0.79,0.61,0.51),cloth)
		h.box(Vector3(0,0,0.265),Vector3(0.69,0.51,0.04),BLACK)
		h.tube(Vector3(0.14,0.27,0),Vector3(0.28,0.55,0),0.019,BLACK)
		h.ball(Vector3(0.28,0.55,0),Vector3.ONE*0.06,Color("ff7558"))
		for i in 5:
			h.box(Vector3(0,0.14-i*0.064,-0.26),Vector3(0.47,0.023,0.021),BLACK)
	else:
		h.ball(Vector3.ZERO,Vector3(0.336,0.373,0.291),skin,22,16)
		var hair := Color({"Otto":"ac7351","Maren":"486940","Maya":"592d56","Greg":"7b4930",
			"Krell":"b5bdce","Old local":"d6c9b4","Principal Finkler":"6b604f","Toby":"54322a"}.get(who,"422c3c"))
		h.ball(Vector3(0,0.16,-0.085),Vector3(0.36,0.29,0.32),hair)
		for i in 5:
			h.ball(Vector3(-0.255+0.126*i,0.274+0.054*sin(i*2.1),0.092),Vector3(0.144,0.148,0.175),hair)
		for s: int in [-1,1]:
			h.ball(Vector3(0.317*s,0,0.01),Vector3(0.062,0.1,0.062),skin)
			if who == "Otto":
				h.ball(Vector3(0.29*s,0.143,-0.05),Vector3(0.111,0.194,0.225),Color("cab8aa"))
				h.tube(Vector3(0.142*s,0.28,0.19),Vector3(0.142*s,0.28,0.34),0.135,Color("b87826"))
				h.ball(Vector3(0.142*s,0.28,0.337),Vector3(0.097,0.097,0.028),Color("6eedf5"))
		if who=="Maren":
			h.tube(Vector3(0,0.24,0),Vector3(0,0.29,0),0.56,Color("efc563"),0.55,18)
			h.tube(Vector3(0,0.29,0),Vector3(0,0.52,0),0.35,Color("efc563"),0.28)
		if who=="Principal Finkler":
			h.box(Vector3(0,-0.14,0.29),Vector3(0.35,0.047,0.05),hair)
		if who == "Alex":
			h.tube(Vector3(0,0.27,0),Vector3(0,0.42,0),0.374,cloth,0.25,18)
			h.ball(Vector3(0,0.268,-0.31),Vector3(0.27,0.035,0.24),cloth)
		if who in ["Claire","Maya","Agent Claire"]:
			h.ball(Vector3(0.21,0.35,-0.17),Vector3.ONE*0.21,hair)
	head = h.make(self,Vector3(0,1.59,0))
	eyes = Sprite3D.new()
	eyes.position = Vector3(0,-0.02,0.295)
	eyes.pixel_size = 0.0048 if robot else 0.00363
	head.add_child(eyes)
	if person in ["Otto","Claire","Greg","Agent Claire"]:
		scale *= 1.12
	if person == "Benny":
		scale *= 0.76
	animate(0.0,0.0)

func animate(dt: float, speed: float) -> void:
	phase += dt
	var stride := sin(phase*11)*minf(speed/6,1.0)*0.63
	for i in limbs.size():
		limbs[i].rotation.x = stride*(1 if i in [0,3] else -1)
	head.position.y = 1.59+0.019*sin(phase*3)+absf(stride)*0.08
	var frame := 2 if fmod(phase,3.7)>3.56 else int(talking and sin(phase*21)>0)
	var key := mood+str(frame)
	if face_frame!=key:
		face_frame = key
		eyes.texture = face(who in ["Benny","Clerk"],mood,frame)
