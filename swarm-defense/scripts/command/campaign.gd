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

## True between a jump and choosing the next system.
static var choosing: bool = false
## The systems on offer, kept so that reloading cannot reroll them.
static var offers: Array = []
## What the last jump screen reports: {"waves", "ships_lost"}
static var summary: Dictionary = {}
## True once this campaign, not an earlier one, is in the save file.
static var saved: bool = false

const SAVE_VERSION := 1
const SAVED_FIELDS := ["system", "materials", "ships", "destination", "total_kills", "skills", "skill_points", "carried", "industry", "met", "choosing", "offers", "summary"]
## Tests point this somewhere else, so they never touch a real campaign.
static var save_path: String = "user://campaign.save"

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
	choosing = false
	offers = []
	summary = {}
	saved = false
	ships = []
	for n in SHIP_NAMES:
		ships.append({"name": n, "hull": 100.0})
	destination = {"star": "YELLOW DWARF", "sun": 1.0, "richness": 1.0, "threat": 1.0, "seed": 73}

## Written to a second file first, so a crash midway cannot ruin the old save.
static func save_game() -> bool:
	var data = {"version": SAVE_VERSION}
	var values = _values()
	for field in SAVED_FIELDS:
		data[field] = values[field]
	var file = FileAccess.open(save_path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(data)
	var ok = file.get_error() == OK
	file.close()
	if ok:
		ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".new"), ProjectSettings.globalize_path(save_path)) == OK
	saved = saved or ok
	return ok

static func _values() -> Dictionary:
	return {"system": system, "materials": materials, "ships": ships, "destination": destination, "total_kills": total_kills, "skills": skills, "skill_points": skill_points, "carried": carried, "industry": industry, "met": met, "choosing": choosing, "offers": offers, "summary": summary}

## The saved campaign, or an empty dictionary if there is none that can be used.
static func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file = FileAccess.open(save_path, FileAccess.READ)
	# store_var writes the size first. Check it, or a cut-off file raises errors.
	if file == null or file.get_length() < 8 or file.get_32() != file.get_length() - 4:
		return {}
	file.seek(0)
	var data = file.get_var()
	if not data is Dictionary or data.get("version") != SAVE_VERSION:
		return {}
	var expected = _values()
	for field in SAVED_FIELDS:
		if typeof(data.get(field)) != typeof(expected[field]):
			return {}
	if data["system"] < 1 or data["system"] > SYSTEMS_TO_WIN or data["ships"].is_empty():
		return {}
	return data

static func load_game() -> bool:
	var data = read_save()
	if data.is_empty():
		return false
	system = data["system"]
	materials = data["materials"]
	ships = data["ships"]
	destination = data["destination"]
	total_kills = data["total_kills"]
	skills = data["skills"]
	skill_points = data["skill_points"]
	carried = data["carried"]
	industry = data["industry"]
	met = data["met"]
	choosing = data["choosing"]
	offers = data["offers"]
	summary = data["summary"]
	saved = true
	return true

static func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	saved = false

## Three choices, each trading sunlight and materials against the size of the swarm.
static func roll_destinations() -> Array:
	return [
		{"star": "RED DWARF", "sun": 0.7, "richness": 1.1, "threat": 0.85, "seed": randi() % 1000},
		{"star": "YELLOW DWARF", "sun": 1.0, "richness": 1.0, "threat": 1.0, "seed": randi() % 1000},
		{"star": "BLUE GIANT", "sun": 1.5, "richness": 1.5, "threat": 1.35, "seed": randi() % 1000},
	]
