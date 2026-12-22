extends Node
## Autoload "Sfx": the prototype's synth blips (index.html snd()), pre-rendered to AudioStreamWAV.
## play(name) — same frequency / duration / wave / volume / slide as the browser calls. Keyed sounds are throttled to 55 ms.
## "noise" is sample-and-hold white noise re-drawn at the sliding frequency (swishes, whip cracks, throws).

const RATE := 22050
const MIX_DB := -4.0
# name: [freq, dur, wave, vol, slide, throttle]
const P := {
	"arrival": [720, .5, "saw", .035, 2.0, false],
	"disguise_poof": [750, .2, "noise", .045, .15, false],
	"break": [2400, .22, "saw", .045, .12, true],
	"las": [900, .07, "saw", .018, .5, true], "bul": [300, .05, "square", .02, .5, true], "raz": [1400, .06, "tri", .02, .6, true],
	"hum": [120, .12, "saw", .012, 1.1, true], "bosskill": [80, .6, "square", .03, .5, false],
	"pick": [1200, .04, "square", .02, 1.3, true], "cash": [1600, .04, "square", .02, 1.3, true], "hurt": [150, .15, "saw", .06, .5, false],
	"boom": [90, .25, "saw", .06, .4, true], "zap": [1800, .05, "saw", .02, .4, true], "frz": [1200, .08, "tri", .04, 1.5, true],
	"mind": [330, .25, "sine", .05, 2.0, true], "ebul": [500, .05, "square", .015, .7, true], "slam": [50, .45, "saw", .08, .4, false],
	"charge": [120, .3, "saw", .05, 2.0, false], "leap": [220, .4, "square", .04, 2.0, false], "blink": [1600, .15, "saw", .05, .3, false],
	"dash": [1600, .15, "saw", .05, .3, false],
	"shard": [1400, .08, "tri", .04, .6, false], "nova": [300, .5, "sine", .06, .3, false], "eyelaser": [200, .9, "saw", .06, 1.5, false],
	"moon": [60, .4, "saw", .07, .3, false], "crate": [660, .15, "square", .05, 1.5, false], "key": [880, .3, "tri", .06, 1.5, false],
	"gotkey": [1200, .3, "tri", .06, 1.5, false], "vault": [80, .6, "saw", .07, .5, false], "clear1": [523, .12, "square", .05, 0.0, false],
	"clear2": [784, .2, "square", .05, 0.0, false], "buy1": [880, .08, "square", .05, 0.0, false], "buy2": [1320, .1, "square", .04, 0.0, false],
	"ui": [500, .03, "square", .02, 0.0, true], "select": [440, .1, "square", .04, 0.0, false], "reroll": [600, .06, "square", .04, 0.0, false],
	"win": [660, .5, "saw", .06, 2.0, false], "lose": [200, .5, "saw", .06, .3, false], "siren": [700, .5, "tri", .04, 1.4, false],
	# bionic-arm melee: one swing per weapon, plus a body thud when it connects
	"punch": [140, .09, "square", .04, .5, true], "stab": [1700, .07, "tri", .03, .45, true],
	"slash": [2600, .16, "noise", .05, .25, true], "whip": [3400, .09, "noise", .06, .12, true], "thud": [95, .07, "square", .035, .6, true],
	"melt": [70, .5, "sine", .065, .25, false],         # radiation meltdown
	"throw": [700, .12, "noise", .03, .4, false],      # grenade toss
	"capshot": [1400, .18, "saw", .04, .3, true],      # Patience Capacitor charged laser
	"capclick": [1800, .035, "square", .045, .12, true], # Rhythm Capacitor's one-shot timing cue
	"shrink": [900, .22, "sine", .05, .3, true], "squish": [180, .12, "noise", .06, .35, true],   # Shrink Ray
	"kick": [260, .1, "noise", .05, .5, true],   # Freeze Ray: booting an ice block
	"logo": [110, .35, "saw", .08, .5, false], "logo2": [1760, .25, "tri", .05, .6, false],   # studio name sting
}

## Recorded sounds: res://audio/weapons/<group>_1.wav (or .ogg) .. _N. Drop in replacements with
## the same names. group: [volume dB, throttle ms]. Every file is mastered to one loudness, so these
## numbers alone are the mix; tools/audio/level_recordings.py brings a replacement to that loudness.
const GROUPS := {
	"gun_pistol": [-1.0, 45], "gun_blunder": [2.0, 60], "gun_rifle": [1.0, 60], "gun_repeater": [-5.0, 40],
	"blade": [-5.0, 45], "blade_ping": [-11.0, 60], "sword": [-4.0, 60], "knife": [-5.0, 50], "ricochet": [-14.0, 70], "bullet_hit": [-8.0, 60],
	"microwave_impact": [2.0, 0], "slug_muzzle": [0.0, 45],
	"laser_rifle": [-3.0, 55], "laser_repeater": [-6.0, 45],
	"ironclad_landing": [4.0, 0],
	"beaker_land": [-4.0, 0],
	"prop_break": [-4.0, 55], "glass_break": [-4.0, 55],
	"light_shot": [-5.0, 40], "heavy_shot": [-1.0, 60],
	"revolver_reload": [-6.0, 0], "revolver_seat": [-9.0, 0],
	"tesla_coil": [-7.0, 90], "chain_lightning": [-4.0, 55],
	# Enemy contact sits under the gunshot; the throttle keeps a piercing volley to one sound.
	"laser_hit": [-9.0, 60], "metal_hit": [-9.0, 65], "crit_hit": [-7.0, 90],
	"enemy_death": [-4.0, 70], "machine_death": [-5.0, 70],
	"focused_laser": [-4.0, 55], "heavy_laser": [2.0, 55], "beam_release": [-8.0, 55],
}
## Groups that share another group's recordings but keep their own level and throttle.
const ALIASES := {"slug_muzzle":"microwave_impact", "machine_death":"prop_break"}
var _groups := {}
var _last_variant := {}
var _microwave_impacts: Array = []
var _streams := {}
var _last := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _variation_rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 24:   # frequent hit sounds must not cut off longer cues
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); _players.append(p)

## Source checkouts read replacement recordings directly. Builds use imported resources.
static func recording(path: String) -> AudioStream:
	if OS.has_feature("editor") and FileAccess.file_exists(ProjectSettings.globalize_path(path)):
		var local := ProjectSettings.globalize_path(path)
		match path.get_extension():
			"wav": return AudioStreamWAV.load_from_file(local)
			"ogg": return AudioStreamOggVorbis.load_from_file(local)
			"mp3": return AudioStreamMP3.load_from_file(local)
	return load(path) if ResourceLoader.exists(path) else null

func _variants(group: String) -> Array:
	if ALIASES.has(group): return _variants(ALIASES[group])
	if not _groups.has(group):
		var paths := []
		for i in range(1,17):
			for extension in ["wav","ogg"]:
				var path := "res://audio/%s/%s_%d.%s" % ["effects" if group == "enemy_death" else "weapons",group,i,extension]
				if FileAccess.file_exists(path) or ResourceLoader.exists(path):
					paths.append(path);break
		_groups[group]=paths
	return _groups[group]

func _variant_index(group: String, count: int) -> int:
	var previous := int(_last_variant.get(group, -1))
	if group == "microwave_impact":
		if _microwave_impacts.is_empty():
			_microwave_impacts = range(count)
			_microwave_impacts.shuffle()
			if count > 1 and _microwave_impacts.back() == previous:
				_microwave_impacts.push_front(_microwave_impacts.pop_back())
		return int(_microwave_impacts.pop_back())
	var index := _variation_rng.randi_range(0, count - 1)
	if count > 1 and index == previous: index = (index + _variation_rng.randi_range(1, count - 1)) % count
	return index

## Plays a random variant, never the same one twice in a row, with slight pitch and level drift.
func play_group(group: String, gain_db := 0.0) -> bool:
	if not GROUPS.has(group):return false
	var list: Array = _variants(group)
	if list.is_empty(): return false
	var now := Time.get_ticks_msec()
	if _last.has(group) and now-_last[group] < int(GROUPS[group][1]): return true
	_last[group] = now
	var index := _variant_index(group, list.size())
	_last_variant[group] = index
	var p := _voice()
	var path: String=list[index]
	if not _streams.has(path):_streams[path]=recording(path)
	if _streams[path]==null:return false
	p.stream = _streams[path]
	p.pitch_scale = _variation_rng.randf_range(0.96, 1.04)
	p.volume_db = MIX_DB + float(GROUPS[group][0]) + gain_db + _variation_rng.randf_range(-1.0, 0.6)
	p.play()
	return true

func _render(d: Array) -> AudioStreamWAV:
	var f0: float = d[0]; var dur: float = d[1] + 0.02; var wave: String = d[2]; var vol: float = d[3]; var slide: float = d[4]
	var n := int(RATE * dur)
	var data := PackedByteArray(); data.resize(n * 2)
	var ph := 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = int(f0 * 1000.0 + dur * 7919.0)
	var held := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := clampf(t / d[1], 0.0, 1.0)
		var f := f0 * (pow(maxf(20.0 / f0, slide), k) if slide > 0.0 else 1.0)   # exponential ramp, like the WebAudio call
		var wrapped := ph + f / RATE >= 1.0
		ph = fmod(ph + f / RATE, 1.0)
		if wave == "noise" and (wrapped or i == 0): held = rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match wave:
			"square": s = 1.0 if ph < 0.5 else -1.0
			"saw": s = ph * 2.0 - 1.0
			"tri": s = 1.0 - 4.0 * absf(ph - 0.5)
			"noise": s = held
			_: s = sin(ph * TAU)
		var env := vol * pow(0.0001 / vol, k) if k < 1.0 else 0.0     # exponential decay to silence
		var v := clampi(int(s * env * 6.0 * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = RATE; w.stereo = false; w.data = data
	return w

## Synth names that now have recordings.
const RECORDED := {"slash":"sword","stab":"knife"}
## Tuned cues keep their pitch. Everything else drifts slightly, so repeats never sound stamped out.
const MUSICAL := ["ui", "select", "reroll", "buy1", "buy2", "clear1", "clear2", "win", "lose", "logo", "logo2",
	"key", "gotkey", "siren", "arrival", "capclick", "mind"]
const MAX_TAKES := 8
var _takes := {}

## A cue's recordings: effects/<name>.wav, then optional <name>_2.wav .. <name>_8.wav.
func _cue_takes(name: String) -> Array:
	if not _takes.has(name):
		var list := []
		for i in range(1, MAX_TAKES + 1):
			var path := "res://audio/effects/%s.wav" % (name if i == 1 else "%s_%d" % [name, i])
			if FileAccess.file_exists(path) or ResourceLoader.exists(path): list.append(path)
		_takes[name] = list
	return _takes[name]

func _cue_stream(name: String) -> AudioStream:
	var takes := _cue_takes(name)
	if takes.is_empty():
		if not _streams.has(name): _streams[name] = _render(P[name])
		return _streams[name]
	var index := _variant_index(name, takes.size()); _last_variant[name] = index
	var key: String = name if index == 0 else takes[index]
	if not _streams.has(key): _streams[key] = recording(takes[index])
	return _streams[key]

## Round robin, but never cut off a long cue while another voice is free.
func _voice() -> AudioStreamPlayer:
	for i in _players.size():
		var candidate := (_next + i) % _players.size()
		if not _players[candidate].playing: _next = candidate; break
	var p := _players[_next]; _next = (_next + 1) % _players.size()
	return p

func play(name: String, pitch := 1.0) -> void:
	if not P.has(name): return
	if RECORDED.has(name) and play_group(RECORDED[name]): return
	var now := Time.get_ticks_msec()
	if P[name][5]:
		if _last.has(name) and now - _last[name] < 55: return
		_last[name] = now
	var stream := _cue_stream(name)
	if stream == null: return
	var p := _voice()
	if name not in MUSICAL: pitch *= _variation_rng.randf_range(0.95, 1.05)
	p.stream = stream; p.pitch_scale = pitch; p.volume_db = MIX_DB; p.play()
