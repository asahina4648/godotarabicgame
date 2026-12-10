extends CharacterBody3D

## Third-person traveller: camera-relative movement, sprint, jump and the walk
## cycle of the downloaded character model.

const MODEL := "res://assets/models/traveller.glb"
const MODEL_HEIGHT := 1.72

const WALK_SPEED := 3.4
const RUN_SPEED := 6.0
const ACCEL := 18.0
const TURN_RATE := 11.0
const GRAVITY := 20.0
const JUMP_VELOCITY := 5.6

var camera_rig: Node3D
var hud: CanvasLayer

var touch_move := Vector2.ZERO
var touch_sprint := false
var input_locked := false
var _sprinting := false

var _rig: Node3D
var _anim: AnimationPlayer
var _clip := ""
var _air_time := 0.0

func _ready() -> void:
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(52.0)
	up_direction = Vector3.UP
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	shape.shape = capsule
	shape.position = Vector3(0, 0.82, 0)
	add_child(shape)
	_build_body()

# ------------------------------------------------------------------- visuals

func _build_body() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	# The model faces +Z while the traveller faces -Z, so it is spun half a turn.
	var model := ModelFit.spawn(_rig, MODEL, MODEL_HEIGHT, 180.0)
	if model == null:
		return
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null:
		return
	for anim_name in _anim.get_animation_list():
		var anim := _anim.get_animation(anim_name)
		if anim == null:
			continue
		anim.loop_mode = Animation.LOOP_NONE if anim_name.to_lower().contains("jump") \
			else Animation.LOOP_LINEAR
	_play(["idle"])

func _clip_for(keys: Array) -> String:
	if _anim == null:
		return ""
	for anim_name in _anim.get_animation_list():
		var low := anim_name.to_lower()
		for key in keys:
			if low.contains(key):
				return anim_name
	return ""

func _play(keys: Array) -> void:
	var found := _clip_for(keys)
	if found == "" or found == _clip:
		return
	_clip = found
	_anim.play(found, 0.18)

# ------------------------------------------------------------------ movement

func _physics_process(delta: float) -> void:
	var want := Vector2.ZERO if input_locked else _input_vector()
	var dir := Vector3(want.x, 0.0, want.y)
	if camera_rig:
		dir = dir.rotated(Vector3.UP, camera_rig.get_yaw())
	if dir.length() > 1.0:
		dir = dir.normalized()

	_sprinting = touch_sprint or Input.is_action_pressed("sprint")
	var speed := RUN_SPEED if _sprinting else WALK_SPEED
	var target := dir * speed
	if dir.length() < 0.05:
		_sprinting = false

	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)

	if is_on_floor():
		_air_time = 0.0
		if not input_locked and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	else:
		_air_time += delta
		velocity.y -= GRAVITY * delta

	move_and_slide()
	_turn(delta, dir)
	_animate(delta)

func _input_vector() -> Vector2:
	var v := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if touch_move.length() > 0.08:
		v = touch_move if touch_move.length() <= 1.0 else touch_move.normalized()
	var pads := Input.get_connected_joypads()
	if pads.size() > 0:
		var pad := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X), Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y))
		if pad.length() > 0.18:
			v = pad
			touch_sprint = Input.is_joy_button_pressed(pads[0], JOY_BUTTON_RIGHT_SHOULDER)
	if v.length() > 1.0:
		v = v.normalized()
	return v

func _turn(delta: float, dir: Vector3) -> void:
	if dir.length() < 0.05:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(TURN_RATE * delta, 0.0, 1.0))

func _animate(delta: float) -> void:
	var planar := Vector2(velocity.x, velocity.z).length()
	_rig.rotation.x = lerp(_rig.rotation.x, 0.0, 6.0 * delta)
	if _anim == null:
		return
	if not is_on_floor() and _air_time > 0.08:
		_play(["jump", "fall", "air"])
	elif planar > 0.25:
		if planar > WALK_SPEED + 0.5:
			_play(["run", "sprint"])
			_anim.speed_scale = clampf(planar / RUN_SPEED, 0.85, 1.2)
		else:
			_play(["walk"])
			_anim.speed_scale = clampf(planar / WALK_SPEED, 0.7, 1.25)
	else:
		_play(["idle"])
		_anim.speed_scale = 1.0

# -------------------------------------------------------------------- input

func set_touch_move(v: Vector2) -> void:
	touch_move = v

func set_touch_sprint(on: bool) -> void:
	touch_sprint = on

func request_jump() -> void:
	if is_on_floor():
		velocity.y = JUMP_VELOCITY
