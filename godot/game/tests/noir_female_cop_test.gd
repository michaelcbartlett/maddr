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
	var actor=load("res://noir/base_cop_actor.gd").new();scene.add_child(actor);actor.setup(scene,"female")
	check(actor.variant=="female" and actor.art_root==actor.FEMALE_ART,"female variant uses her own reviewed artwork")
	check(actor.views.size()==8 and actor.materials.size()==8,"all eight female directions load")
	check(actor.walks.size()==8,"all eight reviewed female walks load")
	var tuning:Dictionary=load("res://noir/combat_tuning.gd").opening()
	check(is_equal_approx(actor.health,tuning.cop_health),"female cop keeps the same health")
	check(is_equal_approx(actor.attack_damage,tuning.cop_damage),"female cop keeps the same damage")
	check(actor.move_speed>=tuning.cop_speed*.8 and actor.move_speed<=tuning.cop_speed*1.2,"female cop uses the same movement-speed range")
	for view in 8:
		actor.set_view(view);actor.animate(.1,scene.sector_vector(view),false)
		check(actor.sprite.material_override==actor.materials[view],"female view %d uses its own material"%view)
		check(actor.materials[view].get_shader_parameter("normal_map")!=null,"female view %d has MoGe lighting"%view)
	check(scene.female_available==actor.complete_variant("female"),"production spawn gate follows the complete female art set")
	actor.action_contact.connect(func(_action):contacts+=1)
	for view in 8:
		var name:String=actor.views[view].name
		if not actor.actions.has("baton-hit") or not actor.actions["baton-hit"].has(name):continue
		actor.set_view(view);var before:=contacts
		actor.begin_action("baton-hit")
		for tick in 60:actor.animate(1.0/60.0,Vector3.ZERO,false)
		check(contacts==before+1,"female strike %s emits exactly one timed contact"%name)
		check(actor.active_action.is_empty(),"female strike %s recovers cleanly"%name)
	for view in 8:
		for cause in ["blaster","exhaustion","poison","radiation","fire","electric"]:
			var action:String=actor.death_action_for(cause)
			if not actor.actions.has(action) or not actor.actions[action].has(actor.views[view].name):continue
			actor.cancel_action();actor.dead=false;actor.health=.1;actor.damage_enabled=true
			actor.statuses.clear();actor.impulse=Vector3.ZERO;actor.position=Vector3(2,0,1);actor.set_view(view)
			if cause in ["poison","radiation","fire","electric"]:
				actor.apply_status(cause,1.0,1.0);actor.tick(.26,Vector3.ZERO)
			else:actor.take_damage(1.0,Vector3.ZERO,cause)
			check(actor.dead and actor.active_action==action,"female %s view %d selects its fatal damage animation"%[cause,view])
			for tick in 90:actor.animate(1.0/60.0,Vector3.ZERO,false)
			check(actor.active_action==action,"female %s view %d holds its corpse instead of returning to idle"%[cause,view])
	actor.cancel_action()
	var preview=load("res://noir/female_cop_preview.gd").new();root.add_child(preview);preview.set_physics_process(false)
	check(preview.cop.variant=="female","female preview loads her directly without a male placeholder")
	check(preview.combat_enabled==preview.cop.combat_art_ready(),"female preview enables combat only with complete art")
	print("NOIR FEMALE COP: ",checks," checks, ",failures," failures")
	scene.queue_free();preview.queue_free();await process_frame;quit(1 if failures else 0)
