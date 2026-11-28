extends SceneTree
var failures:=0
var checks:=0
func check(value: bool, label: String) -> void:
	checks+=1
	if not value:failures+=1;push_error(label)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var scene=load("res://noir/illustrated_street.gd").new();root.add_child(scene);scene.set_physics_process(false)
	await physics_frame
	var rig=scene.rig
	check(not scene.body.visible,"old full-body experimental art hidden")
	check(not rig.primary_hand.is_visible_in_tree(),"no geometry primary hand")
	check(not rig.off_hand.is_visible_in_tree(),"no geometry off-hand")
	for mesh in rig.forearms:check(not mesh.is_visible_in_tree(),"no geometry forearm")
	check(rig.layers.size()==4,"torso paired legs and two illustrated arms installed")
	check(rig.clips.grip.frames.size()==61,"clean grip frames installed")
	check(rig.clips.offhand.frames.size()==62,"clean offhand frames installed")
	check(rig.clips.has("lower-body"),"paired-leg walk installed")
	if rig.clips.has("lower-body"):
		check(rig.clips["lower-body"].frames.size()==62,"reviewed leg frames installed")
	var feet:Transform3D=rig.layers["lower-body"].transform
	scene.player.velocity=Vector3(4,0,0);rig.update(.5,Vector3(1,0,1).normalized(),Vector3(1,0,1).normalized())
	check(absf(rig.upper_pivot.rotation.z)>.05,"illustrated torso leans while moving")
	check(rig.layers["lower-body"].transform==feet,"lean leaves leg root planted")
	check(rig.gait_time>0,"movement advances the isolated leg gait")
	check(is_equal_approx(rig.muzzle().y,scene.SHOT_HEIGHT),"weapon maintains horizontal firing plane")
	var local_hand:Vector3=rig.pixel_position(rig.grip_pixel+Vector2(0,23));local_hand.y-=rig.waist_height
	var illustrated_grip:Vector3=rig.upper_pivot.transform*local_hand
	check(illustrated_grip.distance_to(rig.gun.transform*rig.GRIP_POINT)<.001,"weapon grip remains joined to illustrated fingers during lean")
	scene._fire();check(scene.projectiles.size()==1,"assembled character fires blaster")
	scene._push();check(rig.push_t>0,"force push triggers illustrated offhand state")
	scene.step(.016,Vector3.RIGHT,false,true,false);check(scene.dash_cd>0,"assembled character dashes")
	check(rig.layers.grip.get_parent()==rig.upper_pivot,"grip follows upper-body waist pivot")
	check(rig.layers.offhand.get_parent()==rig.upper_pivot,"offhand follows upper-body waist pivot")
	print("ILLUSTRATED DOCTOR: ",checks," checks, ",failures," failures")
	scene.queue_free();await process_frame;quit(1 if failures else 0)
