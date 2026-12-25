extends Camera3D

enum ZoomLevel { SYSTEM, PLANETARY, SURFACE }

var current_zoom: ZoomLevel = ZoomLevel.SYSTEM
var _follow_target: Vector3 = Vector3(400, 0, 0)
var _pan_offset: Vector3 = Vector3.ZERO
var target_position: Vector3 = Vector3(400, 0, 0)
var zoom_distance: float = 500.0
var _rotation_h: float = -0.3
var _rotation_v: float = -0.5
## 0 = free overview orbit, 1 = behind the ship.
var _chase_blend: float = 0.0
var _orbit_position: Vector3 = Vector3.ZERO

@export var system_distance: float = 1500.0
@export var planetary_distance: float = 100.0
@export var surface_distance: float = 10.0
@export var rotate_speed: float = 0.003
@export var zoom_speed: float = 0.1
@export var follow_smoothing: float = 5.0
@export var pan_speed: float = 60.0
@export var pan_return_speed: float = 3.0

func _ready() -> void:
	make_current()
	far = 12000.0
	var ships = get_tree().get_nodes_in_group("player_ship")
	if ships.size() > 0:
		_follow_target = ships[0].global_position
		target_position = _follow_target
	_orbit_position = target_position + Vector3(0, zoom_distance * 0.5, zoom_distance)

# ── Input ──────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_rotation_h -= event.relative.x * rotate_speed
		_rotation_v -= event.relative.y * rotate_speed
		_rotation_v = clamp(_rotation_v, -PI * 0.45, PI * 0.05)

	if event.is_action_pressed("zoom_in"):
		zoom_distance *= (1.0 - zoom_speed)
		_update_zoom_level()
	if event.is_action_pressed("zoom_out"):
		zoom_distance *= (1.0 + zoom_speed)
		_update_zoom_level()

	if event.is_action("center_camera") and event.is_pressed():
		_pan_offset = Vector3.ZERO
		target_position = _follow_target

# ── Frame update ────────────────────────────────────────

func _physics_process(delta: float) -> void:
	var ship = get_tree().get_first_node_in_group("player_ship")
	var chasing = ship != null and ship.is_piloting()
	_follow_target = _find_ship()
	_handle_pan(delta, chasing)

	var offset = Vector3.ZERO
	offset.x = zoom_distance * cos(_rotation_h) * cos(_rotation_v)
	offset.z = zoom_distance * sin(_rotation_h) * cos(_rotation_v)
	# Negative _rotation_v looks down on the plane, so the camera goes above it.
	offset.y = -zoom_distance * sin(_rotation_v)

	var desired_pos = target_position + offset
	_orbit_position = _orbit_position.lerp(desired_pos, minf(delta * follow_smoothing, 1.0))
	var view = Transform3D(Basis.looking_at(target_position - _orbit_position), _orbit_position)

	_chase_blend = move_toward(_chase_blend, 1.0 if chasing else 0.0, delta * 2.0)
	if _chase_blend > 0.0 and ship:
		view = view.interpolate_with(ship.get_view_transform(), smoothstep(0.0, 1.0, _chase_blend))
	global_transform = view

	var rush = 0.0
	if chasing:
		rush = clampf((ship.get_ship_velocity().length() - ship.max_speed) / (ship.max_boost_speed - ship.max_speed), 0.0, 1.0)
		var shake = ship.get_shake() * ship.get_shake() * 0.03
		rotate_object_local(Vector3.RIGHT, randf_range(-shake, shake))
		rotate_object_local(Vector3.UP, randf_range(-shake, shake))
	fov = lerpf(fov, 70.0 + rush * 22.0, 1.0 - exp(-5.0 * delta))

# ── Pan handling ────────────────────────────────────────

func _handle_pan(delta: float, chasing: bool) -> void:
	if chasing:
		_pan_offset = _pan_offset.lerp(Vector3.ZERO, delta * 8.0)
		if _pan_offset.length() < 0.1:
			_pan_offset = Vector3.ZERO
		target_position = _follow_target + _pan_offset
		return

	var input = Vector3.ZERO
	if Input.is_action_pressed("move_left"):
		input.x -= 1.0
	if Input.is_action_pressed("move_right"):
		input.x += 1.0
	if Input.is_action_pressed("move_forward"):
		input.z -= 1.0
	if Input.is_action_pressed("move_back"):
		input.z += 1.0

	if input.length() > 0.0:
		input = input.normalized()
		var camera_basis = global_transform.basis
		var flat_right = camera_basis.x * Vector3(1, 0, 1)
		var flat_forward = -camera_basis.z * Vector3(1, 0, 1)
		if flat_right.length() > 0.01:
			flat_right = flat_right.normalized()
		if flat_forward.length() > 0.01:
			flat_forward = flat_forward.normalized()
		var world_move = flat_right * input.x + flat_forward * input.z
		_pan_offset += world_move * pan_speed * delta
		target_position = _follow_target + _pan_offset
	else:
		_pan_offset = _pan_offset.lerp(Vector3.ZERO, delta * pan_return_speed)
		if _pan_offset.length() < 0.5:
			_pan_offset = Vector3.ZERO
		target_position = _follow_target + _pan_offset

# ── Ship tracking ────────────────────────────────────────

func _find_ship() -> Vector3:
	var ships = get_tree().get_nodes_in_group("player_ship")
	if ships.size() > 0:
		return ships[0].global_position
	return _follow_target

# ── Public helpers ──────────────────────────────────────

func center_on_ship() -> void:
	_pan_offset = Vector3.ZERO
	target_position = _follow_target

func follow_target(new_target: Vector3) -> void:
	_follow_target = new_target
	target_position = _follow_target + _pan_offset

## Snap camera to a true perpendicular (top-down) view of the orbital plane.
func set_perpendicular() -> void:
	_rotation_v = -PI / 2.0 + 0.15  # nearly straight down, slight tilt for depth
	_rotation_h = 0.0

## Smoothly tween zoom_distance and follow target over time.
func smooth_zoom_to(distance: float, target: Vector3, duration: float = 2.0) -> void:
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_method(_set_zoom_distance, zoom_distance, distance, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_follow_target = target
	tw.tween_property(self, "target_position", target, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(_update_zoom_level)

## Smoothly pan follow target without changing zoom.
func smooth_follow_to(target: Vector3, duration: float = 1.5) -> void:
	_follow_target = target
	var tw = create_tween()
	tw.tween_property(self, "target_position", target, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _set_zoom_distance(val: float) -> void:
	zoom_distance = val
	_update_zoom_level()

func _update_zoom_level() -> void:
	if zoom_distance > system_distance * 0.6:
		current_zoom = ZoomLevel.SYSTEM
	elif zoom_distance > planetary_distance * 0.6:
		current_zoom = ZoomLevel.PLANETARY
	else:
		current_zoom = ZoomLevel.SURFACE

func focus_on_planet(planet_position: Vector3, zoom: ZoomLevel = ZoomLevel.PLANETARY) -> void:
	_follow_target = planet_position
	_pan_offset = Vector3.ZERO
	target_position = _follow_target
	current_zoom = zoom
	match zoom:
		ZoomLevel.PLANETARY:
			zoom_distance = planetary_distance
		ZoomLevel.SURFACE:
			zoom_distance = surface_distance
		_:
			zoom_distance = system_distance
