extends RefCounted

## The skill tree. Each branch is unlocked from the top down.

const BRANCHES := {
	"ARSENAL": ["hungry", "cluster", "chain", "stand"],
	"REACTOR": ["cells", "overcharge", "burst", "siphon"],
	"ORDNANCE": ["optics", "fuses", "wing", "coils"],
	"INDUSTRY": ["veins", "salvage", "loader", "berth"],
}
const INFO := {
	"hungry": {"name": "HUNGRY GUNS", "cost": 1, "text": "Defenses rank up with 40% fewer kills"},
	"cluster": {"name": "CLUSTER WARHEADS", "cost": 1, "text": "Missiles split into 3 extra blasts"},
	"chain": {"name": "CHAIN SHOT", "cost": 2, "text": "Turret hits jump to a second target"},
	"stand": {"name": "LAST STAND", "cost": 2, "text": "Turrets fire twice as fast below 40% hull"},
	"cells": {"name": "DEEP CELLS", "cost": 1, "text": "+150 energy storage, arrive fully charged"},
	"overcharge": {"name": "OVERCHARGE", "cost": 1, "text": "Ships charge 40% faster"},
	"burst": {"name": "SHIELD BURST", "cost": 2, "text": "Dropping the shield blasts everything near it"},
	"siphon": {"name": "SWARM SIPHON", "cost": 2, "text": "Every 12 kills give back 1 energy"},
	"optics": {"name": "LONG OPTICS", "cost": 1, "text": "Lasers and turrets reach 30% further"},
	"fuses": {"name": "SMART FUSES", "cost": 1, "text": "Flak bursts are 40% wider"},
	"wing": {"name": "FULL WING", "cost": 2, "text": "Every drone bay flies 2 more drones"},
	"coils": {"name": "COLD COILS", "cost": 2, "text": "Railguns cost no energy"},
	"veins": {"name": "RICH VEINS", "cost": 1, "text": "Mining rigs dig 50% more"},
	"salvage": {"name": "SALVAGE", "cost": 1, "text": "Every 25 kills give 1 material"},
	"loader": {"name": "AUTO-LOADER", "cost": 2, "text": "A free missile every 8 seconds"},
	"berth": {"name": "EXTRA BERTH", "cost": 2, "text": "Carry 2 more defenses on every jump"},
}

static func can_unlock(id: String, owned: Array, points: int) -> bool:
	if id in owned or points < INFO[id]["cost"]:
		return false
	for branch in BRANCHES.values():
		var i = branch.find(id)
		if i >= 0:
			return i == 0 or branch[i - 1] in owned
	return false
