extends Node3D
## Read-only car visuals. Only the host DriveState advances gameplay.
const Assets = preload("res://src/prototype_assets.gd")
const Transport = preload("res://src/net/lan_session.gd")
const Drive = preload("res://src/net/drive_state.gd")
var cargo_meshes: Dictionary = {}
var delivery_markers: Array[MeshInstance3D] = []
var session: Transport
var cars: Dictionary = {}
var targets: Dictionary = {}
var imported_cars: Dictionary = {}
var placeholder_cars: Dictionary = {}
var attached_bumpers: Dictionary = {}
var loose_bumpers: Dictionary = {}
var patch_meshes: Dictionary = {}
var camera: Camera3D
var hud: Label
var canvas: CanvasLayer
var active := false
var automated := false
var send_elapsed := 0.0
var avatar_nodes: Dictionary = {}
var avatar_targets: Dictionary = {}
var look_yaw := 0.0
var look_pitch := 0.0
var previous_seat := -2
var chase := false

func _ready() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-30,0)
	add_child(light)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9acde5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.8
	world.environment = env
	add_child(world)
	box(self,Vector3(0,-0.5,0),Vector3(88,1,88),Color("#78996b"))
	box(self,Vector3(0,0.025,0),Vector3(12,0.05,84),Color("#656970"))
	box(self,Vector3(0,0.04,0),Vector3(84,0.08,12),Color("#656970"))
	for i in range(-4,5):
		if i != 0:
			box(self,Vector3(0,0.09,i*9),Vector3(0.18,0.02,3),Color("#e6cb8b"))
			box(self,Vector3(i*9,0.09,0),Vector3(3,0.02,0.18),Color("#e6cb8b"))
	for center in Drive.BUILDINGS:
		var kind := "house" if center.x<0.0 else "shop"
		if not Assets.mount(self,kind,center+Vector3.UP*1.5,Vector3(6,3,6)):
			box(self,center+Vector3.UP*1.5,Vector3(6,3,6),Color("#d8b99a"))
			box(self,center+Vector3.UP*3.1,Vector3(6.3,0.3,6.3),Color("#855e4b"))
	box(self,Drive.DEPOT+Vector3(0,0.12,0),Vector3(6,0.12,6),Color("#d6b74d"))
	for destination in Drive.DESTINATIONS:
		delivery_markers.append(box(self,destination+Vector3(0,0.12,0),Vector3(6,0.12,6),Color("#6bba76")))
	# Original procedural meshes; collision and damage are resolved by the host.
	for center in Drive.BARRIERS:
		var barrier := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = Drive.BARRIER_RADIUS
		cylinder.bottom_radius = Drive.BARRIER_RADIUS
		cylinder.height = 0.85
		barrier.mesh = cylinder
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#a85c32")
		barrier.material_override = material
		add_child(barrier)
		barrier.position = center+Vector3.UP*0.425
		box(self,center+Vector3.UP*0.9,Vector3(1.5,0.12,0.3),Color("#f4d77b"))
	for center in Drive.POTHOLES:
		var hole := MeshInstance3D.new()
		var disk := CylinderMesh.new()
		disk.top_radius = Drive.POTHOLE_RADIUS
		disk.bottom_radius = Drive.POTHOLE_RADIUS
		disk.height = 0.025
		hole.mesh = disk
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#34383b")
		hole.material_override = material
		add_child(hole)
		hole.position = center+Vector3.UP*0.09
	for team in [0,1]:
		var car := Node3D.new()
		add_child(car)
		car.position = Vector3(-4 if team == 0 else 4,0,3)
		var placeholder := Node3D.new()
		car.add_child(placeholder)
		placeholder_cars[team] = placeholder
		var paint := Color("#3c91b1") if team == 0 else Color("#dc9b42")
		box(placeholder,Vector3(0,0.65,0),Vector3(1.8,0.5,3.7),paint)
		box(placeholder,Vector3(0,1.0,-1.2),Vector3(1.7,0.3,1.1),paint)
		box(placeholder,Vector3(0,1.95,0.2),Vector3(1.8,0.08,1.3),paint)
		for x in [-0.8,0.8]:
			for z in [-0.55,0.75]:
				box(placeholder,Vector3(x,1.3,z),Vector3(0.12,0.7,0.12),paint)
		for x in [-0.96,0.96]:
			for z in [-1.15,1.15]:
				var wheel := MeshInstance3D.new()
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.43
				cylinder.bottom_radius = 0.43
				cylinder.height = 0.25
				wheel.mesh = cylinder
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("#292c30")
				wheel.material_override = mat
				placeholder.add_child(wheel)
				wheel.position = Vector3(x,0.43,z)
				wheel.rotation.z = PI/2
		cargo_meshes[team] = box(car,Vector3(0,1.0,1.25),Vector3(1.2,0.7,0.8),Color("#b68a54"))
		cargo_meshes[team].hide()
		patch_meshes[team] = box(placeholder,Vector3(0,0.64,-1.96),Vector3(0.65,0.13,0.28),Color("#d5bd77"))
		patch_meshes[team].hide()
		attached_bumpers[team] = box(placeholder,Vector3(0,0.45,-1.95),Vector3(1.85,0.25,0.25),Color("#41464c"))
		var loose := box(self,Vector3.ZERO,Vector3(1.85,0.25,0.25),Color("#41464c"))
		loose.hide()
		loose_bumpers[team] = loose
		var imported := Node3D.new()
		car.add_child(imported)
		if Assets.mount(imported,"vehicle",Vector3(0,0.85,0),Vector3(1.9,1.7,3.8)):
			imported_cars[team] = imported
		imported.hide()
		cars[team] = car
	camera = Camera3D.new()
	camera.fov = 85
	add_child(camera)
	canvas = CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(20,20)
	hud.add_theme_font_size_override("font_size",18)
	hud.add_theme_constant_override("outline_size",6)
	canvas.add_child(hud)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	canvas.visible = false
	hide()
	session.cars_changed.connect(apply_snapshot)
	apply_snapshot(session.latest_cars)
	session.avatars_changed.connect(apply_avatars)
	apply_avatars(session.latest_avatars)

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	return node

func apply_snapshot(value: Dictionary) -> void:
	targets = value.duplicate(true)

func apply_avatars(value: Dictionary) -> void:
	avatar_targets = value.duplicate(true)

func render_avatars(delta: float, local_id: int) -> void:
	for peer in avatar_nodes.keys():
		if not avatar_targets.has(peer):
			avatar_nodes[peer].queue_free()
			avatar_nodes.erase(peer)
	for peer in avatar_targets:
		var target: Dictionary = avatar_targets[peer]
		if not avatar_nodes.has(peer):
			var body := Node3D.new()
			add_child(body)
			var color := Color("#3c91b1") if target.team==0 else Color("#dc9b42")
			var mesh := MeshInstance3D.new()
			var capsule := CapsuleMesh.new()
			capsule.radius = 0.31
			capsule.height = 1.25
			mesh.mesh = capsule
			var mat := StandardMaterial3D.new()
			mat.albedo_color = color
			mesh.material_override = mat
			body.add_child(mesh)
			mesh.position.y = 0.72
			box(body,Vector3(0,1.52,0),Vector3(0.43,0.42,0.42),Color("#d9ae82"))
			body.position = target.position
			avatar_nodes[peer] = body
		var avatar: Node3D = avatar_nodes[peer]
		var target_pos: Vector3 = target.position
		avatar.position = avatar.position.lerp(target_pos,1.0-exp(-delta*18.0))
		avatar.rotation.y = lerp_angle(avatar.rotation.y,float(target.yaw),1.0-exp(-delta*18.0))
		avatar.visible = peer != local_id and target.seat < 0

func _unhandled_input(event: InputEvent) -> void:
	if not active or automated:
		return
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		look_yaw -= event.relative.x*0.0025
		look_pitch = clampf(look_pitch-event.relative.y*0.0025,-1.05,1.05)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var id := session.multiplayer.get_unique_id()
	var a: Dictionary = avatar_targets.get(id,{})
	if a.is_empty():
		return
	if event.keycode==KEY_V:
		chase = not chase
	elif event.keycode==KEY_G and a.seat<0:
		session.delivery_local()
	elif event.keycode==KEY_R and a.seat<0:
		session.repair_local(true)
	elif event.keycode==KEY_F and a.seat<0:
		session.repair_local(false)
	elif event.keycode==KEY_E:
		session.seat_local(a.team,-1 if a.seat>=0 else 0)
	elif event.keycode>=KEY_1 and event.keycode<=KEY_4 and a.seat<0:
		session.seat_local(a.team,event.keycode-KEY_1)

func set_active(value: bool) -> void:
	active = value
	visible = value
	canvas.visible = value
	camera.current = value
	send_elapsed = 0.0
	previous_seat = -2
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE
	if not value and session.multiplayer.has_multiplayer_peer():
		session.drive_local(0.0,0.0)
		session.walk_local(0.0,0.0,look_yaw,false)

func _process(delta: float) -> void:
	if not active or not session.multiplayer.has_multiplayer_peer():
		return
	var id := session.multiplayer.get_unique_id()
	var player: Dictionary = session.latest.get("players",{}).get(id,{})
	if player.is_empty():
		return
	var team: int = player.team
	var a: Dictionary = avatar_targets.get(id,{})
	if a.is_empty():
		return
	var seat: int = a.seat
	var is_driver: bool = seat==0 and session.latest.get("drivers",{}).get(team,0)==id
	if seat!=previous_seat:
		look_yaw = 0.0 if seat>=0 else float(a.yaw)
		look_pitch = 0.0
		previous_seat = seat
	render_avatars(delta,id)
	for key in cars:
		if not targets.has(key):
			continue
		var car: Node3D = cars[key]
		var target: Dictionary = targets[key]
		var pos: Vector3 = target.position
		car.position = car.position.lerp(pos,1.0-exp(-delta*16.0))
		car.rotation.y = lerp_angle(car.rotation.y,float(target.yaw),1.0-exp(-delta*16.0))
	send_elapsed += delta
	if send_elapsed >= 0.05:
		send_elapsed = 0.0
		if is_driver and not automated:
			var throttle := float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
			var steer := float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
			session.drive_local(throttle,steer)
		elif seat<0 and not automated:
			var x := float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
			var z := float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
			session.walk_local(x,z,look_yaw,Input.is_physical_key_pressed(KEY_SHIFT))
	for key in cars:
		var condition: Dictionary = targets.get(key,{})
		cargo_meshes[key].visible = condition.get("order",{}).get("loaded",false)
		var attached: bool = condition.get("bumper_attached",true)
		var patched: bool = condition.get("patch_ttl",0.0)>0.0
		patch_meshes[key].visible = patched
		attached_bumpers[key].visible = attached
		loose_bumpers[key].visible = not attached
		loose_bumpers[key].position = condition.get("bumper_position",Vector3.ZERO)
		if not imported_cars.has(key):
			continue
		var use_proxy: bool = attached and not patched and (key != team or seat<0 or chase)
		imported_cars[key].visible = use_proxy
		placeholder_cars[key].visible = not use_proxy
	var own: Node3D = cars[team]
	if seat<0:
		var local_avatar: Node3D = avatar_nodes[id]
		camera.global_position = local_avatar.global_position+Vector3(0,1.64,0)
		camera.rotation = Vector3(look_pitch,look_yaw,0)
	elif chase:
		camera.global_position = own.to_global(Vector3(0,3.4,6.5))
		camera.look_at(own.to_global(Vector3(0,0.9,-1)),Vector3.UP)
	else:
		var offset: Vector3 = Vector3(-0.42 if seat%2==0 else 0.42,1.55,-0.28 if seat<2 else 0.55)
		camera.global_position = own.to_global(offset)
		camera.rotation = Vector3(look_pitch,own.rotation.y+look_yaw,0)
	if seat>=0:
		var jolt: float = targets.get(team,{}).get("road_jolt",0.0)
		camera.position.y += sin(jolt*35.0)*jolt*0.25
	var speed: float = targets.get(team,{}).get("speed",0.0)
	var mode := "ON FOOT" if seat<0 else ("DRIVER" if is_driver else "PASSENGER "+str(seat))
	var impacts: int = targets.get(team,{}).get("impacts",0)
	hud.text = "SQUAD %d | %d km/h | %s | Impacts: %d | Damage: %d%%\nWASD move/drive · Shift run · Mouse look\nE enter/exit · 1-4 seats · V view · Esc lobby" % [team+1,int(absf(speed)*3.6),mode,impacts,int(targets.get(team,{}).get("damage",0.0))]

	hud.text += "\nR recover bumper · F apply patch | Supplies: %d | Patch: %.1fs" % [int(targets.get(team,{}).get("repair_supplies",3)),float(targets.get(team,{}).get("patch_ttl",0.0))]

	var order: Dictionary = targets.get(team,{}).get("order",{})
	var loaded: bool = order.get("loaded",false)
	var destination: Vector3 = Drive.DESTINATIONS[int(order.get("destination",0))] if loaded else Drive.DEPOT
	var rival: Dictionary = targets.get(1-team,{}).get("order",{})
	hud.text += "\nG load/deliver on foot | %s (%.0f, %.0f) | %.0fs | Score %d : %d" % ["DELIVER" if loaded else "DEPOT",destination.x,destination.z,float(order.get("remaining",0.0)),int(order.get("score",0)),int(rival.get("score",0))]
	hud.text += "\nPothole hits: %d" % int(targets.get(team,{}).get("pothole_hits",0))
	for i in range(delivery_markers.size()):
		delivery_markers[i].visible = loaded and i==int(order.get("destination",0))
