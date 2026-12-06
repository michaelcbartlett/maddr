extends RefCounted
## LT / right mouse: the natural off hand shoves even with a third arm equipped.
## Base shove displaces; Palm Driver adds contact damage. Solid-object impacts also hurt.

const RANGE := 118.0           # reach from his centre, plus the enemy's radius
const HALF_ANGLE := 0.87       # about 50 degrees either side of the aim
const POINT_BLANK := 30.0      # bodies overlapping him count unless they are behind
const DISTANCE := 175.0        # push at point blank
const FAR_SHARE := 0.55        # share of it at full reach
const HEAVY_SHARE := 0.35
const TRAVEL := 0.26           # seconds an enemy slides
const COOLDOWN := 1.0
const SWING := 0.34            # arm animation
const CONTACT := 0.10          # the palm lands this long after the press
const BUFFER := 0.12
const SLAM_STUN := 0.9
const Status=preload("res://game/mobility_status.gd")
const BUMP_STUN := 0.5
const Reflect=preload("res://game/reflect.gd")

var cd := 0.0
var t := 0.0                   # time left in the arm animation
var aim := 0.0
var buffer_t := 0.0
var _landed := true
var sliding: Array = []        # {e, dir, left, total, hit}
var waves: Array = []
## Deflector Palm (stat shoveParry): for a short window after the palm lands, hostile shots in the
## push's area are turned back at the police. Tunables: rules.json "reflect" -> "parry".
var parry_t := 0.0
var parry_reach := 0.0
var parry_arc := 0.0
var parried := 0          # shots turned by the current push

func reset() -> void:
	cd = 0.0; t = 0.0; buffer_t = 0.0; _landed = true; sliding.clear(); waves.clear(); parry_t = 0.0; parried = 0

func active() -> bool: return t > 0.0
func progress() -> float: return clampf(1.0 - t / SWING, 0.0, 1.0)
func press() -> void: buffer_t = BUFFER
static func available(_run) -> bool: return true

static func half_arc(stats: Dictionary) -> float:
	return clampf(HALF_ANGLE*(1.0+float(stats.get("shoveAreaPct",0.0)))+deg_to_rad(float(stats.get("shoveArcAdd",0.0)))*0.5,0.0,PI)

## `pointing` is the raw right-stick (or mouse) direction; without it the current aim is used.
func update(a, dt: float, run, blocked: bool, pointing := NAN) -> void:
	aim = a.P.aim if is_nan(pointing) else pointing
	cd = maxf(0.0, cd - dt); buffer_t = maxf(0.0, buffer_t - dt)
	for w in waves: w.t -= dt
	waves = waves.filter(func(w): return w.t > 0.0)
	if buffer_t > 0.0 and cd <= 0.001 and t <= 0.0 and not blocked and available(run):
		t = SWING; cd = COOLDOWN; buffer_t = 0.0; _landed = false
		a.P.cackle_t = 0.0
	if parry_t > 0.0:
		parry_t = maxf(0.0, parry_t - dt)
		_parry(a)
	if t > 0.0:
		t = maxf(0.0, t - dt)
		if not _landed and SWING - t >= CONTACT - 0.0001: _landed = true; _strike(a)
	_slide(a, dt, run)

func _strike(a) -> void:
	# `aim` is live, so a turn during the wind-up still counts.
	var stats: Dictionary=a.get_node("/root/Run").S
	var coating:=Status.coating(stats,"shove")
	var reach:=RANGE*(1.0+float(stats.get("shoveAreaPct",0.0)))
	var arc:=half_arc(stats)
	var full_circle:=arc>=PI-0.0001
	var origin := Vector2(a.P.x, a.P.y); var forward := Vector2.from_angle(aim); var caught := 0
	for e in a.enemies:
		if not e.targetable() or e.vehicle or e.behavior in ["vex_sentry", "vex_mine"]: continue
		var to := Vector2(e.x, e.y) - origin; var gap := to.length()
		if gap > reach + e.r: continue
		if not full_circle:
			if gap > POINT_BLANK + e.r:
				if absf(forward.angle_to(to)) > arc: continue
			elif forward.dot(to) < -4.0 and absf(forward.angle_to(to)) > arc: continue
		if not a.nav.clear_segment(origin, Vector2(e.x, e.y), 0.0): continue
		var share := lerpf(1.0, FAR_SHARE, clampf(gap / reach, 0.0, 1.0)) * (HEAVY_SHARE if e.heavy else 1.0)
		if float(stats.get("shoveDamage",0.0))>0.0:a.hit(e,float(stats.shoveDamage),{"element":"physical"})
		if e.dead: caught+=1;continue
		Status.apply(a,e,coating)
		if e.dead:caught+=1;continue
		if e.boss:caught+=1;continue # coatings apply, but bosses cannot be shoved around
		# The base palm fans forward; expanded pressure arcs repel each target away from the Doctor.
		var direction: Vector2=(forward*1.6+to.normalized()).normalized()
		if arc>HALF_ANGLE+0.0001:direction=to.normalized() if gap>0.001 else forward
		_send(e, direction, DISTANCE * share*(1.0+float(stats.get("shovePushPct",0.0))), [])
		caught += 1
	waves.append({"at": origin, "aim": aim, "t": 0.22,"reach":reach,"arc":arc,"color":Status.color(coating)})
	parried = 0
	if float(stats.get("shoveParry",0.0)) > 0.0:
		parry_reach = reach; parry_arc = arc
		parry_t = float(Reflect.settings("parry").get("window", 0.2))
		_parry(a)
	if caught > 0:
		a.shake = maxf(a.shake, 3.0); a.get_node("/root/Controls").rumble(0.2, 0.45, 90)

## Turns every reflectable hostile shot inside the push's reach and arc (measured from the Doctor, along the live aim).
func _parry(a) -> void:
	var origin := Vector2(a.P.x, a.P.y); var forward := Vector2.from_angle(aim)
	var full_circle := parry_arc >= PI - 0.0001
	var cfg: Dictionary = Reflect.settings("parry")
	var before := parried
	for b in a.ebul:
		if not Reflect.can_reflect(b): continue
		var to := Vector2(b.x, b.y) - origin; var gap := to.length()
		if gap > parry_reach + float(b.r): continue
		if not full_circle and gap > POINT_BLANK and absf(forward.angle_to(to)) > parry_arc: continue
		if not a.nav.clear_segment(origin, Vector2(b.x, b.y), 0.0): continue
		Reflect.reflect(a, b, to if gap > 0.001 else forward, cfg)
		parried += 1
	if parried > before:
		a.snd("shard"); a.shake = maxf(a.shake, 3.0)
		a.get_node("/root/Controls").rumble(0.25, 0.5, 90)
		if before == 0: a.add_num(a.P.x, a.P.y - 58 * a.P.size_scale, "PARRY!", Color(String(cfg.get("color", "#9ff6ff"))), true)

func _send(e, dir: Vector2, distance: float, hit: Array) -> void:
	for s in sliding:
		if s.e == e:
			s.dir = dir; s.left = TRAVEL; s.total = distance; return
	sliding.append({"e": e, "dir": dir, "left": TRAVEL, "total": distance, "hit": hit})
	e.stun_t = maxf(e.stun_t, TRAVEL)
	if not e.heavy:
		# A shove breaks a wind-up.
		e.action_phase = ""; e.burst_left = 0; e.atk_cd = maxf(e.atk_cd, 0.45); e.shoot_cd = maxf(e.shoot_cd, 0.7)

func _slide(a, dt: float, run) -> void:
	for s in sliding.duplicate():
		if not is_instance_valid(s.e) or s.e.dead: sliding.erase(s); continue
		var e = s.e
		var step := minf(dt, s.left)
		var u0: float = 1.0 - s.left / TRAVEL; s.left -= step; var u1: float = 1.0 - s.left / TRAVEL
		# Ease out; the whole slide covers exactly `total` at any frame rate.
		var travel: float = ((1.0 - u0) * (1.0 - u0) - (1.0 - u1) * (1.0 - u1)) * s.total
		var from := Vector2(e.x, e.y); var to: Vector2 = from + s.dir * travel
		if not e.fly:
			var contact: Dictionary = a._projectile_wall_hit(from, to, e.r)
			if not contact.is_empty():
				to = from.lerp(to, maxf(0.0, contact.fraction - 0.01))
				e.x = to.x; e.y = to.y; sliding.erase(s)
				# Grazing along a wall is not a slam.
				if s.dir.dot(-contact.normal) > 0.35: _slam(a, e, run, 1.0, SLAM_STUN)
				continue
		e.x = to.x; e.y = to.y
		for o in a.enemies.duplicate():
			if o == e or not o.targetable() or o.civ or s.hit.has(o) or sliding.any(func(q): return q.e == o): continue
			if Vector2(o.x - e.x, o.y - e.y).length() > o.r + e.r: continue
			s.hit.append(o)
			# Crowd displacement is non-damaging, including either participant.
			# Only the solid-wall/prop collision above invokes _slam.
			for bumped in [e,o]:
				if not bumped.boss and not bumped.vehicle: bumped.stun_t=maxf(bumped.stun_t,BUMP_STUN)
			a.snd("thud")
			if not o.dead and not o.boss and not o.vehicle: _send(o, s.dir, s.total * 0.4 * (HEAVY_SHARE if o.heavy else 1.0), [e])
			s.total *= 0.6
			if e.dead: break
		if s.left <= 0.0 or e.dead: sliding.erase(s)

func _slam(a, e, run, scale: float, stun: float) -> void:
	if not e.boss and not e.vehicle: e.stun_t = maxf(e.stun_t, stun)
	a.poof(e.x, e.y, Color("#e8d8b0"), int(10 * scale) + 3, 110, 2.5)
	a.shake = maxf(a.shake, 4.0 * scale); a.snd("thud")
	a.hit(e, (6.0 + run.D.dmg * 0.8) * scale, {"col": Color("#ffd890")})

## Thin ripples of air leaving the palm. The palm's place is read once, when its first ripple is drawn.
func draw(g: Node2D, a) -> void:
	for w in waves:
		var full_circle: bool=float(w.get("arc",HALF_ANGLE))>=PI-0.0001
		if not w.has("palm"): w.palm = Vector2(w.at) if full_circle else a.villain.rig.palm_global(); w.aim = aim
		var k: float = 1.0 - w.t / 0.22
		var reach: float = float(w.get("reach",RANGE)) if full_circle else maxf(40.0, float(w.get("reach",RANGE)) - Vector2(w.at).distance_to(w.palm) + 12.0)
		for ring in 3:
			var radius := lerpf(3.0, reach, clampf(k * 1.15 - ring * 0.13, 0.0, 1.0))
			g.draw_arc(w.palm, radius, w.aim - float(w.get("arc",HALF_ANGLE)), w.aim + float(w.get("arc",HALF_ANGLE)), 64 if full_circle else 18, Color(w.get("color",Color("#c2e6ff")), 0.55 * (1.0 - k) * (1.0 - ring * 0.28)), 1.5 - ring * 0.35, true)
