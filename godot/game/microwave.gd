extends RefCounted
## One continuous target per emitter. Breaking contact discards the charge.
const Geometry = preload("res://game/shot_geometry.gd")
const View = preload("res://enemies/enemy_view.gd")
const Gore = preload("res://fx/gore.gd")
const LOCK_SECONDS := 1.15
const BEAM_COLOR := Color("#ffb65c")
const HOT_COLOR := Color("#fff1a2")
const DIRECT_SCALE := 8.0
const SPLASH_SCALE := 7.0
const SPLASH_RADIUS := 150.0
const CHARGE_SOUND := "res://audio/effects/microwave.wav"

var _frame := 0
var _emitters := {}
var _charge_stream: AudioStream

static func cycle_time(cd: float) -> float:
	return LOCK_SECONDS + recovery_time(cd)

static func recovery_time(cd: float) -> float:
	return maxf(0.65, cd * 2.0)

static func focused_power(damage: float, shots: int) -> float:
	return damage * (1.0 + 0.5 * (shots - 1))

func reset() -> void:
	for emitter in _emitters.values():
		_release_target(emitter)
		var player: AudioStreamPlayer = emitter.get("charge_player")
		if is_instance_valid(player): player.queue_free()
	_frame = 0
	_emitters.clear()

func begin_frame(dt: float) -> void:
	_frame += 1
	for emitter in _emitters.values():
		emitter.cooldown = maxf(0.0, emitter.cooldown - dt)

func finish_frame() -> void:
	for emitter in _emitters.values():
		if emitter.last_frame != _frame and emitter.target != 0: _release_target(emitter)

func _release_target(emitter: Dictionary) -> void:
	emitter.target = 0
	emitter.heat = 0.0
	var player: AudioStreamPlayer = emitter.get("charge_player")
	if is_instance_valid(player): player.stop()

func _mix_charge(arena: Node, emitter: Dictionary, progress: float) -> void:
	var player: AudioStreamPlayer = emitter.get("charge_player")
	if player == null:
		if _charge_stream == null: _charge_stream = Sfx.recording(CHARGE_SOUND)
		if _charge_stream == null: return
		player = AudioStreamPlayer.new()
		player.name = "MicrowaveCharge"
		player.bus = &"SFX"
		player.stream = _charge_stream
		arena.add_child(player)
		emitter.charge_player = player
	player.volume_db = lerpf(-12.0, 9.0, pow(progress, 1.35))
	player.pitch_scale = lerpf(0.88, 1.55, progress)
	if not player.playing: player.play()

func fire(a, dt: float, source: int, angle: float, muzzle: Vector2, shoulder: Vector2, multiplier: float) -> bool:
	if not _emitters.has(source):
		_emitters[source] = {"target": 0, "heat": 0.0, "cooldown": 0.0, "last_frame": -2}
	var emitter: Dictionary = _emitters[source]
	if emitter.cooldown > 0.0: return false
	emitter.last_frame = _frame
	var is_orb: bool = a.OrbArm.owns_source(source)
	var stats := Run.orb_stats if is_orb else Run.S
	var derived := Run.orb_derived if is_orb else Run.D
	var width := maxf(5.0, derived.width * 0.7)
	var direction := Vector2.from_angle(angle)
	var barrel := muzzle - shoulder
	var clear: float = a.ray_len(shoulder.x, shoulder.y, barrel.normalized().x, barrel.normalized().y, barrel.length())
	var blocked := clear < barrel.length() - 0.001
	var start := shoulder if blocked else muzzle
	var distance: float = a.ray_len(muzzle.x, muzzle.y, direction.x, direction.y, derived.range) if not blocked else clear
	var end := muzzle + direction * distance if not blocked else shoulder + barrel.normalized() * clear
	var target: Enemy = null
	var closest := 1.0
	if not blocked:
		for enemy: Enemy in a.enemies:
			if not enemy.targetable() or enemy.arrival_t > 0.0: continue
			var at := Geometry.body_fraction(shoulder, end, View.hurt_shape(enemy), width * 0.5)
			if at >= 0.0 and at < closest:
				closest = at
				target = enemy
		if target != null: end = shoulder.lerp(end, closest)
	var target_id := target.get_instance_id() if target != null else 0
	if emitter.target != target_id:
		_release_target(emitter)
		emitter.target = target_id
	if target != null: emitter.heat += dt
	var progress := clampf(emitter.heat / LOCK_SECONDS, 0.0, 1.0)
	if target != null: _mix_charge(a, emitter, progress)
	var beam := {"x1":start.x,"y1":start.y,"x2":end.x,"y2":end.y,"w":width + progress * 4.0,
		"t":0.06,"m":0.06,"col":BEAM_COLOR.lerp(HOT_COLOR, progress),"sus":false,"source":source,"fresh":true,
		"microwave":true,"heat":progress}
	var index: int = a.beams.find_custom(func(ray): return ray.get("microwave", false) and ray.source == source)
	if index >= 0: a.beams[index] = beam
	else: a.beams.append(beam)
	if target == null or emitter.heat + 0.000001 < LOCK_SECONDS: return false

	_release_target(emitter)
	emitter.cooldown = recovery_time(derived.cd)
	var power := focused_power(derived.dmg, derived.shots) * multiplier * Run.blaster_power_mult(a.P.hp, Run.D.maxHp, a.P.moving, is_orb)
	var color := Color("#8ad9ff") if Gore.is_machine(target) else Color("#ff884a")
	a.hit(target, power * DIRECT_SCALE, {"source":source,"col":color,"proc":true,"gib":true,"microwave_burst":true,
		"kx":direction.x,"ky":direction.y})
	var splash_damage: float = power * SPLASH_SCALE * stats.boomMul
	var splash_radius: float = SPLASH_RADIUS * sqrt(stats.boomMul)
	a.explode(target.x, target.y, splash_damage, splash_radius, color, target, source, "microwave_impact", &"microwave")
	return true

func draw_charge(canvas: Node2D, beams: Array) -> void:
	for beam in beams:
		if not beam.get("microwave", false) or beam.heat <= 0.0: continue
		var point := Vector2(beam.x2, beam.y2)
		canvas.draw_arc(point, 9.0, 0.0, TAU, 24, Color(0.9, 0.48, 0.2, 0.42), 1.5, true)
		canvas.draw_arc(point, 9.0, -PI / 2.0, TAU * beam.heat - PI / 2.0, 24, HOT_COLOR, 2.3, true)
