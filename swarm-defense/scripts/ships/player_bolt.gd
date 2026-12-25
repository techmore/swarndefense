extends MeshInstance3D

## A fast cannon shot. It checks the whole path it covered each frame, because
## at this speed a physics overlap would skip straight through small targets.

const Effects = preload("res://scripts/utils/effects.gd")
const SPEED := 320.0
const LIFETIME := 0.7

signal hit_enemy(killed: bool)

var damage: float = 12.0
var direction: Vector3 = Vector3.FORWARD
var _age: float = 0.0

static var _shared_mesh: BoxMesh

func _ready() -> void:
	if not _shared_mesh:
		_shared_mesh = BoxMesh.new()
		_shared_mesh.size = Vector3(0.12, 0.12, 5.0)
		_shared_mesh.material = Effects.glow_material(Color(0.35, 0.9, 1.0), 5.0)
	mesh = _shared_mesh
	cast_shadow = SHADOW_CASTING_SETTING_OFF

func launch(from: Vector3, dir: Vector3) -> void:
	direction = dir
	global_transform = Transform3D(Effects.facing(dir), from)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	var from = global_position
	var to = from + direction * SPEED * delta
	for unit in get_tree().get_nodes_in_group("swarm"):
		var closest = Geometry3D.get_closest_point_to_segment(unit.global_position, from, to)
		if closest.distance_to(unit.global_position) <= unit.hit_radius() + 0.6:
			unit.take_damage(damage, self)
			hit_enemy.emit(unit.health <= 0.0)
			Effects.sparks(get_parent(), closest, Color(0.5, 0.95, 1.0))
			queue_free()
			return
	global_position = to
