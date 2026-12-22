extends SceneTree
## Bank only survived-round Intel, then permanently fund discovered depot blueprints.
const Intel=preload("res://game/intel.gd")
const TEST_SAVE="user://intel_funding_selftest.json"
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+label)
func tap(button: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down;Input.parse_input_event(event);await process_frame
func _run() -> void:
	root.size=Vector2i(960,540)
	var run=root.get_node("Run")
	var bank=Intel.new(run.RULES.intel,true);bank.path=TEST_SAVE;bank.persist=true
	bank.collect_pending(3);bank.save()
	var loaded=Intel.new(run.RULES.intel,true);loaded.path=TEST_SAVE;loaded.persist=true;loaded.load_save()
	check(bank.pending==3 and bank.unspent==0 and loaded.pending==0 and loaded.unspent==0,"carried Intel cannot be spent or loaded from a profile save")
	check(bank.bank_pending(1) and bank.pending==0 and bank.unspent==4 and bank.earned_run==4,"surviving banks carried Intel and one clear reward")
	bank.collect_pending(9);bank.begin_run()
	check(bank.pending==0 and bank.unspent==4,"dying or starting another life loses carried Intel and keeps the bank")
	check(bank.invest("reinforced_clone",2,3) and bank.unspent==2 and bank.investment("reinforced_clone")==2,"partial investment debits exactly the chosen banked amount")
	check(not bank.blueprint_funded("reinforced_clone",3),"partial project remains unavailable")
	bank.load_save()
	check(bank.unspent==2 and bank.investment("reinforced_clone")==2 and bank.pending==0,"partial project and remaining bank survive reopening the profile")
	check(bank.invest("reinforced_clone",99,3) and bank.unspent==1 and bank.blueprint_funded("reinforced_clone",3),"completion spends only the remaining project cost")
	check(not bank.invest("reinforced_clone",1,3) and bank.unspent==1,"funded project cannot charge or receive a second investment")
	bank.collect_pending(5)
	check(bank.invest("focused_emitter",5,5) and bank.investment("focused_emitter")==1 and bank.unspent==0 and bank.pending==5,"pending dossiers cannot fund a project beyond the actual bank")
	# Failed writes cannot unlock a project, erase pending dossiers, or credit a clear reward.
	var bad=Intel.new(run.RULES.intel,true);bad.persist=true;bad.path="res://game/intel.gd/impossible.json"
	bad.unspent=4;bad.collect_pending(2)
	check(not bad.invest("reinforced_clone",3,3) and bad.unspent==4 and bad.investment("reinforced_clone")==0,"failed project save rolls back funding and its debit")
	check(not bad.bank_pending(1) and bad.pending==2 and bad.unspent==4 and bad.earned_run==0,"failed banking save retains carried Intel without spendable clear credit")
	# Existing old Intel JSON remains valid and starts with no projects.
	var file=FileAccess.open(TEST_SAVE,FileAccess.WRITE);file.store_string('{"version":1,"unspent":7,"alloc":{"cell":1}}');file.close()
	loaded.load_save();check(loaded.unspent==7 and loaded.points("cell")==1 and loaded.investments.is_empty(),"legacy Intel save migrates without inventing funded projects")
	file = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string('{"version":1,"unspent":7,"investments":{"reinforced_clone":2,"focused_emitter":5}}')
	file.close()
	loaded.load_save()
	check(loaded.unspent == 7 and loaded.investment("reinforced_clone") == 10 and loaded.blueprint_funded("focused_emitter", 25), "migration preserves partial and completed funding at the new costs")
	check(loaded.save(), "migrated funding can be persisted")
	loaded.load_save()
	check(loaded.investment("reinforced_clone") == 10 and loaded.investment("focused_emitter") == 25, "reopening an updated save never scales its funding twice")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	# Public investment gates require discovery before any Science is spent.
	run.save_slots=load("res://game/save_slots.gd").new(true);run._slot_memory.clear()
	check(run.select_save_slot(1),"activate isolated game slot")
	run.unlocks.reset();run.intel.reset();run.new_run();run.intel.collect(4)
	check(not run.invest_unlock("reinforced_clone",3) and run.intel.unspent==4,"undiscovered blueprint cannot consume Intel")
	check(run.unlocks.collect_blueprint("focused_emitter") and not run.invest_unlock("focused_emitter",1),"a carried blueprint cannot be funded before its wave is cleared")
	run.unlocks.discard_pending()
	check(run.note_wave_reached(5)==["item:reinforced_clone"],"reaching Ironclad secures Reinforced Clone even before the fight clears")
	check(not run.module_unlocked("reinforced_clone") and not run.item_available(run.ITEM.reinforced_clone),"discovery alone keeps project outside the depot")
	check(run.invest_unlock("reinforced_clone",1) and run.intel.investment("reinforced_clone")==1,"public API permits partial funding")
	check(not run.module_unlocked("reinforced_clone") and run.D.maxHp==30,"partial funding neither unlocks nor equips the module")
	var development_cost: int = run.unlock_cost("reinforced_clone")
	run.intel.collect(development_cost - 3)
	# Native UI offers project funding, then removes it from locked stock only after completion.
	var kit=load("res://ui/ui_kit.gd");var host=Control.new();host.theme=kit.theme();host.size=Vector2(960,540);root.add_child(host)
	var screen=load("res://ui/intel_screen.gd").new();host.add_child(screen)
	screen.catalog_filter.select(1);screen.open()
	for frame in 4:await process_frame
	screen._rows.reinforced_clone.grab_focus();screen._show_info("reinforced_clone")
	check(screen.invest_one.visible and screen.invest_rest.visible and screen.odds_l.text.contains("1 / %d" % development_cost),"discovered project exposes partial progress and real funding controls")
	check(not screen.rig_ids().has("reinforced_clone") and screen.catalog_ids().has("reinforced_clone"),"unfinished project appears in locked stock rather than riggable modules")
	for frame in 4:await process_frame
	if OS.get_cmdline_user_args().has("--render-check"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/first-run-balance/intel-funding.png")
	screen.invest_rest.pressed.emit()
	check(run.module_unlocked("reinforced_clone") and run.intel.unspent==1 and not screen.invest_one.visible,"fund remaining spends the exact balance and unlocks depot stock")
	check(run.build.items.count("reinforced_clone") == 1, "completing a project installs one free copy on this run")
	check(not screen.catalog_ids().has("reinforced_clone") and screen.rig_ids().has("reinforced_clone"),"funded blueprint becomes eligible for normal depot rigging")
	screen.open(screen.Section.BLUEPRINTS);screen._show_info("reinforced_clone")
	check(screen.reserve_btn.visible and screen.reserve_btn.text.begins_with("Clear"), "completing a project reserves it for the opening depot automatically")
	check(run.intel.depot_reservation=="reinforced_clone" and run.intel.unspent==1, "the automatic reservation costs no Science")
	screen.reserve_btn.pressed.emit()
	check(run.intel.depot_reservation=="", "the player can clear the automatic reservation")
	screen._show_info("reinforced_clone");screen.reserve_btn.pressed.emit()
	check(run.intel.depot_reservation=="reinforced_clone" and run.intel.unspent==1, "choosing a reservation costs no Science")
	run.new_run();run.open_shop_for_next_wave()
	var reserved: Dictionary = run.offers[0]
	check(run.offers.size()==4 and reserved.it.id=="reinforced_clone" and reserved.locked and reserved.price==20, "first depot holds the selected upgrade at its regular price and still has four offers")
	check(run.offers.any(func(o): return run.RULES.shop.early_support_ids.has(o.it.id)), "reserved blueprint leaves an opening support offer")
	check(run.intel.depot_reservation=="", "a stocked reservation is used up instead of following every new game")
	var depot: Dictionary = run.run_snapshot()
	check(run.restore_snapshot(depot) and run.depot_reservation_used and run.offers[0]==reserved, "Continue preserves the held offer and used reservation")
	run.toggle_offer_lock(0)
	run.open_shop_for_next_wave()
	check(run.depot_reservation_used and run.offers.all(func(o): return not o.get("locked", false)), "declining a reserved offer does not force another across later shops")
	run.new_run();run.open_shop_for_next_wave()
	check(run.offers.all(func(o): return not o.get("locked", false)), "a new game's opening depot starts with no held offers")
	run.toggle_depot_reservation("reinforced_clone")
	for frame in 3:await process_frame
	host.free()
	check(run.select_save_slot(2),"activate second isolated game slot")
	run.new_run()
	check(run.intel.unspent==0 and run.intel.investments.is_empty() and run.intel.depot_reservation=="" and not run.module_unlocked("reinforced_clone"),"bank, reservation and funded stock are isolated to each game slot")
	check(run.select_save_slot(1) and run.intel.unspent==1 and run.module_unlocked("reinforced_clone") and run.intel.depot_reservation=="reinforced_clone","returning to prior game restores its bank, reservation and investment")
	run.new_run();check(run.D.maxHp==30 and run.D.dmg==8,"permanent project unlock never creates automatic body bonuses")
	# A player can open the blueprint overlay with early clear rewards and top up with dossiers.
	run.unlocks.reset();run.intel.reset();run.new_run()
	for wave in 4:run.intel.bank_pending(int(run.RULES.intel.wave_clear))
	run.note_wave_reached(5)
	check(run.intel.unspent==4 and run.intel.unspent==development_cost and not run.module_unlocked("reinforced_clone"),"four clear rewards cover Reinforced Clone by the first Ironclad fight")
	run.intel.collect(development_cost + 1 - run.intel.unspent)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.character_studio=true;scene._enter_lab()
	var lab=scene.lab_s;lab.set_process(false)
	await tap(JOY_BUTTON_BACK);await process_frame
	check(lab.intel_s.visible and scene.state=="lab" and lab.intel_s.catalog_filter.selected==3,"View opens the lab's own funding overlay on the discovered blueprints")
	var feet: Vector2=lab.feet
	Input.action_press("move_right");lab.tick(0.2);Input.action_release("move_right");lab.enter_chamber()
	check(lab.feet==feet and lab.phase=="idle","funding overlay blocks lab movement and teleport launch")
	lab.intel_s._rows.reinforced_clone.grab_focus();lab.intel_s._show_info("reinforced_clone")
	await tap(JOY_BUTTON_DPAD_RIGHT);await process_frame
	check(root.gui_get_focus_owner()==lab.intel_s.invest_one,"controller navigates from the discovered blueprint to its funding actions")
	await tap(JOY_BUTTON_DPAD_RIGHT);await process_frame
	check(root.gui_get_focus_owner()==lab.intel_s.invest_rest,"controller navigates to Fund remaining without direct focus manipulation")
	await tap(JOY_BUTTON_A);await process_frame
	check(run.module_unlocked("reinforced_clone") and run.intel.unspent==1 and run.build.items.has("reinforced_clone"),"controller funds an upgrade from the lab and gets it free this run")
	await tap(JOY_BUTTON_B);await process_frame
	check(not lab.intel_s.visible and scene.state=="lab" and lab.phase=="idle" and lab.intel_btn.text.contains("1"),"Back closes funding and returns to the same lab with updated bank balance")
	await process_frame;scene.free();await process_frame
	print("INTEL FUNDING: %d checks; %d failures" % [checks,failures]);quit(1 if failures else 0)
