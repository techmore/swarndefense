extends RefCounted

## Short-lived combat visuals. Everything frees itself when its tween ends.

## Brightness above 1 is what makes the bloom pick it up.
static func glow_material(color: Color, brightness: float = 3.0) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(color.r * brightness, color.g * brightness, color.b * brightness, color.a)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat

## A soft round billboard, used for every particle.
static func particle_mesh(size: float) -> QuadMesh:
	var falloff = Gradient.new()
	falloff.set_color(0, Color.WHITE)
	falloff.set_color(1, Color(1, 1, 1, 0))
	var tex = GradientTexture2D.new()
	tex.gradient = falloff
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat = glow_material(Color.WHITE, 2.5)
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	var quad = QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = mat
	return quad

static func _burst(parent: Node, pos: Vector3, color: Color, count: int, speed: float, size: float, life: float) -> void:
	var p = CPUParticles3D.new()
	p.mesh = particle_mesh(size)
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.2
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.5
	p.damping_max = speed
	p.scale_amount_min = 0.4
	var ramp = Gradient.new()
	ramp.set_color(0, color.lerp(Color.WHITE, 0.6))
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.35, color)
	p.color_ramp = ramp
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)

static func sparks(parent: Node, pos: Vector3, color: Color) -> void:
	_burst(parent, pos, color, 10, 22.0, 0.5, 0.3)

## Stretch a unit box between two points.
static func span(node: Node3D, from: Vector3, to: Vector3, width: float) -> void:
	var length = from.distance_to(to)
	if length < 0.01:
		return
	node.global_transform = Transform3D(
		facing((to - from) / length) * Basis.from_scale(Vector3(width, width, length)),
		(from + to) * 0.5)

## A basis whose -Z points along dir, safe for straight up and down.
static func facing(dir: Vector3) -> Basis:
	var up = Vector3.RIGHT if absf(dir.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	return Basis.looking_at(dir, up)

static func tracer(parent: Node, from: Vector3, to: Vector3, color: Color) -> void:
	var mi = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var mat = glow_material(color)
	mi.material_override = mat
	parent.add_child(mi)
	span(mi, from, to, 0.2)
	var tw = mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2)
	tw.tween_callback(mi.queue_free)

static func explosion(parent: Node, pos: Vector3, size: float = 4.0) -> void:
	_burst(parent, pos, Color(1.0, 0.45, 0.12), 36, size * 3.5, size * 0.45, 0.8)
	_burst(parent, pos, Color(1.0, 0.8, 0.4), 24, size * 8.0, size * 0.08, 1.0)

	# An expanding ring reads as a shockwave from any angle.
	var ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	ring.mesh = torus
	var mat = glow_material(Color(1.0, 0.6, 0.3, 0.8), 2.0)
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = pos
	ring.rotation = Vector3(randf() * TAU, 0, randf() * TAU)

	var flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.6, 0.3)
	flash.light_energy = 8.0
	flash.omni_range = size * 8.0
	ring.add_child(flash)

	var tw = ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * size * 1.6, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_property(flash, "light_energy", 0.0, 0.4)
	tw.chain().tween_callback(ring.queue_free)
