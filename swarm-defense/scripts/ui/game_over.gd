extends CanvasLayer

## Shown when the run ends. Call setup() before adding it to the tree.

var _victory: bool = false
var _summary: String = ""

func setup(victory: bool, summary: String) -> void:
	_victory = victory
	_summary = summary

func _ready() -> void:
	layer = 180
	process_mode = PROCESS_MODE_ALWAYS
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	var accent = Color(0.4, 1.0, 0.7) if _victory else Color(1.0, 0.4, 0.3)
	box.add_child(_label("SECTOR SECURED" if _victory else "STATION LOST", 52, accent))
	box.add_child(_label(_summary, 18, Color(0.8, 0.85, 1.0)))

	var again = _button("PLAY AGAIN", GameManager.start_game)
	box.add_child(again)
	box.add_child(_button("MAIN MENU", GameManager.return_to_menu))
	again.grab_focus()

func _label(text: String, size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 48)
	button.pressed.connect(func():
		get_tree().paused = false
		action.call())
	return button
