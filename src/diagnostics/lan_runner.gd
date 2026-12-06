extends Control
const Transport = preload("res://src/net/lan_session.gd")
const World = preload("res://src/net/lan_world.gd")
var status: Label
var session: Transport
var folder := ""
var role := ""
var checks: Array[Dictionary] = []
var children_pids: Array[int] = []
var deadline := 0
var world_view: World
var movement_samples: Array[Dictionary] = []

func _ready() -> void:
	status = Label.new()
	status.position = Vector2(20,20)
	status.add_theme_font_size_override("font_size",24)
	add_child(status)
	var args := OS.get_cmdline_user_args()
	var index := args.find("--lan-worker")
	if index >= 0 and args.size() > index+2:
		role = args[index+1]
		folder = args[index+2]
		call_deferred("worker")
	else:
		call_deferred("launcher")

func save_json(name: String, value: Dictionary) -> void:
	var temp := folder.path_join(name+".tmp")
	var f := FileAccess.open(temp,FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(value,"\t"))
		f.close()
		DirAccess.rename_absolute(temp,folder.path_join(name))

func read_json(name: String) -> Dictionary:
	var path := folder.path_join(name)
	if not FileAccess.file_exists(path):
		return {}
	var value = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}

func check(label: String, ok: bool) -> void:
	checks.append({"name":label,"pass":ok})
	print("LAN ",role," ", "PASS " if ok else "FAIL ",label)
	status.text = "LAN "+role+"\n"+label+" : "+("PASS" if ok else "FAIL")

func until(predicate: Callable, seconds: float = 6.0) -> bool:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if predicate.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return false

func start_child(which: String) -> int:
	var args := PackedStringArray()
	if OS.has_feature("editor"):
		args.append_array(["--path",ProjectSettings.globalize_path("res://")])
	if DisplayServer.get_name()=="headless":
		args.append("--headless")
	else:
		args.append_array(["--resolution","800x450","--position","20,40" if which=="host" else "840,40"])
	args.append_array(["--audio-driver","Dummy","--max-fps","60","--scene","res://lan_diagnostic.tscn","--","--lan-worker",which,folder])
	return OS.create_process(OS.get_executable_path(),args)

func launcher() -> void:
	role = "launcher"
	status.text = "Starting two separate ENet game processes..."
	var base := OS.get_executable_path().get_base_dir() if OS.has_feature("lan_diagnostic") else ProjectSettings.globalize_path("user://")
	var stamp := Time.get_datetime_string_from_system().replace(":","-")+"-"+str(OS.get_process_id())
	var args := OS.get_cmdline_user_args()
	var output_index := args.find("--lan-output")
	folder = args[output_index+1] if output_index>=0 and args.size()>output_index+1 else base.path_join("lan-diagnostics").path_join(stamp)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		folder = ProjectSettings.globalize_path("user://").path_join("lan-diagnostics").path_join(stamp)
		if DirAccess.make_dir_recursive_absolute(folder)!=OK:
			get_tree().quit(2)
			return
	var host_pid := start_child("host")
	check("host process created",host_pid>0)
	if host_pid>0:
		children_pids.append(host_pid)
	var ready: bool = await until(func(): return not read_json("ready.json").is_empty(),8)
	check("host listening",ready)
	if ready:
		var client_pid := start_child("client")
		check("client process created",client_pid>0 and client_pid!=host_pid)
		if client_pid>0:
			children_pids.append(client_pid)
		var complete: bool = await until(func(): return not read_json("host.json").is_empty() and not read_json("client.json").is_empty(),35)
		check("both processes returned reports",complete)
	var host_report := read_json("host.json")
	var client_report := read_json("client.json")
	check("host assertions passed",host_report.get("failures",-1)==0)
	check("client assertions passed",client_report.get("failures",-1)==0)
	check("independent process IDs",host_report.get("pid",0)>0 and client_report.get("pid",0)>0 and host_report.get("pid",0)!=client_report.get("pid",0))
	for pid in children_pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	var failures := count_failures()
	save_json("summary.json",{"failures":failures,"checks":checks,"host":host_report,"client":client_report})
	var zip := ZIPPacker.new()
	if zip.open(folder+".zip")==OK:
		for file in ["summary.json","host.json","client.json","host.png","client.png"]:
			var path := folder.path_join(file)
			if FileAccess.file_exists(path):
				zip.start_file(file)
				zip.write_file(FileAccess.get_file_as_bytes(path))
				zip.close_file()
		zip.close()
	if OS.has_feature("lan_diagnostic") and OS.get_name()=="Windows":
		OS.shell_open(folder.get_base_dir())
	print("LAN diagnostic finished: ",failures," failures; ",folder)
	get_tree().quit(0 if failures==0 else 1)

func count_failures() -> int:
	var count := 0
	for item in checks:
		if not item["pass"]:
			count += 1
	return count

func worker() -> void:
	session = Transport.new()
	session.name = "Session"
	add_child(session)
	if role=="host":
		var port := 24570
		var err := session.host(port,"127.0.0.1")
		while err!=OK and port<24579:
			port += 1
			err = session.host(port,"127.0.0.1")
		check("ENet bind",err==OK)
		if err!=OK:
			await finish_worker()
			return
		save_json("ready.json",{"port":port})
	else:
		var port: int = read_json("ready.json").get("port",24570)
		check("ENet connect initiated",session.join_host("127.0.0.1",port)==OK)
	var joined: bool = await until(func(): return session.latest.get("players",{}).size()==2,8)
	check("two peers visible",joined)
	if not joined:
		await finish_worker()
		return
	var id := session.multiplayer.get_unique_id()
	var team := 0 if role=="host" else 1
	check("assigned squad",session.latest.players[id].team==team)
	session.ready_local(true)
	var avatar_ready: bool = await until(func(): return session.latest_avatars.has(id))
	check("local avatar replicated",avatar_ready)
	if not avatar_ready:
		await finish_worker()
		return
	var initial: Vector3 = session.latest_avatars[id].position
	var walk_end := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<walk_end:
		session.walk_local(0.0,-0.5,0.0,false)
		await get_tree().create_timer(0.05).timeout
	session.walk_local(0.0,0.0,0.0,false)
	check("walking changes authoritative position",await until(func(): return session.latest_avatars[id].position.distance_to(initial)>0.25))
	if role=="client":
		session.driver_local(0,true)
	session.driver_local(team,true)
	var drivers: bool = await until(func(): return session.latest.get("drivers",{}).get(0,0)==1 and session.latest.get("drivers",{}).get(1,0)>1)
	check("both driver seats authorized",drivers)
	if not drivers:
		await finish_worker()
		return
	if DisplayServer.get_name()!="headless":
		world_view = World.new()
		world_view.session = session
		world_view.automated = true
		world_view.chase = true
		status.hide()
		add_child(world_view)
		world_view.set_active(true)
	check("driver avatar occupies seat",await until(func(): return session.latest_avatars.get(id,{}).get("seat",-1)==0))
	var end := Time.get_ticks_msec()+3500
	while Time.get_ticks_msec()<end:
		session.drive_local(0.8,0.0)
		await get_tree().create_timer(0.05).timeout
		if session.latest_avatars.has(id):
			var pos: Vector3 = session.latest_avatars[id].position
			movement_samples.append({"ticks_ms":Time.get_ticks_msec(),"position":[pos.x,pos.y,pos.z],"seat":session.latest_avatars[id].seat})
	var snapshot: Dictionary = session.latest_cars.duplicate(true)
	check("both cars replicated",snapshot.size()==2)
	if snapshot.size()==2:
		check("host car moved",snapshot[0].position.z<0.0)
		check("client car moved",snapshot[1].position.z<0.0)
		check("two distinct cars",snapshot[0].position.distance_to(snapshot[1].position)>2.0)
	session.drive_local(0.0,0.0)
	if role=="client":
		check("cannot claim foreign driver",session.latest.drivers[0]==1)
		var stopped: bool = await until(func(): return absf(session.latest_cars[team].speed)<1.0)
		check("car stops after zero throttle",stopped)
		session.seat_local(team,-1)
		check("driver exits to ground",await until(func(): return session.latest_avatars.get(id,{}).get("seat",0)==-1))
		session.seat_local(team,1)
		check("passenger seat replicated",await until(func(): return session.latest_avatars.get(id,{}).get("seat",-1)==1))
		session.seat_local(team,-1)
		check("passenger exits",await until(func(): return session.latest_avatars.get(id,{}).get("seat",0)==-1))
		await finish_worker()
	else:
		check("client disconnect observed",await until(func(): return session.latest.get("players",{}).size()==1,14))
		check("disconnected seat released",session.latest.drivers.get(1,-1)==0)
		await finish_worker()

func finish_worker() -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(role+".png"))
	var cars: Dictionary = {}
	for team in session.latest_cars:
		var car: Dictionary = session.latest_cars[team]
		var pos: Vector3 = car.position
		cars[str(team)] = {"position":[pos.x,pos.y,pos.z],"speed":car.speed,"yaw":car.yaw}
	save_json(role+".json",{"pid":OS.get_process_id(),"role":role,"failures":count_failures(),"checks":checks,"cars":cars,"movement_samples":movement_samples})
	session.stop()
	get_tree().quit(0 if count_failures()==0 else 1)
