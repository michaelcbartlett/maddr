extends Node2D
## Blood and gore: directional spray, gibs, growing pools, floor stains and bloody footprints.
## This node draws floor marks under pickups and actors; `air` draws flying drops and gibs over the actors.
## Stains are baked in small batches so only the newest batch is rebuilt. Has its own RNG: never touches gameplay rolls.
const MAX_DROPS := 480
const MAX_GIBS := 100
const MAX_POOLS := 45
const MAX_DISMEMBERMENTS := 18
const HEAD_POP_CHANCE := 0.30
const RAZOR_SEVER_CHANCE := 0.60
const COLLAPSE_TIME := 0.95
const BATCH := 48
const MAX_BATCHES := 20
const PX := 2.0
const GRAVITY := 620.0
const FLESH := [Color("#8f0d12"), Color("#b3151a"), Color("#6b070c"), Color("#d0252a")]
const OIL := [Color("#15171a"), Color("#26292e"), Color("#0c0d0f"), Color("#3b4048")]
const MEAT := [Color("#a51a20"), Color("#7a0e14"), Color("#5a090e"), Color("#b8937f")]
const METAL := [Color("#596069"), Color("#343a42"), Color("#8b949e"), Color("#22262b")]
const MACHINES := ["drone", "robodog", "vex_sentry", "vex_mine"]
const GIB_OVERKILL := 0.25
const STEP := 24.0
const POOL_ASPECT := 0.55
var arena
var air: Node2D
var drops: Array = []
var gibs: Array = []
var pools: Array = []
var dismemberments: Array = []
var batches: Array = []
var coat_blood := 0.0
var rng := RandomNumberGenerator.new()
var _pool_layer: Node2D
var _steps := 0
var _last_step := Vector2.INF
var _foot := 1.0

class StainBatch extends Node2D:
	var marks: Array = []      # [Rect2, Color]
	var count := 0
	func _draw() -> void:
		for m in marks: draw_rect(m[0], m[1])

func setup(owner_arena) -> void:
	arena = owner_arena; rng.randomize()
	_pool_layer = Node2D.new(); _pool_layer.draw.connect(_draw_pools); add_child(_pool_layer)
	air = Node2D.new(); air.draw.connect(_draw_air)

func reset() -> void:
	drops.clear(); gibs.clear(); pools.clear(); dismemberments.clear()
	coat_blood = 0.0
	for b in batches: b.queue_free()
	batches.clear(); _steps = 0; _last_step = Vector2.INF
	_pool_layer.queue_redraw(); air.queue_redraw()

static func is_machine(e) -> bool: return e.vehicle or e.type in MACHINES
static func floor_y(e) -> float: return e.y + e.r

## A wound. `o` is the hit options from Arena.hit; its knockback gives the spray direction.
func wound(e, amount: float, o: Dictionary, crit: bool) -> void:
	if e.type == "k9" or e.frozen_t > 0.0 or e.max_hp <= 0.0: return
	if o.get("element") == "lightning": return
	var silent: bool = o.get("silent", false)
	if silent and rng.randf() > 0.35: return
	var n := 2 if silent else clampi(4 + int(17.0 * amount / e.max_hp), 4, 20)
	if crit: n += 9
	var colors: Array = OIL if is_machine(e) else FLESH
	var at := Vector2(e.x, floor_y(e))
	spray(at, e.r * 1.5, _away(e, o), n, 230.0, colors)
	if e.hp < e.max_hp * 0.5: stain(at + _scatter(e.r), 4, colors)

## Death. Returns true when the body is torn apart and should leave no corpse.
func death(e, o: Dictionary) -> bool:
	var microwave: bool = o.get("microwave_burst", false)
	if not microwave and (e.type == "k9" or e.disint or e.frozen_t > 0.0): return false
	if o.get("element") == "lightning": return false
	var machine := is_machine(e)
	var colors: Array = OIL if machine else FLESH
	var at := Vector2(e.x, floor_y(e))
	var dir := _away(e, o)
	var size: float = clampf(e.r / 12.0, 0.7, 2.2)
	if not machine and not e.boss and not e.fly and e.type != "k9" and not e.disint and e.frozen_t <= 0.0:
		if microwave and rng.randf() < HEAD_POP_CHANCE and _dismember(e, at, dir, true): return true
		if o.get("razor", false) and rng.randf() < RAZOR_SEVER_CHANCE and _dismember(e, at, dir, false): return true
	var explosive: bool = o.get("gib", false)
	var torn: bool = microwave or e.hp < -e.max_hp * GIB_OVERKILL or (e.boss and not machine) or e.vehicle
	spray(at, e.r * 1.7, dir, int(25 * size), 300.0, colors)
	spray(at, e.r * 1.3, Vector2.ZERO, int(10 * size), 175.0, colors)
	for i in int(10 * size): stain(at + _scatter(e.r * 2.3), rng.randi_range(2, 6), colors)
	if not machine: pool(at, e.r * rng.randf_range(2.7, 3.6) * (1.2 if torn else 1.0))
	if torn:
		spray(at, e.r * 1.6, Vector2.ZERO, int((46 if explosive else 33) * size), 360.0, colors)
		burst(at, e.r, dir, int((17 if explosive else 12) * size), METAL if machine else MEAT, colors)
	return microwave or (explosive and torn and not machine and not e.boss)

func _dismember(e, floor_at: Vector2, dir: Vector2, head_pop: bool) -> bool:
	var pose := EnemyView.death_snapshot(e)
	var bounds: Rect2 = pose.dest
	var spot: Vector2 = pose.head if head_pop else pose.near_hand
	var cut: Rect2
	if head_pop:
		var neck := lerpf(spot.y, pose.chest.y, 0.57)
		cut = Rect2(bounds.position, Vector2(bounds.size.x, neck - bounds.position.y))
	else:
		var chest: Vector2 = pose.chest
		var hand: Vector2 = pose.far_hand
		if absf(hand.x - chest.x) > absf(spot.x - chest.x): spot = hand
		if absf(spot.x - chest.x) < 12.0: return false
		var elbow := lerpf(chest.x, spot.x, 0.58)
		var left := minf(elbow, spot.x - 8.0) if spot.x < chest.x else elbow
		var right := maxf(elbow, spot.x + 8.0) if spot.x > chest.x else elbow
		cut = Rect2(Vector2(left, spot.y - 11.0), Vector2(right - left, 24.0))
	cut = cut.intersection(bounds)
	if not cut.has_area(): return false
	var pieces := [
		Rect2(bounds.position, Vector2(bounds.size.x, cut.position.y - bounds.position.y)),
		Rect2(bounds.position.x, cut.end.y, bounds.size.x, bounds.end.y - cut.end.y),
		Rect2(bounds.position.x, cut.position.y, cut.position.x - bounds.position.x, cut.size.y),
		Rect2(cut.end.x, cut.position.y, bounds.end.x - cut.end.x, cut.size.y),
	]
	var center: Vector2 = pose.foot - Vector2(0, pose.lift) + spot * pose.scale
	var ground := Vector2(center.x, floor_at.y)
	var height := maxf(4.0, floor_at.y - center.y)
	pool(floor_at, e.r * (3.3 if head_pop else 2.8))
	spray(ground, height, dir, 50 if head_pop else 27, 265.0 if head_pop else 190.0, FLESH)
	burst(ground, e.r, dir, 12 if head_pop else 4, MEAT, FLESH, height)
	var fall_side := signf(dir.x) if absf(dir.x) > 0.15 else float(e.face)
	dismemberments.append({"pose": pose, "body": pieces, "cut": cut, "center": center, "side": fall_side, "head": head_pop, "age": 0.0})
	if dismemberments.size() > MAX_DISMEMBERMENTS: dismemberments.pop_front()
	return true

func _away(e, o: Dictionary) -> Vector2:
	var dir := Vector2(float(o.get("kx", 0.0)), float(o.get("ky", 0.0)))
	if dir.length_squared() < 0.0001: dir = Vector2(e.x - arena.P.x, e.y - arena.P.y)
	return dir.normalized()

## dir ZERO sprays all round.
func spray(at: Vector2, height: float, dir: Vector2, n: int, speed: float, colors: Array, can_stain_coat := true) -> void:
	for i in n:
		var a := rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randfn(0.0, 0.42)
		var v := Vector2.from_angle(a) * speed * rng.randf_range(0.25, 1.0)
		drops.append({"p": at, "v": Vector2(v.x, v.y * 0.75), "z": height * rng.randf_range(0.6, 1.2),
			"vz": rng.randf_range(20.0, 190.0), "s": rng.randi_range(1, 3), "c": colors, "col": colors[rng.randi() % colors.size()],
			"coating": can_stain_coat and colors == FLESH})
	if drops.size() > MAX_DROPS: drops = drops.slice(drops.size() - MAX_DROPS)

func burst(at: Vector2, r: float, dir: Vector2, n: int, chunks: Array, colors: Array, height := -1.0) -> void:
	for i in n:
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 250.0) + dir * 80.0
		var z := r * rng.randf_range(0.5, 1.6) if height < 0.0 else height
		gibs.append({"p": at + _scatter(r * 0.5), "v": Vector2(v.x, v.y * 0.75), "z": z, "vz": rng.randf_range(110.0, 270.0),
			"w": rng.randi_range(2, 6), "h": rng.randi_range(2, 4), "col": chunks[rng.randi() % chunks.size()], "c": colors,
			"t": 12.0, "trail": 0.0, "rest": false, "coating": colors == FLESH})
	if gibs.size() > MAX_GIBS: gibs = gibs.slice(gibs.size() - MAX_GIBS)

func pool(at: Vector2, radius: float) -> void:
	pools.append({"p": at, "r": radius, "g": 0.1, "seed": rng.randf() * TAU})
	if pools.size() > MAX_POOLS: pools.pop_front()

func in_blood_pool(at: Vector2) -> bool:
	for p in pools:
		var offset: Vector2 = at - p.p
		offset.y /= POOL_ASPECT
		if offset.length_squared() < p.r * p.r * p.g: return true
	return false

func stain(at: Vector2, cells: int, colors: Array) -> void:
	if arena.in_wall(at.x, at.y): return
	var col: Color = colors[rng.randi() % colors.size()]; col.a = 0.72
	var marks: Array = []
	for i in cells:
		var size := Vector2(rng.randi_range(1, 3), rng.randi_range(1, 2)) * PX
		marks.append([Rect2(_snap(at + _scatter(cells * 1.4) if i > 0 else at), size), col])
	_bake(marks)

func _bake(marks: Array) -> void:
	if batches.is_empty() or batches.back().count >= BATCH:
		var fresh := StainBatch.new(); add_child(fresh); batches.append(fresh)
		if batches.size() > MAX_BATCHES: batches.pop_front().queue_free()
	var batch: StainBatch = batches.back()
	batch.marks.append_array(marks); batch.count += 1; batch.queue_redraw()

func player_hurt(damage: float, fatal: bool) -> void:
	var at: Vector2 = arena.villain.ground_global()
	spray(at, 34.0, Vector2.ZERO, 76 if fatal else clampi(7 + int(damage), 8, 28), 275.0 if fatal else 165.0, FLESH, false)
	if fatal: pool(at, 37.0); burst(at, 14.0, Vector2.ZERO, 8, MEAT, FLESH)

## A swept test against the coat volume keeps fast droplets from skipping over it.
func _coat_contact(from: Vector3, to: Vector3, center: Vector3, radii: Vector3, amount: float) -> bool:
	var closest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, (from - center) / radii, (to - center) / radii)
	if closest.length_squared() > 1.0: return false
	coat_blood = minf(1.0, coat_blood + amount)
	return true

func update(dt: float) -> void:
	var scale: float = arena.P.size_scale
	var ground: Vector2 = arena.villain.ground_global()
	var feet: Vector2 = arena.villain.feet_global()
	var center := Vector3(arena.P.x, arena.P.y, 33.0 * scale + ground.y - feet.y)
	var radii := Vector3(15.0, 12.0, 21.0) * scale
	var collect: bool = coat_blood < 1.0 and arena.P.disguise_t <= 0.0
	var live: Array = []
	for d in drops:
		var from := Vector3(d.p.x, d.p.y, d.z)
		d.p += d.v * dt; d.vz -= GRAVITY * dt; d.z += d.vz * dt
		if collect and d.coating and coat_blood < 1.0 and _coat_contact(from, Vector3(d.p.x, d.p.y, d.z), center, radii, d.s * 0.035):
			continue
		if d.z <= 0.0: stain(d.p, d.s, d.c)
		elif not arena.in_wall(d.p.x, d.p.y): live.append(d)
	drops = live
	for g in gibs:
		g.t -= dt
		if g.rest: continue
		var from := Vector3(g.p.x, g.p.y, g.z)
		var next: Vector2 = g.p + g.v * dt
		if arena.in_wall(next.x, next.y): g.v *= -0.35
		else: g.p = next
		g.vz -= GRAVITY * dt; g.z += g.vz * dt; g.trail += dt
		if collect and g.coating and coat_blood < 1.0 and _coat_contact(from, Vector3(g.p.x, g.p.y, g.z), center, radii, 0.13):
			g.coating = false
		if g.trail > 0.07: g.trail = 0.0; stain(g.p, 1, g.c)
		if g.z <= 0.0:
			g.z = 0.0; stain(g.p, 3, g.c); g.v *= 0.45
			if g.vz > -90.0: g.rest = true
			else: g.vz *= -0.38
	gibs = gibs.filter(func(g): return g.t > 0.0)
	if not dismemberments.is_empty():
		for effect in dismemberments: effect.age += dt
		dismemberments = dismemberments.filter(func(effect): return effect.age < COLLAPSE_TIME)
	var growing := false
	for p in pools:
		if p.g < 1.0: p.g = minf(1.0, p.g + dt * 0.55); growing = true
	if growing: _pool_layer.queue_redraw()
	_footprints()
	air.queue_redraw()

func _footprints() -> void:
	var at: Vector2 = arena.villain.ground_global()
	if in_blood_pool(at): _steps = 14
	if _steps <= 0: return
	if _last_step == Vector2.INF: _last_step = at
	var moved := at - _last_step
	if moved.length() < STEP: return
	if moved.length() < STEP * 3.0:   # not after a dash or teleport
		_foot = -_foot
		var print_at: Vector2 = at + moved.normalized().orthogonal() * 4.0 * _foot
		var col: Color = FLESH[2]; col.a = 0.65 * _steps / 14.0
		_bake([[Rect2(_snap(print_at - Vector2(3, 2)), Vector2(6, 4)), col]])
		_steps -= 1
	_last_step = at

func _scatter(r: float) -> Vector2:
	var v := Vector2.from_angle(rng.randf() * TAU) * r * sqrt(rng.randf())
	return Vector2(v.x, v.y * 0.6)

func _snap(v: Vector2) -> Vector2: return (v / PX).round() * PX

## Rows of snapped pixels: ragged edge, darker rim, wet highlight.
func _draw_pools() -> void:
	for p in pools:
		var r: float = p.r * sqrt(p.g)
		var ry := r * POOL_ASPECT
		var y := -ry
		while y <= ry:
			var half := sqrt(maxf(0.0, 1.0 - (y / ry) * (y / ry))) * r + sin(y * 1.3 + p.seed) * 3.0
			if half > PX:
				_pool_layer.draw_rect(Rect2(_snap(p.p + Vector2(-half, y)), Vector2(roundf(half) * 2.0, PX)), Color(0.28, 0.015, 0.025, 0.85))
				if half > 7.0: _pool_layer.draw_rect(Rect2(_snap(p.p + Vector2(-half + 4.0, y)), Vector2(roundf(half) * 2.0 - 8.0, PX)), Color(0.46, 0.03, 0.045, 0.8))
			y += PX
		if r > 9.0: _pool_layer.draw_rect(Rect2(_snap(p.p + Vector2(-r * 0.4, -ry * 0.4)), Vector2(roundf(r * 0.35), PX)), Color(0.9, 0.35, 0.35, 0.5))

func _draw_air() -> void:
	for effect in dismemberments: _draw_dismemberment(effect)
	for d in drops: air.draw_rect(Rect2(_snap(d.p - Vector2(0, d.z)), Vector2.ONE * PX * (2.0 if d.s == 3 else 1.0)), d.col)
	for g in gibs:
		var al: float = minf(1.0, g.t)
		var at := _snap(g.p - Vector2(0, g.z))
		var size := Vector2(g.w, g.h) * PX
		if g.z > 1.0: air.draw_rect(Rect2(_snap(g.p), Vector2(size.x, PX)), Color(0, 0, 0, 0.3))
		var col: Color = g.col; col.a = al
		air.draw_rect(Rect2(at + Vector2(-PX, PX), size), Color(0.14, 0.01, 0.02, al))
		air.draw_rect(Rect2(at, size), col)
		air.draw_rect(Rect2(at + Vector2(PX, -PX), Vector2(size.x - PX, PX)), col.lightened(0.18))

func _draw_dismemberment(effect: Dictionary) -> void:
	var age: float = effect.age
	var pose: Dictionary = effect.pose
	var fall := smoothstep(0.045, 0.44, age)
	var alpha := 1.0 - smoothstep(0.62, COLLAPSE_TIME, age)
	var origin: Vector2 = pose.foot + Vector2(effect.side * fall * 15.0, -pose.lift * (1.0 - fall))
	air.draw_set_transform(origin, effect.side * 0.28 * fall, Vector2(1.0 + fall * 0.23, 1.0 - fall * 0.79) * pose.scale)
	for region in effect.body: EnemyView.draw_death_fragment(air, pose, region, alpha)
	air.draw_set_transform(Vector2.ZERO)
	if not effect.head:
		var cut: Rect2 = effect.cut
		var from: Vector2 = pose.foot - Vector2(0, pose.lift) + cut.get_center() * pose.scale
		var landing: float = pose.foot.y - from.y - cut.size.y * pose.scale * 0.5
		var away := Vector2(effect.side * 118.0 * minf(age, 0.48), minf(landing, -150.0 * age + 430.0 * age * age))
		air.draw_set_transform(from + away, effect.side * minf(age, 0.48) * 9.0, Vector2.ONE * pose.scale)
		EnemyView.draw_death_fragment(air, pose, cut, alpha, -cut.get_center())
		air.draw_set_transform(Vector2.ZERO)
	if age < 0.16:
		var heat := 1.0 - age / 0.16
		var spark := Color("#ff9a62") if effect.head else Color("#fdf0bc")
		air.draw_circle(effect.center, 3.0 + heat * 9.0, Color(spark, heat * 0.72))
		air.draw_arc(effect.center, 21.0 - heat * 11.0, 0.0, TAU, 14, Color(spark, heat * 0.52), 1.8, true)
