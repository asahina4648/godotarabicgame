extends Node3D

## A lost Arabic word resting on the trail: a small lantern of light the
## traveller picks up.

signal picked(index: int)

const MODEL := "res://assets/models/relic_lantern.glb"
const MODEL_HEIGHT := 0.62
const GLOW := Color("4FD1B5")

var index := 0
var taken := false

var _body: Node3D
var _mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _t := 0.0
var _base_y := 0.0


func setup(i: int, pos: Vector3) -> void:
	index = i
	position = pos
	_base_y = pos.y
	_build()


func _build() -> void:
	_body = Node3D.new()
	_body.name = "Lantern"
	_body.position.y = 0.75
	add_child(_body)
	var model := ModelFit.spawn(_body, MODEL, MODEL_HEIGHT, 0.0)
	if model:
		_light_up(model)

	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.light_color = GLOW
	_light.light_energy = 1.6
	_light.omni_range = 3.4
	_light.position.y = 0.9
	add_child(_light)


func _light_up(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as StandardMaterial3D
			var mat: StandardMaterial3D = src.duplicate() if src else StandardMaterial3D.new()
			mat.emission_enabled = true
			mat.emission = GLOW
			mat.emission_energy_multiplier = 0.55
			mi.set_surface_override_material(s, mat)
			_mats.append(mat)


func _process(delta: float) -> void:
	if taken:
		return
	_t += delta
	_body.rotation.y += delta * 0.9
	position.y = _base_y + sin(_t * 1.7) * 0.11
	_light.light_energy = 1.4 + sin(_t * 2.6) * 0.35
	for mat in _mats:
		mat.emission_energy_multiplier = 0.45 + sin(_t * 2.2) * 0.18


func pick() -> void:
	if taken:
		return
	taken = true
	picked.emit(index)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_light, "light_energy", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void: visible = false)
