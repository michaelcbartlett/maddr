extends SceneTree
## Real weapon trigger path, returning damage, mandatory Reload ownership and slot navigation.
const DT:=1.0/60.0
var run
var scene
var a
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func release() -> void:
	for action in ["fire","fire_off","move_left","move_right","move_up","move_down","shove","dash"]:Input.action_release(action)
func setup(ammo: String,frame:="pistol") -> void:
	release();run.new_run();run.build.ammo=run.AMMO.find_custom(func(d):return d.id==ammo);run.build.frame=run.FRAMES.find_custom(func(d):return d.id==frame);run.recompute()
	scene._start_wave();a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550;a.P.aim=0;a._sync_villain()
	a.spawn_t=999;a.crate_t=999;a.civ_t=999;a.gun_cd=[0.0];a.weapon_fire.begin_frame(a,DT)
func firing(seconds: float,down: bool,blocked:=false) -> void:
	if down:Input.action_press("fire")
	else:Input.action_release("fire")
	for index in ceili(seconds/DT):a._fire_weapons(DT,down and not blocked,false,blocked)
func tap() -> void:
	firing(DT,false);firing(DT,true)
func _run() -> void:
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true)
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene;scene.set_process(false);a=scene.arena;a.set_process(false)
	root.get_node("Controls").device=-1;root.get_node("Controls").aim_src="pad"
	setup("pulse")
	check(run.D.dmg>8.0,"Pulse Blaster hits harder than the starting laser")
	firing(2.0,true)
	check(a.projs.size()==1 and a.projs[0].type=="pulse","holding Pulse trigger emits exactly one shot")
	tap();check(a.projs.size()==2,"releasing and pressing again emits another shot")
	firing(1.0,true,true);firing(1.0,true)
	check(a.projs.size()==2,"dash/block does not turn a held Pulse trigger into a new press")
	setup("laser");firing(2.0,true)
	check(a.projs.size()>=3,"normal laser still supports held firing")
	setup("recall_disc");firing(1.0,true)
	check(a.projs.size()==1 and not a.projs[0].returning,"holding disc trigger launches once and does not recall automatically")
	var disc: Dictionary=a.projs[0];tap()
	check(disc.returning and a.projs.size()==1,"second press recalls the same projectile")
	tap();check(a.projs.size()==1,"extra presses while returning never duplicate the projectile")
	# A controlled path through real hurt capsules is hit once on each leg, never every frame.
	setup("recall_disc")
	var foe=a.make_enemy("cop",1000,550);foe.hp=1000;foe.max_hp=1000
	var shape: Dictionary=load("res://enemies/enemy_view.gd").hurt_shape(foe)
	var target_y: float=(float(shape.high.y)+float(shape.low.y))*0.5
	disc={"type":"recall_disc","x":850.0,"y":target_y,"vx":520.0,"vy":0.0,"r":4.0,"dmg":12.0,"mul":1.0,"life":10.0,"hit":{},"spin":0.0,"source":0,"shot":0,"color":Color.CYAN,"trail":PackedVector2Array(),"flight_left":0.6,"returning":false}
	a.projs=[disc]
	for index in 60:a._update_projs(DT)
	check(is_equal_approx(foe.hp,988.0),"outgoing disc damages a target exactly once while crossing and waiting")
	check(a.weapon_fire.recall(a,0),"parked projectile remains available for manual recall")
	for index in 90:a._update_projs(DT)
	check(is_equal_approx(foe.hp,976.0),"returning disc damages the same target again")
	check(a.projs.is_empty(),"recalled disc is caught at the Doctor")
	# Cover stops outbound damage; expiry releases a stranded disc instead of locking the weapon.
	setup("recall_disc");foe=a.make_enemy("cop",1050,550);foe.hp=1000
	a.walls=[{"rect":Rect2(940,400,20,220),"open":false}];a.nav.configure(a.walls,Vector2(a.AW,a.AH))
	disc=disc.duplicate(true);disc.x=850.0;disc.y=target_y;disc.vx=520;disc.vy=0;disc.life=0.8;disc.hit={};disc.flight_left=0.6;disc.returning=false;a.projs=[disc]
	for index in 70:a._update_projs(DT)
	check(foe.hp==1000 and a.projs.is_empty(),"disc respects solid cover and eventually releases an unrecoverable throw")
	# The Doctor can move around cover after throwing; the recall routes around the solid prop.
	disc=disc.duplicate(true);disc.x=1100.0;disc.y=target_y;disc.life=10.0;disc.hit={};disc.returning=true;disc.path=PackedVector2Array();disc.path_t=0.0;a.projs=[disc]
	var crossed_wall:=false
	for index in 360:
		a._update_projs(DT)
		if Rect2(940,400,20,220).has_point(Vector2(disc.x,disc.y)):crossed_wall=true
		if a.projs.is_empty():break
	# Six simulated seconds cannot exhaust the disc's ten-second lifetime.
	check(a.projs.is_empty(),"recall can route around a prop and reach the Doctor before expiry")
	check(not crossed_wall,"return path does not travel through solid cover")
	setup("recall_disc","revolver");firing(DT,true)
	disc=a.projs[0];a.weapon_fire.rounds=0;tap()
	check(disc.returning,"an empty revolver magazine never prevents recalling an already launched disc")
	setup("laser","revolver")
	check(run.owned_abilities().has("reload") and run.required_weapon_abilities()==["reload"],"Revolver supplies its required Reload ability without a kit")
	check(run.ability_slot("x")=="reload" or run.ability_slot("y")=="reload","equipping Revolver reserves an ability slot")
	firing(5.0,true)
	check(a.projs.size()==6 and a.weapon_fire.rounds==0,"Revolver stops after six rounds even while firing is held")
	var slot:="x" if run.ability_slot("x")=="reload" else "y"
	check(a.use_ability_slot(slot),"required X/Y action begins reload")
	firing(0.6,true);check(a.projs.size()==6,"Revolver cannot fire during reload")
	firing(0.8,true);check(a.projs.size()>6,"firing resumes only after reload completes")
	check(not a.use_ability_slot("x" if run.ability_slot("x")=="" else "missing"),"empty or invalid action cannot reload")
	# Filling both action slots cannot silently delete the required action.
	run.consumables_owned={"grenade":true,"tesla_coil":true};run.recompute()
	var other:="y" if slot=="x" else "x"
	run.assign_ability("grenade",other)
	check(not run.can_assign_ability("tesla_coil",slot),"regular ability cannot overwrite the only Reload slot")
	run.assign_ability("tesla_coil",slot);check(run.ability_slot(slot)=="reload","assignment API preserves the mandatory action")
	run.assign_ability("reload",other);check(run.ability_slot(other)=="reload" and run.ability_slot(slot)=="grenade","Reload can move between X and Y by swapping")
	var snapshot: Dictionary=run.run_snapshot();check(run.restore_snapshot(snapshot) and run.ability_slot(other)=="reload","checkpoint preserves weapon and required-slot choice")
	var slots_before: Dictionary=run.ability_slots.duplicate(true)
	run.part_dps_change(run.part_def("frame",0))
	check(run.ability_slots==slots_before,"previewing a gun replacement never mutates ability assignments")
	run.build.frame=0;run.recompute()
	check(not run.owned_abilities().has("reload") and not [run.ability_slot("x"),run.ability_slot("y")].has("reload"),"removing Revolver releases its required slot")
	run.assign_ability("grenade","x");run.assign_ability("tesla_coil","y")
	var full_slots: Dictionary=run.ability_slots.duplicate(true)
	run.part_dps_change(run.part_def("frame",run.FRAMES.find_custom(func(d):return d.id=="revolver")))
	check(run.ability_slots==full_slots,"previewing a Revolver with both slots occupied does not evict either action")
	run.build.frame=run.FRAMES.find_custom(func(d):return d.id=="revolver");run.recompute()
	check([run.ability_slot("x"),run.ability_slot("y")].has("reload") and run.owned_abilities().has("grenade") and run.owned_abilities().has("tesla_coil"),"equipping Revolver with full slots reserves Reload while retaining ownership of displaced kits")
	# Real unlock gates and existing indices remain intact.
	run.unlocks.reset();run.new_run()
	check(not run.unlocks.is_unlocked("ammo","pulse") and not run.unlocks.is_unlocked("frame","revolver"),"new weapon starts are gated on a fresh profile")
	run.note_wave_reached(5)
	check(run.set_start("ammo",run.AMMO.find_custom(func(d):return d.id=="recall_disc")),"earned Recall Disc start can be selected")
	check(run.set_start("frame",run.FRAMES.find_custom(func(d):return d.id=="revolver")) and run.owned_abilities().has("reload"),"earned Revolver start brings Reload into the loadout")
	run.consumables_owned={"grenade":true,"tesla_coil":true};run.recompute()
	scene.ability_s.refresh()
	var required_slot:="x" if run.ability_slot("x")=="reload" else "y"
	var free_slot:="y" if required_slot=="x" else "x"
	var unassigned:="tesla_coil" if run.ability_slot(free_slot)=="grenade" else "grenade"
	check(scene.ability_s._buttons[unassigned+":"+required_slot].disabled,"loadout UI disables replacing the required action")
	check(not scene.ability_s._buttons["reload:"+free_slot].disabled,"loadout UI lets Reload move to the other action slot")
	if OS.get_cmdline_user_args().has("--render-check"):
		root.size=Vector2i(960,540);scene._show("abilities");scene.ability_s.refresh()
		for frame in 4:await process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.local/weapons"))
		root.get_texture().get_image().save_png("res://../.local/weapons/revolver-loadout.png")
	release();await process_frame;scene.free();await process_frame
	print("WEAPON ACTIONS: %d checks; %d failures" % [checks,failures]);quit(1 if failures else 0)
