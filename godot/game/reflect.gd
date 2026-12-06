extends RefCounted
## Turning hostile shots around. Used by the push parry (shove.gd, item Deflector Palm) and Mirror ammo
## (arena._update_projs). A reflected shot stays in `arena.ebul` with `reflected = true`: it no longer
## touches the Doctor, flies at the nearest foe, and hits the first live enemy it meets.
## Tunables: rules.json "reflect" -> "parry" / "mirror".

const ShotGeometry = preload("res://game/shot_geometry.gd")
const MIN_SPEED := 260.0

static func settings(kind: String) -> Dictionary:
	return rules().get("reflect", {}).get(kind, {})

## Run's rules, looked up at call time so headless test scripts can preload this file before autoloads exist.
static func rules() -> Dictionary:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Run").RULES

## Seeking missiles keep their own counterplay (shoot them down); already-reflected shots stay ours.
static func can_reflect(b: Dictionary) -> bool:
	return float(b.get("t", 0.0)) > 0.0 and not b.get("reflected", false) and not b.get("seeker", false)

## Sends `b` toward the nearest visible foe within the seek range, or along `fallback` when none is close.
static func reflect(a, b: Dictionary, fallback: Vector2, cfg: Dictionary) -> void:
	var at := Vector2(b.x, b.y)
	var incoming := Vector2(b.vx, b.vy)
	var speed := maxf(MIN_SPEED, incoming.length() * float(cfg.get("speed_mult", 1.0)))
	var direction := fallback.normalized() if fallback.length() > 0.001 else (-incoming.normalized() if incoming.length() > 0.001 else Vector2.RIGHT)
	var target = nearest_target(a, at, direction, float(cfg.get("seek_range", 0.0)))
	if target != null: direction = (a.body_middle(target) - at).normalized()
	b.vx = direction.x * speed; b.vy = direction.y * speed
	b.dmg = float(b.dmg) * float(cfg.get("damage_mult", 1.0))
	b.t = maxf(float(b.t), float(cfg.get("life", 1.5)))
	b.reflected = true; b.time_lock = 0.0
	b.col = Color(String(cfg.get("color", "#9ff6ff")))
	a.blaster_fx.impact(at, direction, b.col)

## Closest live hostile in the forward half-plane of `direction` with a clear line from `at`.
static func nearest_target(a, at: Vector2, direction: Vector2, seek: float):
	if seek <= 0.0: return null
	var best = null; var best_d := seek
	for e in a.enemies:
		if not e.targetable() or e.civ or e.arrival_t > 0.0: continue
		var to: Vector2 = a.body_middle(e) - at
		var d: float = to.length()
		if d > best_d or to.dot(direction) < 0.0: continue
		if not a.nav.clear_segment(at, Vector2(e.x, e.y), 0.0): continue
		best = e; best_d = d
	return best

## Moves a reflected shot one step: walls stop it, the first enemy along the path takes the hit.
static func travel(a, b: Dictionary, dt: float) -> void:
	var start := Vector2(b.x, b.y)
	var finish := start + Vector2(b.vx, b.vy) * dt
	b.t -= dt
	var wall: Dictionary = a._projectile_wall_hit(start, finish, minf(float(b.r), 4.0))
	if not wall.is_empty(): finish = start.lerp(finish, wall.fraction)
	var victim = null; var first := INF
	for e in a.enemies:
		if not e.targetable() or e.arrival_t > 0.0: continue
		var fraction := ShotGeometry.body_fraction(start, finish, EnemyView.hurt_shape(e), float(b.r))
		if fraction >= 0.0 and fraction < first: first = fraction; victim = e
	var direction := (finish - start).normalized()
	if victim != null:
		var point := start.lerp(finish, first)
		b.x = point.x; b.y = point.y; b.t = 0.0
		if b.has("blast"): a.explode(point.x, point.y, float(b.dmg), float(b.blast), Color("#ffbd68"), null, a.UNBOUND_SHOT, "", &"metal")
		else:
			a.hit(victim, float(b.dmg), {"col": b.col, "kx": direction.x * 0.4, "ky": direction.y * 0.4, "element": "lightning" if b.get("zap", false) else "physical"})
			a.blaster_fx.impact(point, -direction, b.col)
		return
	b.x = finish.x; b.y = finish.y
	if not wall.is_empty():
		b.t = 0.0
		if b.has("blast"): a.explode(finish.x, finish.y, float(b.dmg), float(b.blast), Color("#ffbd68"), null, a.UNBOUND_SHOT, "", &"metal")
		else: a.blaster_fx.impact(finish, wall.normal, b.col)
