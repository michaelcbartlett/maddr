extends SceneTree
const Slots=preload("res://game/save_slots.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run");run.save_slots=Slots.new(true);run._slot_memory.clear()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.lab_s.set_process(false);scene.relay_s.set_process(false)
	scene.character_studio=true;scene.arena.character_studio=true
	await scene._select_game(1)
	check(scene.state=="play" and scene.arena.visible,"New Game goes straight to world one without visiting the lab")
	check(run.wave==1 and run.save_slots.summary(1).runs_started==1,"New Game counts its first arena run")
	check(scene.arena.teleport_arrival.active,"New Game teleports into world one")
	var lab=scene.lab_s
	scene.arena.P.hp=0;run.wave=4;run.kills=12
	var death_summary: String=scene._death_losses()
	scene._game_over(false)
	check(scene.state=="relay" and not scene.arena.visible,"death freezes combat and enters the neural relay")
	check(scene.relay_s.beam_material.shader!=null and not scene.relay_s.beam.visible,"shader beam waits for the head-throw preparation")
	check(run.save_slots.resume_games().is_empty(),"death removes the old combat checkpoint")
	check(run.save_slots.summary(1).deaths==1,"death is recorded once before the clone transfer")
	scene.relay_s.tick(2.0);check(scene.state=="relay","satellite transfer completes before the lab cut")
	scene.relay_s.tick(3.0)
	check(scene.state=="lab" and lab.phase=="receiving","downlink cuts to the clone injection in the lab")
	check(run.wave==1 and run.kills==0 and scene.arena.P.hp==0,"clone resets the run without restarting the dead arena")
	check(scene._saved_game().checkpoint.screen=="lab","the restored clone has a resumable lab checkpoint")
	check(lab.last_result==death_summary,"the lab retains the previous body's result")
	check(run.save_slots.summary(1).deaths==1 and run.save_slots.summary(1).runs_started==1,"the transfer creates no extra death or run records")
	lab.enter_chamber();check(lab.phase=="receiving","the chamber cannot launch during memory injection")
	lab.tick(1.8);check(lab.return_stage()=="draining" and not lab.doctor.visible,"clone vat drains before the dressed character appears")
	lab.tick(0.9);check(lab.return_stage()=="doors","the split doors open after the fluid drains")
	lab.tick(0.9);check(lab.return_stage()=="fall" and lab.clone.rotation>0.0 and lab.clone_reflection.visible,"the clone falls onto the floor with a matching reflection")
	lab.tick(1.65);check(lab.arrival_fade.color.a>0.99 and not lab.doctor.visible,"dressing is concealed by a full black cut")
	lab.tick(1.3);check(lab.phase=="idle" and lab.doctor.visible,"the lab fades back to the dressed, controllable scientist")
	check(lab.reflection.texture is ViewportTexture,"the floor reflection uses the live character animation")
	for direction in [Vector2.RIGHT,Vector2.LEFT]:
		lab._pose(direction)
		for view in [lab.doctor,lab.reflected_doctor]:
			check(view.rig.rest_pivot.visible and view.rig.rest_arm.texture!=null and not view.rig.gun_pivot.visible,"lab scientist keeps the relaxed sleeve and hand while unarmed")
	check(lab.doctor.rig.body.texture==lab.reflected_doctor.rig.body.texture,"the reflected body uses the same live animation frame")
	check(lab._walk(lab.READY,Vector2(-250,0))==lab.READY,"foreground worktables block walking through their artwork")
	check(lab.depth_scale(510.0)>lab.depth_scale(330.0)*1.25,"the Doctor grows as he walks toward the camera")
	check(lab.doctor.light_mask==lab.DOCTOR_LIGHT_MASK and lab.chamber_light.range_item_cull_mask==lab.DOCTOR_LIGHT_MASK,"the Doctor receives the chamber's 2D light independently of scenery lighting")
	check(lab.guide_chamber,"the chamber beacon guides a slot that has not launched from the lab yet")
	lab.feet=Vector2(330,345);lab.tick(1.0);var left_camera: Vector2=lab.camera
	var rear_focus: float=lab.scenery.focus_y
	lab.feet=Vector2(690,420);lab.tick(1.0)
	check(left_camera.x<0.0 and lab.camera.x>0.0 and absf(lab.camera.x)<=lab.CAMERA_PAN.x,"the lab camera pans gently toward the Doctor")
	check(lab.scenery.foreground.position==Vector2.ZERO,"foreground worktables stay locked to the room")
	check((lab.scenery.window.material as ShaderMaterial).get_shader_parameter("sky_shift").x>0.0,"the storm sky follows the camera with parallax")
	check(absf(rear_focus-345.0)<1.0 and absf(lab.scenery.focus_y-420.0)<1.0,"the focal plane follows the Doctor from the vats towards the front")
	var aligned_normals:=true
	for material in lab.scenery.materials:
		var art: Texture2D=material.get_shader_parameter("part_art")
		var normal: Texture2D=material.get_shader_parameter("part_normal")
		aligned_normals=aligned_normals and normal!=null and art.get_size()==normal.get_size()
	check(aligned_normals,"every assembled scenery sprite receives a normal map at its own texture size")
	var tube_before: float=lab.tube_clock;lab.tick(0.5)
	check(is_equal_approx(lab.tube_clock-tube_before,0.5),"teleport tube rings run on their own clock")
	lab.feet=lab.READY
	var walk_to_chamber: Vector2=lab.READY
	for i in 10:walk_to_chamber=lab._walk(walk_to_chamber,(lab.PORTAL_ENTRY-lab.READY)/10.0)
	check(walk_to_chamber.distance_to(lab.PORTAL_ENTRY)<1.0,"the visible floor provides an unobstructed route to the chamber")
	lab.feet=Vector2(470,350);lab.weapon_bench.emit()
	check(scene.state=="design","lab workbench opens weapon design")
	scene._open_difficulty();check(scene.state=="lab","finishing weapon design returns to the chamber")
	scene._return_to_title();await scene._continue_game()
	check(scene.state=="lab","live Continue returns to the lab")
	scene._return_to_title();scene._continue_screen="";await scene._continue_game()
	check(scene.state=="lab" and lab.phase=="idle" and run.wave==1,"checkpoint Continue restores a living clone in the lab")
	check(run.save_slots.summary(1).runs_started==1,"restoring the lab does not count a run")
	var before: Vector2=lab.feet
	Input.action_press("move_right");lab.tick(0.2);Input.action_release("move_right")
	check(lab.feet.x>before.x and scene.state=="lab","the restored clone can walk around the starter lab")
	lab.enter_chamber();lab.tick(1.3)
	check(scene.state=="play" and scene.arena.P.hp>0 and run.wave==1,"the clone starts a fresh healthy wave one")
	check(run.save_slots.summary(1).runs_started==2,"only entering the chamber counts the next run")
	lab.begin();check(not lab.guide_chamber,"the chamber beacon retires after the first launch from the lab")
	scene._game_over(true);check(scene.state=="over","victory keeps its result screen and skips the death relay")
	scene.free();print("CLONE LAB TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
