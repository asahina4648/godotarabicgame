extends Control

## Analogue thumb stick drawn with plain circles. Drives player.touch_move.

signal moved(vec: Vector2)

const BASE_R := 58.0
const KNOB_R := 24.0
const DEADZONE := 0.12

var _knob := Vector2.ZERO
var _touch_id := -1
var _active := false

func _ready() -> void:
	custom_minimum_size = Vector2(150, 150)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _center() -> Vector2:
	return size * 0.5

func _update_from(pos: Vector2) -> void:
	var v := pos - _center()
	var len := v.length()
	var limit := BASE_R
	if len > limit:
		v = v * (limit / len)
	_knob = v
	var out := v / limit
	if out.length() < DEADZONE:
		out = Vector2.ZERO
	moved.emit(out)
	queue_redraw()

func _release() -> void:
	_active = false
	_touch_id = -1
	_knob = Vector2.ZERO
	moved.emit(Vector2.ZERO)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not _active:
			_active = true
			_touch_id = t.index
			_update_from(t.position)
		elif not t.pressed and t.index == _touch_id:
			_release()
		accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _active and d.index == _touch_id:
			_update_from(d.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _active:
				_active = true
				_update_from(mb.position)
			elif not mb.pressed and _active:
				_release()
			accept_event()
		elif mb.pressed and _active and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
	elif event is InputEventMouseMotion and _active:
		_update_from((event as InputEventMouseMotion).position)
		accept_event()

func _draw() -> void:
	var c := _center()
	draw_circle(c, BASE_R + 8.0, Color(0.06, 0.12, 0.09, 0.36))
	draw_circle(c, BASE_R, Color(0.09, 0.17, 0.13, 0.30))
	draw_arc(c, BASE_R - 1.0, 0.0, TAU, 48, Color(0.86, 0.94, 0.80, 0.45), 2.0, true)
	draw_circle(c + _knob, KNOB_R, Color(0.86, 0.94, 0.80, 0.85))
	draw_arc(c + _knob, KNOB_R, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 1.5, true)
