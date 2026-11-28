extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var app=load("res://noir/game_app.gd").new();root.add_child(app)
	check(app.state=="menu" and is_instance_valid(app.menu),"main menu opens above lab")
	check(not app.world.is_physics_processing(),"menu freezes the playable character")
	app._resume();app.world.set_physics_process(true);app.state="lab"
	check(app.hud.lab,"lab has its own readable instructions")
	app._show_street();app.world.set_physics_process(false)
	check(app.state=="street" and not app.hud.lab,"street gets gameplay HUD")
	check(app.world.player_health==30 and app.world.wave==1,"fresh street starts at full health and wave one")
	check(is_equal_approx(app.world.shot_interval(),.52/1.15),"menu flow keeps the original weapon cadence")
	app.world._take_player_damage(30)
	check(app.world.player_health==0,"fatal damage reaches defeat state")
	await app.transition("lab")
	check(app.state=="lab" and app.deaths==1,"defeat returns to a fresh lab body")
	check(app.world.player.position.z> -5,"respawn starts inside lab rather than on departure trigger")
	app.world.set_physics_process(false)
	await app.transition("street")
	app.world.set_physics_process(false)
	check(app.world.player_health==30 and app.world.kills==0,"leaving lab restores the doctor and resets encounter")
	check(app.world.enemy_shots.is_empty(),"old enemy projectiles do not survive a respawn")
	paused=true;app._menu(true)
	check(app.world.process_mode==Node.PROCESS_MODE_PAUSABLE,"pause stops world physics")
	app._resume();check(not paused,"resume returns control")
	# Enemy projectiles move on the same ground plane, respect world geometry,
	# and use the shared damage invulnerability rule.
	app.world.player_invulnerability=0
	var at:Vector3=app.world.player.position+Vector3.UP*app.world.SHOT_HEIGHT
	app.world._revolver_shot(at-Vector3.RIGHT,Vector3.RIGHT,3)
	await physics_frame
	app.world._update_enemy_shots(.2)
	check(app.world.player_health==27,"revolver projectile damages player on crossing")
	check(app.world.enemy_shots.is_empty(),"revolver projectile expires on hit")
	print("NOIR GAME LOOP: ",checks," checks, ",failures," failures")
	app.queue_free();await process_frame;quit(1 if failures else 0)
