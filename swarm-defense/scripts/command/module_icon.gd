extends Control

## Line icons for modules, stars and stats, drawn in code.

var type: String = ""
var color: Color = Color.WHITE

static func make(icon_type: String, icon_color: Color, icon_size: float) -> Control:
	var icon = load("res://scripts/command/module_icon.gd").new()
	icon.type = icon_type
	icon.color = icon_color
	icon.custom_minimum_size = Vector2.ONE * icon_size
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon

func _draw() -> void:
	draw_icon(self, type, size / 2.0, minf(size.x, size.y) / 2.0, color)

## Shapes live in a -1 to 1 square.
static func draw_icon(on: CanvasItem, icon: String, at: Vector2, r: float, tint: Color) -> void:
	var w = maxf(r * 0.13, 1.3)
	var line = func(points: Array) -> void:
		var out = PackedVector2Array()
		for i in range(0, points.size(), 2):
			out.append(at + Vector2(points[i], points[i + 1]) * r)
		on.draw_polyline(out, tint, w, true)
	var ring = func(x: float, y: float, radius: float) -> void:
		on.draw_arc(at + Vector2(x, y) * r, radius * r, 0, TAU, 28, tint, w, true)
	match icon:
		"solar":
			line.call([-0.9, -0.55, -0.15, -0.55, -0.15, 0.55, -0.9, 0.55, -0.9, -0.55])
			line.call([0.9, -0.55, 0.15, -0.55, 0.15, 0.55, 0.9, 0.55, 0.9, -0.55])
			for x in [-0.52, 0.52]:
				line.call([x, -0.55, x, 0.55])
			line.call([-0.9, 0, 0.9, 0])
		"battery":
			line.call([-0.8, -0.45, 0.65, -0.45, 0.65, 0.45, -0.8, 0.45, -0.8, -0.45])
			line.call([0.85, -0.18, 0.85, 0.18])
			line.call([0.1, -0.28, -0.2, 0.05, 0.08, 0.05, -0.18, 0.3])
		"shield":
			line.call([0, -0.85, 0.7, -0.55, 0.6, 0.25, 0, 0.85, -0.6, 0.25, -0.7, -0.55, 0, -0.85])
		"rig":
			line.call([-0.6, 0.85, 0, -0.75, 0.6, 0.85])
			line.call([-0.36, 0.2, 0.36, 0.2])
			line.call([0, -0.75, 0, 0.85])
		"refinery":
			line.call([-0.75, 0.8, -0.55, -0.3, 0.55, -0.3, 0.75, 0.8, -0.75, 0.8])
			line.call([-0.25, 0.8, -0.25, 0.3, 0.25, 0.3, 0.25, 0.8])
			line.call([0.25, -0.3, 0.25, -0.85])
			line.call([-0.25, -0.3, -0.25, -0.65])
		"factory":
			line.call([-0.85, 0.75, -0.85, -0.4, -0.3, 0.0, -0.3, -0.4, 0.25, 0.0, 0.25, -0.75, 0.85, -0.75, 0.85, 0.75, -0.85, 0.75])
			line.call([-0.45, 0.4, 0.45, 0.4])
		"turret":
			line.call([-0.7, 0.75, -0.45, 0.15, 0.45, 0.15, 0.7, 0.75, -0.7, 0.75])
			line.call([-0.2, 0.15, -0.2, -0.8])
			line.call([0.2, 0.15, 0.2, -0.8])
		"launcher":
			line.call([0, -0.9, 0.28, -0.4, 0.28, 0.45, -0.28, 0.45, -0.28, -0.4, 0, -0.9])
			line.call([-0.28, 0.1, -0.62, 0.65, -0.28, 0.45])
			line.call([0.28, 0.1, 0.62, 0.65, 0.28, 0.45])
		"flak":
			ring.call(0.0, 0.0, 0.28)
			for k in 8:
				var d = Vector2.RIGHT.rotated(TAU * k / 8.0)
				line.call([d.x * 0.5, d.y * 0.5, d.x * 0.88, d.y * 0.88])
		"laser":
			ring.call(-0.5, 0.5, 0.3)
			line.call([-0.28, 0.28, 0.85, -0.85])
			line.call([0.45, -0.85, 0.85, -0.85, 0.85, -0.45])
		"railgun":
			line.call([-0.85, -0.2, 0.9, -0.2])
			line.call([-0.85, 0.2, 0.9, 0.2])
			for x in [-0.55, -0.1, 0.35]:
				line.call([x, -0.5, x, 0.5])
		"drones":
			for o in [Vector2(0, -0.45), Vector2(-0.5, 0.4), Vector2(0.5, 0.4)]:
				line.call([o.x, o.y - 0.32, o.x + 0.32, o.y + 0.28, o.x, o.y + 0.1, o.x - 0.32, o.y + 0.28, o.x, o.y - 0.32])
		"star":
			on.draw_circle(at, r * 0.62, tint)
			on.draw_arc(at, r * 0.85, 0, TAU, 40, Color(tint, 0.35), w, true)
