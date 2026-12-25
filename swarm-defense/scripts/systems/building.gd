class_name Building
extends Node3D

const Effects = preload("res://scripts/utils/effects.gd")

@export var building_name: String = "Building"
@export var resource_costs: Dictionary = {"metal": 50}
@export var power_consumption: float = 0.0
@export var power_generation: float = 0.0
@export var max_health: float = 100.0
@export var snap_offset: float = 3.0

var health: float
var is_placed: bool = false
## True for the see-through placement preview, which must not act as a building.
var is_ghost: bool = false

signal building_destroyed(building: Building)

func _ready() -> void:
	health = max_health
	if not is_ghost:
		add_to_group("buildings")

func take_damage(amount: float, attacker: Node = null) -> void:
	if health <= 0.0:
		return
	health = max(health - amount, 0.0)
	if health <= 0.0:
		destroy()

func destroy() -> void:
	Effects.explosion(get_parent(), global_position, 12.0)
	AudioManager.play("explosion", global_position)
	building_destroyed.emit(self)
	queue_free()

## Buildings live under the building manager, which tracks the power grid.
func has_power() -> bool:
	var manager = get_parent()
	return not manager or not manager.has_method("has_power_for") or manager.has_power_for(building_name)

func get_health_percent() -> float:
	return clamp(health / max_health, 0.0, 1.0)

func load_gltf_mesh(path: String, scale: Vector3 = Vector3.ONE) -> Node3D:
	var scene = load(path) as PackedScene
	if not scene:
		return null
	var instance = scene.instantiate() as Node3D
	if instance:
		instance.scale = scale
	return instance as Node3D

func get_snap_position(global_hit: Vector3) -> Vector3:
	return global_position

func get_snap_rotation() -> float:
	var buildings = get_tree().get_nodes_in_group("buildings")
	var nearest: Node3D = null
	var nearest_dist = snap_offset * 2.0

	for b in buildings:
		if b == self:
			continue
		var d = global_position.distance_to(b.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = b

	if nearest:
		var dir = global_position - nearest.global_position
		return atan2(dir.x, dir.z)

	return rotation.y
