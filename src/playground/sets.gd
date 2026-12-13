extends "res://scripts/yard.gd"
const Rules = preload("rules.gd")
const Worlds = preload("res://scripts/worlds.gd")
const Motors = preload("vehicles.gd")
const PINK := Color("fe5ea6")
const VIOLET := Color("9b78e6")
const SKY := ["87e7ff","ffc66e","93efff","ffe899","9875d1","946fc3","714caa","8ae8ff","a2daf3"]
const GROUND := ["8ee05a","fff4df","baf4e0","63c77e","9074a8","977896","675987","92db61","95d16c"]
var stop := 0
var time := 0.0
var cast := {}
var props := {}
var car: Node3D
var item: Node3D
var fracture: Node3D
var positions: Array[Transform3D] = []
var crowd: MultiMesh
var traffic: MultiMesh
var bystanders: Array[MeshInstance3D] = []
var wardens: Array[Node3D] = []
var board: Label3D
var flowers: MeshInstance3D
var tiles: MeshInstance3D
var bubble: MeshInstance3D
var drops: MultiMesh
var confetti: MultiMesh
var eyes_on := true
var beetles: Array[Node3D] = []
var chalk: Sprite3D
var ink := Image.create(768,384,false,Image.FORMAT_RGBA8)
var chalk_tex: ImageTexture
var rings: Array[Node3D] = []
var pins: Array[Vector3] = []
var comet: Node3D
var road: MultiMesh
var ants: MultiMesh

func can_step(p: Vector3) -> bool:
	if absf(p.x)>31 or p.z>33 or p.z< -32: return false
	for a in solids:
		if a.grow(0.32).has_point(p+Vector3.UP): return false
	return true

func floor_at(_p: Vector3) -> float:
	return 0

func person(id: String, p: Vector3, angle := 0.0) -> Actor:
	var a := npc(id,p,angle)
	cast[id] = a
	return a

func prop(id: String, b: Art, p: Vector3) -> MeshInstance3D:
	var obj := b.make(self,p)
	props[id] = obj
	return obj

func make_set(which: int) -> void:
	stop = which
	opened = true
	var ground := Color(GROUND[stop])
	ground_shade = ground.darkened(0.16)
	art.box(Vector3(0,-0.22,0),Vector3(240,0.44,240),ground)
	dress_set()
	if stop in [1,2]:
		for side: int in [-1,1]:
			for i in 8:
				var p := Vector3(side*(27+i%2*2),0,32-i*9)
				var h := 8.0+fmod(i*5.67,10.0)
				var col: Color = [CREAM,GOLD,Color("ffe6ab")][i%3] if stop==1 else [MINT,GLASS,CREAM][i%3]
				solid(p+Vector3.UP*h/2,Vector3(11,h,8.7),col)
				for j in 4:
					art.box(p+Vector3(-side*5.55,1.89+j*h/4,0),Vector3(0.18,1.42,6.94),Color("ad80a8") if stop==1 else Color("409baa"))
				art.tube(p+Vector3.UP*h,p+Vector3.UP*(h+0.74),5.7,CREAM,5.4,8)
				art.ball(p+Vector3.UP*h,Vector3(4,3,4),GOLD if stop==1 else MINT)
			for i in 18:
				var p := Vector3(side*19,0,35-i*4.0)
				art.box(p+Vector3.UP*0.04,Vector3(3.6,0.1,3.95),CREAM)
				if i%3==0:
					art.tube(p,p+Vector3.UP*3.2,0.09,DARK)
					art.ball(p+Vector3.UP*3.3,Vector3.ONE*0.49,GOLD)
	if stop in [1,2,3]:
		var r := Worlds.new()
		add_child(r)
		fracture = r.rift(Vector3(8,2,-21),0.94)
		fracture.visible = false
		var part := Art.new()
		if stop==1:
			part.tube(Vector3.DOWN*0.63,Vector3.UP*0.46,0.44,CYAN)
			for s in [-1,1]:
				part.tube(Vector3(s*0.24,0.44,0),Vector3(s*0.24,0.85,0),0.076,GOLD)
		else:
			for i in 24:
				var p := Vector3(cos(i*0.93)*0.53,0.07*i-0.84,sin(i*0.93)*0.53)
				part.tube(p,p.rotated(Vector3.UP,-0.93)+Vector3.UP*0.07,0.093,PINK)
		item = part.make(self,Vector3(0,1.6,-17))
		if stop==3: item.visible = false
		else: art.tube(Vector3(0,0,-17),Vector3(0,0.87,-17),1.3,DARK,0.86)
	match stop:
		1: applause()
		2: therapy()
		3: compost()
		4: porch()
		5: driveway()
		6: highway()
		7: school()
		8: driveway()
	art.make(self)
	art = null

func miniature(col: Color, guard := false) -> Art:
	# One vertex-coloured mesh is shared by every crowd instance. Keep the facial
	# features and clothes readable at street distance without individual rigs.
	var b := Art.new()
	var palette := int(col.to_rgba32())%3
	var skin := Color(["eeb184","ca8c66","ad7559"][palette])
	var hair := Color(["493445","694335","383a50"][palette])
	var trousers := col.darkened(0.61) if guard else Color("3e4864")
	b.box(Vector3(0,0.63,0),Vector3(0.42,0.18,0.31),trousers)
	b.tube(Vector3(0,0.67,0),Vector3(0,1.15,0),0.22,col,0.275,8)
	b.tube(Vector3(0,1.16,0),Vector3(0,1.34,0),0.085,skin,-1,6)
	b.box(Vector3(0,1.02,0.247),Vector3(0.12,0.26,0.032),CREAM)
	b.ball(Vector3(0,1.55,0),Vector3(0.30,0.34,0.27),skin,10,7)
	b.ball(Vector3(0,1.76,-0.055),Vector3(0.315,0.19,0.275),hair,8,4)
	if not guard:
		b.ball(Vector3(-0.12,1.80,0.10),Vector3(0.19,0.11,0.17),hair,7,3)
		b.ball(Vector3(0.11,1.77,0.16),Vector3(0.14,0.09,0.12),hair,7,3)
	for side in [-1,1]:
		var hip := Vector3(side*0.12,0.66,0)
		var knee := Vector3(side*0.13,0.36,0.018)
		b.tube(hip,knee,0.082,trousers,0.074,6)
		b.tube(knee,Vector3(side*0.13,0.12,0),0.074,trousers,0.064,6)
		b.ball(Vector3(side*0.13,0.087,0.065),Vector3(0.105,0.083,0.175),DARK,8,4)
		b.box(Vector3(side*0.13,0.025,0.07),Vector3(0.20,0.044,0.30),CREAM if not guard else trousers)
		b.tube(Vector3(side*0.275,1.13,0),Vector3(side*0.38,0.73,0.035),0.09,col,0.066,6)
		b.tube(Vector3(side*0.38,0.73,0.035),Vector3(side*0.39,0.68,0.044),0.071,GOLD if guard else CREAM,-1,6)
		b.ball(Vector3(side*0.39,0.61,0.045),Vector3(0.074,0.095,0.072),DARK if guard else skin,6,4)
		b.ball(Vector3(side*0.30,1.52,0.005),Vector3(0.047,0.073,0.05),skin,6,3)
		b.ball(Vector3(side*0.112,1.58,0.245),Vector3(0.094,0.12,0.044),CREAM,6,4)
		b.ball(Vector3(side*0.109,1.575,0.286),Vector3(0.033,0.052,0.023),DARK,5,3)
		b.tube(Vector3(side*0.112-0.066,1.72,0.23),Vector3(side*0.112+0.066,1.725,0.23),0.019,hair,-1,4)
		b.box(Vector3(side*0.087,1.13,0.255),Vector3(0.105,0.13,0.038),GOLD if guard else col.lightened(0.22),Basis(Vector3.BACK,side*0.4))
	b.ball(Vector3(0,1.50,0.278),Vector3(0.05,0.065,0.068),skin,6,4)
	b.tube(Vector3(-0.065,1.407,0.247),Vector3(0.065,1.401,0.247),0.012,DARK,-1,4)
	if guard:
		b.tube(Vector3.UP*1.80,Vector3.UP*2.02,0.33,DARK,0.285,10)
		b.box(Vector3(0,1.82,0.28),Vector3(0.49,0.053,0.26),GOLD)
		b.box(Vector3(0,1.94,0.298),Vector3(0.085,0.115,0.04),GOLD)
		b.box(Vector3(0,0.87,0.243),Vector3(0.42,0.30,0.06),col.lightened(0.18))
		b.box(Vector3(0,0.69,0.214),Vector3(0.45,0.07,0.045),DARK)
		b.tube(Vector3(-0.19,1.16,0.264),Vector3(0.18,0.71,0.251),0.032,GOLD,-1,5)
		b.box(Vector3(0.14,1.06,0.297),Vector3(0.083,0.10,0.04),GOLD)
		b.box(Vector3(0.43,0.91,0.10),Vector3(0.15,0.22,0.38),DARK)
	return b

func instances(b: Art, count: int) -> MultiMesh:
	var transforms: Array[Transform3D] = []
	transforms.resize(count)
	transforms.fill(Transform3D.IDENTITY)
	return b.scatter(self,transforms).multimesh

func applause() -> void:
	car = Motors.build(self,"van",Vector3(-4,0,15))
	sign_text(Vector3(-4,3.64,15),"NEWS  •  8",0.01).reparent(car)
	var h := Rules.HYDRANT
	art.tube(h,h+Vector3.UP*1.51,0.41,Color("9898a2"))
	art.tube(h+Vector3(-0.7,0.86,0),h+Vector3(0.7,0.86,0),0.21,Color("a9a8ae"))
	art.ball(h+Vector3.UP*1.48,Vector3(0.52,0.25,0.52),Color("d4cfc9"))
	var center := Vector3(0,0,-17)
	art.tube(center,center+Vector3.UP*0.12,8.43,GOLD,-1,32)
	art.tube(center+Vector3.UP*0.13,center+Vector3.UP*0.21,7.73,CREAM,-1,32)
	var camera_rig := Art.new()
	for i in 8:
		var p := center+Vector3(7.5*cos(PI*i/4),0,7.5*sin(PI*i/4))
		art.tube(p,p+Vector3.UP*4,0.15,DARK)
		art.box(p+Vector3.UP*4,Vector3(0.75,0.51,0.82),WOOD)
		camera_rig.ball(p+Vector3(0,4,0.41),Vector3.ONE*0.23,PINK)
	prop("recording",camera_rig,Vector3.ZERO)
	sign_text(Vector3(0,5.3,-18),"THE VANITY ROUNDABOUT",0.019)
	sign_text(Vector3(-14,6,1),"THE BOUTIQUE OF\nBORROWED SCARS",0.015)
	sign_text(Vector3(13,5.44,10),"RECEIPTS PARKWAY\n4 mph   /   4 tons",0.014)
	for side: int in [-1,1]:
		art.box(Vector3(side*12,0.01,0),Vector3(8,0.035,105),Color("d4af8a"))
		for i in 26:
			art.box(Vector3(side*12,0.04,51-i*4),Vector3(0.11,0.04,2),CREAM)
		for i in 3:
			var actor := miniature(PINK if side==1 else CYAN)
			actor.box(Vector3(0.41,1,0.46),Vector3(0.19,0.16,0.55),GOLD)
			actor.make(self,Vector3(-15+i,0,side*3)).rotation.y = PI if side==1 else 0
	sign_text(Vector3(-14,3.26,-2),"SAINTS OF AUTHENTIC TRAUMA",0.006)
	sign_text(Vector3(-14,2.52,3),"KINGS OF PURE SELF-RELIANCE",0.006)
	for i in 6:
		var citizen := miniature(VIOLET).make(self,Vector3(7+i%2*2,0,16-i*4))
		bystanders.append(citizen)
	var scraps := Art.new()
	scraps.box(Vector3.ZERO,Vector3(0.14,0.17,0.09),PINK)
	scraps.box(Vector3(0.21,0.23,0),Vector3(0.19,0.1,0.075),CYAN)
	confetti = instances(scraps,32)
	positions.resize(Rules.GUARDS+Rules.DRIVERS)
	positions.fill(Transform3D.IDENTITY)
	crowd = instances(miniature(Color("645696"),true),Rules.GUARDS)
	props.drivers = instances(miniature(Color("d47752")),Rules.DRIVERS)
	traffic = instances(Motors.slab_car(),Rules.DRIVERS)
	var maya := person("Maya",Vector3(-6,0.43,10))
	var bike := Art.new()
	bike.box(Vector3.ZERO,Vector3(0.47,0.17,1.79),WOOD)
	bike.tube(Vector3(0,0,0.7),Vector3(0,1.28,0.66),0.058,WOOD)
	for s in [-1,1]:
		bike.tube(Vector3(-0.14,0,0.81*s),Vector3(0.14,0,0.81*s),0.27,DARK)
	bike.make(maya,Vector3(0,-0.16,0))
	var drone := Art.new()
	drone.ball(Vector3.ZERO,Vector3(0.57,0.28,0.46),GOLD)
	drone.ball(Vector3(0,0,0.37),Vector3.ONE*0.17,CYAN)
	prop("rank",drone,Vector3(-5,3,10))
	var reward := miniature(GOLD)
	reward.tube(Vector3.DOWN*0.36,Vector3.ZERO,0.78,GOLD)
	var statue_gold := prop("statue",reward,Vector3(-6,0.81,6.9))
	statue_gold.scale *= 2
	var chain := Art.new()
	for i in 12:
		chain.ball(Vector3(0,0,-0.25*i),Vector3(0.087,0.076,0.155),GOLD,7,5)
	chain.ball(Vector3(0,0.98,0.26),Vector3.ONE*0.17,CYAN)
	props.chain = chain.make(maya)
	props.badge = sign_text(Vector3(-6,3.43,10),"PLATINUM ANTI-STATUS PIONEER",0.007)
	for key in ["statue","chain","badge"]: props[key].visible = false

func rush(rules: Rules, camera: Camera3D, dt: float) -> void:
	eyes_on = rules.cameras_on
	props.recording.visible = eyes_on
	for i in Rules.GUARDS+Rules.DRIVERS:
		var guard := i<Rules.GUARDS
		var j := i if guard else i-Rules.GUARDS
		var mesh: MultiMesh = crowd if guard else props.drivers
		var t := positions[i]
		if eyes_on:
			if guard:
				var a := j*TAU/20
				t = Transform3D(Basis(Vector3.UP,a),Vector3(sin(a)*6.42,0.22,-17+cos(a)*6.42))
			else:
				var side := -1 if j%2==0 else 1
				var p := Vector3(side*(10+4*(floori(j/2.0)%2)),0.06,side*(fposmod(floori(j/4.0)*8.4+time*1.788,109)-54.5))
				traffic.set_instance_transform(j,Transform3D(Basis(Vector3.UP,PI if side<0 else 0.0),p))
				t = Transform3D(Basis(Vector3.UP,PI if side<0 else 0.0),p+Vector3.UP*0.41)
		else:
			var v := rules.crowd[i]-t.origin
			t.origin = t.origin.move_toward(rules.crowd[i],dt*14)
			if v.length()>0.09: t.basis = Basis(Vector3.UP,atan2(v.x,v.z))
		positions[i] = t
		mesh.set_instance_transform(j,t)
	for actor in bystanders:
		var watched := -camera.basis.z.dot(camera.position.direction_to(actor.position+Vector3.UP))>0.94
		var passer := false
		for i in Rules.DRIVERS:
			var driver := positions[Rules.GUARDS+i]
			var offset := actor.position-driver.origin
			if offset.length_squared()<14 and driver.basis.z.dot(offset.normalized())>0.58:
				passer = true
				break
		actor.transparency = move_toward(actor.transparency,0.0 if watched or passer else 0.85,dt*3)
	for i in confetti.instance_count:
		var t := fposmod(time*1.74+i*0.716,1)
		confetti.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,t*7),Vector3(-15+i%3,1+3.1*sin(PI*t),(-3+6*t)*(1 if i%2 else -1))))
	var maya: Actor = cast.Maya
	maya.position.z = 10+minf(time,11)*0.5+clampf(time-11,0,10)*0.09
	maya.rotation.y = sin(time*2.5)*(0.43 if time<11 else 0.055)
	props.rank.position = maya.position+Vector3(1,2.3+sin(time*3)*0.2,0)
	props.statue.position.z = maya.position.z-3
	props.badge.position.z = maya.position.z
	for key in ["statue","chain","badge"]: props[key].visible = time>=10.7


func therapy() -> void:
	sign_text(Vector3(0,6,-18),"THE DIAGNOSTIC GAZEBO",0.02)
	art.tube(Vector3(0,4.38,-18),Vector3(0,6.13,-18),7.2,MINT,0.63,8)
	for s in [-1,1]:
		for j in 3:
			art.tube(Vector3(s*5.8,0,-12-j*5),Vector3(s*5.8,4.51,-12-j*5),0.25,CREAM)
			var p := Vector3(s*11,0,8-j*6)
			art.box(p+Vector3.UP*1.38,Vector3(2.15,2.76,1.66),CREAM)
			art.box(p+Vector3(0,1.81,0.86),Vector3(1.79,1.27,0.14),DARK)
			for k in [-1,1]:
				art.ball(p+Vector3(k*0.42,1.82,0.98),Vector3(0.14,0.32,0.1),CYAN)
			var customer := miniature(CREAM)
			customer.box(Vector3(0,1.54,0.31),Vector3(0.74,0.21,0.16),VIOLET)
			customer.make(self,p+Vector3.BACK*2).rotation.y = PI
	art.box(Vector3(0,5.81,-8.7),Vector3(16,3.16,0.31),DARK)
	board = sign_text(Vector3(0,5.81,-8.5),"",0.013)
	sign_text(Vector3(-12,4.1,7),"CONFESSIONAL DRIVE-THRU",0.011)
	sign_text(Vector3(12,4.1,7),"WELLNESS SPEED-TRAP",0.011)
	table(Vector3(5.4,0,6.9),3,0.8,0.51,WOOD)
	person("Old local",Vector3(5.4,0,7.54))
	var laser := Art.new()
	for i in 6:
		laser.tube(Vector3(-25,0.27+i*0.58,-8),Vector3(25,0.27+i*0.58,-8),0.059,PINK)
	prop("laser",laser,Vector3.ZERO)
	for i in 3:
		var w := miniature(Color("46b3a1"),true)
		w.box(Vector3(0,1.58,0.39),Vector3(0.74,0.25,0.1),CYAN)
		wardens.append(w.make(self,Vector3((i-1)*3,0,-6)))
	for i in 5:
		var resident := miniature(CREAM)
		var p := Vector3(i*1.67-3.5,0,-21.1)
		resident.make(self,p)
		var visor := Art.new()
		visor.box(Vector3(0,1.53,0.34),Vector3(0.78,0.24,0.14),CYAN)
		bystanders.append(visor.make(self,p))
	sign_text(Vector3(0,3,-21),"MICRO-INSIGHT   /   3×",0.01)

func wardens_tick(rules: Rules, player: Vector3, questioning: bool, dt: float) -> void:
	eyes_on = not rules.reboot
	props.laser.visible = eyes_on
	for i in 3:
		var w := wardens[i]
		if rules.reboot:
			w.rotation.z = move_toward(w.rotation.z,1.55,dt*4)
		elif questioning:
			var offset := Vector3(sin((i-1)*1.32)*2,0,-1.76+abs(i-1)*1.19)
			w.position = w.position.move_toward(player+offset,dt*7)
			w.rotation.y = atan2(-offset.x,-offset.z)
	for i in bystanders.size():
		bystanders[i].visible = sin(i*3+time*10)>-0.4
	board.text = "POLICE THREAT DATABASE\n"+["#812    HYPER-VIGILANT   38%","#813    SLEEP   4 h    /    WATCH LIST","#814    ATTACHMENT   /   PENDING"][int(time/2)%3] if eyes_on else "ERR: UN-LABELABLE SILENCE\nREBOOTING..."

func compost() -> void:
	var center := Vector3(0,0,-17)
	var breaks := Art.new()
	breaks.tri(Vector3(-0.2,0,0),Vector3(0.12,0,0),Vector3(0.16,0.47,0),GLASS)
	props.shards = instances(breaks,48)
	props.shards.visible_instance_count = 0
	car = Motors.build(self,"beetle",Vector3(0,0,11))
	sign_text(Vector3(0,7,-16),"KRELL’S NO-ROT VILLAGE",0.016)
	sign_text(Vector3(-9,3.9,3),"MAREN’S TIDE PORCH",0.011)
	sign_text(Vector3(10,4,12),"MYCELIUM CAUSEWAY",0.013)
	var shell := Art.new()
	shell.ball(Vector3.ZERO,Vector3(7.12,7,7.12),GLASS,36,22)
	bubble = shell.make(self,center)
	Art.glass(bubble,Color(0.54,0.88,1,0.35))
	var flooring := Art.new()
	var garden := Art.new()
	for x in range(-5,6):
		for z in range(-5,6):
			if x*x+z*z>28: continue
			var p := center+Vector3(x*1.23,0,z*1.23)
			flooring.box(p,Vector3(1.2,0.16,1.2),Color("eeffff"))
			garden.tube(p,p+Vector3.UP*0.74,0.055,Color("357b49"))
			for i in 5:
				garden.ball(p+Vector3(0.2*cos(i*1.26),0.77,0.2*sin(i*1.26)),Vector3(0.2,0.14,0.18),PINK if (x+z)%2 else GOLD,7,4)
			garden.ball(p+Vector3.UP*0.87,Vector3.ONE*0.15,CREAM,7,4)
	tiles = flooring.make(self)
	flowers = garden.make(self)
	flowers.visible = false
	person("Krell",center+Vector3.BACK)
	art.tube(center+Vector3.UP*0.1,center+Vector3.UP*0.14,2.4,Color("fff6ad"))
	var beam := Art.new()
	beam.tube(center,center+Vector3.UP*6,2.4,CREAM,0.46)
	Art.glass(prop("spot",beam,Vector3.ZERO),Color(1,1,0.82,0.17))
	person("Otto",Vector3(-4,0,4))
	person("Maren",Vector3(-6,0,4),1.2)
	var scanner := Art.new()
	scanner.box(Vector3.ZERO,Vector3(0.42,0.31,0.6),DARK)
	scanner.tube(Vector3.ZERO,Vector3(1.34,0,0),0.041,CYAN,0.17)
	prop("scanner",scanner,Vector3(-5.6,1.2,4.21))
	var hog := Art.new()
	hog.ball(Vector3.ZERO,Vector3(1.37,0.79,1.08),Color("628b43"))
	hog.ball(Vector3(0,0,0.89),Vector3(0.71,0.45,0.41),PEACH)
	for s in [-1,1]:
		hog.ball(Vector3(0.32*s,0,1.26),Vector3.ONE*0.087,DARK)
		hog.box(Vector3(0.53*s,0.32,0.91),Vector3(0.26,0.05,0.06),DARK)
		hog.tube(Vector3(0.84*s,0.22,0),Vector3(1.13*s,1,0),0.36,MINT,0)
	prop("hog",hog,Vector3(-4.7,0.71,6.29))
	var battery := Art.new()
	battery.tube(Vector3.ZERO,Vector3.UP*0.51,0.19,CYAN)
	battery.tube(Vector3.UP*0.51,Vector3.UP*0.62,0.12,GOLD)
	prop("battery",battery,Vector3(-4,1.1,4.47))
	for i in 36:
		var x := 11+absf(sin(i*2.63))*13
		var p := Vector3(x*(1 if i%2 else -1),0,32-i*1.83)
		art.tube(p,p+Vector3.UP*5,0.61,CREAM,0.48)
		art.ball(p+Vector3.UP*5.1,Vector3(3.31,1.88,3.36),GOLD if i%3 else Color("ec7850"))
	for i in 4:
		var bug := Art.new()
		bug.ball(Vector3.ZERO,Vector3(1.8,1.05,1.21),Color("297856"))
		for k in [-1,1]:
			bug.ball(Vector3(1.43,0.47,k*0.51),Vector3.ONE*0.44,CREAM)
			bug.ball(Vector3(1.66,0.48,k*0.68),Vector3.ONE*0.2,DARK)
		var b := bug.make(self,Vector3(-12,1,14-i*9))
		var stone := Art.new()
		stone.box(Vector3.ZERO,Vector3(2,2,1.6),Color("a7a186"))
		stone.tube(Vector3.UP,Vector3.UP*1.43,0.72,WOOD)
		stone.make(b,Vector3(3,0,0))
		beetles.append(b)
	var rain := Art.new()
	rain.tube(Vector3.ZERO,Vector3(0.12,0.48,0),0.025,CYAN,-1,4)
	rain.ball(Vector3(0.18,0.8,0),Vector3.ONE*0.083,GOLD,5,4)
	drops = instances(rain,90)
	drops.visible_instance_count = 0

func grow_garden() -> void:
	bubble.visible = false
	tiles.visible = false
	flowers.visible = true
	props.spot.visible = false
	drops.visible_instance_count = drops.instance_count
	props.shatter_time = time
	props.shards.visible_instance_count = 48
	cast.Krell.talking = true

func rain_tick() -> void:
	if not bubble.visible:
		var t: float = time-props.shatter_time
		if t<1.4:
			for i in 48:
				var p := Vector3(sin(i*2.5)*t*5,0.46+t*(6+i%8)-10*t*t,-10+t*cos(i*2.5)*4)
				props.shards.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT,t*5+i),p))
		else:
			props.shards.visible_instance_count = 0
		cast.Krell.head.rotation.z = sin(12*time)*0.12
		cast.Krell.position.y = 0.14+absf(sin(time*7))*0.14
	for i in drops.visible_instance_count:
		var p := Vector3(sin(i*3.8)*6,fposmod(i*2.33-time*4,7),-17+cos(i*5.44)*5.9)
		drops.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	for i in beetles.size():
		var b := beetles[i]
		b.position.x = (-15+fposmod(time*1.44+i*5,10)) if i%2==0 else (7+fposmod(time*1.14,9))
		b.get_child(0).rotation.z = -time
	props.hog.scale.y = 1+0.054*sin(time*2)


func stroke(a: Vector2, b: Vector2, col: Color) -> void:
	var n := maxi(1,ceili(a.distance_to(b)))
	for j in range(n+1):
		var p := Vector2i(a.lerp(b,j/float(n)))
		ink.fill_rect(Rect2i(p-Vector2i(2,2),Vector2i(5,5)),col)
	chalk_tex.update(ink)

func doodle(origin: Vector2, radius: float, col: Color) -> void:
	for i in 28:
		var a := i*TAU/28
		var b := (i+1)*TAU/28
		stroke(origin+Vector2.from_angle(a)*radius*(1+0.23*(i%2)),origin+Vector2.from_angle(b)*radius*(1+0.23*((i+1)%2)),col)
	for s in [-1,1]:
		stroke(origin+Vector2(s*radius*0.35,-radius*0.4),origin+Vector2(s*radius*0.35,0),col)
	stroke(origin+Vector2(-0.5,0.31)*radius,origin+Vector2(0.5,0.56)*radius,col)

func wall(p: Vector3) -> void:
	ink.fill(Color("263958"))
	chalk_tex = ImageTexture.create_from_image(ink)
	chalk = Sprite3D.new()
	add_child(chalk)
	chalk.texture = chalk_tex
	chalk.pixel_size = 0.009
	chalk.position = p
	solid(p+Vector3.FORWARD*0.15,Vector3(7.35,3.86,0.19),WOOD)
	doodle(Vector2(188,203),92,GOLD)

func porch() -> void:
	wall(Vector3(-5,2.16,1))
	person("Maya",Vector3(-8.6,0,2.1),0.97)
	var chain := Art.new()
	for i in 14: chain.ball(Vector3(i*0.12,sin(i*0.36)*0.28,0),Vector3.ONE*0.085,GOLD)
	prop("chain",chain,Vector3(-8.54,1.14,2.3))
	sign_text(Vector3(-5,4.61,1),"THE ERASABLE CHALK WALL",0.011)
	sign_text(Vector3(0,5.8,-21),"THE UN-INDEXED GRAVEL LOT",0.017)
	sign_text(Vector3(6,3.21,-8),"AXIOM 20   /   RING TOSS",0.01)
	for i in 130:
		art.ball(Vector3(sin(i*3.1)*24,0,cos(i*7.36)*32),Vector3(0.19,0.077,0.11),Color("b999a8"),6,4)
	person("Otto",Vector3(4,0,1))
	person("Greg",Vector3(13,0,-4),-PI/2)
	var apple := Art.new()
	apple.ball(Vector3.ZERO,Vector3.ONE*0.15,BRICK)
	apple.make(cast.Greg,Vector3(0.32,1.46,0.44))
	for i in 3:
		var p := Vector3(4.5+i*1.5,0,-7)
		pins.append(p)
		art.tube(p,p+Vector3.UP*1.2,0.079,PINK if i==1 else CYAN)
		art.tube(p,p+Vector3.UP*0.1,0.48,CREAM)
		var ring := Art.new()
		for j in 16:
			ring.tube(Vector3.RIGHT.rotated(Vector3.UP,j*TAU/16)*0.29,Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/16)*0.29,0.05,GOLD,-1,6)
		rings.append(ring.make(self,Vector3(4,1+i*0.12,0)))
	jukebox(Vector3(-10,0,-3))

func jukebox(p: Vector3) -> void:
	art.box(p+Vector3.UP,Vector3(1.84,2,1.04),BRICK)
	art.ball(p+Vector3.UP*1.98,Vector3(0.92,0.91,0.52),GOLD)
	art.box(p+Vector3(0,1.28,0.56),Vector3(1.43,1.71,0.17),DARK)
	for i in 8:
		art.box(p+Vector3(0,0.64+i*0.17,0.69),Vector3(1.23,0.071,0.07),CYAN if i%2 else PINK)

func driveway() -> void:
	art.box(Vector3(0,0,0),Vector3(17,0.07,57),Color("caacb9"))
	art.box(Vector3(0,2.7,-14),Vector3(22,5.4,9),CREAM)
	roof(0,-14,5.4,22.6,9,ROOF)
	window_at(Vector3(-6,2.53,-9.32))
	window_at(Vector3(6,2.53,-9.32))
	art.box(Vector3(0,2,-9.38),Vector3(6.51,4,0.23),WOOD)
	if stop==5:
		jukebox(Vector3(-4.6,0,-5))
		wall(Vector3(0,2.2,-6.23))
		for i in 4:
			art.box(Vector3(-2.3+i*1.48,0.35,-1.1),Vector3(0.87,0.7,0.87),Color("64608f"))
			for slot in 3:
				art.box(Vector3(-2.55+i*1.48+slot*0.25,0.37,-0.65),Vector3(0.13,0.44,0.047),DARK)
			var friend := person(["Toby","Maya","Alex","Otto"][i],Vector3(-2.3+i*1.48,0.03,-0.76))
			friend.pose_seated()
			friend.position.y = 0.70-0.68*friend.stature
			friend.head.rotation.x = -0.24
		car = Motors.build(self,"pickup",Vector3(6,0,8))
		var shooting := Art.new()
		shooting.ball(Vector3.ZERO,Vector3.ONE*1.15,CREAM)
		shooting.tube(Vector3.ZERO,Vector3(-14,5,-1),1,CYAN,0,8)
		comet = shooting.make(self,Vector3(-27,20,-46))
	else:
		var greg := person("Greg",Vector3(-1,0,2),1.15)
		greg.pose_seated()
		greg.position.y = -0.28*greg.stature
		greg.head.rotation.x = 0.34
		for leg in [0,2]:
			greg.limbs[leg].rotation.x = -0.95
			greg.joints[leg].rotation.x = 1.75
		art.ball(Vector3(0,0.043,2.79),Vector3(1.23,0.016,0.68),GLASS)
		art.tube(Vector3(1.42,0,2),Vector3(1.42,0.48,2),0.63,WOOD,0.13)
		var ant := Art.new()
		for i in 3: ant.ball(Vector3(i*0.043,0,0),Vector3.ONE*0.034,DARK,6,4)
		ant.box(Vector3(0.05,0.068,0),Vector3.ONE*0.085,GOLD)
		ants = instances(ant,12)

func highway() -> void:
	car = Motors.build(self,"pickup",Vector3.ZERO)
	art.ball(Vector3(0,32,-194),Vector3.ONE*23,Color("ffac8c"),32,17)
	for i in 26:
		art.ball(Vector3(sin(i*1.75)*118,0,-132-cos(i*3)*14),Vector3(27,6+absf(sin(i*5))*22,23),Color("554777"))
	var segment := Art.new()
	segment.box(Vector3.ZERO,Vector3(14,0.16,20.01),Color("474165"))
	segment.box(Vector3(0,0.09,0),Vector3(0.16,0.01,7),GOLD)
	for s in [-1,1]:
		segment.box(Vector3(s*6.56,0.09,0),Vector3(0.12,0.012,20),CREAM)
		segment.tube(Vector3(s*9,0,0),Vector3(s*9,5,0),0.28,DARK)
		segment.ball(Vector3(s*9,5.3,0),Vector3(2.4,3.1,2.6),Color("654689"))
		segment.box(Vector3(s*8,0.8,-6),Vector3(0.21,1.6,0.25),CREAM)
	road = instances(segment,16)

func school() -> void:
	art.box(Vector3(0,4,-10),Vector3(40,8,5),PEACH)
	for i in 8: window_at(Vector3(-14+i*4,3.5,-7.38))
	sign_text(Vector3(0,6.4,-7.24),"OAKWOOD HIGH",0.028)
	person("Principal Finkler",Vector3(-1.24,0,0),1.27)
	person("Toby",Vector3(0.42,0,0),-1.28)
	person("Alex",Vector3(1.66,0,-0.33),-0.57)
	var paper := Art.new()
	paper.box(Vector3.ZERO,Vector3(0.84,0.57,0.05),CREAM)
	paper.box(Vector3(0,0,0.03),Vector3(0.54,0.079,0.02),BRICK)
	var certificate := prop("paper",paper,Vector3(-0.64,1.21,0.39))
	var title := sign_text(Vector3(-0.64,1.35,0.44),"TIER 4",0.0024)
	title.reparent(certificate)
	var coat := Art.new()
	coat.tube(Vector3.UP*0.59,Vector3.UP*1.31,0.31,Color("a5a5af"),0.37)
	for s in [-1,1]:
		coat.tube(Vector3(s*0.24,1.21,0),Vector3(s*0.32,0.76,0),0.13,Color("a5a5af"))
	props.coat = coat.make(cast.Toby)
	art.tube(Vector3(1.12,0,1.17),Vector3(1.12,0.74,1.17),0.36,DARK,0.46)
	art.tube(Vector3(1.12,0.73,1.17),Vector3(1.12,0.78,1.17),0.46,MINT)

func dress_set() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = stop*813
	if stop in [1,2]:
		# Veined paving, arcade pillars and a skyline behind the plaza.
		for i in 18:
			var col := Color("f7c592") if stop==1 else Color("82d3b8")
			art.box(Vector3(0,0.009,i*4-34),Vector3(16,0.01,0.051),col)
			art.box(Vector3(i-9,0.005,0),Vector3(0.031,0.01,70),col)
			var p := Vector3(-50+6*i,0,-43-rng.randf_range(1,9))
			var h := rng.randf_range(13,31)
			art.tube(p,p+Vector3.UP*h,5.8,col,4.8,9)
			art.tube(p+Vector3.UP*h,p+Vector3.UP*(h+4),4.9,GOLD if stop==1 else CREAM,0.3,9)
			for j in 3:
				art.tube(p+Vector3.UP*(h-j*2.3),p+Vector3.UP*(h-j*2.3+0.27),5.26,CREAM)
		for s in [-1,1]:
			for i in 7:
				var p := Vector3(s*18,0,-26+i*9)
				art.tube(p,p+Vector3.UP*5,0.6,CREAM,0.49)
				art.tube(p,p+Vector3.UP*0.62,0.94,GOLD if stop==1 else MINT,0.84)
				art.tube(p+Vector3.UP*5,p+Vector3.UP*5.6,0.66,GOLD if stop==1 else MINT,0.93)
				art.tube(p+Vector3.UP*5.64,p+Vector3(0,5.64,9),0.24,CREAM)
				if stop==2:
					art.ball(p+Vector3.UP*6.58,Vector3(2.57,2.17,2.51),Color("58bf97"))
		if stop==1:
			sign_text(Vector3(13,3.6,9),"EPISTEMIC CONCRETE",0.009)
			for side in [-1,1]:
				for i in 9:
					var p := Vector3(side*5.1,0.02,i*6-22)
					art.box(p,Vector3(0.88,0.018,0.88),GOLD,Basis(Vector3.UP,PI/4))
					art.box(p+Vector3.UP*0.013,Vector3(0.47,0.021,0.47),CREAM,Basis(Vector3.UP,PI/4))
	if stop==3:
		art.ball(Vector3(-4.73,0.013,5.2),Vector3(3.61,0.06,2.6),Color("a47451"))
		for i in 8:
			art.box(Vector3(-10+i*0.71,0.11,1.6),Vector3(0.68,0.23,4.5),WOOD)
		for i in 75:
			var p := Vector3(rng.randf_range(6.6,26)*(1 if i%2 else -1),0,rng.randf_range(-32,30))
			var h := rng.randf_range(0.5,2.04)
			for j in 4:
				var leaf := Vector3(cos(1.57*j)*0.76,h,sin(1.57*j)*0.76)
				art.tube(p,p+leaf,0.26,Color("438e47"),0.032,6)
				art.ball(p+leaf,Vector3(0.31,0.28,0.28),GOLD if j%2 else PINK,7,4)
		for i in 5:
			var p := Vector3(-3.5+i*1.8,0,-19)
			art.tube(p,p+Vector3.UP*1.2,0.43,CREAM)
			art.ball(p+Vector3.UP*1.53,Vector3.ONE*0.31,Color("91666a"))
			art.tube(p+Vector3.UP*1.74,p+Vector3(0.1,1.97,0),0.055,WOOD)
	if stop in [4,5,6]:
		var stars := Art.new()
		stars.ball(Vector3.ZERO,Vector3.ONE*0.138,Color("fff8df"),5,3)
		var points: Array[Transform3D] = []
		for i in 340:
			points.append(Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-105,105),rng.randf_range(12,71),-101)))
		stars.scatter(self,points)
		if stop==6: return
		art.ball(Vector3(32,16,-74),Vector3.ONE*8,Color("ffdfbb"))
		for i in 35:
			var p := Vector3(sin(i*2.12)*47,0,-43+cos(i*2.12)*9)
			art.ball(p,Vector3(10,rng.randf_range(4,16),8),Color("674e90"),9,6)
		for side in [-1,1]:
			for i in 12:
				var p := Vector3(side*18,0,i*5-30)
				art.box(p+Vector3.UP,Vector3(0.29,2,0.29),WOOD)
				art.box(p+Vector3(0,1.45,2.5),Vector3(0.17,0.2,5),WOOD)
				art.tube(p,p+Vector3.UP*5.1,0.48,Color("543953"))
				for j in 3:
					art.ball(p+Vector3(cos(2.1*j)*1.2,4.6+j,0),Vector3(2.37,2.91,2.3),Color("59457c"))
		if stop==4:
			for x in [-12,12]:
				art.tube(Vector3(x,0,0),Vector3(x,7,0),0.14,WOOD)
			for i in 24:
				var p := Vector3(i-12,7-sin(PI*i/24)*1.43,0)
				art.tube(p,Vector3(i-11,7-sin(PI*(i+1)/24)*1.43,0),0.031,DARK)
				art.ball(p+Vector3.DOWN*0.16,Vector3(0.15,0.21,0.15),GOLD if i%2 else CYAN)
			var drizzle := Art.new()
			drizzle.tube(Vector3.ZERO,Vector3(0.07,0.41,0),0.013,GLASS,-1,4)
			drops = instances(drizzle,72)
	if stop==7:
		for s in [-1,1]:
			art.ball(Vector3(s*6,3.25,-4),Vector3(2.57,2.65,2.43),GRASS)
			art.tube(Vector3(s*6,0,-4),Vector3(s*6,3.61,-4),0.45,WOOD)
		art.box(Vector3(0,0.003,0),Vector3(8.4,0.03,21),CREAM)
