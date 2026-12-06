extends RefCounted
## Host-only arcade motion, independent of visual nodes.
var cars: Dictionary = {
	0: {"position": Vector3(-4,0,3), "yaw": 0.0, "speed": 0.0},
	1: {"position": Vector3(4,0,3), "yaw": 0.0, "speed": 0.0}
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
	for team in cars:
		var car: Dictionary = cars[team]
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

func snapshot() -> Dictionary:
	return cars.duplicate(true)
