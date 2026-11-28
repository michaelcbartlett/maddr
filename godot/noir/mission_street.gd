extends "res://noir/base_cop_street.gd"
signal defeated
signal wave_changed(number:int)
signal wave_cleared
var wave:=1
var wave_left:=45.0
var defeat_sent:=false
var enemy_shots:Array=[]
var spawn_count:=0
var scrap:=0
var pickups:Array=[]
var awaiting_purchase:=false
var module_levels:Dictionary={}
var catalog:Dictionary=preload("res://noir/depot_catalog.json").data

func _ready() -> void:
	super._ready()
	status.get_parent().hide()
	get_window().title="The Diabolical Doctor"

func _physics_process(dt:float) -> void:
	if awaiting_purchase:return
	if player_health<=0:
		if not defeat_sent:defeat_sent=true;defeated.emit()
		return
	super._physics_process(dt)
	_update_enemy_shots(dt)
	if player_health<=0:return
	_update_scrap(dt)
	wave_left=maxf(0.0,wave_left-dt)
	if wave_left<=0:finish_wave()

func _connect_cop(enemy:CharacterBody3D) -> void:
	super._connect_cop(enemy)
	enemy.died.connect(func(_cause,at):
		var spec:Dictionary=Run.ET.det if enemy.variant=="detective" else Run.ET.cop
		drop_scrap(at,maxi(1,int(spec.scrap))))
	if enemy.has_signal("revolver_fired"):enemy.revolver_fired.connect(_revolver_shot)

func is_playing() -> bool:return not awaiting_purchase and player_health>0

func drop_scrap(at:Vector3,value:int) -> void:
	if awaiting_purchase or value<=0:return
	var count:int=mini(value,4)
	for i in count:
		var pickup:=preload("res://noir/scrap_pickup.gd").new()
		pickup.value=value/count+(1 if i<value%count else 0)
		add_child(pickup);pickup.position=Vector3(clampf(at.x,-ARENA_HALF_WIDTH,ARENA_HALF_WIDTH),0,clampf(at.z,ARENA_Z_MIN,ARENA_Z_MAX))
		pickup.velocity=Vector3(randf_range(-1,1),0,randf_range(-1,1))
		pickups.append(pickup)

func _collect_scrap(pickup:Node3D) -> void:
	if pickup.collected:return
	pickup.collected=true;scrap+=pickup.value;pickup.queue_free()

func _update_scrap(dt:float) -> void:
	for pickup in pickups:
		if pickup.advance(dt,player.position):_collect_scrap(pickup)
		else:
			pickup.position.x=clampf(pickup.position.x,-ARENA_HALF_WIDTH,ARENA_HALF_WIDTH)
			pickup.position.z=clampf(pickup.position.z,ARENA_Z_MIN,ARENA_Z_MAX)
	pickups=pickups.filter(func(pickup):return not pickup.collected)

func finish_wave() -> void:
	if awaiting_purchase or player_health<=0:return
	awaiting_purchase=true;wave_left=0.0
	for pickup in pickups:_collect_scrap(pickup)
	pickups.clear()
	# No enemy or lingering projectile can hit the next wave's opening frame.
	for enemy in enemies:enemy.queue_free()
	enemies.clear()
	for collection in [enemy_shots,projectiles,waves]:
		for entry in collection:entry.node.queue_free()
		collection.clear()
	shove_pending=false
	wave_cleared.emit()

func start_next_wave() -> void:
	if not awaiting_purchase:return
	wave+=1;wave_left=45.0;awaiting_purchase=false
	spawn_clock=.8;player_invulnerability=maxf(player_invulnerability,.5)
	wave_changed.emit(wave)

func module_price(id:String) -> int:
	for module in catalog.modules:
		if module.id==id:return int(module.price)*(1+int(module_levels.get(id,0)))
	return 0

func buy_module(id:String) -> bool:
	if not awaiting_purchase:return false
	if id=="repair":
		if player_health>=30 or scrap<int(catalog.repair.price):return false
		scrap-=int(catalog.repair.price);player_health=mini(30,player_health+int(catalog.repair.health));return true
	for module in catalog.modules:
		if module.id!=id:continue
		var level:int=module_levels.get(id,0);var price:=module_price(id)
		if level>=int(module.max_level) or scrap<price:return false
		scrap-=price;module_levels[id]=level+1
		rig.set(module.rig_property,level+1);rig.rebuild();rig.update(0.0,facing,sector_vector(sector));return true
	return false

func module_multiplier(effect:String) -> float:
	var result:=1.0
	for module in catalog.modules:
		if module.effect==effect:result+=float(module.per_level)*int(module_levels.get(module.id,0))
	return result

func shot_interval() -> float:return super.shot_interval()/module_multiplier("fire_rate")

func projectile_stats() -> Dictionary:
	var stats:=super.projectile_stats()
	stats.damage*=module_multiplier("damage");stats.strength*=module_multiplier("strength")
	return stats

func _spawn_cop() -> void:
	var before:=enemies.size()
	super._spawn_cop()
	if enemies.size()==before:return
	spawn_count+=1
	var enemy:CharacterBody3D=enemies.back()
	if spawn_count%3==0 and preload("res://noir/base_cop_actor.gd").complete_variant("detective"):
		var point:Vector3=enemy.position
		enemies.erase(enemy);enemy.queue_free()
		enemy=preload("res://noir/detective_actor.gd").new();add_child(enemy);enemy.position=point
		enemy.setup(self);enemy.damage_enabled=true;enemies.append(enemy);_connect_cop(enemy)
	var spec:Dictionary=Run.ET.det if enemy.variant=="detective" else Run.ET.cop
	enemy.health=(float(spec.hp)+float(spec.get("hp_wave",0))*(wave-1))*Run.tier("hp",1)

func _revolver_shot(origin:Vector3,direction:Vector3,damage:float) -> void:
	var node:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=.055;sphere.height=.11
	node.mesh=sphere
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color("ff2727");material.emission_enabled=true;material.emission=Color.RED
	node.material_override=material;add_child(node);node.position=origin
	enemy_shots.append({"node":node,"direction":direction,"damage":damage,"life":3.0})

func _update_enemy_shots(dt:float) -> void:
	for shot in enemy_shots:
		var from:Vector3=shot.node.position
		var to:Vector3=from+shot.direction*400.0*(3.6/210.0)*dt
		var query:=PhysicsRayQueryParameters3D.create(from,to);query.collision_mask=1
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():to=hit.position;shot.life=0.0
		if Geometry3D.get_closest_point_to_segment(player.global_position+Vector3.UP*SHOT_HEIGHT,from,to).distance_to(player.global_position+Vector3.UP*SHOT_HEIGHT)<.45:
			_take_player_damage(int(shot.damage));shot.life=0.0
		shot.node.position=to;shot.life-=dt
		if shot.life<=0:shot.node.queue_free()
	enemy_shots=enemy_shots.filter(func(shot):return shot.life>0)

func _unhandled_key_input(event:InputEvent) -> void:
	# Debug part/status hotkeys belong to the art previews; gameplay uses purchases.
	pass
