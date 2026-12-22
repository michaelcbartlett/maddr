extends RefCounted

const HOLD_PATH := "res://audio/effects/beam_hold.wav"
const INTRO_SECONDS := 0.24
const HOLD_DB := -8.0
const CONTACT_PATH := "res://audio/effects/beam_contact.wav"
const CONTACT_DB := -13.0
const CONTACT_SECONDS := 0.16   # bridges the 0.1 s gap between damage ticks

var _player: AudioStreamPlayer
var _active := false
var _fade: Tween
var _contact: AudioStreamPlayer
var _contact_t := 0.0

## Called on every damage tick that lands; one loop covers all beams and targets.
func touch() -> void:
	_contact_t = CONTACT_SECONDS

func _update_contact(arena: Node, active: bool, dt: float) -> void:
	_contact_t = maxf(0.0, _contact_t - dt) if active else 0.0
	if _contact_t <= 0.0:
		if is_instance_valid(_contact) and _contact.playing: _contact.stop()
		return
	if not is_instance_valid(_contact):
		var stream := Sfx.recording(CONTACT_PATH) as AudioStreamWAV
		if stream == null: return
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_contact = AudioStreamPlayer.new()
		_contact.name = "BeamContactAudio"
		_contact.bus = &"SFX"
		_contact.stream = stream
		_contact.volume_db = CONTACT_DB
		arena.add_child(_contact)
	if not _contact.playing: _contact.play()

func update(arena: Node, active: bool, dt := 0.0) -> void:
	_update_contact(arena, active, dt)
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
	_contact_t = 0.0
	if is_instance_valid(_contact): _contact.stop()
	if _fade != null:
		_fade.kill()
		_fade = null
	if is_instance_valid(_player): _player.stop()
