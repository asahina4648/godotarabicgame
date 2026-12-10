extends Node3D

## The level gate: two stone pillars and a bright barrier that only lifts when
## every word is recovered and the guardians have been answered.

const GLOW := Color("4FD1B5")
const PILLAR := "res://assets/models/pillar_stone.glb"
const PILLAR_HEIGHT := 4.6

var open := false

var _barrier: MeshInstance3D
var _barrier_mat: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0


func setup(pos: Vector3) -> void:
	position = pos
	_build()


func _build() -> void:
	for side in [-1.0, 1.0]:
		var anchor := Node3D.new()
		anchor.position = Vector3(2.5 * side, 0.0, 0)
		add_child(anchor)
		ModelFit.spawn(anchor, PILLAR, PILLAR_HEIGHT, 0.0)

	_barrier_mat = StandardMaterial3D.new()
	_barrier_mat.albedo_color = Color(0.31, 0.82, 0.71, 0.34)
	_barrier_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_barrier_mat.emission_enabled = true
	_barrier_mat.emission = GLOW
	_barrier_mat.emission_energy_multiplier = 0.9
	_barrier_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_barrier_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var plane := QuadMesh.new()
	plane.size = Vector2(4.6, 4.2)
	_barrier = MeshInstance3D.new()
	_barrier.name = "Barrier"
	_barrier.mesh = plane
	_barrier.material_override = _barrier_mat
	_barrier.position.y = 2.2
	add_child(_barrier)

	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.light_energy = 2.0
	_light.omni_range = 7.0
	_light.position.y = 2.2
	add_child(_light)


func _process(delta: float) -> void:
	if open:
		return
	_t += delta
	_barrier_mat.albedo_color.a = 0.26 + sin(_t * 2.0) * 0.08
	_light.light_energy = 1.7 + sin(_t * 2.0) * 0.4


func lift() -> void:
	if open:
		return
	open = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_barrier_mat, "albedo_color:a", 0.0, 0.7)
	tw.tween_property(_barrier, "position:y", 4.4, 0.7)
	tw.tween_property(_light, "light_energy", 0.0, 0.7)
	tw.chain().tween_callback(func() -> void: _barrier.visible = false)
