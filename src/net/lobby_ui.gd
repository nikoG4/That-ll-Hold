extends Control
const Transport = preload("res://src/net/lan_session.gd")
var session: Transport
var address: LineEdit
var status: Label
var roster: Label
var ready_button: Button
var driver_button: Button
var leave_button: Button

func _ready() -> void:
	session = Transport.new()
	session.name = "Session"
	add_child(session)
	session.snapshot_changed.connect(_snapshot)
	session.connection_failed.connect(_failed)
	var panel := VBoxContainer.new()
	panel.position = Vector2(32,32)
	panel.custom_minimum_size.x = 500
	add_child(panel)
	var heading := Label.new()
	heading.text = "THAT'LL HOLD! — LAN lobby"
	heading.add_theme_font_size_override("font_size", 30)
	panel.add_child(heading)
	address = LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "Host IP"
	panel.add_child(address)
	add_button(panel, "Host LAN", _host)
	add_button(panel, "Join LAN", _join)
	ready_button = add_button(panel, "Toggle ready", _toggle_ready)
	driver_button = add_button(panel, "Claim / release driver", _toggle_driver)
	leave_button = add_button(panel, "Disconnect", _leave)
	add_button(panel, "Offline garage", _offline)
	status = Label.new()
	panel.add_child(status)
	roster = Label.new()
	panel.add_child(roster)
	_reset("Host or join on UDP 24560.")

func add_button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _reset(message: String) -> void:
	status.text = message
	roster.text = ""
	ready_button.disabled = true
	driver_button.disabled = true
	leave_button.disabled = not session.multiplayer.has_multiplayer_peer()

func _host() -> void:
	_reset("Starting host...")
	var result := session.host()
	if result != OK:
		_reset("Host failed: " + error_string(result))

func _join() -> void:
	_reset("Connecting...")
	var result := session.join_host(address.text.strip_edges())
	if result != OK:
		_reset("Join failed: " + error_string(result))
	else:
		leave_button.disabled = false

func _leave() -> void:
	session.stop()
	_reset("Disconnected.")

func _failed() -> void:
	_reset("Connection lost or refused.")

func _offline() -> void:
	session.stop()
	get_tree().change_scene_to_file("res://main.tscn")

func _snapshot(value: Dictionary) -> void:
	var id := session.multiplayer.get_unique_id()
	var players: Dictionary = value.get("players", {})
	var drivers: Dictionary = value.get("drivers", {})
	status.text = "Connected — lobby only (gameplay replication pending)"
	var lines: Array[String] = []
	for peer in players:
		var p: Dictionary = players[peer]
		lines.append("Squad %d | %s | %s%s" % [int(p.team)+1, str(peer), "READY" if p.ready else "waiting", " | DRIVER" if drivers.get(p.team,0) == peer else ""])
	roster.text = "\n".join(lines)
	ready_button.disabled = not players.has(id)
	driver_button.disabled = not players.has(id)
	leave_button.disabled = false

func _toggle_ready() -> void:
	var id := session.multiplayer.get_unique_id()
	var p: Dictionary = session.latest.get("players", {}).get(id, {})
	if not p.is_empty():
		session.ready_local(not p.ready)

func _toggle_driver() -> void:
	var id := session.multiplayer.get_unique_id()
	var p: Dictionary = session.latest.get("players", {}).get(id, {})
	if not p.is_empty():
		var team: int = p.team
		session.driver_local(team, session.latest.drivers.get(team,0) != id)
