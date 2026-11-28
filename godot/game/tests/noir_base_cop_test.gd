extends SceneTree
var checks:=0
var failures:=0
var contacts:=0
func check(value:bool,message:String) -> void:
	checks+=1
	if not value:failures+=1;push_error(message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var scene=load("res://noir/base_cop_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	var cop=scene.cop
	check(cop.views.size()==8,"eight authored cop facings")
	check(cop.walks.size()==8,"all eight cop walk loops installed")
	for i in 8:
		var direction:Vector3=scene.sector_vector(i)
		cop.animate(.1,direction,true)
		check(cop.sector==i,"cop faces its movement direction")
		check(cop.sprite.material_override.get_shader_parameter("shadow_floor")==0.0,"cop uses black unlit regions")
		var clip:Dictionary=cop.walks[cop.views[i].name]
		check(clip.frames.size()>=6,"walk has a reviewed stride cycle")
		for frame in clip.frames:
			check(frame.body!=null and frame.normal!=null,"walk albedo and exact normal maps load")
		cop.position=Vector3(2,0,1);var before:Vector3=cop.position
		cop.walk(.016,direction)
		check((cop.position-before).dot(direction)>0,"cop moves along requested ground-plane direction")
	var projected:Array=[]
	for depth in [-3.0,3.0]:
		cop.position=Vector3(2,0,depth)
		projected.append(scene.camera.unproject_position(cop.position+Vector3(0,4.07,0)).distance_to(scene.camera.unproject_position(cop.position)))
	check(projected[0]<projected[1],"farther cop renders smaller in perspective")
	scene.facing=Vector3(0,0,-1);scene._set_sector(6);scene.step(.016,Vector3.ZERO,true,false,false)
	for material in cop.materials:
		check(material.get_shader_parameter("laser_count")==1,"moving laser light reaches cop materials")
	cop.action_contact.connect(func(_action):contacts+=1)
	for view_name in ["south","northwest"]:
		cop.set_view(scene.DIRECTIONS.find(view_name))
		check(cop.begin_action("baton-hit"),"reviewed strike starts in "+view_name)
		var start_contacts:=contacts
		var position_before:Vector3=cop.position
		for i in 50:cop.walk(1.0/60.0,Vector3.RIGHT)
		check(contacts==start_contacts+1,"strike produces exactly one timed contact")
		check(cop.active_action.is_empty(),"strike recovers to resting animation")
		check(cop.position.distance_to(position_before)<.1,"strike stays planted during its active frames")
		check(cop.sprite.mesh.size.is_equal_approx(Vector2(4.6,4.6)),"strike restores canonical walking size")
		check(is_equal_approx(cop.sprite.position.y,2.07),"strike restores original foot anchor")
	var complete_art:=true
	for action in ["baton-hit","death-shot","death-collapse","death-poison","death-radiation","death-fire","death-electric"]:
		if not cop.actions.has(action) or cop.actions[action].size()!=8:complete_art=false
	check(cop.combat_art_ready()==complete_art,"combat readiness requires every action in all eight views")
	check(cop.damage_enabled==complete_art,"preview cannot enable damage with an incomplete combat set")
	print("NOIR BASE COP: ",checks," checks, ",failures," failures")
	scene.queue_free();await process_frame;quit(1 if failures else 0)
