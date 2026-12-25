extends Node

var wave_number: int = 0
var enemies_alive: int = 0
## Units of the current wave that have not entered the map yet.
var pending_spawns: int = 0
var wave_active: bool = false
## Seconds until the next wave, for the HUD. Zero when none is counting down.
var countdown: float = 0.0

signal wave_started(wave: int)
signal wave_ended(wave: int)
signal all_waves_complete()

@export var waves_before_victory: int = 3

const TYPES_BY_WAVE = [["scout"], ["scout", "fighter"], ["scout", "fighter", "tank"]]

## Autoloads outlive the world scene, so each new game has to start clean.
func reset() -> void:
    wave_number = 0
    enemies_alive = 0
    pending_spawns = 0
    wave_active = false
    countdown = 0.0

func start_next_wave() -> void:
    wave_number += 1
    wave_active = true
    countdown = 0.0
    pending_spawns = get_wave_config()["count"]
    wave_started.emit(wave_number)

func on_enemy_spawned() -> void:
    enemies_alive += 1
    pending_spawns = maxi(pending_spawns - 1, 0)

func on_enemy_killed() -> void:
    enemies_alive = maxi(enemies_alive - 1, 0)
    if enemies_alive <= 0 and pending_spawns <= 0 and wave_active:
        _end_wave()

func _end_wave() -> void:
    wave_active = false
    wave_ended.emit(wave_number)
    if wave_number >= waves_before_victory:
        all_waves_complete.emit()

func get_wave_config() -> Dictionary:
    return {
        "count": 5 + wave_number * 3,
        "types": TYPES_BY_WAVE[clampi(wave_number - 1, 0, TYPES_BY_WAVE.size() - 1)],
        "spawn_interval": maxf(1.0, 3.0 - wave_number * 0.3)
    }
