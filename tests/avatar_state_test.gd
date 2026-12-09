extends SceneTree
const Avatars = preload("res://src/net/avatar_state.gd")
const Drive = preload("res://src/net/drive_state.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize() -> void:
	var a := Avatars.new()
	var d := Drive.new()
	for peer in range(1,5):
		a.join(peer,(peer-1)%2,d.cars)
	check(a.avatars.size()==4,"four avatars")
	check(not a.submit(1,NAN,0,0,false),"invalid movement rejected")
	check(not a.board(1,1,0,d.cars),"rival seat rejected")
	check(a.board(1,0,0,d.cars),"driver boards")
	check(a.board(3,0,1,d.cars),"passenger boards")
	check(not a.submit(3,0,1,0,false),"seated walking rejected")
	check(a.board(2,1,0,d.cars),"second driver boards")
	check(not a.board(4,1,0,d.cars),"occupied seat rejected")
	check(a.board(4,1,2,d.cars),"second passenger boards")
	var before: Vector3 = a.avatars[3].position
	d.cars[0].position += Vector3(0,0,-8)
	a.tick(0.1,d.cars)
	check(a.avatars[3].position.distance_to(before)>7.9,"passenger follows moving car")
	check(a.exit_vehicle(3,d.cars),"passenger exits")
	var start: Vector3 = a.avatars[3].position
	check(a.submit(3,0,-1,0,true),"run accepted")
	a.tick(0.2,d.cars)
	check(a.avatars[3].position.distance_to(start)>1.3,"runs independently")
	var last: Vector3 = a.avatars[3].position
	a.tick(0.4,d.cars)
	check(a.avatars[3].position==last,"stale movement expires")
	a.avatars[3].position = Vector3(40,0,40)
	check(not a.board(3,0,1,d.cars),"remote boarding rejected")
	a.leave(4)
	check(not a.avatars.has(4),"disconnect removes avatar")
	var center: Vector3 = Drive.BARRIERS[0]
	var origin := center+Vector3(-4,0,0)
	var blocked := a.walk_contact(origin,center+Vector3(4,0,0))
	check(blocked.x<center.x and blocked.distance_to(center)>=1.45,"swept pedestrian barrier blocks crossing")
	check(a.walk_contact(blocked,origin).distance_to(origin)<0.01,"pedestrian can retreat")
	a.avatars[3].position = center+Vector3(-2,0,0)
	check(a.submit(3,1,0,0,true),"barrier walk accepted")
	a.tick(0.3,d.cars)
	check(a.avatars[3].position.distance_to(center)>=1.45,"host walking cannot enter barrier")
	var vehicle_center: Vector3 = d.cars[0].position
	var approach := vehicle_center+Vector3(-5,0,0)
	var contact := a.walk_contact(approach,vehicle_center+Vector3(5,0,0),d.cars)
	check(contact.distance_to(vehicle_center)>=2.15 and contact.x<vehicle_center.x,"pedestrian cannot cross parked vehicle")
	check(a.walk_contact(contact,approach,d.cars).distance_to(approach)<0.01,"pedestrian retreats from vehicle")
	a.avatars[3].position = vehicle_center+Vector3(2.3,0,0)
	d.cars[0].speed = 3.0
	check(not a.can_board(3,0,1,d.cars),"nearby moving vehicle rejects boarding")
	d.cars[0].speed = 0.0
	check(a.can_board(3,0,1,d.cars),"nearby stopped vehicle permits boarding")
	var building: Vector3 = Drive.BUILDINGS[0]
	var outside := building+Vector3(0,0,-6)
	var wall := a.walk_contact(outside,building+Vector3(0,0,6))
	check(wall.distance_to(building)>=3.35 and wall.z<building.z,"pedestrian cannot cross building")
	check(a.walk_contact(wall,outside).distance_to(outside)<0.01,"pedestrian retreats from building")
	print("avatar state failures: ",failures)
	quit(0 if failures==0 else 1)
