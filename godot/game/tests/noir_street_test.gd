extends SceneTree
var failures := 0
var checks := 0

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:failures+=1;push_error(label)

func _initialize() -> void:call_deferred("run")

func run() -> void:
	var scene=load("res://noir/street_playtest.gd").new();root.add_child(scene)
	scene.set_physics_process(false)
	await physics_frame
	for index in 8:
		check(scene.sector_for(scene.sector_vector(index))==index,"eight direction quantization "+str(index))
		check(ResourceLoader.exists(scene.DIR+scene.DIRECTIONS[index]+"_n.png"),"normal map for "+scene.DIRECTIONS[index])
		scene._set_sector(index)
		var aim:Vector3=scene.sector_vector(index)
		scene.rig.update(0.0,aim,aim)
		check(scene.rig.primary_hand.get_parent()==scene.rig.gun,"grip is attached to the gun, sector "+str(index))
		check(scene.rig.primary_hand.global_position.distance_to(scene.rig.gun.to_global(scene.rig.GRIP_POINT))<0.001,"palm stays on the handle, sector "+str(index))
		check(scene.rig.wrist.distance_to(scene.rig.gun.transform*scene.rig.GRIP_POINT)<0.001,"forearm ends at grip, sector "+str(index))
		check(is_equal_approx(scene.rig.muzzle().y,scene.SHOT_HEIGHT),"grip alignment preserves firing plane, sector "+str(index))
	var front:Vector2=scene.camera.unproject_position(Vector3(0,4,4))
	var front_foot:Vector2=scene.camera.unproject_position(Vector3(0,0,4))
	var back:Vector2=scene.camera.unproject_position(Vector3(0,4,-4))
	var back_foot:Vector2=scene.camera.unproject_position(Vector3(0,0,-4))
	var perspective_ratio:float=front.distance_to(front_foot)/back.distance_to(back_foot)
	check(perspective_ratio>1.15 and perspective_ratio<1.3,"flatter perspective retains distance scaling without exaggerated near/far distortion")
	check(scene.ARENA_HALF_WIDTH>=17.6,"playable street is at least twice the original width")
	for side in [-1.0,1.0]:
		scene.player.position=Vector3(side*16.0,0,0)
		scene._update_camera(1.0)
		check(scene.camera.position.x*side>11.0,"camera follows onto either sidewalk")
		var sidewalk_query:=PhysicsRayQueryParameters3D.create(Vector3(side*16.0,1,0),Vector3(side*16.0,-1,0))
		sidewalk_query.exclude=[scene.player.get_rid()]
		check(not scene.get_world_3d().direct_space_state.intersect_ray(sidewalk_query).is_empty(),"walkable floor reaches each sidewalk")
	scene.player.position=Vector3.ZERO;scene._update_camera(10.0)
	scene.facing=Vector3.RIGHT;scene._set_sector(0)
	var initial:Vector3=scene.player.position
	scene.step(0.1,Vector3.FORWARD,false,false,false)
	check(scene.facing==Vector3.RIGHT,"movement does not steer facing")
	check(scene.player.position.z<initial.z,"move away from camera on XZ ground")
	scene.rig.update(0.016,scene.facing,Vector3.RIGHT);scene._fire()
	check(scene.projectiles.size()==1,"blaster spawns projectile")
	var shot_height:float=scene.projectiles[0].node.position.y
	scene._update_projectiles(0.02)
	check(is_equal_approx(scene.projectiles[0].node.position.y,shot_height),"blaster stays on firing plane")
	scene.player.position=Vector3.ZERO;initial=scene.player.position
	scene.step(0.09,Vector3.RIGHT,false,true,false)
	scene.step(0.09,Vector3.RIGHT,false,false,false)
	check(absf(scene.player.position.x-initial.x-3.8)<0.1,"dash covers intended distance")
	check(scene.dash_cd>0.0,"dash cooldown starts")
	check(scene.dash_trails.size()==1,"dash creates a world-space tendril trail")
	check(scene.dash_trails[0].path.size()>=2,"dash trail follows traveled positions")
	scene.step(.5,Vector3.ZERO,false,false,false)
	scene.step(.5,Vector3.ZERO,false,false,false)
	check(scene.dash_trails.is_empty(),"dash tendrils clean up after their fade")
	scene.player.position=Vector3.ZERO;scene.facing=Vector3.RIGHT;scene.push_cd=0
	scene.props[0].node.position=Vector3(2,0.4,0);scene.props[1].node.position=Vector3(-2,0.4,0)
	scene._push()
	check(scene.props[0].velocity.x>0,"force push moves prop in front")
	check(scene.props[1].velocity==Vector3.ZERO,"force push excludes prop behind")
	check(scene.rig.push_t>0,"off arm animation triggered")
	# The solid car cabin blocks a beam at gun height and a swept dash.
	for shot in scene.projectiles:shot.node.queue_free()
	scene.projectiles.clear();scene.player.position=scene.CAR_POSITION+Vector3(0,.01,7.5)
	scene.facing=Vector3.FORWARD;scene.rig.update(0.0,Vector3.FORWARD,Vector3.FORWARD)
	scene._fire();scene._update_projectiles(0.25)
	check(scene.projectiles.is_empty(),"car cabin blocks blaster at firing height")
	scene.dash_cd=0;scene.dash_t=0;scene.step(0.18,Vector3.FORWARD,false,true,false)
	check(scene.player.position.z>scene.CAR_POSITION.z+5.0,"swept dash stops at the resized car rather than teleporting through")
	scene.player.position=Vector3(0,0,-10);scene.dash_t=0
	scene.step(.2,Vector3.FORWARD,false,false,false)
	check(scene.player.position.z< -10.01,"player can move well beyond the old rear boundary")
	scene._update_camera(1.0)
	check(scene.camera.position.z<12.0,"camera follows forward travel into the extended street")
	var deep_floor:=PhysicsRayQueryParameters3D.create(Vector3(0,1,-18),Vector3(0,-1,-18))
	deep_floor.exclude=[scene.player.get_rid()]
	check(not scene.get_world_3d().direct_space_state.intersect_ray(deep_floor).is_empty(),"solid floor covers the extended arena")
	scene.rig.body_kit=true;scene.rig.update(0.016,Vector3.RIGHT,Vector3.RIGHT)
	check(scene.rig.body_additions.visible,"body addition remains a separate visible attachment")
	print("NOIR STREET: ",checks," checks; failures=",failures)
	quit(failures)
