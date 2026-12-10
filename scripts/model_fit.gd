class_name ModelFit

## Drops a downloaded glTF scene into the world at a wanted height: uniform
## scale, feet on the ground, centred on its footprint and facing +Z.


static func spawn(parent: Node3D, path: String, height: float, yaw_deg := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		push_error("Model not found: %s" % path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Model is not a scene: %s" % path)
		return null
	var model := packed.instantiate() as Node3D
	var pivot := Node3D.new()
	pivot.name = "Fit"
	pivot.rotation_degrees.y = yaw_deg
	parent.add_child(pivot)
	pivot.add_child(model)
	_place(model, height)
	return model


static func _place(model: Node3D, height: float) -> void:
	var box := _bounds(model)
	if box.size.y <= 0.0001:
		return
	var s := height / box.size.y
	var mid := box.get_center()
	model.scale = Vector3.ONE * s
	model.position = Vector3(-mid.x * s, -box.position.y * s, -mid.z * s)


static func _bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var piece := _to_model_space(mi, model) * mi.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return box


static func _to_model_space(node: Node3D, model: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var walk: Node = node
	while walk != null and walk != model:
		var spatial := walk as Node3D
		if spatial:
			t = spatial.transform * t
		walk = walk.get_parent()
	return t
