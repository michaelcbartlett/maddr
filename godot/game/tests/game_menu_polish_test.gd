extends SceneTree
## Save-card navigation, safe deletion and unavailable-difficulty focus recovery.
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func tap(button: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down
		Input.parse_input_event(event);await process_frame
func capture(path: String) -> void:
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
func _run() -> void:
	var run=root.get_node("Run")
	run.save_slots=load("res://game/save_slots.gd").new(true)
	run.select_save_slot(1);run.save_slots.note_run();run.save_slots.note_wave(9)
	var kit=load("res://ui/ui_kit.gd")
	var fit:=Control.new();fit.theme=kit.theme();fit.size=kit.DESIGN;root.add_child(fit)
	var picker=load("res://ui/game_select.gd").new();fit.add_child(picker)
	picker.refresh();picker.focus_default();await process_frame
	check(root.gui_get_focus_owner()==picker.buttons[0],"active save receives initial focus")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner()==picker.buttons[1],"Right selects the adjacent save card")
	check(picker.delete_button.disabled,"empty save cannot be deleted")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==picker.buttons[3],"Down follows the save grid column")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==picker.back_button,"bottom row reaches Back even when Delete is disabled")
	await tap(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner()==picker.buttons[2],"Back returns to the save grid")
	picker.buttons[0].grab_focus();await tap(JOY_BUTTON_Y);await process_frame
	check(picker.delete_dialog.visible and picker.delete_dialog.get_cancel_button().has_focus(),"deletion opens a confirmation with No focused")
	await tap(JOY_BUTTON_A);await process_frame
	check(run.save_slots.summary(1).used and not picker.delete_dialog.visible,"accepting No preserves the save")
	if OS.get_cmdline_user_args().has("--screenshots"):await capture("res://../.local/ui-save-slots.png")
	picker.hide()
	var difficulty=load("res://ui/difficulty_screen.gd").new();fit.add_child(difficulty)
	run.difficulty=5;difficulty.refresh();difficulty.focus_default();await process_frame
	check(root.gui_get_focus_owner()==difficulty.buttons[0],"unavailable saved difficulty recovers to an unlocked choice")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==difficulty.back_button,"difficulty Back is controller accessible")
	await tap(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner()==difficulty.buttons[0],"difficulty Back returns to a playable choice")
	if OS.get_cmdline_user_args().has("--screenshots"):await capture("res://../.local/ui-difficulty.png")
	fit.free();print("GAME MENU POLISH: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
