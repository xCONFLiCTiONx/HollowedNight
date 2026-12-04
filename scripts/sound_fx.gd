class_name SoundFx
extends Node

## Lightweight procedural PCM audio synthesizer for crisp atmospheric SFX
## without external audio dependencies.

const SAMPLE_RATE := 22050
const POOL_SIZE := 6

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx := 0


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_streams["lance_fire"] = _make_sweep(0.11, 780.0, 260.0, 0.20, true)
	_streams["enemy_fire"] = _make_sweep(0.13, 420.0, 170.0, 0.16, true)
	_streams["shield_hit"] = _make_tone(0.12, 520.0, 0.22, 18.0)
	_streams["hull_hit"] = _make_sweep(0.16, 180.0, 75.0, 0.28, false)
	_streams["explosion"] = _make_noise_boom(0.42, 0.34)
	_streams["scan_pulse"] = _make_sweep(0.38, 290.0, 620.0, 0.22, false)
	_streams["ward_pulse"] = _make_sweep(0.32, 340.0, 740.0, 0.24, false)
	_streams["pickup_chime"] = _make_chord(0.24, [587.3, 880.0], 0.18)
	_streams["dock_chord"] = _make_chord(0.45, [220.0, 329.6, 440.0], 0.20)


func play(sfx_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not SettingsStore.load_sound_enabled():
		return
	var stream: AudioStreamWAV = _streams.get(sfx_name)
	if not stream or _players.is_empty():
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func _make_sweep(dur: float, f0: float, f1: float, amp: float, sharp_decay: bool) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.2 if sharp_decay else 1.4) * minf(1.0, t * 24.0)
		var s := sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
		var sample := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _make_tone(dur: float, freq: float, amp: float, fm_hz: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.0) * minf(1.0, t * 30.0)
		var s := sin(TAU * freq * sec + sin(TAU * fm_hz * sec) * 1.4)
		var sample := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _make_noise_boom(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.8) * minf(1.0, t * 40.0)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.86 + noise * 0.14
		var sub := sin(TAU * lerpf(92.0, 34.0, t) * sec) * 0.65
		var sample := int(clampf((lp * 0.8 + sub) * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _make_chord(dur: float, freqs: Array, amp: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.6) * minf(1.0, t * 22.0)
		var acc := 0.0
		for f in freqs:
			acc += sin(TAU * float(f) * sec)
		acc /= float(maxi(1, freqs.size()))
		var sample := int(clampf(acc * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	return _wrap_wav(data)


func _wrap_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	return wav
