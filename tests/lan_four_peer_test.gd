extends SceneTree
const Transport = preload("res://src/net/lan_session.gd")
var roots: Array[Node] = []
var peers: Array[Transport] = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: "+label)

func wait_for(predicate: Callable, seconds: float=5.0) -> bool:
	var end := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if predicate.call():
			return true
		await create_timer(0.03).timeout
	return false

func make_peer(index: int) -> Transport:
	var node := Node.new()
	node.name = "Peer%d" % index
	root.add_child(node)
	roots.append(node)
	set_multiplayer(MultiplayerAPI.create_default_interface(),node.get_path())
	var transport := Transport.new()
	transport.name = "Session"
	node.add_child(transport)
	peers.append(transport)
	return transport

func run() -> void:
	var host := make_peer(0)
	var port := 24600
	var err := host.host(port,"127.0.0.1")
	while err!=OK and port<24609:
		port += 1
		err = host.host(port,"127.0.0.1")
	check(err==OK,"four peer host binds")
	if err!=OK:
		await finish()
		return
	for i in range(1,4):
		var client := make_peer(i)
		check(client.join_host("127.0.0.1",port)==OK,"client connects")
		var expected := i+1
		var joined: bool = await wait_for(func(): return client.latest_avatars.size()==expected)
		check(joined,"avatar roster replicated")
		if not joined:
			await finish()
			return
	var ids: Array[int] = []
	for p in peers:
		ids.append(p.multiplayer.get_unique_id())
	# Ordered joins produce squads [0,1,0,1].
	peers[0].seat_local(0,0)
	peers[1].seat_local(1,0)
	peers[2].seat_local(0,1)
	peers[3].seat_local(1,1)
	var seated: bool = await wait_for(func(): return host.latest_avatars.get(ids[0],{}).get("seat",-1)==0 and host.latest_avatars.get(ids[1],{}).get("seat",-1)==0 and host.latest_avatars.get(ids[2],{}).get("seat",-1)==1 and host.latest_avatars.get(ids[3],{}).get("seat",-1)==1)
	check(seated,"two squads each have driver and passenger")
	if seated:
		var start: Vector3 = host.latest_avatars[ids[2]].position
		var deadline := Time.get_ticks_msec()+1200
		while Time.get_ticks_msec()<deadline:
			peers[0].drive_local(1.0,0.0)
			peers[1].drive_local(0.5,0.0)
			await create_timer(0.05).timeout
		check(host.latest_avatars[ids[2]].position.distance_to(start)>2.0,"passenger follows host car")
		check(peers[3].latest_avatars.get(ids[2],{}).get("seat",-1)==1,"other squad sees occupied seat")
		peers[2].seat_local(0,-1)
		check(await wait_for(func(): return host.latest_avatars[ids[2]].seat==-1),"passenger exits via RPC")
		var abandoned: Vector3 = host.latest_avatars[ids[2]].position
		var car_start: Vector3 = host.latest_cars[0].position
		deadline = Time.get_ticks_msec()+1300
		while Time.get_ticks_msec()<deadline:
			peers[0].drive_local(1.0,0.0)
			await create_timer(0.05).timeout
		check(host.latest_avatars[ids[2]].position.distance_to(abandoned)<0.1,"exited teammate stays behind")
		check(host.latest_cars[0].position.distance_to(car_start)>3.0,"driver continues alone")
		peers[2].seat_local(0,1)
		await create_timer(0.2).timeout
		check(host.latest_avatars[ids[2]].seat==-1,"cannot remotely reboard moving car")
		peers[3].stop()
		check(await wait_for(func(): return not host.latest_avatars.has(ids[3])),"passenger disconnect cleans up avatar")
	await finish()

func finish() -> void:
	for p in peers:
		p.stop()
	for node in roots:
		node.queue_free()
	await process_frame
	print("four-peer LAN failures: ",failures)
	quit(0 if failures==0 else 1)
