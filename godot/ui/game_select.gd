extends Control
## Native save picker with explicit, confirmed deletion.
signal chosen(slot: int)
signal back
signal delete_requested(slot: int)
var buttons: Array[Button]=[]
var message: Label
var back_button: Button
var delete_button: Button
var delete_dialog: ConfirmationDialog
var selected_slot:=1
var deleting_slot:=0
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=UiKit.screen(760);add_child(panel[0]);var column: VBoxContainer=panel[1]
	column.add_child(UiKit.title("SELECT GAME",34))
	column.add_child(UiKit.label("Load a game, or start in an empty slot.",14,UiKit.DIM,HORIZONTAL_ALIGNMENT_CENTER))
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",14);grid.add_theme_constant_override("v_separation",14);column.add_child(grid)
	for slot in range(1,5):
		var button:=UiKit.button("GAME %d"%slot,_choose.bind(slot))
		button.custom_minimum_size=Vector2(350,100);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.focus_entered.connect(func():selected_slot=slot;_update_delete())
		grid.add_child(button);buttons.append(button)
	message=UiKit.label("",13,UiKit.BAD,HORIZONTAL_ALIGNMENT_CENTER);column.add_child(message)
	delete_button=UiKit.button("Y / Delete · Delete selected game",request_delete,true);column.add_child(delete_button)
	back_button=UiKit.button("Back",func():back.emit(),true);back_button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;column.add_child(back_button)
	delete_dialog=ConfirmationDialog.new();delete_dialog.title="Delete game?";delete_dialog.ok_button_text="Yes";delete_dialog.cancel_button_text="No"
	delete_dialog.exclusive=true;delete_dialog.min_size=Vector2i(440,150);add_child(delete_dialog)
	delete_dialog.confirmed.connect(func():
		var slot:=deleting_slot;deleting_slot=0;delete_requested.emit(slot))
	delete_dialog.canceled.connect(func():deleting_slot=0;buttons[selected_slot-1].grab_focus())
func _choose(slot: int) -> void:
	if Run.save_slots.summary(slot).has("error"):
		message.text="Save unavailable. Press Y / Delete to remove it.";return
	chosen.emit(slot)
func refresh() -> void:
	message.text=""
	for index in buttons.size():
		var data: Dictionary=Run.save_slots.summary(index+1);var button:=buttons[index]
		if data.has("error"):
			button.text="GAME %d\nSave unavailable"%(index+1);button.tooltip_text=data.error
		elif not data.used:
			button.text="GAME %d\nEmpty · Start game"%(index+1);button.tooltip_text="Start a fresh game in this empty slot."
		else:
			var runs:=int(data.runs_started)
			button.text="GAME %d · Load\n%d %s · Best wave %d"%[index+1,runs,"run" if runs==1 else "runs",int(data.best_wave)]
			button.tooltip_text="Load this game's saved progress."
	_update_delete()
func _update_delete() -> void:
	if delete_button==null:return
	var data: Dictionary=Run.save_slots.summary(selected_slot)
	delete_button.disabled=not data.has("error") and not data.get("used",false)
	delete_button.focus_mode=Control.FOCUS_NONE if delete_button.disabled else Control.FOCUS_ALL   # Y still deletes; the D-pad skips it when empty
func request_delete() -> void:
	if not is_visible_in_tree() or delete_dialog.visible:return
	_update_delete()
	if delete_button.disabled:return
	deleting_slot=selected_slot
	delete_dialog.dialog_text="Delete Game %d and all its progress?\nThis cannot be undone."%deleting_slot
	delete_dialog.popup_centered()
	delete_dialog.get_cancel_button().call_deferred("grab_focus")
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or delete_dialog.visible:return
	var remove: bool=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y and event.pressed
	remove=remove or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_DELETE,KEY_Y])
	if remove:request_delete();get_viewport().set_input_as_handled()
func focus_default() -> void:
	selected_slot=maxi(1,Run.save_slots.active_slot)
	buttons[selected_slot-1].grab_focus();_update_delete()
