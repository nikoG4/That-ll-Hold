extends Node
## Standalone ENet lobby transport; not yet attached to the sandbox.
signal snapshot_changed(snapshot: Dictionary)
signal connection_failed
const State = preload("res://src/net/session_state.gd")
var state = State.new()
var latest: Dictionary = {}
const Drive = preload("res://src/net/drive_state.gd")
var drive: Drive = Drive.new()
var latest_cars: Dictionary = {}
var broadcast_elapsed := 0.0
signal cars_changed(cars: Dictionary)

func _ready() -> void:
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
	latest_cars = {}
	broadcast_elapsed = 0.0
	latest = {}

func _connected() -> void:
	request_snapshot.rpc_id(1)

func _failed() -> void:
	stop()
	connection_failed.emit()

func _peer_joined(peer: int) -> void:
	if multiplayer.is_server() and state.join(peer):
		_publish()

func _peer_left(peer: int) -> void:
	if multiplayer.is_server():
		state.leave(peer)
		_publish()

func _publish() -> void:
	latest = state.snapshot()
	snapshot_changed.emit(latest.duplicate(true))
	if multiplayer.has_multiplayer_peer():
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
	var changed: bool = state.claim_driver(peer, team) if claim else state.release_driver(peer)
	if changed:
		_publish()

func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or not state.players.has(1):
		return
	drive.tick(delta,state.drivers)
	broadcast_elapsed += delta
	if broadcast_elapsed >= 0.1:
		broadcast_elapsed = 0.0
		latest_cars = drive.snapshot()
		cars_changed.emit(latest_cars.duplicate(true))
		receive_cars.rpc(latest_cars)

func drive_local(throttle: float, steer: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if multiplayer.is_server():
		drive.submit(1,throttle,steer,state.drivers)
	else:
		request_drive.rpc_id(1,throttle,steer)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func request_drive(throttle: float, steer: float) -> void:
	if multiplayer.is_server():
		drive.submit(multiplayer.get_remote_sender_id(),throttle,steer,state.drivers)

@rpc("authority","call_remote","unreliable_ordered",1)
func receive_cars(value: Dictionary) -> void:
	latest_cars = value.duplicate(true)
	cars_changed.emit(latest_cars.duplicate(true))
