extends CharacterBody3D
## Baked illustrated baton cop: eight authored views, real ground-plane motion.
const ART:="res://art/noir-base-cop/"
const FEMALE_ART:="res://art/noir-female-base-cop/"
const DETECTIVE_ART:="res://art/noir-detective/"
const ACTIONS:=["walk","baton-hit","death-shot","death-collapse","death-poison","death-radiation","death-fire","death-electric"]
var art_root:=ART
var variant:="male"
var scene:Node3D
var sprite:MeshInstance3D
var views:Array=[]
var materials:Array[ShaderMaterial]=[]
var walks:Dictionary={}
var sector:=-1
var gait_time:=0.0
var actions:Dictionary={}
var active_action:=""
var action_time:=0.0
var action_contact_sent:=false
signal action_contact(action:String)
signal died(cause:String,at:Vector3)
var health:=3.0
var move_speed:=1.1
var attack_damage:=1.0
var dead:=false
var death_cause:=""
var death_time:=0.0
var impulse:=Vector3.ZERO
var attack_cooldown:=0.0
var statuses:Dictionary={}
var steer:=Vector3.ZERO
var steer_time:=0.0
var damage_enabled:=false
var poses:Dictionary={}
var status_fx:Node3D
var hit_flash_time:=0.0

func texture(path:String) -> Texture2D:
	if ResourceLoader.exists(path):return load(path)
	var image:=Image.load_from_file(path);assert(not image.is_empty(),"Missing cop art: "+path)
	return ImageTexture.create_from_image(image)

static func complete_variant(kind:String) -> bool:
	var folder:String=DETECTIVE_ART if kind=="detective" else FEMALE_ART if kind=="female" else ART
	if not FileAccess.file_exists(folder+"directions.json"):return false
	var metadata:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder+"directions.json"))
	if metadata.views.size()!=8:return false
	for view in metadata.views:
		for action in (["walk","run","backpedal","shoot","death-shot","death-collapse","death-poison","death-radiation","death-fire","death-electric"] if kind=="detective" else ACTIONS):
			if not FileAccess.file_exists(folder+view.folder+"/"+action+".json"):return false
	return true

func setup(owner_scene:Node3D,kind:="male") -> void:
	scene=owner_scene
	variant=kind;art_root=DETECTIVE_ART if kind=="detective" else FEMALE_ART if variant=="female" else ART
	var tuning:=preload("res://noir/combat_tuning.gd").opening()
	health=tuning.cop_health;move_speed=tuning.cop_speed*randf_range(.8,1.2);attack_damage=tuning.cop_damage
	collision_layer=2;collision_mask=3
	views=JSON.parse_string(FileAccess.get_file_as_string(art_root+"directions.json")).views
	var collider:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
	capsule.radius=.70;capsule.height=2.8;collider.shape=capsule;collider.position.y=1.4;add_child(collider)
	sprite=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(4.6,4.6)
	sprite.mesh=quad;sprite.position.y=2.07;add_child(sprite)
	for view in views:
		var material:ShaderMaterial=scene.ink_material(Color.WHITE,true)
		material.set_shader_parameter("albedo_map",texture(art_root+view.folder+"/body.png"))
		material.set_shader_parameter("normal_map",texture(art_root+view.folder+"/body_n.png"))
		material.set_shader_parameter("mapped_normals",true)
		material.set_shader_parameter("shadow_floor",0.0)
		material.set_shader_parameter("ink_edge_width",.015)
		material.set_shader_parameter("stable_turn_lighting",true)
		material.set_shader_parameter("resting_normal_a",texture(art_root+view.folder+"/body_n.png"))
		material.set_shader_parameter("resting_normal_b",texture(art_root+view.folder+"/body_n.png"))
		material.set_shader_parameter("resting_normal_y_limit",.60)
		materials.append(material)
		poses[view.name]={"body":material.get_shader_parameter("albedo_map"),"normal":material.get_shader_parameter("normal_map")}
		var path:String=art_root+view.folder+"/walk.json"
		if FileAccess.file_exists(path):
			var clip:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
			assert(clip.pose_sha256==view.source_sha256,"Cop walk belongs to a different pose revision")
			var frames:Array=[]
			for frame in clip.frames:frames.append({"body":texture(art_root+view.folder+"/"+frame.body),"normal":texture(art_root+view.folder+"/"+frame.normal)})
			walks[view.name]={"fps":clip.fps,"frames":frames}
		for action in ["baton-hit","shoot","run","backpedal","death-shot","death-collapse","death-poison","death-radiation","death-fire","death-electric"]:
			var action_path:String=art_root+view.folder+"/"+action+".json"
			if not FileAccess.file_exists(action_path):continue
			var clip:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(action_path))
			assert(clip.pose_sha256==view.source_sha256,"Cop action belongs to a different pose revision")
			var frames:Array=[]
			for frame in clip.frames:frames.append({"body":texture(art_root+view.folder+"/"+frame.body),"normal":texture(art_root+view.folder+"/"+frame.normal)})
			clip.frames=frames
			if not actions.has(action):actions[action]={}
			actions[action][view.name]=clip
	set_view(2)
	status_fx=preload("res://noir/enemy_status_fx.gd").new();add_child(status_fx);status_fx.setup(self)

func set_view(index:int) -> void:
	sector=posmod(index,views.size());sprite.material_override=materials[sector]

func animate(dt:float,direction:Vector3,moving:=true) -> void:
	if not active_action.is_empty():
		_animate_action(dt);return
	if direction.length_squared()>.01:
		var candidate:=posmod(roundi(atan2(direction.z,direction.x)/TAU*views.size()),views.size())
		if candidate!=sector:set_view(candidate)
	var view:Dictionary=views[sector];var material:ShaderMaterial=materials[sector]
	if moving and walks.has(view.name):
		gait_time+=dt;var clip:Dictionary=walks[view.name]
		var frame:Dictionary=clip.frames[posmod(int(gait_time*clip.fps),clip.frames.size())]
		material.set_shader_parameter("albedo_map",frame.body);material.set_shader_parameter("normal_map",frame.normal)
	else:
		material.set_shader_parameter("albedo_map",poses[view.name].body)
		material.set_shader_parameter("normal_map",poses[view.name].normal)

func walk(dt:float,direction:Vector3,speed:=1.1) -> void:
	if not active_action.is_empty():
		velocity=Vector3.ZERO;animate(dt,direction,false);return
	velocity=direction.normalized()*speed if direction.length_squared()>.01 else Vector3.ZERO
	move_and_slide();animate(dt,direction,velocity.length()>.1)

func begin_action(action:String) -> bool:
	if not active_action.is_empty() or not actions.has(action) or not actions[action].has(views[sector].name):return false
	active_action=action;action_time=0.0;action_contact_sent=false
	_animate_action(0.0)
	return true

func _animate_action(dt:float) -> void:
	var clip:Dictionary=actions[active_action][views[sector].name]
	action_time+=dt
	var frame_index:=mini(int(action_time*clip.fps),clip.frames.size()-1)
	var frame:Dictionary=clip.frames[frame_index]
	var material:ShaderMaterial=materials[sector]
	material.set_shader_parameter("stable_turn_lighting",false)
	_refresh_status_tint()
	material.set_shader_parameter("albedo_map",frame.body)
	material.set_shader_parameter("normal_map",frame.normal)
	var quad:QuadMesh=sprite.mesh
	quad.size=Vector2.ONE*float(clip.sprite_size);sprite.position.y=clip.center_y
	if not action_contact_sent and clip.impact_frame>=0 and frame_index>=clip.impact_frame:
		action_contact_sent=true;action_contact.emit(active_action)
	if action_time>=clip.frames.size()/float(clip.fps) and not active_action.begins_with("death-"):
		active_action="";quad.size=Vector2(4.6,4.6);sprite.position.y=2.07
		material.set_shader_parameter("stable_turn_lighting",true)
		animate(0.0,Vector3.ZERO,false)

func combat_art_ready() -> bool:
	for action in ["baton-hit","death-shot","death-collapse","death-poison","death-radiation","death-fire","death-electric"]:
		if not actions.has(action) or actions[action].size()!=views.size():return false
	return walks.size()==views.size()

static func death_action_for(cause:String) -> String:
	match cause:
		"poison":return "death-poison"
		"radiation":return "death-radiation"
		"fire":return "death-fire"
		"electric","lightning":return "death-electric"
		"exhaustion":return "death-collapse"
		_:return "death-shot"

func cancel_action() -> void:
	active_action="";action_time=0.0
	var quad:QuadMesh=sprite.mesh;quad.size=Vector2(4.6,4.6);sprite.position.y=2.07
	for material in materials:
		material.set_shader_parameter("status_amount",0.0)
		material.set_shader_parameter("stable_turn_lighting",true)

func take_damage(amount:float,direction:Vector3=Vector3.ZERO,cause:String="blaster",strength:float=1.0) -> bool:
	if not damage_enabled or dead or amount<=0:return false
	if health>amount:
		health-=amount;hit_flash_time=.065;return true
	var action:=death_action_for(cause)
	var death_sector:=sector
	var planar:=Vector3(direction.x,0,direction.z)
	if action=="death-shot" and planar.length_squared()>.001:
		# Select the authored fall orientation from the force, so the body is
		# thrown away from the shooter even when the cop was facing elsewhere.
		death_sector=scene.sector_for(-planar)
	if not actions.has(action) or not actions[action].has(views[death_sector].name):return false
	health=0;dead=true;death_cause=cause;death_time=0.0;hit_flash_time=.065;statuses.clear()
	cancel_action();set_view(death_sector);begin_action(action)
	collision_layer=0
	if action=="death-shot":
		impulse=planar.normalized()*clampf(3.8*strength,2.4,8.0)+Vector3.UP*5.3
	else:impulse=Vector3.ZERO;collision_mask=0
	died.emit(cause,global_position)
	return true

func apply_status(cause:String,damage_per_second:float,duration:float) -> void:
	if not damage_enabled or dead or damage_per_second<=0 or duration<=0:return
	if cause not in ["poison","radiation","fire","electric"]:return
	var previous:Dictionary=statuses.get(cause,{"damage_per_second":0.0,"remaining":0.0,"clock":0.0})
	previous.damage_per_second=maxf(previous.damage_per_second,damage_per_second)
	previous.remaining=maxf(previous.remaining,duration);statuses[cause]=previous

func receive_push(direction:Vector3,strength:float) -> void:
	if dead:return
	impulse=Vector3(direction.x,0,direction.z).normalized()*strength

func tick(dt:float,target:Vector3) -> void:
	hit_flash_time=maxf(0.0,hit_flash_time-dt)
	_refresh_status_tint()
	if dead:
		death_time+=dt
		if active_action=="death-shot" and (position.y>0 or impulse.y>0):
			impulse.y-=20.0*dt
			var collision:=move_and_collide(impulse*dt)
			if collision!=null:
				impulse=impulse.slide(collision.get_normal())
			if position.y<=0:position.y=0;impulse=Vector3.ZERO;collision_mask=0
		_animate_action(dt)
		return
	for cause in statuses.keys():
		var status:Dictionary=statuses[cause]
		var active_time:=minf(dt,status.remaining)
		status.remaining-=dt;status.clock+=active_time
		if status.clock>=.25 or status.remaining<=0:
			var damage:float=status.damage_per_second*status.clock;status.clock=0.0
			take_damage(damage,Vector3.ZERO,cause)
			if dead:return
		if status.remaining<=0:statuses.erase(cause)
	_tick_behavior(dt,target)

func _tick_behavior(dt:float,target:Vector3) -> void:
	attack_cooldown=maxf(0.0,attack_cooldown-dt)
	if not active_action.is_empty():_animate_action(dt);return
	var delta:=target-global_position;delta.y=0
	if delta.length()<1.65 and attack_cooldown<=0:
		set_view(scene.sector_for(delta));animate(0.0,delta,false)
		if begin_action("baton-hit"):attack_cooldown=1.25;return
	steer_time=maxf(0.0,steer_time-dt)
	var direction:=delta.normalized()
	if steer_time>0:direction=steer
	elif not _route_clear(direction,1.35):
		for angle in [PI/4,-PI/4,PI/2,-PI/2]:
			var candidate:=direction.rotated(Vector3.UP,angle)
			if _route_clear(candidate,1.35):steer=candidate;direction=candidate;steer_time=.45;break
	velocity=direction*move_speed+impulse;impulse=impulse.move_toward(Vector3.ZERO,dt*14.0)
	move_and_slide();position.x=clampf(position.x,-scene.ARENA_HALF_WIDTH,scene.ARENA_HALF_WIDTH);position.z=clampf(position.z,scene.ARENA_Z_MIN,scene.ARENA_Z_MAX)
	animate(dt,direction,velocity.length()>.1)

func _route_clear(direction:Vector3,distance:float) -> bool:
	var from:=global_position+Vector3.UP*1.0
	var query:=PhysicsRayQueryParameters3D.create(from,from+direction*distance)
	query.exclude=[get_rid(),scene.player.get_rid()];query.collision_mask=1
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _refresh_status_tint() -> void:
	var poison_death:bool=dead and active_action=="death-poison"
	var green:bool=statuses.has("poison") or statuses.has("radiation") or poison_death
	var color:=Color(.58,1,.18) if green else Color(.5,.85,1) if statuses.has("electric") else Color(1,.5,.2)
	var amount:float=minf(action_time/.2,1.0) if poison_death else .22 if not statuses.is_empty() else 0.0
	for material in materials:
		material.set_shader_parameter("status_tint",color);material.set_shader_parameter("status_amount",amount)
		material.set_shader_parameter("hit_flash",hit_flash_time/.065)

func _exit_tree() -> void:
	if is_instance_valid(scene):
		for material in materials:scene.materials.erase(material)
