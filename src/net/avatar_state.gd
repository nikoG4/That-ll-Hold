extends RefCounted
## Host-only avatar motion and seat occupancy. Clients send axes, not transforms.
const Road = preload("res://src/net/drive_state.gd")
const BODY_RADIUS := 0.35
const WALK_SPEED := 4.5
const RUN_SPEED := 7.0
const BOARD_RANGE := 3.2
const SEAT_OFFSETS := [Vector3(-0.42,0.75,-0.28),Vector3(0.42,0.75,-0.28),Vector3(-0.42,0.75,0.55),Vector3(0.42,0.75,0.55)]
var avatars: Dictionary = {}
var intents: Dictionary = {}

func join(peer: int, team: int, cars: Dictionary) -> void:
	if avatars.has(peer) or not cars.has(team):
		return
	var n := 0
	for avatar in avatars.values():
		if avatar.team == team:
			n += 1
	var car: Dictionary = cars[team]
	var offset := Vector3(2.2 if n%2==0 else -2.2,0,float(n/2)*0.7)
	avatars[peer] = {"team":team,"position":car.position+offset.rotated(Vector3.UP,car.yaw),"yaw":float(car.yaw),"seat":-1}

func leave(peer: int) -> void:
	avatars.erase(peer)
	intents.erase(peer)

func submit(peer: int, x: float, z: float, yaw: float, running: bool) -> bool:
	if not avatars.has(peer) or avatars[peer].seat >= 0:
		return false
	if not is_finite(x) or not is_finite(z) or not is_finite(yaw):
		return false
	var axes := Vector2(clampf(x,-1,1),clampf(z,-1,1)).limit_length()
	intents[peer] = {"axes":axes,"yaw":wrapf(yaw,-PI,PI),"run":running,"ttl":0.35}
	return true

func can_board(peer: int, team: int, seat: int, cars: Dictionary) -> bool:
	if not avatars.has(peer) or not cars.has(team) or seat<0 or seat>=SEAT_OFFSETS.size():
		return false
	var a: Dictionary = avatars[peer]
	if a.team != team or a.seat >= 0:
		return false
	if a.position.distance_to(cars[team].position)>BOARD_RANGE or absf(cars[team].speed)>2.0:
		return false
	for other in avatars.values():
		if other.team==team and other.seat==seat:
			return false
	return true

func board(peer: int, team: int, seat: int, cars: Dictionary) -> bool:
	if not can_board(peer,team,seat,cars):
		return false
	avatars[peer].seat = seat
	intents.erase(peer)
	follow_car(avatars[peer],cars[team])
	return true

func exit_vehicle(peer: int, cars: Dictionary) -> bool:
	if not avatars.has(peer) or avatars[peer].seat<0:
		return false
	var a: Dictionary = avatars[peer]
	var car: Dictionary = cars[a.team]
	var side := -2.3 if int(a.seat)%2==0 else 2.3
	var pos: Vector3 = car.position+Vector3(side,0,0).rotated(Vector3.UP,car.yaw)
	a.position = Vector3(clampf(pos.x,-42,42),0,clampf(pos.z,-42,42))
	a.yaw = car.yaw
	a.seat = -1
	intents.erase(peer)
	return true

func follow_car(a: Dictionary, car: Dictionary) -> void:
	var offset: Vector3 = SEAT_OFFSETS[a.seat]
	a.position = car.position+offset.rotated(Vector3.UP,car.yaw)
	a.yaw = car.yaw

func tick(delta: float, cars: Dictionary) -> void:
	for peer in avatars:
		var a: Dictionary = avatars[peer]
		if a.seat>=0:
			follow_car(a,cars[a.team])
			continue
		var intent: Dictionary = intents.get(peer,{})
		if intent.is_empty():
			continue
		intent.ttl -= delta
		if intent.ttl<=0:
			intents.erase(peer)
			continue
		a.yaw = intent.yaw
		var axes: Vector2 = intent.axes
		var direction := Vector3(axes.x,0,axes.y).rotated(Vector3.UP,a.yaw)
		var pos: Vector3 = a.position+direction*delta*(RUN_SPEED if intent.run else WALK_SPEED)
		var bounded := Vector3(clampf(pos.x,-42,42),0,clampf(pos.z,-42,42))
		a.position = walk_contact(a.position,bounded,cars)

# Sweep against the same solid roadside barriers as vehicles.
func walk_contact(start: Vector3, finish: Vector3, cars: Dictionary = {}) -> Vector3:
	var motion := finish-start
	if motion.length_squared()<0.0000001:
		return start
	var fraction := 1.0
	var obstacles: Array = []
	for center in Road.BARRIERS:
		obstacles.append({"center":center,"radius":Road.BARRIER_RADIUS})
	for center in Road.BUILDINGS:
		obstacles.append({"center":center,"radius":Road.BUILDING_RADIUS})
	for car in cars.values():
		obstacles.append({"center":car.position,"radius":Road.CAR_RADIUS})
	for obstacle in obstacles:
		var offset: Vector3 = start-obstacle.center
		var radius: float = obstacle.radius+BODY_RADIUS
		var b := offset.dot(motion)
		var c := offset.length_squared()-radius*radius
		if c<=0.0:
			if b<0.0:
				return start
			continue
		var discriminant := b*b-motion.length_squared()*c
		if discriminant<0.0 or b>=0.0:
			continue
		var t := (-b-sqrt(discriminant))/motion.length_squared()
		if t>=0.0 and t<=fraction:
			fraction = maxf(0.0,t-0.001)
	return start+motion*fraction

func snapshot() -> Dictionary:
	return avatars.duplicate(true)
