extends SceneTree
## D-pad navigation must reach every button on the pause screen and the shop
## (playtest: Resume and Next Wave were unreachable on a controller).
var scene
var run
var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: " + label)
	else: print("ok: ", label)

func _tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new(); event.device = 0; event.button_index = button; event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await process_frame

func _focus() -> Control: return root.gui_get_focus_owner()

func _name(c: Control) -> String: return "<none>" if c == null else (c.text if c is Button else c.name)

func _run() -> void:
	run = root.get_node("Run"); preload("res://game/tests/support/funding.gd").fund_all(run)
	scene = load("res://game/main.tscn").instantiate(); root.add_child(scene); current_scene = scene
	scene.arena.set_process(false)
	await process_frame
	# ---- pause screen
	scene._show("play"); await process_frame
	scene._show("paused"); await process_frame; await process_frame
	var seen := {}
	seen[_name(_focus())] = true
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		await _tap(b); seen[_name(_focus())] = true
		print("pause after ", b, ": ", _name(_focus()))
	_check(seen.has("Resume"), "pause: D-pad can reach Resume (seen %s)" % [seen.keys()])
	scene.pause_s.get_meta("focus").grab_focus(); await process_frame
	await _tap(JOY_BUTTON_DPAD_DOWN); await _tap(JOY_BUTTON_DPAD_UP)
	_check(_name(_focus()) == "Resume", "pause: Down then Up returns to Resume (got %s)" % _name(_focus()))
	# ---- shop: four offers, Buy row Right walks the cards, then reaches Next Wave
	scene._show("play"); await process_frame
	scene._on_cleared(); await process_frame
	run.scrap = 1000
	var it: Dictionary = run.ITEM.values()[0]
	run.offers = []
	for i in 4: run.offers.append({"it": run.ITEM[["power_cell", "scope", "lead_coat", "regen"][i]] if run.ITEM.has(["power_cell", "scope", "lead_coat", "regen"][i]) else it, "price": 10, "sold": false})
	scene.shop_s.refresh(); await process_frame
	var buys: Array = scene.shop_s._offer_buy_buttons.keys(); buys.sort()
	scene.shop_s._offer_buy_buttons[buys[0]].grab_focus(); await process_frame
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focus() == scene.shop_s._offer_buy_buttons[buys[1]], "shop: Right from the first Buy goes to the second Buy (got %s)" % _name(_focus()))
	for i in 3: await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focus() == scene.shop_s.next_btn, "shop: Right past the last card reaches Next Wave (got %s)" % _name(_focus()))
	# ---- shop: three cards sold, the remaining one unaffordable; its Lock must still lead to Next Wave
	run.scrap = 2
	for i in 4: run.offers[i].sold = i != 1
	run.offers[1].price = 9
	scene.shop_s.refresh(); await process_frame
	scene.shop_s._offer_lock_buttons[buys[1]].grab_focus(); await process_frame
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check(_focus() == scene.shop_s.next_btn, "shop: with the others sold, Right from Lock reaches Next Wave (got %s)" % _name(_focus()))
	print("MENU NAV TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
