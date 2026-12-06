extends SceneTree
## Real mid-wave menu input, assignment, cooldown preservation and modal layout.
var run: Node
var scene: Node
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)

func settle() -> void:
	for i in 4: await process_frame

func button(button_index: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new(); event.button_index = button_index; event.pressed = down
		Input.parse_input_event(event); await process_frame

func key(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new(); event.physical_keycode = keycode; event.keycode = keycode; event.pressed = down
		Input.parse_input_event(event); await process_frame

func _run() -> void:
	root.size = Vector2i(960, 540)
	run = root.get_node("Run"); run.save_slots = load("res://game/save_slots.gd").new(true); run.new_run()
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.set_process(false); scene.arena.set_process(false)
	run.consumables_owned = {"disguise": true, "grenade": true, "tesla_coil": true}
	run.recompute(); run.assign_ability("grenade", "x"); run.assign_ability("tesla_coil", "y")
	scene._start_wave(); scene.arena.set_process(false)
	var arena: Node = scene.arena
	arena.spawn_t = 9999; arena.crate_t = 9999; arena.civ_t = 9999
	arena.wave_t = 12.5; arena.P.hp = 17; arena.action_cooldown = 3.25
	arena.consumables.cooldowns = {"grenade": 4.25, "tesla_coil": 7.5}; arena.consumables.use_cd = 0.2
	var wave: int = run.wave; var scrap: int = run.scrap
	var charges: Dictionary = run.consumable_charges.duplicate(true)
	var cooldowns: Dictionary = arena.consumables.cooldowns.duplicate(true)
	var boss_cooldown: float = arena.action_cooldown
	await key(KEY_TAB); await settle()
	check(scene.state == "abilities" and paused and scene.ability_s.visible, "Tab opens a paused mid-wave ability screen")
	check(arena.visible and arena.P.hp == 17 and arena.wave_t == 12.5, "the same arena, health and wave timer remain in place")
	check(scene.ability_s._buttons.size() == 6, "every owned ability offers both X and Y assignments")
	check(scene.ability_s.slots_l.text.contains("Chem Beaker") and scene.ability_s.slots_l.text.contains("Tesla Coil"), "current slot assignments are named")
	check(root.gui_get_focus_owner() is Button and scene.ability_s.is_ancestor_of(root.gui_get_focus_owner()), "opening gives the controller a live menu action")
	check(arena.consumables.cooldowns == cooldowns and arena.action_cooldown == boss_cooldown, "opening never resets ability cooldowns")
	var swap: Button = scene.ability_s._buttons["tesla_coil:x"]
	swap.grab_focus(); await button(JOY_BUTTON_A); await settle()
	check(run.ability_slot("x") == "tesla_coil" and run.ability_slot("y") == "grenade", "controller A swaps an ability from the other slot")
	check(root.gui_get_focus_owner() == scene.ability_s._buttons["tesla_coil:x"], "assignment keeps focus on the rebuilt live button")
	check(arena.consumables.cooldowns == cooldowns and run.scrap == scrap and run.consumable_charges == charges, "assigning costs nothing and preserves cooldowns and charges")
	await button(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == scene.ability_s._buttons["tesla_coil:y"], "D-pad moves between X and Y columns")
	await button(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner() == scene.ability_s._buttons["grenade:y"], "D-pad moves between ability rows")
	await button(JOY_BUTTON_X); await button(JOY_BUTTON_Y)
	check(arena.consumables.cooldowns == cooldowns and arena.consumables.grenades.is_empty() and arena.consumables.coils.is_empty(), "combat ability buttons do not fire while the menu is open")
	await button(JOY_BUTTON_B); await settle()
	check(scene.state == "play" and not paused and not scene.ability_s.visible, "controller B resumes the current wave")
	check(run.wave == wave and arena.wave_t == 12.5 and arena.P.hp == 17, "resume does not restart the wave or restore health")
	check(arena.consumables.cooldowns == cooldowns and arena.action_cooldown == boss_cooldown, "closing preserves each cooldown")
	check(not Input.is_action_just_pressed("dash") and not Input.is_action_pressed("dash"), "closing with B cannot leak a dash press")
	await button(JOY_BUTTON_BACK); await settle()
	check(scene.state == "abilities" and paused, "Select/View opens the ability screen")
	await button(JOY_BUTTON_BACK); await settle()
	check(scene.state == "play" and not paused, "Select/View toggles back to the same wave")
	await key(KEY_TAB); await settle(); await key(KEY_TAB); await settle()
	check(scene.state == "play" and not paused, "Tab closes the modal before native focus navigation consumes it")

	# Empty builds still have a clear path back to play; large inventories scroll in one panel.
	run.consumables_owned.clear(); run.build.items = []; run.recompute()
	scene._open_abilities(); await settle()
	check(scene.ability_s._buttons.is_empty() and root.gui_get_focus_owner() == scene.ability_s.resume_btn, "empty inventory explains where abilities come from and focuses Resume")
	await key(KEY_ESCAPE); await settle()
	check(scene.state == "play" and not paused, "Escape resumes from an empty ability screen")
	run.consumables_owned = {"disguise": true, "grenade": true, "tesla_coil": true, "shrink_pill": true, "enlarge_pill": true}
	run.build.items = ["iron_slam", "zigzag", "teleport"]; run.recompute()
	scene._open_abilities(); await settle()
	var menu: Control = scene.ability_s
	check(menu._buttons.size() == run.owned_abilities().size() * 2, "kit and blueprint abilities share the assignment menu")
	check(menu._panel.get_global_rect().position.y >= 0 and menu._panel.get_global_rect().end.y <= 540, "full ability inventory fits inside the 960x540 viewport")
	check(menu.scroll.get_v_scroll_bar().max_value > menu.scroll.size.y, "large ability inventories scroll")
	var last_id: String = run.owned_abilities().back()
	menu._buttons[last_id + ":y"].grab_focus(); await settle()
	check(menu.scroll.scroll_vertical > 0, "focusing a lower ability scrolls it into view")
	menu.resume_btn.grab_focus(); await button(JOY_BUTTON_A); await settle()
	check(scene.state == "play" and not paused, "A on Resume returns to combat")
	if OS.get_cmdline_user_args().has("--render-check"):
		scene._open_abilities(); await settle(); await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../.local/shop-overhaul"))
		root.get_texture().get_image().save_png("res://../.local/shop-overhaul/ability-loadout.png")
		scene._close_abilities()
	scene.free(); print("ABILITY LOADOUT TESTS: %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
