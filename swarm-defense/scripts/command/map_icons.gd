extends Control

## Screen-space map symbols, drawn over the 3D view. Also handles picking.

var world: Node3D
var hud: CanvasLayer

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _on_screen(pos: Vector3) -> Variant:
	var cam = world.camera
	if cam.is_position_behind(pos):
		return null
	return cam.unproject_position(pos)

func pick_ship(point: Vector2) -> int:
	for i in world.ships.size():
		var ship = world.ships[i]
		if ship["state"] in ["away", "lost"]:
			continue
		var at = _on_screen(ship["pos"])
		if at != null and at.distance_to(point) < 26.0:
			return i
	return -1

func pick_cluster(point: Vector2) -> Variant:
	var best = null
	var best_dist = 60.0
	for c in world.swarm.clusters:
		var at = _on_screen(c["pos"])
		if at != null and at.distance_to(point) < best_dist:
			best_dist = at.distance_to(point)
			best = c["pos"]
	return best

func _draw() -> void:
	if world.over:
		return
	var font = hud.font
	var close = world.camera.distance < 30.0
	for i in world.ships.size():
		var ship = world.ships[i]
		if ship["state"] in ["away", "lost"]:
			continue
		var at = _on_screen(ship["pos"])
		if at == null:
			continue
		var color = {"ready": hud.TEAL, "charging": hud.AMBER}.get(ship["state"], Color(0.72, 0.7, 0.85))
		if not close:
			_ship_symbol(at, color)
		if i == hud.selected_ship:
			_brackets(at, 20.0, color)
		draw_string(font, at + Vector2(18, -8), ship["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
		if ship["charge"] > 0.0:
			draw_rect(Rect2(at + Vector2(18, -4), Vector2(46, 4)), Color(color, 0.25))
			draw_rect(Rect2(at + Vector2(18, -4), Vector2(46.0 * ship["charge"] / world.charge_needed, 4)), color)
		if ship["hull"] < 100.0:
			draw_rect(Rect2(at + Vector2(18, 2), Vector2(46.0 * ship["hull"] / 100.0, 3)), hud.RED)

	for rock in world.asteroids:
		var at = _on_screen(rock["pos"])
		if at == null:
			continue
		var mined = rock["rig"] != null
		var color = hud.AMBER if mined else Color(0.55, 0.55, 0.6, 0.7)
		draw_polyline(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0), at + Vector2(0, -6)]), color, 1.5)
		draw_string(font, at + Vector2(11, 4), "%s%d" % ["RIG " if mined else "", rock["ore"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)

	var home = _on_screen(world.station["pos"])
	if home != null and not close:
		_station_symbol(home, hud.TEAL)
		draw_string(font, home + Vector2(18, -8), "STATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hud.TEAL)
	if home != null:
		_range_ring(world.station["pos"], world.TURRET_RANGE, Color(hud.RED, 0.45 if close or not world.swarm.groups.is_empty() else 0.15))

	if world.paint_target != null:
		var at = _on_screen(world.paint_target)
		if at != null:
			var r = 18.0 + sin(Time.get_ticks_msec() * 0.008) * 4.0
			draw_arc(at, r, 0, TAU, 32, hud.AMBER, 2.0)
			draw_arc(at, r * 0.5, 0, TAU, 24, hud.AMBER, 1.0)
	if world.queen != null and not world.queen_dead:
		var at = _on_screen(world.queen.global_position)
		if at != null and not close:
			_brackets(at, 34.0, hud.RED)
			draw_string(font, at + Vector2(40, 4), "QUEEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, hud.RED)
	_swarm_tags(font)
	_warning_arrow(font)

## Name the special types once each, at their largest group.
func _swarm_tags(font: Font) -> void:
	var largest = {}
	for g in world.swarm.groups:
		if g.type != "drifter" and g.count > 12 and g.low.is_finite() and (not largest.has(g.type) or g.count > largest[g.type].count):
			largest[g.type] = g
	for type in largest:
		var at = _on_screen(largest[type].pos[0])
		if at != null:
			var info = world.Swarm.TYPES[type]
			var tint = info["tint"].lightened(0.3)
			draw_line(at, at + Vector2(16, -16), tint, 1.0)
			draw_string_outline(font, at + Vector2(19, -16), info["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 5, Color(0, 0, 0, 0.8))
			draw_string(font, at + Vector2(19, -16), info["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tint)

## Where the next wave comes from, shown in the last half minute.
func _warning_arrow(font: Font) -> void:
	if world.next_wave > 30.0 or world.queen != null:
		return
	var middle = size / 2.0
	var from = _on_screen(world.next_direction * 100.0)
	var to = _on_screen(Vector3.ZERO)
	if from == null or to == null:
		return
	var dir = (from - to).normalized()
	var tip = (middle + dir * minf(size.x, size.y) * 0.36)
	var blink = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	for k in 3:
		var p = tip + dir * k * 12.0
		var side = dir.orthogonal() * 9.0
		draw_polyline(PackedVector2Array([p + dir * 8.0 + side, p, p + dir * 8.0 - side]), Color(hud.RED, 0.35 + 0.65 * blink), 2.5)
	draw_string(font, tip + dir * 52.0 - Vector2(30, 0), "INBOUND %ds" % ceili(world.next_wave), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, hud.RED)

func _range_ring(center: Vector3, radius: float, color: Color) -> void:
	var at = _on_screen(center)
	var edge = _on_screen(center + world.camera.global_basis.x * radius)
	if at != null and edge != null:
		draw_arc(at, at.distance_to(edge), 0, TAU, 96, color, 1.2)

func _ship_symbol(at: Vector2, color: Color) -> void:
	var points = [Vector2(0, -10), Vector2(5, -2), Vector2(9, 8), Vector2(3, 5), Vector2(0, 9), Vector2(-3, 5), Vector2(-9, 8), Vector2(-5, -2), Vector2(0, -10)]
	var out = PackedVector2Array()
	for p in points:
		out.append(at + p)
	draw_colored_polygon(out.slice(0, 8), Color(0, 0, 0, 0.7))
	draw_polyline(out, color, 1.8)

func _station_symbol(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), color, false, 1.8)
	for side in [-1.0, 1.0]:
		draw_line(at + Vector2(side * 4, 0), at + Vector2(side * 7, 0), color, 1.8)
		draw_rect(Rect2(at + Vector2(side * 10 - 3, -8), Vector2(6, 16)), color, false, 1.8)

func _brackets(at: Vector2, r: float, color: Color) -> void:
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner = at + Vector2(sx, sy) * r
			draw_polyline(PackedVector2Array([corner - Vector2(sx * 7, 0), corner, corner - Vector2(0, sy * 7)]), color, 1.8)
