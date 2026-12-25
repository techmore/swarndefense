extends Node3D

## Thousands of simple agents, simulated in groups on worker threads.
## Agents never look at each other. A shared flow field bends their paths, and
## that alone is enough to pull each group into flowing ribbons.

const GROUP_SIZE := 250
const SPEED := 9.0
const FLOW_STRENGTH := 7.5
const HIT_DISTANCE := 1.5
const CELL := 5.0

## hp is how much damage one agent takes, bite how hard it hits.
const TYPES := {
	"drifter": {"name": "DRIFTERS", "speed": 1.0, "flow": 1.0, "hp": 1, "bite": 1.0, "bulk": 1.0, "tint": Color(1.0, 0.04, 0.07)},
	"dart": {"name": "DARTS", "speed": 1.9, "flow": 0.45, "hp": 1, "bite": 1.5, "bulk": 0.8, "tint": Color(1.0, 0.6, 0.05)},
	"hunter": {"name": "HUNTERS", "speed": 1.2, "flow": 0.8, "hp": 2, "bite": 1.0, "bulk": 1.1, "tint": Color(0.55, 1.0, 0.1)},
	"shellback": {"name": "SHELLBACKS", "speed": 0.75, "flow": 0.6, "hp": 6, "bite": 5.0, "bulk": 2.3, "tint": Color(0.75, 0.25, 1.0)},
}

class Group:
	var type: String = "drifter"
	var hp: PackedByteArray = []
	var tough: int = 1
	var flow: float = FLOW_STRENGTH
	var count: int = 0
	var pos: PackedVector3Array = []
	var vel: PackedVector3Array = []
	var buffer: PackedFloat32Array = []
	## A Dictionary with a "pos" key, shared with the world so it keeps moving.
	var target: Dictionary
	var hits: int = 0
	var shield_kills: int = 0
	var phase: float = 0.0
	var speed: float = SPEED
	var view: MultiMeshInstance3D
	## Corners of the space this group fills, so weapons can skip far groups.
	var low: Vector3 = Vector3.ONE * -INF
	var high: Vector3 = Vector3.ONE * INF

	func remove(i: int) -> void:
		count -= 1
		pos[i] = pos[count]
		vel[i] = vel[count]
		hp[i] = hp[count]

	func step(dt: float, time: float, planet_radius: float, shield_pos: Vector3, shield_radius: float) -> void:
		hits = 0
		shield_kills = 0
		var goal: Vector3 = target["pos"]
		var t = time * 0.35 + phase
		var blend = 1.0 - exp(-1.6 * dt)
		var clearance = planet_radius + 5.0
		var i = count - 1
		while i >= 0:
			var p = pos[i]
			var to = goal - p
			var dist = to.length()
			if dist < HIT_DISTANCE:
				hits += 1
				remove(i)
				i -= 1
				continue
			# Calm the flow close to the target, or agents would circle forever.
			var calm = minf(dist / 18.0, 1.0)
			var want = to * (speed / dist) + Vector3(
				sin(p.y * 0.19 + t) + sin(p.z * 0.11 - t),
				sin(p.z * 0.17 + t * 1.2) + sin(p.x * 0.13 + t),
				sin(p.x * 0.18 - t) + sin(p.y * 0.12 + t * 0.8)) * (flow * 0.5 * calm)
			var height = p.length()
			if height < clearance:
				var up = p / height
				# Slide around the planet instead of through it.
				want -= up * minf(want.dot(up), 0.0)
				want += up * (clearance - height) * 3.0
			var v = vel[i].lerp(want, blend)
			p += v * dt
			if shield_radius > 0.0:
				var out = p - shield_pos
				var out_len = out.length()
				if out_len < shield_radius:
					if (i * 7 + int(time * 60.0)) % 90 == 0:
						shield_kills += 1
						remove(i)
						i -= 1
						continue
					var n = out / maxf(out_len, 0.001)
					p = shield_pos + n * shield_radius
					v = v.bounce(n) * 0.6
			pos[i] = p
			vel[i] = v
			i -= 1
		low = Vector3.ONE * INF
		high = Vector3.ONE * -INF
		for k in count:
			var o = k * 12
			var q = pos[k]
			low = low.min(q)
			high = high.max(q)
			buffer[o + 3] = q.x
			buffer[o + 7] = q.y
			buffer[o + 11] = q.z

	## Returns true if the damage was enough to kill it.
	func wound(i: int, damage: int) -> bool:
		if hp[i] > damage:
			hp[i] -= damage
			return false
		remove(i)
		return true

	func kill_sphere(center: Vector3, radius: float, damage: int) -> int:
		var killed = 0
		if center.clamp(low, high).distance_to(center) > radius:
			return 0
		var r2 = radius * radius
		for i in range(count - 1, -1, -1):
			if pos[i].distance_squared_to(center) < r2 and wound(i, damage):
				killed += 1
		return killed

	func kill_line(from: Vector3, dir: Vector3, length: float, radius: float, damage: int) -> int:
		var killed = 0
		var r2 = radius * radius
		for i in range(count - 1, -1, -1):
			var out = pos[i] - from
			var along = out.dot(dir)
			if along > 0.0 and along < length and (out - dir * along).length_squared() < r2 and wound(i, damage):
				killed += 1
		return killed

var groups: Array[Group] = []
var planet_radius: float = 10.0
var shield_pos: Vector3 = Vector3.ZERO
var shield_radius: float = 0.0
## Densest regions, most crowded first: {"pos", "count"}, where
## tough agents count for more. Refreshed a few times a second.
var clusters: Array = []
## The queen, while she is alive.
var boss: Node3D = null

var _time: float = 0.0
var _cluster_timer: float = 0.0
var _meshes: Dictionary = {}
var _dt: float = 0.0

func _ready() -> void:
	for type in TYPES:
		var mat = ShaderMaterial.new()
		mat.shader = load("res://scripts/shaders/swarm.gdshader")
		var tint = TYPES[type]["tint"]
		mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		mat.set_shader_parameter("bulk", TYPES[type]["bulk"])
		_meshes[type] = QuadMesh.new()
		_meshes[type].material = mat

func total_of(type: String) -> int:
	var n = 0
	for g in groups:
		if g.type == type:
			n += g.count
	return n

func total() -> int:
	var n = 0
	for g in groups:
		n += g.count
	return n

## Pass an origin to have them pour out of one spot instead of arriving from afar.
## targets are handed out round robin, so a wave splits between them.
func spawn_wave(amount: int, direction: Vector3, targets: Array, speed_scale: float, type: String = "drifter", origin: Variant = null) -> void:
	var info = TYPES[type]
	var side = direction.cross(Vector3.UP).normalized()
	var made = 0
	var index = 0
	while made < amount:
		var g = Group.new()
		g.count = mini(GROUP_SIZE, amount - made)
		g.target = targets[index % targets.size()]
		g.phase = randf() * 0.8
		g.type = type
		g.tough = info["hp"]
		g.flow = FLOW_STRENGTH * info["flow"]
		g.speed = SPEED * speed_scale * info["speed"] * randf_range(0.9, 1.1)
		g.hp.resize(g.count)
		g.hp.fill(g.tough)
		var center = direction * (112.0 + randf_range(-10.0, 25.0)) + side * randf_range(-24.0, 24.0) + Vector3.UP * randf_range(-12.0, 12.0)
		var depth = 20.0
		if origin != null:
			center = origin
			depth = 3.0
		g.buffer.resize(g.count * 12)
		for i in g.count:
			var spread = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 1.7
			g.pos.append(center + spread + direction * randf_range(-depth, depth) + side * sin(i * 0.02) * 2.0)
			g.vel.append(-direction * g.speed)
			g.buffer[i * 12] = 1.0
			g.buffer[i * 12 + 5] = 1.0
			g.buffer[i * 12 + 10] = 1.0
		_add_view(g)
		groups.append(g)
		made += g.count
		index += 1

func _add_view(g: Group) -> void:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _meshes[g.type]
	mm.instance_count = g.count
	g.view = MultiMeshInstance3D.new()
	g.view.multimesh = mm
	g.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.view.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	add_child(g.view)

## Advance everything. Returns how many agents the shield burned; the strikes
## on each target are left in Group.hits for the world to apply.
func step(dt: float) -> int:
	_time += dt
	_dt = dt
	for i in range(groups.size() - 1, -1, -1):
		if groups[i].count <= 0:
			groups[i].view.queue_free()
			groups.remove_at(i)
	if groups.is_empty():
		clusters.clear()
		_add_boss_cluster()
		return 0
	var task = WorkerThreadPool.add_group_task(_step_group, groups.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var burned = 0
	for g in groups:
		g.view.multimesh.buffer = g.buffer
		g.view.multimesh.visible_instance_count = g.count
		burned += g.shield_kills
	_cluster_timer -= dt
	if _cluster_timer <= 0.0:
		_cluster_timer = 0.25
		_find_clusters()
	return burned

func _step_group(i: int) -> void:
	groups[i].step(_dt, _time, planet_radius, shield_pos, shield_radius)

func kill_sphere(center: Vector3, radius: float, damage: int = 1) -> int:
	var killed = 0
	for g in groups:
		killed += g.kill_sphere(center, radius, damage)
	return killed

## Everything within radius of a straight shot.
func kill_line(from: Vector3, dir: Vector3, length: float, radius: float, damage: int = 1) -> int:
	var killed = 0
	for g in groups:
		killed += g.kill_line(from, dir, length, radius, damage)
	return killed

## One agent within range of a point, or null. Samples rather than sorting everything.
func find_near(point: Vector3, max_range: float) -> Variant:
	var best = null
	var best_dist = max_range * max_range
	for g in groups:
		if point.clamp(g.low, g.high).distance_squared_to(point) > best_dist:
			continue
		var stride = maxi(g.count / 25, 1)
		for i in range(randi() % stride, g.count, stride):
			var d = g.pos[i].distance_squared_to(point)
			if d < best_dist:
				best_dist = d
				best = g.pos[i]
	if boss != null and boss.targetable():
		var out = point - boss.global_position
		var gap = maxf(out.length() - boss.RADIUS, 0.0)
		if gap * gap < best_dist:
			best = boss.global_position + out.normalized() * boss.RADIUS
	return best

## Guided weapons see the queen as the most important crowd of all.
func _add_boss_cluster() -> void:
	if boss != null and boss.targetable():
		clusters.push_front({"pos": boss.global_position, "count": 300})

func enemies_present() -> bool:
	return not groups.is_empty() or (boss != null and boss.targetable())

func _find_clusters() -> void:
	var cells = {}
	for g in groups:
		for i in range(0, g.count, 5):
			var cell = Vector3i((g.pos[i] / CELL).floor())
			if cells.has(cell):
				cells[cell][0] += 1
				cells[cell][1] += g.pos[i]
				cells[cell][2] += g.tough
			else:
				cells[cell] = [1, g.pos[i], g.tough]
	clusters.clear()
	for c in cells.values():
		clusters.append({"pos": c[1] / c[0], "count": c[2] * 5})
	clusters.sort_custom(func(a, b): return a["count"] > b["count"])
	if clusters.size() > 60:
		clusters.resize(60)
	_add_boss_cluster()
