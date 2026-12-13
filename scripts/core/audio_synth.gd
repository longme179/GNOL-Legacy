class_name AudioSynth
extends RefCounted
## AudioSynth — deterministic PCM16 AudioStreamWAV synthesizer for SFX and soft lo-fi BGM (P4-T3).

const SFX_MIX_RATE: int = 22050
const BGM_MIX_RATE: int = 16000
const SYNTH_SEED: int = 0x474E4F4C


static func build_sfx_bank() -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SYNTH_SEED
	return {
		&"step_stone": _build_step_stone(rng),
		&"step_water": _build_step_water(rng),
		&"pillar_collapse": _build_pillar_collapse(rng),
		&"page_flip": _build_page_flip(rng),
		&"combat_hit": _build_combat_hit(rng),
		&"ui_confirm": _build_ui_confirm(),
		&"ui_chime": _build_ui_chime(),
	}


static func build_lofi_bgm() -> AudioStreamWAV:
	var chords: Array[Array] = [
		[174.61, 220.00, 261.63, 329.63],
		[164.81, 196.00, 246.94, 293.66],
		[146.83, 174.61, 220.00, 261.63],
		[130.81, 164.81, 196.00, 246.94],
	]
	var chord_secs: float = 1.0
	var total_samples: int = int(round(float(chords.size()) * chord_secs * float(BGM_MIX_RATE)))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total_samples)
	var per_chord: int = total_samples / chords.size()
	for c_idx: int in range(chords.size()):
		var notes: Array = chords[c_idx]
		var offset: int = c_idx * per_chord
		for i: int in range(per_chord):
			var t: float = float(i) / float(BGM_MIX_RATE)
			var u: float = float(i) / float(per_chord)
			var env: float = _smooth_chord_env(u)
			var sig: float = 0.0
			for n_idx: int in range(notes.size()):
				var freq: float = float(notes[n_idx])
				var ph: float = TAU * freq * t
				var tri: float = 2.0 * absf(2.0 * fmod(freq * t, 1.0) - 1.0) - 1.0
				sig += (0.72 * sin(ph) + 0.28 * tri) * (0.30 if n_idx == 0 else 0.16)
			var lfo: float = 0.92 + 0.08 * sin(TAU * 0.5 * t)
			samples[offset + i] = clampf(sig * env * lfo * 0.42, -0.95, 0.95)
	return _pack_pcm16_wav(samples, BGM_MIX_RATE, true)


static func _smooth_chord_env(u: float) -> float:
	if u < 0.08:
		return u / 0.08
	if u > 0.84:
		return maxf(0.0, (1.0 - u) / 0.16)
	return 1.0 - 0.15 * ((u - 0.08) / 0.76)


static func _build_step_stone(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(0.09 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(180.0, 95.0, u)
		phase += TAU * freq / float(SFX_MIX_RATE)
		var env: float = pow(1.0 - u, 2.4) * minf(1.0, u * 18.0)
		var grit: float = rng.randf_range(-0.28, 0.28) * pow(1.0 - u, 4.0)
		samples[i] = (0.55 * sin(phase) + grit) * env * 0.65
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_step_water(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(0.13 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var smooth_noise: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(520.0, 880.0, minf(1.0, u * 1.4)) if u < 0.5 else lerpf(880.0, 340.0, (u - 0.5) * 2.0)
		phase += TAU * freq / float(SFX_MIX_RATE)
		smooth_noise = lerpf(smooth_noise, rng.randf_range(-1.0, 1.0), 0.25)
		var env: float = sin(PI * u) * pow(1.0 - u, 0.9)
		samples[i] = (0.45 * sin(phase) + 0.35 * smooth_noise) * env * 0.60
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_pillar_collapse(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(0.38 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var low_noise: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(92.0, 36.0, u)
		phase += TAU * freq / float(SFX_MIX_RATE)
		low_noise = lerpf(low_noise, rng.randf_range(-1.0, 1.0), 0.18)
		var crack: float = rng.randf_range(-0.45, 0.45) if (i % 41) < 5 else 0.0
		var env: float = minf(1.0, u * 14.0) * pow(1.0 - u, 1.35)
		samples[i] = (0.62 * sin(phase) + 0.34 * low_noise + 0.24 * crack) * env * 0.72
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_page_flip(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(0.12 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var prev_noise: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var raw: float = rng.randf_range(-1.0, 1.0)
		var rustle: float = raw - 0.75 * prev_noise
		prev_noise = raw
		var thump: float = 0.25 * sin(TAU * 140.0 * float(i) / float(SFX_MIX_RATE)) * pow(1.0 - u, 5.0)
		var env: float = sin(PI * u) * pow(1.0 - u, 0.8)
		samples[i] = clampf((0.42 * rustle + thump) * env * 0.75, -0.95, 0.95)
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_combat_hit(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(0.14 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(165.0, 62.0, u)
		phase += TAU * freq / float(SFX_MIX_RATE)
		var env: float = minf(1.0, u * 24.0) * pow(1.0 - u, 2.0)
		var snap: float = rng.randf_range(-0.35, 0.35) * pow(1.0 - u, 4.5)
		samples[i] = (0.68 * sin(phase) + snap) * env * 0.70
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_ui_confirm() -> AudioStreamWAV:
	var n: int = int(0.08 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = 523.25 if u < 0.45 else 783.99
		phase += TAU * freq / float(SFX_MIX_RATE)
		var env: float = minf(1.0, u * 20.0) * pow(1.0 - u, 1.5)
		samples[i] = sin(phase) * env * 0.38
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _build_ui_chime() -> AudioStreamWAV:
	var notes: Array[float] = [523.25, 659.25, 783.99, 987.77]
	var n: int = int(0.24 * float(SFX_MIX_RATE))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var seg: int = n / notes.size()
	for i: int in range(n):
		var idx: int = mini(i / seg, notes.size() - 1)
		var local_u: float = float(i - idx * seg) / float(seg)
		var t: float = float(i) / float(SFX_MIX_RATE)
		var env: float = minf(1.0, local_u * 12.0) * pow(1.0 - local_u, 1.2)
		samples[i] = (0.75 * sin(TAU * notes[idx] * t) + 0.25 * sin(TAU * notes[idx] * 2.0 * t)) * env * 0.36
	return _pack_pcm16_wav(samples, SFX_MIX_RATE, false)


static func _pack_pcm16_wav(samples: PackedFloat32Array, mix_rate: int, loop: bool) -> AudioStreamWAV:
	var count: int = samples.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var pcm: int = clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav
