extends RefCounted
const Art = preload("res://scripts/ink_mesh.gd")
static func river(z: float) -> float:
	return 15*sin(z*0.036)+7*cos(z*0.071)

static func build(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 18234
	var rock := Art.new()
	var trees := Art.new()
	var flowers := Art.new()
	var bulbs := Art.new()
	var forest: Array[Transform3D] = []
	var bank: Array[Transform3D] = []
	var pods: Array[Transform3D] = []
	rock.box(Vector3(0,-1.5,0),Vector3(680,2.7,760),Color("ffba78"))
	trees.tube(Vector3.ZERO,Vector3(0,4,0),0.59,Color("884441"),0.28)
	for i in 4:
		var offset := Vector3(1.24*cos(i*2.1),4+i*0.69,1.17*sin(i*2.1))
		trees.tube(Vector3(0,2.5,0),offset,0.24,Color("884441"),0.14)
		trees.ball(offset,Vector3(2.28,2.09,2.24),Color(["359966","48c565","87df59","b1ee5c"][i]),10,7)
	for i in 5:
		var t := i*TAU/5
		var p := Vector3(cos(t),0,sin(t))
		flowers.tube(Vector3(0,0.64,0),p*0.85+Vector3.UP*1.02,0.23,Color("4deff8"),0,6)
		bulbs.tube(p*0.4,p*1.13+Vector3.UP*(1+i*0.46),0.29,Color("b55ff1"),0.13,7)
		bulbs.ball(p*1.13+Vector3.UP*(1+i*0.46),Vector3(0.55,0.73,0.55),Color("ee8bff"),8,6)
	flowers.tube(Vector3.ZERO,Vector3.UP*0.71,0.12,Color("28877e"))
	flowers.ball(Vector3.UP*0.82,Vector3.ONE*0.24,Color("fff18a"),8,5)
	for i in range(-75,75):
		var z := i*5.0
		var a := Vector3(river(z),0,z)
		var b := Vector3(river(z+5),0,z+5)
		var edge := Vector3.RIGHT*13
		rock.quad(a-edge,b-edge,b+edge,a+edge,Color("31dcd9"))
		var p := a+Vector3(rng.randf_range(-10,10),0.025,1.5)
		rock.ball(p,Vector3(0.86,0.015,0.095),Color("b4fff3"),7,4)
		for s: int in [-1,1]:
			rock.quad(a+edge*s,b+edge*s,b+edge*s*1.08,a+edge*s*1.08,Color("89faea"))
			var base := a+Vector3.RIGHT*s*rng.randf_range(15.0,28.0)
			bank.append(Transform3D(Basis.IDENTITY,base))
			var size := rng.randf_range(0.64,1.6)
			var xform := Transform3D(Basis(Vector3.UP,z).scaled(Vector3.ONE*size),base+Vector3.RIGHT*s*4)
			if i%3==0:
				forest.append(xform)
			elif i%2==0:
				pods.append(xform)
			if i%4!=0:
				continue
			for j in 3:
				var tip := base+Vector3(s*(2+j*1.2),rng.randf_range(1.7,6.2),j-2)
				rock.tube(base,tip,1,Color("60eaa3"),0.48,5)
				rock.tube(tip,tip+(tip-base)*0.3,0.48,Color("baffa2"),0,5)
			base = a+Vector3.RIGHT*s*rng.randf_range(55,66)
			var h := rng.randf_range(21,49)
			rock.tube(base-Vector3.UP,base+Vector3.UP*h,25,Color("cf604d"),17,12)
			for level: float in [0.27,0.62,0.95]:
				var rim := base+Vector3.UP*h*level
				var radius: float = 27-8*level
				rock.tube(rim,rim+Vector3.UP*2.2,radius,Color("ffa167"),radius-0.7,12)
			rock.tube(base+Vector3.UP*h,base+Vector3.UP*(h+1.5),18.1,Color("98df61"),17,12)
			for k in 5:
				var root := base+Vector3(-19.5*s,h*0.95,k*2-5)
				rock.tube(root,root-Vector3.UP*rng.randf_range(5,17),0.26,Color("428858"),0.07,6)
			var far := base+Vector3(s*65,0,0)
			rock.tube(far,far+Vector3.UP*h*1.66,54,Color("e88265"),23,10)
	rock.make(parent)
	trees.scatter(parent,forest)
	flowers.scatter(parent,bank)
	bulbs.scatter(parent,pods)
