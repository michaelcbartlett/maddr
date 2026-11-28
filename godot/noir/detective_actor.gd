extends "res://noir/base_cop_actor.gd"
## Revolver marksman: original game's ranges, aim delay, flee limit and cooldown.
signal revolver_fired(origin:Vector3,direction:Vector3,damage:float)
var phase:=""
var phase_left:=0.0
var flee_rest:=0.0
var shoot_cd:=1.2
var pinned_time:=0.0
var gait_action:="walk"
const UNITS:=3.6/210.0

func setup(owner_scene:Node3D,_kind:="detective") -> void:
	super.setup(owner_scene,"detective")
	var spec:Dictionary=Run.ET.det
	health=float(spec.hp)*Run.tier("hp",1)
	move_speed=float(spec.spd)*Run.tier("speed",1)*UNITS*randf_range(.8,1.2)
	attack_damage=float(spec.dmg)*Run.tier("dmg",1)
	action_contact.connect(func(action):
		if action=="shoot" and not dead:
			_fire_revolver();shoot_cd=randf_range(1.4,2.0))

func combat_art_ready() -> bool:return complete_variant("detective")

func _clear_target(target:Vector3) -> bool:
	var origin:Vector3=global_position+Vector3.UP*scene.SHOT_HEIGHT
	var query:=PhysicsRayQueryParameters3D.create(origin,target+Vector3.UP*scene.SHOT_HEIGHT)
	query.exclude=[get_rid()];query.collision_mask=1
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _fire_revolver() -> void:
	var heading:Vector3=scene.sector_vector(sector)
	var muzzle:Vector3=global_position+Vector3.UP*scene.SHOT_HEIGHT+heading*.85
	var target:Vector3=scene.player.global_position+Vector3.UP*scene.SHOT_HEIGHT
	var query:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*scene.SHOT_HEIGHT,muzzle)
	query.exclude=[get_rid()];query.collision_mask=1
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():return
	if not _clear_target(scene.player.global_position):return
	revolver_fired.emit(muzzle,(target-muzzle).normalized(),attack_damage)

func _gait(dt:float,direction:Vector3,action:String) -> void:
	var view:String=views[sector].name
	if not actions.has(action) or not actions[action].has(view):animate(dt,direction,true);return
	gait_time+=dt
	var clip:Dictionary=actions[action][view]
	var frame:Dictionary=clip.frames[posmod(int(gait_time*clip.fps),clip.frames.size())]
	var material:ShaderMaterial=materials[sector]
	material.set_shader_parameter("albedo_map",frame.body);material.set_shader_parameter("normal_map",frame.normal)
	var quad:QuadMesh=sprite.mesh;quad.size=Vector2.ONE*float(clip.sprite_size);sprite.position.y=clip.center_y

func _retreat_direction(away:Vector3) -> Vector3:
	var best:=Vector3.ZERO;var score:=-INF
	for i in 16:
		var heading:=Vector3(cos(TAU*i/16.0),0,sin(TAU*i/16.0))
		if heading.dot(away)<-.3:continue
		var point:=global_position+heading*1.5
		if absf(point.x)>scene.ARENA_HALF_WIDTH-.8 or point.z<scene.ARENA_Z_MIN+.8 or point.z>scene.ARENA_Z_MAX-.8:continue
		if not _route_clear(heading,1.5):continue
		var value:float=heading.dot(away)
		if value>score:score=value;best=heading
	return best

func _tick_behavior(dt:float,target:Vector3) -> void:
	flee_rest=maxf(0.0,flee_rest-dt);shoot_cd=maxf(0.0,shoot_cd-dt)
	if not active_action.is_empty():_animate_action(dt);return
	var delta:=target-global_position;delta.y=0
	var distance:=delta.length();var toward:=delta.normalized()
	if phase=="flee":
		phase_left-=dt
		var heading:=_retreat_direction(-toward)
		var before:=position
		velocity=heading*move_speed*1.35+impulse;impulse=impulse.move_toward(Vector3.ZERO,dt*14.0);move_and_slide()
		position.x=clampf(position.x,-scene.ARENA_HALF_WIDTH,scene.ARENA_HALF_WIDTH);position.z=clampf(position.z,scene.ARENA_Z_MIN,scene.ARENA_Z_MAX)
		pinned_time=pinned_time+dt if position.distance_to(before)<move_speed*dt*.15 else 0.0
		set_view(scene.sector_for(heading if heading.length_squared()>.01 else toward));_gait(dt,heading,"run")
		if pinned_time>.55:
			phase="";flee_rest=1.1;set_view(scene.sector_for(toward));begin_action("shoot");shoot_cd=1.8
		elif distance>235.0*UNITS or phase_left<=0:
			phase="";flee_rest=1.1;shoot_cd=maxf(shoot_cd,.7)
		return
	if distance<115.0*UNITS and flee_rest<=0:
		phase="flee";phase_left=2.2;pinned_time=0.0;return
	var clear:=_clear_target(target)
	set_view(scene.sector_for(toward))
	if shoot_cd<=.38 and clear and distance<380.0*UNITS:
		begin_action("shoot");return
	var heading:=Vector3.ZERO;var speed:=move_speed
	if not clear or distance>275.0*UNITS:
		heading=toward
		if not _route_clear(heading,1.35):heading=_retreat_direction(toward)
	elif distance<185.0*UNITS:heading=_retreat_direction(-toward);speed*=.6
	velocity=heading*speed+impulse;impulse=impulse.move_toward(Vector3.ZERO,dt*14.0)
	move_and_slide();position.x=clampf(position.x,-scene.ARENA_HALF_WIDTH,scene.ARENA_HALF_WIDTH);position.z=clampf(position.z,scene.ARENA_Z_MIN,scene.ARENA_Z_MAX)
	if heading.length_squared()>.01:
		if heading.dot(toward)<0:_gait(dt,toward,"backpedal")
		else:animate(dt,toward,true)
	else:animate(dt,toward,false)
