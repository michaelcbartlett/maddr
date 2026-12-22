extends SceneTree
const Edited=preload("res://enemies/edited_art.gd")
var AI
var Roster
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run():
	AI=load("res://game/expanded_enemy_ai.gd");Roster=load("res://game/arena_roster.gd")
	var run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true);run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);a._studio_allow=true;a.arena_run=true;a.studio_waves=true;a.state="play"
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550
	for kind in ["brute","brute_female","drone","undercover","fbi","police_captain","hero_ironclad","hero_surge","hero_witch","medic"]:
		for state in ["idle","walk","hurt","stunned","frozen","death"]:
			var clip: Dictionary=Edited.clip(kind,state)
			check(not clip.is_empty() and clip.metadata.normal_mode=="moge-2",kind+"/"+state+" is imported with MoGe")
		var sheet: Dictionary=EnemyArt.sheet(kind)
		check(sheet.kind==kind and sheet.albedo.get_height()<16384,kind+" builds a valid native atlas")
	for kind in ["cop_female","dog","swat_shield","brute","brute_female","drone","det","undercover","fbi","police_captain","hero_ironclad","hero_surge","hero_witch"]:
		var launch: Dictionary=Edited.clip(kind,"death_launch")
		check(not launch.is_empty() and launch.metadata.normal_mode=="moge-2" and int(launch.metadata.frame_count)==27 and int(launch.metadata.launch_air_frame)<int(launch.metadata.launch_land_frame),kind+" has its reviewed airborne and landing death poses")
	var launched=load("res://enemies/enemy_corpse.gd").new();launched.setup(EnemyArt.sheet("brute"),1,Vector2.ZERO,"",false);launched.launch(Vector2(400,0));launched._update_launch(0.2)
	check(launched.state=="death_launch" and launched.launch_height>0 and not launched.launch_meta.is_empty(),"strong-hit corpse uses the dedicated clip through its airborne arc");launched.free()
	for kind in ["cop_female","dog","swat_shield","brute","brute_female","undercover","fbi","police_captain","hero_ironclad","hero_surge","hero_witch"]:
		var melt: Dictionary=Edited.clip(kind,"death_melt")
		check(not melt.is_empty() and melt.metadata.normal_mode=="moge-2" and melt.metadata.source_clip!=Edited.clip(kind,"death").metadata.source_clip,kind+" has a dedicated MoGe radiation melt rather than a normal collapse")
	for row in Roster.ENTRIES:
		var first: int=row[1]
		if first>1:check(not Roster.available(a,first-1).any(func(r):return r[0]==row[0]),row[0]+" does not appear early")
	check(Roster.boss_for(5,1).id=="ironclad" and Roster.boss_for(10,1).id=="surge" and Roster.boss_for(20,1).id=="psychic","starting difficulty uses Ironclad, Surge, then Sandra Sinclair")
	check(Roster.boss_for(20,2).id=="ironclad" and Roster.boss_for(20,2).stage==2,"later difficulties end on the stronger Ironclad")
	check(Roster.boss_for(15,1)==null and Roster.boss_for(15,2).id=="witch","witch is reserved for later difficulties")
	var brute=a.make_enemy("brute",770,550);brute.action_cd=0;brute.atk_cd=0
	AI.tick(brute,0.016,brute.spd);check(brute.action_phase=="swing" and not brute.strike_profile().is_empty(),"brute uses its authored damaging combo")
	var drone=a.make_enemy("drone",500,550);drone.age=0
	var x: float=drone.x;AI.tick(drone,0.1,100);var slow: float=drone.x-x;drone.x=x;drone.age=50;AI.tick(drone,0.1,100)
	check(drone.x-x>slow*1.5,"pursuer drone accelerates with age")
	var undercover=a.make_enemy("undercover",650,550);undercover.shoot_cd=0
	a.ebul.clear();AI.tick(undercover,0.016,undercover.spd);undercover.shoot_cd=0;AI.tick(undercover,0.016,undercover.spd);undercover.shoot_cd=0;AI.tick(undercover,0.016,undercover.spd)
	check(a.ebul.size()==3 and Vector2(a.ebul[0].vx,a.ebul[0].vy).length()>300,"undercover fires three fast shots")
	undercover.x=750;undercover.atk_cd=0;AI.tick(undercover,0.016,undercover.spd)
	check(undercover.action_phase=="kick","undercover answers close approach with a kick")
	var captain=a.make_enemy("police_captain",650,550);captain.action_cd=0;brute.x=700
	AI.tick(captain,0.016,captain.spd);check(brute.buff_t>0 and captain.action_phase=="command","captain buffs nearby enemies")
	check(brute.outgoing_damage()>brute.dmg and brute.damage_taken("physical")<1.0,"captain's command increases offense and effective durability")
	var medic=a.make_enemy("medic",680,550);medic.action_cd=0;brute.hp=brute.max_hp-10
	var before: float=brute.hp;AI.tick(medic,0.016,medic.spd)
	check(brute.hp>before and medic.action_phase=="heal","medic heals a wounded ally")
	run.unlocks.highest_difficulty=5;run.set_difficulty(2);run.wave=20;var boss=a.make_enemy("boss",500,550)
	check(boss.hero=="ironclad" and boss.boss_stage==2,"wave-20 boss uses Ironclad's second stage")
	a.P.boss_spawned=true;a.P.hp=1000;a.P.inv=10;a.wave_t=0;a._update_play(0.01)
	check(a.state=="clear" and a.wave_t==0.0,"optional Ironclad encounter ends when time expires")
	boss.gfx.skip_corpse=true;boss.dead=true;boss.hp=0;a._update_play(0.01)
	check(a.state=="clear","optional encounter remains cleared after timeout")
	await process_frame;await process_frame;scene.free();await process_frame
	print("EXPANDED ROSTER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
