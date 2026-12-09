extends Control
var folder := ""
var status: Label
var results: Array[Dictionary] = []

func _ready() -> void:
	status = Label.new()
	status.position = Vector2(24,24)
	status.add_theme_font_size_override("font_size",22)
	add_child(status)
	call_deferred("run")

func read_summary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args.find("--suite-output")
	var base := OS.get_executable_path().get_base_dir() if OS.has_feature("full_diagnostic") else ProjectSettings.globalize_path("user://")
	folder = args[output+1] if output>=0 and args.size()>output+1 else base.path_join("full-diagnostics").path_join(Time.get_datetime_string_from_system().replace(":","-")+"-"+str(OS.get_process_id()))
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(2)
		return
	var suites := [
		{"name":"garage","scene":"res://main.tscn","flags":["--diagnostic","--diagnostic-output"]},
		{"name":"lan-two","scene":"res://lan_diagnostic.tscn","flags":["--lan-output"]},
		{"name":"lan-four","scene":"res://lan_four_diagnostic.tscn","flags":["--four-output"]},
		{"name":"lan-eight-stress","scene":"res://lan_four_diagnostic.tscn","flags":["--four-output"],"extra":["--players","8","--network-stress"]}
	]
	# Independent second eight-peer run: fresh processes, ports and reports.
	var repeat: Dictionary = suites[3].duplicate(true)
	repeat.name = "lan-eight-stress-repeat"
	suites.append(repeat)
	for suite in suites:
		status.text = "Running diagnostics: "+suite.name+"\nDo not use controls. Reports are saved locally."
		var child_args := PackedStringArray()
		if OS.has_feature("editor"):
			child_args.append_array(["--path",ProjectSettings.globalize_path("res://")])
		if DisplayServer.get_name()=="headless":
			child_args.append("--headless")
		else:
			child_args.append_array(["--resolution","960x540"])
		child_args.append_array(["--audio-driver","Dummy","--max-fps","60","--scene",suite.scene,"--"])
		child_args.append_array(suite.flags)
		var dest := folder.path_join(suite.name)
		child_args.append(dest)
		child_args.append_array(suite.get("extra",[]))
		if DisplayServer.get_name()=="headless" and suite.name=="garage":
			child_args.append("--diagnostic-no-video")
		var pid := OS.create_process(OS.get_executable_path(),child_args)
		var limit := Time.get_ticks_msec()+240000
		while pid>0 and OS.is_process_running(pid) and Time.get_ticks_msec()<limit:
			await get_tree().create_timer(0.15).timeout
		var timed_out := pid>0 and OS.is_process_running(pid)
		if timed_out:
			OS.kill(pid)
		var report := read_summary(dest.path_join("summary.json"))
		var passed: bool = pid>0 and not timed_out and report.get("failures",-1)==0
		results.append({"suite":suite.name,"pass":passed,"timeout":timed_out,"report":report})
		print("SUITE ",suite.name," ","PASS" if passed else "FAIL")
	var failures := 0
	for result in results:
		if not result["pass"]:
			failures+=1
	var f := FileAccess.open(folder.path_join("summary.json"),FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify({"failures":failures,"suites":results},"\t"))
		f.close()
	var zip := ZIPPacker.new()
	var archive := folder+".zip"
	if zip.open(archive)==OK:
		add_files(zip,folder,"")
		zip.close()
	# Keep the uncompressed report directory too, for inspection if ZIP fails.
	status.text = "Finished: %d failed suites\n%s" % [failures,archive]
	if OS.has_feature("full_diagnostic") and OS.get_name()=="Windows":
		OS.shell_open(folder.get_base_dir())
	get_tree().quit(0 if failures==0 else 1)

func add_files(zip: ZIPPacker, path: String, prefix: String) -> void:
	var dir := DirAccess.open(path)
	if dir==null:
		return
	for file in dir.get_files():
		if file.ends_with(".tmp") or file.ends_with(".zip"):
			continue
		zip.start_file(prefix+file)
		zip.write_file(FileAccess.get_file_as_bytes(path.path_join(file)))
		zip.close_file()
	for name in dir.get_directories():
		add_files(zip,path.path_join(name),prefix+name+"/")
