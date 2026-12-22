extends SceneTree
var checks:=0
var failures:=0
var scene
var a
var run
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func activate() -> void:
	a.consumables.use_cd=0.0;a.consumables.cooldowns.erase("disguise");run.consumables_owned["disguise"]=true
	check(a.consumables.use_ability(a,"disguise"),"disguise activates")
func _run() -> void:
	seed(20261124);run=root.get_node("Run")
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);a=scene.arena;a.set_process(false);run.new_run();scene._start_wave()
	a.walls=[];a.spawn_t=10000;a.civ_t=10000;a.crate_t=10000;a.P.x=800;a.P.y=550
	var seen:={};var previous:=-1
	for i in 40:
		activate();var outfit: int=a.consumables.disguise_variant;seen[outfit]=true
		check(outfit>=0 and outfit<4 and outfit!=previous,"random outfit is valid and does not immediately repeat")
		previous=outfit
	check(seen.size()==4,"all four supplied outfits participate in the random choice")
	check(a.consumables.cooldown("disguise")==run.ABILITY_COOLDOWNS.disguise,"each use starts the disguise cooldown")
	a._sync_villain()
	check(not a.villain.visible and a.disguise_view.visible,"the selected disguise replaces the scientist and his weapons")
	check(a.disguise_view.sprite.texture!=null,"the disguise uses the supplied character art")
	var before:=Vector2(a.P.x,a.P.y)
	Input.action_press("move_right");a._update_play(0.1);Input.action_release("move_right")
	check(a.P.x>before.x and a.P.disguise_t>0.0,"ordinary walking preserves the disguise")
	for action in ["fire","fire_off","dash","shove","detonate"]:
		# The off-hand trigger only counts as an action with a gun mounted there.
		run.build.off={"kind":"gun","ammo":0,"frame":0,"items":[]} if action=="fire_off" else null
		activate();Input.action_press(action);a._update_play(0.016);Input.action_release(action)
		check(a.P.disguise_t==0.0,action+" ends disguise before its action")
		a.dash.reset();a.shove.reset();a.boss_move.clear();a.state="play"
	# An ability on X or Y ends the disguise as it fires (disguise itself is the exception).
	run.consumables_owned["grenade"]=true;run.recompute();run.assign_ability("grenade","y")
	activate();a.consumables.use_cd=0.0;a.consumables.cooldowns.erase("grenade")
	check(a.use_ability_slot("y") and a.P.disguise_t==0.0 and a.consumables.grenades.size()==1,"an ability on Y ends disguise and still fires")
	a.consumables.grenades.clear()
	activate();a.consumables.use_cd=0;run.consumables_owned["shrink_pill"]=true
	a.consumables.use_ability(a,"shrink_pill")
	check(a.P.disguise_t==0.0 and a.P.size_scale<1.0,"another ability breaks disguise and still performs its effect")
	activate();a.P.inv=0.0;a.dash.reset();a.hurt_player(1.0)
	check(a.P.disguise_t==0.0,"taking damage restores the normal hurt animation instead of needing disguise hurt art")
	activate();a.consumables.tick(a,4.1,false);a._sync_villain()
	check(a.P.disguise_t==0 and a.villain.visible and not a.disguise_view.visible,"expiration restores the normal scientist")
	check(not a.consumables.smoke_puffs.is_empty(),"disguise expiration produces the same smoke reveal")
	a.consumables.tick(a,0.7,false);check(a.consumables.smoke_puffs.is_empty(),"smoke expires without accumulating")
	a.consumables.reset();check(a.consumables.disguise_variant==-1 and a.consumables.smoke_puffs.is_empty(),"new waves clear disguise visuals")
	scene.free();print("DISGUISE TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
