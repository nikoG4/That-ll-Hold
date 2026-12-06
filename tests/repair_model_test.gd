extends SceneTree

const Model = preload("res://src/repair_model.gd")

func _initialize() -> void:
	var m = Model.new()
	m.start(["wire","soap","gum"])
	var failures := 0
	m.damage("belt")
	if not m.active("belt") or m.speed_factor() >= 1.0:
		failures += 1
	m.repair("belt","soap")
	if m.active("belt") or m.inventory["soap"] != 2:
		failures += 1
	m.tick(15.0)
	if not m.active("belt"):
		failures += 1
	m.damage("radiator")
	m.repair("radiator","wire")
	if not m.active("radiator") or m.inventory["wire"] != 2:
		failures += 1
	m.repair("radiator","gum")
	if m.active("radiator"):
		failures += 1
	print("repair model failures: ", failures)
	quit(0 if failures == 0 else 1)
