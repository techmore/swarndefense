extends Node3D

const Effects = preload("res://scripts/utils/effects.gd")

## Stats per unit type. "reach" is how close it gets before it starts attacking,
## "size" is how long the model is in world units.
const TYPES := {
	"scout": {"health": 30.0, "speed": 1.0, "damage": 5.0, "reach": 14.0, "size": 3.5, "drop": {"metal": 10, "crystal": 3}},
	"fighter": {"health": 60.0, "speed": 0.9, "damage": 8.0, "reach": 30.0, "size": 5.0, "drop": {"metal": 20, "crystal": 8}},
	"tank": {"health": 180.0, "speed": 0.55, "damage": 25.0, "reach": 20.0, "size": 9.0, "drop": {"metal": 50, "crystal": 20}},
}
const ATTACK_INTERVAL := 1.0
const PLAYER_AGGRO_RANGE := 60.0

var team: int = 1
var health: float = 30.0
var speed: float = 12.0
var contact_damage: float = 5.0
var attack_reach: float = 6.0
var body_size: float = 3.5
var resource_drop: Dictionary = {"metal": 10, "crystal": 3}
var max_health: float = 30.0
var _attack_cooldown: float = 0.0
var _weave_phase: float = randf() * TAU
var _age: float = 0.0
var _retarget_timer: float = 0.0
var velocity: Vector3 = Vector3.ZERO
var _target: Node3D = null

signal killed(unit: Node)

static var _model_paths: Array[String] = [
	"res://assets/quaternius/aliens/Alien_Cyclop.gltf",
	"res://assets/quaternius/aliens/Alien_Oculichrysalis.gltf",
	"res://assets/quaternius/aliens/Alien_Scolitex.gltf",
	"res://assets/quaternius/ships/Omen.gltf",
	"res://assets/quaternius/ships/Insurgent.gltf",
]

## Call before adding the unit to the tree. base_speed is the wave's speed.
func setup_type(type: String, base_speed: float) -> void:
	var stats = TYPES[type]
	health = stats["health"]
	speed = base_speed * stats["speed"]
	contact_damage = stats["damage"]
	attack_reach = stats["reach"]
	body_size = stats["size"]
	resource_drop = stats["drop"]

func _ready() -> void:
	add_to_group("swarm")
	max_health = health
	_setup_hitbox()
	_load_model()

func _setup_hitbox() -> void:
	var area = Area3D.new()
	area.name = "Hitbox"
	var coll = CollisionShape3D.new()
	var shape = SphereShape3D.new()
	shape.radius = hit_radius()
	coll.shape = shape
	area.add_child(coll)
	add_child(area)

func _load_model() -> void:
	var idx = randi() % _model_paths.size()
	var path = _model_paths[idx]
	var scene = load(path) as PackedScene
	if not scene:
		_generate_fallback_mesh()
		return
	var instance = scene.instantiate() as Node3D
	if instance:
		instance.name = "SwarmModel"
		add_child(instance)
		# The models come in very different sizes, so fit each to the unit's size.
		var longest = _model_length(instance)
		if longest > 0.0:
			instance.scale = Vector3.ONE * body_size / longest

func hit_radius() -> float:
	return body_size * 0.45

func _model_length(model: Node3D) -> float:
	var bounds = AABB()
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var box = (model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds.get_longest_axis_size()

func _generate_fallback_mesh() -> void:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.15, 0.1)
	mat.metallic = 0.3
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.2, 0.1) * 0.8

	var bodies = 5
	for i in range(bodies):
		var sphere = MeshInstance3D.new()
		sphere.mesh = SphereMesh.new()
		sphere.mesh.radius = 0.3 + randf() * 0.3
		sphere.mesh.height = sphere.mesh.radius * 2.0
		sphere.mesh.rings = 2
		sphere.mesh.radial_segments = 6
		var a = randf() * TAU
		var r = 0.5 + randf() * 0.5
		sphere.position = Vector3(cos(a) * r, (randf() - 0.5) * 0.5, sin(a) * r)
		sphere.material_override = mat
		add_child(sphere)

	var core_mat = StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.3, 0.15)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.4, 0.2) * 1.5
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var core = MeshInstance3D.new()
	core.mesh = SphereMesh.new()
	core.mesh.radius = 0.25
	core.mesh.height = 0.5
	core.mesh.rings = 2
	core.mesh.radial_segments = 8
	core.material_override = core_mat
	core.position = Vector3.ZERO
	add_child(core)

func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_retarget_timer -= delta
	if _retarget_timer <= 0.0 or not _is_attackable(_target):
		_retarget_timer = 0.5
		_find_target()

	velocity = Vector3.ZERO
	if _target:
		var to_target = _target.global_position - global_position
		var dist = to_target.length()
		if dist > 0.01:
			global_basis = Effects.facing(to_target / dist)
		if dist > attack_reach:
			var forward = to_target / dist
			velocity = forward * speed
			# Weave on the way in, and straighten out for the attack.
			_age += delta
			var side = Effects.facing(forward)
			var sway = side.x * sin(_age * 1.6 + _weave_phase) + side.y * cos(_age * 1.1 + _weave_phase) * 0.6
			velocity += sway * speed * 0.45 * clampf((dist - attack_reach) / 60.0, 0.0, 1.0)
		elif _attack_cooldown <= 0.0:
			_attack()
	velocity += _separation()
	global_position += velocity * delta

func _attack() -> void:
	_attack_cooldown = ATTACK_INTERVAL
	Effects.tracer(get_parent(), global_position, _target.global_position, Color(1.0, 0.25, 0.15))
	AudioManager.play("enemy_shot", global_position)
	_target.take_damage(contact_damage, self)

## A gentle push away from close neighbours, so a wave does not merge into one blob.
func _separation() -> Vector3:
	var push = Vector3.ZERO
	for other in get_tree().get_nodes_in_group("swarm"):
		if other == self:
			continue
		var away = global_position - other.global_position
		var d = away.length()
		if d > 0.01 and d < 4.0:
			push += away / d * (4.0 - d)
	return push.limit_length(speed * 0.5)

func _is_attackable(node) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	return not node.has_method("is_alive") or node.is_alive()

## Nearest building at any distance, or the player if they come close. An
## unlimited range matters: a unit with no target would stall the wave forever.
func _find_target() -> void:
	_target = null
	var nearest_dist = INF
	for b in get_tree().get_nodes_in_group("buildings"):
		var d = global_position.distance_to(b.global_position)
		if d < nearest_dist and _is_attackable(b):
			nearest_dist = d
			_target = b
	for ship in get_tree().get_nodes_in_group("player_ship"):
		var d = global_position.distance_to(ship.global_position)
		if d < minf(nearest_dist, PLAYER_AGGRO_RANGE) and _is_attackable(ship):
			nearest_dist = d
			_target = ship

func take_damage(amount: float, attacker: Node = null) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health <= 0:
		_die()

func _die() -> void:
	for rtype in resource_drop:
		EconomyManager.add_resource(rtype, resource_drop[rtype], "swarm_kill")
	Effects.explosion(get_parent(), global_position, 4.0 + body_size)
	AudioManager.play("explosion", global_position)
	killed.emit(self)
	queue_free()
