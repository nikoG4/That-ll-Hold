extends RefCounted
## Pure arcade rules. No actual mechanical advice.
const ITEMS = ["wire", "soap", "gum", "cardboard", "sock"]
const NAMES = {"wire":"Alambre", "soap":"Jabon", "gum":"Chicle", "cardboard":"Carton", "sock":"Media"}
const MODULES = ["belt", "radiator", "bumper", "wheel"]
const MODULE_NAMES = {"belt":"Correa", "radiator":"Radiador", "bumper":"Paragolpes", "wheel":"Rueda"}
const RECIPES = {
	"belt": {"soap": 14.0, "sock": 8.0},
	"radiator": {"gum": 18.0, "cardboard": 7.0},
	"bumper": {"wire": 28.0, "sock": 10.0},
	"wheel": {"wire": 12.0, "cardboard": 5.0},
}
var faults: Dictionary = {}
var patches: Dictionary = {}
var inventory: Dictionary = {}

func start(packed: Array) -> void:
	faults.clear()
	patches.clear()
	inventory.clear()
	for item in packed:
		inventory[item] = 3

func damage(module: String) -> void:
	if module not in MODULES:
		return
	faults[module] = true
	patches.erase(module)

func active(module: String) -> bool:
	return faults.has(module) and not patches.has(module)

func repair(module: String, item: String) -> String:
	if not active(module):
		return "No hay una averia activa aqui."
	if int(inventory.get(item, 0)) <= 0:
		return "No tienes ese objeto."
	inventory[item] -= 1
	var seconds: float = RECIPES.get(module, {}).get(item, 0.0)
	if seconds <= 0.0:
		return "No funciono. Perdiste el objeto."
	patches[module] = seconds
	return "%s: milagro por %d s." % [MODULE_NAMES[module], int(seconds)]

func tick(delta: float) -> void:
	for module in patches.keys():
		patches[module] -= delta
		if patches[module] <= 0.0:
			patches.erase(module)

func speed_factor() -> float:
	var factor := 1.0
	if active("belt"):
		factor *= 0.48
	if active("wheel"):
		factor *= 0.58
	if active("radiator"):
		factor *= 0.78
	return factor
