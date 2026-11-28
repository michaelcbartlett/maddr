extends RefCounted
const RUN := 0.25
const STOP := 0.6
const DURATION := 1.0
static func begin(e) -> void:
	e.arrival_t=DURATION;e.arrival_landed=false
	e.arrival_to=Vector2(e.A.P.x+250.0,e.A.P.y+50.0).clamp(Vector2.ONE*50.0,Vector2(e.A.AW-50.0,e.A.AH-50.0))
	if e.A.in_wall(e.arrival_to.x,e.arrival_to.y,e.r):e.arrival_to=Vector2(e.x,e.y)
	e.arrival_from=e.arrival_to-Vector2(1100.0,0.0)
	e.x=e.arrival_from.x;e.y=e.arrival_from.y;e.face=1
static func tick(e,dt: float) -> void:
	e.arrival_t=maxf(0.0,e.arrival_t-maxf(0.0,dt))
	var elapsed: float=DURATION-e.arrival_t
	var progress:=0.85*minf(1.0,elapsed/RUN)
	if elapsed>RUN:progress=0.85+0.15*(1.0-pow(1.0-clampf((elapsed-RUN)/(STOP-RUN),0.0,1.0),2.0))
	var point: Vector2=e.arrival_from.lerp(e.arrival_to,progress)
	e.x=point.x;e.y=point.y
	if not e.arrival_landed and elapsed>=STOP:
		e.arrival_landed=true;e.A.surge_title_t=1.6;e.A.snd("throw");e.A.shake=maxf(e.A.shake,5.0)
static func draw(a,g: Node2D) -> void:
	for e in a.enemies:
		if e.hero!="surge" or e.arrival_t<=0.0 or e.arrival_landed:continue
		var sheet:=EnemyArt.sheet(e.spr)
		var speed:=clampf(e.arrival_t-0.4,0.0,0.6)/0.6
		for i in range(1,5):
			var at:=Vector2(e.x-float(i)*42.0*speed,e.y+sheet.foot)
			EnemyView.draw_sprite(g,sheet,"run",int(a.time*20.0),at,1,Color("#6cf4ff",0.35),0.35*(1.0-float(i)/5.0))
		for i in 3:
			var at:=Vector2(e.x-15.0,e.y-10.0-float(i)*12.0)
			g.draw_line(at-Vector2(140.0*speed,0),at,Color("#71eaff",0.4*speed),2.0)
