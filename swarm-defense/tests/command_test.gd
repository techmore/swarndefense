extends Node

# Checks the command mode headlessly. Run one group:
#   Godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- rules
# Groups: rules, jump, progress, weapons, ships, factory, types, queen, save.
# "bot <idle|decent|nofactory> <system>" plays one mission and "campaign <style>"
# plays all five, to judge balance changes.

const Campaign = preload("res://scripts/command/campaign.gd")
const WorldScene = "res://scenes/command/command_world.tscn"

var world: Node3D
var _failures: int = 0
var _checks: int = 0
## A script error ends a group early, so a short count has to fail.
const EXPECTED_CHECKS := {"rules": 13, "jump": 6, "progress": 14, "weapons": 8, "ships": 10, "factory": 15, "types": 13, "queen": 16, "save": 19}
var _result: String = ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var args = OS.get_cmdline_user_args()
	Campaign.save_path = "user://test_%d.save" % OS.get_process_id()
	Campaign.start_new()
	if args.size() > 2:
		Campaign.system = int(args[2])
	await get_tree().process_frame
	await _open()
	if args[0] == "bot":
		await _play(args[1])
	elif args[0] == "finale":
		# The last system, with what a decent campaign usually arrives with.
		world.free()
		Campaign.system = 5
		Campaign.materials = 150
		Campaign.skills = ["hungry", "veins", "cells", "overcharge", "optics", "cluster", "fuses"]
		Campaign.carried = ["turret", "laser", "flak"].map(func(t): return {"type": t, "kills": 1500, "rank": 5})
		Campaign.industry = [{"type": "refinery", "recipe": ""}, {"type": "factory", "recipe": "missiles"}, {"type": "factory", "recipe": "shells"}, {"type": "factory", "recipe": "plates"}]
		await _open()
		await _play(args[1])
	elif args[0] == "campaign":
		while _result in ["", "jumped"]:
			await _play(args[1] if args.size() > 1 else "decent")
			if _result != "jumped":
				break
			for id in ["hungry", "veins", "overcharge", "cells", "overcharge", "optics", "cluster", "fuses"]:
				world.hud._unlock(id)
			world.continue_to(Campaign.roll_destinations()[1])
			await _seconds(0.5)
			world = get_tree().current_scene
			world.ended.connect(func(r): _result = r)
	else:
		await call("_test_" + args[0])
		_check(_checks == EXPECTED_CHECKS[args[0]], "every check ran (%d of %d)" % [_checks, EXPECTED_CHECKS[args[0]]])
		print("%s: %s" % [args[0], "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures])
	Campaign.delete_save()
	get_tree().quit(1 if _failures else 0)

func _open() -> void:
	world = load(WorldScene).instantiate()
	get_parent().add_child(world)
	get_tree().current_scene = world
	world.ended.connect(func(r): _result = r)
	await _seconds(0.2)

func _test_rules() -> void:
	_check(world.ships.size() == 3 and world.count_of("turret") == 1, "starts with three ships and a basic station")
	world.materials = 45
	_check(world.build("solar") and world.materials == 5, "building costs its listed price")
	_check(not world.build("battery") and world.materials == 5, "cannot build without materials")

	world.station["angle"] = Vector2(-world.SUN_DIR.x, -world.SUN_DIR.z).angle()
	await _seconds(0.1)
	_check(world.solar_output() == 0.0, "solar arrays stop in the planet's shadow")
	world.station["angle"] += PI
	await _seconds(0.1)
	_check(world.solar_output() > 0.0, "solar arrays work in sunlight")

	var ship = world.ships[0]
	world.order_gather(ship)
	_check(ship["state"] == "away", "ship leaves to gather")
	world.next_wave = 999.0
	await _seconds(world.GATHER_TIME + 0.5)
	_check(ship["state"] == "idle" and world.materials > 40, "ship returns with materials (%d)" % world.materials)

	world.energy = 150.0
	world.order_charge(ship)
	await _seconds(world.charge_needed / world.CHARGE_RATE + 8.0)
	_check(ship["state"] == "ready", "charging a ship makes it ready")

	world.swarm.spawn_wave(1000, Vector3.RIGHT, [world.station], 1.0)
	await _seconds(1.0)
	var before = world.swarm.total()
	_check(before == 1000 and world.swarm.clusters.size() > 0, "a wave spawns and is tracked")
	world.missiles_stocked = 6
	world.launch_salvo()
	# Long enough for the last missile to arrive.
	await _seconds(10.0)
	_check(world.kills > 50, "missiles destroy swarm (%d)" % world.kills)
	var inside = 0
	for g in world.swarm.groups:
		for i in g.count:
			if g.pos[i].length() < world.PLANET_RADIUS:
				inside += 1
	_check(inside == 0, "the swarm goes around the planet, not through it")

	world.add_module("shield")
	world.modules.erase(world.modules_of("turret")[0])
	world.energy = 150.0
	world.toggle_shield()
	await _seconds(4.0)
	var hull = world.station["hull"]
	world.energy = 150.0
	await _seconds(3.0)
	_check(world.shield_on and world.station["hull"] == hull, "the shield stops all damage")
	world.energy = 0.0
	await _seconds(0.2)
	_check(not world.shield_on, "the shield fails without energy")

func _test_jump() -> void:
	world.jump()
	_check(not world.over, "cannot jump with no ship charged")
	world.ships[0]["state"] = "ready"
	world.ships[1]["state"] = "ready"
	world.materials = 100
	world.jump()
	await _seconds(2.0)
	_check(_result == "jumped" and Campaign.ships.size() == 2, "charged ships jump and the rest are left behind")
	_check(Campaign.materials == 110, "half the materials come along")
	world.continue_to(Campaign.roll_destinations()[1])
	await _seconds(0.5)
	world = get_tree().current_scene
	_check(Campaign.system == 2 and world.ships.size() == 2, "the next system starts with the surviving fleet")
	Campaign.system = Campaign.SYSTEMS_TO_WIN
	world.ended.connect(func(r): _result = r)
	world.ships[0]["state"] = "ready"
	world.queen_dead = true
	world.jump()
	await _seconds(2.0)
	_check(_result == "won", "jumping out of the last system wins")

	Campaign.start_new()
	world.free()
	await _open()
	world.station["hull"] = 0.1
	world._strike(world.station, 5)
	await _seconds(2.0)
	_check(_result == "lost", "losing the station ends the run")

func _test_progress() -> void:
	world.next_wave = 9999.0
	world.materials = 45
	_check(world.build("rig") and world.rigs.size() == 1 and world.materials == 0, "a mining rig can be built")
	await _seconds(world.RIG_CYCLE + world.POD_TIME + 1.0)
	_check(world.ore + world.materials >= 6.9, "the rig delivers ore by itself (%.1f)" % (world.ore + world.materials))
	world._strike(world.rigs[0], 9999)
	await _seconds(0.2)
	_check(world.rigs.is_empty() and not world.over, "a rig can be destroyed without ending the run")

	var turret = world.modules_of("turret")[0]
	world.credit(turret, 59)
	_check(turret["rank"] == 1, "59 kills is not enough for rank 2")
	world.credit(turret, 1)
	_check(turret["rank"] == 2, "60 kills reaches rank 2")
	world.credit(turret, 5000)
	_check(turret["rank"] == 5, "rank stops at 5")
	world.swarm.spawn_wave(800, Vector3.RIGHT, [world.station], 1.0)
	var before = turret["kills"]
	await _seconds(16.0)
	_check(turret["kills"] > before, "a firing turret earns its own kills (%d)" % (turret["kills"] - before))

	Campaign.skills = ["burst", "siphon"]
	world.station["hull"] = 100.0
	world.add_module("shield")
	world.energy = 100.0
	# No other weapons, or a rank 5 turret clears the wave before it arrives.
	var armed = world.modules
	world.modules = armed.filter(func(m): return m["type"] not in world.WEAPONS)
	world.swarm.spawn_wave(500, world.station["pos"].normalized(), [world.station], 1.0)
	world.toggle_shield()
	for i in 40:
		await _seconds(0.5)
		world.energy = 100.0
		if world.swarm.find_near(world.station["pos"], 5.0) != null:
			break
	var kills = world.kills
	world.toggle_shield()
	_check(world.kills > kills, "shield burst kills when the shield drops (%d)" % (world.kills - kills))
	Campaign.skills = []
	world.modules = armed

	for ship in world.ships:
		ship["state"] = "ready"
	world.jump()
	await _seconds(2.0)
	_check(Campaign.skill_points == 3, "each ship that jumps earns a skill point")
	_check(Campaign.carried.size() == 2 and Campaign.carried[0]["rank"] == 5, "the best defenses come along")
	var hud = world.hud
	hud._unlock("cluster")
	_check(Campaign.skills.is_empty(), "a skill needs the one above it first")
	hud._unlock("hungry")
	hud._unlock("cluster")
	_check(Campaign.skills == ["hungry", "cluster"] and Campaign.skill_points == 1, "skills unlock in order and cost points")
	hud._unlock("chain")
	_check(Campaign.skills.size() == 2, "a skill you cannot afford stays locked")
	world.continue_to(Campaign.roll_destinations()[1])
	await _seconds(0.5)
	world = get_tree().current_scene
	_check(world.modules_of("turret")[0]["rank"] == 5, "the veteran turret is installed on the next station")

func _test_factory() -> void:
	world.next_wave = 9999.0
	world.materials = 0.0
	world.ore = 8.0
	await _seconds(5.0)
	_check(absf(world.materials - 4.0) < 0.3, "the core smelts slowly, one for one (%.1f)" % world.materials)
	var calm_wave = world.wave_size(2)
	world.add_module("refinery")
	_check(world.wave_size(2) > calm_wave, "industry makes the waves bigger (%d to %d)" % [calm_wave, world.wave_size(2)])
	world.materials = 0.0
	world.ore = 25.0
	await _seconds(9.0)
	_check(world.ore <= 0.0 and world.materials > 32.0, "a refinery is faster and gets more out of ore (%.1f from 25)" % world.materials)

	world.add_module("factory")
	var f = world.modules_of("factory")[0]
	world.missiles_stocked = 0
	world.materials = world.FACTORY_RESERVE + 4.0
	await _seconds(6.0)
	_check(world.missiles_stocked == 0 and f["status"] == "SAVING", "a factory leaves the reserve alone")
	world.materials = 100.0
	world.energy = 100.0
	await _seconds(9.0)
	_check(world.missiles_stocked == 2 and is_equal_approx(world.materials, 85.0), "it makes missiles by itself (%d)" % world.missiles_stocked)
	world.missiles_stocked = world.missile_cap()
	await _seconds(5.0)
	_check(world.missiles_stocked == world.missile_cap() and f["status"] == "FULL", "it stops when the racks are full")

	world.missiles_stocked = 0
	await _seconds(1.0)
	var before = world.materials
	world.next_recipe(f)
	_check(f["recipe"] == "shells" and world.materials == before + 5, "changing recipe pays back the unfinished batch")
	await _seconds(3.5)
	_check(world.shells == 20.0, "it makes shells")
	_check(world._use_shells(4.0) > 1.0 and world.shells == 16.0, "a shot uses shells for a stronger hit")
	world.shells = 0.0
	_check(world._use_shells(4.0) == 1.0, "guns still fire without shells")

	world.next_recipe(f)
	world.ships[1]["hull"] = 50.0
	world.station["hull"] = 80.0
	await _seconds(4.5)
	_check(world.ships[1]["hull"] == 55.0 and world.station["hull"] == 80.0, "hull plates go to whatever is most damaged")
	world.next_recipe(f)
	before = world.materials
	await _seconds(3.0)
	_check(f["status"] == "OFF" and world.materials >= before, "a factory can be switched off")

	world.next_recipe(f)
	world.missiles_stocked = 0
	world.materials = 100.0
	world.station["angle"] = Vector2(-world.SUN_DIR.x, -world.SUN_DIR.z).angle()
	world.toggle_shield()
	for i in 10:
		world.energy = 0.0
		await get_tree().process_frame
	_check(f["status"] == "NO POWER", "no power stops the line")
	world.materials = 900.0
	for i in 5:
		world.build("factory")
	_check(world.count_of("factory") == world.MAX_FACTORIES, "there is room for four factories")
	world.next_recipe(world.modules_of("factory")[0])
	var recipes = world.modules_of("factory").map(func(m): return m["recipe"])
	world.ships[0]["state"] = "ready"
	world.jump()
	await _seconds(2.0)
	world.continue_to(Campaign.roll_destinations()[1])
	await _seconds(0.5)
	world = get_tree().current_scene
	_check(world.count_of("refinery") == 1 and world.modules_of("factory").map(func(m): return m["recipe"]) == recipes, "the whole line jumps along with its recipes")

func _test_save() -> void:
	_check(Campaign.read_save().is_empty(), "there is no save before the first jump")
	world.add_module("factory")
	world.modules_of("factory")[0]["recipe"] = "plates"
	world.modules_of("turret")[0]["kills"] = 700
	world.modules_of("turret")[0]["rank"] = 4
	world.ships[0]["armor"] = 2
	world.escort_ship(world.ships[0])
	for i in 2:
		world.ships[i]["state"] = "ready"
	world.jump()
	_check(not Campaign.read_save().is_empty(), "jumping saves at once")
	await _seconds(2.0)
	Campaign.skill_points = 3
	world.hud._unlock("hungry")
	var before = Campaign._values().duplicate(true)
	Campaign.start_new()
	_check(Campaign.system == 1 and Campaign.skills.is_empty() and Campaign.ships.size() == 3, "a new campaign starts clean")
	_check(not Campaign.saved and not Campaign.read_save().is_empty(), "and leaves the old save until its own first jump")
	_check(Campaign.load_game() and Campaign._values() == before, "loading restores everything, skills included")
	_check(typeof(Campaign.carried[0]["rank"]) == TYPE_INT and Campaign.industry[0]["recipe"] == "plates", "ranks and recipes keep their types")

	world.free()
	await _open()
	_check(world.over and world.hud._buttons.has("skill_hungry"), "it opens on the jump screen, not in a fight")
	_check(Campaign.offers == before["offers"], "the systems on offer are not rerolled")
	world.continue_to(Campaign.offers[2])
	await _seconds(0.5)
	world = get_tree().current_scene
	world.ended.connect(func(r): _result = r)
	_check(Campaign.system == 2 and not world.over and world.ships.size() == 2, "choosing a system carries on")
	_check(world.ships[0]["armor"] == 2 and world.modules_of("turret")[0]["rank"] == 4, "armor and veteran weapons come back")
	var held = Campaign.read_save()
	_check(held["system"] == 2 and not held["choosing"], "the chosen system is saved too")

	Campaign.materials = 9999
	world.station["hull"] = 0.1
	world._strike(world.station, 5)
	await _seconds(2.5)
	_check(_result == "lost" and not Campaign.read_save().is_empty(), "losing keeps the last jump")
	_check(Campaign.load_game() and Campaign.system == 2 and Campaign.materials == held["materials"], "so the system can be tried again")

	var bytes = FileAccess.get_file_as_bytes(Campaign.save_path)
	for bad in [PackedByteArray(), bytes.slice(0, bytes.size() / 2), "not a save at all".to_utf8_buffer()]:
		var f = FileAccess.open(Campaign.save_path, FileAccess.WRITE)
		f.store_buffer(bad)
		f.close()
		_check(not Campaign.load_game() and Campaign.system == 2, "a damaged save is ignored (%d bytes)" % bad.size())
	Campaign.save_game()
	_check(not Campaign.read_save().is_empty(), "and can be saved over")

	Campaign.system = Campaign.SYSTEMS_TO_WIN
	world.free()
	await _open()
	world.queen_dead = true
	world.ships[0]["state"] = "ready"
	world.jump()
	await _seconds(2.0)
	_check(_result == "won", "the last system can still be won")
	_check(Campaign.read_save().is_empty(), "winning clears the save")

func _test_queen() -> void:
	_check(not world.queen_jams() and not world.queen_is_next(), "there is no queen in the first system")
	Campaign.system = Campaign.SYSTEMS_TO_WIN
	world.wave = world.QUEEN_WAVE - 1
	world.modules = world.modules.filter(func(m): return m["type"] not in world.WEAPONS)
	world.ships[0]["state"] = "ready"
	world.jump()
	_check(not world.over, "she jams the jump drives before she even arrives")
	world.next_wave = 0.01
	await _seconds(0.2)
	var queen = world.queen
	_check(queen != null and world.swarm.enemies_present(), "she comes in place of the third wave")
	await _seconds(8.0)
	_check(world.swarm.total() > 200, "she gives birth to swarm (%d)" % world.swarm.total())
	world.ships[1]["state"] = "charging"
	var charge = world.ships[1]["charge"]
	await _seconds(1.0)
	_check(world.ships[1]["charge"] == charge, "jammed ships draw no power")
	world.ships[1]["state"] = "idle"
	var clear = func():
		for g in world.swarm.groups:
			g.count = 0

	world._blast(queen.global_position, 1.0)
	var light = queen.MAX_HP - queen.hp
	world._blast(queen.global_position, 1.0, world.HEAVY_DAMAGE)
	_check(light > 0.0 and queen.MAX_HP - queen.hp - light > light * 10.0, "heavy weapons hurt her far more")
	var before = queen.hp
	world._pierce(world.station["pos"], (queen.global_position - world.station["pos"]).normalized(), 200.0, 1.0, world.HEAVY_DAMAGE)
	_check(queen.hp < before, "railguns can hit her")

	queen._brood_timer = 999.0
	queen._lance_timer = 0.0
	queen.global_position = world.station["pos"] * 1.9
	clear.call()
	world.station["hull"] = 100.0
	world.station["breach"] = 0.0
	await _seconds(0.3)
	_check(queen.lance > 1.5, "the lance gives a warning first")
	await _seconds(6.0)
	_check(world.station["hull"] < 80.0, "the lance hits hard without a shield (%d%%)" % world.station["hull"])
	world.add_module("shield")
	world.station["hull"] = 100.0
	world.station["breach"] = 0.0
	queen._lance_timer = 0.0
	queen.lance = 0.0
	world.energy = 150.0
	world.toggle_shield()
	await _seconds(3.2)
	_check(world.station["hull"] == 100.0 and world.shield_on, "the shield blocks it")

	queen.hurt(queen.MAX_HP * 0.35)
	_check(queen.phase == 2 and queen.shell > 0.0, "at two thirds she closes her shell")
	before = queen.hp
	queen.hurt(500.0)
	_check(queen.hp == before and not queen.targetable(), "nothing hurts her while it is closed")
	await _seconds(2.5)
	clear.call()
	await _seconds(0.3)
	_check(queen.targetable(), "clearing the brood opens it early")
	queen.hurt(queen.MAX_HP * 0.35)
	_check(queen.phase == 3, "at one third she is enraged")
	queen.shell = 0.0
	queen.hurt(queen.MAX_HP)
	_check(world.queen_dead and world.swarm.total() == 0, "her brood dies with her")
	await _seconds(4.0)
	world.ships[0]["state"] = "ready"
	world.jump()
	await _seconds(2.0)
	_check(_result == "won", "with her dead, the fleet can jump and win")

func _test_types() -> void:
	world.next_wave = 9999.0
	_check(world.wave_mix(1).keys() == ["drifter"], "the first wave is plain")
	_check(world.wave_mix(2).has("dart") and not world.wave_mix(2).has("shellback"), "types arrive one at a time")
	world.materials = 90.0
	world.build("rig")
	Campaign.system = 3
	var mix = world.wave_mix(1)
	var sum = 0
	for type in mix:
		sum += mix[type]
	_check(mix.size() == 4 and sum == world.wave_size(1), "later waves mix all four and keep their size")
	Campaign.system = 1

	var out = Vector3(0, 0, 100)
	world.swarm.spawn_wave(100, Vector3.BACK, [world.station], 1.0, "shellback")
	var g = world.swarm.groups[0]
	world.swarm.kill_sphere(out, 400.0, 1)
	_check(g.count == 100, "shellbacks survive a light hit")
	for i in 5:
		world.swarm.kill_sphere(out, 400.0, 1)
	_check(g.count == 0, "enough light hits do kill them")
	world.swarm.spawn_wave(100, Vector3.BACK, [world.station], 1.0, "shellback")
	world.swarm.kill_sphere(out, 400.0, world.HEAVY_DAMAGE)
	_check(world.swarm.total() == 0, "one heavy hit kills them")

	world.modules = world.modules.filter(func(m): return m["type"] not in world.WEAPONS)
	world.swarm.spawn_wave(200, Vector3.RIGHT, [world.station], 1.0)
	world.swarm.spawn_wave(200, Vector3.RIGHT, [world.station], 1.0, "dart")
	var gap = func(kind):
		# The middle of the group, since single agents start far apart.
		var middle = Vector3.ZERO
		for group in world.swarm.groups:
			if group.type == kind:
				for i in group.count:
					middle += group.pos[i] / group.count
		return middle.distance_to(world.station["pos"])
	var head_start = gap.call("drifter") - gap.call("dart")
	await _seconds(4.0)
	var lead = gap.call("drifter") - gap.call("dart") - head_start
	_check(lead > 12.0, "darts close in much faster (gained %.0f)" % lead)
	for group in world.swarm.groups:
		group.count = 0
	await _seconds(0.2)

	world.wave = 9
	world.next_wave = 0.01
	await _seconds(0.2)
	world.next_wave = 9999.0
	var on_rigs = world.swarm.groups.filter(func(x): return x.type == "hunter")
	_check(not on_rigs.is_empty() and on_rigs.all(func(x): return is_same(x.target, world.rigs[0])), "hunters go for the rigs")
	world.next_wave = 9999.0
	world.station["hull"] = 100.0
	for group in world.swarm.groups:
		group.target = world.station
		group.pos.fill(world.station["pos"])
	await _seconds(0.5)
	_check(world.station["hull"] > 85.0 and world.station["hull"] < 100.0, "a huge hit still leaves time to react (%d%%)" % world.station["hull"])
	world.add_module("shield")
	world.energy = 100.0
	world.toggle_shield()
	var sealed = world.station["hull"]
	await _seconds(0.5)
	_check(world.station["breach"] == 0.0 and world.station["hull"] == sealed, "the shield seals a breach")
	world.toggle_shield()
	world.station["hull"] = 100.0
	world.wave = 9
	world.next_wave = 0.01
	await _seconds(0.2)
	world.next_wave = 9999.0
	_check("shellback" in Campaign.met and "dart" in Campaign.met, "new types are announced")
	# Mine the asteroid out from under them.
	var rig = world.rigs[0]
	rig["rock"]["ore"] = 1.0
	await _seconds(world.RIG_CYCLE + 0.5)
	_check(world.rigs.is_empty() and rig["hull"] == 0.0, "a finished rig is no longer a target")
	world._strike(rig, 50)
	_check(not world.over and world.swarm.groups.filter(func(x): return x.type == "hunter").all(func(x): return is_same(x.target, world.station)), "hunters without a rig turn on the station")

func _test_ships() -> void:
	world.next_wave = 9999.0
	var ship = world.ships[0]
	world._strike(ship, 100)
	var plain = 100.0 - ship["hull"]
	world.materials = 20
	_check(world.repair_ship(ship) and ship["hull"] == 100.0 and world.materials == 0, "repairing restores hull for its price")
	world.materials = 500
	_check(not world.repair_ship(ship) and world.materials == 500, "an undamaged ship costs nothing to repair")
	for i in 3:
		world.armor_ship(ship)
	_check(ship["armor"] == 3 and world.materials == 320, "armor costs 40, 60 and 80")
	_check(not world.armor_ship(ship), "armor stops at level 3")
	world._strike(ship, 100)
	_check(is_equal_approx(100.0 - ship["hull"], plain * 0.25), "full armor stops three quarters of the damage")
	_check(world.escort_ship(ship) and not world.escort_ship(ship), "a ship takes one escort wing")
	world.modules = world.modules.filter(func(m): return m["type"] not in world.WEAPONS)
	world.swarm.spawn_wave(500, Vector3.RIGHT, [ship], 1.0)
	for i in 50:
		ship["hull"] = 100.0
		await _seconds(0.5)
	_check(ship["escort"]["kills"] > 20, "the escort defends its ship (%d kills)" % ship["escort"]["kills"])
	world.order_gather(ship)
	await _seconds(0.2)
	_check(world._drones.is_empty(), "the escort leaves with its ship")
	_check(not world.repair_ship(ship), "a ship that is away cannot be repaired")
	ship["state"] = "ready"
	ship["hull"] = 50.0
	world.jump()
	await _seconds(2.0)
	var kept = Campaign.ships[0]
	_check(kept["armor"] == 3 and kept["escort"]["kills"] > 20 and kept["hull"] == 75.0, "armor, escort and part of the hull carry over")

func _test_weapons() -> void:
	world.next_wave = 9999.0
	for type in ["flak", "laser", "railgun", "drones"]:
		world.modules = world.modules.filter(func(m): return m["type"] not in world.WEAPONS)
		world.materials = world.MODULES[type]["cost"]
		_check(world.build(type) and world.materials == 0, "%s can be built" % type)
		world.swarm.spawn_wave(1000, Vector3.RIGHT.rotated(Vector3.UP, -world.station["angle"]), [world.station], 1.0)
		# About ten seconds of flight, then time to fight.
		for i in 32:
			world.energy = 100.0
			world.station["hull"] = 100.0
			await _seconds(0.5)
		var weapon = world.modules_of(type)[0]
		_check(weapon["kills"] >= 30, "%s destroys swarm by itself (%d, rank %d)" % [type, weapon["kills"], weapon["rank"]])
		for g in world.swarm.groups:
			g.count = 0
		await _seconds(0.1)

func _play(style: String) -> void:
	var smart = style != "idle"
	var log = []
	for step in 700:
		await _seconds(0.5)
		if world.over:
			break
		if step % 60 == 0:
			log.append("%d%%" % world.station["hull"])
		if smart:
			for type in ["rig", "solar", "turret", "flak", "drones", "laser", "railgun", "launcher", "shield", "battery"] if style == "nofactory" else ["rig", "solar", "refinery", "turret", "factory", "flak", "drones", "laser", "railgun", "launcher", "shield", "battery"]:
				if (world.rigs.size() if type == "rig" else world.count_of(type)) < {"rig": 2, "solar": 4, "launcher": 2, "turret": 3, "shield": 1, "battery": 1, "flak": 1, "drones": 1, "laser": 1, "railgun": 1, "refinery": 1, "factory": 3}[type] and world.materials >= world.MODULES[type]["cost"] + (45 if world.count_of("factory") else 5) and not (type == "shield" and style == "noshield"):
					world.build(type)
					break
			if style != "noshield" and Campaign.system == Campaign.SYSTEMS_TO_WIN and world.count_of("shield") == 0 and world.materials >= world.MODULES["shield"]["cost"]:
				world.build("shield")
			if world.count_of("factory") == 0 and world.materials >= 60 and world.missiles_stocked < world.missile_cap():
				world.build_missile()
			if world.swarm.total() > 0 and world.missiles_stocked > 2 and step % 6 == 0:
				world.launch_salvo()
			var near = world.swarm.find_near(world.station["pos"], 9.0) != null
			# A shield left up drains the batteries, and then the guns stop too.
			if world.energy < world.energy_cap() * 0.5:
				near = world.station.get("breach", 0.0) > 15.0 and world.energy > 20.0
			if world.queen != null and not world.queen_dead:
				# Save energy for the lance and for sealing breaches.
				near = world.station.get("breach", 0.0) > 15.0
				var asleep = style == "sloppy" and (world.queen.lances_blocked + world.queen.lances_landed) % 3 == 1
				if style != "noshield" and not asleep and world.queen.lance > 0.0 and world.queen.lance < 1.3:
					near = true
			if world.count_of("shield") > 0 and near != world.shield_on:
				world.toggle_shield()
			for ship in world.ships:
				if ship["hull"] < 65.0:
					world.repair_ship(ship)
				elif world.clock > 25.0 and world.materials > (145 if Campaign.system == Campaign.SYSTEMS_TO_WIN else 125):
					if ship["escort"] == null:
						world.escort_ship(ship)
					else:
						world.armor_ship(ship)
			if world.station["hull"] < 60.0:
				world.repair()
		var charging = 0
		for ship in world.ships:
			if ship["state"] == "charging":
				charging += 1
			elif ship["state"] == "idle":
				if smart and world.clock < 75.0 and ship != world.ships[0]:
					world.order_gather(ship)
				elif charging == 0 or not smart:
					world.order_charge(ship)
					charging += 1
		if world.ready_count() == world.ships_left():
			world.jump()
	await _seconds(2.0)
	if world.queen != null:
		print("QUEEN hp=%d%% phase=%d dead=%s lances blocked=%d landed=%d energy=%d at %ds" % [world.queen.hp / world.queen.MAX_HP * 100, world.queen.phase, world.queen_dead, world.queen.lances_blocked, world.queen.lances_landed, world.energy, world.clock])
	print("BOT %s system=%d result=%s time=%ds wave=%d ships=%d/3 hull=%d kills=%d smelt=%.1f shells=%d missiles=%d ranks=%s ship-hull=%s armor=%s rigs=%d hull-every-30s=%s" % [style, Campaign.system, _result, world.clock, world.wave, world.ships_left(), world.station["hull"], world.kills, world.smelt_rate, world.shells, world.missiles_stocked, world.defenses().map(func(d): return d["rank"]), world.ships.map(func(s): return int(s["hull"])), world.ships.map(func(s): return s["armor"]), world.rigs.size(), log])

func _seconds(s: float) -> void:
	for i in int(s * 30):
		await get_tree().process_frame

func _check(ok: bool, label: String) -> void:
	_checks += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		_failures += 1
