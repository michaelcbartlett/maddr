extends RefCounted
## One-time entrance, independent of the boss's repeatable combat slam.
const DROP:=0.65
const DURATION:=1.3
static func begin(e) -> void:
	e.arrival_t=DURATION;e.arrival_landed=false
static func lift(remaining: float) -> float:
	var elapsed:=DURATION-remaining
	return 420.0*(1.0-pow(clampf(elapsed/DROP,0.0,1.0),2.0))
static func tick(e,dt: float) -> void:
	var before: float=DURATION-e.arrival_t
	e.arrival_t=maxf(0.0,e.arrival_t-maxf(0.0,dt))
	var after: float=DURATION-e.arrival_t
	if not e.arrival_landed and before<DROP and after>=DROP:
		e.arrival_landed=true;e.A.shake=maxf(e.A.shake,14.0);e.A.ironclad_title_t=1.6
		e.A.snd("slam");e.A.get_node("/root/Controls").rumble(0.6,0.9,260)
		e.A.poof(e.x,e.y+12,Color("#c3b9aa"),12,100)
