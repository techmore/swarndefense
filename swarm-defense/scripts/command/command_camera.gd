extends Camera3D

## One camera from the whole system down to the station. Right drag turns it,
## the wheel zooms, and Tab jumps between the planet and the station.

var world: Node3D
var distance: float = 95.0
var near_station: bool = false
var _goal_distance: float = 95.0
var _yaw: float = 0.6
var _pitch: float = 0.75
var _focus: Vector3 = Vector3.ZERO

func _ready() -> void:
	far = 3000.0
	near = 0.1
	fov = 50.0
	process_mode = PROCESS_MODE_ALWAYS
	make_current()
	_place()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		_yaw += event.relative.x * 0.006
		_pitch = clampf(_pitch + event.relative.y * 0.006, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0 / 0.88)
	elif event is InputEventPanGesture:
		_zoom(1.0 + event.delta.y * 0.04)
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / event.factor)

func _zoom(factor: float) -> void:
	_goal_distance = clampf(_goal_distance * factor, 5.0, 190.0)
	# Zooming far enough either way changes what the camera is centered on.
	if _goal_distance < 34.0:
		near_station = true
	elif _goal_distance > 60.0:
		near_station = false

## Make room for something large to arrive.
func pull_back() -> void:
	near_station = false
	_goal_distance = maxf(_goal_distance, 128.0)

func toggle_focus() -> void:
	near_station = not near_station
	_goal_distance = 8.0 if near_station else 95.0

func _process(_delta: float) -> void:
	# Unscaled, so the view stays smooth when the game is paused or sped up.
	var dt = 1.0 / maxf(Engine.get_frames_per_second(), 30.0)
	var follow = 1.0 - exp(-6.0 * dt)
	distance = lerpf(distance, _goal_distance, follow)
	_focus = _focus.lerp(world.station["pos"] if near_station else Vector3.ZERO, follow)
	if near_station and _focus.distance_to(world.station["pos"]) < 0.6:
		_focus = world.station["pos"]
	_place()

func _place() -> void:
	var dir = Vector3(cos(_yaw) * cos(_pitch), sin(_pitch), sin(_yaw) * cos(_pitch))
	global_position = _focus + dir * distance
	look_at(_focus)
