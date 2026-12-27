class_name LiveMusic
extends RefCounted

const MAX_FILE_BYTES := 100 * 1024 * 1024
const PICKER_FILTER := "*.mp3,*.wav,*.ogg;MP3, WAV and Ogg Vorbis;audio/mpeg,audio/wav,audio/x-wav,audio/ogg,application/ogg"
const RANGES := [Vector2(38, 160), Vector2(160, 2100), Vector2(2100, 8000)]

var beat := 0.0
var energy := 0.0
var bands := Vector3.ZERO
var pulse_count := 0
var spectrum: AudioEffectSpectrumAnalyzerInstance

var beat_period := 0.52
var since_pulse := 1.2
var warmup := 0.0
var previous_level := 0.0
var slow_level := 0.0
var peak_level := 0.035
var baseline_initialized := false

func connect_to(player: AudioStreamPlayer) -> void:
	var bus := AudioServer.get_bus_count()
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "Room music")
	var effect := AudioEffectSpectrumAnalyzer.new()
	effect.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	AudioServer.add_bus_effect(bus, effect)
	spectrum = AudioServer.get_bus_effect_instance(bus, 0)
	player.bus = AudioServer.get_bus_name(bus)

func reset() -> void:
	beat = 0.0
	energy = 0.0
	bands = Vector3.ZERO
	pulse_count = 0
	beat_period = 0.52
	since_pulse = 1.2
	warmup = 0.1
	previous_level = 0.0
	slow_level = 0.0
	peak_level = 0.035
	baseline_initialized = false

func sample(delta: float) -> void:
	if spectrum == null:
		return
	var levels := Vector3.ZERO
	for i in RANGES.size():
		var band: Vector2 = RANGES[i]
		var stereo := spectrum.get_magnitude_for_frequency_range(band.x, band.y)
		levels[i] = maxf(stereo.x, stereo.y)
	follow(levels, delta)

func follow(levels: Vector3, delta: float) -> void:
	if warmup > 0.0:
		warmup -= delta
		return

	var loudness := maxf(levels.x, maxf(levels.y, levels.z))
	peak_level = maxf(loudness, lerpf(peak_level, 0.015, 1.0 - exp(-delta * 0.38)))
	var normalized := levels / maxf(peak_level, 0.012)
	var present := loudness > 0.0012
	var energy_target := pow(clampf(loudness / peak_level, 0.0, 1.0), 0.60) if present else 0.0
	energy = lerpf(energy, energy_target, 1.0 - exp(-delta * (8.0 if energy_target > energy else 3.0)))
	bands = bands.lerp(normalized.clamp(Vector3.ZERO, Vector3.ONE), 1.0 - exp(-delta * 4.0))

	# Weight the low band for kicks and retain enough midrange to catch percussion without bass.
	var transient_level := levels.x * 0.82 + levels.y * 0.32 + levels.z * 0.12
	if not baseline_initialized:
		slow_level = transient_level * 0.5
		baseline_initialized = true
	since_pulse += delta
	var rising := transient_level - previous_level > maxf(0.00045, slow_level * 0.055)
	var above_baseline := transient_level > maxf(0.0016, slow_level * 1.29)
	var minimum_gap := clampf(beat_period * 0.68, 0.33, 0.48)
	if present and rising and above_baseline and since_pulse >= minimum_gap:
		if pulse_count > 0 and since_pulse < 1.12:
			beat_period = lerpf(beat_period, since_pulse, 0.23)
		pulse_count += 1
		since_pulse = 0.0
	beat = maxf(pulse_count - 1, 0) + minf(since_pulse / beat_period, 0.98)
	previous_level = transient_level
	slow_level = lerpf(slow_level, transient_level, 1.0 - exp(-delta * 4.0))

static func read(path: String) -> Dictionary:
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		return {"error": "Couldn't open this file"}
	if source.get_length() > MAX_FILE_BYTES:
		return {"error": "Choose a file under 100 MB"}
	var data := source.get_buffer(source.get_length())
	if data.size() < 12:
		return {"error": "This file is empty or unreadable"}

	# Android pickers return content URIs, which may have no filename or extension.
	var magic := data.slice(0, 4).get_string_from_ascii()
	var stream: AudioStream
	if magic in ["RIFF", "RF64"] and data.slice(8, 12).get_string_from_ascii() == "WAVE":
		stream = AudioStreamWAV.load_from_buffer(data, {"edit/loop_mode": 1})
	elif magic == "OggS":
		stream = AudioStreamOggVorbis.load_from_buffer(data)
	elif data.slice(0, 3).get_string_from_ascii() == "ID3" or (data[0] == 0xff and (data[1] & 0xe0) == 0xe0):
		stream = AudioStreamMP3.load_from_buffer(data)
	if stream == null or stream.get_length() <= 0.0:
		return {"error": "Choose a valid MP3, WAV or Ogg Vorbis file"}
	var title := path.get_file().uri_decode().get_basename()
	if path.begins_with("content://"):
		title = path.uri_decode().get_file().get_basename()
		if title.contains(":"):
			title = title.get_slice(":", title.get_slice_count(":") - 1)
		if title.is_empty() or title.is_valid_int():
			title = "Your music"
	return {"stream": stream, "title": title}

