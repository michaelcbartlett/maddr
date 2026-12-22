extends RefCounted
## Render-only game feel for the arena: camera follow with aim look-ahead, smooth noise shake,
## firing kick, short hit-stop on kills, and the additive impact flashes (kill bursts, hit sparks).
## Gameplay never reads anything here. Headless runs (the test suite) keep the original fixed camera
## and real-time dt, so every deterministic check sees exactly the old simulation.

## Off in headless test runs: deterministic camera position and unscaled time.
var enabled := DisplayServer.get_name() != "headless"

# --- camera ---------------------------------------------------------------
const LEAD_AIM := 0.0           # px the view leans toward the aim (off: any lean caused motion sickness)
const LEAD_MOVE := 0.0          # seconds of movement look-ahead (off: the camera stays locked on the Doctor)
const LEAD_MAX := 64.0
const FOLLOW_RATE := 7.5        # exponential approach per second
const KICK := 0.0               # px pushed against the aim while the gun recoils (off)
var _lead := Vector2.ZERO
var _noise := FastNoiseLite.new()
var _clock := 0.0

# --- hit-stop -------------------------------------------------------------
const STOP_SCALE := 0.06        # simulation speed while frozen
var _stop_t := 0.0

# --- additive flashes -----------------------------------------------------
var bursts: Array = []          # {pos, r, t, life, col}
var sparks: Array = []          # {pos, vel, t, life, col, len}

func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = 1337

func reset() -> void:
	_lead = Vector2.ZERO; _stop_t = 0.0; bursts.clear(); sparks.clear()

## Freeze the action briefly (seconds of real time). Longer requests win; they never stack.
func hitstop(seconds: float) -> void:
	if enabled: _stop_t = maxf(_stop_t, seconds)

## Real frame time in, simulation time out.
func scale_dt(dt: float) -> float:
	if _stop_t <= 0.0: return dt
	# Only slow the part of the frame covered by the remaining pause.
	var held := minf(_stop_t, dt)
	_stop_t -= held
	return dt - held * (1.0 - STOP_SCALE)

## Camera target and offset for this frame. `shake` is the arena's px amplitude.
## `follow` is false while a scripted shot (bank room) owns the camera position.
func camera(cam: Camera2D, follow: bool, player: Vector2, aim: float, velocity: Vector2, recoil: float, shake: float, dt: float, lean := 1.0) -> void:
	_clock += dt
	if not enabled:
		if follow: cam.position = player
		cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		return
	var want := (Vector2.from_angle(aim) * LEAD_AIM + velocity * LEAD_MOVE).limit_length(LEAD_MAX) * lean
	recoil *= lean
	_lead = _lead.lerp(want, 1.0 - exp(-FOLLOW_RATE * dt))
	# Whole world pixels: the snapped sprites keep their exact place against the floor while the view glides.
	if follow: cam.position = (player + _lead).round()
	# Smooth noise instead of a fresh random jump every frame: reads as an impact, not a glitch.
	var t := _clock * 38.0
	var wobble := Vector2(_noise.get_noise_2d(t, 0.0), _noise.get_noise_2d(0.0, t + 91.0))
	var amount := shake * 1.15
	cam.offset = wobble * amount - Vector2.from_angle(aim) * recoil * KICK
	cam.rotation = 0.0   # no roll: view rotation caused motion sickness

# --- flashes --------------------------------------------------------------
func burst(pos: Vector2, radius: float, col: Color, life := 0.22, core := true) -> void:
	if not enabled: return
	if bursts.size() > 40: bursts.pop_front()
	bursts.append({"pos": pos, "r": radius, "t": life, "life": life, "col": col, "core": core})

## A fan of short bright streaks leaving `pos` along `dir` (zero for all around).
func spray(pos: Vector2, dir: Vector2, col: Color, n := 5, speed := 260.0) -> void:
	if not enabled: return
	var base := dir.angle() if dir.length_squared() > 0.0001 else 0.0
	var spread := 0.75 if dir.length_squared() > 0.0001 else PI
	for i in n:
		var a := base + randf_range(-spread, spread)
		var life := randf_range(0.1, 0.2)
		sparks.append({"pos": pos, "vel": Vector2.from_angle(a) * speed * randf_range(0.5, 1.15), "t": life, "life": life, "col": col, "len": randf_range(5.0, 10.0)})
	if sparks.size() > 220: sparks = sparks.slice(sparks.size() - 220)

func update(dt: float) -> void:
	for b in bursts: b.t -= dt
	bursts = bursts.filter(func(b): return b.t > 0.0)
	for s in sparks:
		s.t -= dt; s.pos += s.vel * dt; s.vel *= pow(0.02, dt)
	sparks = sparks.filter(func(s): return s.t > 0.0)

## Drawn on the additive FX layer.
func draw(g: CanvasItem) -> void:
	for b in bursts:
		var k: float = 1.0 - b.t / b.life                 # 0 → 1
		var ease_out := 1.0 - pow(1.0 - k, 3.0)
		var fade := 1.0 - k
		var r: float = b.r * (0.35 + 0.9 * ease_out)
		if b.core:
			g.draw_circle(b.pos, r * 0.55 * fade, Color(1, 1, 1, 0.55 * fade * fade))
			var extent := Vector2.ONE * r * 1.85
			g.draw_texture_rect(LightPool.light_tex(), Rect2(b.pos - extent, extent * 2), false, Color(b.col, 0.56 * fade * fade))
		g.draw_arc(b.pos, r, 0, TAU, 28, Color(b.col, (0.48 if b.core else 0.85) * fade), maxf(1.0, 4.0 * fade))
	for s in sparks:
		var fade: float = s.t / s.life
		var d: Vector2 = s.vel.normalized() * s.len * (0.4 + fade)
		g.draw_line(s.pos - d, s.pos, Color(s.col, fade), 2.0)
		g.draw_line(s.pos - d * 0.4, s.pos, Color(1, 1, 1, fade), 1.0)
