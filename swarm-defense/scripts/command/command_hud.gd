extends CanvasLayer

## The command console: readouts, orders and the between-systems screens.

const Campaign = preload("res://scripts/command/campaign.gd")
const Skills = preload("res://scripts/command/skills.gd")
const ModuleIcon = preload("res://scripts/command/module_icon.gd")
const BatteryPanel = preload("res://scripts/command/battery_panel.gd")
const MapIcons = preload("res://scripts/command/map_icons.gd")

const TEAL := Color(0.45, 0.95, 0.75)
const AMBER := Color(1.0, 0.66, 0.25)
const RED := Color(1.0, 0.27, 0.3)
const DIM := Color(0.6, 0.75, 0.74)
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
const PALE := Color(0.86, 0.95, 0.93)
const BACK := Color(0.02, 0.04, 0.055, 0.86)
const STAR_COLORS := {"RED DWARF": Color(1.0, 0.42, 0.3), "YELLOW DWARF": Color(1.0, 0.82, 0.4), "BLUE GIANT": Color(0.55, 0.78, 1.0)}

var world: Node3D
var font: Font
var selected_ship: int = 0
var _icons: Control
var _root: Control
var _labels: Dictionary = {}
var _bars: Dictionary = {}
var _buttons: Dictionary = {}
var _ship_rows: Array = []
var _feed: VBoxContainer
var _speed: float = 1.0
var _notices: VBoxContainer
var _queen_box: VBoxContainer
var _factory_box: PanelContainer
var _factory_rows: VBoxContainer
var _factory_lines: Array = []
var _hovered: String = ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 5
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Consolas", "DejaVu Sans Mono", "monospace"])
	font.font_weight = 600
	_root = Control.new()
	_root.theme = _make_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icons = MapIcons.new()
	_icons.world = world
	_icons.hud = self
	_root.add_child(_icons)
	_build_top()
	_build_fleet()
	_build_factory_panel()
	_build_station_panel()
	_build_right_column()
	_build_feed()
	_add_screen_filter()
	world.message.connect(_on_message)
	world.ended.connect(_on_ended)

func _make_theme() -> Theme:
	var theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 13
	theme.set_color("font_color", "Label", TEAL)
	var panel = _style(BACK, Color(TEAL, 0.22), 12)
	panel.border_width_top = 2
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 6
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("normal", "Button", _style(Color(0.05, 0.12, 0.125, 0.95), Color(TEAL, 0.28), 7))
	theme.set_stylebox("hover", "Button", _style(Color(0.09, 0.27, 0.24, 1.0), TEAL, 7))
	theme.set_stylebox("pressed", "Button", _style(Color(0.2, 0.55, 0.45, 1.0), TEAL, 7))
	theme.set_stylebox("disabled", "Button", _style(Color(0.035, 0.05, 0.06, 0.8), Color(DIM, 0.12), 7))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", PALE)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(DIM, 0.55))
	return theme

func _style(fill: Color, border: Color, pad: int) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s

# ── Layout ──────────────────────────────────────────────

func _panel(preset: int) -> VBoxContainer:
	var p = PanelContainer.new()
	_root.add_child(p)
	p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 10)
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP]:
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	p.add_child(box)
	return box

func _label(parent: Node, key: String, color: Color = TEAL, font_size: int = 12) -> Label:
	var l = Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	if key != "":
		_labels[key] = l
	return l

func _title(parent: Node, text: String) -> void:
	_label(parent, "", DIM, 11).text = text

func _bar(parent: Node, key: String, color: Color, width: float) -> ProgressBar:
	var b = ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.001
	b.custom_minimum_size = Vector2(width, 9)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", _style(color, color, 0))
	b.add_theme_stylebox_override("background", _style(Color(color, 0.12), Color(color, 0.4), 0))
	parent.add_child(b)
	if key != "":
		_bars[key] = b
	return b

func _button(parent: Node, key: String, text: String, action: Callable, tip: String = "") -> Button:
	var b = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	if key != "":
		_buttons[key] = b
	return b

func _row(parent: Node) -> HBoxContainer:
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r

## A small caption over a large value.
func _stat(parent: Node, key: String, caption: String, color: Color, width: float) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.custom_minimum_size.x = width
	parent.add_child(box)
	_title(box, caption)
	_label(box, key, color, 19)
	return box

func _build_top() -> void:
	var row = _row(_panel(Control.PRESET_CENTER_TOP))
	row.add_theme_constant_override("separation", 26)
	_stat(row, "system", "SYSTEM", PALE, 60)
	_stat(row, "materials", "MATERIALS", AMBER, 90)
	_bar(_stat(row, "energy", "ENERGY", TEAL, 190), "energy", TEAL, 190).custom_minimum_size.y = 5
	_bar(_stat(row, "hull", "STATION HULL", AMBER, 130), "hull", AMBER, 130).custom_minimum_size.y = 5
	_stat(row, "contacts", "SWARM", RED, 80)
	var advice = _label(_root, "advice", PALE, 15)
	advice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	advice.add_theme_constant_override("outline_size", 6)
	advice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	advice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 98)

func _build_fleet() -> void:
	var box = _panel(Control.PRESET_TOP_LEFT)
	_title(box, "FLEET")
	for i in world.ships.size():
		var ship = world.ships[i]
		var card = VBoxContainer.new()
		card.add_theme_constant_override("separation", 6)
		box.add_child(card)
		var name_row = _row(card)
		var ship_name = _label(name_row, "", PALE, 15)
		ship_name.text = ship["name"]
		ship_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var status = _label(name_row, "", DIM, 12)
		var bar = _bar(card, "", AMBER, 220)
		bar.custom_minimum_size.y = 5
		var orders = _row(card)
		var charge = _button(orders, "", "CHARGE", func(): world.order_charge(ship), "Send station energy to this ship's jump drive")
		var gather = _button(orders, "", "GATHER", func(): world.order_gather(ship), "Leave for 30s and bring back materials. Safe from the swarm while away.")
		charge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hull_row = _row(card)
		_title(hull_row, "HULL")
		var hull = _bar(hull_row, "", TEAL, 60)
		hull.custom_minimum_size.y = 5
		hull.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var care = _row(card)
		care.add_theme_constant_override("separation", 4)
		var fix = _button(care, "", "", func(): world.repair_ship(ship), "Restore %d%% hull" % world.SHIP_REPAIR)
		var armor = _button(care, "", "", func(): world.armor_ship(ship), "Each level stops 25% of all damage to this ship. Kept between systems.")
		var escort = _button(care, "", "", func(): world.escort_ship(ship), "Fighters that guard this ship and rank up from kills. Kept between systems.")
		for b in [fix, armor, escort]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 11)
		var gap = Control.new()
		gap.custom_minimum_size.y = 6
		box.add_child(gap)
		_ship_rows.append({"hull": hull, "fix": fix, "armor": armor, "escort": escort, "ship": ship, "select": ship_name, "status": status, "bar": bar, "charge": charge, "gather": gather})
	var jump = _button(box, "jump", "JUMP", func(): world.jump(), "Leave with every charged ship. The rest are left behind.")
	jump.custom_minimum_size.y = 44
	jump.add_theme_font_size_override("font_size", 16)

## Sits under the fleet panel, and only once there is ore to work with.
func _build_factory_panel() -> void:
	var fleet = _root.get_child(-1)
	var column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.position = Vector2(10, 10)
	_root.add_child(column)
	fleet.reparent(column, false)
	var box = _panel(Control.PRESET_TOP_LEFT)
	_factory_box = box.get_parent()
	_factory_box.reparent(column, false)
	_title(box, "FACTORY LINE")
	_label(box, "flow", AMBER, 12)
	_label(box, "refinery", DIM, 11)
	_label(box, "heat", RED, 11)
	_factory_rows = VBoxContainer.new()
	box.add_child(_factory_rows)

func _update_factory_panel() -> void:
	var factories = world.modules_of("factory")
	var refineries = world.modules_of("refinery")
	_factory_box.visible = world.ore > 0.0 or not world.rigs.is_empty() or not factories.is_empty() or not refineries.is_empty()
	_labels["flow"].text = "ORE %d  >  MATERIALS +%.1f/s" % [world.ore, world.smelt_rate]
	_labels["refinery"].text = "REFINERY x%d %s  SHELLS %d" % [refineries.size(), refineries[0]["status"], world.shells] if not refineries.is_empty() else "CORE SMELTING  SHELLS %d" % world.shells
	_labels["heat"].visible = world.industry_heat() > 0.0
	_labels["heat"].text = "HEAT ATTRACTS +%d%% SWARM" % roundi(world.industry_heat() * 100.0)
	while _factory_lines.size() < factories.size():
		var f = factories[_factory_lines.size()]
		var row = _row(_factory_rows)
		var recipe = _button(row, "", "", func(): world.next_recipe(f))
		recipe.custom_minimum_size.x = 112
		recipe.add_theme_font_size_override("font_size", 11)
		var status = _label(row, "", DIM, 11)
		status.custom_minimum_size.x = 90
		_factory_lines.append({"factory": f, "recipe": recipe, "status": status, "bar": _bar(_factory_rows, "", AMBER, 220)})
		_factory_lines[-1]["bar"].custom_minimum_size.y = 3
	for line in _factory_lines:
		var f = line["factory"]
		var info = world.RECIPES[f["recipe"]]
		line["recipe"].text = info["name"]
		line["recipe"].tooltip_text = "%s. Costs %d materials. Click to change recipe." % [info["text"], info["cost"]]
		line["status"].text = f["status"]
		line["status"].add_theme_color_override("font_color", {"WORKING": TEAL, "NO POWER": RED}.get(f["status"], DIM))
		line["bar"].value = f["progress"]

func _build_station_panel() -> void:
	var box = _panel(Control.PRESET_CENTER_BOTTOM)
	box.add_theme_constant_override("separation", 8)
	var orders = _row(box)
	_button(orders, "launch", "", func(): world.launch_salvo(), "Click the swarm first to choose a target")
	_button(orders, "missile", "", func(): world.build_missile())
	_button(orders, "shield", "", func(): world.toggle_shield())
	_button(orders, "repair", "", func(): world.repair())
	var info = _label(orders, "info", DIM, 12)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.clip_text = true
	var build = _row(box)
	build.add_theme_constant_override("separation", 6)
	var n = 1
	for type in world.MODULES:
		if type == world.WEAPONS[0]:
			# A gap between support modules and weapons.
			var gap = Control.new()
			gap.custom_minimum_size.x = 8
			build.add_child(gap)
		_build_card(build, type, KEYS[n - 1])
		n += 1

func _build_card(parent: Node, type: String, key: String) -> void:
	var info = world.MODULES[type]
	var b = _button(parent, "build_" + type, "", world.build.bind(type))
	b.custom_minimum_size = Vector2(80, 82)
	b.mouse_entered.connect(func(): _hovered = type)
	b.mouse_exited.connect(func(): _hovered = "")
	var tint = AMBER if type in world.WEAPONS else TEAL
	var icon = ModuleIcon.make(type, tint, 28)
	b.add_child(icon)
	_center_top(icon, 28, 12)
	for line in [[key, Control.PRESET_TOP_LEFT, DIM, 11, 5], [info["name"], Control.PRESET_CENTER_BOTTOM, PALE, 11, 22], [str(info["cost"]), Control.PRESET_CENTER_BOTTOM, AMBER, 12, 5]]:
		var l = _label(b, "", line[2], line[3])
		l.text = line[0]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH if line[1] == Control.PRESET_CENTER_BOTTOM else Control.GROW_DIRECTION_END
		l.set_anchors_and_offsets_preset(line[1], Control.PRESET_MODE_MINSIZE, line[4])

func _center_top(icon: Control, icon_size: float, top: float) -> void:
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.offset_left = -icon_size / 2.0
	icon.offset_right = icon_size / 2.0
	icon.offset_top = top
	icon.offset_bottom = top + icon_size

func _build_right_column() -> void:
	var box = _panel(Control.PRESET_TOP_RIGHT)
	_title(box, "EARLY WARNING")
	_label(box, "wave", RED, 19)
	_bar(box, "wave", RED, 230).custom_minimum_size.y = 5
	_label(box, "next", DIM, 12)
	for type in world.Swarm.TYPES:
		_label(box, "mix_" + type, world.Swarm.TYPES[type]["tint"].lightened(0.25), 11)
	var speeds = _row(box)
	for s in [0, 1, 2, 4]:
		var b = _button(speeds, "speed_%d" % s, "II" if s == 0 else "x%d" % s, set_speed.bind(float(s)))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var orbit = _row(box)
	var height = _label(orbit, "orbit", DIM, 12)
	height.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(orbit, "", " - ", func(): world.change_orbit(-3.0), "Lower orbit: faster")
	_button(orbit, "", " + ", func(): world.change_orbit(3.0), "Higher orbit: slower, less time in shadow")
	var gap = Control.new()
	gap.custom_minimum_size.y = 6
	box.add_child(gap)
	_title(box, "BATTERY   KILLS RAISE RANK")
	var battery = BatteryPanel.new()
	battery.world = world
	battery.hud = self
	box.add_child(battery)

	var help_box = _panel(Control.PRESET_BOTTOM_RIGHT)
	_labels["help"] = _label(help_box, "", DIM, 12)
	_labels["help"].text = "RIGHT DRAG   TURN VIEW\nWHEEL        ZOOM\nTAB          STATION / PLANET\nCLICK SWARM  MARK TARGET\n1 TO =       BUILD\nSPACE        PAUSE\nESC          MENU"
	_labels["help"].visible = Campaign.system == 1
	_button(help_box, "", "CONTROLS [H]", _toggle_help)

func _toggle_help() -> void:
	_labels["help"].visible = not _labels["help"].visible

func _build_feed() -> void:
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_feed)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 14)

func _add_screen_filter() -> void:
	var top = CanvasLayer.new()
	top.layer = 50
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = load("res://scripts/shaders/console_screen.gdshader")
	rect.material = mat
	top.add_child(rect)
	add_child(top)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ── Input ───────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if world.over or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var types = world.MODULES.keys()
	var index = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL].find(event.keycode)
	if index >= 0 and index < types.size():
		world.build(types[index])
	else:
		match event.keycode:
			KEY_SPACE: set_speed(1.0 if get_tree().paused else 0.0)
			KEY_TAB: world.camera.toggle_focus()
			KEY_F: world.launch_salvo()
			KEY_G: world.toggle_shield()
			KEY_M: world.build_missile()
			KEY_R: world.repair()
			KEY_J: world.jump()
			KEY_H: _toggle_help()
			KEY_ESCAPE:
				# Leaving removes this scene, so the key has to be marked first.
				get_viewport().set_input_as_handled()
				_go_to_menu()
				return
			_: return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if world.over or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var ship = _icons.pick_ship(event.position)
	if ship >= 0:
		_select_ship(ship)
		return
	world.paint_target = _icons.pick_cluster(event.position)

func _select_ship(i: int) -> void:
	selected_ship = i

func set_speed(s: float) -> void:
	get_tree().paused = s == 0.0
	if s > 0.0:
		Engine.time_scale = s
	_speed = s

# ── Updates ─────────────────────────────────────────────

func _process(_delta: float) -> void:
	if world.over:
		return
	var contacts = world.swarm.total()
	_labels["system"].text = "%d/%d" % [Campaign.system, Campaign.SYSTEMS_TO_WIN]
	_labels["materials"].text = "%d" % world.materials
	_labels["energy"].text = "%d/%d  %+.0f" % [world.energy, world.energy_cap(), world.net_power()]
	_labels["contacts"].text = str(contacts)
	_labels["hull"].text = "%d%%" % ceili(world.station["hull"])
	_labels["orbit"].text = "ORBIT %d  %s" % [roundi(world.station["radius"]), "IN SHADOW" if world.in_shadow(world.station["pos"]) else "SUNLIT"]
	_bars["energy"].value = world.energy / world.energy_cap()
	_bars["hull"].value = world.station["hull"] / 100.0
	var coming = "QUEEN" if world.queen_is_next() else "WAVE %d" % (world.wave + 1)
	_labels["wave"].text = "%s IN %ds" % [coming, ceili(maxf(world.next_wave, 0.0))]
	_labels["next"].text = "SHE JAMS THE JUMP DRIVES" if world.queen_is_next() else "ABOUT %d CONTACTS" % world.wave_size(world.wave + 1)
	if world.queen != null:
		_labels["wave"].text = "ALL CLEAR" if world.queen_dead else "THE QUEEN IS HERE"
		_labels["next"].text = "JUMP WHEN READY" if world.queen_dead else "MISSILES AND RAILGUNS HURT HER MOST"
	_update_queen_bar()
	var mix = world.wave_mix(world.wave + 1)
	for type in world.Swarm.TYPES:
		_labels["mix_" + type].visible = mix.size() > 1 and mix.get(type, 0) > 0 and world.queen == null and not world.queen_is_next()
		_labels["mix_" + type].text = "%5d %-10s > %s" % [mix.get(type, 0), world.Swarm.TYPES[type]["name"], {"dart": "SHIPS", "hunter": "RIGS"}.get(type, "STATION")]
	_bars["wave"].value = 1.0 - world.next_wave / world.WAVE_GAP
	for s in [0, 1, 2, 4]:
		_buttons["speed_%d" % s].modulate = Color(1.5, 1.2, 0.6) if _speed == s else Color.WHITE

	_buttons["launch"].text = "LAUNCH [F]"
	_buttons["repair"].text = "REPAIR [R]  %d" % world.REPAIR_COST
	_labels["info"].text = "%s: %s" % [world.MODULES[_hovered]["name"], world.MODULES[_hovered]["text"]] if _hovered else "%d OF %d MODULE SLOTS USED" % [world.modules.size() - 1, world.SLOTS]
	_labels["info"].add_theme_color_override("font_color", PALE if _hovered else DIM)
	_buttons["launch"].disabled = world.missiles_stocked == 0
	_buttons["missile"].text = "MISSILE %d/%d [M]  %d" % [world.missiles_stocked, world.missile_cap(), world.MISSILE_COST]
	_buttons["missile"].disabled = world.materials < world.MISSILE_COST or world.missiles_stocked >= world.missile_cap()
	_buttons["shield"].text = "SHIELD %s [G]" % ("ON" if world.shield_on else "OFF")
	_buttons["shield"].disabled = world.count_of("shield") == 0
	_buttons["repair"].disabled = world.station["hull"] >= 100.0 or world.materials < world.REPAIR_COST
	for type in world.MODULES:
		var b = _buttons["build_" + type]
		b.disabled = world.materials < world.MODULES[type]["cost"]
		b.modulate = Color(1, 1, 1, 0.45) if b.disabled else Color.WHITE
	_update_factory_panel()
	for i in _ship_rows.size():
		_update_ship_row(_ship_rows[i], i == selected_ship)
	var ready_ships = world.ready_count()
	_buttons["jump"].disabled = ready_ships == 0
	_buttons["jump"].text = "JUMP [J]  %d/%d READY" % [ready_ships, world.ships_left()]
	if world.queen_jams():
		_buttons["jump"].disabled = true
		_buttons["jump"].text = "JAMMED  %d/%d READY" % [ready_ships, world.ships_left()]
	_labels["advice"].text = _advice(contacts)

func _update_queen_bar() -> void:
	var queen = world.queen
	if queen == null:
		return
	if _queen_box == null:
		_queen_box = VBoxContainer.new()
		_queen_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_queen_box)
		_queen_box.anchor_left = 0.5
		_queen_box.anchor_right = 0.5
		_queen_box.offset_left = -260
		_queen_box.offset_right = 260
		_queen_box.offset_top = 128
		_label(_queen_box, "queen", RED, 14).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bar = _bar(_queen_box, "queen", RED, 520)
		bar.custom_minimum_size.y = 12
		# Marks where she changes phase.
		for k in [1, 2]:
			var mark = ColorRect.new()
			mark.color = PALE
			mark.position = Vector2(520.0 * k / 3.0, 0)
			mark.size = Vector2(2, 12)
			bar.add_child(mark)
	_queen_box.visible = not world.queen_dead
	_labels["queen"].text = "SWARM QUEEN" + ("   SHELL CLOSED %ds" % ceili(queen.shell) if queen.shell > 0.0 else "   LANCE IN %.1fs" % queen.lance if queen.lance > 0.0 else "")
	_bars["queen"].value = queen.hp / queen.MAX_HP
	_bars["queen"].modulate = Color(0.9, 1.6, 3.2) if queen.shell > 0.0 else Color.WHITE

func _update_ship_row(row: Dictionary, selected: bool) -> void:
	var ship = row["ship"]
	var state = ship["state"]
	row["status"].text = {
		"idle": "WAITING", "charging": "CHARGING", "ready": "READY",
		"away": "BACK IN %ds" % ceili(ship["timer"]), "lost": "LOST"}[state]
	row["status"].add_theme_color_override("font_color", {"ready": TEAL, "charging": AMBER, "lost": RED}.get(state, DIM))
	row["bar"].value = ship["charge"] / world.charge_needed
	row["charge"].text = "STOP" if state == "charging" else "CHARGE"
	row["charge"].disabled = state not in ["idle", "charging"]
	row["gather"].disabled = state in ["away", "lost"]
	var gone = state in ["away", "lost"]
	row["hull"].value = ship["hull"] / 100.0
	row["hull"].modulate = Color(2.2, 0.3, 0.4) if ship["hull"] < 50.0 else Color.WHITE
	row["fix"].text = "REPAIR\n%d" % world.REPAIR_COST
	row["fix"].disabled = gone or ship["hull"] >= 100.0 or world.materials < world.REPAIR_COST
	var level = ship["armor"]
	var maxed = level >= world.ARMOR_COSTS.size()
	row["armor"].text = "ARMOR %d\n%s" % [level, "MAX" if maxed else str(world.ARMOR_COSTS[level])]
	row["armor"].disabled = gone or maxed or world.materials < world.ARMOR_COSTS[level]
	var wing = ship["escort"]
	row["escort"].text = "ESCORT\n%s" % (str(world.ESCORT_COST) if wing == null else "RANK %d" % wing["rank"])
	row["escort"].disabled = gone or wing != null or world.materials < world.ESCORT_COST
	row["select"].modulate = Color.WHITE if selected else Color(0.7, 0.75, 0.75)

## One line that always says what matters most right now.
func _advice(contacts: int) -> String:
	if get_tree().paused:
		return "PAUSED: YOU CAN STILL GIVE ORDERS"
	if world.queen != null and not world.queen_dead:
		if world.queen.lance > 0.0 and not world.shield_on:
			return "THE QUEEN IS CHARGING HER LANCE: SHIELD UP [G]" if world.count_of("shield") > 0 else "THE QUEEN IS CHARGING HER LANCE: BUILD A SHIELD [3]"
		if world.queen.shell > 0.0:
			return "HER SHELL IS CLOSED: DESTROY THE BROOD TO OPEN IT"
	if world.queen_is_next() and world.next_wave < 35.0 and world.energy < world.energy_cap() * 0.6 and world.ships.any(func(s): return s["state"] == "charging"):
		return "THE QUEEN IS COMING: STOP CHARGING AND SAVE ENERGY"
	if world.queen_dead and world.ready_count() < world.ships_left():
		return "THE DRIVES ARE FREE: CHARGE YOUR SHIPS AND JUMP"
	if world.ready_count() == world.ships_left() and not world.queen_jams():
		return "ALL SHIPS READY: PRESS J TO JUMP"
	if contacts > 0 and world.energy < 2.0:
		return "NO ENERGY: TURRETS ARE OFFLINE. STOP CHARGING A SHIP"
	if world.station.get("breach", 0.0) > 10.0:
		return "STATION HULL BREACH: SHIELD [G] SEALS IT" if world.count_of("shield") > 0 else "STATION HULL BREACH: REPAIR [R] NOW"
	for ship in world.ships:
		if ship.get("breach", 0.0) > 10.0 and ship["state"] not in ["away", "lost"]:
			return "%s HULL BREACH: SEND IT TO GATHER OR REPAIR IT" % ship["name"]
	for ship in world.ships:
		if ship["hull"] < 50.0 and ship["state"] not in ["away", "lost"]:
			return "%s IS BADLY DAMAGED: REPAIR IT IN THE FLEET PANEL" % ship["name"]
	if contacts > 0 and world.swarm.total_of("shellback") > 0 and world.missiles_stocked == 0 and world.count_of("railgun") == 0:
		return "SHELLBACKS ARE ARMORED: YOU NEED MISSILES OR A RAILGUN"
	if contacts > 0 and world.missiles_stocked > 0:
		return "SWARM IN SYSTEM: CLICK IT TO MARK A TARGET, THEN F TO LAUNCH MISSILES"
	if contacts > 0 and world.count_of("shield") > 0 and not world.shield_on and world.station["hull"] < 80.0:
		return "HULL TAKING DAMAGE: PRESS G FOR THE SHIELD"
	if world.missiles_stocked == 0:
		return "OUT OF MISSILES: PRESS M TO BUILD MORE"
	if world.rigs.is_empty() and world.materials >= 45 and not world.asteroids.is_empty():
		return "BUILD A MINING RIG [4] FOR STEADY MATERIALS"
	if world.ore > 25.0 and world.count_of("refinery") == 0:
		return "ORE IS PILING UP: BUILD A REFINERY [5]"
	if world.count_of("refinery") > 0 and world.count_of("factory") == 0 and world.materials >= 100:
		return "BUILD A FACTORY [6] TO MAKE AMMO AUTOMATICALLY"
	if world.in_shadow(world.station["pos"]) and world.count_of("solar") > 0:
		return "STATION IN THE PLANET'S SHADOW: SOLAR ARRAYS ARE OFF"
	if world.materials >= 40 and world.count_of("solar") < 3:
		return "BUILD SOLAR ARRAYS [1] FOR MORE ENERGY"
	if not world.ships.any(func(s): return s["state"] == "away") and world.materials < 40:
		return "LOW ON MATERIALS: SEND A SHIP TO GATHER"
	if not world.ships.any(func(s): return s["state"] == "charging"):
		return "CHARGE YOUR SHIPS SO THE FLEET CAN JUMP"
	return "HOLD OUT UNTIL THE FLEET IS CHARGED"

func _on_message(text: String, color: Color) -> void:
	var l = _label(_feed, "", color, 12)
	l.text = text
	# Stay clear of the build bar.
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 245
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	var fade = l.create_tween()
	fade.tween_interval(9.0)
	fade.tween_property(l, "modulate:a", 0.0, 1.5)
	fade.tween_callback(l.queue_free)
	# The factory panel reaches down into this corner, so leave it room.
	var room = 3 if _factory_box.visible else 7
	while _feed.get_child_count() > room:
		_feed.get_child(0).free()

## A large notice in the middle of the screen, for things the player must learn.
func announce(text: String, color: Color) -> void:
	if _notices == null:
		_notices = VBoxContainer.new()
		_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notices.alignment = BoxContainer.ALIGNMENT_CENTER
		_root.add_child(_notices)
		_notices.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_notices.offset_top = 178
	var l = _label(_notices, "", color, 18)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var fade = l.create_tween()
	fade.tween_interval(8.0)
	fade.tween_property(l, "modulate:a", 0.0, 1.0)
	fade.tween_callback(l.queue_free)

func show_kills(pos: Vector3, amount: int) -> void:
	if world.camera.is_position_behind(pos):
		return
	var l = _label(_root, "", AMBER, 14)
	l.text = "-%d" % amount
	l.position = world.camera.unproject_position(pos) + Vector2(10, -10)
	var tw = l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 34.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9)
	tw.chain().tween_callback(l.queue_free)

# ── Between systems ─────────────────────────────────────

func _go_to_menu() -> void:
	get_tree().paused = false
	GameManager.return_to_menu()

func _on_ended(result: String) -> void:
	for c in _root.get_children():
		c.visible = false
	var dim = ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.015, 0.88)
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var heading = {"lost": "STATION LOST", "won": "THE QUEEN IS DEAD", "jumped": "JUMP COMPLETE"}[result]
	_center(box, heading, 40, RED if result == "lost" else TEAL)
	if result == "won":
		_center(box, "THE FLEET IS SAFE", 18, PALE)
	_center(box, "WAVES SURVIVED %d     SWARM DESTROYED %d" % [Campaign.summary["waves"] if result == "jumped" else world.wave, Campaign.total_kills], 14, AMBER)
	if result != "jumped":
		_center(box, "REACHED SYSTEM %d OF %d" % [Campaign.system, Campaign.SYSTEMS_TO_WIN], 14, DIM)
		if result == "lost" and Campaign.saved:
			_wide_button(box, "TRY AGAIN FROM THE LAST JUMP", func():
				if Campaign.load_game():
					get_tree().reload_current_scene())
		_wide_button(box, "NEW CAMPAIGN", func():
			Campaign.start_new()
			get_tree().reload_current_scene())
		_wide_button(box, "MAIN MENU", _go_to_menu)
		return
	var names = Campaign.ships.map(func(s): return s["name"])
	_center(box, "WITH YOU: " + ", ".join(PackedStringArray(names)), 14, TEAL)
	if Campaign.summary["ships_lost"] > 0:
		_center(box, "%d SHIP(S) LOST OR LEFT BEHIND" % Campaign.summary["ships_lost"], 14, RED)
	if not Campaign.carried.is_empty():
		var kept = PackedStringArray()
		for d in Campaign.carried:
			kept.append("%s RANK %d" % [world.MODULES[d["type"]]["name"], d["rank"]])
		_center(box, "CARRIED ABOARD: " + ", ".join(kept), 13, AMBER)
	if not Campaign.industry.is_empty():
		_center(box, "YOUR FACTORY LINE JUMPS WITH YOU: REFINERY x%d, FACTORY x%d" % ["refinery", "factory"].map(func(t): return Campaign.industry.filter(func(m): return m["type"] == t).size()), 13, AMBER)
	_build_skill_tree(box)
	_center(box, "CHOOSE THE NEXT SYSTEM", 16, Color.WHITE)
	var row = _row(box)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in Campaign.offers:
		var b = _button(row, "", "\n\n%s\nSUNLIGHT  %3d%%\nMATERIALS %3d%%\nSWARM     %3d%%" % [d["star"], d["sun"] * 100, d["richness"] * 100, d["threat"] * 100], func(): world.continue_to(d))
		b.custom_minimum_size = Vector2(230, 150)
		var star = ModuleIcon.make("star", STAR_COLORS.get(d["star"], AMBER), 34)
		b.add_child(star)
		_center_top(star, 34, 12)
	_wide_button(box, "SAVED: BACK TO THE MENU" if Campaign.saved else "NOT SAVED: BACK TO THE MENU", _go_to_menu)

func _build_skill_tree(parent: Node) -> void:
	var header = _label(parent, "skill_header", Color.WHITE, 16)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var columns = _row(parent)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	for branch in Skills.BRANCHES:
		var column = VBoxContainer.new()
		columns.add_child(column)
		_center(column, branch, 13, DIM)
		for id in Skills.BRANCHES[branch]:
			var info = Skills.INFO[id]
			var b = _button(column, "skill_" + id, "", _unlock.bind(id))
			b.custom_minimum_size = Vector2(300, 54)
	_refresh_skills()

func _unlock(id: String) -> void:
	if not Skills.can_unlock(id, Campaign.skills, Campaign.skill_points):
		return
	Campaign.skill_points -= Skills.INFO[id]["cost"]
	Campaign.skills.append(id)
	world._save()
	AudioManager.play("build")
	_refresh_skills()

func _refresh_skills() -> void:
	_labels["skill_header"].text = "SKILLS   -   %d POINTS TO SPEND" % Campaign.skill_points
	for id in Skills.INFO:
		var info = Skills.INFO[id]
		var owned = id in Campaign.skills
		var b = _buttons["skill_" + id]
		b.text = "%s  [%s]\n%s" % [info["name"], "OWNED" if owned else "%d PT" % info["cost"], info["text"]]
		b.disabled = not owned and not Skills.can_unlock(id, Campaign.skills, Campaign.skill_points)
		b.modulate = Color(1.5, 1.15, 0.6) if owned else Color.WHITE

func _center(parent: Node, text: String, font_size: int, color: Color) -> void:
	var l = _label(parent, "", color, font_size)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _wide_button(parent: Node, text: String, action: Callable) -> void:
	var b = _button(parent, "", text, action)
	b.custom_minimum_size = Vector2(400, 42)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
