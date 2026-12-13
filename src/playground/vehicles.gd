extends RefCounted
const Art = preload("res://scripts/ink_mesh.gd")
const Cast = preload("res://scripts/cast.gd")
const DARK := Color("392c46")
const GOLD := Color("ffd152")
const PAPER := Color("fff4d2")
const MINT := Color("a5ecdd")

static func wheels(b: Art, width: float, d: float, r: float) -> void:
	for x in [-1,1]:
		for z in [-1,1]:
			var p := Vector3(x*width,r,z*d)
			b.tube(p-Vector3.RIGHT*0.21,p+Vector3.RIGHT*0.21,r,DARK,-1,12)
			b.tube(p-Vector3.RIGHT*0.226,p+Vector3.RIGHT*0.226,r*0.53,PAPER,-1,9)

static func slab_car() -> Art:
	var b := Art.new()
	b.box(Vector3(0,0.69,0),Vector3(2.33,0.72,3.31),Color("fa7d6c"))
	b.box(Vector3(0,1.8,-0.1),Vector3(2.17,0.15,2.1),GOLD)
	for side in [-1,1]:
		b.box(Vector3(side,1.36,-0.94),Vector3(0.12,1,0.18),GOLD)
	b.tube(Vector3(0,0.6,-1.6),Vector3(0,0.6,-3),0.096,DARK)
	b.box(Vector3(0,0.65,-4.18),Vector3(2.46,1.26,2.46),Color("aa9fa1"))
	for j in 3:
		b.box(Vector3(0,1.29,-4.78+j*0.6),Vector3(1.82-j*0.35,0.055,0.21),Color("635963"))
	wheels(b,1.06,1.05,0.36)
	return b

static func build(parent: Node3D, kind: String, pos: Vector3) -> MeshInstance3D:
	var b := Art.new()
	var van := kind=="van"
	var truck := kind=="beetle"
	var col := PAPER if van else (Color("59af65") if truck else Color("cc6a53"))
	b.box(Vector3(0,0.92,0),Vector3(3.04,0.94,5.24),col)
	b.box(Vector3(0,0.85,2.67),Vector3(3.24,0.26,0.22),DARK)
	b.box(Vector3(0,2.58,-0.48),Vector3(3,0.22,2.42),col)
	for x in [-1,1]:
		b.box(Vector3(1.36*x,1.98,0.56),Vector3(0.14,1.22,0.19),DARK)
		b.box(Vector3(1.36*x,1.98,-1.57),Vector3(0.14,1.22,0.19),DARK)
		b.box(Vector3(x*1.04,1.04,2.62),Vector3(0.5,0.35,0.16),Color("ff5347"))
		b.box(Vector3(x*1.26,1.69,1.62),Vector3(0.4,0.85,2),col)
	wheels(b,1.43,1.75,0.68 if truck else 0.5)
	if van:
		b.box(Vector3(0,2,1.54),Vector3(3,1.4,2.11),MINT)
		b.box(Vector3(0,1.92,2.61),Vector3(2.61,0.53,0.06),DARK)
		b.tube(Vector3(0,3,0.57),Vector3(0,3,-1.26),0.28,GOLD,0.81)
	elif truck:
		b.ball(Vector3(0,2,1.53),Vector3(1.74,1.23,1.62),Color("387e5d"))
		for x in [-1,1]:
			b.tube(Vector3(x*1.2,1.13,-2.35),Vector3(x*1.23,2,-3.5),0.42,GOLD,0)
		b.box(Vector3(0,1.78,1.45),Vector3(3.61,0.24,3.21),GOLD)
	else:
		for i in 5:
			b.box(Vector3(1.54,0.88,0.41*i),Vector3(0.08,0.21,0.27),Color("854553"))
	var node := b.make(parent,pos)
	if kind=="pickup":
		for i in 3:
			var a := Cast.new()
			node.add_child(a)
			a.build(["Toby","Alex","Otto"][i])
			a.pose_seated()
			a.rotation.y = PI
			a.scale *= 0.72
			# Align the hip to the bench, keeping each character's stature while
			# leaving clearance for Otto's goggles beneath the cabin roof.
			a.position = Vector3((i-1)*0.83,1.38-0.68*a.stature*a.scale.y,-0.41)
	return node
