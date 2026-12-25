extends Node

var music_player: AudioStreamPlayer
var sfx_bus: int
var _fade_tween: Tween

const MIX_RATE := 22050
const VOICES := 16

var _sounds: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _loops: Dictionary = {}

func _ready() -> void:
	_build_sounds()
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	sfx_bus = AudioServer.get_bus_index("SFX")

func play_sfx(stream: AudioStream, position: Vector3 = Vector3.ZERO) -> void:
	var player = AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = "SFX"
	player.global_position = position
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

func play_music(stream: AudioStream, crossfade: float = 1.0) -> void:
	if music_player.stream == stream and music_player.playing:
		return

	if music_player.playing and crossfade > 0.0:
		# Fade out the current track, then start the new one.
		_kill_fade_tween()
		_fade_tween = create_tween()
		_fade_tween.tween_property(music_player, "volume_db", -40.0, crossfade)
		_fade_tween.tween_callback(func():
			music_player.stop()
			music_player.stream = stream
			music_player.volume_db = -40.0
			music_player.play())
		_fade_tween.tween_property(music_player, "volume_db", 0.0, crossfade)
	else:
		music_player.stream = stream
		music_player.volume_db = 0.0
		music_player.play()

func stop_music(fade: float = 0.5) -> void:
	if fade > 0.0:
		_kill_fade_tween()
		_fade_tween = create_tween()
		_fade_tween.tween_property(music_player, "volume_db", -40.0, fade)
		_fade_tween.tween_callback(music_player.stop)
	else:
		music_player.stop()

func set_master_volume(db: float) -> void:
	AudioServer.set_bus_volume_db(0, db)

func set_sfx_volume(db: float) -> void:
	AudioServer.set_bus_volume_db(sfx_bus, db)

func get_master_volume() -> float:
	return AudioServer.get_bus_volume_db(0)

func _kill_fade_tween() -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

# ── Generated sound effects ─────────────────────────────
# The project has no audio files, so the effects are synthesized at startup.

func _build_sounds() -> void:
	for i in VOICES:
		var voice = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	# name: start Hz, end Hz, seconds, noise share, loudness
	_sounds["cannon"] = _synth(1100.0, 260.0, 0.11, 0.1, 0.35)
	_sounds["turret"] = _synth(620.0, 180.0, 0.14, 0.2, 0.3)
	_sounds["hit"] = _synth(1900.0, 1300.0, 0.05, 0.3, 0.35)
	_sounds["enemy_shot"] = _synth(300.0, 120.0, 0.18, 0.35, 0.3)
	_sounds["explosion"] = _synth(110.0, 28.0, 0.8, 0.8, 0.9)
	_sounds["hurt"] = _synth(170.0, 60.0, 0.25, 0.6, 0.7)
	_sounds["build"] = _synth(220.0, 520.0, 0.28, 0.1, 0.5)
	_sounds["deposit"] = _synth(660.0, 1320.0, 0.2, 0.0, 0.35)
	_sounds["denied"] = _synth(190.0, 150.0, 0.2, 0.0, 0.5)
	_sounds["alarm"] = _synth(440.0, 620.0, 0.7, 0.0, 0.4)
	_add_loop("engine", _synth(55.0, 55.0, 1.0, 0.5, 0.5, true))
	_add_loop("beam", _synth(180.0, 180.0, 0.5, 0.15, 0.35, true))

func _synth(from_hz: float, to_hz: float, seconds: float, noise: float, loudness: float, loop: bool = false) -> AudioStreamWAV:
	var count = int(MIX_RATE * seconds)
	var data = PackedByteArray()
	data.resize(count * 2)
	var phase = 0.0
	var grit = 0.0
	for i in count:
		var t = float(i) / count
		phase += lerpf(from_hz, to_hz, sqrt(t)) / MIX_RATE
		var tone = sin(phase * TAU) * 0.7 + sin(phase * TAU * 2.0) * 0.3
		# Smoothed noise rumbles; raw noise only hisses.
		grit = lerpf(grit, randf_range(-1.0, 1.0), 0.25)
		var envelope = 1.0 if loop else minf(t * 60.0, 1.0) * pow(1.0 - t, 2.0)
		var value = lerpf(tone, grit * 2.0, noise) * envelope * loudness
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav

func _add_loop(sound: String, stream: AudioStream) -> void:
	var player = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	_loops[sound] = player

## Play a one-shot effect. With a position, it gets quieter with distance.
func play(sound: String, at = null, volume_db: float = 0.0) -> void:
	if at != null:
		var camera = get_viewport().get_camera_3d()
		if camera:
			volume_db -= camera.global_position.distance_to(at) * 0.12
	if volume_db < -40.0:
		return
	var voice = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(0.93, 1.07)
	voice.play()

## Set how loud a continuous sound is, from 0 (stopped) to 1.
func set_loop(sound: String, level: float, pitch: float = 1.0) -> void:
	var player = _loops[sound]
	if level <= 0.01:
		player.stop()
		return
	player.volume_db = linear_to_db(level)
	player.pitch_scale = pitch
	if not player.playing:
		player.play()
