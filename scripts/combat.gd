extends Node3D
const Art = preload("res://scripts/ink_mesh.gd")
var targets: Array[Node3D] = []
var shots: Array[Node3D] = []
var elapsed := 0.0
var next_shot := 1.5
var kills := 0
var friendly_mesh: ArrayMesh
var enemy_mesh: ArrayMesh

func _ready() -> void:
	var beam := Art.new()
	beam.ball(Vector3.ZERO,Vector3(0.18,0.18,0.55),Color("80fcff"))
	friendly_mesh = beam.mesh()
	var bolt := Art.new()
	bolt.ball(Vector3.ZERO,Vector3.ONE*0.47,Color("ff3874"))
	bolt.ball(Vector3(0,0,0.24),Vector3.ONE*0.32,Color("fff484"))
	enemy_mesh = bolt.mesh()

func spawn(at: Vector3, boss := false, life := 2) -> void:
	var b := Art.new()
	if boss:
		b.ball(Vector3.ZERO,Vector3(2.6,2.8,2.2),Color("bd74f7"),22,14)
		for i in 8:
			var p := Vector3(cos(i*0.785)*2,-1.76,sin(i*0.785)*2)
			b.ball(p,Vector3(1.13,1.12,1.24),Color("88ebce"))
		b.box(Vector3(0,0.3,0),Vector3(5.25,1.8,4.5),Color("2c2042"))
		for s: int in [-1,1]:
			b.box(Vector3(0,0.35,2.27*s),Vector3(4.75,1.21,0.1),Color("ff5083"))
			b.box(Vector3(s*1.14,0.4,0),Vector3(0.43,0.74,4.76),Color("361e45"))
	else:
		b.ball(Vector3.ZERO,Vector3(1.8,1.2,1.15),Color("ae83e8"))
		b.box(Vector3.ZERO,Vector3(4.44,0.7,1.82),Color("3d2f56"))
		b.box(Vector3.ZERO,Vector3(2.86,0.38,2.38),Color("ff3665"))
		b.tube(Vector3(0,1,0),Vector3(0,2,0),0.12,Color("3d2f56"))
		b.box(Vector3(0,2,0),Vector3(1.1,0.6,0.15),Color("ffef98"))
	var target := b.make(self,at)
	target.set_meta("base",at)
	target.set_meta("life",life)
	target.set_meta("boss",boss)
	targets.append(target)

func nearest(p: Vector3, forward: Vector3) -> Node3D:
	var pick: Node3D
	var best := -10.0
	for target in targets:
		var v := target.position-p
		var score := forward.dot(v.normalized()) - v.length()*0.003
		if score>best:
			best = score
			pick = target
	return pick

func fire(p: Vector3, dir: Vector3, hostile := false, power := 1) -> void:
	var shot := MeshInstance3D.new()
	shot.mesh = enemy_mesh if hostile else friendly_mesh
	add_child(shot)
	shot.position = p
	shot.set_meta("v",dir.normalized()*(15 if hostile else 95))
	shot.set_meta("enemy",hostile)
	shot.set_meta("ttl",6.0 if hostile else 1.8)
	shot.set_meta("power",power)
	shots.append(shot)

func tick(dt: float, player: Vector3, flying: bool) -> bool:
	elapsed += dt
	var hit := false
	for i in targets.size():
		var t := targets[i]
		var base: Vector3 = t.get_meta("base")
		var boss: bool = t.get_meta("boss")
		t.position = base+Vector3(sin(elapsed+i)*3,sin(2.4*elapsed+i)*0.61,cos(elapsed+i)*2)
		t.rotation.y = atan2(player.x-t.position.x,player.z-t.position.z)
		if elapsed>next_shot and t.position.distance_to(player)<94:
			fire(t.position,player-t.position,true)
			next_shot = elapsed+(0.94 if boss else 1.21)
	for i in range(shots.size()-1,-1,-1):
		var shot := shots[i]
		var start := shot.position
		var vel: Vector3 = shot.get_meta("v")
		shot.position += vel*dt
		var ttl: float = shot.get_meta("ttl")-dt
		shot.set_meta("ttl",ttl)
		if shot.get_meta("enemy"):
			if Geometry3D.get_closest_point_to_segment(player,start,shot.position).distance_to(player)<(2.95 if flying else 1.05):
				hit = true
				ttl = 0
		else:
			for t in targets:
				if Geometry3D.get_closest_point_to_segment(t.position,start,shot.position).distance_to(t.position) < (3.2 if t.get_meta("boss") else 1.7):
					var hp: int = t.get_meta("life")-shot.get_meta("power")
					t.set_meta("life",hp)
					if hp<=0:
						targets.erase(t)
						t.queue_free()
						kills += 1
					ttl = 0
					break
		if ttl<=0:
			shots.remove_at(i)
			shot.queue_free()
	return hit
