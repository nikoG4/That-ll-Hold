extends Node3D
## Read-only car visuals. Only the host DriveState advances gameplay.
const Assets = preload("res://src/prototype_assets.gd")
const Transport = preload("res://src/net/lan_session.gd")
var session: Transport
var cars: Dictionary = {}
var targets: Dictionary = {}
var imported_cars: Dictionary = {}
var placeholder_cars: Dictionary = {}
var camera: Camera3D
var hud: Label
var canvas: CanvasLayer
var active := false
var automated := false
var send_elapsed := 0.0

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
	for i in range(3):
		Assets.mount(self,"house",Vector3(-14,1.5,-18+i*14),Vector3(6,3,6))
		Assets.mount(self,"shop",Vector3(14,1.5,-18+i*14),Vector3(6,3,6))
	# No solid obstacles yet: the host currently enforces only map bounds.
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
		box(placeholder,Vector3(0,1.65,0.1),Vector3(1.8,0.12,1.45),paint)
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
	hud.add_theme_font_size_override("font_size",22)
	hud.add_theme_constant_override("outline_size",6)
	canvas.add_child(hud)
	canvas.visible = false
	hide()
	session.cars_changed.connect(apply_snapshot)
	apply_snapshot(session.latest_cars)

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	node.material_override = mat
	parent.add_child(node)
	node.position = pos

func apply_snapshot(value: Dictionary) -> void:
	targets = value.duplicate(true)

func set_active(value: bool) -> void:
	active = value
	visible = value
	canvas.visible = value
	camera.current = value
	send_elapsed = 0.0
	if not value and session.multiplayer.has_multiplayer_peer():
		session.drive_local(0.0,0.0)

func _process(delta: float) -> void:
	if not active or not session.multiplayer.has_multiplayer_peer():
		return
	var id := session.multiplayer.get_unique_id()
	var player: Dictionary = session.latest.get("players",{}).get(id,{})
	if player.is_empty():
		return
	var team: int = player.team
	var is_driver: bool = session.latest.get("drivers",{}).get(team,0) == id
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
	for key in imported_cars:
		# Keep the local open cabin visible; use complete models for remote cars.
		imported_cars[key].visible = key != team
		placeholder_cars[key].visible = key == team
	var own: Node3D = cars[team]
	camera.global_position = own.to_global(Vector3(0.0,1.48,-0.2))
	camera.rotation = Vector3(0,own.rotation.y,0)
	var speed: float = targets.get(team,{}).get("speed",0.0)
	hud.text = "SQUAD %d | %d km/h | %s\nWASD drive | Esc lobby\nLAN driving test - no collisions or repairs yet" % [team+1,int(absf(speed)*3.6),"DRIVER" if is_driver else "PASSENGER"]
