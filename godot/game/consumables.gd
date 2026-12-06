extends RefCounted
## Reusable kit abilities equipped on X / Q and Y / F, each with its own cooldown.
var grenades: Array = []
var grenade_throw_t := 0.0
var grenade_throw_aim := 0.0
var pads: Array[Vector2] = []
var pads_armed := false
var use_cd := 0.0
var cooldowns := {}   # ability id -> seconds until it can be used again
var coils: Array = []
var disguise_variant:=-1
var smoke_puffs: Array=[]
const PILL_DURATION := 10.0
const SHRINK_SCALE := 0.55
const ENLARGE_SCALE := 1.6
const COIL_DURATION := 15.0
const COIL_RANGE := 240.0
const GRENADE_FUSE := 0.85
const GRENADE_FOLLOW_THROUGH := 0.17

func reset() -> void:
	grenades.clear(); pads.clear(); pads_armed = false; use_cd = 0.0; cooldowns.clear(); coils.clear();smoke_puffs.clear();disguise_variant=-1
	grenade_throw_t = 0.0

func disguise_smoke(a) -> void:
	smoke_puffs.append({"position":Vector2(a.P.x,a.P.y-42.0*a.P.size_scale),"size":a.P.size_scale,"t":0.0})
	a.snd("disguise_poof")

func break_disguise(a,spotted:=true) -> void:
	if a.P.disguise_t<=0.0:return
	a.P.disguise_t=0.0;disguise_smoke(a)
	if spotted:a.add_num(a.P.x,a.P.y-90*a.P.size_scale,"SPOTTED!",Color("#ffb260"),false)

func tick(a, dt: float, firing: bool) -> void:
	for puff in smoke_puffs:puff.t+=dt
	smoke_puffs=smoke_puffs.filter(func(puff):return puff.t<0.6)
	if a.P.size_t>0.0:
		a.P.size_t = maxf(0.0,a.P.size_t-dt)
		if a.P.size_t<=0.0: set_size(a,1.0,"",0.0)
	for coil in coils:
		coil.life -= dt; coil.arc_t = maxf(0.0,coil.arc_t-dt); coil.pulse -= dt
		if coil.position.distance_to(Vector2(a.P.x,a.P.y))>COIL_RANGE: coil.arc_t = 0.0
		if coil.life>0.0 and coil.pulse<=0.0:
			coil.pulse = randf_range(0.25,0.65); pulse_coil(a,coil)
	coils = coils.filter(func(coil): return coil.life>0.0)
	if a.P.disguise_t>0.0 and a.P.disguise_t<=dt:break_disguise(a,false)
	else:a.P.disguise_t = maxf(0.0, a.P.disguise_t - dt)
	use_cd = maxf(0.0, use_cd - dt)
	for id in cooldowns.keys(): cooldowns[id] = maxf(0.0, float(cooldowns[id]) - dt)
	if firing and a.P.disguise_t > 0.0:
		break_disguise(a)
	grenade_throw_t = maxf(0.0, grenade_throw_t - dt)
	for grenade in grenades:
		grenade.t -= dt
		var old: Vector2 = grenade.position
		var move: Vector2 = grenade.velocity * dt
		var clear: float = a.ray_len(old.x, old.y, move.normalized().x, move.normalized().y, move.length() + 5.0)
		if clear < move.length() + 5.0: grenade.velocity = Vector2.ZERO
		else: grenade.position += move
		grenade.velocity *= exp(-2.0 * dt)
		if grenade.t <= 0.0:
			a.explode(grenade.position.x, grenade.position.y, Run.grenade_damage(), Run.grenade_radius(), Color("#7dff5a"), null, a.UNBOUND_SHOT, "beaker_land", &"chemical")
			a.poof(grenade.position.x, grenade.position.y, Color("#dff8ff"), 10, 160, 2)   # beaker glass
	grenades = grenades.filter(func(g): return g.t > 0.0)
	if pads.size() == 2:
		var player := Vector2(a.P.x, a.P.y)
		if not pads_armed:
			if player.distance_to(pads[0]) > 30 and player.distance_to(pads[1]) > 30: pads_armed = true
		else:
			for i in 2:
				if player.distance_to(pads[i]) > 24: continue
				var exit := pads[1-i]
				a.poof(player.x, player.y, Color("#b48bff"), 18, 120)
				a.P.x = exit.x; a.P.y = exit.y; a.P.inv = maxf(a.P.inv, 0.65)
				a.grapple.reset()
				a.poof(exit.x, exit.y, Color("#b48bff"), 18, 120); a.snd("blink")
				pads.clear(); pads_armed = false
				a.action_cooldown = a.ability_cooldown_max("teleport")   # the long wait starts once the trip is used
				cooldowns["teleport"] = a.action_cooldown
				break

## Teleport Pads (equipped ability): first press drops a pad, the second drops its partner; stepping on either pad warps
## to the other once, then the action cooldown starts. Pads left at wave end are cleared and cost nothing.
const TELEPORT_COOLDOWN := 14.0
func place_pad(a) -> bool:
	if a.state != "play" or use_cd > 0.0 or cooldown("teleport") > 0.0: return false
	var center := Vector2(a.P.x, a.P.y)
	if pads.size() == 2:
		a.add_num(center.x, center.y-52, "PADS READY", Color("#b48bff"), false); return false
	# Pad positions must remain safe destinations for the player's collision radius.
	if a.in_wall(center.x, center.y, a.P.r + 2.0): return false
	if pads.size() == 1 and center.distance_to(pads[0]) < 90.0:
		a.add_num(center.x, center.y-52, "MOVE FURTHER", Color("#b48bff"), false); return false
	pads.append(center); pads_armed = false; use_cd = 0.35; a.snd("blink")
	if pads.size() == 1: a.add_num(center.x, center.y-52, "PLACE SECOND PAD", Color("#b48bff"), false)
	return true

func cooldown(id: String) -> float: return float(cooldowns.get(id, 0.0))

func grenade_throw_progress() -> float:
	return lerpf(1.0, 0.4, grenade_throw_t / GRENADE_FOLLOW_THROUGH) if grenade_throw_t > 0.0 else -1.0

static func grenade_visual_position(grenade: Dictionary) -> Vector2:
	# The artwork flies above the ground position used for walls, shadow and blast.
	var progress := clampf(1.0 - grenade.t / GRENADE_FUSE, 0.0, 1.0)
	var release: Vector2 = grenade.release_offset
	var carry := Vector2(release.x * (1.0 - smoothstep(0.0, 0.3, progress)), release.y * (1.0 - progress * progress))
	return grenade.position + carry - Vector2(0, sin(progress * PI) * 26.0)

## Uses one owned kit ability (disguise, grenade, tesla coil, ...) if it is off cooldown.
func use_ability(a, id: String) -> bool:
	if a.state != "play" or use_cd > 0.0 or cooldown(id) > 0.0 or not Run.ABILITY_COOLDOWNS.has(id): return false
	var center := Vector2(a.P.x, a.P.y)
	use_cd = 0.35; cooldowns[id] = a.ability_cooldown_max(id)
	if id!="disguise":break_disguise(a)
	match id:
		"disguise":
			disguise_variant=randi_range(0,3) if disguise_variant<0 else (disguise_variant+randi_range(1,3))%4
			disguise_smoke(a)
			a.P.disguise_t = 4.0; a.grapple.reset(); a.P.melee_t = 0.0
			for enemy in a.enemies:
				if not enemy.dead and not enemy.ally and not enemy.civ: Enemy.Tactics.distracted(enemy, 0.0)
			a.add_num(center.x, center.y-105*a.P.size_scale, "NOTHING TO SEE HERE", Color("#9be6bf"), false)
		"grenade":
			grenade_throw_t = GRENADE_FOLLOW_THROUGH
			grenade_throw_aim = a.P.aim
			a._sync_villain()
			var hand: Vector2 = a.villain.rig.off_hand_global()
			grenades.append({"position":center, "velocity":Vector2.from_angle(grenade_throw_aim) * 560.0,
				"t":GRENADE_FUSE, "release_offset":hand - center})
			a.snd("throw")
		"shrink_pill":
			set_size(a,SHRINK_SCALE,id,PILL_DURATION); a.snd("shrink")
		"enlarge_pill":
			set_size(a,ENLARGE_SCALE,id,PILL_DURATION); a.snd("pick")
		"tesla_coil":
			coils.append({"position":center,"life":COIL_DURATION,"pulse":0.15,"arc_t":0.0,"seed":randf()*1000.0})
			a.snd("pick")
	return true

func set_size(a, scale_factor: float, effect: String, duration: float) -> void:
	a.P.size_t = duration; a.P.size_scale = scale_factor; a.P.size_effect = effect
	a.P.r = 11.0*scale_factor
	a.P.x = clampf(a.P.x,a.P.r+2,a.AW-a.P.r-2); a.P.y = clampf(a.P.y,a.P.r+2,a.AH-a.P.r-2)
	if not a.walls.is_empty(): a.collide_walls(a.P,a.P.r)
	a._sync_villain()

func pulse_coil(a, coil: Dictionary) -> void:
	var start: Vector2 = coil.position; var finish := Vector2(a.P.x,a.P.y)
	var delta := finish-start; var distance := delta.length()
	if distance<1.0 or distance>COIL_RANGE: return
	var direction := delta/distance
	if a.ray_len(start.x,start.y,direction.x,direction.y,distance)<distance-0.1: return
	coil.arc_t = 0.13
	if not Sfx.play_group("tesla_coil"): a.snd("zap")
	for enemy in a.enemies.duplicate():
		if not enemy.targetable() or enemy.civ: continue
		var at := Vector2(enemy.x,enemy.y)
		var closest := Geometry2D.get_closest_point_to_segment(at,start,finish)
		if closest.distance_to(at)<=enemy.r+8.0:
			a.hit(enemy,6.0+Run.D.dmg*0.35,{"element":"lightning","col":Color("#8beaff")})

func draw_ground(a, g: Node2D) -> void:
	for coil in coils:
		var at: Vector2 = coil.position
		g.draw_arc(at,COIL_RANGE,0.0,TAU,64,Color("#74cfff",0.12),1)
		g.draw_circle(at+Vector2(0,3),15,Color(0,0,0,0.25))
		g.draw_rect(Rect2(at+Vector2(-12,-3),Vector2(24,9)),Color("#343d4a"))
		g.draw_rect(Rect2(at+Vector2(-8,-24),Vector2(16,22)),Color("#795338"))
		for i in 5: g.draw_line(at+Vector2(-9,-21+i*4),at+Vector2(9,-21+i*4),Color("#d89a56"),2)
		g.draw_circle(at+Vector2(0,-28),9,Color("#abb6c7"))
		g.draw_line(at+Vector2(-6,-32),at+Vector2(5,-32),Color("#edf6ff"),2)
	for i in pads.size():
		var color := Color("#72d9ff") if i == 0 else Color("#bf88ff")
		var radius := 23.0 + sin(a.time*5.0)*2.0
		g.draw_circle(pads[i], 22.0, Color(color,0.13))
		g.draw_arc(pads[i],radius,0.0,TAU,32,color,3.0)
		g.draw_arc(pads[i],14.0,a.time,-PI+a.time,16,Color.WHITE,2.0)
		for n in 4:
			var d := Vector2.from_angle(n*PI/2.0)
			g.draw_line(pads[i]+d*27,pads[i]+d*33,color,3.0)
	for grenade in grenades:
		g.draw_arc(grenade.position, Run.grenade_radius(), 0.0, TAU, 36, Color("#7dff5a",0.25),1.0)

func draw_fx(a, g: Node2D) -> void:
	for coil in coils:
		if coil.arc_t<=0.0 or coil.position.distance_to(Vector2(a.P.x,a.P.y))>COIL_RANGE: continue
		var start: Vector2 = coil.position+Vector2(0,-28)
		var finish: Vector2 = a.villain.anchor("chest")
		var delta := finish-start
		var normal := delta.normalized().orthogonal()
		var previous := start
		for i in range(1,9):
			var f := i/8.0
			var jitter := sin(coil.seed+i*3.9+a.time*35)*12.0 if i<8 else 0.0
			var point := start+delta*f+normal*jitter
			g.draw_line(previous,point,Color("#4a9dff"),4)
			g.draw_line(previous,point,Color("#e8fbff"),1)
			previous = point
	for grenade in grenades:
		var point := grenade_visual_position(grenade)
		g.draw_circle(grenade.position, 5.0, Color(0,0,0,0.35))
		# A thrown beaker of volatile green compound, tumbling end over end.
		g.draw_set_transform(point, grenade.t * 14.0)
		g.draw_colored_polygon(PackedVector2Array([Vector2(-4,1),Vector2(4,1),Vector2(7,7),Vector2(-7,7)]), Color("#7dff5a"))
		g.draw_polyline(PackedVector2Array([Vector2(-2,-8),Vector2(-2,-2),Vector2(-7,7),Vector2(7,7),Vector2(2,-2),Vector2(2,-8)]), Color("#e8fbff"), 1.5)
		g.draw_rect(Rect2(-3,-10,6,3), Color("#9a6b44"))
		g.draw_set_transform(Vector2.ZERO)
		g.draw_circle(point,9.0,Color("#7dff5a",0.12 + 0.08*sin(grenade.t*30)))
	# Comic smoke curls cover the complete body during the outfit swap.
	for puff in smoke_puffs:
		var progress: float=puff.t/0.6
		var fade:=1.0-smoothstep(0.3,1.0,progress)
		var spread: float=(0.5+progress*0.7)*puff.size
		for i in 10:
			var angle:=float(i)*TAU/10.0
			var point: Vector2=puff.position+Vector2(cos(angle)*36,sin(angle)*36)*spread
			var radius: float=(23.0+float(i%3)*3.0)*puff.size*(0.8+progress*0.3)
			g.draw_circle(point,radius+2*puff.size,Color(Color("#625d7b"),fade))
			g.draw_circle(point,radius,Color(Color("#c9c5d8"),fade))
			g.draw_arc(point,radius*0.6,PI*1.05,PI*1.8,9,Color(Color("#f4edf9"),fade*0.8),2*puff.size)
