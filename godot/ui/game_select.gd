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
var _slot_labels: Array[Label]=[]
var _status_labels: Array[Label]=[]
var _progress_labels: Array[Label]=[]
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=UiKit.screen(760);add_child(panel[0]);var column: VBoxContainer=panel[1]
	column.add_child(UiKit.title("SELECT GAME",34))
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",14);grid.add_theme_constant_override("v_separation",14);column.add_child(grid)
	for slot in range(1,5):
		var button:=UiKit.button("GAME %d"%slot,_choose.bind(slot))
		button.custom_minimum_size=Vector2(350,108);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("normal",UiKit.box(Color("#111c1d"),UiKit.LINE,2,12))
		button.add_theme_stylebox_override("hover",UiKit.box(Color("#213325"),UiKit.NEON,2,12))
		button.focus_entered.connect(func():selected_slot=slot;_update_delete())
		button.mouse_entered.connect(func():button.grab_focus())
		grid.add_child(button);buttons.append(button)
		var content:=VBoxContainer.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);content.offset_left=16;content.offset_top=12;content.offset_right=-16;content.offset_bottom=-12
		content.add_theme_constant_override("separation",4);button.add_child(content)
		var name_l:=UiKit.label("GAME %02d"%slot,17,UiKit.TEXT);name_l.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(name_l);_slot_labels.append(name_l)
		var status_l:=UiKit.label("",12,UiKit.NEON);status_l.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(status_l);_status_labels.append(status_l)
		var progress_l:=UiKit.label("",11,UiKit.DIM);progress_l.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(progress_l);_progress_labels.append(progress_l)
	message=UiKit.label("",12,UiKit.BAD,HORIZONTAL_ALIGNMENT_CENTER);message.custom_minimum_size.y=16;column.add_child(message)
	var footer:=HBoxContainer.new();footer.add_theme_constant_override("separation",12);column.add_child(footer)
	back_button=UiKit.button("Back",func():back.emit(),true);back_button.custom_minimum_size.x=130;footer.add_child(back_button)
	var space:=Control.new();space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(space)
	delete_button=UiKit.button("Delete",request_delete,true);delete_button.add_theme_font_size_override("font_size",12);footer.add_child(delete_button)
	delete_dialog=ConfirmationDialog.new();delete_dialog.title="Delete game?";delete_dialog.ok_button_text="Yes";delete_dialog.cancel_button_text="No"
	delete_dialog.exclusive=true;delete_dialog.min_size=Vector2i(440,150);add_child(delete_dialog)
	delete_dialog.confirmed.connect(func():
		var slot:=deleting_slot;deleting_slot=0;delete_requested.emit(slot))
	delete_dialog.canceled.connect(func():deleting_slot=0;buttons[selected_slot-1].grab_focus())
	_wire_navigation()
func _choose(slot: int) -> void:
	if Run.save_slots.summary(slot).has("error"):
		message.text="Save unavailable.";return
	chosen.emit(slot)
func refresh() -> void:
	message.text=""
	for index in buttons.size():
		var data: Dictionary=Run.save_slots.summary(index+1);var button:=buttons[index]
		button.text="";button.tooltip_text=""
		if data.has("error"):
			_status_labels[index].text="SAVE UNAVAILABLE";_status_labels[index].add_theme_color_override("font_color",UiKit.BAD)
			_progress_labels[index].text="";button.tooltip_text=data.error
		elif not data.used:
			_status_labels[index].text="EMPTY SLOT";_status_labels[index].add_theme_color_override("font_color",UiKit.DIM)
			_progress_labels[index].text="Start a new game"
		else:
			var runs:=int(data.runs_started)
			_status_labels[index].text="CONTINUE GAME";_status_labels[index].add_theme_color_override("font_color",UiKit.NEON)
			_progress_labels[index].text="%d %s  ·  Best wave %d"%[runs,"run" if runs==1 else "runs",int(data.best_wave)]
			if data.get("resume") is Dictionary:
				var saved_run: Dictionary=data.resume.get("run",{})
				var saved_wave:=int(saved_run.get("wave",0))
				if saved_wave>0:_status_labels[index].text="CONTINUE · WAVE %d"%saved_wave
	_update_delete()

func _wire_navigation() -> void:
	# Keep the 2x2 grid predictable even if a footer action is disabled.
	for index in buttons.size():
		var button:=buttons[index]
		var left:=index-1 if index%2==1 else index
		var right:=index+1 if index%2==0 else index
		var up:=index-2 if index>=2 else index
		button.focus_neighbor_left=button.get_path_to(buttons[left]);button.focus_neighbor_right=button.get_path_to(buttons[right])
		button.focus_neighbor_top=button.get_path_to(buttons[up])
		button.focus_neighbor_bottom=button.get_path_to(buttons[index+2] if index<2 else back_button)
	back_button.focus_neighbor_top=back_button.get_path_to(buttons[2])
	back_button.focus_neighbor_left=back_button.get_path_to(back_button)
	back_button.focus_neighbor_bottom=back_button.get_path_to(back_button)
	back_button.focus_neighbor_right=back_button.get_path_to(delete_button)
	delete_button.focus_neighbor_left=delete_button.get_path_to(back_button)
	delete_button.focus_neighbor_top=delete_button.get_path_to(buttons[3])
	delete_button.focus_neighbor_right=delete_button.get_path_to(delete_button)
	delete_button.focus_neighbor_bottom=delete_button.get_path_to(delete_button)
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
