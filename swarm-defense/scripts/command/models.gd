extends RefCounted

## Ships and station modules built from simple shapes, so they need no asset files.

static var _hull: ShaderMaterial
static var _dark: ShaderMaterial
static var _panel: ShaderMaterial
static var _gold: StandardMaterial3D
static var _lights: Dictionary = {}

static func _setup() -> void:
	if _hull:
		return
	_hull = _plating(Color(0.86, 0.82, 0.76), 7.0, 0.1)
	_dark = _plating(Color(0.34, 0.36, 0.42), 9.0, 0.03)
	_panel = ShaderMaterial.new()
	_panel.shader = load("res://scripts/shaders/solar.gdshader")
	_gold = StandardMaterial3D.new()
	_gold.albedo_color = Color(0.95, 0.6, 0.22)
	_gold.roughness = 0.35
	_gold.emission_enabled = true
	_gold.emission = Color(0.12, 0.06, 0.01)

static func _plating(tint: Color, plates: float, lit: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = load("res://scripts/shaders/hull.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("plates", plates)
	m.set_shader_parameter("lit", lit)
	return m

static func _light(color: Color) -> StandardMaterial3D:
	if not _lights.has(color):
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(color.r * 1.35, color.g * 1.35, color.b * 1.35)
		_lights[color] = m
	return _lights[color]

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _tube(parent: Node3D, radius: float, length: float, pos: Vector3, mat: Material, along_z: bool = false) -> void:
	var mi = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 20
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if along_z:
		mi.rotation.x = PI / 2.0
	parent.add_child(mi)

const AMBER := Color(1.0, 0.62, 0.18)
const RED := Color(1.0, 0.15, 0.12)
const BLUE := Color(0.3, 0.7, 1.0)
const TEAL := Color(0.3, 1.0, 0.75)

static func _cone(parent: Node3D, bottom: float, top: float, length: float, pos: Vector3, mat: Material) -> void:
	_tube(parent, bottom, length, pos, mat)
	(parent.get_child(-1).mesh as CylinderMesh).top_radius = top

static func _ring(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material) -> void:
	var mi = MeshInstance3D.new()
	var mesh = TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 64
	mesh.ring_segments = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

static func _ball(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> void:
	var mi = MeshInstance3D.new()
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

static func _bar(parent: Node3D, from: Vector3, to: Vector3, thick: float, mat: Material) -> void:
	var mi = _box(parent, Vector3(thick, thick, maxf(from.distance_to(to), 0.01)), (from + to) * 0.5, mat)
	mi.basis = preload("res://scripts/utils/effects.gd").facing((to - from).normalized())

## The part of a weapon that turns to face its target, pointing along -Z.
static func _head(parent: Node3D, height: float) -> Node3D:
	var head = Node3D.new()
	head.name = "Head"
	head.position.y = height
	parent.add_child(head)
	return head

static func module(type: String) -> Node3D:
	_setup()
	var n = Node3D.new()
	if type in ["turret", "flak", "laser", "railgun"]:
		_cone(n, 0.26, 0.2, 0.16, Vector3.ZERO, _dark)
		_ring(n, 0.17, 0.23, Vector3(0, 0.09, 0), _gold)
	match type:
		"solar":
			_bar(n, Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), 0.05, _gold)
			for z in [-0.24, 0.24]:
				for k in 3:
					_box(n, Vector3(0.62, 0.015, 0.42), Vector3(-0.68 + k * 0.68, 0, z), _panel)
			for x in [-1.04, 1.04]:
				_bar(n, Vector3(x, 0, -0.46), Vector3(x, 0, 0.46), 0.03, _gold)
			n.rotation.x = -0.35
		"battery":
			for k in 3:
				var a = TAU * k / 3.0
				var at = Vector3(cos(a), 0, sin(a)) * 0.15
				_tube(n, 0.12, 0.42, at, _hull)
				_tube(n, 0.125, 0.05, at + Vector3(0, 0.08, 0), _light(BLUE))
				_tube(n, 0.125, 0.05, at - Vector3(0, 0.08, 0), _light(BLUE))
		"refinery":
			for x in [-0.14, 0.14]:
				_tube(n, 0.13, 0.44, Vector3(x, 0, 0), _dark)
				_ring(n, 0.11, 0.15, Vector3(x, 0.2, 0), _gold)
			_box(n, Vector3(0.2, 0.2, 0.3), Vector3(0, -0.06, 0), _light(Color(1.0, 0.35, 0.08)))
			_tube(n, 0.04, 0.35, Vector3(0, 0.3, 0), _hull)
		"factory":
			_box(n, Vector3(0.46, 0.3, 0.36), Vector3.ZERO, _hull)
			for x in [-0.14, 0.0, 0.14]:
				_box(n, Vector3(0.09, 0.09, 0.37), Vector3(x, 0.02, 0), _light(AMBER))
				_box(n, Vector3(0.1, 0.1, 0.3), Vector3(x, 0.18, 0), _dark).rotation.z = 0.5
			_box(n, Vector3(0.6, 0.03, 0.12), Vector3(0, -0.14, 0.22), _gold)
		"shield":
			_tube(n, 0.16, 0.2, Vector3(0, -0.15, 0), _dark)
			_ball(n, 0.17, Vector3(0, 0.1, 0), _light(BLUE))
			_ring(n, 0.22, 0.27, Vector3(0, 0.1, 0), _gold)
			_ring(n, 0.22, 0.27, Vector3(0, 0.1, 0), _gold)
			n.get_child(-1).rotation.x = PI / 2.0
		"launcher":
			_box(n, Vector3(0.5, 0.26, 0.5), Vector3.ZERO, _hull)
			_box(n, Vector3(0.52, 0.04, 0.52), Vector3(0, -0.06, 0), _light(AMBER))
			for x in [-0.14, 0.14]:
				for z in [-0.14, 0.14]:
					_tube(n, 0.1, 0.16, Vector3(x, 0.18, z), _dark)
					_cone(n, 0.06, 0.01, 0.16, Vector3(x, 0.26, z), _light(RED))
		"turret":
			var h = _head(n, 0.2)
			_box(h, Vector3(0.26, 0.16, 0.28), Vector3.ZERO, _hull)
			for x in [-0.07, 0.07]:
				_tube(h, 0.025, 0.46, Vector3(x, 0.02, -0.32), _dark, true)
			_box(h, Vector3(0.1, 0.04, 0.04), Vector3(0, 0.1, 0.06), _light(AMBER))
		"flak":
			var h = _head(n, 0.22)
			_box(h, Vector3(0.36, 0.22, 0.3), Vector3.ZERO, _hull)
			for x in [-0.1, 0.1]:
				for y in [-0.05, 0.05]:
					_tube(h, 0.045, 0.26, Vector3(x, y, -0.24), _dark, true)
					_tube(h, 0.03, 0.27, Vector3(x, y, -0.24), _light(AMBER), true)
		"laser":
			var h = _head(n, 0.26)
			_tube(h, 0.13, 0.3, Vector3.ZERO, _hull, true)
			_tube(h, 0.09, 0.1, Vector3(0, 0, -0.19), _light(TEAL), true)
			for x in [-0.15, 0.15]:
				_box(h, Vector3(0.03, 0.24, 0.2), Vector3(x, 0, 0.06), _gold)
		"railgun":
			var h = _head(n, 0.24)
			_box(h, Vector3(0.2, 0.2, 0.4), Vector3(0, 0, 0.12), _hull)
			for x in [-0.055, 0.055]:
				_box(h, Vector3(0.04, 0.09, 1.1), Vector3(x, 0, -0.55), _dark)
			for k in 4:
				_box(h, Vector3(0.17, 0.12, 0.03), Vector3(0, 0, -0.2 - k * 0.24), _light(BLUE))
		"drones":
			_box(n, Vector3(0.56, 0.24, 0.5), Vector3.ZERO, _hull)
			for x in [-0.14, 0.14]:
				_box(n, Vector3(0.2, 0.12, 0.52), Vector3(x, 0, 0), _light(TEAL))
			_box(n, Vector3(0.6, 0.03, 0.7), Vector3(0, 0.13, 0), _dark)
	return n

## The station itself: a lit tower through a turning habitat ring. The ring is
## the child named "Ring". `top` and `bottom` are how far the spine must reach.
static func station_frame(top: float, bottom: float) -> Node3D:
	_setup()
	var n = Node3D.new()
	_tube(n, 0.34, 1.1, Vector3.ZERO, _hull)
	_cone(n, 0.34, 0.2, 0.3, Vector3(0, 0.7, 0), _dark)
	_cone(n, 0.2, 0.34, 0.3, Vector3(0, -0.7, 0), _dark)
	for y in [-0.45, 0.45]:
		_ring(n, 0.31, 0.39, Vector3(0, y, 0), _gold)
	for y in [-0.2, 0.2]:
		_tube(n, 0.345, 0.03, Vector3(0, y, 0), _light(AMBER))
	# Open truss above and below, with a mast light and a reactor at the ends.
	for part in [[0.8, top], [-0.8, bottom]]:
		var y0: float = part[0]
		var y1: float = part[1]
		var bays = maxi(roundi(absf(y1 - y0) / 0.3), 1)
		for c in 4:
			var a = Vector3(0.1 if c % 2 else -0.1, 0, 0.1 if c / 2 else -0.1)
			var b = Vector3(a.z, 0, -a.x)
			_bar(n, a + Vector3(0, y0, 0), a + Vector3(0, y1, 0), 0.028, _dark)
			for k in bays:
				_bar(n, a + Vector3(0, lerpf(y0, y1, float(k) / bays), 0), b + Vector3(0, lerpf(y0, y1, (k + 1.0) / bays), 0), 0.016, _gold)
	_tube(n, 0.02, 0.7, Vector3(0, top + 0.35, 0), _dark)
	_ball(n, 0.04, Vector3(0, top + 0.72, 0), _light(RED))
	_cone(n, 0.22, 0.12, 0.3, Vector3(0, bottom - 0.12, 0), _hull)
	_tube(n, 0.17, 0.04, Vector3(0, bottom - 0.29, 0), _light(BLUE))
	# Dish, off to one side.
	_bar(n, Vector3(0, top, 0), Vector3(0.3, top + 0.15, 0.3), 0.03, _dark)
	_cone(n, 0.04, 0.22, 0.1, Vector3(0.36, top + 0.22, 0.36), _hull)
	n.get_child(-1).rotation = Vector3(0.6, 0, -0.6)

	# Bridge windows, plating bands and small equipment on the tower.
	_tube(n, 0.36, 0.1, Vector3(0, 0.33, 0), _dark)
	for k in 10:
		var d = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10.0)
		_box(n, Vector3(0.02, 0.05, 0.14), d * 0.36 + Vector3(0, 0.33, 0), _light(AMBER)).rotation.y = -TAU * k / 10.0
		if k % 2:
			_box(n, Vector3(0.07, 0.24, 0.09), d * 0.35 + Vector3(0, 0.02, 0), _dark).rotation.y = -TAU * k / 10.0
	# Two docking arms with lit collars, and a shuttle parked at one of them.
	for side in [-1.0, 1.0]:
		var y = -0.95 * side
		_tube(n, 0.09, 0.6, Vector3(0, y, side * 0.4), _hull, true)
		_tube(n, 0.14, 0.08, Vector3(0, y, side * 0.72), _dark, true)
		_tube(n, 0.1, 0.09, Vector3(0, y, side * 0.725), _light(TEAL), true)
	_box(n, Vector3(0.16, 0.14, 0.42), Vector3(0, -0.95, 1.0), _hull)
	_box(n, Vector3(0.42, 0.02, 0.18), Vector3(0, -0.95, 1.08), _gold)
	_tube(n, 0.05, 0.05, Vector3(0, -0.95, 1.23), _light(BLUE), true)
	# Radiators glow faintly around the reactor.
	for k in 4:
		var fin = _box(n, Vector3(0.38, 0.5, 0.02), Vector3(0.36, bottom + 0.05, 0).rotated(Vector3.UP, TAU * k / 4.0 + 0.78), _dark)
		fin.rotation.y = TAU * k / 4.0 + 0.78
		var edge = _box(n, Vector3(0.02, 0.5, 0.03), Vector3(0.56, bottom + 0.05, 0).rotated(Vector3.UP, TAU * k / 4.0 + 0.78), _light(Color(0.9, 0.25, 0.08)))
		edge.rotation.y = TAU * k / 4.0 + 0.78
	var blink = Node3D.new()
	blink.name = "Blink"
	n.add_child(blink)
	for spot in [Vector3(0, top + 0.72, 0), Vector3(0.6, bottom + 0.32, 0), Vector3(-0.6, bottom + 0.32, 0), Vector3(0, 0.95, -0.85), Vector3(0, -0.8, 0.85)]:
		_ball(blink, 0.045, spot, _light(Color(2.5, 2.5, 2.5)))

	var ring = Node3D.new()
	ring.name = "Ring"
	n.add_child(ring)
	_ring(ring, 1.0, 1.26, Vector3.ZERO, _plating(Color(0.86, 0.82, 0.76), 7.0, 0.38))
	_ring(ring, 1.24, 1.275, Vector3.ZERO, _light(AMBER))
	for k in 6:
		var dir = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0)
		_bar(ring, dir * 0.33, dir * 1.02, 0.07, _hull if k % 2 else _dark)
		_box(ring, Vector3(0.2, 0.3, 0.2), dir * 1.13, _dark).rotation.y = -TAU * k / 6.0
		_ball(ring, 0.025, dir * 1.13 + Vector3(0, 0.17, 0), _light(RED if k % 2 else TEAL))
	return n

## A braced girder, for the arms that carry weapons.
static func truss(from: Vector3, to: Vector3) -> Node3D:
	_setup()
	var n = Node3D.new()
	var dir = (to - from).normalized()
	var side = dir.cross(Vector3.UP).normalized() * 0.07
	var start = from + dir * 0.3
	var end = to - Vector3(0, 0.1, 0)
	var rails = [side, -side, Vector3(0, -0.12, 0)]
	for r in rails:
		_bar(n, start + r, end + r, 0.024, _hull)
	for k in 5:
		var a = start.lerp(end, k / 5.0)
		var b = start.lerp(end, (k + 1) / 5.0)
		_bar(n, a + side, b - side, 0.014, _gold)
		_bar(n, a + (side if k % 2 else -side), b + rails[2], 0.014, _gold)
	return n

## An arm that holds a module away from the spine.
static func strut(from: Vector3, to: Vector3) -> Node3D:
	_setup()
	var n = Node3D.new()
	_bar(n, from, to, 0.055, _dark)
	_box(n, Vector3.ONE * 0.05, from.lerp(to, 0.7), _light(AMBER))
	return n

static func asteroid(size: float) -> Node3D:
	_setup()
	var n = Node3D.new()
	for k in 4:
		var mi = MeshInstance3D.new()
		var mesh = SphereMesh.new()
		mesh.radius = size * randf_range(0.45, 0.75)
		mesh.height = mesh.radius * randf_range(1.4, 2.0)
		mesh.radial_segments = 7
		mesh.rings = 4
		mi.mesh = mesh
		mi.material_override = _dark
		mi.position = Vector3(randfn(0, 0.3), randfn(0, 0.2), randfn(0, 0.3)) * size
		mi.rotation = Vector3(randf(), randf(), randf()) * TAU
		n.add_child(mi)
	return n

static func rig() -> Node3D:
	_setup()
	var n = Node3D.new()
	_box(n, Vector3(0.5, 0.25, 0.5), Vector3(0, 1.0, 0), _hull)
	_box(n, Vector3(0.52, 0.06, 0.52), Vector3(0, 1.0, 0), _light(AMBER))
	for x in [-0.3, 0.3]:
		_tube(n, 0.05, 0.9, Vector3(x, 0.6, 0), _dark)
	_tube(n, 0.04, 0.6, Vector3(0, 1.35, 0), _dark)
	return n

## The queen faces -Z. Metadata "joints" lists every arm segment to animate,
## and "skin" is the material that shows her mood.
static func queen() -> Node3D:
	_setup()
	var n = Node3D.new()
	var skin = ShaderMaterial.new()
	skin.shader = load("res://scripts/shaders/queen.gdshader")
	var eye = _light(Color(2.2, 1.2, 0.3))
	# Head, chest and a long swollen abdomen.
	for part in [[1.25, Vector3(0, 0.1, -2.6), Vector3(1.0, 0.75, 1.2)], [1.8, Vector3.ZERO, Vector3(1.0, 0.85, 1.15)], [2.3, Vector3(0, 0.2, 3.4), Vector3(1.0, 0.95, 1.5)], [1.2, Vector3(0, 0.4, 6.9), Vector3(0.9, 0.9, 1.6)]]:
		_ball(n, part[0], part[1], skin)
		n.get_child(-1).scale = part[2]
	for x in [-1.0, 1.0]:
		for k in 3:
			_ball(n, 0.2 - k * 0.04, Vector3(x * (0.45 + k * 0.25), 0.55 - k * 0.12, -3.75 + k * 0.28), eye)
		# Mandibles.
		_cone(n, 0.28, 0.02, 1.9, Vector3(x * 0.75, -0.4, -4.3), skin)
		n.get_child(-1).rotation = Vector3(-PI / 2.0, x * -0.35, 0)
	# A crown of spines, and egg sacs glowing along the abdomen.
	for k in 9:
		var a = (k - 4) * 0.34
		_cone(n, 0.2, 0.0, 2.6 - absf(k - 4) * 0.25, Vector3(sin(a) * 1.5, cos(a) * 1.5 + 0.4, -1.4), skin)
		n.get_child(-1).rotation = Vector3(0.55, 0, -a)
	for k in 14:
		var a = k * 2.4
		_ball(n, 0.38, Vector3(cos(a) * 2.1, 0.2 + sin(a) * 2.0, 1.9 + k * 0.27), _light(Color(1.0, 0.22, 0.1)))
	var joints = []
	for arm in 8:
		var side = -1.0 if arm % 2 else 1.0
		var parent: Node3D = Node3D.new()
		parent.position = Vector3(side * 1.3, -0.5, -1.2 + (arm / 2) * 0.9)
		parent.rotation = Vector3(0.5, side * -(1.0 + (arm / 2) * 0.35), 0)
		n.add_child(parent)
		for depth in 6:
			var joint = Node3D.new()
			joint.position.z = 0.0 if depth == 0 else -0.95
			parent.add_child(joint)
			_cone(joint, 0.26 - depth * 0.038, 0.22 - depth * 0.038, 1.0, Vector3(0, 0, -0.48), skin)
			joint.get_child(-1).rotation.x = -PI / 2.0
			joints.append({"node": joint, "arm": arm, "depth": depth})
			parent = joint
	n.set_meta("joints", joints)
	n.set_meta("skin", skin)
	return n

static func ark(variant: int) -> Node3D:
	_setup()
	var n = Node3D.new()
	_box(n, Vector3(0.3, 0.26, 1.7), Vector3.ZERO, _hull)
	_box(n, Vector3(0.18, 0.18, 0.5), Vector3(0, 0, -1.0), _dark)
	_box(n, Vector3(0.32, 0.03, 1.5), Vector3(0, -0.03, 0), _light(AMBER))
	_box(n, Vector3(0.18, 0.22, 0.34), Vector3(0, 0.22, 0.25), _hull)
	match variant:
		0:
			# Two cargo drums.
			for x in [-0.3, 0.3]:
				_tube(n, 0.16, 1.0, Vector3(x, 0, 0), _dark, true)
				_tube(n, 0.165, 0.05, Vector3(x, 0, -0.3), _light(BLUE), true)
		1:
			# A habitat ring.
			_ring(n, 0.42, 0.56, Vector3(0, 0, -0.2), _hull)
			n.get_child(-1).rotation.x = PI / 2.0
			for k in 3:
				var d = Vector3.UP.rotated(Vector3.BACK, TAU * k / 3.0)
				_bar(n, Vector3(0, 0, -0.2), Vector3(0, 0, -0.2) + d * 0.48, 0.05, _dark)
		2:
			# Swept wings.
			for x in [-1.0, 1.0]:
				_box(n, Vector3(0.7, 0.05, 0.4), Vector3(x * 0.42, 0, 0.35), _dark).rotation.y = -x * 0.45
				_box(n, Vector3(0.04, 0.2, 0.4), Vector3(x * 0.74, 0, 0.55), _gold)
	for x in [-0.12, 0.12]:
		_tube(n, 0.11, 0.2, Vector3(x, 0, 0.92), _dark, true)
		_tube(n, 0.08, 0.22, Vector3(x, 0, 0.94), _light(BLUE), true)
	return n
