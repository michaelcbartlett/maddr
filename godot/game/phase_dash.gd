extends RefCounted
## B / Shift: a short phase dash along the left stick (or the aim when the stick is idle).
## He is untouchable while phased, passes through enemies and bullets, and stops at walls.
## Keep the button held while moving to carry the dash into a sprint. Firing drops out of the sprint.

const DISTANCE := 170.0
const DURATION := 0.2
const SAFE_AFTER := 0.06       # grace after he reappears
const COOLDOWN := 0.75         # from the start of one dash to the next
const SPRINT := 1.45
const BUFFER := 0.12           # a press this early still counts
const GHOST_EVERY := 0.03
const GHOST_LIFE := 0.28
const Status=preload("res://game/mobility_status.gd")
const EnergyStroke=preload("res://fx/energy_stroke.gd")
const TRAIL_LIFE:=1.5
const TRAIL_RADIUS:=14.0
var trails: Array=[]
var _trail: Dictionary={}
var _coating: Dictionary={}

var t := 0.0                   # time left in the dash
var safe_t := 0.0
var cd := 0.0
var buffer_t := 0.0
var dir := Vector2.RIGHT
var sprinting := false
var ghosts: Array = []
var _ghost_t := 0.0
var _carry := false            # held since the dash began
var distance := DISTANCE       # snapshot at dash start; duration and safety stay fixed

func reset() -> void:
	t = 0.0; safe_t = 0.0; cd = 0.0; buffer_t = 0.0; sprinting = false; _carry = false; ghosts.clear()
	trails.clear();_trail={};_coating={}

func active() -> bool: return t > 0.0
func safe() -> bool: return t > 0.0 or safe_t > 0.0
func progress() -> float: return clampf(1.0 - t / DURATION, 0.0, 1.0)

func press() -> void: buffer_t = BUFFER

## Runs before normal movement. Returns true while the dash owns his position.
func update(a, dt: float, move: Vector2, aim: float, held: bool, firing: bool) -> bool:
	_update_trails(a,dt)
	cd = maxf(0.0, cd - dt); safe_t = maxf(0.0, safe_t - dt); buffer_t = maxf(0.0, buffer_t - dt)
	for ghost in ghosts: ghost.t -= dt
	ghosts = ghosts.filter(func(g): return g.t > 0.0)
	if not held: _carry = false
	if buffer_t > 0.0 and cd <= 0.001 and t <= 0.0 and a.boss_move.is_empty(): _start(a, move, aim)
	if t <= 0.0:
		sprinting = held and _carry and move != Vector2.ZERO and not firing and not a.P.primary_swinging
		return false
	sprinting = false
	var step_dt := minf(dt, t)
	# Ease out: integrate to the purchased distance without extending invulnerability.
	var u0 := progress(); t -= step_dt; var u1 := progress()
	var travel := (_ease(u1) - _ease(u0)) * distance
	var from := Vector2(a.P.x, a.P.y); var to := from + dir * travel
	var contact: Dictionary = a._projectile_wall_hit(from, to, a.P.r)
	if not contact.is_empty(): to = from.lerp(to, maxf(0.0, contact.fraction - 0.01))
	a.P.x = to.x; a.P.y = to.y; a.P.idle_t = 0.0
	if not _coating.is_empty() and from.distance_squared_to(to)>0.001:
		if _trail.is_empty():
			_trail={"a":from,"b":to,"t":TRAIL_LIFE,"effects":_coating.duplicate(),"hit":{}};trails.append(_trail)
		else:_trail.b=to;_trail.t=TRAIL_LIFE
		_touch_trail(a,_trail)
	_ghost_t -= step_dt
	if _ghost_t <= 0.0: _ghost_t = GHOST_EVERY; _add_ghost(a)
	if t <= 0.0001:
		t = 0.0; safe_t = SAFE_AFTER; _burst(a)
	return true

static func _ease(u: float) -> float: return 1.0 - (1.0 - u) * (1.0 - u)

func _start(a, move: Vector2, aim: float) -> void:
	_coating=Status.coating(a.get_node("/root/Run").S,"dash");_trail={}
	dir = move.normalized() if move != Vector2.ZERO else Vector2.from_angle(aim)
	distance = float(a.get_node("/root/Run").D.get("dashDistance",DISTANCE))
	t = DURATION; cd = float(a.get_node("/root/Run").D.get("dashCooldown",COOLDOWN)); buffer_t = 0.0; _ghost_t = 0.0; _carry = true
	a.grapple.reset()
	_burst(a); a.snd("blink"); a.get_node("/root/Controls").rumble(0.25, 0.15, 70)

func _burst(a) -> void:
	a.poof(a.P.x, a.P.y - 14.0, color(a), 9, 130, 2.5)

static func color(a) -> Color:
	return a.villain.rig.AMMO_COL.get(a.villain.rig.ammo, Color("#9d7bff"))

func _add_ghost(a) -> void:
	var body: Sprite2D = a.villain.rig.body
	if body.texture == null: return
	ghosts.append({"tex": body.texture.diffuse_texture if body.texture is CanvasTexture else body.texture,
		"xf": body.global_transform, "offset": body.get_rect().position, "t": GHOST_LIFE})

## Additive afterimages, drawn on the arena's effects layer.
func _update_trails(a,dt: float) -> void:
	for trail in trails:trail.t-=dt
	trails=trails.filter(func(trail):return trail.t>0.0)
	for trail in trails:_touch_trail(a,trail)

func _touch_trail(a,trail: Dictionary) -> void:
	for e in a.enemies:
		if e.dead or e.ally or e.civ or e.arrival_t>0.0 or trail.hit.has(e):continue
		var pair:=Geometry2D.get_closest_points_between_segments(trail.a,trail.b,Vector2(e.px,e.py),Vector2(e.x,e.y))
		if pair[0].distance_to(pair[1])>TRAIL_RADIUS+e.r:continue
		if not a.nav.clear_segment(pair[0],pair[1],0.0):continue
		trail.hit[e]=true;Status.apply(a,e,trail.effects)

func draw(g: Node2D, a) -> void:
	for trail in trails:
		var c:=Status.color(trail.effects,a.time);var alpha:=minf(1.0,float(trail.t)/0.3)
		# Nested capsules fade across the width and around both ends. A wide
		# draw_line leaves a hard rectangular strip on the additive layer.
		for layer in range(12,0,-1):
			var radius:=TRAIL_RADIUS*float(layer)/12.0
			EnergyStroke.capsule(g,trail.a,trail.b,radius,Color(c,alpha*(0.003+0.055*pow(1.0-float(layer)/12.0,2.0))))
		for i in range(0,int(Vector2(trail.a).distance_to(trail.b)),16):
			var point: Vector2=trail.a+Vector2(trail.a).direction_to(trail.b)*i
			g.draw_circle(point+Vector2(0,sin(a.time*7.0+i)*3.0),2.0,Color(c,0.6*alpha))
	var tint := color(a)
	for ghost in ghosts:
		g.draw_set_transform_matrix(g.global_transform.affine_inverse() * ghost.xf)
		g.draw_texture(ghost.tex, ghost.offset, Color(tint, 0.5 * ghost.t / GHOST_LIFE))
	g.draw_set_transform(Vector2.ZERO)
