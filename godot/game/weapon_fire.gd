extends RefCounted
## Stateful trigger, magazine and recall behavior; owned by the arena, reset each wave.
const Geometry = preload("res://game/shot_geometry.gd")
const View = preload("res://enemies/enemy_view.gd")
const Navigation = preload("res://levels/city_navigation.gd")
const RETURN_SPEED := 520.0
const RETURN_STALL_TIME := 0.4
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

func begin_frame(a, dt: float, main_trigger = null) -> void:
	var run = a.get_node("/root/Run")
	var key := "%d:%d" % [run.build.ammo,run.build.frame]
	if key!=loadout:rounds=6;reload_left=0.0;loadout=key
	var was_reloading := reload_left>0.0
	reload_left=maxf(0.0,reload_left-dt)
	if was_reloading and reload_left<=0.0:
		rounds=6
		if not Sfx.play_group("revolver_seat"): a.snd("pick")
	var controls=a.get_node("/root/Controls")
	var firing: bool=controls.firing() if main_trigger==null else bool(main_trigger)
	var rear: bool=controls.firing_off()
	main_pressed=firing and not main_held;off_pressed=rear and not off_held
	main_held=firing;off_held=rear

func reload(a) -> bool:
	var run=a.get_node("/root/Run")
	if a.state!="play" or not run.main_revolver() or reload_left>0.0 or rounds>=6:return false
	reload_left=Run.REVOLVER_RELOAD_SECONDS*run.ability_recharge_scale("reload")
	if not Sfx.play_group("revolver_reload"): a.snd("capclick")
	return true

func primary_ready(run) -> bool:
	return not run.main_revolver() or (rounds>0 and reload_left<=0.0)

func spent_primary(run) -> void:
	if run.main_revolver():rounds=maxi(0,rounds-1)

func active_discs(a, source: int) -> Array:
	return a.projs.filter(func(p):return p.type=="recall_disc" and int(p.source)==source and float(p.life)>0.0)

func recall(a, source: int) -> bool:
	var discs:=active_discs(a,source)
	if discs.is_empty():return false
	for disc in discs:
		if disc.get("returning",false):continue
		disc.returning=true;disc.hit={};disc.path=PackedVector2Array();disc.path_t=0.0
	a.snd("raz");return true

func _return_target(a, source: int) -> Vector2:
	if a.OrbArm.owns_source(source): return a.orb_arm.muzzle()
	if source == a.OFF_HAND: return a.villain.off_shoulder_global()
	return a.villain.gun_back_global(source)

func _detour(a, disc: Dictionary, start: Vector2, goal: Vector2, radius: float, dt: float) -> Vector2:
	disc.path_t = float(disc.get("path_t", 0.0)) - dt
	if disc.path_t <= 0.0:
		var obstacles: Array = []
		for wall in a.walls:
			obstacles.append({"rect": wall.get("shot_rect", wall.rect), "open": wall.open})
		return_nav.configure(obstacles, Vector2(a.AW, a.AH))
		disc.path = return_nav.path(start, goal)
		disc.path_t = 0.2
	for index in range(disc.path.size() - 1, -1, -1):
		var point: Vector2 = disc.path[index]
		if point.distance_squared_to(start) > 16.0 and a._projectile_wall_hit(start, point, radius).is_empty():
			return point - start
	return Vector2.ZERO

func update_disc(a, p: Dictionary, dt: float) -> void:
	p.life-=dt;p.spin+=dt*22.0
	if p.life<=0.0:return
	var start:=Vector2(p.x,p.y)
	var finish:=start
	var returning: bool = p.get("returning", false)
	var radius: float = minf(p.r, a.WALL_SHOT_R)
	var caught := false
	var goal := Vector2.ZERO
	if returning:
		goal = _return_target(a, int(p.source))
		var direction := goal - start
		p.return_left = float(p.get("return_left", maxf(2.5, direction.length() / RETURN_SPEED + 1.25))) - dt
		if a._projectile_wall_hit(start, goal, radius).is_empty():
			caught = direction.length() < maxf(14.0, RETURN_SPEED * dt)
			p.path_t = 0.0
		else:
			direction = _detour(a, p, start, goal, radius, dt)
		var velocity := direction.normalized() * RETURN_SPEED
		p.vx = velocity.x; p.vy = velocity.y
		finish = start.move_toward(start + direction, RETURN_SPEED * dt)
	elif float(p.get("flight_left",0.0))>0.0:
		var step:=minf(dt,float(p.flight_left));p.flight_left-=step
		finish=start+Vector2(p.vx,p.vy)*step
	else:p.vx=0.0;p.vy=0.0
	var wall: Dictionary = a._projectile_wall_hit(start, finish, radius)
	if not wall.is_empty():
		finish = start.lerp(finish, float(wall.fraction)).move_toward(start, 0.25)
		p.flight_left = 0.0
	if returning and not caught:
		var progress := start.distance_to(finish)
		p.return_stall = float(p.get("return_stall", 0.0)) + dt if progress < RETURN_SPEED * dt * 0.2 else 0.0
		if p.return_stall >= RETURN_STALL_TIME or p.return_left <= 0.0:
			# Phase straight back to the launcher when cover prevents a normal return.
			a.poof(start.x, start.y, p.color, 6, 55.0, 2.0)
			a.poof(goal.x, goal.y, p.color, 6, 55.0, 2.0)
			p.life = 0.0
			return
	var contacts: Array=[]
	for enemy in a.enemies:
		if not enemy.targetable() or p.hit.has(enemy):continue
		var fraction:=Geometry.body_fraction(start,finish,View.hurt_shape(enemy),p.r)
		if fraction>=0.0:contacts.append({"e":enemy,"fraction":fraction})
	contacts.sort_custom(func(left,right):return left.fraction<right.fraction)
	for contact in contacts:
		var enemy=contact.e
		if not enemy.targetable():continue
		p.hit[enemy]=true
		a.hit(enemy,p.dmg,{"source":p.source,"proc":true,"mul":p.mul})
		a.blaster_fx.impact(start.lerp(finish,contact.fraction),-(finish-start).normalized(),p.color)
	p.x=finish.x;p.y=finish.y;p.trail=PackedVector2Array([start,finish])
	if caught and wall.is_empty():p.life=0.0
