extends Node
const Matrix = preload("res://src/diagnostics/repair_matrix.gd")
const Recorder = preload("res://src/diagnostics/mjpeg_writer.gd")
var game
var recorder := Recorder.new()
var log_file: FileAccess
var folder: String
var stage := 0
var elapsed := 0.0
var total := 0.0
var sample_time := 0.0
var capture_time := 0.0
var start_position := Vector3.ZERO
var start_yaw := 0.0
var repair_issued := false
var results: Array[Dictionary] = []
var finished := false
var capture_enabled := true
var frame_count := 0
var track_setup := false
var track_collision_start := 0
var peak_height := 0.0
var endurance_valid := true
var endurance_peak_speed := 0.0
var brake_entry_speed := 0.0
var stage_names := ["Kit","Walk","Accelerate","Steer","Brake","Reverse","Exit","Cargo pickup","Store","Hood and repair","Patch visible","Wheel detach","Recover","Throw","Barrier impact","Speed bumps","Isolated acceleration","Isolated braking","Door animation","Endurance","Finish"]

func _ready() -> void:
	game = get_parent()
	capture_enabled = not "--diagnostic-no-video" in OS.get_cmdline_user_args()
	var stamp := Time.get_datetime_string_from_system().replace(":","-")
	var base := OS.get_executable_path().get_base_dir() if OS.has_feature("diagnostic") else ProjectSettings.globalize_path("user://")
	var args := OS.get_cmdline_user_args()
	var output_index := args.find("--diagnostic-output")
	folder = args[output_index+1] if output_index>=0 and args.size()>output_index+1 else base.path_join("diagnostics").path_join(stamp)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		folder = ProjectSettings.globalize_path("user://").path_join("diagnostics").path_join(stamp)
		DirAccess.make_dir_recursive_absolute(folder)
	log_file = FileAccess.open(folder.path_join("telemetry.jsonl"),FileAccess.WRITE)
	if log_file == null:
		printerr("FAIL: cannot open diagnostic log")
		get_tree().quit(2)
		return
	if capture_enabled:
		capture_enabled = recorder.open(folder.path_join("gameplay.avi"),960,540,8)
		if not capture_enabled:
			printerr("FAIL: cannot open video")
	write_event("start",{"version":"diagnostic-v1","engine":Engine.get_version_info().get("string",""),"os":OS.get_name(),"cpu_threads":OS.get_processor_count(),"gpu":RenderingServer.get_video_adapter_name(),"video":capture_enabled})
	for result in Matrix.run():
		check(result["name"],result["pass"])
	print("Diagnostic output: ",folder)

func write_event(kind: String, details: Dictionary) -> void:
	if log_file != null:
		log_file.store_line(JSON.stringify({"type":kind,"time":snappedf(total,0.001),"stage":stage_names[mini(stage,stage_names.size()-1)],"data":details}))
		log_file.flush()

func vec(value: Vector3) -> Array:
	return [value.x,value.y,value.z]

func check(label: String, condition: bool) -> void:
	results.append({"name":label,"pass":condition})
	write_event("assertion",results.back())
	print("DIAG ", "PASS " if condition else "FAIL ",label)

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)

func keys(value: Array) -> void:
	game.diagnostic_keys = value

func advance() -> void:
	keys([])
	stage += 1
	elapsed = 0.0
	track_setup = false
	write_event("stage",{"index":stage})

func place(local: Vector3, look_at_local: Vector3) -> void:
	# Fixture placement isolates interaction tests, not a pathfinding test.
	game.player.global_position = game.car.to_global(local)
	game.player.velocity = Vector3.ZERO
	var direction: Vector3 = game.car.to_global(look_at_local)-(game.player.global_position+Vector3(0,1.6,0))
	game.yaw = atan2(-direction.x,-direction.z)
	game.pitch = atan2(direction.y,Vector2(direction.x,direction.z).length())
	game.update_camera()
	write_event("fixture_placement",{"position":vec(game.player.global_position)})

func grab_item(item: String) -> bool:
	# Use actual Q path; deterministic cargo fallback picks first entry.
	for body in game.cargo_slots.keys():
		if body.get_meta("item") == item:
			var slot: int = game.cargo_slots[body]
			var old: Dictionary = game.cargo_slots.duplicate()
			game.cargo_slots.clear()
			game.cargo_slots[body] = slot
			for other in old:
				if other != body:
					game.cargo_slots[other] = old[other]
			place(Vector3(0,0,2.65),Vector3(0,1.2,5))
			key(KEY_Q)
			return true
	return false

func track_fixture(position: Vector3) -> void:
	# Reset damage for an isolated test, not a repair or normal gameplay action.
	game.model.faults.clear()
	game.model.patches.clear()
	game.hood_open = false
	game.door_open = [false,false]
	game.car.global_position = position
	game.car.rotation = Vector3.ZERO
	game.car.velocity = Vector3.ZERO
	game.speed = 0.0
	game.distance_since_fault = 0.0
	game.next_fault = 0
	if not game.driving:
		place(Vector3(2.2,0,0),Vector3.ZERO)
		key(KEY_E)
	if not game.exterior_camera:
		key(KEY_V)
	track_collision_start = game.collision_count
	peak_height = game.car.global_position.y
	write_event("track_fixture",{"position":vec(position),"damage_reset":true})

func _physics_process(delta: float) -> void:
	if finished or log_file == null:
		return
	total += delta
	elapsed += delta
	sample_time += delta
	if sample_time >= 0.25:
		sample_time = 0.0
		write_event("sample",{"fps":Engine.get_frames_per_second(),"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"player":vec(game.player.global_position),"car":vec(game.car.global_position),"camera":vec(game.camera.global_position),"yaw":game.car.rotation.y,"speed":game.speed,"collision_count":game.collision_count,"impact_speed":game.last_impact_speed,"driving":game.driving,"faults":game.model.faults,"patches":game.model.patches,"inventory":game.model.inventory,"cargo":game.cargo_slots.size(),"held":str(game.held.get_meta("item")) if is_instance_valid(game.held) else "","detached":game.detached.keys(),"notice":game.notice})
	if total > 75:
		check("diagnostic completed within time limit",false)
		finish()
		return
	match stage:
		0:
			key(KEY_1)
			key(KEY_2)
			key(KEY_3)
			key(KEY_ENTER)
			check("three types and nine supplies",game.started and game.supplies.size()==9)
			start_position = game.player.global_position
			advance()
		1:
			keys([KEY_W])
			if elapsed >= 0.45:
				check("walking moves player",game.player.global_position.distance_to(start_position)>0.6)
				place(Vector3(2.2,0,0),Vector3.ZERO)
				key(KEY_E)
				check("enter driver seat",game.driving)
				start_position = game.car.global_position
				advance()
		2:
			keys([KEY_W])
			if elapsed >= 1.8:
				check("accelerate and translate",game.speed>5 and game.car.global_position.distance_to(start_position)>3)
				check("camera follows car",game.camera.global_position.distance_to(game.car.to_global(Vector3(0,1.55,-0.2)))<0.1)
				start_yaw = game.car.rotation.y
				advance()
		3:
			keys([KEY_W,KEY_A])
			if elapsed >= 0.8:
				check("steering changes yaw",absf(angle_difference(start_yaw,game.car.rotation.y))>0.3)
				advance()
		4:
			keys([KEY_SPACE])
			if elapsed >= 1.0:
				check("brake slows to stop",absf(game.speed)<0.5)
				advance()
		5:
			keys([KEY_S])
			if elapsed >= 1.0:
				check("reverse reaches negative speed",game.speed < -1.0)
				key(KEY_F)
				check("fault slows car",game.model.active("belt") and game.model.speed_factor()<1.0)
				advance()
		6:
			key(KEY_E)
			check("exit driver seat",not game.driving)
			check("closed hood gates belt",game.nearest_module()!="belt")
			grab_item("soap")
			advance()
		7:
			if elapsed >= 0.7:
				check("Q retrieves soap from cargo",is_instance_valid(game.held) and game.held.get_meta("item")=="soap")
				key(KEY_E)
				check("cannot drive holding supply",not game.driving)
				key(KEY_C)
				advance()
		8:
			if elapsed >= 0.7:
				check("C returns supply to cargo",not is_instance_valid(game.held) and game.cargo_slots.size()==9)
				grab_item("soap")
				advance()
		9:
			if elapsed >= 0.7:
				if not repair_issued:
					check("second pickup is soap",is_instance_valid(game.held) and game.held.get_meta("item")=="soap")
					place(Vector3(-1.65,0,-1.15),Vector3(-0.55,1,-1.3))
					key(KEY_H)
					check("hood opened",game.hood_open)
					repair_issued = true
					elapsed = 0.0
				else:
					print("DIAG repair context: target=",game.nearest_module()," held=",game.held.get_meta("item") if is_instance_valid(game.held) else "none"," faults=",game.model.faults," player=",game.player.global_position," car=",game.car.global_position)
					check("belt selected with adjacent faults",game.nearest_module()=="belt")
					key(KEY_R)
					print("DIAG repair result: ",game.notice," inventory=",game.model.inventory)
					check("soap repairs belt and consumed",game.model.patches.has("belt") and game.model.inventory.get("soap",0)==2 and not is_instance_valid(game.held))
					advance()
		10:
			if elapsed >= 1.0:
				check("visible patch and hood animation",game.patch_visuals["belt"].visible and game.hood.rotation.x>0.8)
				var was_patched: bool = game.model.patches.has("belt")
				game.model.tick(15.0)
				check("temporary patch expires",was_patched and game.model.active("belt"))
				game.model.damage("wheel")
				game.detach_requested.append("wheel")
				advance()
		11:
			if elapsed >= 0.5:
				check("wheel detached",game.detached.has("wheel") and not game.wheels[0].visible)
				if game.detached.has("wheel"):
					var part: RigidBody3D = game.loose_parts["wheel"]
					part.freeze = true
					part.global_position = game.car.to_global(Vector3(-1.8,0.45,-1.17))
					place(Vector3(-2.0,0,-1.17),Vector3(-1,0.5,-1.17))
					key(KEY_B)
				advance()
		12:
			if elapsed >= 0.7:
				check("B recovers wheel without curing fault",not game.detached.has("wheel") and game.wheels[0].visible and game.model.active("wheel"))
				grab_item("wire")
				advance()
		13:
			if elapsed >= 0.6:
				var body: RigidBody3D = game.held
				key(KEY_T)
				check("T throws supply",is_instance_valid(body) and not is_instance_valid(game.held) and not body.freeze)
				advance()
		14:
			if not track_setup:
				track_fixture(Vector3(29,0.15,-17))
				track_setup = true
			keys([KEY_W])
			if elapsed >= 2.5 or game.collision_count > track_collision_start:
				check("barrier collision registered",game.collision_count > track_collision_start)
				check("impact caused fault",not game.model.faults.is_empty())
				write_event("impact",{"speed_mps":game.last_impact_speed,"position":vec(game.car.global_position)})
				advance()
		15:
			if not track_setup:
				track_fixture(Vector3(29,0.15,0))
				track_setup = true
			keys([KEY_W])
			peak_height = maxf(peak_height,game.car.global_position.y)
			if elapsed >= 3.0:
				write_event("bump_result",{"crossed_first_bump":game.car.global_position.z < -7.0,"peak_height":peak_height,"position":vec(game.car.global_position),"collisions":game.collision_count-track_collision_start})
				check("car position finite on bumps",game.car.global_position.is_finite())
				advance()
		16:
			if not track_setup:
				track_fixture(Vector3(-29,0.15,27))
				track_setup = true
			keys([KEY_W])
			if elapsed>=1.5:
				brake_entry_speed = absf(game.speed)
				check("isolated acceleration without collision",brake_entry_speed>5.0 and game.collision_count==track_collision_start)
				# Preserve the collision baseline for the next stage.
				advance()
		17:
			keys([KEY_SPACE])
			if elapsed>=0.8:
				check("brake stops without collision",brake_entry_speed>5.0 and absf(game.speed)<0.5 and game.collision_count==track_collision_start)
				key(KEY_E)
				place(Vector3(1.75,0,-0.4),Vector3(0.83,1.18,-0.4))
				key(KEY_G)
				check("right door opened by input",game.door_open[1])
				advance()
		18:
			if elapsed>=0.7:
				check("right door animation completed",absf(game.doors[1].rotation.y)>0.8)
				key(KEY_G)
				check("right door closes by input",not game.door_open[1])
				advance()
		19:
			if not track_setup:
				track_fixture(Vector3(-29,0.15,10))
				track_setup = true
			# Alternating drive / reverse avoids running into the map edge.
			keys([KEY_W] if int(elapsed/2.0)%2==0 else [KEY_S])
			var p: Vector3 = game.car.global_position
			endurance_valid = endurance_valid and p.is_finite() and is_finite(game.speed) and absf(p.x)<45.0 and absf(p.z)<45.0
			endurance_peak_speed = maxf(endurance_peak_speed,absf(game.speed))
			if elapsed>=20.0:
				check("20 second endurance finite bounded vehicle",endurance_valid)
				check("endurance vehicle still moves",endurance_peak_speed>5.0)
				write_event("endurance",{"duration":elapsed,"peak_speed_mps":endurance_peak_speed,"collisions":game.collision_count-track_collision_start})
				advance()
		20:
			if elapsed>=0.8:
				finish()

func _process(delta: float) -> void:
	if finished or not capture_enabled:
		return
	capture_time += delta
	if capture_time >= 0.125:
		capture_time = fmod(capture_time,0.125)
		recorder.append_frame(get_viewport().get_texture().get_image())

func finish() -> void:
	if finished:
		return
	finished = true
	keys([])
	if capture_enabled:
		frame_count = recorder.finish()
		check("video captured",frame_count>0)
	elif not "--diagnostic-no-video" in OS.get_cmdline_user_args():
		check("video recorder opened",false)
	var failures := 0
	for result in results:
		if not result["pass"]:
			failures += 1
	write_event("finish",{"failures":failures,"frames":frame_count})
	log_file.close()
	var summary := FileAccess.open(folder.path_join("summary.json"),FileAccess.WRITE)
	if summary != null:
		summary.store_string(JSON.stringify({"checks":results,"failures":failures,"video_frames":frame_count}, "\t"))
		summary.close()
	var zip := ZIPPacker.new()
	var archive := folder+".zip"
	if zip.open(archive) == OK:
		for name in ["summary.json","telemetry.jsonl","gameplay.avi"]:
			var path := folder.path_join(name)
			if FileAccess.file_exists(path):
				zip.start_file(name)
				zip.write_file(FileAccess.get_file_as_bytes(path))
				zip.close_file()
		zip.close()
	print("Diagnostic finished: ",failures," failures, ",archive)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("diagnostic") and OS.get_name()=="Windows":
		OS.shell_open(folder.get_base_dir())
	get_tree().quit(0 if failures==0 else 1)
