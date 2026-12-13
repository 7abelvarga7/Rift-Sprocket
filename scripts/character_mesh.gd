extends RefCounted
## Cached, vertex-colored tailored meshes. One surface per articulated body part.
const Art = preload("res://scripts/ink_mesh.gd")
const INK := Color("29283e")
const CREAM := Color("fff0d2")
const SOLE := Color("e8dfcc")
const HAIR := {"Alex":"3b2639", "Otto":"d9d1bd", "Toby":"553431", "Maya":"53284d",
	"Claire":"442a38", "Agent Claire":"442a38", "Greg":"4c302c", "Maren":"476545",
	"Krell":"b8c3d8", "Old local":"e2d7c2", "Principal Finkler":"5e534a"}
static var cache: Dictionary = {}
static var expressions: Dictionary = {}

static func profile(person: String) -> Dictionary:
	var p := {"height":1.0, "width":1.0, "head":Vector3.ONE, "eye":Vector2(0.098,0.108), "style":"jacket", "iris":Color("574c63")}
	match person:
		"Alex": p.merge({"height":1.0,"width":0.98,"style":"bomber","iris":Color("624631")},true)
		"Otto": p.merge({"height":1.08,"width":1.07,"head":Vector3(0.99,1.06,1.0),"eye":Vector2(0.098,0.083),"style":"workcoat","iris":Color("3c8d8a")},true)
		"Toby": p.merge({"height":0.87,"width":1.10,"head":Vector3(1.08,1.02,1.02),"eye":Vector2(0.108,0.121),"style":"hoodie","iris":Color("785336")},true)
		"Maya": p.merge({"height":0.98,"width":0.88,"head":Vector3(0.98,1.03,0.97),"eye":Vector2(0.099,0.112),"style":"overalls","iris":Color("458370")},true)
		"Claire", "Agent Claire": p.merge({"height":1.09,"width":0.96,"head":Vector3(0.96,1.02,0.98),"eye":Vector2(0.093,0.095),"style":"cardigan","iris":Color("78533b")},true)
		"Greg": p.merge({"height":1.12,"width":1.25,"head":Vector3(1.06,1.0,1.05),"eye":Vector2(0.095,0.087),"style":"workshirt","iris":Color("587868")},true)
		"Benny": p.merge({"height":0.77,"width":1.02,"style":"robot"},true)
		"Clerk": p.merge({"height":1.05,"width":0.91,"style":"robot"},true)
		"Puck": p.merge({"height":0.84,"width":1.1,"head":Vector3(1.16,0.91,1.05),"style":"hoodie"},true)
		"Mayor", "Principal Finkler": p.merge({"height":1.08,"width":1.17,"style":"cardigan"},true)
		"Maren", "Old local": p.merge({"height":1.02,"width":1.08,"style":"workcoat"},true)
		"Pip", "Dot": p.merge({"height":0.92,"width":0.94,"style":"hoodie"},true)
	return p

## Elliptic cross-sections with smooth contour normals, rounded shoulders and jaw.
static func loft(b: Art, rows: Array[Vector4], color: Color, sides := 18, exponent := 1.0) -> void:
	var base := b.points.size()
	var linear := color.srgb_to_linear()
	for row in rows.size():
		var r := rows[row]
		var prev := rows[maxi(row-1,0)]
		var next := rows[mini(row+1,rows.size()-1)]
		for i in sides:
			var angle := TAU*i/sides
			var c := cos(angle)
			var s := sin(angle)
			var x := signf(c)*pow(absf(c),exponent)
			var z := signf(s)*pow(absf(s),exponent)
			var up := Vector3(x*(next.y-prev.y),next.x-prev.x,z*(next.z-prev.z)+next.w-prev.w)
			var tangent := Vector3(-s*r.y,0,c*r.z)
			var normal := up.cross(tangent).normalized()
			b.vertex(Vector3(x*r.y,r.x,z*r.z+r.w),normal,linear)
			if row>0:
				var j := base+row*sides+i
				var k := base+row*sides+(i+1)%sides
				b.indices.append_array(PackedInt32Array([j-sides,k-sides,j,k-sides,k,j]))
	for end: int in [0,rows.size()-1]:
		var r := rows[end]
		for i in sides:
			var j := base+end*sides+i
			var k := base+end*sides+(i+1)%sides
			if end==0: b.tri(Vector3(0,r.x,r.w),b.points[k],b.points[j],color)
			else: b.tri(Vector3(0,r.x,r.w),b.points[j],b.points[k],color)

static func seam(b: Art, from: Vector3, to: Vector3, color := INK, width := 0.009) -> void:
	b.tube(from,to,width,color,width,6)

static func stitch(b: Art, from: Vector3, to: Vector3, color := INK, width := 0.009) -> void:
	# Sewn details are flat ribbons: tiny cylinders create noisy normal-buffer edges.
	var side := (to-from).cross(Vector3.BACK).normalized()*width
	var start := b.normals.size()
	b.quad(from-side,from+side,to+side,to-side,color)
	for i in range(start,b.normals.size()):
		b.normals[i] = Vector3.BACK if from.z+to.z>=0 else Vector3.FORWARD

static func smooth_trim(b: Art, start: int) -> void:
	# Thin ribbed hems share side-facing normals through their hidden cap rings.
	# This avoids high-contrast speckles where a cap grazes the torso.
	for i in range(start,b.normals.size()):
		var radial := Vector3(b.points[i].x,0,b.points[i].z)
		b.normals[i] = radial.normalized() if radial.length_squared()>0.000001 else Vector3.BACK

static func sleeve(b: Art, from: Vector3, to: Vector3, radius: float, end: float, color: Color, cap_start := true, cap_end := false) -> void:
	# Open adjoining ends remove overlapping disk caps at elbows and knees.
	var axis := (to-from).normalized()
	var x := axis.cross(Vector3.RIGHT if absf(axis.x)<0.8 else Vector3.UP).normalized()
	var y := axis.cross(x)
	var slope := (radius-end)/from.distance_to(to)
	for i in 20:
		var a := TAU*i/20
		var c := TAU*(i+1)/20
		var v := x*cos(a)+y*sin(a)
		var w := x*cos(c)+y*sin(c)
		var base := b.points.size()
		var linear := color.srgb_to_linear()
		b.vertex(from+v*radius,(v+axis*slope).normalized(),linear)
		b.vertex(from+w*radius,(w+axis*slope).normalized(),linear)
		b.vertex(to+w*end,(w+axis*slope).normalized(),linear)
		b.vertex(to+v*end,(v+axis*slope).normalized(),linear)
		b.indices.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
		if cap_start: b.tri(from,from+w*radius,from+v*radius,color)
		if cap_end: b.tri(to,to+v*end,to+w*end,color)

static func ring(b: Art, p: Vector3, radii: Vector2, width: float, color: Color) -> void:
	for i in 18:
		var a := TAU*i/18
		var c := TAU*(i+1)/18
		seam(b,p+Vector3(cos(a)*radii.x,sin(a)*radii.y,0),p+Vector3(cos(c)*radii.x,sin(c)*radii.y,0),color,width)

static func button(b: Art, p: Vector3, radius: float, color: Color) -> void:
	b.ball(p,Vector3(radius,radius,0.012),color,10,6)

static func collar(b: Art, y: float, color: Color, width := 0.13) -> void:
	for side in [-1,1]:
		b.tri(Vector3(side*0.04,y,0.135),Vector3(side*width,y-0.035,0.185),Vector3(side*0.082,y-0.14,0.196),color)

static func meshes(person: String, cloth: Color, skin: Color) -> Dictionary:
	var key := person+cloth.to_html()
	if cache.has(key): return cache[key]
	var p := profile(person)
	var w: float = p.width
	var robot: bool = p.style=="robot"
	var hair := Color(HAIR.get(person,"493345"))
	var body := Art.new()
	if robot: robot_body(body,cloth,w)
	else: human_body(body,person,p,cloth,skin)
	var head := Art.new()
	if robot: robot_head(head,cloth)
	else: human_head(head,person,p,skin,hair,cloth)
	var result := {"body":body.mesh(),"head":head.mesh(),"profile":p,"limbs":[],"lower":[]}
	for side in [-1,1]:
		var leg := Art.new()
		var calf := Art.new()
		var arm := Art.new()
		var forearm := Art.new()
		make_leg(leg,calf,person,p,cloth,side)
		make_arm(arm,forearm,person,p,cloth,skin,side)
		result.limbs.append(leg.mesh())
		result.limbs.append(arm.mesh())
		result.lower.append(calf.mesh())
		result.lower.append(forearm.mesh())
	cache[key] = result
	return result

static func human_body(b: Art, who: String, p: Dictionary, cloth: Color, skin: Color) -> void:
	var w: float = p.width
	var style: String = p.style
	var hem := 0.49 if style=="workcoat" else 0.71
	var shirt := CREAM if style in ["bomber","workshirt","overalls"] else cloth
	var torso := shirt if style=="overalls" else cloth
	loft(b,[Vector4(hem,0.21*w,0.16,0),Vector4(hem+0.035,0.238*w,0.178,0),
		Vector4(0.86,0.245*w,0.19,0.008),Vector4(1.10,0.252*w,0.19,0),
		Vector4(1.205,0.237*w,0.159,-0.01),Vector4(1.285,0.115,0.1,0)],torso)
	b.tube(Vector3(0,1.24,0),Vector3(0,1.43,0.012),0.098,skin,0.1,16)
	loft(b,[Vector4(0.62,0.214*w,0.153,0),Vector4(0.72,0.232*w,0.17,0),Vector4(0.75,0.212*w,0.155,0)],INK)
	if style=="bomber":
		var trim := b.normals.size()
		loft(b,[Vector4(0.697,0.235*w,0.18,0),Vector4(0.749,0.237*w,0.181,0)],cloth.darkened(0.31))
		smooth_trim(b,trim)
		collar(b,1.29,cloth.darkened(0.3))
		b.box(Vector3(0,1.003,0.218),Vector3(0.026,0.50,0.027),CREAM)
		button(b,Vector3(0,1.17,0.241),0.019,Color("f6c456"))
		for side in [-1,1]:
			stitch(b,Vector3(side*0.205,0.85,0.143),Vector3(side*0.113,0.82,0.188),cloth.darkened(0.4),0.013)
			stitch(b,Vector3(side*0.15,1.23,0.155),Vector3(side*0.196,0.88,0.183),INK,0.024)
			stitch(b,Vector3(side*0.15,1.22,0.184),Vector3(side*0.192,0.94,0.212),Color("e3b65b"),0.009)
		loft(b,[Vector4(0.77,0.157,0.075,-0.245),Vector4(0.81,0.185,0.1,-0.245),Vector4(1.15,0.18,0.1,-0.245),Vector4(1.22,0.135,0.065,-0.245)],Color("434b67"),16,0.7)
		b.box(Vector3(0,0.898,-0.35),Vector3(0.268,0.14,0.055),Color("e4b455"))
		stitch(b,Vector3(-0.12,1.13,-0.346),Vector3(0.12,1.13,-0.346),SOLE,0.009)
		button(b,Vector3(-0.115,1.097,0.192),0.037,Color("ffd576"))
	elif style=="hoodie":
		b.ball(Vector3(0,1.226,-0.125),Vector3(0.31*w,0.19,0.225),cloth.darkened(0.15),18,10)
		b.ball(Vector3(0,1.272,-0.08),Vector3(0.235,0.114,0.15),cloth.darkened(0.32),14,8)
		b.tube(Vector3(0,1.28,0),Vector3(0,1.40,0),0.094,skin)
		var trim := b.normals.size()
		loft(b,[Vector4(0.7,0.242*w,0.188,0),Vector4(0.75,0.245*w,0.191,0)],cloth.darkened(0.19))
		smooth_trim(b,trim)
		b.box(Vector3(0,0.845,0.213),Vector3(0.29*w,0.14,0.035),cloth.darkened(0.08))
		stitch(b,Vector3(-0.145*w,0.91,0.238),Vector3(-0.095*w,0.845,0.238),cloth.darkened(0.35))
		stitch(b,Vector3(0.145*w,0.91,0.238),Vector3(0.095*w,0.845,0.238),cloth.darkened(0.35))
		for side in [-1,1]:
			stitch(b,Vector3(side*0.062,1.225,0.176),Vector3(side*0.064,1.048,0.223),CREAM,0.009)
			button(b,Vector3(side*0.064,1.044,0.231),0.015,Color("e9bb53"))
		b.box(Vector3(0,0.997,0.218),Vector3(0.11,0.058,0.014),Color("ffd568"))
	elif style=="overalls":
		loft(b,[Vector4(0.65,0.215*w,0.17,0),Vector4(0.71,0.237*w,0.18,0),Vector4(0.91,0.235*w,0.192,0)],cloth.darkened(0.18))
		b.box(Vector3(0,0.987,0.214),Vector3(0.28,0.24,0.035),cloth)
		b.box(Vector3(0,1.0,0.24),Vector3(0.16,0.085,0.013),cloth.lightened(0.14))
		for side in [-1,1]:
			stitch(b,Vector3(side*0.107,1.08,0.228),Vector3(side*0.15,1.245,0.143),cloth,0.028)
			stitch(b,Vector3(side*0.15,1.245,-0.13),Vector3(side*0.14,1.17,-0.19),cloth,0.027)
			stitch(b,Vector3(side*0.14,1.17,-0.19),Vector3(side*0.12,1.06,-0.204),cloth,0.027)
			stitch(b,Vector3(side*0.12,1.06,-0.204),Vector3(side*0.09,0.93,-0.202),cloth,0.027)
			button(b,Vector3(side*0.107,1.084,0.261),0.021,Color("ffcc65"))
		collar(b,1.285,Color("e7d5b4"))
	elif style=="workcoat":
		collar(b,1.285,CREAM,0.18)
		b.box(Vector3(0,0.85,0.22),Vector3(0.025,0.63,0.026),cloth.darkened(0.36))
		for i in 4: button(b,Vector3(0.032,0.67+i*0.12,0.242),0.018,Color("f8d686"))
		for side in [-1,1]:
			b.box(Vector3(side*0.137,0.71,0.202),Vector3(0.15,0.14,0.038),cloth.darkened(0.13))
			stitch(b,Vector3(side*0.137-0.07,0.78,0.231),Vector3(side*0.137+0.07,0.78,0.231),cloth.darkened(0.4),0.009)
		if who=="Otto":
			var strap: Array[Vector3] = [Vector3(-0.19,1.22,0.157),Vector3(-0.12,1.15,0.208),Vector3(0,1.0,0.235),Vector3(0.11,0.89,0.226),Vector3(0.20,0.80,0.192)]
			for i in range(strap.size()-1): stitch(b,strap[i],strap[i+1],Color("5c4050"),0.028)
			b.box(Vector3(0.188,0.81,0.232),Vector3(0.10,0.095,0.029),Color("f4d581"))
			for i in 3:
				b.tube(Vector3(-0.19+i*0.039,0.71,0.213),Vector3(-0.19+i*0.039,0.89,0.213),0.012,[Color("60ddd8"),CREAM,Color("e06d76")][i],0.014,8)
			button(b,Vector3(-0.13,1.06,0.194),0.039,Color("7dd7c8"))
	elif style=="workshirt":
		collar(b,1.285,CREAM,0.17)
		b.box(Vector3(0,0.99,0.219),Vector3(0.024,0.44,0.012),cloth.darkened(0.23))
		for i in 4: button(b,Vector3(0,0.84+i*0.094,0.238),0.012,CREAM)
		for side in [-1,1]:
			b.box(Vector3(side*0.149,1.047,0.207),Vector3(0.15,0.137,0.029),cloth.darkened(0.15))
			stitch(b,Vector3(side*0.149-0.07,1.11,0.233),Vector3(side*0.149+0.07,1.11,0.233),CREAM,0.008)
		loft(b,[Vector4(0.69,0.28,0.176,0),Vector4(0.735,0.278,0.177,0)],Color("684843"))
		b.box(Vector3(0,0.712,0.189),Vector3(0.075,0.055,0.02),Color("f1cc7c"))
	else:
		collar(b,1.285,CREAM,0.15)
		for side in [-1,1]:
			stitch(b,Vector3(side*0.13,1.23,0.13),Vector3(0,0.965,0.203),cloth.darkened(0.3),0.018)
		for i in 3: button(b,Vector3(0,0.79+i*0.08,0.211),0.014,CREAM)
		if who in ["Claire","Agent Claire"]:
			button(b,Vector3(-0.163,1.12,0.171),0.035,Color("ffd277"))
			button(b,Vector3(-0.163,1.12,0.184),0.014,Color("6c9b93"))
			b.tri(Vector3(-0.08,1.27,0.12),Vector3(0.04,1.26,0.15),Vector3(0.105,1.045,0.208),Color("83cfbb"))

static func human_head(b: Art, who: String, p: Dictionary, skin: Color, hair: Color, cloth: Color) -> void:
	loft(b,[Vector4(-0.305,0.105,0.105,0),Vector4(-0.25,0.218,0.19,0),Vector4(-0.13,0.284,0.247,0),
		Vector4(0.025,0.316,0.268,0),Vector4(0.18,0.301,0.247,-0.013),Vector4(0.29,0.234,0.20,-0.02),Vector4(0.345,0.08,0.075,-0.026)],skin,30)
	for side in [-1,1]:
		b.ball(Vector3(side*0.315,-0.018,0),Vector3(0.064,0.1,0.056),skin,12,8)
		b.ball(Vector3(side*0.343,-0.02,0.029),Vector3(0.024,0.055,0.028),skin.darkened(0.16),10,6)
		if who in ["Alex","Toby","Maya"]:
			b.ball(Vector3(side*0.222,-0.123,0.194),Vector3(0.055,0.035,0.018),skin.lerp(Color("da7470"),0.32),12,6)
	var nose := Vector3(0.049,0.066,0.072)
	if who=="Otto": nose = Vector3(0.069,0.083,0.102)
	elif who=="Greg": nose = Vector3(0.07,0.06,0.076)
	b.ball(Vector3(0,-0.064,0.27),nose,skin.lightened(0.04),14,9)
	b.ball(Vector3(0,-0.096,0.3),Vector3(nose.x*0.9,0.029,nose.z*0.63),skin,12,7)
	if who=="Otto" or who=="Old local":
		# A visible bald crown and silver side tufts; goggles sit above the brows.
		for side in [-1,1]:
			b.ball(Vector3(side*0.277,0.075,-0.092),Vector3(0.09,0.18,0.19),hair,14,9)
			for i in 3:
				b.tube(Vector3(side*0.285,0.1+i*0.06,-0.085),Vector3(side*(0.38-i*0.012),0.15+i*0.075,-0.035),0.052,hair,0.008,10)
			b.ball(Vector3(side*0.064,-0.145,0.26),Vector3(0.076,0.029,0.035),hair,12,7)
		if who=="Otto":
			seam(b,Vector3(-0.315,0.187,-0.055),Vector3(0.315,0.187,-0.055),Color("775249"),0.037)
			for side in [-1,1]:
				var g := Vector3(side*0.143,0.246,0.199)
				b.ball(g,Vector3(0.121,0.095,0.055),Color("8e643e"),16,10)
				b.ball(g+Vector3(0,0,0.043),Vector3(0.095,0.073,0.016),Color("76d9dc"),16,10)
				ring(b,g+Vector3(0,0,0.045),Vector2(0.106,0.084),0.012,Color("e8bc68"))
				seam(b,g+Vector3(-0.036,0.025,0.061),g+Vector3(0.015,0.052,0.061),CREAM,0.009)
			seam(b,Vector3(-0.036,0.246,0.243),Vector3(0.036,0.246,0.243),Color("9a703d"),0.012)
	else:
		b.ball(Vector3(0,0.174,-0.108),Vector3(0.32,0.211,0.24),hair,20,12)
		match who:
			"Alex":
				for i in 3:
					b.ball(Vector3(-0.17+i*0.107,0.22+i*0.025,0.108),Vector3(0.13,0.085,0.10),hair,14,8)
				loft(b,[Vector4(0.234,0.335,0.279,-0.046),Vector4(0.264,0.339,0.282,-0.046),Vector4(0.329,0.314,0.261,-0.05),Vector4(0.393,0.255,0.213,-0.054),Vector4(0.435,0.155,0.13,-0.057),Vector4(0.449,0.035,0.03,-0.057)],cloth,28)
				b.ball(Vector3(0,0.246,-0.338),Vector3(0.281,0.022,0.213),cloth.darkened(0.18),26,8)
				button(b,Vector3(0,0.443,-0.054),0.025,cloth.darkened(0.14))
				button(b,Vector3(0.075,0.303,0.22),0.035,Color("ffe091"))
				for side in [-1,1]: b.ball(Vector3(side*0.28,0.083,-0.04),Vector3(0.049,0.13,0.078),hair,10,7)
			"Maya":
				b.ball(Vector3(-0.01,0.302,0.054),Vector3(0.24,0.068,0.161),hair,20,12)
				b.ball(Vector3(0.234,0.317,-0.18),Vector3(0.178,0.173,0.172),hair,16,10)
				b.ball(Vector3(-0.247,0.017,-0.103),Vector3(0.108,0.267,0.19),hair,18,10)
				b.ball(Vector3(-0.135,0.223,0.122),Vector3(0.155,0.09,0.106),hair,18,10)
				b.ball(Vector3(0.08,0.273,0.092),Vector3(0.18,0.076,0.117),hair,18,10)
				seam(b,Vector3(0.205,0.202,0.181),Vector3(0.263,0.142,0.152),Color("ffd06d"),0.012)
				seam(b,Vector3(0.23,0.215,0.158),Vector3(0.28,0.164,0.124),Color("7fe3d5"),0.011)
			"Claire", "Agent Claire":
				b.ball(Vector3(-0.11,0.248,0.098),Vector3(0.218,0.102,0.123),hair,18,10)
				b.ball(Vector3(0.247,0.085,-0.049),Vector3(0.076,0.183,0.17),hair,14,9)
				for i in 4:
					b.ball(Vector3(0.2+0.015*sin(i*2.6),0.157-i*0.094,-0.225),Vector3(0.078-i*0.009,0.069,0.078-i*0.009),hair,12,8)
				for side in [-1,1]: ring(b,Vector3(side*0.334,-0.082,0.038),Vector2(0.027,0.035),0.008,Color("efc86d"))
			"Greg":
				b.ball(Vector3(-0.08,0.267,0.071),Vector3(0.257,0.112,0.15),hair,20,10)
				for i in 3: seam(b,Vector3(-0.24+i*0.076,0.28,0.132),Vector3(-0.11+i*0.075,0.349,-0.025),hair.lightened(0.12),0.009)
				for side in [-1,1]:
					b.ball(Vector3(side*0.062,-0.147,0.245),Vector3(0.073,0.023,0.025),hair,12,6)
					b.ball(Vector3(side*0.285,0.028,-0.039),Vector3(0.038,0.105,0.081),hair,10,7)
			_:
				# The younger silhouettes have a low, asymmetric swept fringe.
				for i in 4:
					b.ball(Vector3(-0.19+i*0.112,0.22+0.024*i,0.083),Vector3(0.13,0.106,0.143),hair,14,8)
				if who=="Toby": b.ball(Vector3(0.229,0.29,-0.025),Vector3(0.105,0.16,0.117),hair,14,8)
	if who=="Maren":
		b.ball(Vector3(0,0.29,0),Vector3(0.49,0.037,0.38),Color("e8bc64"),22,6)
		loft(b,[Vector4(0.29,0.32,0.255,0),Vector4(0.48,0.275,0.22,0),Vector4(0.51,0.22,0.18,0)],Color("f3ce7a"))
		loft(b,[Vector4(0.31,0.323,0.258,0),Vector4(0.35,0.315,0.251,0)],Color("8b5652"))
	if who=="Principal Finkler":
		for side in [-1,1]: b.box(Vector3(side*0.077,-0.15,0.246),Vector3(0.14,0.035,0.025),hair)

static func make_leg(top: Art, lower: Art, who: String, p: Dictionary, cloth: Color, side: int) -> void:
	var w: float = p.width
	var robot: bool = p.style=="robot"
	var pants := Color("3c4764") if p.style!="overalls" else cloth.darkened(0.23)
	if robot: pants = Color("677586")
	sleeve(top,Vector3.ZERO,Vector3(0,-0.285,0),0.108*w,0.085*w,pants)
	lower.ball(Vector3.ZERO,Vector3.ONE*0.078*w,pants,16,10)
	sleeve(lower,Vector3(0,0.01,0),Vector3(0,-0.272,0),0.085*w,0.073*w,pants,false)
	if robot:
		for i in 3:
			lower.tube(Vector3(0,-0.045-i*0.06,0),Vector3(0,-0.068-i*0.06,0),0.091,INK,-1,12)
		lower.ball(Vector3(side*0.081,0,0),Vector3(0.027,0.06,0.06),Color("deb761"),12,7)
	else:
		seam(top,Vector3(side*0.107*w,-0.03,0),Vector3(side*0.084*w,-0.24,0),pants.lightened(0.16),0.007)
		lower.tube(Vector3(0,-0.243,0),Vector3(0,-0.283,0),0.083*w,pants.lightened(0.10),0.083*w,14)
	var shoe := INK if who!="Otto" else Color("744b43")
	if who=="Toby": shoe = cloth.darkened(0.35)
	# Sculpted toe and flat sole: the lowest vertices rest exactly at the ground.
	loft(lower,[Vector4(-0.39,0.112*w,0.172,0.067),Vector4(-0.365,0.125*w,0.19,0.071),Vector4(-0.333,0.122*w,0.184,0.072)],SOLE,16,0.7)
	loft(lower,[Vector4(-0.332,0.12*w,0.179,0.071),Vector4(-0.286,0.113*w,0.16,0.067),Vector4(-0.238,0.08*w,0.106,0.019)],shoe,16,0.8)
	lower.box(Vector3(0,-0.285,0.129),Vector3(0.11,0.025,0.12),shoe.lightened(0.17),Basis(Vector3.RIGHT,-0.3))
	if not robot:
		for i in 3: seam(lower,Vector3(-0.045,-0.273-i*0.011,0.117+i*0.025),Vector3(0.045,-0.273-i*0.011,0.117+i*0.025),CREAM,0.006)
	else: lower.box(Vector3(0,-0.29,0.18),Vector3(0.14,0.04,0.036),cloth)

static func make_arm(top: Art, lower: Art, who: String, p: Dictionary, cloth: Color, skin: Color, side: int) -> void:
	var robot: bool = p.style=="robot"
	var short_sleeves: bool = p.style in ["overalls","workshirt"]
	var fabric := CREAM if p.style=="overalls" else cloth
	var fore := skin if short_sleeves else fabric
	if robot: fore = Color("71808b")
	top.ball(Vector3(0,-0.015,0),Vector3(0.112,0.115,0.108),fabric,18,10)
	if short_sleeves:
		sleeve(top,Vector3(0,-0.03,0),Vector3(side*0.027,-0.213,0),0.107,0.088,fabric)
		sleeve(top,Vector3(side*0.027,-0.207,0),Vector3(side*0.035,-0.267,0),0.098,0.096,fabric.lightened(0.16),false)
	else:
		sleeve(top,Vector3(0,-0.03,0),Vector3(side*0.035,-0.27,0),0.107,0.082,fabric)
	lower.ball(Vector3.ZERO,Vector3.ONE*0.075,fore,16,10)
	sleeve(lower,Vector3(0,0.012,0),Vector3(side*0.019,-0.195,0.015),0.082,0.061,fore,false)
	sleeve(lower,Vector3(side*0.019,-0.194,0.015),Vector3(side*0.024,-0.238,0.019),0.063 if short_sleeves else 0.068,0.058 if short_sleeves else 0.067,fore if short_sleeves else fabric.darkened(0.22),false)
	var hand := Color("d4c8aa") if robot else skin
	var hand_start := lower.normals.size()
	lower.ball(Vector3(side*0.024,-0.267,0.027),Vector3(0.067,0.069,0.052),hand,16,10)
	# Three soft finger lobes and an opposing thumb make a readable cartoon hand.
	for finger in 3:
		lower.ball(Vector3(side*0.024+(finger-1)*0.035,-0.308-(0.008 if finger==1 else 0),0.03),Vector3(0.024,0.035,0.045),hand,12,8)
	lower.ball(Vector3(-side*0.028,-0.252,0.066),Vector3(0.027,0.044,0.032),hand,12,8)
	for i in range(hand_start,lower.normals.size()): lower.normals[i] = Vector3.BACK
	if robot:
		top.ball(Vector3(side*0.099,0,0),Vector3(0.027,0.066,0.066),Color("e4b764"),12,8)
		for i in 2: lower.tube(Vector3(side*0.01,-0.06-i*0.065,0),Vector3(side*0.01,-0.083-i*0.065,0),0.088,INK,-1,12)
	elif who=="Toby" and side==1:
		sleeve(lower,Vector3(side*0.02,-0.19,0.014),Vector3(side*0.024,-0.23,0.018),0.074,0.074,Color("e9ba56"),false)
		lower.box(Vector3(0.025,-0.212,0.099),Vector3(0.078,0.049,0.02),INK)

static func robot_body(b: Art, cloth: Color, w: float) -> void:
	loft(b,[Vector4(0.68,0.19*w,0.14,0),Vector4(0.72,0.25*w,0.185,0),Vector4(1.16,0.267*w,0.19,0),Vector4(1.23,0.22*w,0.16,0)],cloth,20,0.55)
	b.tube(Vector3(0,1.23,0),Vector3(0,1.4,0),0.087,INK,0.087,14)
	b.box(Vector3(0,0.972,0.197),Vector3(0.36,0.288,0.035),INK)
	b.box(Vector3(0,1.015,0.22),Vector3(0.29,0.11,0.02),Color("6d8791"))
	for i in 4: b.box(Vector3(-0.104+i*0.068,1.015,0.236),Vector3(0.037,0.07,0.014),[Color("7ae3d4"),Color("f8cd74")][i%2])
	for side in [-1,1]:
		button(b,Vector3(side*0.08,0.892,0.227),0.035,Color("dc9b62") if side==1 else Color("7bc9c9"))
		for y in [0.76,1.17]: button(b,Vector3(side*0.207,y,0.185),0.016,INK)

static func robot_head(b: Art, cloth: Color) -> void:
	loft(b,[Vector4(-0.28,0.29,0.19,0),Vector4(-0.23,0.36,0.232,0),Vector4(0.225,0.36,0.232,0),Vector4(0.28,0.29,0.19,0)],cloth,24,0.42)
	b.box(Vector3(0,-0.005,0.233),Vector3(0.59,0.383,0.025),INK)
	for side in [-1,1]:
		b.tube(Vector3(side*0.345,0,0),Vector3(side*0.405,0,0),0.098,INK,-1,14)
		b.tube(Vector3(side*0.403,0,0),Vector3(side*0.43,0,0),0.07,Color("c39666"),0.07,14)
		button(b,Vector3(side*0.313,-0.219,0.218),0.017,INK)
	seam(b,Vector3(0.15,0.25,0),Vector3(0.24,0.46,0),INK,0.021)
	b.ball(Vector3(0.24,0.46,0),Vector3.ONE*0.066,Color("f08869"),14,9)
	for i in 5: b.box(Vector3(0,0.13-i*0.061,-0.237),Vector3(0.38,0.024,0.018),INK)

static func expression(person: String, skin: Color, mood: String, frame: int, emotion := "neutral") -> ArrayMesh:
	var key := person+skin.to_html()+mood+emotion+str(frame)
	if expressions.has(key): return expressions[key]
	var p := profile(person)
	var b := Art.new()
	if p.style=="robot": robot_face(b,mood,frame,emotion)
	else:
		human_face(b,person,p,skin,"happy" if mood=="smile" and emotion=="neutral" else emotion,frame)
		for i in b.normals.size(): b.normals[i] = Vector3.BACK
	var mesh := b.mesh()
	expressions[key] = mesh
	return mesh

static func human_face(b: Art, who: String, p: Dictionary, skin: Color, emotion: String, frame: int) -> void:
	var eye: Vector2 = p.eye
	var sleepy := frame==2
	var happy := emotion=="happy"
	var worried := emotion=="worried"
	var surprised := emotion=="surprised"
	eye.y *= 0.83 if happy else (1.12 if surprised else (0.96 if worried else 1.0))
	for side in [-1,1]:
		var x: float = side*0.135
		if sleepy:
			b.ball(Vector3(x,0.033,0.251),Vector3(eye.x,eye.y,0.04),skin,20,12)
			stitch(b,Vector3(x-eye.x*0.84,0.017,0.276),Vector3(x,0.01,0.289),INK,0.007)
			stitch(b,Vector3(x,0.01,0.289),Vector3(x+eye.x*0.84,0.017,0.276),INK,0.007)
		else:
			b.ball(Vector3(x,0.041,0.238),Vector3(eye.x+0.007,eye.y+0.007,0.047),INK,24,14)
			b.ball(Vector3(x,0.041,0.25),Vector3(eye.x,eye.y,0.044),CREAM,24,14)
			var iris_size := 0.84 if surprised else 1.0
			b.ball(Vector3(x+0.004,0.041,0.292),Vector3(0.037,0.048,0.012)*iris_size,p.iris,18,10)
			b.ball(Vector3(x+0.004,0.041,0.303),Vector3(0.021,0.034,0.008)*iris_size,INK,16,10)
			b.ball(Vector3(x-0.007,0.061,0.311),Vector3(0.01,0.013,0.005),Color.WHITE,10,6)
		var brow := Color(HAIR.get(who,"493345"))
		var by := 0.071+eye.y+(0.024 if surprised else 0.0)
		var inside := Vector3(x-side*eye.x*0.73,by+(0.032 if worried else 0.001),0.235)
		var outside := Vector3(x+side*eye.x*0.77,by-(0.024 if worried else 0.004),0.235)
		var middle := (inside+outside)*0.5+Vector3(0,0.022 if happy or surprised else 0.008,0.007)
		stitch(b,inside,middle,brow,0.013 if who in ["Otto","Greg"] else 0.01)
		stitch(b,middle,outside,brow,0.013 if who in ["Otto","Greg"] else 0.01)
		if who=="Maya": stitch(b,Vector3(x+side*eye.x*0.83,0.085,0.265),Vector3(x+side*(eye.x+0.019),0.104,0.241),INK,0.006)
	if frame in [1,3] or surprised:
		var width := 0.048 if surprised else (0.086 if happy else 0.071)
		var height := 0.055 if surprised else (0.025 if frame==3 else 0.042)
		b.ball(Vector3(0,-0.202,0.229),Vector3(width,height,0.014),INK,22,12)
		if not surprised:
			b.ball(Vector3(0,-0.202-height*0.52,0.243),Vector3(width*0.55,0.011,0.005),Color("e69185"),14,8)
			b.box(Vector3(0,-0.202+height*0.58,0.241),Vector3(width*1.35,0.011,0.009),CREAM)
	else:
		var width := 0.086 if happy else 0.067
		var bend := -0.027 if happy else (0.017 if worried else -0.008)
		var last := Vector3(-width,-0.186,0.23)
		for i in range(1,10):
			var x := -width+2*width*i/9
			var next := Vector3(x,-0.186+bend*(1-pow(x/width,2)),0.235-absf(x)*0.05)
			stitch(b,last,next,INK,0.006)
			last = next

static func robot_face(b: Art, mood: String, frame: int, emotion: String) -> void:
	var c := Color({"friendly":"ffc96b","scanning":"75e9ed","rogue":"f56969","dizzy":"f7ac64"}.get(mood,"ffc96b"))
	for side in [-1,1]:
		var x: float = side*0.139
		if mood=="dizzy":
			for i in 20:
				var a := i*0.51
				var d := (i+1)*0.51
				stitch(b,Vector3(x+cos(a)*i*0.0028,0.04+sin(a)*i*0.003,0.251),Vector3(x+cos(d)*(i+1)*0.0028,0.04+sin(d)*(i+1)*0.003,0.251),c,0.006)
		else:
			var height := 0.016 if frame==2 else (0.091 if emotion=="happy" else 0.135)
			b.box(Vector3(x,0.042,0.251),Vector3(0.076,height,0.009),c)
			if mood=="rogue" or emotion=="worried": b.box(Vector3(x,0.119,0.258),Vector3(0.11,0.035,0.012),INK,Basis(Vector3.BACK,side*0.32 if emotion=="worried" else -side*0.4))
	if emotion=="surprised":
		ring(b,Vector3(0,-0.11,0.253),Vector2(0.033,0.042),0.007,c)
	elif emotion=="happy":
		stitch(b,Vector3(-0.088,-0.09,0.253),Vector3(0,-0.131,0.253),c,0.009)
		stitch(b,Vector3(0,-0.131,0.253),Vector3(0.088,-0.09,0.253),c,0.009)
	else: b.box(Vector3(0,-0.111,0.252),Vector3(0.17,0.04 if frame in [1,3] else 0.016,0.009),c)
