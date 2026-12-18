extends Node
## AudioDirector — 16-voice polyphonic procedural SFX engine with multi-mode synthesis & zero-overlap foley (v4.10.0).

const MIX_RATE: int = 22050
const VOICE_COUNT: int = 16
const RETRIGGER_MS: int = 26
const SFX: Dictionary = SfxBankV4.PROFILES

var muted: bool = false
var _voices: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next_voice: int = 0
var _last_play_ms: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bus: StringName = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	for i: int in range(VOICE_COUNT):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_voices.append(p)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4100
	for k: Variant in SFX.keys():
		_streams[k] = synth(SFX[k] as Array, rng)


func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)


func play(sfx: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if muted or _voices.is_empty() or not _streams.has(sfx):
		return
	var now: int = Time.get_ticks_msec()
	if now - int(_last_play_ms.get(sfx, -1000)) < RETRIGGER_MS:
		return
	_last_play_ms[sfx] = now
	var p: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICE_COUNT
	p.stream = _streams[sfx] as AudioStreamWAV
	p.pitch_scale = maxf(0.2, pitch * randf_range(0.94, 1.06))
	p.volume_db = vol_db
	p.play()


static func synth(d: Array, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = float(d[0])
	var n: int = maxi(16, int(float(MIX_RATE) * dur))
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	var phase2: float = 0.0
	var lp: float = 0.0
	var f0: float = maxf(20.0, float(d[1]))
	var f1: float = maxf(20.0, float(d[2]))
	var f2_0: float = float(d[11]) if d.size() > 11 else 0.0
	var f2_1: float = float(d[12]) if d.size() > 12 else 0.0
	var mode: int = int(d[13]) if d.size() > 13 else 0
	var atk: float = maxf(0.0005, float(d[6]))
	var dec: float = float(d[7])
	var h_amp: float = float(d[8])
	var h_rat: float = float(d[9])
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var sec: float = float(i) / float(MIX_RATE)
		var freq: float = f0 * pow(f1 / f0, t)
		if mode == 2:
			freq *= 1.0 + 0.14 * sin(t * TAU * 7.5)
		phase += freq / float(MIX_RATE)
		var env: float = minf(1.0, sec / atk) * pow(1.0 - t, dec)
		var tone: float = sin(phase * TAU)
		if mode == 3:
			tone = sin(phase * TAU + h_amp * 1.4 * sin(phase * TAU * h_rat) * (1.0 - t))
		else:
			tone += h_amp * sin(phase * TAU * h_rat)
		if mode == 1 and f2_0 > 20.0 and t >= 0.40:
			var t2: float = (t - 0.40) / 0.60
			var f2: float = f2_0 * pow(maxf(20.0, f2_1) / f2_0, t2)
			phase2 += f2 / float(MIX_RATE)
			var env2: float = minf(1.0, t2 * 14.0) * pow(1.0 - t2, maxf(1.0, dec * 0.85))
			tone = tone * 0.45 + (sin(phase2 * TAU) + h_amp * 0.7 * sin(phase2 * TAU * h_rat)) * env2
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), float(d[4]))
		var v: float = (tone * float(d[5]) + lp * float(d[3]) * 2.0) * env * float(d[10])
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w: AudioStreamWAV = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	return w


func play_mine_hit() -> void: play("mine_hit")
func play_block_break() -> void: play("block_break")
func play_swing() -> void: play("swing")
func play_pickup() -> void: play("pickup", 1.0, -3.0)
func play_craft() -> void: play("craft")
func play_hit() -> void: play("hit")
func play_boss_roar(boss_id: String = "") -> void:
	var key: String = "boss_roar"
	if boss_id == "boss_briar_stag": key = "boss_roar_briar"
	elif boss_id == "boss_tide_automaton": key = "boss_roar_tide"
	elif boss_id == "boss_frost_archon": key = "boss_roar_frost"
	elif boss_id == "boss_ember_titan": key = "boss_roar_ember"
	elif boss_id == "boss_astral_wyrm": key = "boss_roar_astral"
	play(key)
