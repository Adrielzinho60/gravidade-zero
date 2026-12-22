extends Control
## HUD touch de Gravidade Zero.
## Gerencia os dedos individualmente e não depende do GameAPI.

signal move_changed(value: Vector2)
signal thrust_changed(pressed: bool)
signal brake_changed(pressed: bool)
signal pause_pressed

const JOYSTICK_RADIUS := 30.0
const JOYSTICK_DEADZONE := 0.15
const JOYSTICK_MAX_TRAVEL := 17.0

const COLOR_PANEL := Color(0.04, 0.07, 0.12, 0.55)
const COLOR_BORDER := Color(0.65, 0.85, 1.0, 0.75)
const COLOR_ACTIVE := Color(0.25, 0.75, 1.0, 0.85)
const COLOR_TEXT := Color(0.95, 0.98, 1.0, 0.95)

const NO_POINTER := -999

# Cada ponteiro possui sua própria ação.
# Chaves: índice do dedo ou -1 para mouse.
var _active_pointers: Dictionary = {}

var _joystick_pointer := NO_POINTER
var _joystick_value := Vector2.ZERO

var _thrust_holders := 0
var _brake_holders := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	queue_redraw()


# -------------------------------------------------------------------
# ÁREAS DOS CONTROLES
# -------------------------------------------------------------------

func _joystick_center() -> Vector2:
	return Vector2(52.0, size.y - 44.0)


func _thrust_center() -> Vector2:
	return Vector2(size.x - 48.0, size.y - 45.0)


func _brake_center() -> Vector2:
	return Vector2(size.x - 105.0, size.y - 31.0)


func _pause_rect() -> Rect2:
	return Rect2(size.x - 29.0, 5.0, 24.0, 23.0)


func _is_inside_circle(
	point: Vector2,
	center: Vector2,
	radius: float
) -> bool:
	return point.distance_to(center) <= radius


func _get_action_at_position(position: Vector2) -> String:
	if _pause_rect().has_point(position):
		return "pause"

	if _is_inside_circle(
		position,
		_joystick_center(),
		JOYSTICK_RADIUS + 8.0
	):
		return "move"

	if _is_inside_circle(position, _thrust_center(), 27.0):
		return "thrust"

	if _is_inside_circle(position, _brake_center(), 23.0):
		return "brake"

	return ""


# -------------------------------------------------------------------
# ENTRADA MULTITOQUE
# -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_start_pointer(event.index, event.position)
		else:
			_release_pointer(event.index)


	elif event is InputEventScreenDrag:
		_update_pointer(event.index, event.position)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_start_pointer(-1, event.position)
			else:
				_release_pointer(-1)

	
	elif event is InputEventMouseMotion:
		if _active_pointers.has(-1):
			_update_pointer(-1, event.position)
	

func _start_pointer(
	pointer_id: int,
	position: Vector2
) -> void:
	if _active_pointers.has(pointer_id):
		return

	var action := _get_action_at_position(position)

	if action.is_empty():
		return

	if action == "move":
		# Apenas um dedo controla o direcional por vez.
		if _joystick_pointer != NO_POINTER:
			return

		_joystick_pointer = pointer_id
		_active_pointers[pointer_id] = {"action": action}
		_update_joystick(position)

	elif action == "thrust":
		_active_pointers[pointer_id] = {"action": action}
		_thrust_holders += 1

		if _thrust_holders == 1:
			thrust_changed.emit(true)

	elif action == "brake":
		_active_pointers[pointer_id] = {"action": action}
		_brake_holders += 1

		if _brake_holders == 1:
			brake_changed.emit(true)

	elif action == "pause":
		_active_pointers[pointer_id] = {"action": action}
		pause_pressed.emit()

	queue_redraw()


func _update_pointer(
	pointer_id: int,
	position: Vector2
) -> void:
	if not _active_pointers.has(pointer_id):
		return

	var pointer_data: Dictionary = _active_pointers[pointer_id]
	var action: String = pointer_data["action"]

	if action == "move":
		_update_joystick(position)


func _release_pointer(pointer_id: int) -> void:
	if not _active_pointers.has(pointer_id):
		return

	var pointer_data: Dictionary = _active_pointers[pointer_id]
	var action: String = pointer_data["action"]

	_active_pointers.erase(pointer_id)

	match action:
		"move":
			if _joystick_pointer == pointer_id:
				_joystick_pointer = NO_POINTER
				_set_joystick_value(Vector2.ZERO)

		"thrust":
			_thrust_holders = maxi(0, _thrust_holders - 1)

			if _thrust_holders == 0:
				thrust_changed.emit(false)

		"brake":
			_brake_holders = maxi(0, _brake_holders - 1)

			if _brake_holders == 0:
				brake_changed.emit(false)

	queue_redraw()


# -------------------------------------------------------------------
# DIRECIONAL ANALÓGICO
# -------------------------------------------------------------------

func _update_joystick(position: Vector2) -> void:
	var center := _joystick_center()
	var offset := position - center

	var value := (offset / JOYSTICK_RADIUS).limit_length(1.0)
	var length := value.length()

	if length < JOYSTICK_DEADZONE:
		value = Vector2.ZERO
	else:
		value = value.normalized() * ((length - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE))

	_set_joystick_value(value)


func _set_joystick_value(value: Vector2) -> void:
	if value.is_equal_approx(_joystick_value):
		return

	_joystick_value = value
	move_changed.emit(_joystick_value)
	queue_redraw()


func get_move_value() -> Vector2:
	return _joystick_value


# -------------------------------------------------------------------
# ESTADO DOS CONTROLES
# -------------------------------------------------------------------

func is_thrust_pressed() -> bool:
	return _thrust_holders > 0


func is_brake_pressed() -> bool:
	return _brake_holders > 0


func release_all_controls() -> void:
	_active_pointers.clear()
	_joystick_pointer = NO_POINTER

	_set_joystick_value(Vector2.ZERO)

	if _thrust_holders > 0:
		_thrust_holders = 0
		thrust_changed.emit(false)

	if _brake_holders > 0:
		_brake_holders = 0
		brake_changed.emit(false)

	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED \
	or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		release_all_controls()


# -------------------------------------------------------------------
# DESENHO DO HUD
# -------------------------------------------------------------------

func _draw() -> void:
	_draw_joystick()
	_draw_action_buttons()
	_draw_pause_button()


func _draw_joystick() -> void:
	var center := _joystick_center()

	draw_circle(center, JOYSTICK_RADIUS, COLOR_PANEL, true, -1.0, true)

	draw_arc(
		center,
		JOYSTICK_RADIUS,
		0.0,
		TAU,
		32,
		COLOR_BORDER,
		2.0,
		true
	)

	var knob_position := center + _joystick_value * JOYSTICK_MAX_TRAVEL

	draw_circle(knob_position, 12.0, COLOR_ACTIVE if _joystick_pointer != NO_POINTER else COLOR_BORDER, true, -1.0, true)

	draw_string(
		ThemeDB.fallback_font,
		center + Vector2(-10.0, 4.0),
		"",
		HORIZONTAL_ALIGNMENT_CENTER,
		20.0,
		7,
		COLOR_TEXT
	)


func _draw_action_buttons() -> void:
	var thrust_center := _thrust_center()
	var brake_center := _brake_center()

	var thrust_color := (
		COLOR_ACTIVE if is_thrust_pressed() else COLOR_PANEL
	)

	var brake_color := (
		COLOR_ACTIVE if is_brake_pressed() else COLOR_PANEL
	)

	draw_circle(thrust_center, 25.0, thrust_color, true, -1.0, true)
	draw_arc(
		thrust_center,
		25.0,
		0.0,
		TAU,
		32,
		COLOR_BORDER,
		2.0,
		true
	)

	draw_circle(brake_center, 21.0, brake_color, true, -1.0, true)
	draw_arc(
		brake_center,
		21.0,
		0.0,
		TAU,
		32,
		COLOR_BORDER,
		2.0,
		true
	)

	draw_string(
		ThemeDB.fallback_font,
		thrust_center + Vector2(-24.0, 3.0),
		"PROPULSOR",
		HORIZONTAL_ALIGNMENT_CENTER,
		48.0,
		7,
		COLOR_TEXT
	)

	draw_string(
		ThemeDB.fallback_font,
		brake_center + Vector2(-14.0, 3.0),
		"FREIO",
		HORIZONTAL_ALIGNMENT_CENTER,
		28.0,
		7,
		COLOR_TEXT
	)


func _draw_pause_button() -> void:
	var rect := _pause_rect()

	draw_rect(rect, COLOR_PANEL, true)
	draw_rect(rect, COLOR_BORDER, false, 1.5)

	var center := rect.get_center()

	draw_rect(
		Rect2(center.x - 5.0, center.y - 6.0, 3.0, 12.0),
		COLOR_TEXT,
		true
	)

	draw_rect(
		Rect2(center.x + 2.0, center.y - 6.0, 3.0, 12.0),
		COLOR_TEXT,
		true
	)
