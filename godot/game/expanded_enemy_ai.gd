extends RefCounted
## Distinct replacement roles; shared status, wall and target rules remain on Enemy.
static func tick(e,dt: float,speed: float) -> bool:
	var point:=Vector2(e.x,e.y);var target:=Vector2(e.A.P.x,e.A.P.y);var distance:=point.distance_to(target)
	var dir:=point.direction_to(target)
	e.face=1 if dir.x>=0.0 else -1
	match e.behavior:
		"bruiser":
			if e.action_phase in ["windup","rush","recover"] or (distance>150 and e.action_phase!="swing"):
				e.Tactics._charger(e,dt,speed,distance,dir);return true
			if e.action_phase!="swing" and distance>e.r+e.A.P.r+10:e.Tactics._advance(e,target,speed,dt)
			e._strike(dt,distance,e.strike_profile())
		"pursuer":
			var acceleration:=minf(2.5,1.0+e.age*0.018)
			var move:=dir*speed*acceleration*dt;e._move(move.x,move.y)
			e.face=1 if dir.x>=0.0 else -1
			if distance<e.r+e.A.P.r and e.atk_cd<=0.0:e.atk_cd=1.0;e.A.hurt_player(e.outgoing_damage(),e)
		"undercover":
			_undercover(e,dt,speed,distance,dir)
		"medic":_medic(e,dt,speed,distance,dir)
		"captain":_captain(e,dt,speed,distance,dir)
		"agent":e.Tactics._rifle(e,dt,speed,distance,dir)
		_:return false
	return true

static func _undercover(e,dt: float,speed: float,distance: float,dir: Vector2) -> void:
	if e.action_phase=="kick":
		var before: float=e.action_t;e.action_t=maxf(0.0,e.action_t-dt)
		if before>0.35 and e.action_t<=0.35:
			e.A.snd("punch")
			if distance<e.r+e.A.P.r+50 and e.A.nav.clear_segment(Vector2(e.x,e.y),Vector2(e.A.P.x,e.A.P.y),0.0):e.A.hurt_player(e.outgoing_damage()*1.25,e)
		if e.action_t<=0.0:e.action_phase="";e.shoot_cd=maxf(e.shoot_cd,0.5)
		return
	if distance<e.r+e.A.P.r+60 and e.atk_cd<=0.0:
		e.action_phase="kick";e.action_t=0.7;e.atk_cd=1.8;e.burst_left=0;return
	e.Tactics._rifle(e,dt,speed,distance,dir)

const MEDIC_REACH:=85.0
const MEDIC_INTERVAL:=1.8

static func _medic_patient(e,o) -> bool:
	return o!=e and not o.dead and not o.civ and not o.vehicle and (o.hp<o.max_hp or o.needs_cleanse())

static func _medic(e,dt: float,speed: float,distance: float,dir: Vector2) -> void:
	e.action_t=maxf(0.0,e.action_t-dt)
	if e.action_t<=0.0:e.action_phase=""
	e.action_cd-=dt
	var patient=null;var score:=INF
	for o in e.A.enemies:
		if not _medic_patient(e,o):continue
		var gap:=Vector2(o.x-e.x,o.y-e.y).length()
		if gap<300.0 and gap<score and e.A.nav.clear_segment(Vector2(e.x,e.y),Vector2(o.x,o.y),0.0):patient=o;score=gap
	if patient!=null:
		if score>MEDIC_REACH:e.Tactics._advance(e,Vector2(patient.x,patient.y),speed,dt)
		elif e.action_cd<=0.0:
			e.action_phase="heal";e.action_t=0.65;e.action_cd=MEDIC_INTERVAL;e.action_target=Vector2(patient.x,patient.y)
			patient.hp=minf(patient.max_hp,patient.hp+4.0+Run.wave*0.4)
			for nearby in e.A.enemies:
				if not _medic_patient(e,nearby) and nearby!=patient:continue
				if Vector2(nearby.x-e.x,nearby.y-e.y).length()>MEDIC_REACH:continue
				if not e.A.nav.clear_segment(Vector2(e.x,e.y),Vector2(nearby.x,nearby.y),0.0):continue
				nearby.cleanse_statuses()
				e.A.poof(nearby.x,nearby.y-20,Color("#6affad"),6,35,2)
	elif distance<220.0:e.Tactics._advance(e,Vector2(e.x,e.y)-dir*120.0,speed,dt)
	elif distance>390.0:e.Tactics._advance(e,Vector2(e.A.P.x,e.A.P.y),speed*0.65,dt)

static func _captain(e,dt: float,speed: float,distance: float,dir: Vector2) -> void:
	e.action_cd-=dt;e.action_t=maxf(0.0,e.action_t-dt)
	if e.action_t<=0.0:e.action_phase=""
	if e.action_cd<=0.0:
		e.action_phase="command";e.action_t=0.8;e.action_cd=3.0
		for o in e.A.enemies:
			if o==e or o.dead or o.ally or o.civ or o.boss or o.behavior in ["captain","medic"]:continue
			if Vector2(o.x-e.x,o.y-e.y).length()<270.0 and e.A.nav.clear_segment(Vector2(e.x,e.y),Vector2(o.x,o.y),0.0):o.buff_t=maxf(o.buff_t,3.5)
		e.A.poof(e.x,e.y-25,Color("#ffd890"),9,70,2)
	if e.action_phase=="":
		if distance<230.0:e.Tactics._advance(e,Vector2(e.x,e.y)-dir*120.0,speed*0.8,dt)
		elif distance>350.0:e.Tactics._advance(e,Vector2(e.A.P.x,e.A.P.y),speed,dt)
