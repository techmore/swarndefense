extends Node

# Plays the real world scene headlessly and checks the core loop end to end.
# Run one group (they are independent, so they can run side by side):
#   Godot --headless --path . --fixed-fps 60 res://tests/core_loop_test.tscn -- economy
# Groups: economy, combat, victory, defeat

const WorldScene = preload("res://scenes/core/world.tscn")
const TURRET = "res://scenes/buildings/turret.tscn"
const SOLAR = "res://scenes/buildings/solar_panel.tscn"
const EXTRACTOR = "res://scenes/buildings/extractor.tscn"
const SwarmUnit = preload("res://scripts/systems/swarm_unit.gd")

var _failures: int = 0
var _checks: int = 0
## A script error ends a group early, so a short count has to fail.
const EXPECTED_CHECKS := {"economy": 16, "combat": 7, "victory": 4, "defeat": 5}
var world: Node3D
var ship: Node3D
var manager: Node
var station: Node3D

func _ready() -> void:
	seed(7)
	var args = OS.get_cmdline_user_args()
	var group = args[0] if args.size() > 0 else "economy"
	# The game looks things up from current_scene, so the world has to be it.
	await get_tree().process_frame
	world = WorldScene.instantiate()
	get_parent().add_child(world)
	get_tree().current_scene = world
	process_mode = PROCESS_MODE_ALWAYS
	manager = world.building_manager
	station = world.home_station
	ship = get_tree().get_first_node_in_group("player_ship")
	await _seconds(0.5)
	var skip = InputEventAction.new()
	skip.action = "ui_accept"
	skip.pressed = true
	Input.parse_input_event(skip)
	await _seconds(0.2)
	_check(ship.is_piloting(), "skipping the intro hands over control")

	await call("_test_" + group)
	_check(_checks == EXPECTED_CHECKS[group], "every check ran (%d of %d)" % [_checks, EXPECTED_CHECKS[group]])
	print("%s: %s" % [group, "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures])
	get_tree().quit(1 if _failures else 0)

func _test_economy() -> void:
	_check(ship.global_position.distance_to(station.global_position) < 50.0, "ship starts at the station")
	_check(ship._build_menu != null, "ship is connected to the build menu")

	var menu = ship._build_menu
	menu.show_menu()
	var button = menu.options_container.get_child(1)
	_check(button.is_visible_in_tree(), "build menu shows its options")
	menu._on_option_selected(1)
	_check(ship.is_building() and not button.is_visible_in_tree(), "choosing a building closes the menu and starts placement")
	ship._cancel_build()

	# Mining, through the same aim-and-fire path the player uses.
	var field = world.find_child("AsteroidField", true, false)
	var rock = field._asteroids[field.ASTEROID_COUNT]
	ship.global_position = rock.position + Vector3(0, 0, 40)
	_aim_at(rock.position)
	for i in 120:
		ship.fire(1.0 / 60.0)
	_check(ship.get_cargo_total() > 0, "beam mines an asteroid (cargo %d)" % ship.get_cargo_total())

	ship.global_position = station.global_position + Vector3(300, 0, 0)
	var before = EconomyManager.get_amount("metal")
	ship._deposit_cargo()
	_check(EconomyManager.get_amount("metal") == before, "cannot unload far from a station")
	ship.global_position = station.global_position + Vector3(20, 5, 0)
	ship._deposit_cargo()
	_check(EconomyManager.get_amount("metal") > before and ship.get_cargo_total() == 0, "unloads cargo at the station")

	# Building at real cost, starting from the starting resources.
	EconomyManager.reset(world.STARTING_RESOURCES)
	manager.enter_build_mode(load(SOLAR))
	manager.update_ghost(station.global_position + Vector3(20, 20, 20), Vector3.DOWN)
	_check(not manager._ghost.is_in_group("buildings"), "placement preview is not a target")
	_check(manager.confirm_placement(), "solar panel is affordable at the start")
	_check(EconomyManager.get_amount("metal") == 200 and EconomyManager.get_amount("crystal") == 100, "solar panel costs its listed price")
	_check(_build(TURRET, Vector3(-20, 0, 20)) != null, "turret is affordable after the solar panel")
	_check(_build(TURRET, Vector3(-30, 0, 20)) == null and EconomyManager.get_amount("metal") == 0, "no turret and no charge without resources")
	await _seconds(0.2)
	_check(manager.has_power_for("Turret"), "station and one panel power the first turret")

	EconomyManager.reset({"metal": 100, "crystal": 25})
	_build(EXTRACTOR, Vector3(30, 0, -20))
	await _seconds(11.0)
	_check(EconomyManager.get_amount("metal") == 20, "extractor produces while powered (metal %d)" % EconomyManager.get_amount("metal"))
	_build(TURRET, Vector3(60, 0, 0), true)
	await _seconds(6.0)
	_check(not manager.has_power_for("Extractor") and EconomyManager.get_amount("metal") == 20, "extractor stops when the grid is overloaded")

func _test_combat() -> void:
	WaveManager.countdown = 0.0
	ship.global_position = station.global_position + Vector3(0, 0, 600)

	_build(SOLAR, Vector3(20, 0, 20), true)
	_build(TURRET, Vector3(-20, 0, 0), true)
	var unit = _spawn("scout", station.global_position + Vector3(-90, 0, 10))
	await _seconds(8.0)
	_check(not is_instance_valid(unit), "turret kills a moving scout")

	var hp = station.health
	unit = _spawn("fighter", station.global_position + Vector3(25, 0, 200))
	for t in get_tree().get_nodes_in_group("buildings"):
		if t != station:
			t.destroy()
	await _seconds(20.0)
	_check(station.health < hp, "enemy damages the station (%d -> %d)" % [hp, station.health])

	ship.global_position = unit.global_position + Vector3(0, 0, 40)
	_aim_at(unit.global_position)
	ship.set_process_mode(PROCESS_MODE_ALWAYS)
	for i in 120:
		if is_instance_valid(unit) and not unit.is_queued_for_deletion():
			_aim_at(unit.global_position)
			ship.fire(1.0 / 60.0)
		await get_tree().physics_frame
	await _seconds(0.1)
	_check(not is_instance_valid(unit), "ship cannon kills an enemy")

	ship._cargo["metal"] = 50
	ship.take_damage(60.0)
	_check(ship.get_shield_percent() == 0.0 and ship._hull == 90.0, "shield absorbs damage before the hull")
	ship.take_damage(500.0)
	_check(not ship.is_alive() and ship.get_cargo_total() == 0, "ship can be destroyed and drops its cargo")
	await _seconds(5.0)
	_check(ship.is_alive() and ship.get_hull_percent() == 1.0, "ship relaunches")

func _test_victory() -> void:
	ship.global_position = station.global_position + Vector3(0, 0, 900)
	_build(SOLAR, Vector3(20, 0, 20), true)
	_build(SOLAR, Vector3(28, 0, 20), true)
	# Kill whatever arrives, and let the game run its own countdowns and spawns.
	for i in 400:
		await _seconds(1.0)
		for u in get_tree().get_nodes_in_group("swarm"):
			u.take_damage(1000.0)
		if get_tree().paused:
			break
	_check(WaveManager.wave_number == WaveManager.waves_before_victory, "all waves were played (%d)" % WaveManager.wave_number)
	_check(world._kills == 8 + 11 + 14, "every unit of every wave spawned (%d)" % world._kills)
	_check(GameManager.current_phase == GameManager.GamePhase.VICTORY, "clearing the last wave wins")

func _test_defeat() -> void:
	# No defenses and an absent player: the swarm has to win on its own.
	ship.global_position = station.global_position + Vector3(0, 0, 900)
	for i in 400:
		await _seconds(1.0)
		if get_tree().paused:
			break
	_check(GameManager.current_phase == GameManager.GamePhase.DEFEAT, "an undefended station falls (wave %d)" % WaveManager.wave_number)

	# Same as pressing PLAY AGAIN.
	EconomyManager.add_resource("metal", 999)
	get_tree().paused = false
	GameManager.start_game()
	await _seconds(1.0)
	var fresh = get_tree().get_first_node_in_group("home_station")
	_check(fresh != null and fresh.get_health_percent() == 1.0, "playing again starts with a healthy station")
	_check(WaveManager.wave_number == 0 and WaveManager.enemies_alive == 0, "playing again resets the waves")
	_check(EconomyManager.get_amount("metal") == 275, "playing again resets resources")

# --- helpers ---

func _build(path: String, offset: Vector3, free: bool = false):
	return manager.place_building(load(path), station.global_position + offset, 0.0, free)

func _spawn(type: String, pos: Vector3) -> Node3D:
	var unit = SwarmUnit.new()
	unit.setup_type(type, 14.0)
	world.add_child(unit)
	unit.global_position = pos
	return unit

func _aim_at(point: Vector3) -> void:
	# The camera sits above the ship, so settle on the point in a few steps.
	for i in 8:
		var dir = (point - ship.get_view_transform().origin).normalized()
		ship.rotation.y = atan2(-dir.x, -dir.z)
		ship.camera_pivot.rotation.x = asin(dir.y)

func _seconds(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame

func _check(ok: bool, label: String) -> void:
	_checks += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		_failures += 1
