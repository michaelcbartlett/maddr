extends RefCounted
## Committed U-shaped speed runs; phase dashing safely crosses the lingering fire.
const LIFE := 4.5
const WIDTH := 10.0
const SPEED := 760.0
const CYCLE := 6.0   # was 7.5: playtest found Surge far too easy
const BOLT_SPEED := 320.0   # was 380: faster than any cop shot and only ~0.45s to impact from his closest landing
const WINDUP := 0.35        # after a teleport Surge crackles in place before the fan, instead of firing on landing

static func begin(e) -> bool:
	var a=e.A
	var center:=Vector2(a.P.x,a.P.y).clamp(Vector2.ONE*240.0,Vector2(a.AW-240.0,a.AH-240.0))
	var turn:=float(randi()%4)*PI*0.5
	var points:=PackedVector2Array()
	for offset in [Vector2(-185,-185),Vector2(185,-185),Vector2(185,185),Vector2(-185,185)]:points.append(center+offset.rotated(turn))
	var previous:=Vector2(e.x,e.y)
	for point in points:
		if not a.nav.clear_segment(previous,point,e.r):return false
		previous=point
	e.fire_points=points;e.fire_cursor=0;e.action_phase="fire_brace";e.action_t=0.45
	e.action_dir=Vector2(e.x,e.y).direction_to(points[0]);return true

static func tick(e,dt: float) -> bool:
	if not e.action_phase.begins_with("fire_"):
		e.fire_cd-=dt
		if e.fire_cd>0.0:return false
		e.fire_cd=CYCLE
		if not begin(e):return false
	if e.action_phase=="fire_brace":
		e.action_t-=dt
		if e.action_t<=0.0:e.action_phase="fire_run";e.A.snd("charge")
	elif e.action_phase=="fire_run":
		var start:=Vector2(e.x,e.y);var goal: Vector2=e.fire_points[e.fire_cursor]
		var finish:=start.move_toward(goal,SPEED*dt)
		e.action_dir=start.direction_to(goal);e.face=1 if e.action_dir.x>=0.0 else -1
		if not e.A.nav.clear_segment(start,finish,e.r):
			e.action_phase="fire_recover";e.action_t=0.7;return true
		e.x=finish.x;e.y=finish.y
		# First leg only positions Surge at a corner; three following legs draw the box.
		if e.fire_cursor>0 and start.distance_squared_to(finish)>0.01:
			e.A.fire_trails.append({"a":start,"b":finish,"t":LIFE,"dmg":e.dmg*0.65,"owner":e})
		if finish.distance_to(goal)<0.1:
			e.fire_cursor+=1
			if e.fire_cursor>=e.fire_points.size():
				e.action_phase="fire_recover";e.action_t=0.7
				volley(e,5,0.16,BOLT_SPEED)   # standing safe inside the box is not an answer: leave through the open side or dash
	else:
		e.action_t-=dt
		if e.action_t<=0.0:e.action_phase="";e.fire_cd=CYCLE;e.blink_cd=maxf(e.blink_cd,0.8)
	return true

## Teleport landing: start the visible wind-up; the fan (and rage ring) fires when it ends.
static func telegraph(e, rage: bool) -> void:
	e.volley_t = WINDUP; e.volley_rage = rage; e.A.snd("charge")

## Holds Surge in place during the wind-up. Returns true while it owns his turn.
static func tick_windup(e, dt: float) -> bool:
	if e.volley_t <= 0.0: return false
	e.volley_t -= dt
	if e.volley_t > 0.0: return true
	e.volley_t = 0.0
	volley(e, 5, 0.16, BOLT_SPEED)
	if e.volley_rage:
		for i in 16:
			var a := i * TAU / 16.0
			e.A.ebul.append({"x": e.x, "y": e.y, "vx": cos(a) * 230, "vy": sin(a) * 230, "r": 5.0, "dmg": e.dmg * 0.5, "t": 3.0, "col": Color("#fff36b"), "zap": true})
	e.volley_rage = false
	return true

## A fan of lightning bolts aimed at the villain.
static func volley(e,count: int,step: float,speed: float) -> void:
	var a0:=atan2(e.A.P.y-e.y,e.A.P.x-e.x)
	for i in count:
		var ang:=a0+(i-(count-1)*0.5)*step
		e.A.ebul.append({"x":e.x,"y":e.y-10,"vx":cos(ang)*speed,"vy":sin(ang)*speed,"r":5.0,"dmg":e.dmg*0.6,"t":3.0,"col":Color("#fff36b"),"zap":true})
	e.A.snd("blink")

static func crossing(from: Vector2,to: Vector2,start: Vector2,finish: Vector2,radius: float) -> bool:
	if Geometry2D.segment_intersects_segment(from,to,start,finish)!=null:return true
	return minf(minf(from.distance_to(Geometry2D.get_closest_point_to_segment(from,start,finish)),to.distance_to(Geometry2D.get_closest_point_to_segment(to,start,finish))),minf(start.distance_to(Geometry2D.get_closest_point_to_segment(start,from,to)),finish.distance_to(Geometry2D.get_closest_point_to_segment(finish,from,to))))<=radius

static func update(a,dt: float,from: Vector2,dashing: bool) -> void:
	var finish:=Vector2(a.P.x,a.P.y)
	for trail in a.fire_trails:
		trail.t-=dt
		if trail.t<=0.0 or not is_instance_valid(trail.owner) or trail.owner.dead or dashing or a.dash.safe():continue
		if crossing(from,finish,trail.a,trail.b,WIDTH+a.P.r):a.hurt_player(trail.dmg)
	a.fire_trails=a.fire_trails.filter(func(trail):return trail.t>0.0 and is_instance_valid(trail.owner) and not trail.owner.dead)

static func draw(a,g: Node2D) -> void:
	if a.state!="play":return
	# Wind-up tell: a ring closing in on Surge and faint lines along the coming fan.
	for e in a.enemies:
		if e.dead or e.volley_t <= 0.0: continue
		var k: float = 1.0 - e.volley_t / WINDUP
		var at := Vector2(e.x, e.y - 10)
		var flicker := 0.6 + 0.4 * sin(a.time * 60.0)
		g.draw_arc(at, lerpf(46.0, 14.0, k), 0.0, TAU, 28, Color(1.0, 0.95, 0.42, (0.35 + 0.55 * k) * flicker), 2.0 + 2.0 * k)
		var aim := atan2(a.P.y - e.y, a.P.x - e.x)
		for i in 5:
			var dir := Vector2.from_angle(aim + (i - 2) * 0.16)
			g.draw_line(at + dir * 18.0, at + dir * lerpf(60.0, 150.0, k), Color(1.0, 0.95, 0.42, 0.18 + 0.32 * k), 2.0)
	for trail in a.fire_trails:
		var alpha:=minf(1.0,trail.t/0.5)
		g.draw_line(trail.a,trail.b,Color(1.0,0.2,0.02,0.6*alpha),WIDTH*2.0)
		g.draw_line(trail.a,trail.b,Color(1.0,0.75,0.08,alpha),5.0)
		var count:=maxi(1,ceili(trail.a.distance_to(trail.b)/12.0))
		for i in count:
			var foot: Vector2=trail.a.lerp(trail.b,float(i)/count)
			var height:=8.0+5.0*sin(a.time*18.0+foot.x*0.4+foot.y*0.3)
			g.draw_colored_polygon(PackedVector2Array([foot+Vector2(-4,1),foot+Vector2(1,-height),foot+Vector2(5,1)]),Color(1.0,0.5,0.03,alpha))
