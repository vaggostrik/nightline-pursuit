class_name SoundManager
extends Node

const SAMPLE_RATE: float = 22050.0
const MAX_FRAMES_PER_UPDATE: int = 1024

var speed_kmh: float = 0.0
var throttle: float = 0.0
var drifting: bool = false
var nitro_active: bool = false
var braking: bool = false
var _playback_ref: WeakRef
var _audio_player: AudioStreamPlayer
var _engine_phase: float = 0.0
var _beep_phase: float = 0.0
var _beep_frequency: float = 0.0
var _beep_frames_left: int = 0
var _turbo_frames_left: int = 0
var _noise_filter: float = 0.0
var _engine_filter: float = 0.0
var _turbo_filter: float = 0.0
var _turbo_phase: float = 0.0
var _gear: int = 1
var _gear_shift_frames: int = 0
var _gear_blip_phase: float = 0.0
var _gear_blip_hz: float = 1500.0
var _rng := RandomNumberGenerator.new()
var engine_profile: String = "inline4"
var _motor_phase: float = 0.0
var siren_level: float = 0.0
var _siren_lfo: float = 0.0
var _siren_phase: float = 0.0

const GEAR_LIMITS: Array[float] = [22.0, 45.0, 75.0, 110.0, 150.0, 200.0]

const ENGINE_PRESETS: Dictionary = {
	"inline4": {"base": 44.0, "rev": 1.5, "h1": 0.45, "h2": 0.22, "h3": 0.14, "sub": 0.3, "ev": false},
	"inline6": {"base": 40.0, "rev": 1.6, "h1": 0.42, "h2": 0.24, "h3": 0.1, "sub": 0.34, "ev": false},
	"v8": {"base": 36.0, "rev": 1.35, "h1": 0.5, "h2": 0.18, "h3": 0.08, "sub": 0.4, "ev": false},
	"v12": {"base": 52.0, "rev": 2.1, "h1": 0.4, "h2": 0.26, "h3": 0.16, "sub": 0.26, "ev": false},
	"truck": {"base": 28.0, "rev": 0.9, "h1": 0.52, "h2": 0.12, "h3": 0.05, "sub": 0.5, "ev": false},
	"ev": {"base": 0.0, "rev": 0.0, "h1": 0.0, "h2": 0.0, "h3": 0.0, "sub": 0.0, "ev": true}
}


func _ready() -> void:
	_rng.randomize()
	if DisplayServer.get_name() == "headless":
		return
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = SAMPLE_RATE
	generator.buffer_length = 0.12
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "ProceduralAudio"
	_audio_player.stream = generator
	_audio_player.volume_db = -11.0
	add_child(_audio_player)
	_audio_player.play()
	_playback_ref = weakref(_audio_player.get_stream_playback())


func _exit_tree() -> void:
	if _audio_player != null:
		_audio_player.stop()
		_audio_player.stream = null
		_audio_player.free()
		_audio_player = null
	_playback_ref = null


func set_vehicle_state(
	current_speed_kmh: float,
	current_throttle: float,
	is_drifting: bool,
	is_nitro_active: bool,
	is_braking: bool
) -> void:
	speed_kmh = current_speed_kmh
	throttle = current_throttle
	drifting = is_drifting
	nitro_active = is_nitro_active
	braking = is_braking

	var new_gear := 1
	for limit in GEAR_LIMITS:
		if current_speed_kmh > limit:
			new_gear += 1
	if new_gear != _gear:
		if new_gear > _gear and current_speed_kmh > 15.0:
			_gear_shift_frames = int(SAMPLE_RATE * 0.14)
			_gear_blip_hz = 1500.0
		_gear = new_gear


func set_engine_profile(profile: String) -> void:
	if ENGINE_PRESETS.has(profile):
		engine_profile = profile


func play_countdown_beep(go_signal: bool = false) -> void:
	_beep_frequency = 1120.0 if go_signal else 760.0
	_beep_frames_left = int(SAMPLE_RATE * (0.32 if go_signal else 0.19))


func set_master_volume(percent: float) -> void:
	var normalized := clampf(percent, 0.0, 100.0) / 100.0
	AudioServer.set_bus_mute(0, normalized <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(normalized, 0.001)))


func set_siren(level: float) -> void:
	## Police pursuit siren, 0 (silent) to 1 (right behind the player).
	siren_level = clampf(level, 0.0, 1.0)


func _siren_sample() -> float:
	if siren_level <= 0.01:
		return 0.0
	# Slow two-tone wail: the pitch sweeps up and down like a classic cruiser.
	_siren_lfo = fposmod(_siren_lfo + 0.42 / SAMPLE_RATE, 1.0)
	var triangle := absf(_siren_lfo * 2.0 - 1.0)
	var hz := lerpf(640.0, 1280.0, triangle)
	_siren_phase = fposmod(_siren_phase + hz / SAMPLE_RATE, 1.0)
	var tone := sin(_siren_phase * TAU) + sin(_siren_phase * TAU * 2.0) * 0.25
	return tone * 0.045 * siren_level


func play_turbo() -> void:
	_turbo_frames_left = int(SAMPLE_RATE * 0.8)
	_turbo_phase = 0.0
	_turbo_filter = 0.0


func _electric_sample() -> float:
	# EV motor: a smooth rising whine plus faint inverter chatter.
	var motor_hz := clampf(90.0 + speed_kmh * 7.5, 90.0, 900.0)
	_motor_phase = fposmod(_motor_phase + motor_hz / SAMPLE_RATE, 1.0)
	var whine := sin(_motor_phase * TAU) * 0.032
	whine += sin(_motor_phase * TAU * 2.0) * 0.012
	var chatter := _rng.randf_range(-1.0, 1.0) * 0.006
	var rolling := sin(_motor_phase * TAU * 0.25) * 0.01 * clampf(speed_kmh / 60.0, 0.0, 1.0)
	var result := whine + chatter + rolling
	if braking:
		result += sin(_motor_phase * TAU) * 0.02
	return clampf(result, -0.35, 0.35)


func _process(_delta: float) -> void:
	var playback := _playback_ref.get_ref() as AudioStreamGeneratorPlayback if _playback_ref != null else null
	if playback == null:
		return
	var frames_available := mini(playback.get_frames_available(), MAX_FRAMES_PER_UPDATE)
	for _frame in range(frames_available):
		var preset: Dictionary = ENGINE_PRESETS[engine_profile]
		if preset["ev"]:
			var ev_sample := clampf(_electric_sample() + _siren_sample(), -0.82, 0.82)
			playback.push_frame(Vector2(ev_sample, ev_sample))
			continue
		var engine_hz := clampf(
			float(preset["base"]) + speed_kmh * float(preset["rev"]) + absf(throttle) * 26.0,
			34.0,
			560.0
		)
		_engine_phase = fposmod(_engine_phase + engine_hz / SAMPLE_RATE, 1.0)
		var wave := sin(_engine_phase * TAU) * float(preset["h1"])
		wave += sin(_engine_phase * TAU * 2.0) * float(preset["h2"])
		wave += sin(_engine_phase * TAU * 3.0) * float(preset["h3"])
		wave += sin(_engine_phase * TAU * 0.5) * float(preset["sub"])
		var smoothness := 0.035 + absf(throttle) * 0.05
		_engine_filter = lerpf(_engine_filter, wave, smoothness)
		var engine_gain := 0.028 + minf(speed_kmh, 200.0) * 0.00045 + absf(throttle) * 0.012
		var sample := _engine_filter * engine_gain

		if _gear_shift_frames > 0:
			# Brief torque dip and a descending shift chirp.
			sample *= 0.35
			_gear_blip_phase = fposmod(_gear_blip_phase + _gear_blip_hz / SAMPLE_RATE, 1.0)
			_gear_blip_hz = maxf(_gear_blip_hz - 7000.0 / SAMPLE_RATE, 700.0)
			sample += sin(_gear_blip_phase * TAU) * 0.09
			_gear_shift_frames -= 1

		if drifting:
			# Tires: band-limited screech with a little high-frequency squeal.
			var white_noise := _rng.randf_range(-1.0, 1.0)
			_noise_filter = lerpf(_noise_filter, white_noise, 0.09)
			sample += _noise_filter * 0.16
			sample += sin(_engine_phase * TAU * 6.0) * 0.02
		else:
			_noise_filter = lerpf(_noise_filter, 0.0, 0.06)

		if braking:
			sample += _rng.randf_range(-0.02, 0.02)
		if nitro_active:
			sample += sin(_engine_phase * TAU * 3.0) * 0.055

		if _turbo_frames_left > 0:
			var turbo_progress := 1.0 - float(_turbo_frames_left) / (SAMPLE_RATE * 0.8)
			var envelope := sin(turbo_progress * PI)
			# Spooling air: filtered noise whose cutoff sweeps up then down.
			var noise := _rng.randf_range(-1.0, 1.0)
			var cutoff := 0.03 + 0.32 * envelope
			_turbo_filter = lerpf(_turbo_filter, noise, cutoff)
			sample += _turbo_filter * 0.26 * envelope
			# Blow-off whine dropping in pitch.
			var whine_hz := lerpf(2100.0, 480.0, turbo_progress)
			_turbo_phase = fposmod(_turbo_phase + whine_hz / SAMPLE_RATE, 1.0)
			sample += sin(_turbo_phase * TAU) * 0.055 * envelope
			_turbo_frames_left -= 1

		if _beep_frames_left > 0:
			sample += sin(_beep_phase * TAU) * 0.18
			_beep_phase = fposmod(_beep_phase + _beep_frequency / SAMPLE_RATE, 1.0)
			_beep_frames_left -= 1

		sample += _siren_sample()
		sample = clampf(sample, -0.82, 0.82)
		playback.push_frame(Vector2(sample, sample))
