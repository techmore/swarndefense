# Swarm Defense

A Godot 4 game project. The roadmap describes it as a cooperative multiplayer sci-fi survival and base-building game: expand a mining and comms network, manage light-speed delays, and defend bases from the Swarm.

## Run

Open `swarm-defense/project.godot` in Godot 4.7 and run the project. The main scene is `scenes/core/main_menu.tscn`.

## How to play

You command a station in orbit. Charge your three ships and jump away before the
swarm overwhelms you. The swarm queen waits in the fifth system: kill her to win.

1. Build solar arrays for energy and mining rigs for ore. Ships can gather materials too.
2. Set up a factory line. Refineries turn ore into materials, and factories turn
   materials into missiles, heavy shells or hull plates. Click a factory to change its recipe.
   The whole line comes along when you jump.
   Its heat attracts the swarm: every machine makes waves 15% bigger.
3. Waves grow every time. Build a battery of weapons: turrets, missiles, flak, lasers,
   railguns and drones. All but missiles fire by themselves; click the swarm to mark
   a target, then launch. The shield blocks everything while it drains energy.
   Darts are fast and chase ships, hunters go for rigs, and shellbacks are armored:
   only missiles and railguns break them quickly.
4. Weapons rank up from their own kills, with a new perk at ranks 3 and 5.
5. Charge ships from the station's energy, then jump. Ships that are not charged are
   left behind. Each ship that jumps earns a skill point and carries one weapon along.
6. Look after the ships: repair them, add armor, and buy each one an escort wing.
   Armor and escorts stay with a ship between systems.
7. Spend points in the skill tree, then pick the next system, trading sunlight and
   materials against swarm size.
8. In the last system the queen jams your jump drives. Raise the shield when she
   charges her lance, and clear her brood when she closes her shell.

The campaign is saved at every jump. CONTINUE in the menu picks it up again, and if
the station falls you can try again from the last jump.

| Control | Action |
|---|---|
| Right drag, wheel | Turn and zoom the view |
| Tab | Switch between planet and station |
| Click the swarm | Mark a missile target |
| 1 to 0, -, = | Build a module |
| F, M | Launch missiles, build a missile |
| G, R | Shield, repair |
| J | Jump |
| Space, H | Pause, show controls |

The main menu also has Pilot Mode, an earlier first-person prototype.

## Tests

From `swarm-defense/`, after opening the project once in the editor:

```sh
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- rules
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- jump
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- progress
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- weapons
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- ships
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- factory
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- types
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- queen
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- save
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- bot decent 3
godot --headless --path . --fixed-fps 30 res://tests/command_test.tscn -- campaign
```

The last two have a bot play one mission in system 3, or a whole campaign, for judging balance. Pilot Mode
has its own tests in `core_loop_test.tscn` (`economy`, `combat`, `victory`, `defeat`).

## Layout

| Path | What it is |
|---|---|
| `swarm-defense/` | The Godot project |
| `swarm-defense/scenes/` | Scenes: core, celestial, buildings, ships, ui, tools |
| `swarm-defense/scripts/` | GDScript: autoload singletons in `globals/`, game systems in `systems/`, plus ui, ships, shaders, tools, utils |
| `swarm-defense/assets/quaternius/` | Third-party 3D assets |
| `swarm-defense/tests/` | Test script |
| `ROADMAP.md`, `ROADMAP.html` | Development roadmap and planned design |
| `opencode.json` | opencode config that enables a Godot MCP server |

Part of [Techmore](https://techmore.github.io/pages/repos/).
