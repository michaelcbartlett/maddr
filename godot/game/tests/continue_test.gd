extends SceneTree
const Slots=preload("res://game/save_slots.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func scene_new():
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene._return_to_title()
	return scene
func _run() -> void:
	var run=root.get_node("Run")
	run.save_slots=Slots.new(true);run._slot_memory.clear()
	var scene=scene_new()
	var settings=scene.title_s.find_children("*","Button",true,false).filter(func(b):return b.text=="Settings")
	check(scene.continue_button.disabled and root.gui_get_focus_owner()==scene.new_game_button,"fresh menu focuses New Game and disables Continue")
	check(settings.size()==1 and not settings[0].disabled,"Settings is available from the title")
	settings[0].grab_focus();settings[0].pressed.emit();await process_frame
	check(scene.state=="settings" and not paused,"title Settings opens without pausing the menu")
	scene.settings_s.closed.emit();await process_frame
	check(scene.state=="title" and settings[0].has_focus(),"closing Settings restores the title and its focused button")
	scene.new_game_button.pressed.emit()
	check(scene.state=="loading" and scene.loading_s.visible,"New Game paints loading before opening the picker")
	for i in 4:await process_frame
	check(scene.state=="game_select","New Game opens the four-slot picker")
	await scene._select_game(2);run.wave=4;run.scrap=123;run.build.items.append("offhand");run.recompute();scene._start_wave()
	var layout: Array = scene.arena.arena_level.props.map(func(p): return [p.kind, p.rect])
	var wave_theme: Dictionary = scene.arena.arena_level.theme.duplicate()
	var arrival: Vector2 = scene.arena.arena_level.spawn
	var opening_delays: Array = []
	for i in 4: opening_delays.append(scene.arena._next_spawn_delay())
	scene.arena.P.hp=13;scene.arena.P.x=312;scene.arena.wave_t=9
	var enemy=scene.arena.make_enemy("cop",500,500)
	scene._show("paused");scene._return_to_title()
	check(scene.state=="title" and not paused and not scene.continue_button.disabled,"suspended game enables Continue on the title")
	check(scene.arena.process_mode==Node.PROCESS_MODE_DISABLED,"the arena is frozen behind the menu")
	scene.continue_button.pressed.emit()
	check(scene.state=="play" and scene.arena.P.hp==13 and scene.arena.P.x==312 and scene.arena.wave_t==9,"Continue preserves exact live health, position and timer")
	check(is_instance_valid(enemy) and scene.arena.enemies.has(enemy),"Continue retains live enemies")
	# Serialize through the real atomic profile writer, then reconstruct all scene/run state.
	var disk=Slots.new(true);disk.persist=true;disk.directory="res://test-results/continue-selftest_%d"%Time.get_ticks_usec();disk.legacy_directory=disk.directory
	check(disk.activate(2),"persistent profile opens")
	var unlocks=load("res://game/unlocks.gd").new(run.RULES.unlocks,true)
	unlocks.path=disk.slot_path(2,"unlocks.json");unlocks.persist=true
	unlocks.unlocked=["item:phase_extender"];unlocks.prefunded=["item:phase_extender"]
	check(unlocks.save() and disk.save_resume(scene._wave_checkpoint),"wave checkpoint writes beside the current unlock schema")
	scene.free()
	var reload=Slots.new(true);reload.persist=true;reload.directory=disk.directory;reload.legacy_directory=disk.directory
	run.save_slots=reload;run._slot_memory.clear();run.new_run()
	scene=scene_new()
	check(not scene.continue_button.disabled,"Continue finds the last saved game after scene reconstruction")
	await scene._continue_game()
	check(scene.state=="play" and run.save_slots.active_slot==2 and run.wave==4 and run.scrap==123 and run.build.items.has("offhand"),"disk Continue skips slot selection and restores wave, money and build")
	check(scene.arena.wave_t==run.wave_len(4),"reopened combat resumes at the wave checkpoint")
	check(layout == scene.arena.arena_level.props.map(func(p): return [p.kind, p.rect]), "disk Continue restores the generated street layout")
	check(wave_theme == scene.arena.arena_level.theme and arrival == scene.arena.arena_level.spawn, "disk Continue restores the district arrival and weather")
	var restored_delays: Array = []
	for i in 4: restored_delays.append(scene.arena._next_spawn_delay())
	check(opening_delays == restored_delays, "disk Continue restores the wave's reinforcement cadence")
	check(int(run.save_slots.summary(2).runs_started)==0,"Continue does not count as a new run")
	scene._on_cleared();run.scrap=77;run.offers[0].sold=true;scene._return_to_title()
	var shop_checkpoint: Dictionary=run.save_slots.summary(2).resume
	check(shop_checkpoint.screen=="shop" and shop_checkpoint.run.scrap==77,"shop checkpoint captures purchases and next wave")
	scene.free();run.new_run()
	var shop_reload=Slots.new(true);shop_reload.persist=true;shop_reload.directory=disk.directory;shop_reload.legacy_directory=disk.directory
	run.save_slots=shop_reload;run._slot_memory.clear();scene=scene_new();await scene._continue_game()
	check(scene.state=="shop" and run.wave==5 and run.scrap==77 and run.offers[0].sold,"reopening the shop retains offers without rerolling")
	var bad: Dictionary=run.run_snapshot();bad.build.ammo=9999
	check(not run.valid_snapshot(bad),"invalid saved loadouts are rejected")
	var discounted: Dictionary=run.run_snapshot()
	discounted.offers=[{"it":run.ITEM.phase_extender.duplicate(true),"price":run.wave_price(18),"sold":false}]
	discounted.offers[0].it.c=18
	check(run.restore_snapshot(discounted) and run.offers[0].price==run.wave_price(9) and run.offers[0].it.c==9,"old shop checkpoints receive the new half-price dash upgrade without resetting the run")
	var widened: Dictionary=run.run_snapshot()
	widened.offers=[{"it":run.ITEM.flare.duplicate(true),"price":17,"sold":false}]
	widened.offers[0].it.desc="+100% shot width";widened.offers[0].it.add.widthPct=1.0
	check(run.restore_snapshot(widened) and run.offers[0].price==17 and run.offers[0].it.add.widthPct==2.0 and run.offers[0].it.desc=="+200% shot width","saved width offers receive the buff and current description while retaining their price")
	scene._game_over(false)
	check(run.save_slots.resume_games().is_empty(),"completed runs remove their Continue checkpoint")
	scene._return_to_title();check(scene.continue_button.disabled,"Continue is disabled after the run ends")
	scene.free();print("CONTINUE TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
