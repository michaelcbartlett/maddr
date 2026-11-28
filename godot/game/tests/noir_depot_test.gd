extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	root.size=Vector2i(960,540)
	var app=load("res://noir/game_app.gd").new();root.add_child(app)
	app._resume();app._show_street();app.world.set_physics_process(false)
	var world:Node3D=app.world
	var base_damage:float=world.projectile_stats().damage
	var base_interval:float=world.shot_interval()
	var campaign:Node=root.get_node("Run")
	var legacy_snapshot:Dictionary=campaign.run_snapshot()
	check(not world.buy_module("long_barrel"),"purchases are rejected during combat")
	# A real kill produces collectable currency, rather than crediting the wallet.
	world.cop.take_damage(1000,Vector3.RIGHT,"blaster",1.0)
	check(world.scrap==0 and not world.pickups.is_empty(),"kill drops physical scrap without immediate payment")
	var value:=0
	for pickup in world.pickups:value+=pickup.value
	check(value==int(campaign.ET.cop.scrap),"drop preserves the configured enemy scrap value")
	world.player.position=Vector3(-10,0,8)
	world._update_scrap(.3)
	check(world.scrap==0,"distant drops stay on the street")
	world.player.position=world.pickups[0].position
	world._update_scrap(.1)
	check(world.scrap>0,"walking near a drop collects it")
	world.drop_scrap(Vector3(10,0,8),7)
	var remaining:=0
	for pickup in world.pickups:remaining+=pickup.value
	var before:int=world.scrap
	world.player_health=12;world._revolver_shot(Vector3.ZERO,Vector3.RIGHT,3)
	world.wave_left=.001;world._physics_process(.01)
	check(app.state=="shop" and paused and world.awaiting_purchase,"wave expiry freezes combat and opens the depot")
	check(world.wave==1 and world.wave_left==0,"next wave waits for player confirmation")
	check(world.scrap==before+remaining and world.pickups.is_empty(),"wave clear settles all remaining loot once")
	check(world.enemy_shots.is_empty() and world.projectiles.is_empty() and world.enemies.is_empty(),"clear removes combat hazards")
	var settled:int=world.scrap;world.finish_wave()
	check(world.scrap==settled,"repeated wave-clear signal cannot duplicate scrap")
	world.scrap=0
	check(not world.buy_module("long_barrel") and world.module_levels.is_empty(),"unaffordable module cannot grant stats")
	check(not world.buy_module("missing"),"unknown module is rejected")
	world.scrap=100;app.depot.refresh()
	await process_frame;await process_frame
	check(app.depot.purchase_buttons.size()==4,"shop exposes three compatible modules and repairs")
	var purchase:Button=app.depot.purchase_buttons.long_barrel
	purchase.pressed.emit()
	check(world.scrap==92 and world.rig.barrel_variant==1,"purchase button charges the displayed price and fits the barrel")
	check(is_equal_approx(world.projectile_stats().damage,base_damage*1.25),"fitted barrel increases real projectile damage")
	check(world.buy_module("long_barrel") and world.scrap==76,"next module level uses the displayed escalating price")
	before=world.scrap
	check(not world.buy_module("long_barrel") and world.scrap==before,"max level rejects duplicate charges")
	check(world.buy_module("fast_capacitor") and is_equal_approx(world.shot_interval(),base_interval/1.2),"capacitor changes the real firing cooldown")
	check(world.buy_module("impact_rail") and is_equal_approx(world.projectile_stats().strength,1.5),"side rail increases real shot knockback")
	check(world.buy_module("repair") and world.player_health==22,"repair restores health")
	check(world.buy_module("repair") and world.player_health==30,"repair clamps to maximum health")
	before=world.scrap
	check(not world.buy_module("repair") and world.scrap==before,"full-health repair cannot consume currency")
	for sector in 8:
		var facing:Vector3=world.sector_vector(sector);world.rig.update(.3,facing,facing)
		var grip:Vector3=world.rig.to_global(world.rig.gun.transform*world.rig.grip_offset)
		check(world.camera.unproject_position(grip).distance_to(world.camera.unproject_position(world.rig.hand_card_point))<.05,"upgraded blaster remains attached in facing %d"%sector)
		check(absf(world.rig.muzzle().y-world.player.global_position.y-world.SHOT_HEIGHT)<.001,"upgraded muzzle stays on the combat plane")
	for viewport_size in [Vector2i(960,540),Vector2i(1280,720)]:
		root.size=viewport_size;app.depot.refresh()
		await process_frame;await process_frame
		check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(app.depot.next_button.get_global_rect()),"next-wave button stays inside viewport")
		for button in app.depot.purchase_buttons.values():
			check(button.size.x>300 and button.size.y>=104,"purchase cards remain legible")
	app.depot.next_button.pressed.emit();world.set_physics_process(false)
	check(app.state=="street" and not paused and world.wave==2,"next-wave button resumes combat exactly once")
	check(world.scrap==before and world.rig.barrel_variant==2 and world.player_health==30,"purchases, health and unspent scrap carry into next wave")
	app._next_wave();check(world.wave==2,"duplicate next-wave input is harmless")
	# Preview hotkeys must not bypass purchased loadouts.
	var debug_key:=InputEventKey.new();debug_key.keycode=KEY_F1;debug_key.pressed=true
	world._unhandled_key_input(debug_key)
	check(world.rig.barrel_variant==2,"preview hotkeys cannot grant free upgrades in gameplay")
	check(campaign.run_snapshot()==legacy_snapshot,"illustrated depot leaves campaign state untouched")
	world.player_health=0;world.finish_wave()
	check(not world.awaiting_purchase,"fatal damage cannot open a purchasing break")
	await app.transition("lab")
	app._show_street();app.world.set_physics_process(false)
	check(app.world.scrap==0 and app.world.module_levels.is_empty(),"new clone starts a new loadout and wallet")
	print("NOIR DEPOT: %d checks, %d failures"%[checks,failures])
	app.queue_free();await process_frame;quit(1 if failures else 0)
