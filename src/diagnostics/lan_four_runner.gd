extends Control
const Transport = preload("res://src/net/lan_session.gd")
const World = preload("res://src/net/lan_world.gd")
const Impairment = preload("res://src/diagnostics/udp_impairment.gd")
const Recorder = preload("res://src/diagnostics/mjpeg_writer.gd")
var folder := ""
var slot := -1
var player_count := 4
var stress := false
var proxy: Impairment
var session: Transport
var view: World
var recorder := Recorder.new()
var recording := false
var frames := 0
var capture_elapsed := 0.0
var checks: Array[Dictionary] = []
var samples: Array[Dictionary] = []
var pids: Array[int] = []
var status: Label
var port := 24620
var timeout_seconds := 20.0
var network_stats: Dictionary = {}

func _ready() -> void:
	status = Label.new()
	status.position = Vector2(20,20)
	status.text = "Four-player LAN diagnostic"
	add_child(status)
	var args := OS.get_cmdline_user_args()
	var count_index := args.find("--players")
	if count_index>=0 and args.size()>count_index+1:
		player_count = 8 if int(args[count_index+1])==8 else 4
	stress = "--network-stress" in args
	var index := args.find("--four-worker")
	if index>=0 and args.size()>index+2:
		slot = int(args[index+1])
		folder = args[index+2]
		call_deferred("worker")
	else:
		call_deferred("launch")

func save(name: String, data: Dictionary) -> void:
	var tmp := folder.path_join(name+".tmp")
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		return
	f.store_string(JSON.stringify(data,"\t"))
	f.close()
	DirAccess.rename_absolute(tmp,folder.path_join(name))

func read(name: String) -> Dictionary:
	var path := folder.path_join(name)
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"pass":passed})
	print("FOUR ",slot," ", "PASS " if passed else "FAIL ",label)

func failures() -> int:
	var n := 0
	for c in checks:
		if not c["pass"]:
			n+=1
	return n

func wait_for(predicate: Callable, seconds: float=20.0) -> bool:
	var limit := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<limit:
		if predicate.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return false

func spawn(index: int) -> int:
	var args := PackedStringArray()
	if OS.has_feature("editor"):
		args.append_array(["--path",ProjectSettings.globalize_path("res://")])
	if DisplayServer.get_name()=="headless" or player_count==8:
		args.append("--headless")
	else:
		args.append_array(["--resolution","640x360","--position","%d,%d" % [20+index%2*660,40+int(index/2)*400]])
	args.append_array(["--audio-driver","Dummy","--max-fps","30","--scene","res://lan_four_diagnostic.tscn","--","--four-worker",str(index),folder,"--players",str(player_count)])
	if stress:
		args.append("--network-stress")
	return OS.create_process(OS.get_executable_path(),args)

func launch() -> void:
	var args := OS.get_cmdline_user_args()
	var arg_index := args.find("--four-output")
	folder = args[arg_index+1] if arg_index>=0 and args.size()>arg_index+1 else ProjectSettings.globalize_path("user://").path_join("four-diagnostics").path_join(Time.get_datetime_string_from_system().replace(":","-")+"-"+str(OS.get_process_id()))
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(2)
		return
	for i in range(player_count):
		var pid := spawn(i)
		check("spawn process "+str(i),pid>0 and pid not in pids)
		if pid<=0:
			break
		pids.append(pid)
		var joined: bool = await wait_for(func(): return not read("joined%d.json"%i).is_empty(),12)
		check("ordered join "+str(i),joined)
		if not joined:
			break
	save("begin.json",{"start":true})
	var all_done: bool = await wait_for(func(): 
		for i in range(player_count):
			if read("worker%d.json"%i).is_empty():
				return false
		return true,150)
	check("all worker reports returned",all_done)
	var reports: Array[Dictionary] = []
	var distinct: Dictionary = {}
	for i in range(player_count):
		var report := read("worker%d.json"%i)
		reports.append(report)
		check("worker %d passed"%i,report.get("failures",-1)==0)
		if not report.is_empty():
			distinct[report.get("pid",0)] = true
	check("distinct process IDs",distinct.size()==player_count and not distinct.has(0))
	var exited: bool = await wait_for(func():
		for pid in pids:
			if OS.is_process_running(pid):
				return false
		return true,8)
	check("workers exited normally",exited)
	for pid in pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	save("summary.json",{"suite":"lan-processes","player_count":player_count,"network_stress":stress,"failures":failures(),"checks":checks,"workers":reports})
	print("LAN process diagnostic finished: ",failures()," failures; ",folder)
	get_tree().quit(0 if failures()==0 else 1)

func local_avatar() -> Dictionary:
	return session.latest_avatars.get(session.multiplayer.get_unique_id(),{})

func team_car(team: int) -> Dictionary:
	return session.latest_cars.get(team,{})

func sample(label: String) -> void:
	var a := local_avatar()
	var c := team_car(slot%2)
	var pos: Vector3 = a.get("position",Vector3.ZERO)
	var car_pos: Vector3 = c.get("position",Vector3.ZERO)
	samples.append({"phase":label,"ticks_ms":Time.get_ticks_msec(),"avatar":[pos.x,pos.y,pos.z],"car":[car_pos.x,car_pos.y,car_pos.z],"seat":a.get("seat",-2),"speed":c.get("speed",0.0),"fps":Engine.get_frames_per_second(),"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})

func phase(name: String) -> bool:
	save(name+"-"+str(slot)+".json",{"ok":true})
	return await wait_for(func():
		for i in range(player_count):
			if read(name+"-"+str(i)+".json").is_empty():
				return false
		return true,30)

func drive_for(seconds: float, throttle: float, steer: float, label: String) -> void:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if slot<2:
			session.drive_local(throttle,steer if slot==0 else -steer)
		sample(label)
		await get_tree().create_timer(0.1).timeout

func worker() -> void:
	session = Transport.new()
	session.name = "Session"
	add_child(session)
	var error: Error
	if slot==0:
		error = session.host(port,"127.0.0.1")
		while error!=OK and port<24629:
			port+=1
			error = session.host(port,"127.0.0.1")
		if error==OK:
			save("port.json",{"port":port})
	else:
		port = read("port.json").get("port",24620)
		if stress and slot==1:
			proxy = Impairment.new()
			add_child(proxy)
			var relay_port := proxy.start(port)
			check("UDP relay starts",relay_port>0)
			if relay_port<=0:
				finish_worker()
				return
			port = relay_port
		error = session.join_host("127.0.0.1",port)
	check("network initialization",error==OK)
	if error!=OK:
		finish_worker()
		return
	var joined: bool = await wait_for(func(): return not local_avatar().is_empty(),12)
	check("avatar received",joined)
	if not joined:
		finish_worker()
		return
	check("expected team",local_avatar().get("team",-1)==slot%2)
	save("joined%d.json"%slot,{"pid":OS.get_process_id()})
	var ready: bool = await wait_for(func(): return not read("begin.json").is_empty() and session.latest_avatars.size()==player_count)
	check("all avatars replicated",ready)
	if not ready:
		finish_worker()
		return
	if DisplayServer.get_name()!="headless":
		view = World.new()
		view.session = session
		view.automated = true
		view.chase = true
		add_child(view)
		view.set_active(true)
		status.hide()
		recording = recorder.open(folder.path_join("worker%d.avi"%slot),640,360,8)
		check("recorder opened",recording)
	var team := slot%2
	var seat := int(slot/2)
	session.seat_local(team,seat)
	check("seat assigned",await wait_for(func(): return local_avatar().get("seat",-1)==seat))
	check("all seats ready",await phase("seated"))
	var before: Vector3 = local_avatar().get("position",Vector3.ZERO)
	await drive_for(3.0,0.65,0.14,"drive")
	check("moves with vehicle",local_avatar().get("position",Vector3.ZERO).distance_to(before)>2.0)
	await drive_for(2.0,0.0,0.0,"brake")
	check("car stops",await wait_for(func(): return absf(team_car(team).get("speed",99.0))<1.0))
	check("stop barrier",await phase("stopped"))
	if stress:
		await network_endurance()
		check("network endurance barrier",await phase("endurance_done"))
	if slot>=2:
		session.seat_local(team,-1)
		check("passenger exits",await wait_for(func(): return local_avatar().get("seat",0)==-1))
	var abandoned: Vector3 = local_avatar().get("position",Vector3.ZERO)
	check("exit barrier",await phase("exited"))
	# Isolate the boarding regression from the preceding damaged-car stress:
	# require an actual out-of-range or moving fixture before sending the RPC.
	var abandon_deadline := Time.get_ticks_msec()+6000
	var unsafe := false
	while Time.get_ticks_msec()<abandon_deadline:
		if slot<2:
			var c := team_car(team)
			var pos: Vector3 = c.get("position",Vector3.ZERO)
			# Reverse away from a wall rather than repeatedly driving into it.
			var forward := Vector3(0,0,-1).rotated(Vector3.UP,float(c.get("yaw",0.0)))
			var throttle := -0.8 if (pos+forward*5.0).abs().x>40.0 or (pos+forward*5.0).abs().z>40.0 else 0.8
			session.drive_local(throttle,0.0)
		else:
			var c := team_car(team)
			var pos: Vector3 = c.get("position",Vector3.ZERO)
			if pos.distance_to(abandoned)>4.0:
				unsafe = true
				save("abandon-far-%d.json"%slot,{"distance":pos.distance_to(abandoned)})
		sample("abandon")
		var all_far := true
		for i in range(2,player_count):
			if read("abandon-far-%d.json"%i).is_empty():
				all_far = false
		if all_far:
			break
		await get_tree().create_timer(0.1).timeout
	check("abandon distance fixture",unsafe if slot>=2 else true)
	await drive_for(2.0,0.0,0.0,"abandon_brake")
	check("abandon stopped barrier",await phase("abandon_stopped"))
	if slot>=2:
		check("abandoned passenger remains",local_avatar().get("position",Vector3.ZERO).distance_to(abandoned)<0.15)
		var distance: float = abandoned.distance_to(team_car(team).get("position",Vector3.ZERO))
		check("reboard request is out of range",distance>3.2)
		session.seat_local(team,seat)
		await get_tree().create_timer(0.5).timeout
		check("cannot reboard at distance or speed",local_avatar().get("seat",0)==-1)
	await drive_for(2.0,0.0,0.0,"stop again")
	check("reconnect barrier",await phase("reconnect"))
	if slot==player_count-1:
		var old_id := session.multiplayer.get_unique_id()
		session.stop()
		save("old-peer.json",{"id":old_id})
		check("host confirms departure",await wait_for(func(): return not read("departed.json").is_empty()))
		check("reconnect initiated",session.join_host("127.0.0.1",port)==OK)
		check("reconnected avatar",await wait_for(func(): return not local_avatar().is_empty() and session.latest_avatars.size()==player_count))
		check("reconnected on foot",local_avatar().get("seat",0)==-1)
		save("rejoined.json",{"id":session.multiplayer.get_unique_id()})
	elif slot==0:
		check("disconnect removes avatar",await wait_for(func(): return session.latest_avatars.size()==player_count-1 and not read("old-peer.json").is_empty()))
		var old_id: int = read("old-peer.json").get("id",0)
		check("old avatar removed",not session.latest_avatars.has(old_id))
		save("departed.json",{"ok":true})
		check("rejoin restores roster",await wait_for(func(): return session.latest_avatars.size()==player_count and not read("rejoined.json").is_empty()))
	else:
		check("reconnect observed",await wait_for(func(): return not read("rejoined.json").is_empty()))
	check("final barrier",await phase("complete"))
	if slot==0:
		session.diagnostics_quiesced = true
		await get_tree().create_timer(0.3).timeout
		save("shutdown.json",{"ok":true})
	else:
		check("coordinated host shutdown",await wait_for(func(): return not read("shutdown.json").is_empty()))
	sample("final")
	finish_worker()

func network_endurance() -> void:
	var team := slot%2
	var seat := int(slot/2)
	var initial: Vector3 = team_car(team).get("position",Vector3.ZERO)
	if proxy!=null:
		proxy.configure(60,10)
	check("impairment start barrier",await phase("impairment_start"))
	var valid := true
	var moved := false
	for i in range(12):
		if i==6 and proxy!=null:
			proxy.configure(125,10)
		await drive_for(2.0,-0.6 if i%2==0 else 0.35,0.0,"network_stress_%d"%i)
		var car := team_car(team)
		var position: Vector3 = car.get("position",Vector3.ZERO)
		valid = valid and position.is_finite() and is_finite(float(car.get("speed",NAN))) and session.latest_avatars.size()==player_count and local_avatar().get("seat",-1)==seat
		moved = moved or position.distance_to(initial)>1.0
	check("24s under impaired link keeps finite state and seats",valid)
	check("car moves during stress",moved)
	# Let driver commands expire rather than transmit brake messages.
	await drive_for(1.5,0.6,0.0,"before_blackout")
	# All workers must finish sending before any starts the fixed blackout window.
	check("blackout input stopped barrier",await phase("blackout_start"))
	var end := Time.get_ticks_msec()+2500
	while Time.get_ticks_msec()<end:
		sample("no_driver_commands")
		await get_tree().create_timer(0.1).timeout
	sample("blackout_assertion")
	check("car stops when driver input expires",absf(float(team_car(team).get("speed",99.0)))<0.5)
	# Do not allow a driver to resume while another peer is still asserting.
	check("blackout observed barrier",await phase("blackout_observed"))
	check("recovery start barrier",await phase("recovery_start"))
	# Keep sending reverse while observers receive delayed snapshots. A fixed
	# 1.2s sample can land in a loss burst; require actual recovery within 4s.
	var recovery_deadline := Time.get_ticks_msec()+4000
	var recovery_speed := 0.0
	var recovered := false
	while Time.get_ticks_msec()<recovery_deadline:
		if slot<2:
			session.drive_local(-0.5,0.0)
		recovery_speed = float(team_car(team).get("speed",0.0))
		if recovery_speed < -0.5 and not recovered:
			recovered = true
			sample("recovery_assertion")
			save("recovered-%d.json"%slot,{"speed":recovery_speed})
		sample("recovery")
		var everyone := true
		for i in range(player_count):
			if read("recovered-%d.json"%i).is_empty():
				everyone = false
		if everyone:
			break
		await get_tree().create_timer(0.1).timeout
	if slot==0:
		for car_team in session.drive.cars:
			var intent: Dictionary = session.drive.intents.get(car_team,{})
			samples.append({"phase":"recovery_authority","ticks_ms":Time.get_ticks_msec(),"team":car_team,"speed":session.drive.cars[car_team].speed,"intent_peer":intent.get("peer",0),"intent_ttl":intent.get("ttl",0.0),"intent_throttle":intent.get("throttle",0.0)})
	check("driver recovers after blackout",recovered)
	# No peer starts braking until all peers have captured their assertion.
	check("recovery observed barrier",await phase("recovery_observed"))
	await drive_for(2.0,0.0,0.0,"stress_stop")
	if proxy!=null:
		network_stats = proxy.stats()
		check("UDP loss actually exercised",network_stats.dropped[0]>0 and network_stats.dropped[1]>0)
		check("UDP relay forwards both directions",network_stats.forwarded[0]>0 and network_stats.forwarded[1]>0 and network_stats.send_errors==0)
		proxy.configure(0,0)
	check("stopped after stress",await wait_for(func(): return absf(float(team_car(team).get("speed",99.0)))<1.0))

func _process(delta: float) -> void:
	if not recording:
		return
	capture_elapsed+=delta
	if capture_elapsed>=0.125:
		capture_elapsed=fmod(capture_elapsed,0.125)
		recorder.append_frame(get_viewport().get_texture().get_image())

func finish_worker() -> void:
	if recording:
		recording=false
		frames=recorder.finish()
		check("video frames captured",frames>0)
	save("worker%d.json"%slot,{"slot":slot,"pid":OS.get_process_id(),"failures":failures(),"checks":checks,"samples":samples,"video_frames":frames,"network":network_stats})
	if session!=null:
		if slot==0:
			await get_tree().create_timer(0.7).timeout
		session.stop()
	get_tree().quit(0 if failures()==0 else 1)
