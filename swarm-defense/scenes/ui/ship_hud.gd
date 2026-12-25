extends CanvasLayer

const TargetMarkers = preload("res://scripts/ui/target_markers.gd")

const TEXT := Color(0.75, 0.88, 1.0)
const GOOD := Color(0.4, 1.0, 0.7)
const BAD := Color(1.0, 0.4, 0.3)

var _ship: Node = null
var _building_manager: Node = null
var _station: Node = null

var _resource_label: Label
var _cargo_label: Label
var _power_label: Label
var _battery_label: Label
var _speed_label: Label
var _wave_label: Label
var _station_bar: ProgressBar
var _hull_bar: ProgressBar
var _shield_bar: ProgressBar
var _boost_bar: ProgressBar
var _message_label: Label
var _hint_label: Label
var _damage_flash: ColorRect

func _ready() -> void:
	_ship = get_tree().get_first_node_in_group("player_ship")
	_station = get_tree().get_first_node_in_group("home_station")
	_building_manager = get_tree().current_scene.find_child("Buildings", true, false)
	_build_layout()
	WaveManager.wave_started.connect(_on_wave_started)
	WaveManager.wave_ended.connect(_on_wave_ended)
	if _ship:
		_ship.damaged.connect(_on_ship_damaged)

# ── Layout ──────────────────────────────────────────────

func _build_layout() -> void:
	_damage_flash = ColorRect.new()
	_damage_flash.color = Color(1.0, 0.1, 0.05, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_damage_flash)
	add_child(TargetMarkers.new())

	var top_left = _column(Control.PRESET_TOP_LEFT)
	_resource_label = _add_label(top_left, 18, TEXT)
	_cargo_label = _add_label(top_left, 14, TEXT)
	_power_label = _add_label(top_left, 14, TEXT)
	_battery_label = _add_label(top_left, 14, TEXT)

	var top = _column(Control.PRESET_CENTER_TOP)
	_wave_label = _add_label(top, 20, Color(1.0, 0.75, 0.4))
	_station_bar = _add_bar(top, "STATION", Color(0.3, 0.8, 1.0), 320.0)

	var bottom_left = _column(Control.PRESET_BOTTOM_LEFT)
	_speed_label = _add_label(bottom_left, 14, TEXT)
	_shield_bar = _add_bar(bottom_left, "SHIELD", Color(0.3, 0.7, 1.0), 220.0)
	_hull_bar = _add_bar(bottom_left, "HULL", GOOD, 220.0)
	_boost_bar = _add_bar(bottom_left, "BOOST", Color(1.0, 0.7, 0.3), 220.0)

	var bottom = _column(Control.PRESET_CENTER_BOTTOM)
	_message_label = _add_label(bottom, 22, Color.WHITE)
	_hint_label = _add_label(bottom, 13, Color(0.7, 0.75, 0.9, 0.8))

	var bottom_right = _column(Control.PRESET_BOTTOM_RIGHT)
	_add_button(bottom_right, "Center on Ship [C]", _on_center_pressed)
	_add_button(bottom_right, "Options [Tab]", _on_menu_pressed)

func _column(preset: int) -> VBoxContainer:
	var box = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 20)
	# Grow away from the edge the column is attached to.
	if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM]:
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_RIGHT]:
		box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if preset == Control.PRESET_BOTTOM_RIGHT:
		box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return box

func _add_label(parent: Node, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	if parent.grow_horizontal == Control.GROW_DIRECTION_BOTH:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _add_bar(parent: Node, title: String, color: Color, width: float) -> ProgressBar:
	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 18)
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [["fill", Color(color, 0.75)], ["background", Color(0.08, 0.1, 0.16, 0.75)]]:
		var style = StyleBoxFlat.new()
		style.bg_color = part[1]
		style.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part[0], style)
	var label = Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 11)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_child(label)
	parent.add_child(bar)
	return bar

func _add_button(parent: Node, text: String, action: Callable) -> void:
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(action)
	parent.add_child(button)

# ── Updates ─────────────────────────────────────────────

func _process(_delta: float) -> void:
	if not is_instance_valid(_ship):
		return
	_resource_label.text = "METAL %d    CRYSTAL %d" % [EconomyManager.get_amount("metal"), EconomyManager.get_amount("crystal")]
	var cargo = _ship.get_cargo()
	_cargo_label.text = "Cargo %d/%d   (metal %d, crystal %d)" % [_ship.get_cargo_total(), _ship.cargo_capacity, cargo["metal"], cargo["crystal"]]
	_speed_label.text = "%d km/s" % _ship.get_ship_velocity().length()
	_hull_bar.value = _ship.get_hull_percent()
	_shield_bar.value = _ship.get_shield_percent()
	_boost_bar.value = _ship.get_boost() / 100.0
	_station_bar.value = _station.get_health_percent() if is_instance_valid(_station) else 0.0
	_update_power()
	_update_wave()
	_update_messages()

func _update_power() -> void:
	if not _building_manager:
		return
	var p = _building_manager.get_power_status()
	var powered = p.surplus >= 0.0 or p.stored > 0.0
	_power_label.text = "Power %+d   (%d made, %d used)" % [p.surplus, p.generation, p.consumption]
	if not powered:
		_power_label.text += "   LOW POWER"
	_power_label.add_theme_color_override("font_color", TEXT if powered else BAD)
	_battery_label.visible = p.capacity > 0
	_battery_label.text = "Battery %d/%d" % [p.stored, p.capacity]

func _update_wave() -> void:
	if WaveManager.wave_active:
		_wave_label.text = "WAVE %d OF %d   -   %d LEFT" % [WaveManager.wave_number, WaveManager.waves_before_victory, WaveManager.enemies_alive + WaveManager.pending_spawns]
	elif WaveManager.countdown > 0.0:
		_wave_label.text = "WAVE %d IN %d" % [WaveManager.wave_number + 1, ceili(WaveManager.countdown)]
	else:
		_wave_label.text = ""

func _update_messages() -> void:
	if not _ship.is_alive():
		_message_label.text = "SHIP LOST - RELAUNCH IN %d" % ceili(_ship.get_respawn_time())
		_hint_label.text = ""
		return
	_message_label.text = ""
	if _ship.is_building():
		_hint_label.text = "Aim to position   |   Click: build   |   Right click: cancel"
	elif not _ship.is_piloting():
		_hint_label.text = "OVERVIEW   |   WASD: pan   |   Right drag: rotate   |   Wheel: zoom   |   Click: back to ship"
	else:
		_hint_label.text = "WASD + Q/E: fly   |   Space: boost   |   Hold click: beam   |   B: build   |   F: unload cargo   |   Esc: overview"
		var total = _ship.get_cargo_total()
		if total >= _ship.cargo_capacity:
			_message_label.text = "CARGO FULL"
		if total > 0 and _ship.can_deposit():
			_message_label.text = "PRESS F TO UNLOAD CARGO"

func _on_wave_started(wave: int) -> void:
	_announce("WAVE %d INCOMING" % wave, BAD)

func _on_wave_ended(wave: int) -> void:
	_announce("WAVE %d CLEARED" % wave, GOOD)

func _announce(text: String, color: Color) -> void:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 110)
	var tw = label.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(label, "modulate:a", 0.0, 0.8)
	tw.tween_callback(label.queue_free)

func _on_ship_damaged() -> void:
	_damage_flash.color.a = 0.25
	var tw = create_tween()
	tw.tween_property(_damage_flash, "color:a", 0.0, 0.3)

func _on_center_pressed() -> void:
	var cam = get_viewport().get_camera_3d()
	if cam and cam.has_method("center_on_ship"):
		cam.center_on_ship()

func _on_menu_pressed() -> void:
	var opts = get_tree().current_scene.find_child("OptionsPanel", true, false)
	if opts and opts.has_method("toggle"):
		opts.toggle()
