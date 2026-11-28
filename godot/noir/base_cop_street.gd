extends "res://noir/ready_street.gd"
## Separate asset preview; keeps the scientist's isolated control test intact.
var cop:CharacterBody3D
var patrol_time:=0.0
var enemies:Array=[]
var combat_enabled:=false
var player_health:=30
var player_invulnerability:=0.0
var spawn_clock:=0.0
var ammo_status:=""
var shot_power:=1.0
var kills:=0
var tuning:Dictionary={}
var female_available:=false
var spawn_variant_index:=0
func _ready() -> void:
	tuning=preload("res://noir/combat_tuning.gd").opening()
	super._ready()
	cop=preload("res://noir/base_cop_actor.gd").new();add_child(cop);cop.position=Vector3(2,0,-1)
	female_available=preload("res://noir/base_cop_actor.gd").complete_variant("female")
	cop.setup(self,initial_cop_variant())
	enemies.append(cop);_connect_cop(cop)
	combat_enabled=cop.combat_art_ready()
	cop.damage_enabled=combat_enabled
	get_window().title="The Doctor — Base Cop Combat" if combat_enabled else "The Doctor — Base Cop Animation Preview"
	status.get_parent().get_child(0).text="THE DOCTOR / BASE COP COMBAT TEST" if combat_enabled else "THE DOCTOR / BASE COP ANIMATION PREVIEW"
func initial_cop_variant() -> String:
	return "female" if female_available else "male"
func _physics_process(dt:float) -> void:
	if player_health<=0:
		status.text="DEFEATED / R to restart the test";return
	super._physics_process(dt)
	player_invulnerability=maxf(0.0,player_invulnerability-dt)
	if not combat_enabled and is_instance_valid(cop):
		patrol_time+=dt
		var direction:=sector_vector(int(patrol_time/1.5)%8)
		cop.walk(dt,direction)
		status.text+="\nCOP PREVIEW / combat art still incomplete"
		return
	for enemy in enemies:
		enemy.tick(dt,player.global_position)
		if enemy.dead and enemy.death_time>4.5:enemy.queue_free()
	enemies=enemies.filter(func(enemy):return is_instance_valid(enemy) and not enemy.is_queued_for_deletion())
	spawn_clock=maxf(0.0,spawn_clock-dt)
	var alive:int=enemies.filter(func(enemy):return not enemy.dead).size()
	if alive<3 and spawn_clock<=0:
		_spawn_cop();spawn_clock=.8
	status.text+="\nHP %d / %d KOs / AMMO %s / F9 power %.1fx\n5 poison / 6 radiation / 7 fire / 8 electric / 9 normal"%[player_health,kills,ammo_status.to_upper() if not ammo_status.is_empty() else "BLASTER",shot_power]

func _connect_cop(enemy:CharacterBody3D) -> void:
	enemy.action_contact.connect(func(action):
		if action!="baton-hit" or enemy.dead:return
		var delta:Vector3=player.global_position-enemy.global_position;delta.y=0
		if delta.length()>1.95 or delta.normalized().dot(sector_vector(enemy.sector))<.3:return
		var from:Vector3=enemy.global_position+Vector3.UP*SHOT_HEIGHT
		var query:=PhysicsRayQueryParameters3D.create(from,player.global_position+Vector3.UP*SHOT_HEIGHT)
		query.exclude=[enemy.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider==player:_take_player_damage(int(enemy.attack_damage)))
	enemy.died.connect(func(_cause,_at):
		kills+=1
		if rig.has_method("on_enemy_downed"):rig.on_enemy_downed())

func _spawn_cop() -> void:
	for offset in [Vector3(6,0,-2),Vector3(-6,0,-2),Vector3(8,0,3),Vector3(-8,0,3),Vector3(0,0,-6),Vector3(0,0,6)]:
		var point:Vector3=player.global_position+offset
		point.x=clampf(point.x,-ARENA_HALF_WIDTH+.8,ARENA_HALF_WIDTH-.8);point.z=clampf(point.z,ARENA_Z_MIN+.5,ARENA_Z_MAX-.5)
		if point.distance_to(player.global_position)<5.5:continue
		var close:=false
		for enemy in enemies:
			if not enemy.dead and enemy.global_position.distance_to(point)<4.5:close=true;break
		if close:continue
		var query:=PhysicsShapeQueryParameters3D.new();var shape:=SphereShape3D.new();shape.radius=.6
		query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP);query.collision_mask=1
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():continue
		var enemy:=preload("res://noir/base_cop_actor.gd").new();add_child(enemy);enemy.position=point
		enemy.setup(self,"female" if female_available and spawn_variant_index%2==1 else "male")
		spawn_variant_index+=1
		enemy.damage_enabled=combat_enabled
		enemies.append(enemy);_connect_cop(enemy);return

func player_movement_mask(phasing:bool) -> int:
	return 1 if phasing or not combat_enabled else 3

func limit_illustrated_depth(point:Vector3,desired:float) -> float:
	var distance:float=camera.global_position.z-point.z
	if distance<=.01:return 1.0
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.dead:continue
		# Keep the entire illustrated torso on the same side of a nearby
		# enemy card as the feet. The gun's local depth allowance must never
		# move only half the scientist behind a cop standing behind him.
		if absf(enemy.global_position.x-point.x)>3.0:continue
		if enemy.global_position.z>=point.z:continue
		var available:float=(camera.global_position.z-(enemy.global_position.z+.08))/distance
		desired=minf(desired,maxf(1.0,available))
	return desired

func _take_player_damage(amount:int) -> void:
	if player_invulnerability>0 or dash_t>0 or not combat_enabled:return
	player_health=maxi(0,player_health-amount);player_invulnerability=tuning.invulnerability
	if rig.has_method("on_hit"):rig.on_hit()

func shot_interval() -> float:return tuning.fire_interval

func projectile_stats() -> Dictionary:
	return {"damage":tuning.damage*shot_power,"strength":sqrt(shot_power),"status":ammo_status}

func additional_glows() -> Array:
	var result:Array=[]
	for enemy in enemies:
		if not is_instance_valid(enemy):continue
		if enemy.statuses.has("fire") or (enemy.dead and enemy.death_cause=="fire" and enemy.death_time<.6):
			result.append({"position":enemy.global_position+Vector3.UP*1.5,"energy":.8})
	return result

func _emit_push(direction:Vector3) -> void:
	super._emit_push(direction)
	if not combat_enabled:return
	for enemy in enemies:
		var delta:Vector3=enemy.global_position-player.global_position;delta.y=0
		if delta.length()<4.8 and delta.normalized().dot(direction)>.45:enemy.receive_push(delta,10.0)

func _unhandled_key_input(event:InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.keycode>=KEY_5 and event.keycode<=KEY_9:
			ammo_status=["poison","radiation","fire","electric",""][event.keycode-KEY_5];return
		if event.keycode==KEY_F9:
			# The weak test setting lets a status tick kill the target, so its
			# reviewed death can be inspected without changing the normal gun.
			var powers:=[1.0,3.0,6.0,.1]
			shot_power=powers[(powers.find(shot_power)+1)%powers.size()];return
		if event.keycode==KEY_R and player_health<=0:get_tree().reload_current_scene();return
	super._unhandled_key_input(event)
