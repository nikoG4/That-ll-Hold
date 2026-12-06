extends RefCounted
const Model = preload("res://src/repair_model.gd")

static func run() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for module in Model.MODULES:
		for item in Model.ITEMS:
			var model := Model.new()
			model.start([item])
			model.damage(module)
			var seconds: float = Model.RECIPES.get(module,{}).get(item,0.0)
			model.repair(module,item)
			var matched: bool = model.inventory[item]==2 and model.patches.has(module)==(seconds>0.0) and model.active(module)==(seconds<=0.0)
			if seconds>0.0:
				model.tick(seconds*0.5)
				matched = matched and not model.active(module)
				model.tick(seconds)
				matched = matched and model.active(module) and not model.patches.has(module)
			results.append({"name":"recipe "+module+"/"+item,"pass":matched})
	for module in Model.MODULES:
		var model := Model.new()
		model.start([])
		model.damage(module)
		model.repair(module,"wire")
		results.append({"name":"empty inventory "+module,"pass":model.active(module) and model.inventory.is_empty()})
	var model := Model.new()
	model.start(["wire"])
	model.repair("bumper","wire")
	results.append({"name":"healthy module does not consume item","pass":model.inventory["wire"]==3})
	model.damage("bumper")
	for i in range(3):
		model.repair("bumper","wire")
		model.damage("bumper")
	model.repair("bumper","wire")
	results.append({"name":"inventory never negative","pass":model.inventory["wire"]==0 and model.active("bumper")})
	model.damage("not_a_module")
	results.append({"name":"invalid module ignored","pass":not model.faults.has("not_a_module")})
	return results
