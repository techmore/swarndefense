extends CharacterBody3D

const Effects = preload("res://scripts/utils/effects.gd")

## Chase camera position relative to the camera pivot.
const CHASE_OFFSET := Vector3(0, 3.0, 12.0)
const MOUSE_SENSITIVITY := 0.0025
const MINING_INTERVAL := 0.25
const CANNON_RANGE := 220.0
## Shots bend toward an enemy this close to the crosshair, in radians.
const AIM_ASSIST := 0.05
const PlayerBolt = preload("res://scripts/ships/player_bolt.gd")
const ROLL_LIMIT := 0.6
const SHIELD_REGEN_DELAY := 4.0
const DEPOSIT_RANGE := 60.0

signal hull_destroyed()
signal damaged()
signal shot_landed(killed: bool)
signal cargo_unloaded(amount: int)

@export var max_speed: float = 55.0
@export var max_boost_speed: float = 140.0
## How quickly the ship reaches the speed you ask for, and how quickly it stops.
@export var acceleration: float = 3.5
@export var braking: float = 4.5
@export var boost_drain: float = 12.0
@export var boost_regen: float = 6.0
@export var mining_range: float = 80.0
@export var mining_rate: int = 5
@export var cargo_capacity: int = 500
@export var max_hull: float = 100.0
@export var max_shield: float = 50.0
@export var shield_regen: float = 8.0
@export var cannon_damage: float = 12.0
@export var cannon_interval: float = 0.11
@export var respawn_time: float = 4.0

var _velocity: Vector3 = Vector3.ZERO
var _boost: float = 100.0
var _is_boosting: bool = false
var _mouse_captured: bool = false
## True for the third-person view, false for the free overview camera.
var _piloting: bool = false
var _hull: float = 100.0
var _shield: float = 50.0
var _since_hit: float = 100.0
var _respawn_timer: float = 0.0
var _mining_timer: float = 0.0
var _asteroid_field = null
var _cannon_timer: float = 0.0
var _cannon_side: float = 1.0
var _turn_rate: float = 0.0
var _shake: float = 0.0
var _tilt: Node3D = null
var _unload_timer: float = 0.0
var _throttle: float = 0.0
var _lateral_intensity: float = 0.0
var _cargo: Dictionary = {"metal": 0, "crystal": 0}
var _mining_active: bool = false
var _mining_hit: Vector3 = Vector3.ZERO
var _build_mode: bool = false
var _build_menu = null
var _building_manager = null
var _intro_locked: bool = false

@onready var camera_pivot: Node3D = $CameraPivot
var _ship_mesh: Node3D = null
@onready var thruster_main: GPUParticles3D = $ThrusterMain
@onready var thruster_left: GPUParticles3D = $ThrusterLeft
@onready var thruster_right: GPUParticles3D = $ThrusterRight
@onready var headlight: OmniLight3D = $Headlight
@onready var engine_accent_l: MeshInstance3D = $EngineAccentLeft
@onready var engine_accent_r: MeshInstance3D = $EngineAccentRight
@onready var mining_beam: MeshInstance3D = $MiningBeam

func _ready() -> void:
	add_to_group("player_ship")
	_hull = max_hull
	_shield = max_shield
	_setup_thrusters()
	_setup_beam()
	_load_ship_model()
	_tilt = Node3D.new()
	camera_pivot.add_child(_tilt)
	# Everything visible pitches with the view, so the nose points where you aim.
	for part in [thruster_main, thruster_left, thruster_right, headlight, engine_accent_l, engine_accent_r, _ship_mesh]:
		if part:
			part.reparent(_tilt)

## The world hands these over, so the ship does not depend on setup order.
func connect_to_world(building_manager: Node, build_menu: Node, asteroid_field: Node) -> void:
	_building_manager = building_manager
	_build_menu = build_menu
	_asteroid_field = asteroid_field
	_build_menu.building_selected.connect(_on_building_selected)
	_build_menu.menu_closed.connect(_on_build_menu_closed)

func _setup_beam() -> void:
	var mesh = BoxMesh.new()
	var mat = Effects.glow_material(Color(1.0, 0.65, 0.25), 4.0)
	mesh.material = mat
	mining_beam.mesh = mesh
	mining_beam.top_level = true
	mining_beam.visible = false

func _setup_thrusters() -> void:
	for t in [thruster_main, thruster_left, thruster_right]:
		if not t:
			continue
		var mat = ParticleProcessMaterial.new()
		mat.gravity = Vector3.ZERO
		mat.initial_velocity_min = 4.0
		mat.initial_velocity_max = 8.0
		mat.direction = Vector3.BACK
		mat.spread = 15.0
		mat.scale_min = 0.1
		mat.scale_max = 0.3
		mat.lifetime_randomness = 0.4
		mat.color = Color(0.3, 0.7, 1.0, 0.6)
		var ramp = GradientTexture1D.new()
		ramp.gradient = _make_flame_gradient()
		mat.color_ramp = ramp
		t.draw_pass_1 = Effects.particle_mesh(1.6)
		t.process_material = mat
		t.emitting = true

func _make_flame_gradient() -> Gradient:
	var g = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.4, 0.8, 1.0, 0.8),
		Color(0.1, 0.3, 0.8, 0.3),
		Color(0.0, 0.0, 0.1, 0.0)
	])
	return g

func _input(event: InputEvent) -> void:
	if _intro_locked or not is_alive():
		return
	if _build_menu and _build_menu.menu_active:
		return

	if event is InputEventMouseMotion and _mouse_captured:
		rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		_turn_rate = clampf(_turn_rate + event.relative.x * 0.004, -1.0, 1.0)
		camera_pivot.rotation.x = clampf(camera_pivot.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -PI * 0.45, PI * 0.45)
		return

	if _build_mode:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_confirm_build()
		elif event.is_action_pressed("build_menu") or event.is_action_pressed("ui_cancel") \
				or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			_cancel_build()
		return

	if event.is_action_pressed("build_menu"):
		if _build_menu:
			set_mouse_captured(false)
			_build_menu.show_menu()
		return
	if event.is_action_pressed("ui_cancel") and _piloting:
		set_piloting(false)

## Unhandled, so that clicking a HUD button does not also grab the mouse.
func _unhandled_input(event: InputEvent) -> void:
	if _intro_locked or _piloting or not is_alive():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		set_piloting(true)

func set_piloting(on: bool) -> void:
	_piloting = on
	set_mouse_captured(on)

func is_piloting() -> bool:
	return _piloting

func set_mouse_captured(on: bool) -> void:
	_mouse_captured = on
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE)

func _on_building_selected(building_type: Dictionary) -> void:
	if not _building_manager:
		return
	var scene = load(building_type["scene"]) as PackedScene
	if not scene:
		return
	_build_mode = true
	_building_manager.enter_build_mode(scene)

func _on_build_menu_closed() -> void:
	if is_alive():
		set_piloting(true)

func _confirm_build() -> void:
	if _building_manager and _building_manager.confirm_placement():
		_build_mode = false
		AudioManager.play("build")
	else:
		AudioManager.play("denied")

func _cancel_build() -> void:
	if _building_manager and _building_manager.is_in_build_mode():
		_building_manager.exit_build_mode()
	_build_mode = false

func is_building() -> bool:
	return _build_mode

func _physics_process(delta: float) -> void:
	if not is_alive():
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return

	_since_hit += delta
	if _since_hit >= SHIELD_REGEN_DELAY:
		_shield = minf(_shield + shield_regen * delta, max_shield)

	_handle_input(delta)
	_apply_movement(delta)
	_update_mining(delta)
	_update_thrusters()
	_update_tilt(delta)
	_auto_unload(delta)
	_cannon_timer = maxf(_cannon_timer - delta, 0.0)
	_shake = move_toward(_shake, 0.0, delta * 2.0)

	if _build_mode:
		_building_manager.update_ghost(get_view_transform().origin, get_aim_direction())

func _handle_input(delta: float) -> void:
	_throttle = 0.0
	_lateral_intensity = 0.0
	_is_boosting = false
	var wanted = Vector3.ZERO
	# In the overview, the movement keys pan the camera instead.
	if not _intro_locked and _piloting and _mouse_captured:
		var input = InputHandler.get_movement_vector()
		_is_boosting = Input.is_action_pressed("boost") and _boost > 0.0 and input != Vector3.ZERO
		_throttle = -input.z
		_lateral_intensity = Vector2(input.x, input.y).length()
		wanted = camera_pivot.global_basis * input * (max_boost_speed if _is_boosting else max_speed)

	# Steer toward the wanted velocity instead of piling up thrust: letting go of
	# the keys stops the ship, and turning turns the direction of travel too.
	var response = acceleration if wanted != Vector3.ZERO else braking
	_velocity = _velocity.lerp(wanted, 1.0 - exp(-response * delta))

func _apply_movement(delta: float) -> void:
	velocity = _velocity
	move_and_slide()
	for planet in get_tree().get_nodes_in_group("planets"):
		var away = global_position - planet.global_position
		var surface = planet.body_radius * 1.1
		if away.length() < surface:
			global_position = planet.global_position + away.normalized() * surface

	if _is_boosting:
		_boost = max(_boost - boost_drain * delta, 0.0)
	else:
		_boost = min(_boost + boost_regen * delta, 100.0)

## Bank into turns and lean with the thrust, so the ship feels like it has weight.
func _update_tilt(delta: float) -> void:
	_turn_rate = lerpf(_turn_rate, 0.0, 1.0 - exp(-6.0 * delta))
	var local_velocity = camera_pivot.global_basis.inverse() * _velocity / max_speed
	var roll = clampf(-_turn_rate - local_velocity.x * 0.35, -1.0, 1.0) * ROLL_LIMIT
	var wanted = Vector3(clampf(local_velocity.y * 0.2, -0.25, 0.25), -_turn_rate * 0.25, roll)
	_tilt.rotation = _tilt.rotation.lerp(wanted, 1.0 - exp(-9.0 * delta))

## Where the chase camera sits. Aiming uses this too, so whatever is under the
## crosshair is what gets hit.
func get_view_transform() -> Transform3D:
	return camera_pivot.global_transform.orthonormalized().translated_local(CHASE_OFFSET)

func get_aim_direction() -> Vector3:
	return -camera_pivot.global_basis.z.normalized()

func _update_mining(delta: float) -> void:
	_mining_active = false
	mining_beam.visible = false
	if not _build_mode and _mouse_captured and Input.is_action_pressed("primary_fire"):
		fire(delta)
	else:
		_mining_timer = 0.0
	AudioManager.set_loop("beam", 0.35 if _mining_active else 0.0)

## One trigger for both tools: mine a rock under the crosshair, otherwise shoot.
func fire(delta: float) -> void:
	var origin = get_view_transform().origin
	var dir = get_aim_direction()
	var target = find_aim_target()
	var rock = {}
	if not target and _asteroid_field:
		rock = _asteroid_field.raycast(origin, dir, mining_range + CHASE_OFFSET.length())
	if rock:
		_mine(rock["position"], delta)
	elif _cannon_timer <= 0.0:
		_fire_cannon(origin + dir * CANNON_RANGE, target)

func _mine(point: Vector3, delta: float) -> void:
	_mining_active = true
	_mining_hit = point
	Effects.span(mining_beam, global_position, point, 0.22 + 0.06 * sin(Time.get_ticks_msec() * 0.04))
	mining_beam.visible = true
	_mining_timer += delta
	if _mining_timer >= MINING_INTERVAL:
		_mining_timer -= MINING_INTERVAL
		Effects.sparks(get_parent(), point, Color(1.0, 0.7, 0.35))
		_add_to_cargo(_asteroid_field.mine_asteroid(point, mini(mining_rate, cargo_capacity - get_cargo_total())))

func _fire_cannon(aim_point: Vector3, target: Node3D) -> void:
	_cannon_timer = cannon_interval
	_cannon_side = -_cannon_side
	var muzzle = global_position + camera_pivot.global_basis * Vector3(_cannon_side * 1.1, 0.0, -1.5)
	if target:
		var travel = muzzle.distance_to(target.global_position) / PlayerBolt.SPEED
		aim_point = target.global_position + target.velocity * travel
	var bolt = PlayerBolt.new()
	bolt.damage = cannon_damage
	bolt.hit_enemy.connect(_on_bolt_hit)
	get_parent().add_child(bolt)
	bolt.launch(muzzle, (aim_point - muzzle).normalized())
	AudioManager.play("cannon", null, -8.0)

func _on_bolt_hit(killed: bool) -> void:
	AudioManager.play("hit", null, -6.0)
	shot_landed.emit(killed)

## The enemy the cannon would go for: the one closest to the crosshair.
func find_aim_target() -> Node3D:
	var origin = get_view_transform().origin
	var dir = get_aim_direction()
	var best: Node3D = null
	var best_error = INF
	for s in get_tree().get_nodes_in_group("swarm"):
		var to_unit = s.global_position - origin
		var dist = to_unit.length()
		if dist > CANNON_RANGE or to_unit.dot(dir) <= CHASE_OFFSET.z:
			continue
		var error = to_unit.angle_to(dir) - atan(s.hit_radius() / dist)
		if error < AIM_ASSIST and error < best_error:
			best = s
			best_error = error
	return best

func get_shake() -> float:
	return _shake

## Cargo unloads by itself near a station.
func _auto_unload(delta: float) -> void:
	_unload_timer -= delta
	if _unload_timer <= 0.0 and get_cargo_total() > 0 and not _mining_active and can_deposit():
		_unload_timer = 0.5
		_deposit_cargo()

func _add_to_cargo(collected: Dictionary) -> void:
	var total = 0
	for v in _cargo.values():
		total += v
	for rtype in collected:
		var space = cargo_capacity - total
		if space <= 0:
			break
		var add = mini(collected[rtype], space)
		_cargo[rtype] = _cargo.get(rtype, 0) + add
		total += add

## True when a station is close enough to unload at.
func can_deposit() -> bool:
	for station in get_tree().get_nodes_in_group("stations"):
		if global_position.distance_to(station.global_position) <= DEPOSIT_RANGE:
			return true
	return false

func _deposit_cargo() -> void:
	if not can_deposit():
		return
	var before = get_cargo_total()
	for rtype in _cargo:
		if _cargo[rtype] > 0:
			_cargo[rtype] -= EconomyManager.add_resource(rtype, _cargo[rtype], "ship_deposit")
	if get_cargo_total() < before:
		AudioManager.play("deposit")
		cargo_unloaded.emit(before - get_cargo_total())

func take_damage(amount: float, _attacker: Node = null) -> void:
	if not is_alive() or _intro_locked:
		return
	_since_hit = 0.0
	_shake = 1.0
	AudioManager.play("hurt")
	var absorbed = minf(_shield, amount)
	_shield -= absorbed
	_hull = maxf(_hull - (amount - absorbed), 0.0)
	damaged.emit()
	if _hull <= 0.0:
		_die()

func is_alive() -> bool:
	return _respawn_timer <= 0.0 and _hull > 0.0

func _die() -> void:
	Effects.explosion(get_parent(), global_position, 10.0)
	AudioManager.play("explosion")
	AudioManager.set_loop("engine", 0.0)
	AudioManager.set_loop("beam", 0.0)
	_cancel_build()
	if _build_menu and _build_menu.menu_active:
		_build_menu.hide_menu()
	_respawn_timer = respawn_time
	_velocity = Vector3.ZERO
	for rtype in _cargo:
		_cargo[rtype] = 0
	mining_beam.visible = false
	visible = false
	hull_destroyed.emit()

func _respawn() -> void:
	_respawn_timer = 0.0
	_hull = max_hull
	_shield = max_shield
	_boost = 100.0
	var stations = get_tree().get_nodes_in_group("stations")
	if stations.size() > 0:
		global_position = stations[0].global_position + Vector3(0, 6, 30)
	visible = true
	set_piloting(true)

func get_respawn_time() -> float:
	return maxf(_respawn_timer, 0.0)

func get_hull_percent() -> float:
	return clampf(_hull / max_hull, 0.0, 1.0)

func get_shield_percent() -> float:
	return clampf(_shield / max_shield, 0.0, 1.0)

func _update_thrusters() -> void:
	var main_intensity = clampf(maxf(_throttle, 0.0) + (0.2 if _is_boosting else 0.0), 0.0, 1.0)
	# amount_ratio changes the flow smoothly; setting amount restarts the emitter.
	thruster_main.amount_ratio = main_intensity
	thruster_main.emitting = main_intensity > 0.0
	thruster_main.speed_scale = 1.6 if _is_boosting else 1.0

	AudioManager.set_loop("engine", 0.12 + 0.25 * main_intensity, 0.8 + 0.5 * main_intensity + (0.5 if _is_boosting else 0.0))

	for t in [thruster_left, thruster_right]:
		t.amount_ratio = clampf(_lateral_intensity, 0.0, 1.0)
		t.emitting = _lateral_intensity > 0.0

func _load_ship_model() -> void:
	var scene = load("res://assets/quaternius/ships/Challenger.gltf") as PackedScene
	if not scene:
		return
	var instance = scene.instantiate() as Node3D
	if instance:
		instance.name = "ChallengerMesh"
		instance.scale = Vector3.ONE * 0.3
		add_child(instance)
		_ship_mesh = instance

func set_intro_locked(locked: bool) -> void:
	_intro_locked = locked

func apply_launch_impulse() -> void:
	_velocity = Vector3(0, 10.0, -15.0)

func get_ship_velocity() -> Vector3:
	return _velocity

func get_boost() -> float:
	return _boost

func get_is_boosting() -> bool:
	return _is_boosting

func get_cargo() -> Dictionary:
	return _cargo.duplicate()

func get_cargo_total() -> int:
	var t = 0
	for v in _cargo.values():
		t += v
	return t

func is_mining() -> bool:
	return _mining_active
