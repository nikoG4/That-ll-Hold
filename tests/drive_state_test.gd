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
	print("drive state failures: ",failures)
	quit(0 if failures == 0 else 1)
