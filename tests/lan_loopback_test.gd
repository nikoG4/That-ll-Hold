extends SceneTree
const Transport = preload("res://src/net/lan_session.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run_test")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await create_timer(0.025).timeout
	return false

func run_test() -> void:
	var host_root := Node.new()
	host_root.name = "HostRoot"
	root.add_child(host_root)
	var client_root := Node.new()
	client_root.name = "ClientRoot"
	root.add_child(client_root)
	set_multiplayer(MultiplayerAPI.create_default_interface(), host_root.get_path())
	set_multiplayer(MultiplayerAPI.create_default_interface(), client_root.get_path())
	var host: Transport = Transport.new()
	var client: Transport = Transport.new()
	host.name = "Session"
	client.name = "Session"
	host_root.add_child(host)
	client_root.add_child(client)
	var port := 24560
	var result := host.host(port)
	while result != OK and port < 24570:
		port += 1
		result = host.host(port)
	check(result == OK, "host bind")
	if result != OK:
		quit(1)
		return
	check(client.join_host("127.0.0.1", port) == OK, "client start")
	var joined: bool = await wait_for(func(): return client.latest.get("players", {}).size() == 2)
	check(joined, "client receives two-player snapshot")
	if joined:
		var id := client.multiplayer.get_unique_id()
		check(client.latest.players[id].team == 1, "client team")
		client.ready_local(true)
		check(await wait_for(func(): return host.state.players[id].ready), "ready reaches host")
		client.driver_local(0, true)
		client.driver_local(1, true)
		check(await wait_for(func(): return client.latest.drivers[1] == id), "own driver claim replicated")
		check(host.state.drivers[0] == 0, "foreign driver rejected")
		var epoch: int = client.latest.driver_epochs[1]
		client.request_drive.rpc_id(1,1.0,0.0,epoch-1,999)
		await create_timer(0.15).timeout
		check(not host.drive.intents.has(1), "obsolete epoch RPC cannot start car")
		client.drive_local(0.0,0.0)
		check(await wait_for(func(): return host.drive.intents.has(1)), "current epoch RPC accepted")
		client.request_drive.rpc_id(1,1.0,0.0,epoch,client.local_drive_sequence)
		await create_timer(0.08).timeout
		check(float(host.drive.intents.get(1,{}).get("throttle",-1.0))==0.0, "duplicate RPC cannot replace throttle")
		host.driver_local(0, true)
		check(await wait_for(func(): return client.latest.drivers[0] == 1), "host driver replicated")
		var deadline := Time.get_ticks_msec()+3000
		while Time.get_ticks_msec() < deadline:
			host.drive_local(1.0,0.0)
			client.drive_local(1.0,0.0)
			await create_timer(0.05).timeout
			if client.latest_cars.size() == 2 and client.latest_cars[0].position.z < 2.0 and client.latest_cars[1].position.z < 2.0:
				break
		check(client.latest_cars.size() == 2, "both car snapshots received")
		if client.latest_cars.size() == 2:
			check(client.latest_cars[0].position.z < 2.0, "host drives car zero")
			check(client.latest_cars[1].position.z < 2.0, "client drives car one")
		# Inject a deterministic host-side impact, then verify actual ENet replication.
		host.drive.apply_damage(host.drive.cars[1],12.0,Vector3.RIGHT)
		check(await wait_for(func(): return not client.latest_cars.get(1,{}).get("bumper_attached",true)), "detached bumper replicated over ENet")
		check(float(client.latest_cars.get(1,{}).get("damage",0.0))>=36.0,"host damage replicated")
		client.stop()
		check(await wait_for(func(): return not host.state.players.has(id)), "disconnect observed")
		check(host.state.drivers[1] == 0, "disconnect frees seat")
	host.stop()
	client.stop()
	host_root.queue_free()
	client_root.queue_free()
	await process_frame
	print("LAN loopback failures: ", failures)
	quit(0 if failures == 0 else 1)
