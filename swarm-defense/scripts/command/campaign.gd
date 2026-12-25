extends RefCounted

## What survives a jump from one star system to the next.

const SYSTEMS_TO_WIN := 5
const SHIP_NAMES := ["MERIDIAN", "LANTERN", "OSPREY"]

static var system: int = 1
static var materials: int = 140
## One entry per surviving ship: {"name", "hull"}
static var ships: Array = []
static var destination: Dictionary = {}
static var total_kills: int = 0
static var skills: Array = []
static var skill_points: int = 0
## Defenses brought along from the last station: {"type", "kills", "rank"}
static var carried: Array = []
## Refineries and factories always come along: {"type", "recipe"}
static var industry: Array = []
## Swarm types met so far, so each is introduced once.
static var met: Array = []

static func has(skill: String) -> bool:
	return skill in skills

static func start_new() -> void:
	system = 1
	materials = 140
	total_kills = 0
	skills = []
	skill_points = 0
	carried = []
	industry = []
	met = []
	ships = []
	for n in SHIP_NAMES:
		ships.append({"name": n, "hull": 100.0})
	destination = {"star": "YELLOW DWARF", "sun": 1.0, "richness": 1.0, "threat": 1.0, "seed": 73}

## Three choices, each trading sunlight and materials against the size of the swarm.
static func roll_destinations() -> Array:
	return [
		{"star": "RED DWARF", "sun": 0.7, "richness": 1.1, "threat": 0.85, "seed": randi() % 1000},
		{"star": "YELLOW DWARF", "sun": 1.0, "richness": 1.0, "threat": 1.0, "seed": randi() % 1000},
		{"star": "BLUE GIANT", "sun": 1.5, "richness": 1.5, "threat": 1.35, "seed": randi() % 1000},
	]
