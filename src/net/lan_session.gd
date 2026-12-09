extends Node
## Host-authoritative ENet transport. No peer-to-peer message relay.
signal snapshot_changed(snapshot: Dictionary)
signal connection_failed
const State = preload("res://src/net/session_state.gd")
var state = State.new()
var latest: Dictionary = {}
const Drive = preload("res://src/net/drive_state.gd")
var drive: Drive = Drive.new()
const Avatars = preload("res://src/net/avatar_state.gd")
var avatars: Avatars = Avatars.new()
var latest_avatars: Dictionary = {}
signal avatars_changed(value: Dictionary)
var latest_cars: Dictionary = {}
var broadcast_elapsed := 0.0
var local_drive_sequence := 0
var diagnostics_quiesced := false
signal cars_changed(cars: Dictionary)

func _ready() -> void:
	# All gameplay traffic is client-to-host or host-to-client. Avoid redundant
	# SceneMultiplayer peer announcements during simultaneous disconnections.
	if multiplayer is SceneMultiplayer:
		(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_peer_joined)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_failed)

func host(port: int = 24560, bind_ip: String = "*") -> Error:
	stop()
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	var result := peer.create_server(port, 7)
	if result != OK:
		return result
	multiplayer.multiplayer_peer = peer
	state.join(1)
	avatars.join(1,0,drive.cars)
	_publish()
	return OK

func join_host(address: String, port: int = 24560) -> Error:
	stop()
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, port)
	if result != OK:
		return result
	multiplayer.multiplayer_peer = peer
	return OK

func stop() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	state = State.new()
	drive = Drive.new()
	avatars = Avatars.new()
	latest_avatars = {}
	latest_cars = {}
	broadcast_elapsed = 0.0
	local_drive_sequence = 0
	diagnostics_quiesced = false
	latest = {}

func _connected() -> void:
	request_snapshot.rpc_id(1)

func _failed() -> void:
	stop()
	connection_failed.emit()

func _peer_joined(peer: int) -> void:
	if multiplayer.is_server() and state.join(peer):
		avatars.join(peer,state.players[peer].team,drive.cars)
		_publish()

func _peer_left(peer: int) -> void:
	if multiplayer.is_server():
		state.leave(peer)
		avatars.leave(peer)
		_publish()

func _publish() -> void:
	# Release/disconnect must clear input immediately, even if the same peer
	# reclaims a seat before the next physics tick.
	for team in drive.intents.keys():
		if state.drivers.get(team,0) != drive.intents[team].peer:
			drive.intents.erase(team)
	latest = state.snapshot()
	snapshot_changed.emit(latest.duplicate(true))
	if multiplayer.has_multiplayer_peer() and not diagnostics_quiesced:
		receive_snapshot.rpc(latest)

@rpc("authority", "call_remote", "reliable")
func receive_snapshot(value: Dictionary) -> void:
	latest = value.duplicate(true)
	snapshot_changed.emit(latest.duplicate(true))

@rpc("any_peer", "call_remote", "reliable")
func request_snapshot() -> void:
	if multiplayer.is_server():
		receive_snapshot.rpc_id(multiplayer.get_remote_sender_id(), state.snapshot())

func ready_local(value: bool) -> void:
	if multiplayer.is_server():
		if state.set_ready(1, value):
			_publish()
	else:
		request_player_ready.rpc_id(1, value)

@rpc("any_peer", "call_remote", "reliable")
func request_player_ready(value: bool) -> void:
	if multiplayer.is_server() and state.set_ready(multiplayer.get_remote_sender_id(), value):
		_publish()

func driver_local(team: int, claim: bool) -> void:
	if multiplayer.is_server():
		_driver_intent(1, team, claim)
	else:
		request_driver.rpc_id(1, team, claim)

@rpc("any_peer", "call_remote", "reliable")
func request_driver(team: int, claim: bool) -> void:
	if multiplayer.is_server():
		_driver_intent(multiplayer.get_remote_sender_id(), team, claim)

func _driver_intent(peer: int, team: int, claim: bool) -> void:
	if claim:
		if avatars.can_board(peer,team,0,drive.cars) and state.claim_driver(peer,team):
			avatars.board(peer,team,0,drive.cars)
			_publish()
	else:
		if state.release_driver(peer):
			avatars.exit_vehicle(peer,drive.cars)
			_publish()

func _physics_process(delta: float) -> void:
	if diagnostics_quiesced or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or not state.players.has(1):
		return
	drive.tick(delta,state.drivers)
	avatars.tick(delta,drive.cars)
	broadcast_elapsed += delta
	if broadcast_elapsed >= 0.1:
		broadcast_elapsed = 0.0
		latest_cars = drive.snapshot()
		cars_changed.emit(latest_cars.duplicate(true))
		receive_cars.rpc(latest_cars)
		latest_avatars = avatars.snapshot()
		avatars_changed.emit(latest_avatars.duplicate(true))
		receive_avatars.rpc(latest_avatars)

func drive_local(throttle: float, steer: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	var id := multiplayer.get_unique_id()
	var player: Dictionary = latest.get("players",{}).get(id,{})
	if player.is_empty():
		return
	var team: int = player.team
	if latest.get("drivers",{}).get(team,0) != id:
		return
	var epoch: int = latest.get("driver_epochs",{}).get(team,0)
	if epoch <= 0:
		return
	local_drive_sequence += 1
	if multiplayer.is_server():
		_drive_intent(id,throttle,steer,epoch,local_drive_sequence)
	else:
		request_drive.rpc_id(1,throttle,steer,epoch,local_drive_sequence)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func request_drive(throttle: float, steer: float, epoch: int, sequence: int) -> void:
	if multiplayer.is_server():
		_drive_intent(multiplayer.get_remote_sender_id(),throttle,steer,epoch,sequence)

func _drive_intent(peer: int, throttle: float, steer: float, epoch: int, sequence: int) -> bool:
	if not is_finite(throttle) or not is_finite(steer):
		return false
	if not state.accept_drive(peer,epoch,sequence):
		return false
	return drive.submit(peer,throttle,steer,state.drivers)

@rpc("authority","call_remote","unreliable_ordered",1)
func receive_cars(value: Dictionary) -> void:
	latest_cars = value.duplicate(true)
	cars_changed.emit(latest_cars.duplicate(true))

func walk_local(x: float, z: float, yaw: float, running: bool) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.is_server():
		avatars.submit(1,x,z,yaw,running)
	else:
		request_walk.rpc_id(1,x,z,yaw,running)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func request_walk(x: float, z: float, yaw: float, running: bool) -> void:
	if multiplayer.is_server():
		avatars.submit(multiplayer.get_remote_sender_id(),x,z,yaw,running)

func seat_local(team: int, seat: int) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.is_server():
		_seat_intent(1,team,seat)
	else:
		request_seat.rpc_id(1,team,seat)

@rpc("any_peer","call_remote","reliable")
func request_seat(team: int, seat: int) -> void:
	if multiplayer.is_server():
		_seat_intent(multiplayer.get_remote_sender_id(),team,seat)

func _seat_intent(peer: int, team: int, seat: int) -> void:
	if seat == -1:
		if avatars.exit_vehicle(peer,drive.cars):
			state.release_driver(peer)
			_publish()
	elif seat == 0:
		_driver_intent(peer,team,true)
	elif seat > 0:
		avatars.board(peer,team,seat,drive.cars)

@rpc("authority","call_remote","unreliable_ordered",2)
func receive_avatars(value: Dictionary) -> void:
	latest_avatars = value.duplicate(true)
	avatars_changed.emit(latest_avatars.duplicate(true))

func repair_local(recover: bool) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.is_server():
		_repair_intent(1,recover)
	else:
		request_repair.rpc_id(1,recover)

@rpc("any_peer","call_remote","reliable")
func request_repair(recover: bool) -> void:
	if multiplayer.is_server():
		_repair_intent(multiplayer.get_remote_sender_id(),recover)

func _repair_intent(peer: int, recover: bool) -> bool:
	if not state.players.has(peer) or not avatars.avatars.has(peer):
		return false
	return drive.repair(state.players[peer].team,avatars.avatars[peer],recover)

func delivery_local() -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.is_server():
		_delivery_intent(1)
	else:
		request_delivery.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func request_delivery() -> void:
	if multiplayer.is_server():
		_delivery_intent(multiplayer.get_remote_sender_id())

func _delivery_intent(peer: int) -> bool:
	if not state.players.has(peer) or not avatars.avatars.has(peer):
		return false
	return drive.delivery(state.players[peer].team,avatars.avatars[peer])
