extends Control

## Crosshair, plus markers for enemies and the station. Anything off screen gets
## an arrow at the edge, because space has no landmarks to find your way by.

const ENEMY_COLOR := Color(1.0, 0.35, 0.25, 0.9)
const STATION_COLOR := Color(0.4, 0.9, 1.0, 0.8)
const EDGE_MARGIN := 40.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var camera = get_viewport().get_camera_3d()
	var ship = get_tree().get_first_node_in_group("player_ship")
	if not camera or not ship:
		return
	for station in get_tree().get_nodes_in_group("home_station"):
		_draw_marker(camera, ship, station, STATION_COLOR, 16.0)
	for unit in get_tree().get_nodes_in_group("swarm"):
		_draw_marker(camera, ship, unit, ENEMY_COLOR, 11.0)
	if ship.is_piloting() and ship.is_alive():
		_draw_crosshair()

func _draw_crosshair() -> void:
	var c = size / 2.0
	var color = Color(0.7, 1.0, 1.0, 0.8)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + dir * 6.0, c + dir * 14.0, color, 2.0)
	draw_circle(c, 1.5, color)

func _draw_marker(camera: Camera3D, ship: Node3D, node: Node3D, color: Color, radius: float) -> void:
	var middle = size / 2.0
	var pos = camera.unproject_position(node.global_position)
	var behind = camera.is_position_behind(node.global_position)
	if not behind and Rect2(Vector2.ZERO, size).grow(-EDGE_MARGIN).has_point(pos):
		draw_rect(Rect2(pos - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), color, false, 1.5)
		var dist = "%d" % ship.global_position.distance_to(node.global_position)
		draw_string(get_theme_default_font(), pos + Vector2(radius + 4.0, 5.0), dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
		return

	# Points behind the camera project mirrored, so flip them back.
	var dir = (middle - pos if behind else pos - middle).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	var half = middle - Vector2.ONE * EDGE_MARGIN
	var reach = minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var tip = middle + dir * reach
	var side = dir.orthogonal() * 7.0
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 16.0 + side, tip - dir * 16.0 - side]), color)
