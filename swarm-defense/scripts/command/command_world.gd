extends Node3D

## One star system: hold out at a station in orbit until the fleet can jump.

const Campaign = preload("res://scripts/command/campaign.gd")
const Swarm = preload("res://scripts/command/swarm.gd")
const Models = preload("res://scripts/command/models.gd")
const Effects = preload("res://scripts/utils/effects.gd")
const Queen = preload("res://scripts/command/queen.gd")
const Hud = preload("res://scripts/command/command_hud.gd")
const CommandCamera = preload("res://scripts/command/command_camera.gd")

const PLANET_RADIUS := 10.0
## Sets orbital speed: lower orbits really are faster.
const GRAVITY := 28.0
const SUN_DIR := Vector3(0.94, 0.12, 0.32)
const MIN_ORBIT := 17.0
const MAX_ORBIT := 48.0

const MODULES := {
	"solar": {"name": "SOLAR", "cost": 40, "text": "+6 energy a second while in sunlight"},
	"battery": {"name": "BATTERY", "cost": 35, "text": "+150 energy storage"},
	"shield": {"name": "SHIELD", "cost": 90, "text": "Blocks all swarm while on, drains 30 energy a second"},
	"rig": {"name": "MINING RIG", "cost": 45, "text": "Mines ore from an asteroid. The swarm can destroy it"},
	"refinery": {"name": "REFINERY", "cost": 50, "text": "Smelts ore fast, and gets 50% more from it. Its heat makes waves 15% bigger"},
	"factory": {"name": "FACTORY", "cost": 60, "text": "Turns materials into ammo or hull plates. Its heat makes waves 15% bigger"},
	"turret": {"name": "TURRET", "cost": 50, "text": "Fast close defense. Picks off single contacts"},
	"launcher": {"name": "MISSILES", "cost": 60, "text": "Long range. Blasts crowds and breaks armor. You launch them. Stores 6"},
	"flak": {"name": "FLAK", "cost": 65, "text": "Slow, wide bursts at medium range. Best against dense swarm"},
	"laser": {"name": "LASER", "cost": 75, "text": "A steady cutting beam. Reaches far but uses a lot of energy"},
	"railgun": {"name": "RAILGUN", "cost": 95, "text": "Pierces a whole column at extreme range. Breaks armor"},
	"drones": {"name": "DRONES", "cost": 85, "text": "3 drones that hunt by themselves, and fly out to defend rigs"},
}
## What a factory can make: price in materials and seconds per batch.
const RECIPES := {
	"missiles": {"name": "MISSILES", "cost": 5, "time": 4.0, "text": "1 missile, cheaper than by hand"},
	"shells": {"name": "SHELLS", "cost": 4, "time": 3.0, "text": "20 heavy shells. Turrets, flak and railguns hit 15% wider with them"},
	"plates": {"name": "HULL PLATES", "cost": 6, "time": 4.0, "text": "Repairs 5% on whatever is most damaged"},
	"off": {"name": "OFF", "cost": 0, "time": 1.0, "text": "Uses nothing"},
}
## Factories leave this much alone, so they never eat what you need to build.
const FACTORY_RESERVE := 40
const MAX_FACTORIES := 4
const MAX_SHELLS := 300.0
const SHELL_BOOST := 1.15
## The station core smelts too, but slowly and without the bonus.
const CORE_SMELT := 0.8
const REFINERY_SMELT := 2.5
const REFINERY_YIELD := 1.5
const MACHINE_ENERGY := 1.5
const HEAT_PER_MACHINE := 0.15
const PLATE_REPAIR := 5.0
const PARCEL_TIME := 1.2
## Damage to one agent. Only shellbacks and hunters survive a single point.
const HEAVY_DAMAGE := 6
## A heavy hit opens a breach that drains the hull at this rate, so there is time
## to react: the shield seals the station, and leaving to gather saves a ship.
const MAX_LOSS := 14.0
const MAX_BREACH := 60.0
## In the last system the queen comes in place of this wave.
const QUEEN_WAVE := 3
const QUEEN_HEAVY := 45.0
const TYPE_WARNINGS := {
	"dart": "DARTS: VERY FAST, AND THEY GO FOR YOUR SHIPS",
	"hunter": "HUNTERS: THEY GO FOR YOUR MINING RIGS",
	"shellback": "SHELLBACKS: ARMORED. USE MISSILES AND RAILGUNS",
}
const WEAPONS := ["turret", "launcher", "flak", "laser", "railgun", "drones"]
## What each weapon gains at rank 3 and rank 5, on top of the steady bonuses.
const PERKS := {
	"turret": ["TWIN FEED", "HEAVY ROUNDS"],
	"launcher": ["HEAVY WARHEADS", "SPLIT WARHEADS"],
	"flak": ["DOUBLE BURST", "SHRAPNEL"],
	"laser": ["SPLIT BEAM", "OVERBURN"],
	"railgun": ["WIDE BORE", "DOUBLE TAP"],
	"drones": ["AFTERBURNERS", "HUNTER PACK"],
}
const MISSILE_COST := 8
const REPAIR_COST := 20
const SHIP_REPAIR := 35.0
## Price of each armor level. Every level stops a quarter of the damage.
const ARMOR_COSTS := [40, 60, 80]
const ESCORT_COST := 60
const ESCORT_RANGE := 15.0
const SLOTS := 20

const CORE_POWER := 4.0
const SOLAR_POWER := 6.0
## Shared between the ships, so losing some never makes the jump come sooner.
const FLEET_CHARGE := 900.0
const CHARGE_RATE := 12.0
const SHIELD_DRAIN := 30.0
const SHIELD_RADIUS := 4.0
const TURRET_RANGE := 15.0
const TURRET_INTERVAL := 0.09
const TURRET_ENERGY := 0.12
const FLAK_RANGE := 20.0
const LASER_RANGE := 24.0
const RAIL_RANGE := 75.0
const DRONE_RANGE := 30.0
const BLAST_RADIUS := 6.0
const STRIKE_DAMAGE := 0.12
const GATHER_TIME := 30.0
const GATHER_YIELD := 55.0
## Kills a defense needs for each rank after the first.
const RANK_KILLS := [60, 200, 500, 1100]
const RIG_CYCLE := 6.0
const RIG_LOAD := 7.0
const POD_TIME := 4.0
const FIRST_WAVE := 50.0
const WAVE_GAP := 55.0

signal message(text: String, color: Color)
signal ended(result: String)

var swarm: Node3D
var hud: CanvasLayer
var camera: Camera3D
var station: Dictionary
var ships: Array = []
var charge_needed: float = 300.0
## Each is {"type", "kills", "rank"}. Only defenses ever earn kills.
var modules: Array = []
var asteroids: Array = []
var rigs: Array = []
var _pods: Array = []
var _loader_timer: float = 0.0
var _siphoned: int = 0
var _salvaged: int = 0
var materials: float = 0.0
var ore: float = 0.0
var shells: float = 0.0
## Materials smelted per second, smoothed for the console.
var smelt_rate: float = 0.0
var _parcels: Array = []
var _parcel_timer: float = 0.0
var energy: float = 100.0
var missiles_stocked: int = 6
var shield_on: bool = false
var paint_target = null

var clock: float = 0.0
var wave: int = 0
var next_wave: float = FIRST_WAVE
## Direction the next wave arrives from, known ahead so it can be warned about.
var next_direction: Vector3 = Vector3.RIGHT
var kills: int = 0
var over: bool = false
var queen: Node3D = null
var queen_dead: bool = false

var _missiles: Array = []
var _drones: Array = []
## The rack each queued missile comes from, so it gets the credit.
var _launch_queue: Array = []
var _launch_timer: float = 0.0
var _shield_view: MeshInstance3D
var _tracer_mesh: ImmediateMesh
var _tracers: Array = []
var _hurt_timer: float = 0.0
var _last_net: float = 0.0

func _ready() -> void:
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if Campaign.ships.is_empty():
		Campaign.start_new()
	seed(Campaign.destination["seed"] * 31 + Campaign.system)
	materials = Campaign.materials
	next_wave = FIRST_WAVE - (Campaign.system - 1) * 4.0
	_build_space()
	_build_station()
	_build_asteroids()
	_build_ships()
	swarm = Swarm.new()
	swarm.planet_radius = PLANET_RADIUS
	add_child(swarm)
	_build_effect_meshes()
	_pick_direction()
	camera = CommandCamera.new()
	camera.world = self
	add_child(camera)
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	randomize()
	if Campaign.choosing:
		# A campaign loaded between two systems opens on the jump screen.
		over = true
		hud._on_ended("jumped")
		return
	message.emit("SYSTEM %d: %s. CHARGE THE FLEET AND JUMP." % [Campaign.system, Campaign.destination["star"]], hud.TEAL)

# ── Setup ───────────────────────────────────────────────

func _build_space() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.002, 0.002, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.35, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for level in 7:
		env.set_glow_level(level, [0.6, 0.8, 0.9, 0.6, 0.3, 0.0, 0.0][level])
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light = DirectionalLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.55)
	light.light_energy = 1.7
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 260.0
	add_child(light)
	light.global_basis = Effects.facing(-SUN_DIR.normalized())

	var planet = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = PLANET_RADIUS
	sphere.height = PLANET_RADIUS * 2.0
	sphere.radial_segments = 96
	sphere.rings = 48
	planet.mesh = sphere
	var mat = ShaderMaterial.new()
	mat.shader = load("res://scripts/shaders/planet.gdshader")
	mat.set_shader_parameter("sun_dir", SUN_DIR.normalized())
	mat.set_shader_parameter("seed", float(Campaign.destination["seed"] % 50))
	if Campaign.system > 1:
		var hue = randf()
		mat.set_shader_parameter("sea", Color.from_hsv(hue, 0.8, 0.28))
		mat.set_shader_parameter("land", Color.from_hsv(fmod(hue + 0.4, 1.0), 0.55, 0.4))
		mat.set_shader_parameter("high", Color.from_hsv(fmod(hue + 0.45, 1.0), 0.35, 0.7))
	planet.material_override = mat
	planet.rotation.z = 0.35
	add_child(planet)
	planet.create_tween().set_loops().tween_property(planet, "rotation:y", TAU, 400.0).from(0.0)

	var sun = MeshInstance3D.new()
	var disc = SphereMesh.new()
	disc.radius = 28.0
	disc.height = 56.0
	sun.mesh = disc
	var tint = {"RED DWARF": Color(1.0, 0.4, 0.2), "BLUE GIANT": Color(0.6, 0.8, 1.0)}.get(Campaign.destination["star"], Color(1.0, 0.85, 0.5))
	var sun_mat = StandardMaterial3D.new()
	sun_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_mat.albedo_color = Color(tint.r * 5.0, tint.g * 5.0, tint.b * 5.0)
	sun.material_override = sun_mat
	# Otherwise the sun sphere blocks its own light for the whole system.
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun)
	sun.position = SUN_DIR.normalized() * 900.0

	var stars = MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_colors = true
	var dot = QuadMesh.new()
	var star_mat = StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.vertex_color_use_as_albedo = true
	star_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	star_mat.billboard_keep_scale = true
	dot.material = star_mat
	stars.mesh = dot
	stars.instance_count = 1400
	for i in stars.instance_count:
		var dir = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		stars.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * randf_range(1.0, 3.2)), dir * 1300.0))
		stars.set_instance_color(i, Color.from_hsv([0.08, 0.6, 0.55][i % 3], randf() * 0.5, randf_range(0.15, 0.9)))
	var sky = MultiMeshInstance3D.new()
	sky.multimesh = stars
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

func _orbiter(radius: float, angle: float, tilt: float, node: Node3D) -> Dictionary:
	add_child(node)
	var line = MeshInstance3D.new()
	line.mesh = ImmediateMesh.new()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	return {"radius": radius, "goal_radius": radius, "angle": angle, "tilt": tilt, "node": node, "line": line, "drawn": 0.0, "pos": _orbit_point(radius, angle, tilt)}

func _build_station() -> void:
	station = _orbiter(26.0, 2.4, 0.18, Node3D.new())
	station["hull"] = 100.0
	add_module("core")
	add_module("solar")
	for veteran in Campaign.carried:
		modules.append(veteran.duplicate())
	for machine in Campaign.industry:
		add_module(machine["type"])
		if machine["type"] == "factory":
			modules[-1]["recipe"] = machine["recipe"]
	for type in ["launcher", "turret"]:
		if count_of(type) == 0:
			add_module(type)
	if Campaign.has("cells"):
		energy = energy_cap()
	_rebuild_station_model()

func add_module(type: String) -> void:
	var module = {"type": type, "kills": 0, "rank": 1}
	if type == "factory":
		module["recipe"] = ["missiles", "shells", "plates", "shells"][count_of("factory") % 4]
		module["progress"] = 0.0
		module["paid"] = 0
		module["status"] = ""
	modules.append(module)

func modules_of(type: String) -> Array:
	return modules.filter(func(m): return m["type"] == type)

func defenses() -> Array:
	return modules.filter(func(m): return m["type"] in WEAPONS)

## Credit kills to the defense that made them, and rank it up.
func credit(module: Dictionary, amount: int) -> void:
	kills += amount
	module["kills"] += amount
	var discount = 0.6 if Campaign.has("hungry") else 1.0
	while module["rank"] <= RANK_KILLS.size() and module["kills"] >= RANK_KILLS[module["rank"] - 1] * discount:
		module["rank"] += 1
		var perk = {3: PERKS[module["type"]][0], 5: PERKS[module["type"]][1]}.get(module["rank"], "")
		message.emit("%s RANK %d%s" % [module.get("title", MODULES[module["type"]]["name"]), module["rank"], ": " + perk if perk else ""], hud.AMBER)
		AudioManager.play("deposit")

## Weapons ring the station, solar wings go out along the spine, and the
## rest is tucked in around the tower.
func _place(type: String, index: int) -> Vector3:
	if type in WEAPONS:
		var deck = index / 6
		var angle = TAU * (index % 6) / 6.0 + (0.52 if deck % 2 else 0.0)
		return Vector3(cos(angle), 0, sin(angle)) * [1.75, 1.6, 2.4][deck % 3] + Vector3(0, [0.5, -0.65, 0.0][deck % 3], 0)
	if type == "solar":
		var row = index / 2
		var y = (1.35 + (row / 2) * 1.0) * (1.0 if row % 2 == 0 else -1.0)
		return Vector3(1.45 if index % 2 == 0 else -1.45, y, 0)
	var around = index * 2.1 + 0.6
	var out = 0.62 + (index / 6) * 0.42
	return Vector3(cos(around) * out, 0.62 if index % 2 == 0 else -0.62, sin(around) * out)

func _rebuild_station_model() -> void:
	for c in station["node"].get_children():
		c.queue_free()
	var rows = ceili(count_of("solar") / 2.0)
	var frame = Models.station_frame(1.7 + ((rows - 1) / 2) * 1.0, -1.3 if rows < 2 else -1.7 - ((rows - 2) / 2) * 1.0)
	station["node"].add_child(frame)
	station["ring"] = frame.get_node("Ring")
	station["blink"] = frame.get_node("Blink")
	var used = {"weapon": 0, "solar": 0, "other": 0}
	for m in modules:
		if m["type"] == "core":
			continue
		var kind = "weapon" if m["type"] in WEAPONS else ("solar" if m["type"] == "solar" else "other")
		var node = Models.module(m["type"])
		node.position = _place(m["type"], used[kind])
		used[kind] += 1
		m["node"] = node
		station["node"].add_child(node)
		var root = Vector3(0, node.position.y, 0) if kind != "weapon" else Vector3(0, node.position.y * 0.6, 0)
		station["node"].add_child(Models.truss(root, node.position) if kind == "weapon" else Models.strut(root, node.position))

## The ring turns, solar wings follow the sun, and running lights blink.
func _animate_station(dt: float) -> void:
	station["ring"].rotation.y += dt * 0.25
	var sun = station["node"].global_basis.inverse() * SUN_DIR
	for wing in modules_of("solar"):
		if wing.has("node"):
			wing["node"].rotation.x = lerp_angle(wing["node"].rotation.x, atan2(sun.z, sun.y), minf(dt * 1.5, 1.0))
	station["blink"].visible = fmod(clock, 1.6) < 0.25

func _muzzle(weapon: Dictionary) -> Vector3:
	return weapon["node"].global_position if weapon.has("node") else station["pos"]

func _aim(weapon: Dictionary, at: Vector3) -> void:
	var head = weapon["node"].get_node_or_null("Head") if weapon.has("node") else null
	if head:
		head.global_basis = Effects.facing((at - head.global_position).normalized())

func _build_asteroids() -> void:
	for i in 5:
		var node = Models.asteroid(randf_range(0.7, 1.3))
		var rock = _orbiter(randf_range(28.0, 46.0), randf() * TAU, randf_range(-0.3, 0.35), node)
		rock["line"].visible = false
		rock["ore"] = roundf(randf_range(140, 240) * Campaign.destination["richness"])
		rock["rig"] = null
		asteroids.append(rock)

func _build_ships() -> void:
	var radii = [33.0, 21.0, 41.0]
	charge_needed = FLEET_CHARGE / Campaign.ships.size()
	for i in Campaign.ships.size():
		var ship = _orbiter(radii[i], 2.4 + [-0.35, 0.8, 0.3][i], [0.1, 0.3, -0.12][i], Models.ark(i))
		ship["name"] = Campaign.ships[i]["name"]
		ship["hull"] = Campaign.ships[i]["hull"]
		ship["armor"] = Campaign.ships[i].get("armor", 0)
		# Null, or a wing with kills and a rank, just like a weapon.
		ship["escort"] = Campaign.ships[i].get("escort")
		ship["charge"] = 0.0
		ship["state"] = "idle"
		ship["timer"] = 0.0
		ships.append(ship)

func _build_effect_meshes() -> void:
	_shield_view = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = SHIELD_RADIUS
	sphere.height = SHIELD_RADIUS * 2.0
	_shield_view.mesh = sphere
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float grid = step(0.93, fract(UV.x * 24.0)) + step(0.93, fract(UV.y * 14.0));
	ALBEDO = vec3(0.2, 0.6, 1.0) * (rim * 1.4 + grid * 0.12);
}"""
	_shield_view.material_override = mat
	_shield_view.visible = false
	add_child(_shield_view)

	var tracer = MeshInstance3D.new()
	_tracer_mesh = ImmediateMesh.new()
	tracer.mesh = _tracer_mesh
	tracer.material_override = _line_material()
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer)

func _line_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

# ── Frame ───────────────────────────────────────────────

func _process(delta: float) -> void:
	# A slow frame must not turn into one huge simulation step.
	var dt = minf(delta, 0.15)
	_draw_lines(dt)
	if over:
		swarm.step(dt)
		return
	clock += dt
	_move_orbiters(dt)
	_update_power(dt)
	_update_ships(dt)
	_update_mining(dt)
	_update_factory(dt)
	_update_rewards(dt)
	_update_waves(dt)
	_update_swarm(dt)
	if queen != null:
		queen.step(dt)
	_update_weapons(dt)
	_update_missiles(dt)

func _orbit_point(radius: float, angle: float, tilt: float) -> Vector3:
	return Vector3(cos(angle) * radius, sin(angle) * radius * sin(tilt), sin(angle) * radius * cos(tilt))

func _move_orbiters(dt: float) -> void:
	for o in [station] + ships + asteroids:
		o["radius"] = move_toward(o["radius"], o["goal_radius"], dt * 1.2)
		o["angle"] += sqrt(GRAVITY / pow(o["radius"], 3.0)) * dt * 2.0
		if o.get("state", "") == "away":
			continue
		o["pos"] = _orbit_point(o["radius"], o["angle"], o["tilt"])
		o["node"].position = o["pos"]
		o["node"].rotation.y = -o["angle"]

func in_shadow(pos: Vector3) -> bool:
	var sun = SUN_DIR.normalized()
	var along = pos.dot(sun)
	return along < 0.0 and (pos - sun * along).length() < PLANET_RADIUS

func count_of(type: String) -> int:
	return modules_of(type).size()

func energy_cap() -> float:
	return 150.0 + count_of("battery") * 150.0 + (150.0 if Campaign.has("cells") else 0.0)

func missile_cap() -> int:
	return count_of("launcher") * 6

## Energy per second gained or lost right now, for the console.
func net_power() -> float:
	return _last_net

func solar_output() -> float:
	return 0.0 if in_shadow(station["pos"]) else count_of("solar") * SOLAR_POWER * Campaign.destination["sun"]

func _update_power(dt: float) -> void:
	var before = energy
	energy += (CORE_POWER + solar_output()) * dt
	if shield_on:
		energy -= SHIELD_DRAIN * dt
		if energy <= 0.0:
			shield_on = false
			message.emit("SHIELD DOWN: OUT OF ENERGY", hud.RED)
			AudioManager.play("denied")
	for ship in ships:
		# Jammed drives take no charge, so they must not drain the guns either.
		if ship["state"] != "charging" or drives_jammed():
			continue
		var amount = minf(minf(CHARGE_RATE * (1.4 if Campaign.has("overcharge") else 1.0) * dt, maxf(energy, 0.0)), charge_needed - ship["charge"])
		ship["charge"] += amount
		energy -= amount
		if ship["charge"] >= charge_needed - 0.01:
			ship["state"] = "ready"
			message.emit("%s IS READY TO JUMP" % ship["name"], hud.TEAL)
			AudioManager.play("deposit")
	energy = clampf(energy, 0.0, energy_cap())
	_last_net = lerpf(_last_net, (energy - before) / maxf(dt, 0.0001), 0.1)
	swarm.shield_pos = station["pos"]
	swarm.shield_radius = SHIELD_RADIUS if shield_on else 0.0
	_shield_view.visible = shield_on
	_shield_view.position = station["pos"]

func _update_ships(dt: float) -> void:
	for ship in ships:
		if ship["state"] != "away":
			continue
		ship["timer"] -= dt
		if ship["timer"] <= 0.0:
			ship["state"] = "idle" if ship["charge"] < charge_needed else "ready"
			ship["node"].visible = true
			var haul = roundi(GATHER_YIELD * Campaign.destination["richness"] * randf_range(0.85, 1.2))
			materials += haul
			message.emit("%s RETURNED WITH %d MATERIALS" % [ship["name"], haul], hud.TEAL)
			AudioManager.play("deposit")

## Rigs dig by themselves and send ore home in pods.
func _update_mining(dt: float) -> void:
	for i in range(rigs.size() - 1, -1, -1):
		var rig = rigs[i]
		rig["pos"] = rig["rock"]["pos"]
		if rig["hull"] <= 0.0:
			rig["rock"]["rig"] = null
			rigs.remove_at(i)
			continue
		rig["timer"] -= dt
		if rig["timer"] > 0.0:
			continue
		rig["timer"] = RIG_CYCLE
		var load_size = minf(RIG_LOAD * (1.5 if Campaign.has("veins") else 1.0), rig["rock"]["ore"])
		rig["rock"]["ore"] -= load_size
		_pods.append({"from": rig["pos"], "age": 0.0, "load": load_size})
		if rig["rock"]["ore"] <= 0.0:
			message.emit("ASTEROID MINED OUT. RIG RECOVERED FOR 20", hud.AMBER)
			materials += 20
			# Swarm already on its way must not go on attacking it.
			rig["hull"] = 0.0
			rig["node"].queue_free()
			rig["rock"]["node"].visible = false
			asteroids.erase(rig["rock"])
			rigs.remove_at(i)
	for i in range(_pods.size() - 1, -1, -1):
		_pods[i]["age"] += dt
		if _pods[i]["age"] >= POD_TIME:
			ore += _pods[i]["load"]
			_pods.remove_at(i)

func _pod_position(pod: Dictionary) -> Vector3:
	var t = pod["age"] / POD_TIME
	var p = pod["from"].lerp(station["pos"], smoothstep(0.0, 1.0, t))
	# Bow the path outward so pods never cut through the planet.
	var lift = sin(t * PI) * pod["from"].distance_to(station["pos"]) * 0.35
	return p + (p.normalized() if p.length() > 1.0 else Vector3.UP) * lift

## Ore becomes materials, and materials become ammo and repairs.
func _update_factory(dt: float) -> void:
	var made = 0.0
	for r in modules_of("refinery"):
		r["status"] = "NO ORE" if ore <= 0.0 else ("NO POWER" if energy < 1.0 else "WORKING")
		if r["status"] == "WORKING":
			var used = minf(REFINERY_SMELT * dt, ore)
			ore -= used
			energy -= MACHINE_ENERGY * dt
			made += used * REFINERY_YIELD
	var slow = minf(CORE_SMELT * dt, ore)
	ore -= slow
	made += slow
	materials += made
	smelt_rate = lerpf(smelt_rate, made / maxf(dt, 0.0001), 1.0 - exp(-1.5 * dt))
	for f in modules_of("factory"):
		_run_factory(f, dt)
	_parcel_timer -= dt
	if _parcel_timer <= 0.0:
		_parcel_timer = 0.8
		for r in modules_of("refinery"):
			if r["status"] == "WORKING":
				for f in modules_of("factory"):
					_send_parcel(r, f, Color(2.2, 1.2, 0.4))
	for i in range(_parcels.size() - 1, -1, -1):
		_parcels[i]["age"] += dt
		if _parcels[i]["age"] >= PARCEL_TIME:
			_parcels.remove_at(i)

func _run_factory(f: Dictionary, dt: float) -> void:
	var recipe = RECIPES[f["recipe"]]
	if f["recipe"] == "off":
		f["status"] = "OFF"
		return
	if f["paid"] == 0:
		# Between batches: check there is a use for another one, and pay for it.
		if not _wants(f["recipe"]):
			f["status"] = "NO DAMAGE" if f["recipe"] == "plates" else "FULL"
			return
		if materials < recipe["cost"] + FACTORY_RESERVE:
			f["status"] = "SAVING"
			return
		materials -= recipe["cost"]
		f["paid"] = recipe["cost"]
	if energy < 1.0:
		f["status"] = "NO POWER"
		return
	f["status"] = "WORKING"
	energy -= MACHINE_ENERGY * dt
	f["progress"] += dt / recipe["time"]
	if f["progress"] < 1.0:
		return
	f["progress"] = 0.0
	f["paid"] = 0
	match f["recipe"]:
		"missiles":
			missiles_stocked = maxi(missiles_stocked, mini(missiles_stocked + 1, missile_cap()))
			for rack in modules_of("launcher").slice(0, 1):
				_send_parcel(f, rack, Color(2.4, 0.5, 0.4))
		"shells":
			shells = minf(shells + 20.0, MAX_SHELLS)
			for gun in defenses().filter(func(m): return m["type"] in ["turret", "flak", "railgun"]):
				_send_parcel(f, gun, Color(2.2, 1.8, 0.8))
		"plates":
			var patient = _most_damaged()
			if patient:
				patient["hull"] = minf(patient["hull"] + PLATE_REPAIR, 100.0)

func _wants(recipe: String) -> bool:
	match recipe:
		"missiles": return missiles_stocked < missile_cap()
		"shells": return shells <= MAX_SHELLS - 20.0
	return not _most_damaged().is_empty()

func _most_damaged() -> Dictionary:
	var worst = {}
	for target in [station] + ships.filter(func(s): return s["state"] not in ["away", "lost"]):
		if target["hull"] < 100.0 and (worst.is_empty() or target["hull"] < worst["hull"]):
			worst = target
	return worst

## Switch a factory to its next recipe. An unfinished batch is paid back.
func next_recipe(f: Dictionary) -> void:
	var names = RECIPES.keys()
	f["recipe"] = names[(names.find(f["recipe"]) + 1) % names.size()]
	materials += f["paid"]
	f["paid"] = 0
	f["progress"] = 0.0
	AudioManager.play("build")

func _send_parcel(from: Dictionary, to: Dictionary, color: Color) -> void:
	if from.has("node") and to.has("node") and _parcels.size() < 60:
		_parcels.append({"from": from, "to": to, "color": color, "age": 0.0})

## Parcels ride along the station's arms: in to the tower, then out again.
func _parcel_position(p: Dictionary, age: float) -> Vector3:
	var t = clampf(age / PARCEL_TIME, 0.0, 1.0)
	var a = _muzzle(p["from"])
	var b = _muzzle(p["to"])
	var hub = station["pos"] + Vector3(0, 0.55, 0)
	return a.lerp(hub, t * 2.0) if t < 0.5 else hub.lerp(b, t * 2.0 - 1.0)

## Spend heavy shells on a shot. Without them the shot is simply a normal one.
func _use_shells(amount: float) -> float:
	if shells < amount:
		return 1.0
	shells -= amount
	return SHELL_BOOST

func _update_rewards(dt: float) -> void:
	if Campaign.has("siphon"):
		energy = minf(energy + (kills - _siphoned) / 12.0, energy_cap())
	_siphoned = kills
	if Campaign.has("salvage"):
		materials += (kills - _salvaged) / 25.0
	_salvaged = kills
	if Campaign.has("loader"):
		_loader_timer += dt
		if _loader_timer >= 8.0:
			_loader_timer = 0.0
			missiles_stocked = mini(missiles_stocked + 1, maxi(missile_cap(), missiles_stocked))

# ── Waves ───────────────────────────────────────────────

## The swarm hunts heat, so every refinery and factory makes its waves bigger.
func industry_heat() -> float:
	return HEAT_PER_MACHINE * (count_of("refinery") + count_of("factory"))

func wave_size(number: int) -> int:
	return mini(int(900 * pow(1.6, number - 1) * (1.0 + (Campaign.system - 1) * 1.3) * Campaign.destination["threat"] * (1.0 + industry_heat())), 13000)

func _pick_direction() -> void:
	next_direction = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	next_direction.y = randf_range(-0.25, 0.25)
	next_direction = next_direction.normalized()

## True until the queen is dead in the last system. She jams the jump drives.
func queen_jams() -> bool:
	return Campaign.system >= Campaign.SYSTEMS_TO_WIN and not queen_dead

## True while she is in the system. Ships keep the charge they have.
func drives_jammed() -> bool:
	return queen != null and not queen_dead

func queen_is_next() -> bool:
	return queen_jams() and queen == null and wave + 1 == QUEEN_WAVE

func _summon_queen() -> void:
	queen = Queen.new()
	queen.world = self
	add_child(queen)
	queen.global_position = next_direction * 100.0
	swarm.boss = queen
	camera.pull_back()
	hud.announce("THE SWARM QUEEN IS HERE. KILL HER TO FREE THE JUMP DRIVES", hud.RED)

func queen_killed() -> void:
	queen_dead = true
	swarm.boss = null
	hud.announce("THE QUEEN IS DEAD. THE DRIVES ARE FREE: JUMP!", hud.TEAL)
	# Her brood dies with her.
	for g in swarm.groups:
		kills += g.count
		g.count = 0

func queen_beam(from: Vector3, to: Vector3) -> void:
	_beam(from, to, Color(4.0, 0.5, 0.4), 0.7, 0.7)

## Damage an area. Heavy weapons hurt the queen far more than light ones.
func _blast(center: Vector3, radius: float, damage: int = 1, queen_damage: float = 1.0) -> int:
	if queen != null and queen.global_position.distance_to(center) < radius + queen.RADIUS + 0.1:
		queen.hurt(QUEEN_HEAVY if damage >= HEAVY_DAMAGE else queen_damage)
	return swarm.kill_sphere(center, radius, damage)

func _pierce(from: Vector3, dir: Vector3, length: float, radius: float, damage: int) -> int:
	if queen != null:
		var along = clampf((queen.global_position - from).dot(dir), 0.0, length)
		if (from + dir * along).distance_to(queen.global_position) < radius + queen.RADIUS:
			queen.hurt(QUEEN_HEAVY * 2.0)
	return swarm.kill_line(from, dir, length, radius, damage)

func breach(target: Dictionary, amount: float) -> void:
	target["breach"] = minf(target.get("breach", 0.0) + amount, MAX_BREACH)

## How a wave splits into types. New types arrive one at a time.
func wave_mix(number: int) -> Dictionary:
	var level = (Campaign.system - 1) * 2 + number
	var amount = wave_size(number)
	var mix = {}
	if level >= 2:
		# Fewer ships to chase means fewer darts, or a lone ship has no chance.
		mix["dart"] = int(amount * minf(0.08 + level * 0.01, 0.16) * ships_left() / 3.0)
	if level >= 3 and not rigs.is_empty():
		mix["hunter"] = int(amount * 0.1)
	if level >= 4:
		mix["shellback"] = int(amount * minf(0.03 + level * 0.01, 0.15))
	var rest = amount
	for type in mix:
		rest -= mix[type]
	mix["drifter"] = rest
	return mix

func _update_waves(dt: float) -> void:
	if queen != null:
		# From here on she brings the swarm herself.
		return
	var before = next_wave
	next_wave -= dt
	if before > 10.0 and next_wave <= 10.0:
		message.emit("THE QUEEN ARRIVES IN 10 SECONDS" if queen_is_next() else "SWARM ARRIVING IN 10 SECONDS", hud.RED)
		AudioManager.play("alarm")
	if next_wave > 0.0:
		return
	if queen_is_next():
		wave += 1
		AudioManager.play("alarm")
		_summon_queen()
		return
	wave += 1
	next_wave = WAVE_GAP - (Campaign.system - 1) * 5.0
	# Drifters mostly take the station, with a part peeling off toward the fleet.
	var exposed = ships.filter(func(s): return s["state"] not in ["away", "lost"])
	var targets = {"drifter": [station, station, station], "dart": exposed if exposed else [station], "hunter": rigs, "shellback": [station]}
	if not exposed.is_empty():
		targets["drifter"].append(exposed.pick_random())
	var mix = wave_mix(wave)
	for type in mix:
		if mix[type] <= 0:
			continue
		swarm.spawn_wave(mix[type], next_direction, targets[type], 1.0 + Campaign.system * 0.05, type)
		if TYPE_WARNINGS.has(type) and type not in Campaign.met:
			Campaign.met.append(type)
			hud.announce("NEW SWARM TYPE   " + TYPE_WARNINGS[type], Swarm.TYPES[type]["tint"].lightened(0.3))
	message.emit("WAVE %d: %d CONTACTS" % [wave, wave_size(wave)], hud.RED)
	AudioManager.play("alarm")
	_pick_direction()

func _update_swarm(dt: float) -> void:
	for g in swarm.groups:
		# A ship that jumped away or died is no use as a target any more.
		if not is_same(g.target, station) and (g.target["state"] == "away" or g.target["hull"] <= 0.0):
			# Hunters move on to another rig while there is one.
			g.target = rigs.pick_random() if g.type == "hunter" and not rigs.is_empty() else station
	kills += swarm.step(dt)
	_hurt_timer -= dt
	for g in swarm.groups:
		if g.hits > 0:
			var bites = g.hits * Swarm.TYPES[g.type]["bite"] * STRIKE_DAMAGE
			breach(g.target, bites)
	if shield_on:
		station["breach"] = 0.0
	for target in [station] + ships + rigs:
		var open = target.get("breach", 0.0)
		if open <= 0.0:
			continue
		if target.get("state", "") == "away":
			target["breach"] = 0.0
			continue
		var loss = minf(open, MAX_LOSS * dt)
		target["breach"] = open - loss
		_strike(target, loss / STRIKE_DAMAGE)

func _strike(target: Dictionary, hits: float) -> void:
	if over or target["hull"] <= 0.0:
		return
	target["hull"] = maxf(target["hull"] - hits * STRIKE_DAMAGE * (1.0 - 0.25 * target.get("armor", 0)), 0.0)
	if _hurt_timer <= 0.0:
		_hurt_timer = 0.25
		Effects.sparks(self, target["pos"] + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0, Color(1.0, 0.5, 0.2))
		AudioManager.play("hurt", null, -8.0)
	if target["hull"] > 0.0:
		return
	Effects.explosion(self, target["pos"], 6.0)
	AudioManager.play("explosion")
	target["node"].visible = false
	if is_same(target, station):
		_finish("lost")
	else:
		target["state"] = "lost"
		if target.has("line"):
			target["line"].visible = false
		if target.has("rock"):
			target["node"].queue_free()
		message.emit("%s WAS DESTROYED" % target["name"], hud.RED)
		if ships.all(func(s): return s["state"] == "lost"):
			_finish("lost")

# ── Defenses ────────────────────────────────────────────

func _update_weapons(dt: float) -> void:
	_animate_station(dt)
	_update_drones(dt)
	if energy < 1.0 or not swarm.enemies_present():
		return
	var haste = 2.0 if Campaign.has("stand") and station["hull"] < 40.0 else 1.0
	for w in defenses():
		if w["type"] in ["launcher", "drones"]:
			continue
		w["cool"] = w.get("cool", 0.0) - dt * haste
		if w["cool"] > 0.0:
			continue
		# Nothing in reach: look again shortly rather than every frame.
		w["cool"] = 0.2
		match w["type"]:
			"turret": _fire_turret(w)
			"flak": _fire_flak(w)
			"laser": _fire_laser(w)
			"railgun": _fire_railgun(w)

func _reach(base: float, weapon: Dictionary) -> float:
	return (base + (weapon["rank"] - 1) * 1.5) * (1.3 if Campaign.has("optics") else 1.0)

func _fire_turret(w: Dictionary) -> void:
	var from = _muzzle(w)
	for shot in 2 if w["rank"] >= 3 else 1:
		var hit = swarm.find_near(station["pos"], _reach(TURRET_RANGE, w))
		if hit == null:
			return
		w["cool"] = TURRET_INTERVAL
		energy -= TURRET_ENERGY
		_aim(w, hit)
		_turret_hit(w, from, hit, _use_shells(0.1))
		if Campaign.has("chain"):
			var second = swarm.find_near(hit + Vector3(randfn(0, 3), randfn(0, 3), randfn(0, 3)), 7.0)
			if second != null:
				_turret_hit(w, hit, second)
	if randf() < 0.35:
		AudioManager.play("turret", null, -16.0)

func _turret_hit(w: Dictionary, from: Vector3, at: Vector3, boost: float = 1.0) -> void:
	var spot = at + Vector3(randfn(0, 0.3), randfn(0, 0.3), randfn(0, 0.3))
	credit(w, _blast(spot, (0.9 + (w["rank"] - 1) * 0.12 + (0.6 if w["rank"] >= 5 else 0.0)) * boost))
	_beam(from, spot, Color(3.0, 1.8, 0.7), 0.03, 0.1)

func _fire_flak(w: Dictionary) -> void:
	var from = _muzzle(w)
	for shot in 2 if w["rank"] >= 3 else 1:
		var hit = swarm.find_near(station["pos"] + Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5)), FLAK_RANGE)
		if hit == null:
			return
		w["cool"] = 1.3 - w["rank"] * 0.08
		energy -= 1.2
		_aim(w, hit)
		var radius = (2.6 + w["rank"] * 0.15 + (1.0 if w["rank"] >= 5 else 0.0)) * (1.4 if Campaign.has("fuses") else 1.0) * _use_shells(2.0)
		credit(w, _blast(hit, radius, 1, 9.0))
		_beam(from, hit, Color(2.4, 1.0, 0.3), 0.04, 0.12)
		Effects.explosion(self, hit, radius * 0.45)
	AudioManager.play("cannon", null, -14.0)

func _fire_laser(w: Dictionary) -> void:
	var from = _muzzle(w)
	for beam in 2 if w["rank"] >= 3 else 1:
		var near_point = station["pos"] if beam == 0 else station["pos"] + Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6))
		var hit = swarm.find_near(near_point, _reach(LASER_RANGE, w))
		if hit == null:
			return
		w["cool"] = 0.08
		energy -= 0.3
		if beam == 0:
			_aim(w, hit)
		credit(w, _blast(hit, 1.0 + w["rank"] * 0.08 + (0.7 if w["rank"] >= 5 else 0.0)))
		_beam(from, hit, Color(0.5, 3.0, 2.0), 0.07, 0.1)

func _fire_railgun(w: Dictionary) -> void:
	var from = _muzzle(w)
	for c in swarm.clusters.slice(0, 12):
		if from.distance_to(c["pos"]) > RAIL_RANGE or _planet_blocks(from, c["pos"]):
			continue
		var dir = (c["pos"] - from).normalized()
		w["cool"] = 3.6 - w["rank"] * 0.25
		if w["rank"] >= 5:
			# Two quick shots, then the full reload.
			w["second"] = not w.get("second", false)
			if w["second"]:
				w["cool"] = 0.35
		energy -= 0.0 if Campaign.has("coils") else 6.0
		_aim(w, c["pos"])
		credit(w, _pierce(from, dir, RAIL_RANGE, (1.1 + w["rank"] * 0.08) * (1.6 if w["rank"] >= 3 else 1.0) * _use_shells(4.0), HEAVY_DAMAGE))
		_beam(from, from + dir * RAIL_RANGE, Color(1.2, 2.2, 4.0), 0.16, 0.45)
		AudioManager.play("cannon", null, -4.0)
		return

func _planet_blocks(from: Vector3, to: Vector3) -> bool:
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO, from, to).length() < PLANET_RADIUS + 0.5

func _update_drones(dt: float) -> void:
	# Escorts leave and return with the ship they guard.
	_drones = _drones.filter(func(d): return is_same(d["home"], station) or d["home"]["state"] not in ["away", "lost"])
	var wings = modules_of("drones").map(func(b): return [b, station, _muzzle(b)])
	for ship in ships:
		if ship["escort"] != null and ship["state"] not in ["away", "lost"]:
			wings.append([ship["escort"], ship, ship["pos"]])
	for wing in wings:
		var bay = wing[0]
		var guards_station = is_same(wing[1], station)
		var wanted = 2 + bay["rank"] + (2 if guards_station and Campaign.has("wing") else 0)
		var flying = _drones.filter(func(d): return is_same(d["bay"], bay)).size()
		if flying < wanted:
			_drones.append({"bay": bay, "home": wing[1], "pos": wing[2], "vel": station["pos"].normalized() * 6.0, "goal": null, "think": randf() * 0.2, "phase": randf() * TAU})
	for d in _drones:
		var rank = d["bay"]["rank"]
		var home = d["home"]["pos"]
		d["think"] -= dt
		if d["think"] <= 0.0:
			d["think"] = 0.2
			var leash = (DRONE_RANGE if is_same(d["home"], station) else ESCORT_RANGE) * (1.6 if rank >= 5 else 1.0)
			d["goal"] = swarm.find_near(d["pos"], 16.0)
			if d["goal"] == null or d["goal"].distance_to(home) > leash:
				d["goal"] = swarm.find_near(home, leash)
			if is_same(d["home"], station):
				# A rig under attack comes first, however far out it is.
				for rig in rigs:
					var threat = swarm.find_near(rig["pos"], 12.0)
					if threat != null:
						d["goal"] = threat
						break
			if d["goal"] != null and d["goal"].distance_to(d["pos"]) < 3.0:
				credit(d["bay"], _blast(d["goal"], 1.1 + rank * 0.1))
				_beam(d["pos"], d["goal"], Color(0.8, 3.0, 1.4), 0.04, 0.08)
		var goal = d["goal"]
		if goal == null:
			var a = d["phase"] + clock * 0.9
			goal = home + Vector3(cos(a), 0.35 * sin(a * 2.0), sin(a)) * (3.2 if is_same(d["home"], station) else 1.8)
		var speed = 26.0 if rank >= 3 else 18.0
		var want = (goal - d["pos"]).limit_length(6.0) / 6.0 * speed
		var height = d["pos"].length()
		if height < PLANET_RADIUS + 2.0:
			want += d["pos"] / height * 20.0
		d["vel"] = d["vel"].lerp(want, 1.0 - exp(-4.0 * dt))
		d["pos"] += d["vel"] * dt

func _beam(from: Vector3, to: Vector3, color: Color, width: float, life: float) -> void:
	_tracers.append({"from": from, "to": to, "color": color, "width": width, "life": life, "full": life})

func launch_salvo() -> void:
	if not _launch_queue.is_empty() or over:
		return
	if missiles_stocked <= 0:
		message.emit("NO MISSILES: BUILD MORE WITH MATERIALS", hud.RED)
		AudioManager.play("denied")
		return
	if not swarm.enemies_present():
		message.emit("NO TARGET: HOLD FIRE UNTIL THE SWARM ARRIVES", hud.AMBER)
		AudioManager.play("denied")
		return
	# Every rack fires three, and one more for each rank it has earned.
	for rack in modules_of("launcher"):
		for i in 2 + rack["rank"]:
			if _launch_queue.size() < missiles_stocked:
				_launch_queue.append(rack)

func _update_missiles(dt: float) -> void:
	_launch_timer -= dt
	if not _launch_queue.is_empty() and _launch_timer <= 0.0:
		_launch_timer = 0.18
		missiles_stocked -= 1
		_spawn_missile(_launch_queue.pop_front())
	if paint_target != null and not swarm.enemies_present():
		paint_target = null
	for i in range(_missiles.size() - 1, -1, -1):
		var m = _missiles[i]
		m["age"] += dt
		var goal = _missile_goal(m)
		if goal != null:
			var want = (goal - m["pos"]).normalized() * 20.0
			var height = m["pos"].length()
			if height < PLANET_RADIUS + 4.0:
				want += m["pos"] / height * 25.0
			m["vel"] = m["vel"].lerp(want, 1.0 - exp(-1.8 * dt))
		m["pos"] += m["vel"] * dt
		m["trail"].append(m["pos"])
		if m["trail"].size() > 160:
			m["trail"].remove_at(0)
		if goal == null and m["age"] > 1.0 or m["age"] > 14.0 or (goal != null and m["pos"].distance_to(goal) < 2.0):
			_detonate(m["pos"], m["rack"])
			_missiles.remove_at(i)

## Each missile takes a different crowded region, so a salvo spreads out. A
## painted target comes first, and follows the crowd nearest to the mark.
func _missile_goal(m: Dictionary) -> Variant:
	var clusters = swarm.clusters
	if clusters.is_empty():
		return null
	if paint_target != null:
		var nearest = _cluster_near(paint_target)
		paint_target = nearest
		return nearest + m["offset"]
	if m["goal"] != null:
		m["goal"] = _cluster_near(m["goal"])
	else:
		m["goal"] = clusters[mini(m["index"] % 5, clusters.size() - 1)]["pos"]
	return m["goal"]

func _cluster_near(point: Vector3) -> Vector3:
	var best = swarm.clusters[0]["pos"]
	var best_score = -INF
	for c in swarm.clusters:
		var score = c["count"] * 0.05 - c["pos"].distance_to(point)
		if score > best_score:
			best_score = score
			best = c["pos"]
	return best

func _spawn_missile(rack: Dictionary) -> void:
	var out = station["pos"].normalized()
	var kick = (out + Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.5))).normalized() * 9.0
	_missiles.append({"rack": rack, "pos": station["pos"], "vel": kick, "age": 0.0, "goal": null, "index": _missiles.size(),
		"offset": Vector3(randfn(0, 2), randfn(0, 2), randfn(0, 2)), "trail": [station["pos"]]})
	AudioManager.play("cannon", null, -10.0)

func _detonate(pos: Vector3, rack: Dictionary) -> void:
	var radius = BLAST_RADIUS + (rack["rank"] - 1) * 0.4 + (1.2 if rack["rank"] >= 3 else 0.0)
	var killed = _blast(pos, radius, HEAVY_DAMAGE)
	Effects.explosion(self, pos, radius * 0.7)
	if Campaign.has("cluster") or rack["rank"] >= 5:
		for i in 3:
			var spot = pos + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized() * radius * 1.3
			killed += _blast(spot, radius * 0.55, HEAVY_DAMAGE)
			Effects.explosion(self, spot, radius * 0.4)
	credit(rack, killed)
	AudioManager.play("explosion", null, -8.0)
	if killed > 0:
		hud.show_kills(pos, killed)

# ── Lines ───────────────────────────────────────────────

func _draw_lines(dt: float) -> void:
	for o in [station] + ships:
		if o["drawn"] != o["radius"]:
			o["drawn"] = o["radius"]
			_draw_orbit(o)
	_tracer_mesh.clear_surfaces()
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["life"] -= dt
		if _tracers[i]["life"] <= 0.0:
			_tracers.remove_at(i)
	if _tracers.is_empty() and _missiles.is_empty() and _pods.is_empty() and _drones.is_empty() and _parcels.is_empty() and (queen == null or queen.lance <= 0.0):
		return
	var aiming = queen != null and queen.lance > 0.0
	if aiming or not _tracers.is_empty() or not _drones.is_empty() or not _parcels.is_empty():
		_tracer_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in _tracers:
			_ribbon(t["from"], t["to"], t["width"], Color(t["color"], t["life"] / t["full"]))
		for d in _drones:
			_ribbon(d["pos"] - d["vel"].normalized() * 0.3, d["pos"], 0.05, Color(0.4, 1.8, 1.1, 1.0))
		if aiming:
			var charge = 1.0 - queen.lance / queen.LANCE_WARNING
			_ribbon(queen._mouth(), station["pos"], 0.05 + charge * 0.2, Color(2.5, 0.3, 0.2, 0.25 + charge * 0.6))
		for p in _parcels:
			_ribbon(_parcel_position(p, p["age"]), _parcel_position(p, p["age"] + 0.05), 0.06, p["color"])
		_tracer_mesh.surface_end()
	if _missiles.is_empty() and _pods.is_empty():
		return
	_tracer_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for pod in _pods:
		var ahead = {"from": pod["from"], "age": minf(pod["age"] + 0.12, POD_TIME)}
		_tracer_mesh.surface_set_color(Color(0.6, 2.2, 1.6, 1.0))
		_tracer_mesh.surface_add_vertex(_pod_position(pod))
		_tracer_mesh.surface_add_vertex(_pod_position(ahead))
	for m in _missiles:
		var trail = m["trail"]
		_tracer_mesh.surface_set_color(Color(4, 4, 4, 1))
		_tracer_mesh.surface_add_vertex(m["pos"])
		_tracer_mesh.surface_add_vertex(m["pos"] - m["vel"].normalized() * 0.9)
		for k in range(1, trail.size()):
			_tracer_mesh.surface_set_color(Color(1.6, 0.8, 0.3, float(k) / trail.size() * 0.7))
			_tracer_mesh.surface_add_vertex(trail[k - 1])
			_tracer_mesh.surface_add_vertex(trail[k])
	_tracer_mesh.surface_end()

## A flat strip turned toward the camera, never thinner than about a pixel.
func _ribbon(from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var eye = camera.global_position
	var side = (to - from).cross(eye - from).normalized()
	var a = side * maxf(width, eye.distance_to(from) * 0.0011) * 0.5
	var b = side * maxf(width, eye.distance_to(to) * 0.0011) * 0.5
	for v in [from - a, from + a, to + b, from - a, to + b, to - b]:
		_tracer_mesh.surface_set_color(color)
		_tracer_mesh.surface_add_vertex(v)

func _draw_orbit(o: Dictionary) -> void:
	var mesh = o["line"].mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _line_material())
	mesh.surface_set_color(Color(0.25, 0.85, 0.7, 0.55) if is_same(o, station) else Color(0.6, 0.6, 0.75, 0.28))
	for i in 129:
		mesh.surface_add_vertex(_orbit_point(o["radius"], TAU * i / 128.0, o["tilt"]))
	mesh.surface_end()

# ── Orders ──────────────────────────────────────────────

func _spend(cost: float) -> bool:
	if materials < cost:
		message.emit("NOT ENOUGH MATERIALS: SEND A SHIP TO GATHER", hud.RED)
		AudioManager.play("denied")
		return false
	materials -= cost
	return true

func build_rig() -> bool:
	var free_rocks = asteroids.filter(func(r): return r["rig"] == null)
	if free_rocks.is_empty():
		message.emit("NO FREE ASTEROID LEFT TO MINE", hud.AMBER)
		AudioManager.play("denied")
		return false
	if not _spend(MODULES["rig"]["cost"]):
		return false
	free_rocks.sort_custom(func(a, b): return a["ore"] > b["ore"])
	var rock = free_rocks[0]
	var rig = {"name": "MINING RIG", "rock": rock, "pos": rock["pos"], "hull": 25.0, "state": "mining", "timer": RIG_CYCLE, "node": Models.rig()}
	rock["node"].add_child(rig["node"])
	rock["rig"] = rig
	rigs.append(rig)
	message.emit("MINING RIG STARTED: %d ORE" % rock["ore"], hud.TEAL)
	AudioManager.play("build")
	return true

func build(type: String) -> bool:
	if type == "rig":
		return build_rig()
	if type == "factory" and count_of("factory") >= MAX_FACTORIES:
		message.emit("ALL %d FACTORY BAYS ARE IN USE" % MAX_FACTORIES, hud.AMBER)
		AudioManager.play("denied")
		return false
	if modules.size() > SLOTS:
		message.emit("NO ROOM LEFT ON THE STATION", hud.RED)
		AudioManager.play("denied")
		return false
	if not _spend(MODULES[type]["cost"]):
		return false
	add_module(type)
	_rebuild_station_model()
	message.emit("%s ONLINE" % MODULES[type]["name"], hud.TEAL)
	AudioManager.play("build")
	return true

func build_missile() -> bool:
	if missiles_stocked >= missile_cap():
		message.emit("MISSILE RACKS FULL", hud.AMBER)
		AudioManager.play("denied")
		return false
	if not _spend(MISSILE_COST):
		return false
	missiles_stocked += 1
	AudioManager.play("build")
	return true

func repair() -> bool:
	if station["hull"] >= 100.0 or not _spend(REPAIR_COST):
		return false
	station["hull"] = minf(station["hull"] + 25.0, 100.0)
	AudioManager.play("build")
	return true

func toggle_shield() -> void:
	if count_of("shield") == 0:
		message.emit("BUILD A SHIELD MODULE FIRST", hud.AMBER)
		AudioManager.play("denied")
		return
	if shield_on and Campaign.has("burst"):
		var killed = _blast(station["pos"], SHIELD_RADIUS * 2.6, HEAVY_DAMAGE)
		kills += killed
		Effects.explosion(self, station["pos"], SHIELD_RADIUS * 1.8)
		AudioManager.play("explosion")
		if killed > 0:
			hud.show_kills(station["pos"], killed)
	shield_on = not shield_on and energy > 5.0
	AudioManager.play("build" if shield_on else "denied")

func change_orbit(step_size: float) -> void:
	station["goal_radius"] = clampf(station["goal_radius"] + step_size, MIN_ORBIT, MAX_ORBIT)

func order_gather(ship: Dictionary) -> void:
	if ship["state"] in ["away", "lost"]:
		return
	ship["state"] = "away"
	ship["timer"] = GATHER_TIME
	ship["node"].visible = false
	message.emit("%s LEFT TO GATHER MATERIALS" % ship["name"], hud.TEAL)

func _ship_here(ship: Dictionary) -> bool:
	return ship["state"] not in ["away", "lost"] and not over

func repair_ship(ship: Dictionary) -> bool:
	if not _ship_here(ship) or ship["hull"] >= 100.0 or not _spend(REPAIR_COST):
		return false
	ship["hull"] = minf(ship["hull"] + SHIP_REPAIR, 100.0)
	AudioManager.play("build")
	return true

func armor_ship(ship: Dictionary) -> bool:
	if not _ship_here(ship) or ship["armor"] >= ARMOR_COSTS.size() or not _spend(ARMOR_COSTS[ship["armor"]]):
		return false
	ship["armor"] += 1
	message.emit("%s ARMOR LEVEL %d" % [ship["name"], ship["armor"]], hud.TEAL)
	AudioManager.play("build")
	return true

func escort_ship(ship: Dictionary) -> bool:
	if not _ship_here(ship) or ship["escort"] != null or not _spend(ESCORT_COST):
		return false
	ship["escort"] = {"title": ship["name"] + " ESCORT", "type": "drones", "kills": 0, "rank": 1}
	message.emit("ESCORT WING ASSIGNED TO %s" % ship["name"], hud.TEAL)
	AudioManager.play("build")
	return true

func order_charge(ship: Dictionary) -> void:
	if ship["state"] == "charging":
		ship["state"] = "idle"
	elif ship["state"] == "idle":
		ship["state"] = "charging"

func ready_count() -> int:
	return ships.filter(func(s): return s["state"] == "ready").size()

func ships_left() -> int:
	return ships.filter(func(s): return s["state"] != "lost").size()

## Jump with every charged ship. Anything not charged is left behind.
func jump() -> void:
	if ready_count() == 0 or over:
		message.emit("NO SHIP IS CHARGED YET", hud.RED)
		AudioManager.play("denied")
		return
	if queen_jams():
		message.emit("THE QUEEN IS JAMMING THE JUMP DRIVES", hud.RED)
		AudioManager.play("denied")
		return
	for ship in ships:
		if ship["state"] == "ready":
			Effects.sparks(self, ship["pos"], Color(0.5, 0.8, 1.0))
			ship["node"].visible = false
	_finish("jumped")

func _finish(result: String) -> void:
	if over:
		return
	over = true
	shield_on = false
	_shield_view.visible = false
	swarm.shield_radius = 0.0
	Campaign.total_kills += kills
	if result == "jumped":
		Campaign.ships = ships.filter(func(s): return s["state"] == "ready").map(func(s): return {"name": s["name"], "hull": minf(s["hull"] + 25.0, 100.0), "armor": s["armor"], "escort": s["escort"]})
		Campaign.materials = int(materials * 0.5) + 60
		Campaign.skill_points += ready_count()
		# The production line is the one thing that is never left behind.
		Campaign.industry = (modules_of("refinery") + modules_of("factory")).map(func(m): return {"type": m["type"], "recipe": m.get("recipe", "")})
		# One defense fits on each ship that jumps. The best ones go first.
		var veterans = defenses()
		veterans.sort_custom(func(a, b): return a["kills"] > b["kills"])
		Campaign.carried = veterans.slice(0, ready_count() + (2 if Campaign.has("berth") else 0)).map(func(m): return {"type": m["type"], "kills": m["kills"], "rank": m["rank"]})
		if Campaign.system >= Campaign.SYSTEMS_TO_WIN:
			result = "won"
			# Only this campaign's own save: an older one is not ours to remove.
			if Campaign.saved:
				Campaign.delete_save()
		else:
			Campaign.choosing = true
			Campaign.offers = Campaign.roll_destinations()
			Campaign.summary = {"waves": wave, "ships_lost": ships.size() - ready_count()}
			_save()
	AudioManager.play("explosion" if result == "lost" else "deposit")
	await get_tree().create_timer(1.6, true, false, true).timeout
	Engine.time_scale = 1.0
	ended.emit(result)

func _save() -> void:
	if not Campaign.save_game():
		push_warning("The campaign could not be saved.")

func continue_to(destination: Dictionary) -> void:
	Campaign.system += 1
	Campaign.destination = destination
	Campaign.choosing = false
	_save()
	get_tree().reload_current_scene()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
