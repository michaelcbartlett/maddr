extends RefCounted

const HOLD_PATH := "res://audio/effects/beam_hold.wav"
const INTRO_SECONDS := 0.24
const HOLD_DB := -8.0

var _player: AudioStreamPlayer
var _active := false
var _fade: Tween

func update(arena: Node, active: bool) -> void:
	if active == _active: return
	if active and not is_instance_valid(_player):
		var stream := Sfx.recording(HOLD_PATH) as AudioStreamWAV
		if stream == null: return
		stream.loop_begin = roundi(INTRO_SECONDS * stream.mix_rate)
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_player = AudioStreamPlayer.new()
		_player.name = "SustainedBeamAudio"
		_player.bus = &"SFX"
		_player.stream = stream
		arena.add_child(_player)
	_active = active
	if _fade != null: _fade.kill()
	if active:
		_player.volume_db = HOLD_DB
		_player.play()
	else:
		Sfx.play_group("beam_release")
		_fade = _player.create_tween()
		_fade.tween_property(_player, "volume_db", -50.0, 0.035)
		_fade.tween_callback(_player.stop)

func reset() -> void:
	_active = false
	if _fade != null:
		_fade.kill()
		_fade = null
	if is_instance_valid(_player): _player.stop()
