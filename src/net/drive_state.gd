extends RefCounted
## Host-only arcade motion, independent of visual nodes.
const CAR_RADIUS := 1.8
const IMPACT_THRESHOLD := 2.0
var cars: Dictionary = {
	0: {"position": Vector3(-4,0,3), "yaw": 0.0, "speed": 0.0, "impacts": 0, "impact_speed": 0.0},
	1: {"position": Vector3(4,0,3), "yaw": 0.0, "speed": 0.0, "impacts": 0, "impact_speed": 0.0}
}
var intents: Dictionary = {}
func submit(peer: int, throttle: float, steer: float, drivers: Dictionary) -> bool:
	if not is_finite(throttle) or not is_finite(steer) or peer <= 0:
		return false
	for team in drivers:
		if drivers[team] == peer:
			intents[team] = {"peer":peer,"throttle":clampf(throttle,-1,1),"steer":clampf(steer,-1,1),"ttl":0.35}
			return true
	return false

func tick(delta: float, drivers: Dictionary) -> void:
	var previous: Dictionary = {}
	for team in cars:
		var car: Dictionary = cars[team]
		previous[team] = car.position
		var intent: Dictionary = intents.get(team,{})
		var throttle := 0.0
		var steer := 0.0
		if not intent.is_empty():
			intent.ttl -= delta
			if intent.ttl > 0 and drivers.get(team,0) == intent.peer:
				throttle = intent.throttle
				steer = intent.steer
			else:
				intents.erase(team)
		car.speed = move_toward(float(car.speed), throttle * (13.0 if throttle >= 0 else 5.0), 7.0 * delta)
		car.yaw = wrapf(float(car.yaw) + steer * delta * 1.6 * clampf(absf(car.speed)/3.0,0,1) * signf(car.speed),-PI,PI)
		var pos: Vector3 = car.position
		pos += Vector3(0,0,-1).rotated(Vector3.UP,car.yaw) * car.speed * delta
		var bounded := Vector3(clampf(pos.x,-42,42),0,clampf(pos.z,-42,42))
		if bounded != pos:
			car.speed = 0.0
		car.position = bounded
	resolve_car_contact(previous)

func snapshot() -> Dictionary:
	return cars.duplicate(true)

func resolve_car_contact(previous: Dictionary) -> void:
	# Conservative circle collision on the ground plane. Sweep relative motion
	# so two cars cannot tunnel through each other between host ticks.
	var a: Dictionary = cars[0]
	var b: Dictionary = cars[1]
	var old_a: Vector3 = previous[0]
	var old_b: Vector3 = previous[1]
	var new_a: Vector3 = a.position
	var new_b: Vector3 = b.position
	var relative := old_a-old_b
	var motion := (new_a-old_a)-(new_b-old_b)
	var min_distance := CAR_RADIUS*2.0
	var t := 0.0
	if motion.length_squared()>0.0000001:
		t = clampf(-relative.dot(motion)/motion.length_squared(),0.0,1.0)
	if (relative+motion*t).length() >= min_distance:
		return
	# Permit already touching cars to move apart rather than trapping them.
	if relative.length()<min_distance and (new_a-new_b).length()>relative.length():
		return
	var normal := relative.normalized() if relative.length()>0.001 else Vector3.LEFT
	var va := Vector3(0,0,-1).rotated(Vector3.UP,float(a.yaw))*float(a.speed)
	var vb := Vector3(0,0,-1).rotated(Vector3.UP,float(b.yaw))*float(b.speed)
	var closing := maxf(0.0,-(va-vb).dot(normal))
	a.position = old_a
	b.position = old_b
	a.speed = 0.0
	b.speed = 0.0
	if closing >= IMPACT_THRESHOLD:
		for car in [a,b]:
			car.impacts = int(car.get("impacts",0))+1
			car.impact_speed = closing
