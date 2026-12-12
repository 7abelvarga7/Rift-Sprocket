extends RefCounted
const HYDRANT := Vector3(4,0,3)
const GATE := Vector3(0,0,-8)
const DOME := Vector3(0,0,-10)
const GUARDS := 20
const DRIVERS := 50
var crowd: Array[Vector3] = []
var cameras_on := true
var wanted := 0
var idle_timer := 0.0
var reboot := false
var wait := 0.0
var battery := false
var blooming := false
var attempts := 0
var misses := 0
var greg_hits := 0
var hud_alpha := 1.0
var receipt_alpha := 0.0
var receipt_shown := false
var cruise_time := 0.0
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()

func distract_all_npcs(van: Vector3) -> bool:
	if not cameras_on or van.distance_to(HYDRANT)>5.0: return false
	for i in GUARDS+DRIVERS:
		var a := i*2.39996
		crowd.append(HYDRANT+Vector3(sin(a),0,cos(a))*(1.4+sqrt(i)*0.65))
	cameras_on = false
	return true

func answer(option: int) -> void:
	if reboot: return
	idle_timer = 0
	if option>=1 and option<=3:
		wanted += option+1

func silence(dt: float, held: bool) -> void:
	if reboot: return
	idle_timer = 0.0 if held else idle_timer+dt
	if idle_timer>=6.0:
		reboot = true

func digest(dt: float) -> void:
	wait = minf(wait+dt,20.0)
	battery = wait>=20.0

func ram(distance: float, speed: float, driving: bool) -> bool:
	if not battery or blooming or not driving or distance>2.35 or speed<6: return false
	blooming = true
	return true

func aim(raw: Vector2, strain: float) -> Vector2:
	if strain<0.3: return raw
	var noise := Vector2.RIGHT.rotated(rng.randf()*TAU)*(0.38+0.51*strain)
	return -raw+noise

func toss(offset: Vector2, focused: bool) -> bool:
	attempts += 1
	var accurate := offset.length()<0.17 and not focused
	if not accurate: misses += 1
	return accurate

func cruise(dt: float) -> void:
	var before := cruise_time
	cruise_time += dt
	hud_alpha = clampf(1.0-cruise_time/2.25,0,1)
	if before<9 and cruise_time>=9: receipt_shown = true
	receipt_alpha = clampf(minf(cruise_time-9,17-cruise_time)*0.65,0,1)
