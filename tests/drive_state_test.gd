extends SceneTree
const Drive = preload("res://src/net/drive_state.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: "+label)
func _initialize() -> void:
	var d := Drive.new()
	var drivers := {0:1,1:2}
	check(not d.submit(3,1,0,drivers),"non-driver rejected")
	check(not d.submit(1,NAN,0,drivers),"nonfinite rejected")
	check(d.submit(1,9,0,drivers),"driver accepted")
	d.tick(0.1,drivers)
	check(d.cars[0].position.z < 3.0,"host advances own car")
	check(d.cars[1].position == Vector3(4,0,3),"other car unchanged")
	check(d.intents[0].throttle == 1.0,"input clamped")
	drivers[0] = 0
	d.tick(0.2,drivers)
	check(not d.intents.has(0),"released seat clears intent")
	check(d.submit(2,1,0,drivers),"second driver accepted")
	d.tick(0.4,drivers)
	check(not d.intents.has(1),"stale intent expires")
	var snap := d.snapshot()
	snap[0].speed = 999
	check(d.cars[0].speed != 999,"snapshot isolated")
	var crash := Drive.new()
	crash.cars[0].position = Vector3(0,0,4)
	crash.cars[1].position = Vector3(0,0,-4)
	crash.cars[0].yaw = 0.0
	crash.cars[1].yaw = PI
	crash.cars[0].speed = 10.0
	crash.cars[1].speed = 10.0
	var both := {0:1,1:2}
	for i in range(60):
		crash.submit(1,1,0,both)
		crash.submit(2,1,0,both)
		crash.tick(1.0/60.0,both)
	check(crash.cars[0].position.z>crash.cars[1].position.z,"cars cannot pass through each other")
	check(crash.cars[0].position.distance_to(crash.cars[1].position)>=3.59,"collision prevents overlap")
	check(crash.cars[0].impacts==1 and crash.cars[1].impacts==1,"one high-speed impact replicated to both")
	check(crash.cars[0].impact_speed>2.0,"impact speed recorded")
	check(crash.cars[0].damage>=25.0 and crash.cars[1].damage>=25.0,"impact damages both cars")
	check(not crash.cars[0].bumper_attached and not crash.cars[1].bumper_attached,"severe impact detaches both bumpers")
	var damage_snapshot := crash.snapshot()
	damage_snapshot[0].damage = 0.0
	check(crash.cars[0].damage>=25.0,"damage snapshot isolated")
	for i in range(60):
		crash.submit(1,-1,0,both)
		crash.submit(2,-1,0,both)
		crash.tick(1.0/60.0,both)
	check(crash.cars[0].position.distance_to(crash.cars[1].position)>4.0,"cars can reverse away")
	# Perpendicular side impact against a stationary rival, then reverse away.
	var side := Drive.new()
	side.cars[0].position = Vector3(-8,0,0)
	side.cars[0].yaw = -PI/2
	side.cars[0].speed = 10.0
	side.cars[1].position = Vector3.ZERO
	for i in range(60):
		side.submit(1,1,0,both)
		side.tick(1.0/60.0,both)
	check(side.cars[0].position.x < 0.0,"side collision prevents crossing")
	check(side.cars[0].position.distance_to(side.cars[1].position)>=3.59,"side collision prevents overlap")
	check(side.cars[0].impacts==1 and side.cars[1].impacts==1,"side impact counted once on both")
	for i in range(60):
		side.submit(1,-1,0,both)
		side.tick(1.0/60.0,both)
	check(side.cars[0].position.distance_to(side.cars[1].position)>4.0,"reverse separates after side contact")
	var mild := Drive.new()
	mild.apply_damage(mild.cars[0],3.0,Vector3.LEFT)
	check(mild.cars[0].bumper_attached and mild.cars[0].damage==9.0,"mild impact keeps bumper")
	mild.apply_damage(mild.cars[0],8.0,Vector3.LEFT)
	var part_start: Vector3 = mild.cars[0].bumper_position
	for i in range(120):
		mild.tick(1.0/60.0,{})
	check(not mild.cars[0].bumper_attached,"cumulative damage detaches")
	check(mild.cars[0].bumper_position.distance_to(part_start)>0.5,"loose part moves independently")
	check(absf(mild.cars[0].bumper_position.y-0.18)<0.01,"loose part settles on ground")
	var fix := Drive.new()
	var car: Dictionary = fix.cars[0]
	fix.apply_damage(car,12.0,Vector3.LEFT)
	car.bumper_position = car.position+Vector3(0,0,-1.9)
	car.bumper_velocity = Vector3.ZERO
	var worker := {"team":0,"seat":-1,"position":car.bumper_position}
	check(not fix.repair(1,worker,true),"foreign squad rejected")
	check(not fix.repair(0,{"team":0,"seat":0,"position":worker.position},true),"seated recovery rejected")
	check(not fix.repair(0,{"team":0,"seat":-1,"position":Vector3(40,0,40)},true),"remote recovery rejected")
	check(fix.repair(0,worker,true),"nearby worker recovers bumper")
	check(not fix.repair(0,worker,true),"duplicate recovery rejected")
	check(fix.repair(0,worker,false),"worker applies shared patch")
	check(not fix.repair(0,worker,false),"duplicate patch rejected")
	check(fix.snapshot()[0].repair_supplies==2,"shared supply consumed once")
	fix.tick(19.0,{})
	check(car.patch_ttl==0.0,"patch expires on host")
	check(fix.repair(0,worker,false),"new patch after expiry")
	fix.apply_damage(car,3.0,Vector3.LEFT)
	check(car.patch_ttl==0.0,"impact destroys patch")
	var job := Drive.new()
	var worker_job := {"team":0,"seat":-1,"position":Drive.DEPOT}
	check(not job.delivery(0,worker_job),"remote car cannot load")
	job.cars[0].position = Drive.DEPOT
	check(not job.delivery(1,worker_job),"foreign squad cannot load")
	check(not job.delivery(0,{"team":0,"seat":0,"position":Drive.DEPOT}),"seated worker cannot load")
	check(job.delivery(0,worker_job),"load at depot")
	check(not job.delivery(0,worker_job),"duplicate pickup rejected")
	job.cars[0].position = Drive.DESTINATIONS[0]
	worker_job.position = Drive.DESTINATIONS[0]
	check(job.delivery(0,worker_job),"deliver at destination")
	check(job.orders[0].score==190 and job.orders[1].score==0,"only delivering squad scores")
	check(not job.delivery(0,worker_job),"duplicate delivery rejected")
	check(job.orders[0].destination==1,"next destination rotates")
	job.cars[0].position = Drive.DEPOT
	worker_job.position = Drive.DEPOT
	check(job.delivery(0,worker_job),"second pickup")
	job.tick(91.0,{})
	check(not job.orders[0].loaded and job.orders[0].score==190,"expired cargo gives no points")
	var road := Drive.new()
	var barrier: Vector3 = Drive.BARRIERS[0]
	var vehicle: Dictionary = road.cars[0]
	vehicle.position = barrier+Vector3(0,0,6)
	vehicle.speed = 10.0
	for i in range(60):
		road.submit(1,1,0,both)
		road.tick(1.0/60.0,both)
	check(vehicle.position.distance_to(barrier)>=Drive.CAR_RADIUS+Drive.BARRIER_RADIUS-0.01,"barrier prevents overlap")
	check(vehicle.impacts==1 and vehicle.damage>0.0,"barrier impact damages car once")
	for i in range(60):
		road.submit(1,-1,0,both)
		road.tick(1.0/60.0,both)
	check(vehicle.position.distance_to(barrier)>3.5,"reverse escapes barrier")
	var hole: Vector3 = Drive.POTHOLES[0]
	var bump := Drive.new()
	var bcar: Dictionary = bump.cars[0]
	bcar.position = hole+Vector3(0,0,3)
	bcar.speed = 10.0
	for i in range(60):
		bump.submit(1,1,0,both)
		bump.tick(1.0/60.0,both)
	check(bcar.get("pothole_hits",0)==1 and bcar.damage>0.0,"pothole damages once per crossing")
	check(bump.snapshot()[0].get("pothole_hits",0)==1,"pothole count replicated in snapshot")
	check(bump.segment_distance(hole+Vector3(0,0,10),hole-Vector3(0,0,10),hole)<0.01,"sweep detects high-speed crossing")
	var building_drive := Drive.new()
	var building: Vector3 = Drive.BUILDINGS[0]
	var start := building+Vector3(0,0,6)
	building_drive.cars[0].position = building+Vector3(0,0,-6)
	building_drive.cars[0].speed = 12.0
	building_drive.resolve_road_contact(building_drive.cars[0],start)
	check(building_drive.cars[0].position==start,"swept building contact blocks crossing")
	check(building_drive.cars[0].damage>0.0,"building impact causes damage")
	building_drive.cars[0].position = start+Vector3(0,0,1)
	building_drive.cars[0].speed = -3.0
	building_drive.resolve_road_contact(building_drive.cars[0],start)
	check(building_drive.cars[0].position==start+Vector3(0,0,1),"reverse away from building allowed")
	print("drive state failures: ",failures)
	quit(0 if failures == 0 else 1)
