extends Control

## One line per weapon: icon, rank pips, kills, and progress to the next rank.

const ModuleIcon = preload("res://scripts/command/module_icon.gd")
const Campaign = preload("res://scripts/command/campaign.gd")
const ROW := 25.0

var world: Node3D
var hud: CanvasLayer
## Rank each weapon had last frame, and how long to flash it after a rank up.
var _flash: Dictionary = {}

func _process(delta: float) -> void:
	custom_minimum_size = Vector2(230, world.defenses().size() * ROW)
	for key in _flash:
		_flash[key][1] = maxf(_flash[key][1] - delta, 0.0)
	queue_redraw()

func _draw() -> void:
	var discount = 0.6 if Campaign.has("hungry") else 1.0
	var weapons = world.defenses()
	for i in weapons.size():
		var w = weapons[i]
		var rank: int = w["rank"]
		var y = i * ROW
		if not _flash.has(i) or _flash[i][0] != rank:
			_flash[i] = [rank, 1.5 if _flash.has(i) else 0.0]
		if _flash[i][1] > 0.0:
			draw_rect(Rect2(-4, y - 2, size.x + 8, ROW - 2), Color(hud.AMBER, _flash[i][1] * 0.35))
		var tint = hud.AMBER if rank >= 3 else hud.TEAL
		ModuleIcon.draw_icon(self, w["type"], Vector2(9, y + 9), 8.0, tint)
		draw_string(hud.font, Vector2(25, y + 13), world.MODULES[w["type"]]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tint)
		for k in 5:
			var pip = Rect2(104 + k * 11, y + 4, 8, 8)
			if k < rank:
				draw_rect(pip, tint)
			else:
				draw_rect(pip, Color(hud.DIM, 0.4), false, 1.0)
		draw_string(hud.font, Vector2(165, y + 13), str(w["kills"]), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 165, 12, hud.PALE)
		if rank <= world.RANK_KILLS.size():
			var from = world.RANK_KILLS[rank - 2] * discount if rank > 1 else 0.0
			var to = world.RANK_KILLS[rank - 1] * discount
			var done = clampf((w["kills"] - from) / (to - from), 0.0, 1.0)
			draw_rect(Rect2(25, y + 18, size.x - 25, 2), Color(tint, 0.18))
			draw_rect(Rect2(25, y + 18, (size.x - 25) * done, 2), tint)
