extends Control

const Campaign = preload("res://scripts/command/campaign.gd")

var _options = preload("res://scenes/ui/options_panel.tscn").instantiate()

func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    $MenuButtons/HostGame.pressed.connect(_on_host_pressed)
    $MenuButtons/PilotMode.pressed.connect(_on_pilot_pressed)
    $MenuButtons/Settings.pressed.connect(_on_settings_pressed)
    add_child(_options)
    var save = Campaign.read_save()
    $MenuButtons/Continue.visible = not save.is_empty()
    $MenuButtons/Continue.pressed.connect(_on_continue_pressed)
    if save.is_empty():
        $MenuButtons/HostGame.grab_focus()
    else:
        # Between two systems, the campaign goes on in the next one.
        $MenuButtons/Continue.text = "CONTINUE   SYSTEM %d OF %d" % [save["system"] + int(save["choosing"]), Campaign.SYSTEMS_TO_WIN]
        $MenuButtons/HostGame.text = "NEW CAMPAIGN"
        $MenuButtons/Continue.grab_focus()
    $MenuButtons/Quit.pressed.connect(_on_quit_pressed)

func _on_continue_pressed() -> void:
    if Campaign.load_game():
        get_tree().change_scene_to_file("res://scenes/command/command_world.tscn")

## The old save stays until this new campaign makes its first jump.
func _on_host_pressed() -> void:
    Campaign.start_new()
    get_tree().change_scene_to_file("res://scenes/command/command_world.tscn")

## The earlier first-person mode, kept as a prototype.
func _on_pilot_pressed() -> void:
    GameManager.start_game()

func _on_settings_pressed() -> void:
    _options.open()

func _on_quit_pressed() -> void:
    GameManager.quit_game()
