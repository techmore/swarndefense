extends Control

var _options = preload("res://scenes/ui/options_panel.tscn").instantiate()

func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    $MenuButtons/HostGame.pressed.connect(_on_host_pressed)
    $MenuButtons/PilotMode.pressed.connect(_on_pilot_pressed)
    $MenuButtons/Settings.pressed.connect(_on_settings_pressed)
    add_child(_options)
    $MenuButtons/HostGame.grab_focus()
    $MenuButtons/Quit.pressed.connect(_on_quit_pressed)

func _on_host_pressed() -> void:
    preload("res://scripts/command/campaign.gd").start_new()
    get_tree().change_scene_to_file("res://scenes/command/command_world.tscn")

## The earlier first-person mode, kept as a prototype.
func _on_pilot_pressed() -> void:
    GameManager.start_game()

func _on_settings_pressed() -> void:
    _options.open()

func _on_quit_pressed() -> void:
    GameManager.quit_game()
