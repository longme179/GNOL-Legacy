extends Node
## AudioDirector — Polyphonic procedural SFX: pre-baked AudioStreamWAV voices with pitch jitter, layered impacts & mute (v4.9.0).

const MIX_RATE: int = 22050
const VOICE_COUNT: int = 12
const RETRIGGER_MS: int = 28
# [dur, f_start, f_end, noise, noise_cut, tone, attack, decay_curve, harmonic, harmonic_ratio, volume]
const SFX: Dictionary = {
	"swing": [0.11, 300.0, 140.0, 0.70, 0.18, 0.15, 0.030, 1.6, 0.0, 2.0, 0.45],
	"swing_heavy": [0.20, 220.0, 90.0, 0.80, 0.12, 0.22, 0.050, 1.4, 0.0, 2.0, 0.55],
	"hit": [0.11, 190.0, 55.0, 0.45, 0.35, 0.90, 0.001, 2.0, 0.25, 2.0, 0.70],
	"crit": [0.18, 1250.0, 820.0, 0.35, 0.60, 0.60, 0.001, 2.4, 0.50, 2.0, 0.50],
	"parry": [0.38, 1560.0, 1480.0, 0.15, 0.90, 0.70, 0.001, 3.0, 0.60, 2.76, 0.50],
	"hurt": [0.16, 260.0, 90.0, 0.50, 0.40, 0.70, 0.001, 1.8, 0.40, 2.0, 0.65],
	"mine_hit": [0.07, 900.0, 600.0, 0.60, 0.70, 0.40, 0.001, 2.6, 0.30, 2.4, 0.45],
	"vein_hit": [0.13, 1320.0, 1250.0, 0.30, 0.80, 0.60, 0.001, 2.8, 0.50, 2.76, 0.40],
	"wood_hit": [0.08, 420.0, 260.0, 0.40, 0.30, 0.70, 0.001, 2.2, 0.20, 2.0, 0.50],
	"block_break": [0.18, 160.0, 60.0, 0.85, 0.45, 0.40, 0.001, 1.5, 0.0, 2.0, 0.60],
	"pickup": [0.08, 740.0, 1180.0, 0.0, 0.5, 0.80, 0.004, 1.2, 0.20, 2.0, 0.32],
	"craft": [0.22, 520.0, 1040.0, 0.0, 0.5, 0.80, 0.004, 1.0, 0.30, 1.5, 0.35],
	"enemy_death": [0.26, 520.0, 90.0, 0.40, 0.50, 0.70, 0.001, 1.6, 0.30, 2.0, 0.60],
	"boss_roar": [0.90, 92.0, 58.0, 0.50, 0.20, 0.90, 0.080, 1.2, 0.70, 1.5, 0.75],
	"boss_phase": [0.60, 70.0, 30.0, 0.60, 0.15, 1.00, 0.002, 1.4, 0.30, 2.0, 0.85],
	"telegraph": [0.30, 380.0, 760.0, 0.0, 0.5, 0.60, 0.020, 0.8, 0.40, 1.5, 0.35],
	"dash": [0.14, 500.0, 200.0, 0.80, 0.25, 0.10, 0.020, 1.5, 0.0, 2.0, 0.40],
	"shoot": [0.10, 900.0, 500.0, 0.30, 0.60, 0.50, 0.002, 2.0, 0.30, 2.0, 0.35],
	"chime": [0.60, 880.0, 880.0, 0.0, 0.5, 0.70, 0.003, 2.0, 0.50, 2.0, 0.35],
}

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
	rng.seed = 4904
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
	p.pitch_scale = maxf(0.2, pitch * randf_range(0.93, 1.07))
	p.volume_db = vol_db
	p.play()


static func synth(d: Array, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = float(d[0])
	var n: int = maxi(16, int(float(MIX_RATE) * dur))
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = float(d[1])
	var f1: float = float(d[2])
	for i: int in range(n):
		var t: float = float(i) / float(n)
		phase += f0 * pow(f1 / f0, t) / float(MIX_RATE)
		var env: float = minf(1.0, (float(i) / float(MIX_RATE)) / maxf(0.0001, float(d[6]))) * pow(1.0 - t, float(d[7]))
		var tone: float = sin(phase * TAU) + float(d[8]) * sin(phase * TAU * float(d[9]))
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
func play_boss_roar() -> void: play("boss_roar")
