extends Node3D

const PrototypeAssets = preload("res://src/prototype_assets.gd")
const RepairModel = preload("res://src/repair_model.gd")
var model: RepairModel = RepairModel.new()
var packed: Array[String] = []
var started := false
var driving := false
var exterior_camera := false
var modular_visuals: Node3D
var car_proxy: Node3D
var collision_count := 0
var last_impact_speed := 0.0
var selected := 0
var grab_requested := false
var diagnostic_mode := false
var diagnostic_keys: Array = []
const Diagnostic = preload("res://src/diagnostics/runner.gd")
var player: CharacterBody3D
var car: CharacterBody3D
var camera: Camera3D
var hud: Label
var notice := "Elige tres objetos."
var speed := 0.0
var yaw := 0.0
var pitch := 0.0
var distance_since_fault := 0.0
var next_fault := 0
var modules: Dictionary = {}
var wheels: Array[MeshInstance3D] = []
var dirty_bumper: MeshInstance3D
var hood: Node3D
var hood_open := false
var doors: Array[Node3D] = []
var door_open := [false, false]
var patch_visuals: Dictionary = {}
var belt_mesh: MeshInstance3D
var radiator_mesh: MeshInstance3D
var timer := 0.0
var supplies: Array[RigidBody3D] = []
var held: RigidBody3D
var next_supply_id := 0
var cargo_slots: Dictionary = {}
var detached: Dictionary = {}
var loose_parts: Dictionary = {}
var cargo_requested := false
var detach_requested: Array[String] = []
var reattach_requested: Array[String] = []
const SUPPLY_COLORS = {"wire": "#9da5ad", "soap": "#e3a5bd", "gum": "#e76b86", "cardboard": "#b58a52", "sock": "#a9d1e4"}

func _ready() -> void:
	if OS.has_feature("full_diagnostic") and not "--diagnostic" in OS.get_cmdline_user_args():
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file","res://full_diagnostic.tscn")
		return
	if OS.has_feature("lan_diagnostic"):
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file","res://lan_diagnostic.tscn")
		return
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#96cbe3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e4e7eb")
	env.ambient_light_energy = 0.8
	world.environment = env
	add_child(world)
	static_box(Vector3(0,-0.5,0), Vector3(90,1,90), Color("#77916a"))
	static_box(Vector3(0,0.025,0), Vector3(12,0.05,84), Color("#727477"))
	for i in range(8):
		mesh_box(self,Vector3(0,0.056,-34+i*9),Vector3(0.3,0.012,2.4),Color("#e4cb83"))
	for i in range(4):
		static_box(Vector3(-12,1.5,-18+i*12), Vector3(6,3,6), Color("#c7ab86"), "house")
		static_box(Vector3(12,1.5,-18+i*12), Vector3(6,3,6), Color("#a5b6a8"), "shop")
	for x in [-44,44]:
		static_box(Vector3(x,1,0), Vector3(1,2,90), Color("#60735b"))
	for z in [-44,44]:
		static_box(Vector3(0,1,z), Vector3(90,2,1), Color("#60735b"))
	make_test_course()
	make_car()
	player = CharacterBody3D.new()
	add_child(player)
	player.position = Vector3(3,0.1,2)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.85
	player.add_child(collider)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 85.0
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(16,16)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	canvas.add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	update_camera()
	update_hud()
	diagnostic_mode = OS.has_feature("diagnostic") or "--diagnostic" in OS.get_cmdline_user_args()
	if diagnostic_mode:
		add_child(Diagnostic.new())

func game_key(code: int) -> bool:
	return code in diagnostic_keys if diagnostic_mode else Input.is_physical_key_pressed(code)

func mesh_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	parent.add_child(node)
	node.position = pos
	return node

func static_box(pos: Vector3, size: Vector3, color: Color, asset: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	if asset == "" or not PrototypeAssets.mount(body,asset,Vector3.ZERO,size):
		mesh_box(body, Vector3.ZERO, size, color)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	return body

func make_test_course() -> void:
	# Separate east-side track preserves the existing diagnostic route.
	for i in range(7):
		var road := Node3D.new()
		add_child(road)
		road.position = Vector3(29,0.025,-27+i*9)
		if not PrototypeAssets.mount(road,"road",Vector3.ZERO,Vector3(8,0.045,9)):
			mesh_box(road,Vector3.ZERO,Vector3(8,0.045,9),Color("#626871"))
	for i in range(4):
		static_box(Vector3(27.8 if i%2==0 else 30.2,0.36,18-i*4),Vector3(0.5,0.72,0.5),Color("#ef862d"),"cone")
	for z in [-6.0,-12.0]:
		var bump := static_box(Vector3(29,0.08,z),Vector3(4,0.12,0.9),Color("#d7ac46"))
		bump.rotation.x = 0.12
	static_box(Vector3(29,0.5,-24),Vector3(5,1,0.55),Color("#e0a243"),"barrier")
	var parked := Node3D.new()
	add_child(parked)
	parked.position = Vector3(35,0,12)
	if not PrototypeAssets.mount(parked,"vehicle",Vector3(0,0.9,0),Vector3(2,1.8,4)):
		mesh_box(parked,Vector3(0,0.9,0),Vector3(2,1.8,4),Color("#698d9c"))
	var parked_collision := static_box(Vector3(35,0.9,12),Vector3(2,1.8,4),Color.BLACK)
	(parked_collision.get_child(0) as MeshInstance3D).hide()

func make_car() -> void:
	car = CharacterBody3D.new()
	add_child(car)
	car.position = Vector3(0,0.12,3)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9,1.4,3.8)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.72
	car.add_child(col)
	mesh_box(car,Vector3(0,0.6,0),Vector3(1.8,0.55,3.7),Color("#99984e"))
	mesh_box(car,Vector3(0,1.03,0.1),Vector3(1.6,0.22,1.5),Color("#789f9f"))
	for side in [-1,1]:
		var door := Node3D.new()
		car.add_child(door)
		door.position = Vector3(side*0.83,1.18,-0.55)
		mesh_box(door,Vector3(0,0,0.65),Vector3(0.12,0.58,1.3),Color("#99984e"))
		doors.append(door)
	hood = Node3D.new()
	car.add_child(hood)
	hood.position = Vector3(0,1.14,-0.8)
	mesh_box(hood,Vector3(0,0,-0.53),Vector3(1.75,0.12,1.06),Color("#b1a063"))
	mesh_box(car,Vector3(0,1.72,0.1),Vector3(1.75,0.12,1.6),Color("#ad9b5e"))
	mesh_box(car,Vector3(0,0.95,1.2),Vector3(1.6,0.15,1.0),Color("#b1a063"))
	for side in [-1,1]:
		mesh_box(car,Vector3(side*0.78,1.18,1.25),Vector3(0.1,0.4,1.0),Color("#99984e"))
	dirty_bumper = mesh_box(car,Vector3(0,0.42,1.95),Vector3(1.85,0.19,0.23),Color("#77706a"))
	belt_mesh = mesh_box(car,Vector3(-0.55,0.99,-1.3),Vector3(0.3,0.2,0.35),Color("#39352f"))
	radiator_mesh = mesh_box(car,Vector3(0,0.85,-1.75),Vector3(1.0,0.5,0.17),Color("#7e8c8c"))
	for x in [-0.98,0.98]:
		for z in [-1.17,1.17]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.43
			cylinder.bottom_radius = 0.43
			cylinder.height = 0.25
			wheel.mesh = cylinder
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("#333638")
			wheel.material_override = material
			car.add_child(wheel)
			wheel.position = Vector3(x,0.43,z)
			wheel.rotation.z = PI/2
			wheels.append(wheel)
	modules = {"belt":Vector3(-0.55,1,-1.3),"radiator":Vector3(0,0.85,-1.8),"bumper":Vector3(0,0.42,1.95),"wheel":Vector3(-0.98,0.43,-1.17)}
	for module in modules:
		var point: Vector3 = modules[module]
		var patch := mesh_box(car,point+Vector3(0,0.12,0),Vector3(0.22,0.16,0.22),Color("#efc44e"))
		patch.visible = false
		patch_visuals[module] = patch
	# Complete imported model is only a provisional exterior. Keep the modular
	# geometry for interior and any active damage or part interaction.
	modular_visuals = Node3D.new()
	var visuals := car.get_children()
	car.add_child(modular_visuals)
	for node in visuals:
		if node is Node3D and not node is CollisionShape3D:
			node.reparent(modular_visuals,true)
	var proxy := Node3D.new()
	car.add_child(proxy)
	if PrototypeAssets.mount(proxy,"vehicle",Vector3(0,0.86,0),Vector3(1.9,1.72,3.8)):
		car_proxy = proxy
	else:
		proxy.queue_free()
	update_visual_mode()

func update_visual_mode() -> void:
	if not is_instance_valid(car_proxy):
		return
	var show_proxy := (not driving or exterior_camera) and not hood_open and not door_open.has(true) and model.faults.is_empty() and detached.is_empty()
	car_proxy.visible = show_proxy
	modular_visuals.visible = not show_proxy

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025,-1.1,1.1)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	if event.keycode == KEY_BACKSPACE:
		get_tree().reload_current_scene()
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_5:
		selected = event.keycode - KEY_1
		var item: String = model.ITEMS[selected]
		if not started:
			if item in packed:
				packed.erase(item)
			elif packed.size() < 3:
				packed.append(item)
		return
	if not started:
		if event.keycode == KEY_ENTER and packed.size() == 3:
			started = true
			model.start(packed)
			spawn_kit()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			notice = "Acercate al coche y pulsa E."
		return
	match event.keycode:
		KEY_E:
			toggle_drive()
		KEY_V:
			if driving:
				exterior_camera = not exterior_camera
		KEY_H:
			if not driving and player.global_position.distance_to(car.to_global(Vector3(0,0,-1.8))) < 2.7:
				hood_open = not hood_open
		KEY_G:
			if not driving:
				for i in range(doors.size()):
					if player.global_position.distance_to(doors[i].global_position) < 2.0:
						door_open[i] = not door_open[i]
						break
		KEY_F:
			if driving:
				create_fault()
		KEY_Q:
			if not driving:
				grab_requested = true
		KEY_B:
			if not driving:
				for module in detached:
					var part: RigidBody3D = loose_parts[module]
					if player.global_position.distance_to(part.global_position) < 2.5 and player.global_position.distance_to(car.to_global(modules[module])) < 3.0:
						if not reattach_requested.has(module):
							reattach_requested.append(module)
						break
		KEY_C:
			if not driving:
				cargo_requested = true
		KEY_T:
			if not driving and is_instance_valid(held):
				release_supply(true)
		KEY_R:
			if not driving:
				var target := nearest_module()
				if target != "":
					if not is_instance_valid(held):
						notice = "Recoge un objeto fisico con Q."
					else:
						var item: String = held.get_meta("item")
						if detached.has(target):
							notice = "Recupera la pieza suelta primero (B)."
							return
						var before: int = model.inventory.get(item, 0)
						notice = model.repair(target, item)
						if int(model.inventory.get(item, 0)) < before:
							var consumed := held
							held = null
							supplies.erase(consumed)
							consumed.queue_free()
				else:
					notice = "Acercate al componente averiado."

func toggle_drive() -> void:
	if driving:
		var side := car.global_transform.basis.x * 2.0
		player.global_position = car.global_position + side + Vector3(0,0.2,0)
		player.velocity = Vector3.ZERO
		player.get_child(0).set_deferred("disabled", false)
		driving = false
		exterior_camera = false
		speed = 0.0
		yaw = car.rotation.y
	else:
		if player.global_position.distance_to(car.global_position) > 3.2:
			notice = "Acercate a la carcacha."
			return
		if is_instance_valid(held):
			notice = "Suelta el objeto antes de conducir."
			return
		player.get_child(0).set_deferred("disabled", true)
		driving = true
		yaw = 0.0
	pitch = 0.0

func create_fault() -> void:
	var module: String = model.MODULES[next_fault % model.MODULES.size()]
	next_fault += 1
	if model.active(module) and module in ["wheel","bumper"] and not detached.has(module) and not detach_requested.has(module):
		detach_requested.append(module)
	model.damage(module)
	notice = "Averia: %s!" % model.MODULE_NAMES[module]

func nearest_module() -> String:
	var best := ""
	var best_distance := 2.8
	for module in modules:
		if not model.active(module):
			continue
		if module in ["belt","radiator"] and not hood_open:
			continue
		var point: Vector3 = car.to_global(modules[module])
		var distance := point.distance_to(player.global_position + Vector3(0,0.8,0))
		if distance < best_distance:
			best_distance = distance
			best = module
	return best

func _physics_process(delta: float) -> void:
	if started:
		for module in detach_requested:
			detach_part(module)
		detach_requested.clear()
		for module in reattach_requested:
			reattach_part(module)
		reattach_requested.clear()
		if cargo_requested:
			cargo_requested = false
			if not driving:
				store_held()
		if grab_requested:
			grab_requested = false
			if not driving:
				toggle_grab()
		model.tick(delta)
		if driving:
			var throttle := float(game_key(KEY_W)) - float(game_key(KEY_S))
			var steering := float(game_key(KEY_A)) - float(game_key(KEY_D))
			var target: float = throttle * 13.0 * model.speed_factor()
			if throttle < 0:
				target *= 0.45
			speed = move_toward(speed,target,delta*7.0)
			if game_key(KEY_SPACE):
				speed = move_toward(speed,0.0,delta*24.0)
			car.rotation.y += steering * delta * 1.6 * clampf(absf(speed)/3.0,0,1) * signf(speed)
			if model.active("wheel"):
				car.rotation.y += sin(timer*6.0)*delta*0.15
			var forward := -car.global_transform.basis.z
			car.velocity = forward*speed + Vector3(0,car.velocity.y-18.0*delta,0)
			car.move_and_slide()
			if car.is_on_wall() and absf(speed) > 3.0:
				collision_count += 1
				last_impact_speed = absf(speed)
				create_fault()
				speed *= 0.2
			distance_since_fault += absf(speed)*delta
			if distance_since_fault >= 100.0:
				distance_since_fault = 0.0
				create_fault()
		else:
			var x := float(game_key(KEY_D)) - float(game_key(KEY_A))
			var z := float(game_key(KEY_S)) - float(game_key(KEY_W))
			var direction := Vector3(x,0,z).normalized().rotated(Vector3.UP,yaw)
			player.velocity.x = direction.x*5.0
			player.velocity.z = direction.z*5.0
			player.velocity.y -= 18.0*delta
			player.move_and_slide()
			car.velocity = Vector3(0,car.velocity.y-18.0*delta,0)
			car.move_and_slide()
	timer += delta
	hood.rotation.x = move_toward(hood.rotation.x,1.15 if hood_open else 0.0,delta*3.0)
	for i in range(doors.size()):
		doors[i].rotation.y = move_toward(doors[i].rotation.y, (1.1 if i == 0 else -1.1) if door_open[i] else 0.0,delta*3.0)
	for module in patch_visuals:
		patch_visuals[module].visible = model.patches.has(module)
	dirty_bumper.rotation.z = sin(timer*8.0)*0.2 if model.active("bumper") else 0.0
	wheels[0].rotation.x = sin(timer*12.0)*0.15 if model.active("wheel") else 0.0
	belt_mesh.visible = not model.active("belt") or int(timer*6.0)%2 == 0
	radiator_mesh.rotation.x = 0.25 if model.active("radiator") else 0.0
	update_visual_mode()
	update_camera()
	for body in cargo_slots:
		if is_instance_valid(body):
			body.global_transform = car.global_transform * Transform3D(Basis.IDENTITY, cargo_position(cargo_slots[body]))
	if is_instance_valid(held):
		held.global_position = camera.to_global(Vector3(0.35,-0.25,-0.85))
		held.global_rotation = camera.global_rotation
	update_hud()

func spawn_kit() -> void:
	for item in packed:
		for i in range(3):
			var body := RigidBody3D.new()
			body.name = "Supply_%d" % next_supply_id
			body.set_meta("supply_id", next_supply_id)
			body.set_meta("item", item)
			next_supply_id += 1
			body.mass = 0.3
			body.collision_layer = 2
			body.collision_mask = 3
			add_child(body)
			body.global_position = car.to_global(Vector3(2.2+float(i)*0.4,0.5,1.2+float(packed.find(item))*0.45))
			var size := Vector3(0.24,0.14,0.32)
			if item == "wire":
				size = Vector3(0.32,0.12,0.32)
			elif item == "cardboard":
				size = Vector3(0.38,0.05,0.30)
			mesh_box(body,Vector3.ZERO,size,Color(SUPPLY_COLORS[item]))
			var shape := BoxShape3D.new()
			shape.size = size
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			supplies.append(body)
			park_supply(body, supplies.size()-1)

func aimed_supply() -> RigidBody3D:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * 2.7
	var query := PhysicsRayQueryParameters3D.create(from,to,3,[player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var body = hit.get("collider")
	if body is RigidBody3D and body in supplies:
		return body
	return null

func toggle_grab() -> void:
	if is_instance_valid(held):
		release_supply(false)
		return
	var body := aimed_supply()
	if body == null and near_cargo():
		for candidate in cargo_slots:
			body = candidate
			break
	if body == null:
		notice = "Apunta a un suministro cercano."
		return
	cargo_slots.erase(body)
	held = body
	held.freeze = true
	held.collision_layer = 0
	held.collision_mask = 0
	notice = "En mano: " + model.NAMES[held.get_meta("item")]

func release_supply(throw_it: bool) -> void:
	var body := held
	held = null
	body.global_position = camera.to_global(Vector3(0,-0.2,-1.1))
	body.freeze = false
	body.collision_layer = 2
	body.collision_mask = 3
	body.linear_velocity = -camera.global_transform.basis.z * (7.0 if throw_it else 0.8)
	body.angular_velocity = Vector3.ZERO

func cargo_position(slot: int) -> Vector3:
	return Vector3(-0.48 + float(slot % 3)*0.48, 1.14 + floorf(float(slot) / 6.0)*0.19, 0.91 + floorf(float(slot % 6) / 3.0)*0.36)

func near_cargo() -> bool:
	return player.global_position.distance_to(car.to_global(Vector3(0,0,1.9))) < 2.7

func park_supply(body: RigidBody3D, slot: int) -> void:
	cargo_slots[body] = slot
	body.freeze = true
	body.collision_layer = 2
	body.collision_mask = 0
	body.global_transform = car.global_transform * Transform3D(Basis.IDENTITY, cargo_position(slot))

func store_held() -> void:
	if not near_cargo() or not is_instance_valid(held):
		notice = "Lleva un objeto a la caja trasera."
		return
	for slot in range(9):
		if slot not in cargo_slots.values():
			var body := held
			held = null
			park_supply(body, slot)
			notice = "Guardado en la caja."
			return
	notice = "Caja llena."

func detach_part(module: String) -> void:
	if detached.has(module) or module not in ["wheel", "bumper"]:
		return
	var source: MeshInstance3D = wheels[0] if module == "wheel" else dirty_bumper
	var part := RigidBody3D.new()
	part.name = "Loose_" + module
	part.mass = 2.0
	part.collision_layer = 4
	part.collision_mask = 1
	add_child(part)
	part.global_transform = source.global_transform
	var visual := MeshInstance3D.new()
	visual.mesh = source.mesh
	visual.material_override = source.material_override
	part.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.86,0.25,0.86) if module == "wheel" else Vector3(1.85,0.19,0.23)
	var col := CollisionShape3D.new()
	col.shape = shape
	part.add_child(col)
	part.add_collision_exception_with(car)
	part.linear_velocity = car.velocity + car.global_transform.basis.x * -1.5
	source.visible = false
	detached[module] = true
	loose_parts[module] = part
	notice = "Se cayo una pieza! Recuperala con B."

func reattach_part(module: String) -> void:
	if not detached.has(module):
		return
	var part: RigidBody3D = loose_parts[module]
	if player.global_position.distance_to(part.global_position) >= 2.5 or player.global_position.distance_to(car.to_global(modules[module])) >= 3.0:
		return
	part.queue_free()
	loose_parts.erase(module)
	detached.erase(module)
	var source: MeshInstance3D = wheels[0] if module == "wheel" else dirty_bumper
	source.visible = true
	notice = "Pieza recuperada. Todavia necesita un remiendo."

func update_camera() -> void:
	if driving and exterior_camera:
		camera.global_position = car.to_global(Vector3(0,3.2,6.5))
		camera.look_at(car.to_global(Vector3(0,0.9,-0.7)),Vector3.UP)
	elif driving:
		camera.global_position = car.to_global(Vector3(0.0,1.55,-0.2))
		camera.rotation = Vector3(pitch,car.rotation.y+yaw,0)
	else:
		camera.global_position = player.global_position + Vector3(0,1.6,0)
		camera.rotation = Vector3(pitch,yaw,0)

func update_hud() -> void:
	var lines: Array[String] = ["THAT'LL HOLD!  |  Garage M0"]
	if not started:
		lines.append("Elige 3 objetos con 1-5; Enter para comenzar.")
		for i in range(model.ITEMS.size()):
			var item: String = model.ITEMS[i]
			lines.append("%d. %s %s" % [i+1,model.NAMES[item],"[OK]" if item in packed else ""])
	else:
		lines.append("WASD / raton | E entrar/salir | V vista | H capo | G puertas | Q agarrar/soltar | C guardar | B recuperar pieza | T lanzar | R reparar | F averia (conduciendo) | Espacio frenar")
		lines.append("Velocidad: %d km/h" % int(absf(speed)*3.6))
		lines.append("En mano: "+ (model.NAMES[held.get_meta("item")] if is_instance_valid(held) else "Nada"))
		for i in range(model.ITEMS.size()):
			var item: String = model.ITEMS[i]
			lines.append("%s%d %s x%d" % ["> " if i == selected else "  ",i+1,model.NAMES[item],model.inventory.get(item,0)])
		for module in model.MODULES:
			if model.active(module):
				lines.append(("PERDIDO: " if detached.has(module) else "ROTO: ")+model.MODULE_NAMES[module])
			elif model.patches.has(module):
				lines.append("REMENDADO: %s (%ds)" % [model.MODULE_NAMES[module],int(ceil(model.patches[module]))])
		var target := nearest_module() if not driving else ""
		if target != "":
			lines.append("R: intentar reparar "+model.MODULE_NAMES[target])
	lines.append(notice)
	lines.append("Esc: cursor | Backspace: reiniciar")
	hud.text = "\n".join(lines)
