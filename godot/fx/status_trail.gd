extends RefCounted
## Status-coated dash trails: a soft glow carrying one motif per effect.
## Burn flickers in flame tongues, Poison bubbles, Frost leaves glinting crystals,
## Shock arcs between sparks and Radiation pulses in rings. Several coatings
## interleave along the trail instead of cycling the whole trail's colour.
const Status=preload("res://game/mobility_status.gd")
const EnergyStroke=preload("res://fx/energy_stroke.gd")
const SPACING:=11.0
const FADE:=0.3          # alpha ramp at the end of the trail's life
const SCATTER:=0.6       # the last seconds of life drift outward and shrink

static func draw(g: CanvasItem, trail: Dictionary, time: float, radius: float, life: float) -> void:
	var effects: Dictionary=trail.effects
	var keys: Array=effects.keys()
	var a: Vector2=trail.a; var b: Vector2=trail.b
	var t: float=trail.t
	var alpha:=minf(1.0,t/FADE)
	var fresh:=clampf((t-(life-0.2))/0.2,0.0,1.0)   # brief flash when laid down
	var scatter:=1.0-clampf(t/SCATTER,0.0,1.0)
	var seed:=float(trail.get("seed",a.x*0.37+a.y*0.71))
	var base:=_mix(keys)
	# Soft body: nested capsules fade across the width and around both ends.
	for layer in range(12,0,-1):
		var r:=radius*float(layer)/12.0
		EnergyStroke.capsule(g,a,b,r,Color(base,alpha*(0.006+(0.09+0.06*fresh)*pow(1.0-float(layer)/12.0,2.0))))
	EnergyStroke.capsule(g,a,b,1.5,Color(base.lightened(0.4),alpha*(0.08+0.3*fresh)))
	var length:=a.distance_to(b)
	var along:=a.direction_to(b) if length>0.01 else Vector2.RIGHT
	var side:=along.orthogonal()
	var count:=maxi(1,int(length/SPACING)+1)
	var shock_points:=PackedVector2Array()
	for i in count:
		var key: String=keys[i%keys.size()] if not keys.is_empty() else ""
		var h:=_hash(seed,i,1.0)
		var spread:=(h*2.0-1.0)*radius*0.5*(1.0+scatter*1.4)
		var point:=a+along*minf(length,(float(i)+_hash(seed,i,2.0)*0.6)*SPACING)+side*spread
		match key:
			"Burn":_flame(g,point,time,h,alpha,scatter)
			"Poison":_bubble(g,point,time,h,alpha,scatter)
			"Frost":_crystal(g,point,time,h,alpha,scatter)
			"Shock":shock_points.append(point)
			"Radiation":_mote(g,point,time,h,alpha,scatter)
			_:g.draw_circle(point,1.6,Color(base,0.6*alpha))
	_arcs(g,shock_points,time,seed,alpha,scatter)

## Average of the coating colours, so mixed trails hold one steady glow.
static func _mix(keys: Array) -> Color:
	if keys.is_empty():return Status.color({})
	var c:=Color(0,0,0)
	for key in keys:c+=Status.COLORS[key]
	return Color(c.r/keys.size(),c.g/keys.size(),c.b/keys.size())

static func _hash(seed: float, i: int, salt: float) -> float:
	return fposmod(sin(seed*12.9898+float(i)*78.233+salt*37.719)*43758.5453,1.0)

static func _flame(g: CanvasItem, p: Vector2, time: float, h: float, alpha: float, scatter: float) -> void:
	var flicker:=0.65+0.35*sin(time*14.0+h*19.0)
	var height:=(6.0+7.0*h)*flicker*(1.0-0.5*scatter)
	var width:=(2.6+1.4*h)*(1.0-0.4*scatter)
	var sway:=sin(time*6.0+h*11.0)*2.0
	var lift:=Vector2(sway*0.3,-scatter*8.0)
	_tongue(g,p+lift,width,height,sway,Color("#ff6a1f",0.55*alpha))
	_tongue(g,p+lift+Vector2(0,-0.5),width*0.55,height*0.6,sway*0.6,Color("#ffd76a",0.75*alpha))

static func _tongue(g: CanvasItem, p: Vector2, w: float, h: float, sway: float, c: Color) -> void:
	var points:=PackedVector2Array()
	for i in 7:points.append(p+Vector2.from_angle(PI*float(i)/6.0)*w*Vector2(1,0.6))
	points.append(p+Vector2(sway-w*0.4,-h*0.55))
	points.append(p+Vector2(sway,-h))
	points.append(p+Vector2(sway+w*0.4,-h*0.55))
	points.reverse()
	g.draw_colored_polygon(points,c)

static func _bubble(g: CanvasItem, p: Vector2, time: float, h: float, alpha: float, scatter: float) -> void:
	var phase:=fposmod(time*0.9+h,1.0)
	var rise:=Vector2(sin(time*3.0+h*9.0)*1.5,-phase*7.0-scatter*5.0)
	var r:=1.4+2.8*phase
	var fade:=alpha*(1.0-phase*phase)
	g.draw_circle(p,2.4*(1.0-0.5*scatter),Color("#3f9a33",0.5*alpha))
	g.draw_arc(p+rise,r,0.0,TAU,12,Color("#9bf07a",0.75*fade),1.0)
	g.draw_circle(p+rise+Vector2(-r*0.35,-r*0.35),0.8,Color("#e6ffd8",0.8*fade))

static func _crystal(g: CanvasItem, p: Vector2, time: float, h: float, alpha: float, scatter: float) -> void:
	var size:=(2.5+3.0*h)*(1.0-0.6*scatter)
	var spin:=h*TAU
	var diamond:=PackedVector2Array()
	for i in 4:diamond.append(p+Vector2.from_angle(spin+PI*0.5*float(i))*size*(1.0 if i%2==0 else 0.45))
	g.draw_colored_polygon(diamond,Color("#9ee6ff",0.55*alpha))
	g.draw_polyline(diamond+PackedVector2Array([diamond[0]]),Color("#e8fbff",0.7*alpha),0.8)
	# A slow travelling glint, one crystal at a time.
	var glint:=pow(maxf(0.0,sin(time*2.2+h*TAU)),24.0)
	if glint>0.02:
		var s:=size*1.8*glint
		g.draw_line(p-Vector2(s,0),p+Vector2(s,0),Color(1,1,1,glint*alpha),1.0)
		g.draw_line(p-Vector2(0,s),p+Vector2(0,s),Color(1,1,1,glint*alpha),1.0)

static func _mote(g: CanvasItem, p: Vector2, time: float, h: float, alpha: float, scatter: float) -> void:
	var phase:=fposmod(time*0.7+h,1.0)
	var pulse:=0.7+0.3*sin(time*9.0+h*13.0)
	p+=Vector2(sin(time*1.7+h*7.0),cos(time*1.3+h*5.0))*1.5
	g.draw_circle(p,(1.6+0.8*pulse)*(1.0-0.5*scatter),Color("#d8ff8a",0.8*alpha*pulse))
	g.draw_arc(p,2.0+4.0*phase+scatter*3.0,0.0,TAU,14,Color("#b6ff3a",0.6*alpha*(1.0-phase)),1.0)

## Jagged arcs hop between neighbouring sparks; the shape re-rolls ~16 times a second.
static func _arcs(g: CanvasItem, points: PackedVector2Array, time: float, seed: float, alpha: float, scatter: float) -> void:
	var tick:=floorf(time*16.0)
	for i in points.size():
		g.draw_circle(points[i],1.3,Color("#f4ecff",0.8*alpha))
		if i==0 or _hash(seed+tick,i,3.0)<0.35+0.4*scatter:continue
		var from:=points[i-1]; var to:=points[i]
		var normal:=(to-from).orthogonal().normalized()
		var bolt:=PackedVector2Array([from])
		for k in range(1,5):
			bolt.append(from.lerp(to,float(k)/5.0)+normal*(_hash(seed+tick,i*7+k,4.0)*2.0-1.0)*4.0)
		bolt.append(to)
		g.draw_polyline(bolt,Color("#b98cff",0.55*alpha),2.2)
		g.draw_polyline(bolt,Color("#ffffff",0.9*alpha),0.9)
