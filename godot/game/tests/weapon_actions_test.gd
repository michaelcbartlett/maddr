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
	for index in ceili(seconds/DT):
		a._fire_weapons(DT,down and not blocked,false,blocked)
		a.microwave.finish_frame()
func tap() -> void:
	firing(DT,false);firing(DT,true)

func microwave_target(kind: String, distance := 120.0, vertical := 0.0, hp := 40.0):
	var muzzle: Vector2 = a._shot_muzzle(0)
	var foe = a.make_enemy(kind, muzzle.x + distance, muzzle.y)
	var capsule: Dictionary = load("res://enemies/enemy_view.gd").hurt_shape(foe)
	foe.y += muzzle.y + vertical - (capsule.high.y + capsule.low.y) * 0.5
	if hp > 0.0: foe.hp = hp; foe.max_hp = hp
	return foe

func microwave_checks() -> void:
	setup("microwave")
	run.S.crit = 0.0
	run.wave = 11
	var sounds = root.get_node("Sfx")
	var front = microwave_target("cop")
	var near = microwave_target("cop", 160.0, 48.0, 0.0)
	var splash = microwave_target("swat", 240.0, 63.0, 0.0)
	var heavy = microwave_target("riot", 170.0, -75.0, 0.0)
	var outside = microwave_target("cop", 160.0, 185.0, 0.0)
	firing(0.15, true)
	var hum := a.get_node_or_null("MicrowaveCharge") as AudioStreamPlayer
	check(hum != null and hum.playing and hum.bus == &"SFX", "target lock plays the recording on the SFX bus")
	var initial_volume := hum.volume_db if hum != null else 0.0
	var initial_pitch := hum.pitch_scale if hum != null else 1.0
	firing(0.75, true)
	check(hum != null and hum.volume_db > initial_volume + 8.0 and hum.pitch_scale > initial_pitch, "microwave volume and pitch build with the lock")
	check(front.hp == 40.0 and splash.hp == splash.max_hp and a.booms.is_empty() and a.projs.is_empty(), "microwave contact deals no damage before a full lock")
	firing(DT, false)
	check(hum != null and not hum.playing, "releasing the trigger stops the charge sound immediately")
	firing(DT, true)
	check(hum != null and hum.playing and hum.volume_db <= initial_volume, "reacquiring a target restarts its crescendo")
	firing(0.88, true)
	check(front.hp == 40.0, "releasing the beam discards partial charge")
	a.P.aim = PI / 2.0; firing(DT, true)
	a.P.aim = 0.0; firing(0.9, true)
	check(front.hp == 40.0, "moving the beam off its target also resets charge")
	a.walls = [{"rect": Rect2(a._shot_muzzle(0) + Vector2(30, -40), Vector2(12, 80)), "open": false}]
	firing(1.3, true)
	check(front.hp == 40.0 and a.booms.is_empty() and hum != null and not hum.playing, "solid cover cuts the sound and interrupts the beam before it reaches the target")
	check(not sounds._last_variant.has("microwave_impact"), "interrupted locks never play a detonation sample")
	a.walls = []
	firing(1.2, true)
	check(front.dead and front.gfx.get("skip_corpse", false) and not a.gore.gibs.is_empty() and a.booms.size() == 1, "a full lock bursts an organic target once")
	check(near.dead and splash.dead, "the stock microwave clears a nearby pack including a wave-11 SWAT rifleman")
	check(not heavy.dead and is_equal_approx(heavy.max_hp - heavy.hp, 119.0), "microwave splash hits a surviving heavy once for 119 damage")
	check(outside.hp == outside.max_hp, "enemies outside the blast stay unharmed")
	check(hum != null and not hum.playing, "the charge sound cuts out on detonation")
	var impact: int = sounds._last_variant.get("microwave_impact", -1)
	var impact_paths: Array = sounds._variants("microwave_impact")
	check(impact >= 0 and impact_paths.size() == 4 and sounds._streams.get(impact_paths[impact]) != null, "detonation plays one of the four recorded impacts")
	heavy.x += 300.0
	var drone = microwave_target("drone")
	var pools: int = a.gore.pools.size()
	firing(0.4, true)
	check(drone.hp == 40.0 and a.booms.size() == 1, "the emitter has to recover after a blast")
	firing(2.0, true)
	check(drone.dead and drone.gfx.get("skip_corpse", false) and a.gore.pools.size() == pools and a.booms.size() == 2, "microwaved drones burst without leaving a blood pool")
	check(sounds._last_variant.get("microwave_impact", -1) != impact, "consecutive bursts use different impact recordings")

func slug_muzzle_checks() -> void:
	setup("bullet")
	var sounds = root.get_node("Sfx")
	var target = microwave_target("cop", 215.0)
	var last_explosion: int = sounds._last_variant.get("microwave_impact", -1)
	firing(DT, true)
	var take: int = sounds._last_variant.get("slug_muzzle", -1)
	var fired_at: int = sounds._last.get("slug_muzzle", -1)
	check(a.projs.size() == 1 and target.hp == target.max_hp and take >= 0 and fired_at >= 0, "the slug plays the recorded punch at launch before contact")
	check(sounds._variants("slug_muzzle") == sounds._variants("microwave_impact") and sounds._last_variant.get("microwave_impact", -1) == last_explosion, "the slug shares the recordings but keeps its own sound state")
	for frame in 26: a._update_projs(DT)
	check(target.hp < target.max_hp and sounds._last.get("slug_muzzle", -1) == fired_at, "slug contact does not replay the launch cue")

func laser_frame_sound_checks() -> void:
	var sounds = root.get_node("Sfx")
	var recording_path := "res://audio/weapons/laser_rifle_1.wav"
	setup("laser", "rifle")
	firing(DT, true)
	check(sounds._last.has("laser_rifle") and sounds._streams.get(recording_path) is AudioStreamWAV, "normal rifle lasers load the dedicated recording on launch")
	sounds._last.erase("laser_rifle")
	sounds._last.erase("las")
	setup("laser")
	firing(DT, true)
	check(sounds._last.has("las") and not sounds._last.has("laser_rifle"), "the laser pistol keeps the standard blast")
	sounds._last.erase("focused_laser")
	setup("laser", "rifle")
	run.build.items.append("lens")
	run.recompute()
	firing(DT, true)
	check(sounds._last.has("focused_laser") and not sounds._last.has("laser_rifle"), "focused rifle beams retain their own cue")
	sounds._last.erase("las")
	setup("laser", "repeater")
	firing(DT, true)
	check(sounds._last.has("laser_repeater") and not sounds._last.has("las"), "normal Auto-Repeater lasers play the lighter recordings")
	check(sounds._variants("laser_repeater").size() == 3, "the Auto-Repeater has three isolated shot recordings")

func ballistic_frame_sound_checks() -> void:
	var sounds = root.get_node("Sfx")
	sounds._last.erase("slug_muzzle")
	setup("bullet", "repeater")
	firing(DT, true)
	check(sounds._last.has("light_shot") and not sounds._last.has("slug_muzzle"), "the Auto-Repeater fires its lighter ballistic cue")
	setup("bullet", "rifle")
	firing(DT, true)
	check(sounds._last.has("heavy_shot") and sounds._last.has("slug_muzzle"), "the Long Rifle layers the heavy report and slug punch on firing")

func beaker_landing_sound_checks() -> void:
	setup("laser")
	var sounds = root.get_node("Sfx")
	sounds._last_variant.erase("beaker_land")
	a.consumables.use_ability(a, "grenade")
	a.consumables.tick(a, 0.1, false)
	check(not sounds._last_variant.has("beaker_land"), "the beaker landing cue stays quiet in flight")
	for frame in 60: a.consumables.tick(a, DT, false)
	var selected: int = sounds._last_variant.get("beaker_land", -1)
	var paths: Array = sounds._variants("beaker_land")
	check(a.consumables.grenades.is_empty() and paths.size() == 2 and selected >= 0 and sounds._streams.get(paths[selected]) is AudioStreamWAV, "the beaker plays a recorded take when it shatters")

func _run() -> void:
	run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true)
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene;scene.set_process(false);a=scene.arena;a.set_process(false)
	root.get_node("Controls").device=-1;root.get_node("Controls").aim_src="pad"
	microwave_checks()
	slug_muzzle_checks()
	laser_frame_sound_checks()
	ballistic_frame_sound_checks()
	beaker_landing_sound_checks()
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
	run.S.crit=0.0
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
	setup("recall_disc")
	var bystander = microwave_target("cop", 105.0)
	firing(DT, true)
	disc = a.projs[0]
	var contact := Vector2(a.P.x + 220.0, float(disc.y))
	var pillar := Rect2(contact - Vector2(14.0, 16.0), Vector2(28.0, 32.0))
	a.walls = [{"rect": pillar, "shot_rect": pillar.grow(6.0), "open": false}]
	disc.x = contact.x
	tap()
	for frame in 36: a._update_projs(DT)
	check(a.projs.is_empty() and bystander.hp == bystander.max_hp, "a disc pinned against a pillar recovers without hitting through cover")
	firing(0.6, false); tap()
	check(a.projs.size() == 1 and not a.projs[0].returning, "a recovered disc frees the next trigger pull")
	setup("recall_disc","revolver");firing(DT,true)
	disc=a.projs[0];a.weapon_fire.rounds=0;tap()
	check(disc.returning,"an empty revolver magazine never prevents recalling an already launched disc")
	setup("laser","revolver")
	check(run.owned_abilities().has("reload") and run.required_weapon_abilities()==["reload"],"Revolver supplies its required Reload ability without a kit")
	check(run.ability_slot("x")=="reload" or run.ability_slot("y")=="reload","equipping Revolver reserves an ability slot")
	firing(5.0,true)
	check(a.projs.size()==6 and a.weapon_fire.rounds==0,"Revolver stops after six rounds even while firing is held")
	var slot:="x" if run.ability_slot("x")=="reload" else "y"
	var sounds = root.get_node("Sfx")
	check(a.use_ability_slot(slot),"required X/Y action begins reload")
	check(sounds._last.has("revolver_reload") and not sounds._last.has("revolver_seat"), "reload plays its handling sound before the rounds seat")
	check(is_equal_approx(a.ability_cooldown("reload"), 0.2) and is_equal_approx(a.ability_cooldown_max("reload"), 0.2), "common Revolver starts a 0.2-second reload and the HUD uses the same duration")
	firing(0.1,true);check(a.projs.size()==6,"Revolver cannot fire during reload")
	firing(0.15,true);check(a.projs.size()>6,"firing resumes after the short reload completes")
	check(sounds._last.has("revolver_seat"), "reload completion plays the seating click")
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
	for part_id in [["ammo","recall_disc"],["frame","revolver"]]:
		run.unlocks.collect_blueprint(part_id[1],part_id[0])
	run.unlocks.bank_pending()
	check(not run.set_start("ammo",run.AMMO.find_custom(func(d):return d.id=="recall_disc")),"a discovered but unfunded blueprint is not yet a starting pick")
	for part_id in [["ammo","recall_disc"],["frame","revolver"]]:
		var cost: int = run.unlock_cost(part_id[1], part_id[0])
		run.intel.collect(cost)
		run.invest_unlock(part_id[1], cost, part_id[0])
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
