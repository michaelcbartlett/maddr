extends RefCounted
const PURPLE:=Color("#bd64ef")
const BeamView=preload("res://fx/laser_beam.gd")
const BEAM_STATS:={"chain":0,"burn":0,"freeze":0,"poison":0,"sick":0,"mind":0}

static func beam_origins(e) -> Array:
	var sheet: Dictionary=EnemyArt.sheet(e.spr)
	var frame: int=e.gfx.get("frame",0)
	var origins: Array=[]
	for hand in ["hand_n","hand_f"]:
		var at: Vector2=EnemyArt.Sheets.anchor(sheet,"channel",frame,hand,Vector2(20,-40))
		origins.append(Vector2(e.x,e.y+sheet.foot)+Vector2(at.x*e.face,at.y))
	return origins

static func sync_visual(e) -> void:
	if not e.gfx.has("witch_beams"):
		e.gfx.witch_beams=[]
		for i in 2:
			var beam:=BeamView.new();e.add_child(beam);beam.visible=false;e.gfx.witch_beams.append(beam)
	var enabled: bool=not e.dead and e.frozen_t<=0.0 and e.stun_t<=0.0 and e.time_lock<=0.0 and e.action_phase in ["witch_beam_windup","witch_beam"]
	for beam in e.gfx.witch_beams:beam.visible=enabled
	if not enabled:return
	var origins:=beam_origins(e)
	var firing: bool=e.action_phase=="witch_beam"
	for i in 2:
		var start: Vector2=origins[i]
		var length: float=e.A.ray_len(start.x,start.y,e.action_dir.x,e.action_dir.y,760)
		var offset:=Vector2(e.x,e.y)
		e.gfx.witch_beams[i].configure(start-offset,start+e.action_dir*length-offset,10.0 if firing else 1.0,PURPLE,0.9 if firing else 0.25,e.A.time,BEAM_STATS)
static func tick(e,dt: float,speed: float) -> void:
	var target:=Vector2(e.A.P.x,e.A.P.y);var origin:=Vector2(e.x,e.y);var dir:=origin.direction_to(target)
	e.face=1 if dir.x>=0.0 else -1
	if e.action_phase=="":
		e.action_cd-=dt
		if origin.distance_to(target)<240:e.Tactics._advance(e,origin-dir*160.0,speed*1.15,dt)
		elif origin.distance_to(target)>390:e.Tactics._advance(e,target,speed,dt)
		if e.action_cd<=0.0:
			e.action_target=target;e.action_phase=["witch_throw","witch_magic","witch_beam_windup"][e.attack_cycle%3];e.action_t=0.75;e.action_dir=dir
		return
	if e.action_phase=="witch_beam":
		e.action_dir=Vector2.from_angle(rotate_toward(e.action_dir.angle(),dir.angle(),dt*0.6));e.action_t-=dt;e.shoot_cd-=dt
		if e.shoot_cd<=0.0:
			for start in beam_origins(e):
				var length: float=e.A.ray_len(start.x,start.y,e.action_dir.x,e.action_dir.y,760)
				if Geometry2D.get_closest_point_to_segment(target,start,start+e.action_dir*length).distance_to(target)<e.A.P.r+7:
					e.A.hurt_player(e.dmg*0.5);e.shoot_cd=0.45;break
		if e.action_t<=0.0:_recover(e)
		return
	e.action_t-=dt
	if e.action_t>0.0:return
	match e.action_phase:
		"witch_throw":
			e.A.witch_effects.append({"kind":"bottle","from":Vector2(e.x,e.y-45),"at":e.action_target,"t":0.8,"life":0.8,"dmg":e.dmg*0.2,"owner":e});_recover(e)
		"witch_magic":
			var muzzle:=Vector2(e.x,e.y-50);var shot:=muzzle.direction_to(e.action_target)
			for i in 3:
				var direction:=shot.rotated((i-1)*0.18)
				e.A.ebul.append({"x":muzzle.x,"y":muzzle.y,"vx":direction.x*260,"vy":direction.y*260,"r":5.0,"dmg":e.dmg*0.55,"t":3.0,"col":PURPLE,"poison":e.dmg*0.2})
			e.A.snd("zap");_recover(e)
		"witch_beam_windup":e.action_phase="witch_beam";e.action_t=2.8;e.shoot_cd=0.0
		"witch_recover":e.action_phase="";e.action_cd=1.1;e.attack_cycle+=1
static func _recover(e):e.action_phase="witch_recover";e.action_t=0.7
static func update(a,dt: float) -> void:
	var additions: Array=[]
	for effect in a.witch_effects:
		effect.t-=dt
		if not is_instance_valid(effect.owner) or effect.owner.dead:effect.t=0.0;continue
		if effect.kind=="bottle" and effect.t<=0.0:
			additions.append({"kind":"cloud","at":effect.at,"t":4.0,"life":4.0,"dmg":effect.dmg,"owner":effect.owner});a.poof(effect.at.x,effect.at.y,Color("#a0d94e"),12,60,4)
		elif effect.kind=="cloud" and effect.t>0.0 and Vector2(a.P.x,a.P.y).distance_to(effect.at)<75.0+a.P.r and not a.dash.safe():
			a.P.poison_t=maxf(a.P.poison_t,3.0);a.P.poison_dps=maxf(a.P.poison_dps,effect.dmg)
	a.witch_effects=a.witch_effects.filter(func(f):return f.t>0.0);a.witch_effects.append_array(additions)
	if a.P.poison_t>0.0:
		a.P.poison_t=maxf(0.0,a.P.poison_t-dt);a.P.poison_tick-=dt
		if a.P.poison_tick<=0.0:a.P.poison_tick=0.5;a.hurt_player(a.P.poison_dps*0.5)
	else:a.P.poison_dps=0.0;a.P.poison_tick=0.0
static func draw(a,g: Node2D) -> void:
	for effect in a.witch_effects:
		if effect.kind=="bottle":
			var k:=1.0-float(effect.t)/float(effect.life);var point: Vector2=Vector2(effect.from).lerp(effect.at,k)-Vector2(0,sin(k*PI)*90)
			g.draw_rect(Rect2(point-Vector2(4,6),Vector2(8,12)),Color("#8bd84a"));g.draw_circle(point,7,Color(PURPLE,0.25))
		else:
			for i in 7:
				var point: Vector2=effect.at+Vector2.from_angle(i*TAU/7+a.time*0.13)*32
				g.draw_circle(point,32+sin(a.time*2+i)*5,Color(0.48,0.68,0.22,0.1*minf(1.0,effect.t)))
