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
	var epoch: int = s.driver_epochs[0]
	check(s.accept_drive(1,epoch,1), "current grant accepted")
	check(not s.accept_drive(1,epoch,1), "duplicate sequence rejected")
	check(s.accept_drive(1,epoch,3), "new sequence accepted")
	check(not s.accept_drive(1,epoch,2), "reordered sequence rejected")
	check(not s.accept_drive(3,epoch,4), "other peer rejected")
	check(not s.accept_drive(1,epoch+1,4), "future epoch rejected")
	check(s.release_driver(1), "driver releases")
	check(not s.accept_drive(1,epoch,4), "released command rejected")
	check(s.claim_driver(1,0), "same peer reclaims")
	var new_epoch: int = s.driver_epochs[0]
	check(new_epoch>epoch, "seat generation advances")
	check(not s.accept_drive(1,epoch,999), "old grant rejected after same peer reclaims")
	check(s.accept_drive(1,new_epoch,1), "new grant accepts fresh sequence")
	check(s.set_ready(1, true), "ready")
	check(not s.set_ready(99, true), "unknown peer")
	var snap: Dictionary = s.snapshot()
	snap.players[1].ready = false
	check(s.players[1].ready, "snapshot isolation")
	s.leave(1)
	check(s.drivers[0] == 0, "disconnect releases seat")
	check(s.claim_driver(3, 0), "reclaim")
	check(not s.accept_drive(1,new_epoch,1000), "disconnected peer rejected")
	check(s.accept_drive(3,s.driver_epochs[0],1), "new owner accepted")
	var transport = Transport.new()
	transport.free()
	print("session state failures: ", failures)
	quit(0 if failures == 0 else 1)
