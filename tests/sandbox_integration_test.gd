extends SceneTree

var failures := 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", description)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.packed.assign(["wire", "soap", "gum"])
	scene.model.start(scene.packed)
	scene.spawn_kit()
	check(scene.supplies.size() == 9, "nine supplies")
	check(scene.cargo_slots.size() == 9, "nine occupied slots")
	var ids := {}
	var positions := {}
	for body in scene.supplies:
		ids[body.get_meta("supply_id")] = true
		positions[scene.cargo_position(scene.cargo_slots[body])] = true
		check(body.freeze, "stored body frozen")
	check(ids.size() == 9, "unique IDs")
	check(positions.size() == 9, "unique cargo positions")
	var supply: RigidBody3D = scene.supplies[0]
	scene.cargo_slots.erase(supply)
	scene.held = supply
	scene.player.global_position = scene.car.to_global(Vector3(0,0,2.5))
	scene.store_held()
	check(scene.held == null and scene.cargo_slots.size() == 9, "store held supply")
	scene.model.damage("wheel")
	scene.detach_part("wheel")
	check(scene.detached.has("wheel") and not scene.wheels[0].visible, "wheel detached")
	var part: RigidBody3D = scene.loose_parts["wheel"]
	scene.detach_part("wheel")
	check(scene.loose_parts["wheel"] == part, "no duplicate loose part")
	scene.player.global_position = Vector3(30,0,30)
	scene.reattach_part("wheel")
	check(scene.detached.has("wheel"), "remote recovery rejected")
	scene.player.global_position = scene.car.to_global(scene.modules["wheel"])
	scene.reattach_part("wheel")
	check(not scene.detached.has("wheel") and scene.wheels[0].visible, "nearby recovery")
	check(scene.model.active("wheel"), "recovery still requires repair")
	scene.model.damage("belt")
	scene.player.global_position = scene.car.to_global(Vector3(-0.55,0,-1.3))
	scene.hood_open = false
	check(scene.nearest_module() != "belt", "closed hood blocks belt")
	scene.hood_open = true
	check(scene.nearest_module() == "belt", "open hood exposes belt")
	scene.queue_free()
	await process_frame
	print("sandbox integration failures: ", failures)
	quit(0 if failures == 0 else 1)
