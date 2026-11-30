extends RefCounted
## Stateful trigger, magazine and recall behavior; owned by the arena, reset each wave.
const Geometry = preload("res://game/shot_geometry.gd")
const View = preload("res://enemies/enemy_view.gd")
const Navigation = preload("res://levels/city_navigation.gd")
var main_held := false
var off_held := false
var main_pressed := false
var off_pressed := false
var rounds := 6
var reload_left := 0.0
var loadout := ""
var return_nav = Navigation.new()

func reset() -> void:
	main_held=false;off_held=false;main_pressed=false;off_pressed=false
	rounds=6;reload_left=0.0;loadout=""

func begin_frame(a, dt: float) -> void:
	var run = a.get_node("/root/Run")
	var key := "%d:%d" % [run.build.ammo,run.build.frame]
	if key!=loadout:rounds=6;reload_left=0.0;loadout=key
	var was_reloading := reload_left>0.0
	reload_left=maxf(0.0,reload_left-dt)
	if was_reloading and reload_left<=0.0:rounds=6;a.snd("pick")
	var controls=a.get_node("/root/Controls")
	var firing: bool=controls.firing();var rear: bool=controls.firing_off()
	main_pressed=firing and not main_held;off_pressed=rear and not off_held
	main_held=firing;off_held=rear

func reload(a) -> bool:
	var run=a.get_node("/root/Run")
	if a.state!="play" or not run.required_weapon_abilities().has("reload") or reload_left>0.0 or rounds>=6:return false
	reload_left=1.25;a.snd("capclick");return true

func primary_ready(run) -> bool:
	return not run.required_weapon_abilities().has("reload") or (rounds>0 and reload_left<=0.0)

func spent_primary(run) -> void:
	if run.required_weapon_abilities().has("reload"):rounds=maxi(0,rounds-1)

func active_discs(a, source: int) -> Array:
	return a.projs.filter(func(p):return p.type=="recall_disc" and int(p.source)==source and float(p.life)>0.0)

func recall(a, source: int) -> bool:
	var discs:=active_discs(a,source)
	if discs.is_empty():return false
	for disc in discs:
		if disc.get("returning",false):continue
		disc.returning=true;disc.hit={};disc.path=PackedVector2Array();disc.path_t=0.0
	a.snd("raz");return true

func update_disc(a, p: Dictionary, dt: float) -> void:
	p.life-=dt;p.spin+=dt*22.0
	if p.life<=0.0:return
	var start:=Vector2(p.x,p.y)
	var finish:=start
	var speed:=520.0
	var caught := false
	if p.get("returning",false):
		var goal: Vector2=a.villain.gun_back_global(0)
		caught=start.distance_to(goal)<maxf(14.0,speed*dt)
		var direction: Vector2=goal-start
		if not a._projectile_wall_hit(start,goal,minf(p.r,a.WALL_SHOT_R)).is_empty():
			p.path_t=float(p.get("path_t",0.0))-dt
			if p.path_t<=0.0:
				var obstacles: Array=[]
				for wall in a.walls:obstacles.append({"rect":wall.get("shot_rect",wall.rect),"open":wall.open})
				return_nav.configure(obstacles,Vector2(a.AW,a.AH))
				p.path=return_nav.path(start,goal);p.path_t=0.2
			for index in range(p.path.size()-1,-1,-1):
				var point: Vector2=p.path[index]
				if point.distance_to(start)>4.0 and a._projectile_wall_hit(start,point,minf(p.r,a.WALL_SHOT_R)).is_empty():direction=point-start;break
		p.vx=direction.normalized().x*speed;p.vy=direction.normalized().y*speed
		finish=start+direction.normalized()*minf(direction.length(),speed*dt)
	elif float(p.get("flight_left",0.0))>0.0:
		var step:=minf(dt,float(p.flight_left));p.flight_left-=step
		finish=start+Vector2(p.vx,p.vy)*step
	else:p.vx=0.0;p.vy=0.0
	var wall: Dictionary=a._projectile_wall_hit(start,finish,minf(p.r,a.WALL_SHOT_R))
	if not wall.is_empty():
		finish=start.lerp(finish,maxf(0.0,float(wall.fraction)-0.002))
		p.flight_left=0.0;p.path_t=0.0
	var contacts: Array=[]
	for enemy in a.enemies:
		if enemy.dead or enemy.ally or p.hit.has(enemy):continue
		var fraction:=Geometry.body_fraction(start,finish,View.hurt_shape(enemy),p.r)
		if fraction>=0.0:contacts.append({"e":enemy,"fraction":fraction})
	contacts.sort_custom(func(left,right):return left.fraction<right.fraction)
	for contact in contacts:
		var enemy=contact.e
		if enemy.dead:continue
		p.hit[enemy]=true
		a.hit(enemy,p.dmg,{"proc":true,"mul":p.mul})
		a.blaster_fx.impact(start.lerp(finish,contact.fraction),-(finish-start).normalized(),p.color)
	p.x=finish.x;p.y=finish.y;p.trail=PackedVector2Array([start,finish])
	if caught and wall.is_empty():p.life=0.0
