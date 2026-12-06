extends Node
## Diagnostic-only UDP relay. Two loopback sockets; no privileged network changes.
var downstream := PacketPeerUDP.new()
var upstream := PacketPeerUDP.new()
var client_port := 0
var delay_ms := 0
var drop_every := 0
var incoming := [0,0]
var dropped := [0,0]
var forwarded := [0,0]
var impaired_received := [0,0]
var send_errors := 0
var profiles: Dictionary = {}
var queue: Array[Dictionary] = []
var running := false

func start(server_port: int) -> int:
	if downstream.bind(0,"127.0.0.1") != OK:
		return -1
	if upstream.bind(0,"127.0.0.1") != OK:
		downstream.close()
		return -1
	if upstream.set_dest_address("127.0.0.1",server_port)!=OK:
		downstream.close()
		upstream.close()
		return -1
	running = true
	return downstream.get_local_port()

func configure(one_way_ms: int, every_nth_packet: int) -> void:
	delay_ms = clampi(one_way_ms,0,250)
	drop_every = maxi(every_nth_packet,0)

func receive_from(socket: PacketPeerUDP, direction: int) -> void:
	for i in range(mini(socket.get_available_packet_count(),256)):
		var data := socket.get_packet()
		if socket.get_packet_error()!=OK:
			continue
		if direction==0:
			var source_port := socket.get_packet_port()
			if client_port==0:
				client_port = source_port
				if downstream.set_dest_address("127.0.0.1",client_port)!=OK:
					send_errors+=1
					continue
			elif source_port!=client_port:
				continue
		elif client_port==0:
			continue
		incoming[direction]+=1
		if drop_every>0:
			impaired_received[direction]+=1
			if impaired_received[direction]%drop_every==0:
				dropped[direction]+=1
				continue
		var now := Time.get_ticks_msec()
		queue.append({"due":now+delay_ms,"received_at":now,"delay":delay_ms,"direction":direction,"bytes":data})

func _process(_delta: float) -> void:
	if not running:
		return
	receive_from(downstream,0)
	receive_from(upstream,1)
	var now := Time.get_ticks_msec()
	var pending: Array[Dictionary] = []
	for packet in queue:
		if int(packet.due)>now:
			pending.append(packet)
			continue
		var direction: int = packet.direction
		var target: PacketPeerUDP = upstream if direction==0 else downstream
		if target.put_packet(packet.bytes)==OK:
			forwarded[direction]+=1
			if int(packet.delay)>0:
				var key := str(packet.delay)
				var profile: Dictionary = profiles.get(key,{"count":0,"min_ms":999999,"max_ms":0,"sum_ms":0})
				var actual := now-int(packet.received_at)
				profile.count+=1
				profile.min_ms=mini(int(profile.min_ms),actual)
				profile.max_ms=maxi(int(profile.max_ms),actual)
				profile.sum_ms+=actual
				profiles[key]=profile
		else:
			send_errors+=1
	queue = pending

func stats() -> Dictionary:
	return {"received":incoming.duplicate(),"impaired_received":impaired_received.duplicate(),"dropped":dropped.duplicate(),"forwarded":forwarded.duplicate(),"send_errors":send_errors,"queued":queue.size(),"delay_profiles":profiles.duplicate(true)}

func _exit_tree() -> void:
	running = false
	downstream.close()
	upstream.close()
	queue.clear()
