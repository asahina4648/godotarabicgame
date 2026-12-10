extends Node3D

## A word-eater: patrols a stretch of the trail, closes in on the traveller and
## only lets go once its kaidah question is answered.

signal engaged(guardian: Node3D)
signal defeated(guardian: Node3D)

const MODEL := "res://assets/models/guardian_dragon.glb"
const MODEL_HEIGHT := 2.4

const EYE := Color("4FD1B5")
const EYE_HOT := Color("F2685E")

## The downloaded dragon ships near-black; these keep it readable at night.
const TINTS := {
	"main": Color("6E1F2A"),
	"belly": Color("C29A6B"),
	"wings": Color("3A1522"),
	"claws": Color("2A1B16"),
	"eyes": Color("FFB347"),
}
const TINT_FALLBACK := Color("5A2029")

var index := 0
var speed := 1.5
var player: Node3D

var _body: Node3D
var _mats: Array[StandardMaterial3D] = []
var _eye_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _home := Vector3.ZERO
var _patrol := 0.0
var _t := 0.0
var _engaged := false
var _awake := true
var _hit_t := 0.0
var cooldown := 0.0


func setup(i: int, pos: Vector3, p_speed: float, target: Node3D) -> void:
	index = i
	position = pos
	_home = pos
	speed = p_speed
	player = target
	_build()


func _build() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var model := ModelFit.spawn(_body, MODEL, MODEL_HEIGHT, 0.0)
	if model:
		_paint(model)

	_light = OmniLight3D.new()
	_light.light_color = EYE
	_light.light_energy = 0.9
	_light.omni_range = 3.0
	_light.position = Vector3(0, 1.5, 0.3)
	add_child(_light)


func _paint(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as StandardMaterial3D
			var mat: StandardMaterial3D = src.duplicate() if src else StandardMaterial3D.new()
			var key := mat.resource_name.to_lower()
			mat.roughness = 0.8
			mat.metallic = 0.0
			mat.emission_enabled = true
			if key.contains("eye"):
				mat.albedo_color = TINTS["eyes"]
				mat.emission = EYE
				mat.emission_energy_multiplier = 3.0
				_eye_mats.append(mat)
			else:
				mat.albedo_color = TINTS.get(key, TINT_FALLBACK)
				mat.emission = EYE_HOT
				mat.emission_energy_multiplier = 0.0
				_mats.append(mat)
			mi.set_surface_override_material(s, mat)


func _physics_process(delta: float) -> void:
	if not _awake or not is_instance_valid(player):
		return
	_t += delta
	cooldown = maxf(cooldown - delta, 0.0)
	if _hit_t > 0.0:
		_hit_t = maxf(_hit_t - delta, 0.0)
	_body.position.y = sin(_t * 1.8) * 0.09

	var to_player := player.global_position - global_position
	var flat := Vector3(to_player.x, 0, to_player.z)
	var dist := flat.length()
	var close := dist < 9.0 and not _engaged

	if close and dist > 0.4:
		var step := speed * delta
		var dir := flat / dist
		global_position += dir * minf(step, dist - 2.2)
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(dir.x, dir.z), 0.2)
	else:
		_patrol += delta * speed * 0.6
		var z := _home.z + sin(_patrol) * 3.0
		var x := Trail.center_x(z)
		var target := Vector3(x, Trail.height(x, z) + 0.05, z)
		global_position = global_position.lerp(target, clampf(delta * 1.5, 0.0, 1.0))
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(target.x - global_position.x, 0.001), 0.05)

	if dist < 4.2 and not _engaged and cooldown <= 0.0:
		_engaged = true
		engaged.emit(self)


func hold() -> void:
	_engaged = true


func release() -> void:
	_engaged = false
	cooldown = 4.0


func flash_danger(on: bool) -> void:
	for mat in _mats:
		mat.emission_energy_multiplier = 0.85 if on else 0.0
	for mat in _eye_mats:
		mat.emission = EYE_HOT if on else EYE
		mat.emission_energy_multiplier = 5.0 if on else 3.0
	_light.light_color = EYE_HOT if on else EYE
	_light.light_energy = 2.4 if on else 0.9
	_hit_t = 0.5 if on else 0.0


func dissolve() -> void:
	_awake = false
	_engaged = true
	defeated.emit(self)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_body, "scale", Vector3(0.02, 0.02, 0.02), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", position.y + 1.6, 0.6)
	tw.tween_property(_light, "light_energy", 0.0, 0.6)
	tw.chain().tween_callback(func() -> void: visible = false)
