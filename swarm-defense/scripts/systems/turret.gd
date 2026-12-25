class_name Turret
extends Building

const PROJECTILE_SPEED := 160.0

var targeting_range: float = 80.0
var damage: float = 15.0
var fire_rate: float = 0.5
var _cooldown: float = 0.0
var _barrel: MeshInstance3D
## Holds the gun and barrel, so both turn toward the target together.
var _head: Node3D
var _target: Node3D = null

func _ready() -> void:
	building_name = "Turret"
	resource_costs = {"metal": 200, "crystal": 100}
	power_consumption = 30.0
	max_health = 200.0
	snap_offset = 3.0
	super._ready()

	targeting_range = 80.0
	damage = 15.0
	fire_rate = 1.0

	build_mesh()
	add_collision()

func build_mesh() -> void:
	_head = Node3D.new()
	_head.position.y = 1.5
	add_child(_head)

	var base_model = load_gltf_mesh("res://assets/quaternius/megakit/columns/Column_Astra.gltf", Vector3.ONE * 0.6)
	if base_model:
		add_child(base_model)

	var platform = load_gltf_mesh("res://assets/quaternius/megakit/platforms/Platform_Round1.gltf", Vector3.ONE * 0.7)
	if platform:
		platform.position.y = 0.6
		add_child(platform)

	var gun = load_gltf_mesh("res://assets/quaternius/guns/AR_1.gltf", Vector3.ONE * 2.0)
	if gun:
		gun.position = Vector3(0, 0, -0.5)
		var r = gun.rotation_degrees
		r.y = 90.0
		gun.rotation_degrees = r

		_barrel = MeshInstance3D.new()
		var barrel_mesh = BoxMesh.new()
		barrel_mesh.size = Vector3(0.1, 0.1, 0.1)
		_barrel.mesh = barrel_mesh
		_barrel.position = Vector3(0, 0, -1.0)
		_head.add_child(_barrel)

		_head.add_child(gun)
	else:
		var barrel_mat = StandardMaterial3D.new()
		barrel_mat.albedo_color = Color(0.3, 0.3, 0.3)
		barrel_mat.metallic = 0.8
		barrel_mat.roughness = 0.2

		var barrel = CylinderMesh.new()
		barrel.top_radius = 0.1
		barrel.bottom_radius = 0.15
		barrel.height = 2.0
		barrel.radial_segments = 8
		barrel.material = barrel_mat

		_barrel = MeshInstance3D.new()
		_barrel.mesh = barrel
		_barrel.rotation.x = PI / 2.0
		_barrel.position = Vector3(0, 0, -1.0)
		_head.add_child(_barrel)

func add_collision() -> void:
	var coll = CollisionShape3D.new()
	var shape = CylinderShape3D.new()
	shape.radius = 1.5
	shape.height = 2.5
	coll.shape = shape
	add_child(coll)

func get_fire_point() -> Vector3:
	return _head.global_position - _head.global_basis.z * 1.8

func _process(delta: float) -> void:
	if not is_placed or not has_power():
		return
	_cooldown = max(_cooldown - delta, 0.0)
	_find_target()
	if _target:
		var dir = _lead_direction(_target)
		_head.global_basis = Effects.facing(dir).scaled(global_basis.get_scale())
		if _cooldown <= 0.0:
			_fire(dir)

func _find_target() -> void:
	if is_instance_valid(_target) and not _target.is_queued_for_deletion():
		if global_position.distance_to(_target.global_position) <= targeting_range:
			return
	_target = null
	var nearest_dist = targeting_range
	for s in get_tree().get_nodes_in_group("swarm"):
		if s.is_queued_for_deletion():
			continue
		var d = global_position.distance_to(s.global_position)
		if d < nearest_dist:
			nearest_dist = d
			_target = s

## Aim where the target will be when the shot arrives, not where it is now.
func _lead_direction(target: Node3D) -> Vector3:
	var from = _head.global_position
	var travel = from.distance_to(target.global_position) / PROJECTILE_SPEED
	var predicted = target.global_position + target.velocity * travel
	return (predicted - from).normalized()

func _fire(dir: Vector3) -> void:
	_cooldown = 1.0 / fire_rate
	AudioManager.play("turret", global_position, -4.0)
	var proj = Projectile.new()
	proj.damage = damage
	proj.speed = PROJECTILE_SPEED
	get_tree().current_scene.add_child(proj)
	proj.setup(get_fire_point(), dir, "buildings")
