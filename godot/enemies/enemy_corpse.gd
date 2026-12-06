extends Node2D
## Plays an enemy's death animation where it fell, lies there briefly, then fades.
## Ebola corpses are contagious only while this same visible node exists.
## Modes: "" normal, "poison" / "melt" / "burnt" (own animation where drawn), "sick" (green tint), "vaporize" (burns away fast), "shatter" (frozen: bursts into ice).
const MAX_LIVE := 40
static var live := 0
var sheet: Dictionary
var face := 1
var mode := ""
var t := 0.0
var hold := 2.6
var lift := 0.0
var shards: Array = []
var vehicle_angle := 0.0
var vehicle_kind := ""
var arena: Node
var infection_dps := 0.0
var infection_radius := 20.0
var state := "death"
var fps := 11.0
var frames := 4
var launch_velocity := Vector2.ZERO
var launch_height := 0.0
var launch_vertical_speed := 0.0
var launched := false
var landed := false
var landed_at:=-1.0
var launch_meta: Dictionary={}
var hole_radius := 0.0
var hole_center := Vector2.ZERO
var hole_centers := {}
var hole_open := false
var opened_at := -1.0
var smoke_t := 0.0

## A lethal beam burns through the chest. Uses the dedicated `death_laser` clip when the enemy has one
## (the body reacts to the hit instead of being knocked away); the hole opens on its impact frame.
func burn_hole(radius: float) -> void:
	hole_radius=radius
	if sheet.get("frames",{}).has("death_laser"):
		launched=false;launch_meta={};launch_velocity=Vector2.ZERO
		state="death_laser"
		var meta: Dictionary=EnemySheets.EditedArt.clip(sheet.kind,state).get("metadata",{})
		if not meta.is_empty():
			fps=float(meta.get("fps",fps));frames=int(meta.get("frame_count",frames))
			hold=maxf(hold,frames/fps+1.4)
	var effect := ShaderMaterial.new()
	effect.shader=preload("res://enemies/beam_hole.gdshader")
	effect.set_shader_parameter("hole_radius",radius)
	effect.set_shader_parameter("seed",randf()*100.0)
	material=effect

## The chest comes from the clip's tracked per-frame anchor (tools/pixelstudio/track_chest.py); clips
## without one fall back to the middle of the drawn body, 45% of the way down.
func _position_hole(draw_state: String, frame: int, at: Vector2) -> void:
	var meta: Dictionary=EnemySheets.EditedArt.clip(sheet.kind,draw_state).get("metadata",{})
	var is_open: bool=frame>=int(meta.get("impact_frame",0))
	if is_open and opened_at<0.0: opened_at=t
	hole_open=is_open
	var key := draw_state+str(frame)
	if not hole_centers.has(key):
		if meta.get("chest_tracked",false):
			var chest: Vector2=EnemySheets.anchor(sheet,draw_state,frame,"chest")
			hole_centers[key]=Vector2(chest.x*face,chest.y)
		else:
			var region: Rect2=EnemySheets.frame(sheet,draw_state,frame)
			var bounds: Rect2i=sheet.albedo.get_region(Rect2i(region)).get_used_rect()
			var point := Vector2(bounds.position)+Vector2(bounds.size)*Vector2(0.5,0.45)
			var origin := EnemySheets.frame_origin(sheet,draw_state)
			var density:=EnemySheets.frame_density(sheet,draw_state)
			hole_centers[key]=Vector2((point.x-origin.x)*face,point.y-origin.y)/density
	hole_center=at+hole_centers[key]
	material.set_shader_parameter("hole_center",hole_center)
	material.set_shader_parameter("opened",1.0 if is_open else 0.0)
	material.set_shader_parameter("glow",maxf(0.0,1.0-(t-opened_at)/0.9) if is_open else 1.0)

func launch(velocity: Vector2) -> void:
	launched=true; launch_velocity=velocity; launch_vertical_speed=190.0
	if sheet.get("frames",{}).has("death_launch"):
		state="death_launch";launch_meta=EnemySheets.EditedArt.clip(sheet.kind,state).get("metadata",{})
		frames=int(launch_meta.get("frame_count",frames));fps=float(launch_meta.get("fps",fps))
	# Keep the silhouette facing the attacker while it is knocked away.
	if absf(velocity.x)>1.0: face=-1 if velocity.x>0.0 else 1

func _update_launch(dt: float) -> void:
	if not launched: return
	# Exact exponential drag, subdivided for wall collision at any frame rate.
	var left := dt
	while left>0.00001:
		var step := minf(left,1.0/120.0);left-=step
		var drag := 7.0 if landed else 3.0
		var end := position+launch_velocity*((1.0-exp(-drag*step))/drag)
		if is_instance_valid(arena):
			var contact: Dictionary=arena._projectile_wall_hit(position,end,7.0)
			if not contact.is_empty():
				end=position.lerp(end,maxf(0.0,float(contact.fraction)-0.01));launch_velocity=Vector2.ZERO
		position=end;launch_velocity*=exp(-drag*step)
		if not landed:
			launch_height+=launch_vertical_speed*step-0.5*760.0*step*step
			launch_vertical_speed-=760.0*step
			if launch_height<=0.0 and launch_vertical_speed<0.0:
				launch_height=0.0;landed=true
				landed_at=t
				if is_instance_valid(arena):arena.poof(position.x,position.y,Color("#8a8190"),5,45.0,2.0)

func setup(s: Dictionary, f: int, pos: Vector2, m: String, boss: bool, air := 0.0) -> void:
	sheet = s; face = f; position = pos; mode = m; lift = air
	if boss: hold = 6.0
	state = "death_" + mode if sheet.frames.has("death_" + mode) else "death"
	var meta: Dictionary = EnemySheets.EditedArt.clip(sheet.kind, state).get("metadata", {})
	if meta.get("native", false):
		fps = float(meta.fps); frames = int(meta.frame_count)
		hold = maxf(hold, frames / fps + 1.4)
	if mode == "vaporize": hold = 0.3
	if mode == "shatter":
		for k in 14:
			var a := randf() * TAU
			shards.append({"p": Vector2(randf_range(-8, 8), sheet.foot - randf_range(4, 40)), "v": Vector2(cos(a), sin(a) - 0.6) * randf_range(40, 120), "s": randi_range(1, 3)})

func _enter_tree() -> void: live += 1; add_to_group("enemy_corpses")
func _exit_tree() -> void: live -= 1

func _process(dt: float) -> void:
	t += dt; lift = maxf(0.0, lift - dt * 200.0)
	_update_launch(dt)
	if hole_radius>0.0 and hole_open and t-opened_at<1.3 and is_instance_valid(arena):
		smoke_t-=dt
		if smoke_t<=0.0:
			smoke_t=0.09
			arena.part(position.x+hole_center.x,position.y+hole_center.y,0.0,-22.0,0.4,Color("#6d6265"),2.0)
	for s in shards: s.v.y += 260.0 * dt; s.p += s.v * dt
	if t >= hold + 0.6: queue_free(); return
	spread_infection()
	queue_redraw()

func spread_infection() -> void:
	if infection_dps <= 0.0 or t >= hold+0.6 or is_queued_for_deletion() or not is_inside_tree(): return
	if not is_instance_valid(arena) or arena.state != "play": return
	for enemy in arena.enemies:
		if enemy.dead or enemy.ally or enemy.civ or enemy.fly or enemy.damage_taken("poison") <= 0.0: continue
		var point := Vector2(enemy.x,enemy.y)
		var previous := Vector2(enemy.px,enemy.py)
		if preload("res://game/shot_geometry.gd").circle_fraction(previous,point,position,infection_radius+enemy.r) < 0.0: continue
		if not arena.nav.clear_segment(position,point,0.0): continue
		arena.infect_ebola(enemy,infection_dps)

func _draw() -> void:
	var alpha := clampf((hold + 0.6 - t) / 0.6, 0.0, 1.0)
	if vehicle_kind != "":
		preload("res://enemies/vehicle_view.gd").draw(self,vehicle_kind,Vector2.from_angle(vehicle_angle),Vector2.ZERO,0.0,Color("#718180",0.25),alpha,true)
		return
	var at := Vector2(0, sheet.foot - lift - launch_height)
	if infection_dps > 0.0:
		draw_circle(Vector2.ZERO,infection_radius,Color(0.45,0.5,0.06,0.15*alpha))
		draw_arc(Vector2.ZERO,infection_radius,0,TAU,24,Color(0.78,0.85,0.2,0.45*alpha),1.0)
		for i in 3:
			var point := Vector2.from_angle(i*TAU/3.0+t*0.6)*(infection_radius-4.0)
			draw_circle(point,1.5,Color(0.85,0.92,0.3,alpha*0.8))
	if sheet.family == "vehicle":
		draw_set_transform(Vector2.ZERO, vehicle_angle)
		at = Vector2(0, 23)
	if mode == "shatter":
		if t < 0.08: EnemyView.draw_sprite(self, sheet, "frozen", 0, at, face, Color("#9ef0ff", 0.5))
		for s in shards:
			var a2 := clampf(1.0 - t / 0.9, 0.0, 1.0)
			if a2 > 0.0: draw_rect(Rect2(s.p.round(), Vector2(s.s, s.s)), Color("#bff4ff", a2))
		return
	var death_time := maxf(0.0,t-0.12)*2.5 if launched else t
	var fi := mini(frames - 1, int(death_time * fps)+int(frames*0.15 if launched else 0.0))
	if not launch_meta.is_empty():
		if not landed:fi=mini(int(launch_meta.launch_air_frame),int(t*float(launch_meta.launch_recoil_fps)))
		else:fi=mini(frames-1,int(launch_meta.launch_land_frame)+int(maxf(0.0,t-landed_at)*float(launch_meta.launch_land_fps)))
	var tint := Color(0, 0, 0, 0)
	match mode:
		"melt": tint = Color("#a3ff38",minf(0.6,t*1.5))
		"sick": tint = Color("#8fdc3a", 0.4)
		"ebola": tint = Color("#c7da3a",0.55)
		"vaporize": tint = Color("#ff4a2a", clampf(0.5 + t * 2.0, 0.0, 1.0)); alpha = clampf(1.0 - t / (hold + 0.3), 0.0, 1.0)
	if fi < 3 or t < 0.3:
		pass
	var use_hurt: bool=launched and launch_meta.is_empty() and t<0.12 and sheet.frames.has("hurt")
	if hole_radius>0.0:_position_hole("hurt" if use_hurt else state,0 if use_hurt else fi,at)
	if use_hurt:
		EnemyView.draw_sprite(self,sheet,"hurt",0,at,face,tint,alpha)
	else:
		EnemyView.draw_sprite(self, sheet, state, fi, at, face, tint, alpha)
