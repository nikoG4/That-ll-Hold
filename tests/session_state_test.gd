extends SceneTree
const State = preload("res://src/net/session_state.gd")
const Transport = preload("res://src/net/lan_session.gd")
var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	var s = State.new()
	for peer in range(1, 9):
		check(s.join(peer), "join")
	check(not s.join(9), "capacity")
	check(not s.join(1), "duplicate")
	check(s.players[1].team == 0 and s.players[2].team == 1, "balance")
	check(not s.claim_driver(2, 0), "cross-team rejection")
	check(s.claim_driver(1, 0), "driver claim")
	check(not s.claim_driver(3, 0), "occupied rejection")
	check(not s.release_driver(3), "nonowner release")
	check(s.set_ready(1, true), "ready")
	check(not s.set_ready(99, true), "unknown peer")
	var snap: Dictionary = s.snapshot()
	snap.players[1].ready = false
	check(s.players[1].ready, "snapshot isolation")
	s.leave(1)
	check(s.drivers[0] == 0, "disconnect releases seat")
	check(s.claim_driver(3, 0), "reclaim")
	var transport = Transport.new()
	transport.free()
	print("session state failures: ", failures)
	quit(0 if failures == 0 else 1)
