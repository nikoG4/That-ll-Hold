extends RefCounted
## Host-only lobby and driver ownership model. No client-supplied peer IDs.
const MAX_PLAYERS := 8
const TEAM_SIZE := 4
var players: Dictionary = {}
var drivers: Dictionary = {0: 0, 1: 0}
var revision := 0
# A new seat grant invalidates packets from every previous grant.
var driver_epochs: Dictionary = {0: 0, 1: 0}
var driver_sequences: Dictionary = {0: 0, 1: 0}

func join(peer: int) -> bool:
	if peer <= 0 or players.has(peer) or players.size() >= MAX_PLAYERS:
		return false
	var counts := [0, 0]
	for p in players.values():
		counts[p.team] += 1
	var team := 0 if counts[0] <= counts[1] else 1
	players[peer] = {"team": team, "ready": false}
	revision += 1
	return true

func leave(peer: int) -> void:
	if not players.has(peer):
		return
	for team in drivers:
		if drivers[team] == peer:
			_set_driver(team,0)
	players.erase(peer)
	revision += 1

func set_ready(peer: int, ready: bool) -> bool:
	if not players.has(peer):
		return false
	players[peer].ready = ready
	revision += 1
	return true

func claim_driver(peer: int, team: int) -> bool:
	if not players.has(peer) or not drivers.has(team):
		return false
	if players[peer].team != team or drivers[team] != 0:
		return false
	_set_driver(team,peer)
	revision += 1
	return true

func release_driver(peer: int) -> bool:
	for team in drivers:
		if drivers[team] == peer:
			_set_driver(team,0)
			revision += 1
			return true
	return false

func _set_driver(team: int, peer: int) -> void:
	drivers[team] = peer
	driver_epochs[team] += 1
	driver_sequences[team] = 0

func accept_drive(peer: int, epoch: int, sequence: int) -> bool:
	if peer <= 0 or not players.has(peer) or sequence <= 0:
		return false
	var team: int = players[peer].team
	if drivers[team] != peer or driver_epochs[team] != epoch or sequence <= driver_sequences[team]:
		return false
	driver_sequences[team] = sequence
	return true

func snapshot() -> Dictionary:
	return {"revision": revision, "players": players.duplicate(true), "drivers": drivers.duplicate(true), "driver_epochs": driver_epochs.duplicate(true)}
