extends SceneTree
## Audio routing, remap conflicts, preference round trips and capture cancellation.
var checks := 0
var failures := 0
var screen

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + description)
	else: print("ok: ", description)

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new(); event.physical_keycode = code; event.keycode = code; event.pressed = true; return event

func _run() -> void:
	var preferences = root.get_node("Settings"); var controls = root.get_node("Controls")
	_check(preferences.memory_only, "script runs never read or write the player's settings")
	preferences.set_volume("Music", 0.31)
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.31), "music slider controls the dedicated music bus")
	preferences.set_volume("SFX", 0.0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "zero effects silences effects without silencing music")
	preferences.set_muted(true)
	_check(AudioServer.is_bus_mute(0) and controls.muted, "master mute is shared with the gameplay hotkey")
	preferences.set_muted(false)
	_check(not AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "unmuting preserves a zero-volume channel")
	_check(controls.rebind("dash", _key(KEY_Z)) == "", "keyboard gameplay input can be rebound")
	_check(controls.action_label("dash", "keyboard") == "Z" and controls.action_label("dash", "pad") == "B", "rebind changes only the selected device")
	_check(not InputMap.action_has_event("dash", _key(KEY_SHIFT)), "old keyboard input is removed")
	var conflicting := controls.rebind("fire", _key(KEY_Z)) as String
	_check(conflicting.contains("Dash") and controls.action_label("fire", "keyboard") == "LMB", "conflicts report the occupied action and preserve its binding")
	_check(controls.rebind("dash", _key(KEY_ESCAPE)) != "" and InputMap.action_has_event("pause", _key(KEY_ESCAPE)), "Escape remains available for pause and cancel")
	var pad := InputEventJoypadButton.new(); pad.button_index = JOY_BUTTON_LEFT_STICK; pad.pressed = true
	_check(controls.rebind("dash", pad) == "" and controls.action_label("dash", "pad") == "L3", "controller buttons can be mapped independently")
	var aim_axis := InputEventJoypadMotion.new(); aim_axis.axis = JOY_AXIS_RIGHT_X; aim_axis.axis_value = 1.0
	_check(controls.rebind("dash", aim_axis) != "", "right stick remains dedicated to aim")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.local/ui-pass"))
	var path := "res://../.local/ui-pass/settings-test.cfg"
	_check(preferences.save(path) == OK, "preferences serialize to an isolated test path")
	controls.reset_bindings(); preferences.reset_audio()
	_check(controls.action_label("dash", "keyboard") == "Shift", "reset restores default bindings")
	preferences.load_preferences(path); preferences.apply_bindings()
	_check(is_equal_approx(preferences.volume("Music"), 0.31) and controls.action_label("dash", "keyboard") == "Z" and controls.action_label("dash", "pad") == "L3", "audio and both device bindings survive a disk round trip")
	controls.restore_bindings({"dash": [{"type": "key", "code": KEY_ESCAPE}]})
	_check(controls.action_label("dash", "keyboard") == "Z", "corrupt preferences do not partially erase live mappings")
	var host := Control.new(); host.theme = load("res://ui/ui_kit.gd").theme(); host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(host)
	screen = load("res://ui/settings_screen.gd").new(); host.add_child(screen); screen.open(); await process_frame
	_check(screen.visible and screen.sliders.size() == 4 and screen.binding_buttons.size() == controls.REMAPPABLE.size() * 2, "settings provides every audio channel and both device binding columns")
	screen._show_tab("controls"); screen._begin_capture("dash", "keyboard")
	screen._input(_key(KEY_M))
	_check(controls.capturing and not preferences.muted and screen.capture_hint.text.contains("reserved"), "capture suppresses mute and explains reserved inputs")
	screen._input(_key(KEY_ESCAPE)); await process_frame
	_check(not controls.capturing and not screen.capture_panel.visible and root.gui_get_focus_owner() == screen.binding_buttons["dash:keyboard"], "cancel restores controller focus to the binding button")
	screen._begin_capture("dash","keyboard");var cancel_pad:=InputEventJoypadButton.new();cancel_pad.button_index=JOY_BUTTON_A;cancel_pad.pressed=true;screen._input(cancel_pad)
	_check(not controls.capturing,"controller accept cancels a keyboard binding capture")
	screen._begin_capture("dash","pad");screen._input(_key(KEY_ENTER))
	_check(not controls.capturing,"keyboard accept cancels a controller binding capture")
	screen._begin_capture("dash", "keyboard"); screen._input(_key(KEY_V))
	_check(controls.action_label("dash", "keyboard") == "V" and not controls.capturing, "capture commits a valid input and closes its modal")
	if OS.get_cmdline_user_args().has("--screenshots"):
		screen._show_tab("audio"); await _capture("res://../.local/ui-pass/settings-audio.png")
		screen._show_tab("controls"); screen.focus_default(); await _capture("res://../.local/ui-pass/settings-controls.png")
		screen._begin_capture("dash", "pad"); await _capture("res://../.local/ui-pass/settings-capture.png"); screen._cancel_capture()
	host.free(); controls.reset_bindings(); preferences.reset_audio()
	for player in root.get_node("Sfx")._players: player.stop()
	await create_timer(0.1).timeout
	print("SETTINGS / CONTROLS TESTS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)

func _capture(path: String) -> void:
	await process_frame; await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
