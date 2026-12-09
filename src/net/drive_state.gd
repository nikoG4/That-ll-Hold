extends RefCounted
## Host-only arcade motion, independent of visual nodes.
const CAR_RADIUS := 1.8
const IMPACT_THRESHOLD := 2.0
# Roadside barriers and potholes share geometry with the client renderer.
# Keep spawn, depot, delivery pads and the central diagnostic corridor clear.
const BARRIERS := [Vector3(-8,0,-22),Vector3(8,0,-22),Vector3(22,0,8),Vector3(-22,0,-8)]
const BARRIER_RADIUS := 1.1
# Conservative circular footprints inside the six visible 6m building lots.
const BUILDINGS := [Vector3(-14,0,-18),Vector3(-14,0,-4),Vector3(-14,0,10),Vector3(14,0,-18),Vector3(14,0,-4),Vector3(14,0,10)]
const BUILDING_RADIUS := 3.0
const POTHOLES := [Vector3(2.8,0,-21),Vector3(21,0,-2.8),Vector3(-21,0,2.8)]
const POTHOLE_RADIUS := 1.15
var pothole_contacts: Dictionary = {0:[],1:[]}
var cars: Dictionary = {
	0: {"position": Vector3(-4,0,3), "yaw": 0.0, "speed": 0.0, "impacts": 0, "impact_speed": 0.0, "damage": 0.0, "bumper_attached": true, "bumper_position": Vector3.ZERO, "bumper_velocity": Vector3.ZERO},
	1: {"position": Vector3(4,0,3), "yaw": 0.0, "speed": 0.0, "impacts": 0, "impact_speed": 0.0, "damage": 0.0, "bumper_attached": true, "bumper_position": Vector3.ZERO, "bumper_velocity": Vector3.ZERO}
}
var intents: Dictionary = {}
const REPAIR_RANGE := 2.8
const PATCH_DURATION := 18.0
var supplies: Dictionary = {0:3,1:3}
# Shared depot and alternating destinations. All scoring is host-owned.
const DEPOT := Vector3(0,0,12)
const DESTINATIONS := [Vector3(0,0,-30),Vector3(30,0,0),Vector3(-30,0,0)]
const DELIVERY_RANGE := 4.0
var orders: Dictionary = {
	0: {"loaded":false,"score":0,"destination":0,"remaining":0.0},
	1: {"loaded":false,"score":0,"destination":0,"remaining":0.0}
}

func delivery(team: int, avatar: Dictionary) -> bool:
	if not cars.has(team) or avatar.get("team",-1)!=team or avatar.get("seat",0)!=-1:
		return false
	var car: Dictionary = cars[team]
	var order: Dictionary = orders[team]
	var pos: Vector3 = avatar.position
	var car_pos: Vector3 = car.position
	var zone: Vector3 = DESTINATIONS[order.destination] if order.loaded else DEPOT
	if not pos.is_finite() or absf(car.speed)>0.5 or pos.distance_to(car_pos)>DELIVERY_RANGE or pos.distance_to(zone)>DELIVERY_RANGE or car_pos.distance_to(zone)>DELIVERY_RANGE:
		return false
	if not order.loaded:
		order.loaded = true
		order.remaining = 90.0
	else:
		order.score += 100+int(ceil(order.remaining))
		order.loaded = false
		order.remaining = 0.0
		order.destination = (int(order.destination)+1)%DESTINATIONS.size()
	return true

# The host supplies avatar identity, team and position; never trust client coordinates.
func repair(team: int, avatar: Dictionary, recover: bool) -> bool:
	if not cars.has(team) or avatar.get("team",-1)!=team or avatar.get("seat",0)!=-1:
		return false
	var car: Dictionary = cars[team]
	var position: Vector3 = avatar.position
	if absf(car.speed)>0.5:
		return false
	var mount: Vector3 = car.position+Vector3(0,0,-1.9).rotated(Vector3.UP,car.yaw)
	if position.distance_to(mount)>REPAIR_RANGE:
		return false
	if recover:
		if car.bumper_attached or position.distance_to(car.bumper_position)>REPAIR_RANGE or car.bumper_velocity.length()>0.5:
			return false
		car.bumper_attached = true
		car.bumper_velocity = Vector3.ZERO
		return true
	if not car.bumper_attached or car.damage<=0.0 or supplies[team]<=0 or car.get("patch_ttl",0.0)>0.0:
		return false
	supplies[team] -= 1
	car.patch_ttl = PATCH_DURATION
	return true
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
		var order: Dictionary = orders[team]
		if order.loaded:
			order.remaining = maxf(0.0,float(order.remaining)-delta)
			if order.remaining<=0.0:
				order.loaded = false
		car.road_jolt = maxf(0.0,float(car.get("road_jolt",0.0))-delta)
		car.patch_ttl = maxf(0.0,float(car.get("patch_ttl",0.0))-delta)
		var effective_damage := maxf(0.0,float(car.damage)-(35.0 if car.patch_ttl>0.0 else 0.0))
		var factor := 1.0-clampf(effective_damage/100.0,0.0,0.65)
		car.speed = move_toward(float(car.speed), throttle * (13.0 if throttle >= 0 else 5.0)*factor, 7.0 * delta)
		if not car.bumper_attached:
			var velocity: Vector3 = car.bumper_velocity
			var part: Vector3 = car.bumper_position
			velocity.y -= 9.8*delta
			part += velocity*delta
			if part.y < 0.18:
				part.y = 0.18
				velocity.y = 0.0
				velocity = velocity.move_toward(Vector3.ZERO,5.0*delta)
			part.x = clampf(part.x,-43.0,43.0)
			part.z = clampf(part.z,-43.0,43.0)
			car.bumper_position = part
			car.bumper_velocity = velocity
		car.yaw = wrapf(float(car.yaw) + steer * delta * 1.6 * clampf(absf(car.speed)/3.0,0,1) * signf(car.speed),-PI,PI)
		var pos: Vector3 = car.position
		pos += Vector3(0,0,-1).rotated(Vector3.UP,car.yaw) * car.speed * delta
		var bounded := Vector3(clampf(pos.x,-42,42),0,clampf(pos.z,-42,42))
		if bounded != pos:
			car.speed = 0.0
		car.position = bounded
		resolve_road_contact(car,previous[team])
	resolve_car_contact(previous)
	for team in cars:
		resolve_potholes(team,previous[team])

func segment_distance(start: Vector3, finish: Vector3, center: Vector3) -> float:
	var motion := finish-start
	var t := 0.0
	if motion.length_squared()>0.0000001:
		t = clampf((center-start).dot(motion)/motion.length_squared(),0.0,1.0)
	return (start+motion*t).distance_to(center)

func resolve_road_contact(car: Dictionary, start: Vector3) -> void:
	var finish: Vector3 = car.position
	for center in BARRIERS+BUILDINGS:
		var radius := CAR_RADIUS+(BUILDING_RADIUS if center in BUILDINGS else BARRIER_RADIUS)
		if segment_distance(start,finish,center)>=radius:
			continue
		var offset: Vector3 = start-center
		if offset.length()<radius and finish.distance_to(center)>offset.length():
			continue
		var normal := offset.normalized() if offset.length()>0.001 else Vector3.LEFT
		var velocity := Vector3(0,0,-1).rotated(Vector3.UP,float(car.yaw))*float(car.speed)
		var closing := maxf(0.0,-velocity.dot(normal))
		car.position = start
		car.speed = 0.0
		if closing>=IMPACT_THRESHOLD:
			car.impacts += 1
			car.impact_speed = closing
			apply_damage(car,closing,normal)
		return

func resolve_potholes(team: int, start: Vector3) -> void:
	var car: Dictionary = cars[team]
	var finish: Vector3 = car.position
	var contacts: Array = []
	for i in range(POTHOLES.size()):
		var center: Vector3 = POTHOLES[i]
		if finish.distance_to(center)<=POTHOLE_RADIUS:
			contacts.append(i)
		if i in pothole_contacts[team] or segment_distance(start,finish,center)>POTHOLE_RADIUS:
			continue
		var speed := absf(float(car.speed))
		if speed>3.0:
			car.speed *= 0.55
			car.road_jolt = 0.4
			car.pothole_hits = int(car.get("pothole_hits",0))+1
			apply_damage(car,speed*0.35,Vector3.UP)
	pothole_contacts[team] = contacts

func snapshot() -> Dictionary:
	var result := cars.duplicate(true)
	for team in result:
		result[team].repair_supplies = supplies[team]
		result[team].order = orders[team].duplicate(true)
	return result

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
		apply_damage(a,closing,normal)
		apply_damage(b,closing,-normal)

func apply_damage(car: Dictionary, closing: float, outward: Vector3) -> void:
	car.damage = minf(100.0,float(car.damage)+closing*3.0)
	car.patch_ttl = 0.0
	if car.bumper_attached and float(car.damage)>=25.0:
		car.bumper_attached = false
		var position: Vector3 = car.position
		car.bumper_position = position+Vector3(0,0.6,-1.9).rotated(Vector3.UP,float(car.yaw))
		car.bumper_velocity = outward*minf(closing*0.35,6.0)+Vector3.UP*2.5
