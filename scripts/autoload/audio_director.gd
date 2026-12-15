extends Node
## AudioDirector — Lightweight procedural SFX synthesizer & mute controller for GNOL Legacy v4.0.

var muted: bool = false
var _player: AudioStreamPlayer = null


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = &"Master"
	add_child(_player)


func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)


func play_tone(freq_hz: float = 440.0, dur_sec: float = 0.08, volume: float = 0.18) -> void:
	if muted or DisplayServer.get_name() == "headless" or _player == null:
		return
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = maxf(dur_sec + 0.02, 0.05)
	_player.stream = gen
	_player.play()
	var pb: AudioStreamGeneratorPlayback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var frames: int = int(gen.mix_rate * dur_sec)
	var phase: float = 0.0
	var inc: float = freq_hz / gen.mix_rate
	for i: int in range(frames):
		var env: float = 1.0 - (float(i) / float(maxi(1, frames)))
		var s: float = sin(phase * TAU) * volume * env
		pb.push_frame(Vector2(s, s))
		phase = fmod(phase + inc, 1.0)


func play_mine_hit() -> void: play_tone(210.0, 0.05, 0.16)
func play_block_break() -> void: play_tone(150.0, 0.09, 0.22)
func play_swing() -> void: play_tone(320.0, 0.06, 0.14)
func play_pickup() -> void: play_tone(660.0, 0.06, 0.15)
func play_craft() -> void: play_tone(520.0, 0.10, 0.18)
func play_hit() -> void: play_tone(120.0, 0.08, 0.22)
func play_boss_roar() -> void: play_tone(92.0, 0.28, 0.26)
