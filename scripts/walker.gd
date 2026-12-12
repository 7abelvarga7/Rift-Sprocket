extends Node3D
const Actor = preload("res://scripts/cast.gd")
const Yard = preload("res://scripts/yard.gd")
const Ship = preload("res://scripts/ship.gd")
var avatar: Actor
var force_field: MeshInstance3D
var yaw := 0.0
var pitch := 0.21
var velocity_y := 0.0
var moving := false

func build(look: int) -> void:
	if avatar:
		avatar.queue_free()
	avatar = Actor.new()
	add_child(avatar)
	avatar.build("Alex",look)
	avatar.rotation.y = PI
	if not force_field:
		force_field = Ship.shield(self,1.76,1.06)
		force_field.visible = false

func step(dt: float, axis: Vector2, run: bool, jump: bool, yard: Yard, cam: Camera3D) -> void:
	var v := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw).limit_length(1)*(9.5 if run else 5.4)
	moving = v.length_squared()>0
	if moving:
		avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(v.x,v.z),1-exp(-16*dt))
	for offset: Vector3 in [Vector3.RIGHT*v.x*dt,Vector3.BACK*v.z*dt]:
		var next := position+offset
		var height := yard.floor_at(next)
		if height-position.y>0.34:
			continue
		next.y = maxf(next.y,height)
		if yard.can_step(next):
			position = next
	var floor_y := yard.floor_at(position)
	if jump and position.y<=floor_y+0.01:
		velocity_y = 6.6
	velocity_y -= dt*20
	position.y = maxf(position.y+velocity_y*dt,floor_y)
	if position.y==floor_y:
		velocity_y = 0
	avatar.animate(dt,v.length())
	var eye := position+Vector3.UP*1.47
	var back := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var goal := yard.camera_limit(eye,eye+back*5.46)
	cam.position = goal
	cam.look_at(eye-back)
	avatar.visible = eye.distance_to(goal)>1.2
