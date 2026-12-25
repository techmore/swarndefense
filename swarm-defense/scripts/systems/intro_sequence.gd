extends Node

const Effects = preload("res://scripts/utils/effects.gd")

signal intro_finished()

var _overlay = null
var _obj_tracker = null
var _ship = null
var _finished: bool = false
var _cam: Camera3D = null

func begin(world: Node3D, ship: Node3D) -> void:
	_ship = ship
	_overlay = preload("res://scenes/ui/intro_overlay.tscn").instantiate()
	world.add_child(_overlay)
	_set_ship_locked(true)
	_cam = get_viewport().get_camera_3d()
	_run_sequence()

func _input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

## Every step checks _finished after waiting, because a skip can land mid-wait.
func _run_sequence() -> void:
	# Phase 1: text over the full solar system view
	_overlay.subtitle_text("Press Space to skip")
	await _overlay.play_intro()

	# Phase 2: zoom toward the station while the swarm approaches
	_zoom_to_ship(2.5)
	await _wait(1.0)
	if _finished:
		return

	_spawn_scripted_swarm()
	await _overlay.play_swarm_engaged()
	await auto_kill_swarm()
	if _finished:
		return
	await _overlay.play_swarm_neutralized()

	_setup_objectives()
	await _overlay.play_objective("OBJECTIVE: DEFEND THE STATION")
	await _overlay.play_outro()
	_finish()

## Ends the intro, whether it played through or was skipped.
func _finish() -> void:
	if _finished:
		return
	_finished = true
	for unit in _find_intro_swarm():
		unit.queue_free()
	if not _obj_tracker:
		_setup_objectives()
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_zoom_to_ship(0.5)
	_set_ship_locked(false)
	if is_instance_valid(_ship):
		_ship.set_piloting(true)
	intro_finished.emit()

# ── Camera helpers ───────────────────────────────────────

func _zoom_to_ship(duration: float) -> void:
	if not _cam or not is_instance_valid(_ship):
		return
	if _cam.has_method("smooth_zoom_to"):
		_cam.smooth_zoom_to(80.0, _ship.global_position, duration)
	elif _cam.has_method("follow_target"):
		_cam.follow_target(_ship.global_position)
		_cam.set("zoom_distance", 80.0)

# ── Ship control ────────────────────────────────────────

func _set_ship_locked(locked: bool) -> void:
	if _ship and _ship.has_method("set_intro_locked"):
		_ship.set_intro_locked(locked)

# ── Scripted swarm ──────────────────────────────────────

func _spawn_scripted_swarm() -> void:
	var player_pos = _ship.global_position if _ship else Vector3.ZERO
	var angles = [0.0, 2.1, -2.1]
	for a in angles:
		var dist = 120.0
		var pos = player_pos + Vector3(cos(a) * dist, (randf() - 0.5) * 20.0, sin(a) * dist)
		var unit = load("res://scripts/systems/swarm_unit.gd").new()
		unit.speed = 18.0
		unit.health = 15.0
		unit.add_to_group("intro_swarm")
		get_tree().current_scene.add_child(unit)
		unit.global_position = pos

func _find_intro_swarm() -> Array:
	return get_tree().get_nodes_in_group("intro_swarm")

func auto_kill_swarm() -> void:
	var units = _find_intro_swarm()
	if units.is_empty():
		return
	for u in units:
		if not is_instance_valid(u):
			continue
		Effects.explosion(get_tree().current_scene, u.global_position, 8.0)
		u.queue_free()
		await _wait(0.5)

# ── Objectives ──────────────────────────────────────────

func _setup_objectives() -> void:
	_obj_tracker = preload("res://scenes/ui/objective_tracker.tscn").instantiate()
	get_tree().current_scene.add_child(_obj_tracker)

	var objs: Array[Dictionary] = [
		{key = "build_solar", text = "Build a Solar Panel", needed = 1, current = 0},
		{key = "build_turret", text = "Build a Turret", needed = 1, current = 0},
		{key = "deposit_metal", text = "Mine metal, unload at station", needed = 50, current = 0},
	]
	_obj_tracker.set_objectives(objs)

	var bm = get_tree().current_scene.find_child("Buildings", true, false)
	if bm and bm.has_signal("building_built"):
		bm.building_built.connect(_on_building_built)
	EconomyManager.resource_deposited.connect(_on_resource_deposited)

func _on_building_built(building_type: String) -> void:
	if building_type == "Solar Panel":
		if _obj_tracker:
			_obj_tracker.update_objective("build_solar", 1)
	elif building_type == "Turret":
		if _obj_tracker:
			_obj_tracker.update_objective("build_turret", 1)

func _on_resource_deposited(rtype: String, amount: int) -> void:
	if rtype == "metal" and _obj_tracker:
		_obj_tracker.update_objective("deposit_metal", amount)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout
