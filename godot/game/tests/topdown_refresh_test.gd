extends SceneTree
var failures:=0
var checks:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run"); preload("res://game/tests/support/funding.gd").fund_all(run)
	run.save_slots=load("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.lab_s.set_process(false)
	check(not ProjectSettings.get_setting("art/negative_space"),"normal top-down startup retains full color")
	check(scene.get_children().any(func(n):return n.get_script()==load("res://fx/color_grade.gd")),"world color finish is installed")
	run.new_run()
	for wave in [1,8,20]:
		run.wave=wave
		for pair in [["boots",12.0],["kit_shrink_pill",32.0],["kit_enlarge_pill",40.0]]:
			var expected:=roundi((float(pair[1])/3.0)*(1.0+float(run.RULES.shop.price_growth)*(run.shop_wave()-1)))
			check(run.wave_price(run.ITEM[pair[0]].c)==expected,"pill offer is one third before wave scaling: "+pair[0])
		for pair in [["shrink_pill",14.0],["enlarge_pill",18.0]]:
			var id: String=pair[0]
			var expected:=roundi((float(pair[1])/3.0)*(1.0+float(run.RULES.shop.price_growth)*(run.shop_wave()-1)))
			run.consumables_owned[id]=true;run.consumable_charges[id]=0;run.scrap=expected
			check(run.buy_consumable(id) and run.scrap==0 and run.consumable_charges[id]==1,"pill refill pays the reduced displayed price: "+id)
	check(run.CONSUMABLE_PRICES.grenade==10 and run.CONSUMABLE_PRICES.disguise==14,"other consumable prices stay intact")
	run.new_run();run.scrap=1000
	check(not run.item_available(run.ITEM.gLaser),"an extra barrel cannot repeat the primary ammo")
	run.build.items=["gBullet"];run.recompute()
	check(not run.item_available(run.ITEM.gBullet),"an installed extra barrel is not offered again")
	check(not run.part_available(run.part_def("ammo",1)),"ammo swap cannot repeat an installed barrel")
	run.build.items=["bionic_arm","offhand"];run.build.off={"kind":"gun","ammo":2,"frame":0,"items":[]};run.recompute()
	check(not run.item_available(run.ITEM.gRazor) and not run.part_available(run.part_def("ammo",2)),"off-hand ammo is excluded from barrels and swaps")
	run.build.items.append("gBullet");run.recompute();run.wave=16
	for roll in 20:
		run.gen_offers()
		check(not run.offers.any(func(o):return run.owned_ammo_offer(o.it)),"generated shop excludes all carried ammo")
	run.offers=[{"it":run.ITEM.gRazor,"price":1,"sold":false},{"it":run.ITEM.thermite,"price":1,"sold":false}]
	scene.shop_s.refresh()
	check(scene.shop_s.offers_box.get_child_count()==1,"stale duplicate ammo cards are hidden without hiding upgrades")
	check(not run.buy(0),"stale duplicate ammo cannot be purchased")
	check(run.buy(1),"ordinary stackable upgrades remain purchasable")
	run.build.items=["thermite","thermite","thermite"];run.recompute()
	check(is_equal_approx(float(run.S.burn),9.0),"three Thermite Tanks give nine base burn damage per second")
	scene._show("lab")
	var storm=scene.lab_s.storm;storm.set_process(false);storm.rng.seed=21
	check(storm.rain.stream!=null and storm.thunder.stream!=null,"lab has recorded rain and thunder streams")
	storm.flash()
	check(storm.flash_power()>0.9 and storm.thunder_delay>0.0 and storm.thunder_events==0,"lightning precedes thunder")
	storm.tick(0.05)
	check(float(scene.lab_s.scenery.window.material.get_shader_parameter("storm_flash"))>0.0,"lightning reaches the window material")
	storm.tick(2.0)
	check(storm.thunder_events==1 and storm.flash_power()==0.0,"thunder follows once and the flash decays")
	storm.flash();scene._show("title")
	check(storm.thunder_delay<0.0 and not storm.rain.playing and not storm.thunder.playing,"leaving lab stops weather audio and pending thunder")
	var review=load("res://topdown_art_review.tscn").instantiate();root.add_child(review)
	check(review.group=="isolated" and review.sheet_cache.has("fbi"),"review opens directly on isolated art")
	for group in ["reference","isolated","legacy"]:
		review.show_group(group)
		check(review.sheet_cache.size()>0,"review group loads: "+group)
	review.free();scene.free()
	print("TOPDOWN REFRESH: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
