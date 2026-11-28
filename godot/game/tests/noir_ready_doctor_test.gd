extends SceneTree
var failures:=0
var checks:=0
func check(value:bool,label:String) -> void:
	checks+=1
	if not value:failures+=1;push_error(label)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var turn=load("res://noir/micro_turn_player.gd").new()
	var bank:Dictionary={"east>southeast":{"fps":15,"frames":[{"pose":12},{"pose":24},{"pose":36}]}}
	check(turn.begin("east","southeast",bank),"reviewed adjacent turn starts")
	check(turn.advance(.01).pose==12,"forward turn starts at first intermediate drawing")
	check(turn.advance(.07).pose==24,"turn progresses at character animation rate")
	check(turn.advance(.2).is_empty(),"micro-turn completes without holding a stale intermediate")
	check(turn.begin("southeast","east",bank),"same drawings support opposite turn")
	check(turn.advance(.01).pose==36,"reverse turn starts at last intermediate drawing")
	check(not turn.begin("east","west",bank),"unreviewed large turn is not fabricated")
	var scene=load("res://noir/ready_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	var rig=scene.rig
	check(rig.metadata.views.size()==8,"eight complete authored facings")
	check(rig.clips.size()==8,"every facing has a reviewed walk")
	check(rig.runs.size()==8,"every facing has a reviewed run")
	check(rig.pushes.size()==8,"all eight shove facings are installed")
	check(rig.turns.size()==8,"all eight neighboring turn pairs are installed")
	var view_names:=["east","southeast","south","southwest","west","northwest","north","northeast"]
	for i in 8:
		var from_view:String=view_names[i];var to_view:String=view_names[(i+1)%8]
		check(turn.begin(from_view,to_view,rig.turns),"installed clockwise turn exists: "+from_view)
		check(turn.begin(to_view,from_view,rig.turns),"installed counterclockwise turn exists: "+to_view)
	check(rig.forearms.is_empty(),"no exposed geometry arms")
	check(rig.primary_hand.get_child_count()==0,"no geometry fingers over illustrated hand")
	check(rig.off_hand.get_child_count()==0,"off-hand stays illustrated")
	for clip in rig.clips.values()+rig.runs.values()+rig.turns.values()+rig.pushes.values():
		for frame in clip.frames:
			for texture in ["body","normal","hand","lenses","lens_normals"]:
				check(frame[texture]!=null,"installed animation textures load through Godot importer")
			if frame.has("offhand"):check(frame.offhand!=null,"foreground shove arm loads")
	for depth in [-5.5,-4.0,0.0,4.0]:
		scene.player.position.z=depth
		for sector in 8:
			var facing:Vector3=scene.sector_vector(sector);scene.facing=facing;scene._set_sector(sector)
			for velocity in [Vector3.ZERO,Vector3.RIGHT*1.8,Vector3.LEFT*1.8]:
				scene.player.velocity=velocity;rig.update(.16,facing,facing)
				var grip:Vector3=rig.to_global(rig.gun.transform*rig.grip_offset)
				var screen_grip:Vector2=scene.camera.unproject_position(grip)
				var illustrated:Vector2=scene.camera.unproject_position(rig.hand_card_point)
				check(screen_grip.distance_to(illustrated)<.05,"projected grip stays attached while aiming and leaning")
				check(absf(rig.muzzle().y-scene.SHOT_HEIGHT)<.001,"muzzle stays on horizontal firing plane")
				check(rig.current_view==sector,"correct illustrated facing")
				var depth_scale:float=rig.current_material.get_shader_parameter("upper_card_depth_scale")
				var rendered_card:Vector3=scene.camera.global_position+(rig.sprite.global_position-scene.camera.global_position)*depth_scale
				check(rendered_card.z>=scene.BACK_FACADE_Z+.1,"upper-body depth stays in front of back wall")
	for sector in 8:
		scene.player.position=Vector3(0,0,1);scene.player.velocity=Vector3.ZERO
		var held_aim:Vector3=scene.sector_vector(sector)
		rig.set_view((sector+7)%8);rig.update(.3,scene.sector_vector((sector+7)%8),scene.sector_vector((sector+7)%8))
		rig.set_view(sector)
		var visibility:float=-1.0
		for interval in [.01,.066,.066,.1]:
			rig.update(interval,held_aim,held_aim)
			var sample:float=rig.weapon_materials.values()[0].get_shader_parameter("bearer_visibility")
			if visibility>=0:check(absf(sample-visibility)<.0001,"gun lighting stays stable through turn drawings at fixed aim")
			visibility=sample
	for sector in 8:
		var body_facing:Vector3=scene.sector_vector(sector)
		for offset_angle in [-20.0,20.0]:
			var aimed:Vector3=body_facing.rotated(Vector3.UP,deg_to_rad(offset_angle))
			rig.set_view(sector);rig.update(.3,aimed,body_facing)
			var tilt:float=rig.hand_material.get_shader_parameter("hand_tilt_angle")
			check(is_finite(tilt) and absf(tilt)<=deg_to_rad(8.01),"grip-hand tilt stays subtle within aim sector")
	scene.player.position=Vector3(0,0,1);scene.facing=Vector3.RIGHT;scene.step(.016,Vector3.LEFT,true,false,false)
	check(scene.projectiles.size()==1,"backpedaling can fire independently of facing")
	scene.step(.016,Vector3.LEFT,false,true,false);check(scene.dash_cd>0,"dash works with complete illustrated actor")
	scene._push();check(rig.push_t>0 and (scene.waves.size()>0 or scene.shove_pending),"force-push effect starts or waits for palm impact")
	for i in 8:
		scene.shove_pending=false;rig.push_t=0.0
		scene.facing=scene.sector_vector(i);scene._set_sector(i);scene.step(.3,Vector3.RIGHT*.5,false,false,false)
		var next:int=(i+1)%8;scene.facing=scene.sector_vector(next);scene._set_sector(next)
		scene.step(.01,Vector3.RIGHT*.5,false,false,false)
		check(rig.turn.active(),"adjacent micro-turn is playing")
		check(rig.current_material.get_shader_parameter("animated_lower_body"),"walking continues beneath micro-turn")
		check(rig.current_material.get_shader_parameter("stable_turn_lighting"),"micro-turn lighting follows resting directions")
	for name in rig.pushes:
		scene.shove_pending=false;scene.player.position=Vector3(0,0,1)
		var sector:int=view_names.find(name)
		var angle:float=sector*PI/4.0
		scene.facing=Vector3(cos(angle),0,sin(angle));scene._set_sector(sector)
		scene.step(.7,Vector3.ZERO,false,false,false)
		var wave_count:int=scene.waves.size()
		scene._push();check(rig.push_t>0,"reviewed shove starts: "+name)
		check(scene.shove_delay<=.07,"shove contact takes at most one 15fps frame")
		if scene.shove_delay>0:
			check(scene.waves.size()==wave_count,"wave waits for illustrated palm: "+name)
			scene.step(scene.shove_delay+.001,Vector3.ZERO,false,false,false)
			check(not scene.shove_pending,"shove impact is emitted once: "+name)
			if name=="west":check(rig.offhand_overlay.visible,"left-facing shove arm sits in front of weapon")
		scene.step(.01,Vector3.RIGHT*.5,false,false,false)
		check(rig.current_material.get_shader_parameter("animated_lower_body"),"walking legs continue beneath shove: "+name)
		scene.step(.7,Vector3.ZERO,false,false,false)
		check(not rig.current_material.get_shader_parameter("animated_lower_body"),"lower-body override clears after shove: "+name)
	for shot in scene.projectiles:shot.node.queue_free()
	scene.projectiles=[];scene.shove_pending=false
	scene.facing=Vector3.RIGHT;scene._set_sector(0);scene.step(.3,Vector3.ZERO,false,false,false)
	scene._fire();scene.step(0.0,Vector3.ZERO,false,false,false)
	check(rig.current_material.get_shader_parameter("laser_count")==1,"live laser supplies scene lighting")
	var old_lights:PackedVector3Array=rig.current_material.get_shader_parameter("laser_positions")
	scene.step(.02,Vector3.ZERO,false,false,false)
	var new_lights:PackedVector3Array=rig.current_material.get_shader_parameter("laser_positions")
	check(old_lights[0].distance_to(new_lights[0])>.3,"laser light follows moving shot")
	for shot in scene.projectiles:shot.life=0.0
	scene.step(.01,Vector3.ZERO,false,false,false)
	check(rig.current_material.get_shader_parameter("laser_count")==0,"expired shots leave no floating lights")
	for material in rig.weapon_materials.values():check(material.get_shader_parameter("match_bearer_shadow"),"blaster follows bearer shadow")
	scene.dash_t=0.0;rig.push_t=0.0;rig.recoil=0.0;scene.shove_pending=false
	scene.player.position=Vector3.ZERO;scene.player.velocity=Vector3.ZERO
	check(rig.on_enemy_downed(true),"a KO can start a short chuckle")
	rig.update(.025,scene.facing,scene.sector_vector(scene.sector))
	check(float(rig.current_material.get_shader_parameter("chuckle"))>0,"chuckle adds head motion to the existing drawing")
	var old_gait:float=rig.gait_time;var old_position:Vector3=scene.player.position
	scene.step(.05,Vector3.RIGHT,false,false,false)
	check(scene.player.position.x>old_position.x and rig.gait_time!=old_gait,"movement and walking continue during the chuckle")
	check(absf(rig.muzzle().y-scene.SHOT_HEIGHT)<.001,"chuckle leaves the gun's firing plane unchanged")
	check(not rig.on_enemy_downed(),"KO chuckles respect their cooldown")
	rig.recoil=1.0;rig.update(.01,scene.facing,scene.sector_vector(scene.sector))
	check(rig.laugh_time==0,"shooting immediately cancels the optional chuckle")
	print("READY DOCTOR: ",checks," checks, ",failures," failures")
	scene.queue_free();await process_frame;quit(1 if failures else 0)
