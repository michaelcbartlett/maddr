extends SceneTree
const Slots=preload("res://game/save_slots.gd")
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func tap(button: JoyButton):
	for down in [true,false]:
		var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down;Input.parse_input_event(event);await process_frame
func _run():
	var run=root.get_node("Run");run.save_slots=Slots.new(true);run._slot_memory.clear()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false)
	check(scene.new_game_button.text=="Select Game","title names the picker Select Game")
	await scene._select_game(1);run.wave=4;run.scrap=123;scene._start_wave()
	scene._return_to_title();scene._continue_screen=""
	await scene._open_game_select();await scene._select_game(1)
	check(scene.state=="play" and run.wave==4 and run.scrap==123,"occupied slot loads its checkpoint rather than resetting the run")
	check(run.save_slots.summary(1).runs_started==1,"loading a slot does not count another run")
	scene.arena.P.hp=13;scene._return_to_title()
	await scene._open_game_select();await scene._select_game(1)
	check(scene.arena.P.hp==13 and scene.state=="play","selecting the suspended game preserves its live state")
	scene._return_to_title();await scene._open_game_select();await process_frame
	var picker=scene.game_select_s;picker.buttons[0].grab_focus();await process_frame
	await tap(JOY_BUTTON_Y);await process_frame
	check(picker.delete_dialog.visible and run.save_slots.summary(1).used,"Y opens a confirmation without deleting anything")
	check(picker.delete_dialog.get_cancel_button().has_focus(),"No is the safe default")
	await tap(JOY_BUTTON_A);await process_frame
	check(not picker.delete_dialog.visible and run.save_slots.summary(1).used,"A on No retains the save")
	await tap(JOY_BUTTON_Y);await process_frame
	picker.delete_dialog.get_ok_button().grab_focus();await tap(JOY_BUTTON_A);await process_frame
	check(not run.save_slots.summary(1).used and run.save_slots.active_slot==0,"Yes deletes only the selected save")
	check(scene._continue_screen=="" and scene._saved_game().is_empty(),"deleted games cannot return through Continue")
	check(picker.buttons[0].has_focus() and picker.delete_button.disabled,"deletion returns focus to the now empty slot")
	await tap(JOY_BUTTON_Y);check(not picker.delete_dialog.visible,"empty slots cannot be deleted")
	await scene._select_game(1)
	check(run.wave==1 and run.scrap==0 and run.unlocks.best_wave<=1,"the cleared slot starts with fresh progress")
	scene._show("loading");var before: float=scene.loading_s.elapsed
	for i in 5:await process_frame
	check(scene.loading_s.elapsed>before and scene.loading_s.activity.clock==scene.loading_s.elapsed,"the relay animation advances on loading frames")
	# Persistent deletion is restricted to a private test directory, never player saves.
	var disk=Slots.new(true);disk.persist=true;disk.directory="res://test-results/delete-selftest_%d"%Time.get_ticks_usec();disk.legacy_directory=disk.directory.path_join("legacy")
	DirAccess.make_dir_recursive_absolute(disk.legacy_directory)
	var old:=FileAccess.open(disk.legacy_directory.path_join("intel.json"),FileAccess.WRITE);old.store_string('{"version":1,"unspent":9,"alloc":{}}');old.close()
	check(disk.activate(1) and disk.activate(2),"isolated disk slots are created")
	disk.note_wave(8)
	check(disk.delete_slot(1) and not disk.summary(1).used and disk.summary(2).best_wave==8,"disk deletion leaves the other slot unchanged")
	check(FileAccess.file_exists(disk.legacy_directory.path_join("intel.json")),"deletion preserves the original legacy file")
	var reload=Slots.new(true);reload.persist=true;reload.directory=disk.directory;reload.legacy_directory=disk.legacy_directory
	check(not reload.summary(1).used and not reload.summary(1).legacy,"a deleted Game 1 stays empty after reload instead of reimporting legacy data")
	check(reload.activate(1) and not FileAccess.file_exists(reload.slot_path(1,"intel.json")),"starting again cannot restore the deleted Intel")
	check(not disk.delete_slot(0) and not disk.delete_slot(5),"invalid slots cannot delete data")
	scene.free();print("SAVE MENU: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
