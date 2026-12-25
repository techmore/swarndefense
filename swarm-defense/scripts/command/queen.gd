extends Node3D

## The swarm queen, who ends the campaign. She jams the jump drives, gives birth
## to broods, and fires a lance that only the shield stops. At two thirds and at
## one third of her health she closes her shell until her brood has thinned out.

const Models = preload("res://scripts/command/models.gd")
const Effects = preload("res://scripts/utils/effects.gd")

const RADIUS := 3.2
const MAX_HP := 7200.0
const LANCE_WARNING := 2.5
const LANCE_DAMAGE := 40.0
## Blocking the lance costs this much energy.
const LANCE_BLOCK := 45.0
const SHELL_TIME := 12.0
## Distance she keeps from the station in each phase.
const RANGES := [25.0, 20.0, 15.0]
const LANCE_GAPS := [12.0, 10.0, 7.5]
const BROOD_GAPS := [9.0, 9.0, 9.0]

var world: Node3D
var hp: float = MAX_HP
var phase: int = 1
var dead: bool = false
## Seconds left with the shell closed, when nothing hurts her.
var shell: float = 0.0
## Counts down while the lance charges. Zero when it is not charging.
var lance: float = 0.0

var lances_blocked: int = 0
var lances_landed: int = 0

var _lance_timer: float = 9.0
var _brood_timer: float = 3.0
var _brood_seen: int = 0
var _death: float = 0.0
var _flash: float = 0.0
var _time: float = 0.0
var _side: float = 1.0
var _joints: Array = []
var _skin: ShaderMaterial

func _ready() -> void:
	var body = Models.queen()
	add_child(body)
	_joints = body.get_meta("joints")
	_skin = body.get_meta("skin")
	_side = [-1.0, 1.0].pick_random()

func targetable() -> bool:
	return not dead and shell <= 0.0

func hurt(amount: float) -> void:
	if not targetable() or amount <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	_flash = minf(_flash + amount * 0.004, 1.0)
	if hp <= 0.0:
		_die()
	elif phase < 3 and hp <= MAX_HP * (1.0 - phase / 3.0):
		_next_phase()

func _next_phase() -> void:
	phase += 1
	shell = SHELL_TIME
	lance = 0.0
	_lance_timer = LANCE_GAPS[phase - 1]
	Effects.explosion(world, global_position, 7.0)
	AudioManager.play("alarm")
	world.hud.announce("THE QUEEN CLOSES HER SHELL: DESTROY HER BROOD" if phase == 2 else "THE QUEEN IS ENRAGED: SHE IS COMING CLOSER", Color(0.8, 0.5, 1.0) if phase == 2 else Color(1.0, 0.45, 0.2))
	_birth("drifter", 500)
	_birth("shellback", 80 if phase == 2 else 120)
	_brood_timer = SHELL_TIME

func _birth(type: String, amount: int) -> void:
	var ships = world.ships.filter(func(s): return s["state"] not in ["away", "lost"])
	var targets = [world.station]
	if type == "dart" and not ships.is_empty():
		targets = ships
	elif type == "hunter" and not world.rigs.is_empty():
		targets = world.rigs
	var away = (global_position - world.station["pos"]).normalized()
	world.swarm.spawn_wave(amount, away, targets, 1.1, type, global_position)

func step(dt: float) -> void:
	_time += dt
	if dead:
		_fall_apart(dt)
		return
	_move(dt)
	_flash = maxf(_flash - dt * 2.0, 0.0)
	_skin.set_shader_parameter("hurt", _flash)
	_skin.set_shader_parameter("rage", (phase - 1) / 2.0)
	_skin.set_shader_parameter("shell", clampf(shell * 2.0, 0.0, 1.0))
	if shell > 0.0:
		shell -= dt
		# Clearing her brood opens the shell early.
		if world.swarm.total() < 60 and shell < SHELL_TIME - 2.0:
			shell = 0.0
		if shell <= 0.0:
			world.message.emit("THE SHELL IS OPEN: HIT HER NOW", world.hud.TEAL)
		return
	_brood_timer -= dt
	if _brood_timer <= 0.0:
		_brood_timer = BROOD_GAPS[phase - 1]
		_brood_seen += 1
		_birth("drifter", 280 + phase * 60)
		_birth(["dart", "hunter", "dart"][_brood_seen % 3], 60 + phase * 20)
	_run_lance(dt)

func _run_lance(dt: float) -> void:
	if lance > 0.0:
		lance -= dt
		if lance <= 0.0:
			lance = 0.0
			_fire()
		return
	_lance_timer -= dt
	if _lance_timer <= 0.0 and global_position.distance_to(world.station["pos"]) < RANGES[0] + 8.0:
		_lance_timer = LANCE_GAPS[phase - 1]
		lance = LANCE_WARNING
		AudioManager.play("alarm")

func _fire() -> void:
	world.queen_beam(_mouth(), world.station["pos"])
	AudioManager.play("explosion")
	if world.shield_on:
		lances_blocked += 1
		world.energy = maxf(world.energy - LANCE_BLOCK, 0.0)
		world.message.emit("LANCE BLOCKED BY THE SHIELD", world.hud.TEAL)
		return
	lances_landed += 1
	Effects.explosion(world, world.station["pos"], 2.5)
	world.breach(world.station, LANCE_DAMAGE + (phase - 1) * 8.0)
	world.message.emit("THE LANCE HIT THE STATION", world.hud.RED)

func _mouth() -> Vector3:
	return global_position - global_basis.z * RADIUS * 1.4

## She circles outside the station's orbit, so the planet is never in the way.
func _move(dt: float) -> void:
	var home: Vector3 = world.station["pos"]
	var out = home.normalized().rotated(Vector3.UP, sin(_time * 0.12) * 0.9 * _side)
	var goal = home + (out + Vector3(0, 0.25 * sin(_time * 0.2), 0)).normalized() * RANGES[phase - 1]
	var speed = 14.0 if global_position.distance_to(goal) > 30.0 else 5.0
	global_position = global_position.move_toward(goal, speed * dt)
	var look = Effects.facing((home - global_position).normalized())
	global_basis = global_basis.orthonormalized().slerp(look, minf(dt * 1.5, 1.0))
	for i in _joints.size():
		var j = _joints[i]
		j["node"].rotation = Vector3(sin(_time * (1.1 + phase * 0.5) + j["arm"] * 1.3 - j["depth"] * 0.7) * 0.28, cos(_time * 0.9 + j["arm"] - j["depth"] * 0.5) * 0.16, 0)

func _die() -> void:
	dead = true
	lance = 0.0
	_death = 3.5
	world.queen_killed()

func _fall_apart(dt: float) -> void:
	if _death <= 0.0:
		return
	var before = _death
	_death -= dt
	_skin.set_shader_parameter("hurt", 1.0 + sin(_time * 30.0))
	rotate_object_local(Vector3.BACK, dt * 0.8)
	if int(before * 5.0) != int(_death * 5.0):
		Effects.explosion(world, global_position + Vector3(randfn(0, 1.6), randfn(0, 1.6), randfn(0, 1.6)), randf_range(2.0, 4.5))
		AudioManager.play("explosion", null, -6.0)
	if _death <= 0.0:
		Effects.explosion(world, global_position, 16.0)
		AudioManager.play("explosion")
		visible = false
