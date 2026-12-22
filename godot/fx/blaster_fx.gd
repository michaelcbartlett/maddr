extends RefCounted
## Bounded, time-driven blaster sparks, hot impacts and small local lights.
## Runs in the simulation, so drawing a frame never emits extra particles.
const MAX_PARTICLES = 220
const MAX_IMPACTS = 24
const MAX_MUZZLES = 12
const HOT_CORE := Color("#fff4df")
const DRONE_SPARKS := [Color("#ffad53"), Color("#ffe29b"), Color("#85dfff")]
const SPARK_GRAVITY := 720.0
const SPARK_AIR_DRAG := 2.5
const SPARK_GROUND_DRAG := 18.0
const SPARK_EMBER_TIME := 0.1
var particles: Array = []
var impacts: Array = []
var muzzles: Array = []
var _spark_rng := RandomNumberGenerator.new()

func clear() -> void:
	particles.clear()
	impacts.clear()
	muzzles.clear()

func muzzle(position: Vector2, direction: Vector2, color: Color, continuous: bool = false) -> void:
	var lifetime := 0.065 if continuous else 0.115
	# Split shots share one pool of light. Average their directions across the fan.
	var shared := false
	for flash in muzzles:
		if flash.time == lifetime and position.distance_squared_to(flash.position) < 400.0 and direction.dot(flash.direction) > 0.4:
			flash.sum_dir += direction
			flash.direction = flash.sum_dir.normalized()
			shared = true
			break
	if not shared:
		muzzles.append({"position":position,"direction":direction,"sum_dir":direction,"color":color,"time":lifetime,"life":lifetime,"reach":11.0 if continuous else 23.0})
	if muzzles.size()>MAX_MUZZLES: muzzles.pop_front()
	for i in (2 if continuous else 4):
		var velocity = direction.rotated(randf_range(-0.8,0.8))*randf_range(45,130)
		_emit(position,velocity,color,randf_range(0.08,0.19),randf_range(1.0,2.2))

func impact(position: Vector2, normal: Vector2, color: Color, continuous: bool = false) -> void:
	var lifetime = 0.10 if continuous else 0.16
	_flash(position, normal, color, lifetime, 8.0 if continuous else 14.0)
	for i in (3 if continuous else 7):
		_emit(position,normal.rotated(randf_range(-1.4,1.4))*randf_range(90,310),color,randf_range(0.10,0.27),randf_range(1.0,2.4))

func drone_burst(position: Vector2, floor_y: float) -> void:
	_flash(position, Vector2.ZERO, Color("#ffd2a3"), 0.18, 43.0)
	var height := maxf(0.0, floor_y - position.y)
	for i in 22:
		var direction := Vector2.from_angle((i + _spark_rng.randf()) * TAU / 22.0)
		var velocity := direction * Vector2(1.0, 0.65) * _spark_rng.randf_range(105.0, 290.0)
		var launch_speed := _spark_rng.randf_range(55.0, 155.0)
		var bounce := _spark_rng.randf_range(0.38, 0.51) if i % 4 == 0 else 0.0
		_ballistic_spark(position, height, velocity, launch_speed, DRONE_SPARKS[i % DRONE_SPARKS.size()], _spark_rng.randf_range(1.1, 2.7), bounce)

func blast_sparks(position: Vector2, radius: float, color: Color, style: StringName) -> void:
	if style == &"microwave": return
	var count := mini(MAX_PARTICLES - particles.size(), clampi(roundi(radius / 5.5), 6, 24))
	var dust := style == &"dust"
	var metal := style == &"metal"
	var speed := clampf(radius * (4.7 if metal else 3.7), 85.0, 480.0)
	for i in count:
		var direction := Vector2.from_angle((i + _spark_rng.randf()) * TAU / count)
		var velocity := direction * Vector2(1.0, 0.56 if dust else 0.76) * speed * _spark_rng.randf_range(0.37, 1.0)
		var tint := color.lerp(HOT_CORE, _spark_rng.randf_range(0.04, 0.6 if metal else 0.32))
		var height := _spark_rng.randf_range(2.0, 8.0) if dust else _spark_rng.randf_range(10.0, 25.0)
		var lift := _spark_rng.randf_range(36.0, 94.0) if dust else _spark_rng.randf_range(65.0, 192.0)
		var bounce := _spark_rng.randf_range(0.3, 0.46) if not dust and i % 3 == 0 else 0.0
		_ballistic_spark(position, height, velocity, lift, tint, _spark_rng.randf_range(1.1, 2.4), bounce)

func _ballistic_spark(position: Vector2, height: float, velocity: Vector2, launch_speed: float, color: Color, size: float, bounce: float) -> void:
	var impact_speed := sqrt(launch_speed * launch_speed + 2.0 * SPARK_GRAVITY * height)
	var landing := (launch_speed + impact_speed) / SPARK_GRAVITY
	var rebound := impact_speed * bounce
	var hop := rebound * 2.0 / SPARK_GRAVITY
	var spark := _emit(position, velocity, color, landing + hop + SPARK_EMBER_TIME, size)
	spark.arc = {"floor": position + Vector2(0, height), "height": height, "launch_speed": launch_speed,
		"landing": landing, "rebound": rebound, "hop": hop}

func _ballistic_spark_position(particle: Dictionary, age: float) -> Vector2:
	var arc: Dictionary = particle.arc
	var in_flight := minf(age, arc.landing)
	var height: float = arc.height + arc.launch_speed * in_flight - 0.5 * SPARK_GRAVITY * in_flight * in_flight
	var travel := (1.0 - exp(-SPARK_AIR_DRAG * in_flight)) / SPARK_AIR_DRAG
	if age > arc.landing:
		var after_impact: float = age - arc.landing
		var in_hop := minf(after_impact, arc.hop)
		height = arc.rebound * in_hop - 0.5 * SPARK_GRAVITY * in_hop * in_hop
		var rebound_speed := 0.60 * exp(-SPARK_AIR_DRAG * in_flight)
		travel += rebound_speed * (1.0 - exp(-SPARK_AIR_DRAG * in_hop)) / SPARK_AIR_DRAG
		var sliding := after_impact - in_hop
		var slide_speed := 0.32 * rebound_speed * exp(-SPARK_AIR_DRAG * in_hop)
		travel += slide_speed * (1.0 - exp(-SPARK_GROUND_DRAG * sliding)) / SPARK_GROUND_DRAG
	return arc.floor + particle.velocity * travel - Vector2(0, maxf(0.0, height))

func lightning(origin: Vector2, target: Vector2, color: Color, lifetime: float) -> Dictionary:
	var arc := {"x1": origin.x, "y1": origin.y, "x2": target.x, "y2": target.y, "col": color,
		"t": lifetime, "life": lifetime, "phase": _spark_rng.randf_range(0.0, TAU)}
	var points := _lightning_points(arc)
	var across := origin.direction_to(target).orthogonal()
	for i in range(1, points.size() - 1):
		var velocity := across * _spark_rng.randf_range(32.0, 115.0) * (-1.0 if i % 2 == 0 else 1.0)
		_emit(points[i], velocity, color, _spark_rng.randf_range(0.09, 0.18), _spark_rng.randf_range(0.9, 1.8))
	for i in 6:
		var direction := Vector2.from_angle((i + _spark_rng.randf()) * TAU / 6.0)
		_emit(target, direction * _spark_rng.randf_range(85.0, 205.0), color, _spark_rng.randf_range(0.12, 0.25), _spark_rng.randf_range(1.2, 2.25))
	return arc

static func _lightning_points(arc: Dictionary) -> PackedVector2Array:
	var start := Vector2(arc.x1, arc.y1)
	var finish := Vector2(arc.x2, arc.y2)
	var length := start.distance_to(finish)
	var segments := clampi(ceili(length / 20.0), 3, 16)
	var across := start.direction_to(finish).orthogonal()
	var age: float = arc.life - arc.t
	var phase: float = arc.phase + floorf(age * 30.0) * 0.53
	var points := PackedVector2Array([start])
	for i in range(1, segments):
		var along := float(i) / segments
		var zigzag := (0.55 + 0.45 * sin(phase + i * 4.72)) * (-1.0 if i % 2 == 0 else 1.0)
		points.append(start.lerp(finish, along) + across * (zigzag * sin(along * PI) * minf(length * 0.14, 13.0)))
	points.append(finish)
	return points

static func draw_lightning(canvas: Node2D, arc: Dictionary) -> void:
	var points := _lightning_points(arc)
	var fade := clampf(arc.t / arc.life, 0.0, 1.0)
	var color: Color = arc.col
	canvas.draw_polyline(points, Color(color, fade * 0.15), 13.0, true)
	canvas.draw_polyline(points, Color(color, fade * 0.58), 5.0, true)
	canvas.draw_polyline(points, Color(color.lerp(Color.WHITE, 0.78), sqrt(fade)), 1.7, true)
	var axis := points[0].direction_to(points[-1])
	var reach := minf(29.0, points[0].distance_to(points[-1]) * 0.29)
	for side in [-1, 1]:
		var root := points[maxi(1, floori(points.size() * (1.0 if side < 0 else 2.0) / 3.0))]
		var branch := axis.orthogonal() * float(side) * reach
		var twig := PackedVector2Array([root, root + axis * reach * 0.42 + branch * 0.28, root + axis * reach * 0.61 + branch])
		canvas.draw_polyline(twig, Color(color, fade * 0.21), 4.0, true)
		canvas.draw_polyline(twig, Color(color.lerp(Color.WHITE, 0.5), fade * 0.72), 1.0, true)
	var glow := Vector2(28.0, 23.0) * lerpf(0.75, 1.0, fade)
	canvas.draw_texture_rect(LightPool.light_tex(), Rect2(points[-1] - glow, glow * 2.0), false, Color(color, fade * 0.61))

func _flash(position: Vector2, normal: Vector2, color: Color, lifetime: float, reach: float) -> void:
	impacts.append({"position": position, "normal": normal, "color": color, "time": lifetime, "life": lifetime, "reach": reach})
	if impacts.size() > MAX_IMPACTS: impacts.pop_front()

func _emit(position: Vector2, velocity: Vector2, color: Color, lifetime: float, size: float) -> Dictionary:
	var particle := {"position":position,"origin":position,"velocity":velocity,"color":color,"time":lifetime,"life":lifetime,"size":size}
	particles.append(particle)
	if particles.size()>MAX_PARTICLES: particles.pop_front()
	return particle

func update(dt: float) -> void:
	for particle in particles:
		particle.time -= dt
		if particle.has("arc"):
			particle.position = _ballistic_spark_position(particle, particle.life - particle.time)
		else:
			particle.position += particle.velocity * dt
			particle.velocity *= exp(-5.0 * dt)
	particles = particles.filter(func(p): return p.time>0.0)
	for flash in impacts: flash.time -= dt
	impacts = impacts.filter(func(p): return p.time>0.0)
	for flash in muzzles: flash.time -= dt
	muzzles = muzzles.filter(func(p): return p.time>0.0)

func draw_glow(canvas: Node2D) -> void:
	for particle in particles:
		var fade: float = particle.time/particle.life
		canvas.draw_circle(particle.position,particle.size*2.5,Color(particle.color,0.13*fade))
		if particle.has("arc"):
			var age: float = particle.life - particle.time
			var contact: float = particle.arc.landing
			if age >= contact + particle.arc.hop: contact += particle.arc.hop
			var glint := 1.0 - (age - contact) / 0.065
			if glint > 0.0 and age >= contact:
				var point := _ballistic_spark_position(particle, contact)
				canvas.draw_line(point - Vector2(5, 0), point + Vector2(5, 0), Color(particle.color, 0.58 * glint), 2.0, true)
				canvas.draw_circle(point, 1.6, Color(HOT_CORE, 0.72 * glint))
	for flash in impacts:
		var fade: float = flash.time/flash.life
		var extent: Vector2 = Vector2.ONE * flash.reach * (3.2 - fade)
		canvas.draw_texture_rect(LightPool.light_tex(), Rect2(flash.position - extent, extent * 2), false, Color(flash.color, 0.56 * fade * fade))
	for flash in muzzles:
		var fade: float = flash.time/flash.life
		var extent: Vector2 = Vector2.ONE * flash.reach * 1.8
		canvas.draw_texture_rect(LightPool.light_tex(), Rect2(flash.position - extent, extent * 2), false, Color(flash.color, 0.68 * fade))
		canvas.draw_set_transform(flash.position, flash.direction.angle())
		var length: float = flash.reach * 7.0
		canvas.draw_texture_rect(LightPool.light_tex(), Rect2(-length * 0.16, -length * 0.32, length, length * 0.64), false, Color(flash.color, 0.34 * fade))
		canvas.draw_set_transform(Vector2.ZERO)

func draw_core(canvas: Node2D) -> void:
	for particle in particles:
		var fade: float = particle.time/particle.life
		var point: Vector2 = particle.position
		if particle.has("arc"):
			var age: float = particle.life - particle.time
			if age > 0.0:
				var start := _ballistic_spark_position(particle, maxf(0.0, age - 0.04))
				var middle := _ballistic_spark_position(particle, maxf(0.0, age - 0.02))
				canvas.draw_polyline(PackedVector2Array([start, middle, point]), Color(particle.color, sqrt(fade)), maxf(0.75, particle.size * fade), true)
			canvas.draw_circle(point, maxf(0.6, particle.size * 0.62 * fade), Color(HOT_CORE, sqrt(fade)))
			continue
		var velocity: Vector2 = particle.velocity
		# Use a fixed slice of travel so spark length does not depend on frame rate.
		var travel := minf(point.distance_to(particle.origin),velocity.length()*0.045)
		if travel > 0.1:
			canvas.draw_line(point-velocity.normalized()*travel,point,Color(particle.color,fade),maxf(0.75,particle.size*fade),true)
		canvas.draw_circle(point,maxf(0.55,particle.size*0.55*fade),Color(HOT_CORE,fade))
	for flash in impacts:
		var fade: float = flash.time/flash.life
		var point: Vector2 = flash.position
		var normal: Vector2 = flash.normal
		var direction := normal.angle()
		var radius: float = flash.reach*lerpf(1.0,0.3,sqrt(fade))
		if not normal.is_zero_approx():
			canvas.draw_arc(point,radius,direction-0.9,direction+0.9,10,Color(flash.color,fade*0.8),1.3,true)
		canvas.draw_circle(point,flash.reach*0.39*fade,Color(HOT_CORE,fade))
		if fade > 0.5:
			var ray: Vector2 = Vector2.from_angle(direction + 0.48) * flash.reach * (fade - 0.5) * 2.5
			canvas.draw_line(point - ray, point + ray, Color(HOT_CORE, fade), 1.6, true)
			ray = ray.orthogonal() * 0.66
			canvas.draw_line(point - ray, point + ray, Color(HOT_CORE, fade), 1.3, true)
	for flash in muzzles:
		var fade: float = flash.time/flash.life
		var point: Vector2 = flash.position
		var forward: Vector2 = flash.direction*flash.reach*sqrt(fade)
		var across := forward.orthogonal()*0.27
		if forward.length_squared() < 1.0: continue
		canvas.draw_colored_polygon(PackedVector2Array([
			point-forward*0.26,point+across,point+forward,point-across
		]),Color(flash.color,fade))
		canvas.draw_line(point-forward*0.08,point+forward*0.56,Color(HOT_CORE,fade),maxf(1.0,across.length()),true)

## Project the newest muzzle and contact onto reflective surfaces. Leave six
## of the eight shader slots available for sirens and other scenery.
func reflect_flashes(emitters: Array) -> void:
	if not muzzles.is_empty():
		var m: Dictionary = muzzles.back()
		emitters.append({"pos":m.position + m.direction * 12.0 + Vector2.DOWN * 26.0, "col":m.color, "e":1.5 * m.time / m.life})
	if not impacts.is_empty():
		var hit: Dictionary = impacts.back()
		emitters.append({"pos":hit.position + Vector2.DOWN * 20.0, "col":hit.color, "e":1.2 * hit.time / hit.life})

func add_lights(pool) -> void:
	# Limit lighting separately from visible particles, preserving headroom for gameplay lights.
	for i in mini(impacts.size(),6):
		var flash: Dictionary = impacts[impacts.size()-1-i]
		var fade: float = flash.time/flash.life
		pool.add(flash.position, flash.color, 1.15 * fade * fade, maxf(52.0, flash.reach * 4.8), 24)
	var cones := mini(muzzles.size(), 3)
	for i in cones:
		var flash: Dictionary = muzzles[muzzles.size()-1-i]
		var fade: float = flash.time / flash.life
		pool.add_cone(flash.position, flash.direction, flash.color.lightened(0.18), 2.5 * fade, flash.reach * 9.0)
	for i in mini(particles.size(),3 - cones):
		var particle: Dictionary = particles[particles.size()-1-i]
		pool.add(particle.position,particle.color,0.22*particle.time/particle.life,20,10)
