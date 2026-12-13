extends RefCounted
## Original cast portraits painted at double resolution, then cached as one texture.
const INK := Color("29283e")
const PAPER := Color("fff0d2")
const SCALE := 2
static var cache: Dictionary = {}

static func ellipse(img: Image, at: Vector2, radii: Vector2, color: Color) -> void:
	var center := Vector2i(at*SCALE)
	var rx := radii.x*SCALE
	var ry := maxi(1,roundi(radii.y*SCALE))
	for dy in range(-ry,ry+1):
		var dx := roundi(rx*sqrt(maxf(0,1-float(dy*dy)/float(ry*ry))))
		img.fill_rect(Rect2i(center.x-dx,center.y+dy,dx*2+1,1),color)

static func oval(img: Image, at: Vector2, radii: Vector2, color: Color, border := 2.0) -> void:
	ellipse(img,at,radii+Vector2.ONE*border,INK)
	ellipse(img,at,radii,color)

static func polygon(img: Image, points: PackedVector2Array, color: Color) -> void:
	var low := 256.0
	var high := 0.0
	for point in points:
		low = minf(low,point.y)
		high = maxf(high,point.y)
	for row in range(maxi(0,floori(low*SCALE)),mini(256*SCALE,ceili(high*SCALE))):
		var y := (row+0.5)/SCALE
		var intersections: Array[float] = []
		for i in points.size():
			var a := points[i]
			var b := points[(i+1)%points.size()]
			if (a.y<=y and b.y>y) or (b.y<=y and a.y>y):
				intersections.append((a.x+(y-a.y)/(b.y-a.y)*(b.x-a.x))*SCALE)
		intersections.sort()
		for i in range(0,intersections.size()-1,2):
			var x := floori(intersections[i])
			img.fill_rect(Rect2i(x,row,maxi(1,ceili(intersections[i+1])-x),1),color)

static func line(img: Image, from: Vector2, to: Vector2, color: Color, width := 2.0) -> void:
	var samples := maxi(1,ceili(from.distance_to(to)*SCALE))
	for i in range(samples+1):
		ellipse(img,from.lerp(to,float(i)/samples),Vector2.ONE*width*0.5,color)

static func make(person: String, skin: Color, cloth: Color, hair: Color, iris: Color, emotion: String, frame: int) -> ImageTexture:
	var key := person+cloth.to_html()+emotion+str(frame)
	if cache.has(key): return cache[key]
	var img := Image.create(256*SCALE,256*SCALE,false,Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	# Bust silhouettes preserve wardrobe identity at dialogue-panel size.
	polygon(img,PackedVector2Array([Vector2(40,256),Vector2(58,215),Vector2(95,193),Vector2(161,193),Vector2(198,215),Vector2(216,256)]),INK)
	polygon(img,PackedVector2Array([Vector2(44,256),Vector2(62,217),Vector2(96,197),Vector2(160,197),Vector2(194,217),Vector2(212,256)]),PAPER if person=="Maya" else cloth)
	polygon(img,PackedVector2Array([Vector2(108,181),Vector2(148,181),Vector2(149,207),Vector2(128,218),Vector2(107,207)]),INK)
	polygon(img,PackedVector2Array([Vector2(111,181),Vector2(145,181),Vector2(146,205),Vector2(128,214),Vector2(110,205)]),skin)
	if person in ["Otto","Greg","Claire","Agent Claire"]:
		polygon(img,PackedVector2Array([Vector2(104,199),Vector2(127,216),Vector2(108,237),Vector2(90,211)]),PAPER)
		polygon(img,PackedVector2Array([Vector2(152,199),Vector2(129,216),Vector2(149,237),Vector2(166,211)]),PAPER)
	if person=="Alex":
		line(img,Vector2(128,218),Vector2(128,256),PAPER,4)
		for x in [82,174]:
			line(img,Vector2(x,214),Vector2(x,256),INK,10)
			line(img,Vector2(x,215),Vector2(x,256),Color("e4b455"),3)
	elif person=="Otto": line(img,Vector2(82,211),Vector2(146,256),Color("5c4050"),13)
	elif person=="Toby":
		oval(img,Vector2(128,206),Vector2(41,16),cloth.darkened(0.18))
		for x in [113,143]: line(img,Vector2(x,212),Vector2(x,248),PAPER,3)
	elif person=="Maya":
		polygon(img,PackedVector2Array([Vector2(89,230),Vector2(167,230),Vector2(167,256),Vector2(89,256)]),cloth)
		for x in [94,162]:
			line(img,Vector2(x,208),Vector2(x,240),cloth,11)
			oval(img,Vector2(x,233),Vector2(3.5,3.5),Color("f1ca74"),0.7)
	elif person in ["Claire","Agent Claire"]:
		polygon(img,PackedVector2Array([Vector2(117,210),Vector2(137,214),Vector2(153,256),Vector2(130,246)]),Color("83cfbb"))
		oval(img,Vector2(84,226),Vector2(7,7),Color("efc86d"),1)
	if person in ["Benny","Clerk"]:
		robot(img,cloth,emotion,frame)
	else:
		human(img,person,skin,hair,iris,cloth,emotion,frame)
	img.resize(256,256,Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(img)
	cache[key] = texture
	return texture

static func human(img: Image, person: String, skin: Color, hair: Color, iris: Color, cloth: Color, emotion: String, frame: int) -> void:
	# Hair behind the head establishes each character's silhouette.
	if person=="Maya":
		oval(img,Vector2(178,47),Vector2(31,31),hair)
		oval(img,Vector2(122,106),Vector2(85,94),hair)
	elif person in ["Claire","Agent Claire"]:
		for i in 4: oval(img,Vector2(204,117+i*15),Vector2(14-i*1.5,16),hair,1.3)
	elif person=="Otto":
		oval(img,Vector2(56,111),Vector2(24,55),hair)
		oval(img,Vector2(200,111),Vector2(24,55),hair)
	for side in [-1,1]:
		oval(img,Vector2(128+side*77,123),Vector2(13,22),skin)
		line(img,Vector2(128+side*81,114),Vector2(128+side*81,134),skin.darkened(0.25),3)
	oval(img,Vector2(128,114),Vector2(74 if person!="Greg" else 79,86),skin)
	ellipse(img,Vector2(128,151),Vector2(63,43),skin.lightened(0.035))
	match person:
		"Otto","Old local":
			for side in [-1,1]:
				polygon(img,PackedVector2Array([Vector2(128+side*68,94),Vector2(128+side*83,67),Vector2(128+side*76,86),Vector2(128+side*88,78),Vector2(128+side*80,130),Vector2(128+side*68,145)]),hair)
			if person=="Otto":
				line(img,Vector2(61,68),Vector2(195,68),Color("78553e"),10)
				for x in [96,160]:
					oval(img,Vector2(x,67),Vector2(26,22),Color("e4b96a"),2)
					oval(img,Vector2(x,67),Vector2(20,16),Color("7cdee0"),1.5)
					line(img,Vector2(x-9,65),Vector2(x+1,58),PAPER,3)
		"Alex":
			polygon(img,PackedVector2Array([Vector2(55,82),Vector2(63,46),Vector2(92,21),Vector2(170,21),Vector2(194,51),Vector2(202,84),Vector2(184,94),Vector2(69,94)]),INK)
			polygon(img,PackedVector2Array([Vector2(59,80),Vector2(67,48),Vector2(94,25),Vector2(169,25),Vector2(191,53),Vector2(198,81),Vector2(183,89),Vector2(70,89)]),cloth)
			ellipse(img,Vector2(78,91),Vector2(22,12),hair)
			line(img,Vector2(59,90),Vector2(59,119),hair,9)
			line(img,Vector2(197,91),Vector2(197,116),hair,9)
			oval(img,Vector2(154,65),Vector2(8,8),Color("ffe091"),1)
		"Maya":
			ellipse(img,Vector2(128,47),Vector2(72,28),hair)
			ellipse(img,Vector2(105,64),Vector2(48,23),hair)
			ellipse(img,Vector2(161,70),Vector2(35,22),hair)
			polygon(img,PackedVector2Array([Vector2(51,72),Vector2(69,67),Vector2(72,153),Vector2(61,177),Vector2(49,169)]),hair)
			line(img,Vector2(185,81),Vector2(197,96),Color("ffd06d"),4)
			line(img,Vector2(192,78),Vector2(204,92),Color("7fe3d5"),4)
		"Claire","Agent Claire":
			ellipse(img,Vector2(112,55),Vector2(57,29),hair)
			polygon(img,PackedVector2Array([Vector2(151,41),Vector2(187,59),Vector2(200,89),Vector2(184,79),Vector2(171,59)]),hair)
			for side in [-1,1]: oval(img,Vector2(128+side*80,147),Vector2(5,7),Color("f0cb70"),1)
		"Greg":
			oval(img,Vector2(127,48),Vector2(71,28),hair,1.5)
			for side in [-1,1]: line(img,Vector2(128+side*69,67),Vector2(128+side*71,102),hair,8)
		_:
			oval(img,Vector2(120,58),Vector2(63,29),hair,1.5)
			ellipse(img,Vector2(73,75),Vector2(24,18),hair)
			ellipse(img,Vector2(174,48),Vector2(22,26),hair)
	var happy := emotion=="happy"
	var worried := emotion=="worried"
	var surprised := emotion=="surprised"
	var radius := Vector2(20,21 if happy else (28 if surprised else 25))
	if person in ["Otto","Greg","Claire","Agent Claire"]: radius.y -= 3
	for side in [-1,1]:
		var x: float = 128+side*32
		if frame==2:
			line(img,Vector2(x-radius.x,112),Vector2(x,116),INK,3)
			line(img,Vector2(x,116),Vector2(x+radius.x,112),INK,3)
		else:
			oval(img,Vector2(x,115),radius,PAPER,1.8)
			ellipse(img,Vector2(x+1,116),Vector2(8 if surprised else 9,12),iris)
			ellipse(img,Vector2(x+1,116),Vector2(5,8),INK)
			ellipse(img,Vector2(x-2,112),Vector2(2.5,3),Color.WHITE)
		var inside := Vector2(x-side*17,84-(8 if worried else 0)-(6 if surprised else 0))
		var outside := Vector2(x+side*17,84+(6 if worried else 0)-(6 if surprised else 0))
		var middle := (inside+outside)*0.5-Vector2(0,5 if happy or surprised else 2)
		line(img,inside,middle,hair,4)
		line(img,middle,outside,hair,4)
	oval(img,Vector2(129,143),Vector2(11 if person!="Otto" else 15,9 if person!="Otto" else 12),skin.lightened(0.04),1.3)
	if person in ["Alex","Toby","Maya"]:
		for side in [-1,1]: ellipse(img,Vector2(128+side*54,151),Vector2(10,5),skin.lerp(Color("dc7b78"),0.3))
	if frame in [1,3] or surprised:
		oval(img,Vector2(128,175),Vector2(10 if surprised else (21 if happy else 17),15 if surprised else (7 if frame==3 else 12)),INK,0)
		if not surprised:
			line(img,Vector2(117,169),Vector2(139,169),PAPER,4)
			ellipse(img,Vector2(128,181),Vector2(9,4),Color("e69185"))
	else:
		var points: Array[Vector2] = [Vector2(108,171),Vector2(118,176 if happy else (166 if worried else 173)),Vector2(138,176 if happy else (166 if worried else 173)),Vector2(148,171)]
		for i in 3: line(img,points[i],points[i+1],INK,2.5)
	if person in ["Greg","Otto","Principal Finkler"]:
		for side in [-1,1]: ellipse(img,Vector2(128+side*12,157),Vector2(16,5),hair)

static func robot(img: Image, cloth: Color, emotion: String, frame: int) -> void:
	line(img,Vector2(162,49),Vector2(175,22),INK,5)
	oval(img,Vector2(175,22),Vector2(9,9),Color("f08869"),2)
	for side in [-1,1]: oval(img,Vector2(128+side*84,117),Vector2(12,20),Color("c39666"))
	polygon(img,PackedVector2Array([Vector2(56,49),Vector2(200,49),Vector2(209,61),Vector2(209,180),Vector2(196,192),Vector2(60,192),Vector2(47,180),Vector2(47,61)]),INK)
	polygon(img,PackedVector2Array([Vector2(58,53),Vector2(198,53),Vector2(205,63),Vector2(205,177),Vector2(194,188),Vector2(62,188),Vector2(51,177),Vector2(51,63)]),cloth)
	img.fill_rect(Rect2i(66*SCALE,77*SCALE,124*SCALE,91*SCALE),INK)
	var glow := Color({"rogue":"f56969","scanning":"75e9ed","dizzy":"f7ac64"}.get(emotion,"ffc96b"))
	for x in [96,160]:
		img.fill_rect(Rect2i((x-10)*SCALE,(111 if frame==2 else 92)*SCALE,20*SCALE,(5 if frame==2 else 38)*SCALE),glow)
		if emotion=="rogue":
			line(img,Vector2(x-13,87 if x<128 else 99),Vector2(x+13,99 if x<128 else 87),INK,9)
	if emotion=="surprised": oval(img,Vector2(128,147),Vector2(8,10),glow,0)
	elif emotion=="happy":
		line(img,Vector2(108,142),Vector2(128,154),glow,4)
		line(img,Vector2(128,154),Vector2(148,142),glow,4)
	elif emotion=="worried":
		line(img,Vector2(108,154),Vector2(128,142),glow,4)
		line(img,Vector2(128,142),Vector2(148,154),glow,4)
	else: img.fill_rect(Rect2i(109*SCALE,145*SCALE,38*SCALE,(9 if frame==1 else 4)*SCALE),glow)
