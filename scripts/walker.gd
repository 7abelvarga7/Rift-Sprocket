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
var jump_held := false

func build(look: int) -> void:
	if avatar:
		remove_child(avatar)
		avatar.queue_free()
	avatar = Actor.new()
	add_child(avatar)
	avatar.build("Alex",look)
	avatar.rotation.y = PI
	if not force_field:
		force_field = Ship.shield(self,1.76,1.06)
		force_field.visible = false

func reset_motion() -> void:
	velocity_y = 0.0
	moving = false
	jump_held = false
	if is_instance_valid(avatar):
		avatar.airborne = false
		avatar.animate(0,0)

func step(dt: float, axis: Vector2, run: bool, jump: bool, yard: Yard, cam: Camera3D) -> void:
	var v := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw).limit_length(1)*(9.5 if run else 5.4)
	var before := position
	if v.length_squared()>0:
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
	if jump and not jump_held and position.y<=floor_y+0.01:
		velocity_y = 6.6
	jump_held = jump
	velocity_y -= dt*20
	position.y = maxf(position.y+velocity_y*dt,floor_y)
	if position.y==floor_y:
		velocity_y = 0
	var travelled := Vector2(position.x-before.x,position.z-before.z).length()
	var actual_speed := travelled/dt if dt>0 else 0.0
	avatar.airborne = not is_equal_approx(position.y,floor_y)
	moving = actual_speed>0.05 and not avatar.airborne
	avatar.animate(dt,actual_speed if moving else 0.0)
	var eye := position+Vector3.UP*1.47
	var back := Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)
	var goal := yard.camera_limit(eye,eye+back*5.46)
	cam.position = goal
	cam.look_at(eye-back)
	avatar.visible = eye.distance_to(goal)>1.2
