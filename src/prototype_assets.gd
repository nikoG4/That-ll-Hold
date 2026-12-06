extends RefCounted
## Imported visuals never define gameplay collision or component state.
static func mount(parent: Node3D, name: String, center: Vector3, size: Vector3) -> bool:
	var path := "res://assets/cc0/"+name+".glb"
	if not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	var root := scene.instantiate() as Node3D
	if root == null:
		return false
	parent.add_child(root)
	var bounds := AABB()
	var found := false
	var inverse := root.global_transform.affine_inverse()
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		var local_bounds: AABB = (inverse * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
	if not found or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z)) < 0.0001:
		root.queue_free()
		return false
	var ratio := size / bounds.size
	root.scale = ratio
	root.position = center - bounds.get_center()*ratio
	return true
