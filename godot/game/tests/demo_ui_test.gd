extends SceneTree
const Slots=preload("res://game/save_slots.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func _run() -> void:
	print("DEMO UI TEST START")
	ProjectSettings.set_setting("game/demo_enabled",true)
	ProjectSettings.set_setting("game/demo_last_wave",15)
	ProjectSettings.set_setting("game/steam_app_id","")
	ProjectSettings.set_setting("game/steam_store_url","")
	var run=root.get_node("Run");run.save_slots=Slots.new(true);run._slot_memory.clear()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene._return_to_title()
	check(not scene.title_s.settings_button.disabled,"title Settings is available")
	check(scene.title_s.wishlist_button.disabled and scene.steam_url()=="","missing Steam page has an honest unavailable state")
	scene.title_s.settings_button.grab_focus();scene._open_settings();await process_frame
	check(scene.state=="settings" and scene.settings_s.visible and not scene.arena.visible,"title opens settings without activating gameplay")
	scene._close_settings();await process_frame
	check(scene.state=="title" and scene.title_s.settings_button.has_focus(),"closing settings restores caller focus")
	await scene._select_game(1);run.wave=14;scene._start_wave()
	var remaining: float=scene.arena.wave_t;var day: int=scene.arena.studio_time
	for code in [KEY_5,KEY_8,KEY_9]:
		var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=true;scene.arena._unhandled_input(event)
	check(scene.arena.wave_t==remaining and scene.arena.studio_time==day and run.wave==14,"numeric gameplay bindings cannot trigger studio shortcuts in a real run")
	scene._on_cleared()
	check(scene.state=="shop" and run.wave==15,"wave 14 opens the final demo shop")
	scene._start_wave();scene._show("paused");var timer: float=scene.arena.wave_t;var health: float=scene.arena.P.hp
	scene._open_settings();await process_frame
	check(scene.state=="settings" and paused and scene.arena.visible,"pause Settings keeps the battlefield frozen and visible")
	scene._close_settings();check(scene.state=="paused" and paused and scene.arena.wave_t==timer and scene.arena.P.hp==health,"settings returns to pause without advancing the run")
	Input.action_press("dash");Input.action_press("fire");scene._resume()
	check(not Input.is_action_pressed("dash") and not Input.is_action_pressed("fire"),"menu activation inputs cannot leak into resumed combat")
	scene._resume();scene._on_cleared();await process_frame
	check(scene.state=="demo_end" and scene.demo_s.visible and not scene.shop_s.visible,"clearing wave 15 shows demo debrief instead of wave 16 shop")
	check(run.wave==15 and scene.arena.state=="over" and not scene.arena.visible,"demo ends gameplay at wave 15")
	check(run.save_slots.resume_games().is_empty(),"completed demo removes the old combat checkpoint")
	check(run.save_slots.summary(1).story_flags.get("demo_complete",false),"demo completion persists in the active profile")
	check(run.save_slots.summary(1).wins==0,"demo completion does not count as a full-game victory")
	check(scene.demo_s.replay_button.has_focus() and scene.demo_s.wishlist_button.disabled,"demo has a usable default focus without a Steam page")
	scene._return_to_title();check(scene.continue_button.disabled,"finished demo cannot continue beyond its boundary")
	run.wave=16;scene._start_wave();check(scene.state=="demo_end","older checkpoints beyond wave 15 cannot bypass the demo ending")
	var checkpoint={"version":1,"screen":"shop","run":run.run_snapshot(),"character_studio":scene.character_studio,"arena_run":scene.arena.arena_run,"campaign_entry":scene.arena.campaign_entry}
	scene._restore_game({"slot":1,"checkpoint":checkpoint})
	check(scene.state=="demo_end" and run.save_slots.resume_games().is_empty(),"restoring an older wave 16 shop also respects the demo boundary")
	ProjectSettings.set_setting("game/steam_app_id","123456");scene._show("title")
	check(scene.steam_url()=="https://store.steampowered.com/app/123456/" and not scene.title_s.wishlist_button.disabled,"configuring Steam activates the correct store destination without launching it")
	ProjectSettings.set_setting("game/demo_enabled",false);run.wave=15;scene._start_wave();scene._on_cleared()
	check(scene.state=="shop" and run.wave==16,"full-game configuration retains progression beyond the demo")
	scene.free();await process_frame;await process_frame
	print("DEMO UI: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
