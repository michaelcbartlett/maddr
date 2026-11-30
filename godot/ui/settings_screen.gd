extends Control
## Live audio mixing and device-specific bindings; menu navigation is always available.
signal closed

var audio_tab: Button
var controls_tab: Button
var audio_body: VBoxContainer
var controls_body: VBoxContainer
var controls_scroll: ScrollContainer
var status: Label
var restore_button: Button
var back_button: Button
var mute_button: CheckButton
var sliders: Dictionary = {}
var percentages: Dictionary = {}
var binding_buttons: Dictionary = {}
var capture_panel: Control
var capture_hint: Label
var capture_cancel: Button
var _tab := "audio"
var _capture_action := ""
var _capture_source := ""
var _return_focus: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hide()
	var screen := UiKit.screen(820); add_child(screen[0]); var body: VBoxContainer = screen[1]
	body.add_theme_constant_override("separation", 8)
	var heading := UiKit.label("LAB PREFERENCES", 32, UiKit.NEON); heading.add_theme_font_override("font", UiKit.display()); body.add_child(heading)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); body.add_child(tabs)
	audio_tab = UiKit.button("Audio", _show_tab.bind("audio")); audio_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL; audio_tab.custom_minimum_size.y = 36; tabs.add_child(audio_tab)
	controls_tab = UiKit.button("Controls", _show_tab.bind("controls"), true); controls_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL; controls_tab.custom_minimum_size.y = 36; tabs.add_child(controls_tab)
	audio_body = VBoxContainer.new(); audio_body.custom_minimum_size.y = 265; audio_body.add_theme_constant_override("separation", 12); body.add_child(audio_body)
	for bus in Settings.BUSES: _audio_row(bus)
	mute_button = CheckButton.new(); mute_button.text = "Mute all audio"; mute_button.custom_minimum_size.y = 34
	mute_button.toggled.connect(func(value): Settings.set_muted(value)); audio_body.add_child(mute_button)
	controls_body = VBoxContainer.new(); controls_body.custom_minimum_size.y = 265; controls_body.add_theme_constant_override("separation", 4); body.add_child(controls_body)
	var headings := HBoxContainer.new(); controls_body.add_child(headings)
	for column in [["ACTION", 220], ["KEYBOARD / MOUSE", 255], ["CONTROLLER", 255]]:
		var label := UiKit.label(column[0], 11, UiKit.DIM); label.custom_minimum_size.x = column[1]; headings.add_child(label)
	controls_scroll = ScrollContainer.new(); controls_scroll.custom_minimum_size.y = 217; controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; controls_scroll.follow_focus = true; controls_body.add_child(controls_scroll)
	var rows := VBoxContainer.new(); rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rows.add_theme_constant_override("separation", 5); controls_scroll.add_child(rows)
	for action in Controls.REMAPPABLE: _binding_row(rows, action)
	status = UiKit.label("", 11, UiKit.DIM); status.custom_minimum_size.y = 27; body.add_child(status)
	var footer := HBoxContainer.new(); footer.add_theme_constant_override("separation", 10); body.add_child(footer)
	restore_button = UiKit.button("Restore audio defaults", _restore, true); restore_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; footer.add_child(restore_button)
	back_button = UiKit.button("Done", _close); back_button.custom_minimum_size = Vector2(210, 38); footer.add_child(back_button)
	_build_capture()
	Settings.changed.connect(_refresh_audio); Controls.bindings_changed.connect(_refresh_bindings)
	visibility_changed.connect(func():
		if not visible: _cancel_capture())
	_show_tab("audio")

func _audio_row(bus: String) -> void:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); row.custom_minimum_size.y = 32; audio_body.add_child(row)
	var label := UiKit.label("Sound effects" if bus == "SFX" else bus, 14, UiKit.TEXT); label.custom_minimum_size.x = 170; row.add_child(label)
	var slider := HSlider.new(); slider.min_value = 0; slider.max_value = 100; slider.step = 1
	slider.custom_minimum_size = Vector2(340, 30); slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.tooltip_text = "Adjust %s volume" % label.text; slider.accessibility_name = label.text + " volume"
	var track := UiKit.box(Color("#0c1518"), UiKit.LINE, 1, 1); track.content_margin_top = 3; track.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", UiKit.box(UiKit.NEON.darkened(0.35), UiKit.NEON, 0, 1))
	slider.add_theme_stylebox_override("grabber_area_highlight", UiKit.box(UiKit.NEON, UiKit.NEON, 0, 1))
	row.add_child(slider); sliders[bus] = slider
	var percentage := UiKit.label("", 14, UiKit.NEON, HORIZONTAL_ALIGNMENT_RIGHT); percentage.custom_minimum_size.x = 55; row.add_child(percentage); percentages[bus] = percentage
	slider.value_changed.connect(func(value): Settings.set_volume(bus, value / 100.0); _saved_status())

func _binding_row(rows: VBoxContainer, action: String) -> void:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); rows.add_child(row)
	var label := UiKit.label(Controls.REMAPPABLE[action], 12, UiKit.TEXT); label.custom_minimum_size = Vector2(212, 34); label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(label)
	for source in ["keyboard", "pad"]:
		var button := UiKit.button("", _begin_capture.bind(action, source), true); button.custom_minimum_size = Vector2(245, 34); button.add_theme_font_size_override("font_size", 12)
		button.tooltip_text = "Change %s for %s" % [Controls.REMAPPABLE[action], "keyboard / mouse" if source == "keyboard" else "controller"]
		row.add_child(button); binding_buttons[action + ":" + source] = button

func _build_capture() -> void:
	capture_panel = Control.new(); capture_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); capture_panel.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(capture_panel); capture_panel.hide()
	var shade := ColorRect.new(); shade.color = Color(0, 0, 0, 0.88); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); capture_panel.add_child(shade)
	var center := CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); capture_panel.add_child(center)
	var panel := PanelContainer.new(); panel.custom_minimum_size.x = 650; center.add_child(panel)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 16); panel.add_child(box)
	var heading := UiKit.label("ASSIGN INPUT", 32, UiKit.NEON); heading.add_theme_font_override("font", UiKit.display()); box.add_child(heading)
	capture_hint = UiKit.label("", 14, UiKit.TEXT); capture_hint.custom_minimum_size.y = 100; box.add_child(capture_hint)
	box.add_child(UiKit.label("Esc / Start cancels.", 11, UiKit.DIM))
	capture_cancel = UiKit.button("Cancel", _cancel_capture, true); box.add_child(capture_cancel)

func open() -> void:
	show(); _refresh_audio(); _refresh_bindings(); _saved_status(); call_deferred("focus_default")

func focus_default() -> void:
	if _tab == "audio": (sliders["Master"] as Control).grab_focus()
	else:
		(binding_buttons["move_up:keyboard"] as Control).grab_focus()
		controls_scroll.scroll_vertical = 0

func _show_tab(tab: String) -> void:
	_tab = tab; audio_body.visible = tab == "audio"; controls_body.visible = tab == "controls"
	audio_tab.text = "● Audio" if tab == "audio" else "Audio"; controls_tab.text = "● Controls" if tab == "controls" else "Controls"
	if is_instance_valid(restore_button): restore_button.text = "Restore audio defaults" if tab == "audio" else "Restore control defaults"
	_refresh_audio(); _refresh_bindings()
	if is_instance_valid(status): _saved_status()
	if visible: focus_default()

func _refresh_audio() -> void:
	for bus in sliders:
		(sliders[bus] as HSlider).set_value_no_signal(Settings.volume(bus) * 100.0)
		(percentages[bus] as Label).text = "%d%%" % roundi(Settings.volume(bus) * 100.0)
	if is_instance_valid(mute_button): mute_button.set_pressed_no_signal(Settings.muted)
	if is_instance_valid(status): _saved_status()

func _refresh_bindings() -> void:
	for key in binding_buttons:
		var parts: PackedStringArray = key.split(":")
		(binding_buttons[key] as Button).text = Controls.action_label(parts[0], parts[1])

func _saved_status() -> void:
	status.text = "" if Settings.last_error == OK else "Could not save preferences."
	status.visible = Settings.last_error != OK
	status.add_theme_color_override("font_color", UiKit.BAD)

func _restore() -> void:
	if _tab == "audio": Settings.reset_audio()
	else: Controls.reset_bindings()
	_saved_status()

func _begin_capture(action: String, source: String) -> void:
	_capture_action = action; _capture_source = source; _return_focus = binding_buttons[action + ":" + source]
	Controls.capturing = true; capture_panel.show()
	capture_hint.text = "%s\n\n%s" % [Controls.REMAPPABLE[action], "Press a key or mouse button." if source == "keyboard" else "Press a controller button, trigger, or move the left stick."]
	capture_cancel.grab_focus()

func _cancel_capture() -> void:
	if _capture_action == "": return
	_capture_action = ""; Controls.capturing = false
	if is_instance_valid(capture_panel): capture_panel.hide()
	if visible and is_instance_valid(_return_focus): _return_focus.grab_focus()

func _close() -> void:
	_cancel_capture(); closed.emit()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if _capture_action != "":
		# Pointer access to Cancel must remain live while ordinary clicks are bind candidates.
		if event is InputEventMouseMotion: return
		if event is InputEventMouseButton and capture_cancel.get_global_rect().has_point(event.position): return
		get_viewport().set_input_as_handled()
		if event.is_echo(): return
		if (event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
			_cancel_capture(); return
		# The other device can activate Cancel without stealing a bindable input.
		if (_capture_source=="keyboard" and event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]) or (_capture_source=="pad" and event is InputEventKey and event.pressed and (event.keycode==KEY_ENTER or event.physical_keycode==KEY_ENTER)):
			_cancel_capture();return
		var candidate := false
		if _capture_source == "keyboard": candidate = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed()
		else: candidate = (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.7)
		if not candidate: return
		var error := Controls.rebind(_capture_action, event)
		if error != "": capture_hint.text = Controls.REMAPPABLE[_capture_action] + "\n\n" + error; return
		_cancel_capture(); _saved_status(); return
	if event.is_action_pressed("menu_back") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled(); _close()
