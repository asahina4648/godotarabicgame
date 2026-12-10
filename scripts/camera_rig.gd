extends Node3D

## Orbit camera on a collision-aware spring arm. Drag (mouse or finger) to look,
## wheel or pinch-free zoom to pull back. Sits behind the traveller's shoulders.

var target: Node3D
var yaw := 0.0
var pitch := -0.11
var distance := 5.0
var min_distance := 2.8
var max_distance := 11.0
var look_sensitivity := 0.0042

var _arm: SpringArm3D
var _cam: Camera3D
var _smooth_pos := Vector3.ZERO
var _dragging := false

func _ready() -> void:
	_arm = SpringArm3D.new()
	_arm.name = "Arm"
	_arm.spring_length = distance
	_arm.margin = 0.35
	_arm.collision_mask = 1
	add_child(_arm)

	_cam = Camera3D.new()
	_cam.name = "Camera"
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 66.0
	_cam.near = 0.08
	_cam.far = 400.0
	_arm.add_child(_cam)
	_cam.current = true

	if target:
		_smooth_pos = target.global_position + Vector3(0, 1.5, 0)
	_ready_adapt()
	get_viewport().size_changed.connect(_ready_adapt)

func _ready_adapt() -> void:
	var aspect := float(DisplayServer.window_get_size().x) / maxf(1.0, float(DisplayServer.window_get_size().y))
	_cam.fov = 58.0 if aspect < 0.85 else 66.0

func get_yaw() -> float:
	return yaw

func add_look(rel: Vector2) -> void:
	yaw -= rel.x * look_sensitivity
	pitch = clampf(pitch - rel.y * look_sensitivity, -0.75, 0.22)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			distance = clampf(distance - 0.6, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			distance = clampf(distance + 0.6, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		add_look((event as InputEventMouseMotion).relative)
	elif event is InputEventScreenDrag:
		add_look((event as InputEventScreenDrag).relative)
	elif event is InputEventMagnifyGesture:
		distance = clampf(distance / (event as InputEventMagnifyGesture).factor, min_distance, max_distance)

func _process(delta: float) -> void:
	if target:
		var goal := target.global_position + Vector3(0, 1.55, 0)
		var k := 1.0 - exp(-delta * 11.0)
		_smooth_pos = _smooth_pos.lerp(goal, k)
		global_position = _smooth_pos
	rotation = Vector3(pitch, yaw, 0.0)
	_arm.spring_length = lerp(_arm.spring_length, distance, 1.0 - exp(-delta * 9.0))
