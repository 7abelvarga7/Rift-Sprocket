extends Node3D
const Art = preload("res://scripts/ink_mesh.gd")
const Cast = preload("res://scripts/cast.gd")
const Gorge = preload("res://scripts/gorge.gd")
const NAMES := ["Oakhaven","Verdant Gorge","Polyp Mire","Scrap-Orbital Bazaar","The Unraveling Edge"]
const SKY := ["87e7ff","ffbf93","ffe565","312955","6943aa"]
const CYAN := Color("59f8ff")
const PINK := Color("ff49b4")
const DARK := Color("42345f")
var anchor: Node3D
var pickups: Array[Node3D] = []
var eyes: Array[Node3D] = []
var creatures: Array[Node3D] = []
var gates: Array[Node3D] = []
var obstacles: Array[Vector3] = []
var clerk: Cast
var id := 0
var time := 0.0

func rift(p: Vector3, scale_by: float) -> Node3D:
	var art := Art.new()
	var points := [Vector3(-0.4,4,0),Vector3(1.9,1.6,0),Vector3(1.2,1.3,0),
		Vector3(2.42,-0.72,0),Vector3(0.91,-0.44,0),Vector3(0.06,-3.5,0),
		Vector3(-1.94,-1.25,0),Vector3(-1.31,-0.8,0),Vector3(-2.51,1.2,0),Vector3(-1.24,1,0)]
	for i in points.size():
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i+1)%points.size()]
		art.tube(a,b,0.095,CYAN if i%2==0 else PINK,0.16,6)
		art.tube(a*1.13,b*1.13,0.036,PINK if i%2==0 else CYAN,0.036,5)
		art.tube(a*1.15,a*1.39+Vector3.BACK,0.14,CYAN,0,4)
	var ring := art.make(self,p)
	ring.scale *= scale_by
	return ring

func stars() -> void:
	var star := Art.new()
	star.ball(Vector3.ZERO,Vector3.ONE*0.62,Color("fffbd5"),5,4)
	var list: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	for i in 680:
		list.append(Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1)).normalized()*345))
	star.scatter(self,list)

func highway() -> void:
	stars()
	for i in 7:
		gates.append(rift(Vector3(0,1,-14-i*26),4))
	var rail := Art.new()
	for s in [-1,1]:
		for i in 10:
			var p := Vector3(6*s,-2,-i*23)
			rail.tube(p,p+Vector3.FORWARD*17,0.08,CYAN if i%2==0 else PINK)
	rail.make(self)

func mire() -> void:
	var art := Art.new()
	art.box(Vector3(0,-0.3,0),Vector3(580,0.6,590),Color("ffa7b2"))
	art.ball(Vector3(95,68,-225),Vector3.ONE*45,Color("ff9a69"),32,18)
	art.ball(Vector3(-117,83,-263),Vector3.ONE*25,Color("fff9cf"),28,16)
	var stalk := Art.new()
	stalk.tube(Vector3.ZERO,Vector3(0.9,6,0),2.09,Color("e76870"),1.4)
	stalk.tube(Vector3(0.9,6,0),Vector3(0,13,0),1.4,Color("ff8957"),1.81)
	stalk.ball(Vector3(0,13,0),Vector3(3.74,3.56,3.7),Color("f56967"),16,12)
	var eye := Art.new()
	eye.ball(Vector3.ZERO,Vector3(2.94,2.38,2.82),Color("fffbd4"))
	eye.ball(Vector3(0,0,-2.2),Vector3(1.58,1.7,1.06),Color("aee85a"))
	eye.ball(Vector3(0,0,-3.08),Vector3(0.48,1.28,0.41),DARK)
	var critter := Art.new()
	critter.ball(Vector3.ZERO,Vector3(1.05,0.8,0.83),Color("aa69e2"))
	for i in [-1,1]:
		critter.tube(Vector3(0.51*i,0,0),Vector3(1.42*i,1,0),0.21,Color("c774ee"),0.12)
		critter.ball(Vector3(1.42*i,1,0),Vector3.ONE*0.41,Color("ffbb72"))
		critter.ball(Vector3(i*0.39,0.2,0.7),Vector3.ONE*0.33,Color.WHITE)
		critter.ball(Vector3(i*0.39,0.22,0.96),Vector3.ONE*0.15,DARK)
	var stems: Array[Transform3D] = []
	var crystal := Art.new()
	var patches: Array[Transform3D] = []
	for i in 5:
		var p := Vector3(cos(i*2.2)*2,2+i,sin(i*2.2)*2)
		crystal.tube(Vector3.ZERO,p,1.14,CYAN,0.74,5)
		crystal.tube(p,p*1.4,0.74,Color("cefcff"),0,5)
	for i in 70:
		var s := 1 if i%2==0 else -1
		var p := Vector3(s*(18+absf(sin(i*2.7))*97),0,-145+i*4.2)
		patches.append(Transform3D(Basis.IDENTITY,p))
		if i%3==0:
			p.x = s*(24+absf(cos(i*3.5))*55)
			stems.append(Transform3D(Basis.IDENTITY,p))
			eyes.append(eye.make(self,p+Vector3.UP*13+Vector3.BACK*1.21))
			obstacles.append(p+Vector3.UP*13)
		if i%4==0:
			creatures.append(critter.make(self,Vector3(sin(i*5.2)*14,1,i*3.1-110)))
		art.ball(p,Vector3(7.3,0.08,5.08),Color("ee879f"))
	crystal.scatter(self,patches)
	stalk.scatter(self,stems)
	art.make(self)

func bazaar() -> void:
	stars()
	var art := Art.new()
	art.ball(Vector3(-90,64,-220),Vector3.ONE*49,Color("ffa486"),28,18)
	art.box(Vector3(0,-1,-2),Vector3(42,2,212),Color("7d7baf"))
	for i in 20:
		var p := Vector3(0,0.025,-100+i*10)
		art.box(p,Vector3(0.68,0.035,5),Color("ffe369"))
		for s: int in [-1,1]:
			var base := p+Vector3.RIGHT*s*(17+sin(i*2.6)*1.8)
			var col := Color(["f78752","57dbca","ffce6e","de7fc8"][i%4])
			art.tube(base-Vector3.UP*4,base,3.2,DARK,7,8)
			art.box(base+Vector3.UP*2.74,Vector3(8,5.5,7),col)
			art.box(base+Vector3.UP*3+Vector3.LEFT*s*4.1,Vector3(0.35,2.47,5.86),DARK)
			art.box(base+Vector3.UP*5.1,Vector3(10.8,0.52,7.76),CYAN)
			for k in 4:
				art.tube(base+Vector3(0,5.5,k-2),base+Vector3(0,7+i%4,k-2),0.42,DARK)
				var junk := base+Vector3(s*(21+k*9),9+cos(i*k+0.3)*14,k*6)
				art.box(junk,Vector3(4,5,8),col,Basis(Vector3.UP,i*0.92))
	clerk = Cast.new()
	add_child(clerk)
	clerk.build("Clerk")
	clerk.position = Vector3(-4,0,-58)
	clerk.scale *= 2.4
	art.box(Vector3(-4,1,-56),Vector3(7,2,1.7),Color("ffc066"))
	var label := Label3D.new()
	add_child(label)
	label.text = "LICENSE BUREAU   /   WINDOW 0\nBRIBES BY APPOINTMENT"
	label.pixel_size = 0.019
	label.position = Vector3(-4,6,-58)
	art.make(self)

func edge() -> void:
	stars()
	var art := Art.new()
	for i in 95:
		var p := Vector3(sin(i*5.8)*(21+i),cos(i*3.71)*26-15,i*3-161)
		var r := 3.0+i%11
		art.tube(p-Vector3.UP*1.85*r,p,0.2,DARK,r,6)
		art.tube(p,p+Vector3.UP*0.77,r,Color("b391fb"),r,6)
		art.tube(p,p+Vector3(2,6,0),1.44,PINK,0,5)
	for i in 7:
		var p := Vector3(0,-1.1,i*25-78)
		art.tube(p-Vector3.UP*18,p,0.1,DARK,15,7)
		art.tube(p,p+Vector3.UP,15,Color("96dce8"),15,7)
	rift(Vector3(0,14,-95),8)
	art.make(self)

func build(which: int) -> void:
	id = which
	match id:
		1: Gorge.build(self)
		2: mire()
		3: bazaar()
		4: edge()
	var crystal := Art.new()
	crystal.tube(Vector3.DOWN*2.2,Vector3.ZERO,0.0,CYAN,1.46,6)
	crystal.tube(Vector3.ZERO,Vector3.UP*2.2,1.46,PINK,0,6)
	anchor = crystal.make(self,Vector3(Gorge.river(-62) if id==1 else 0,7,-62))
	rift(anchor.position,1.2)
	for i in 5:
		var cargo := Art.new()
		cargo.box(Vector3.ZERO,Vector3.ONE*1.6,Color("ffc955"))
		cargo.box(Vector3.ZERO,Vector3(0.59,1.71,1.71),DARK)
		var z := 43-i*19.0
		pickups.append(cargo.make(self,Vector3(Gorge.river(z) if id==1 else sin(i*2.3)*6,6,z)))

func tick(dt: float, p: Vector3) -> void:
	time += dt
	if anchor:
		anchor.rotation.y += dt*1.44
		anchor.position.y = 7+sin(time*2)*0.73
	if clerk:
		clerk.animate(dt,0)
	for eye in eyes:
		eye.look_at(p)
	for i in creatures.size():
		creatures[i].position.y = 1.1+absf(sin(time*2.1+i))*3.1
		creatures[i].rotation.z = sin(time*4+i)*0.32
	for ring in gates:
		ring.rotation.z += dt*0.34
	for cargo in pickups:
		cargo.rotation.y += dt
