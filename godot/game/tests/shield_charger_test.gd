extends SceneTree
var Tactics
const Edited=preload("res://enemies/edited_art.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	Tactics=load("res://game/enemy_tactics.gd")
	var run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.character_studio=true;scene.arena.character_studio=true;await scene._select_game(1)
	var a=scene.arena;run.wave=3;scene._start_wave();a.teleport_arrival.reset(a)
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550;a.P.inv=0
	var e=a.make_enemy("swat_shield",600,550)
	check(e.behavior=="charger" and not e.ranged,"arena shield officer is a melee Charger, not the legacy rifle unit")
	check(e.hp<float(run.ET.swat_shield.hp)*run.tough_mult(),"Charger health is below the tougher legacy heavy")
	for state in ["idle","walk","run","attack","hurt","frozen","stunned","death","windup","charge","recover"]:
		var clip: Dictionary=Edited.clip("swat_shield",state)
		check(not clip.is_empty() and clip.metadata.normal_mode=="moge-2",state+" uses the reviewed normal-mapped replacement")
	e.action_cd=0;Tactics.tick(e,0.016,e.spd)
	check(e.action_phase=="windup" and is_equal_approx(e.action_t,0.55),"charge begins with a readable brace")
	var direction: Vector2=e.action_dir;var original_y: float=e.y
	a.P.y+=100;Tactics.tick(e,0.56,e.spd)
	check(e.action_phase=="rush" and e.action_dir==direction,"moving the player does not redirect the committed charge")
	var start_x: float=e.x;var hp: float=a.P.hp;Tactics.tick(e,0.1,e.spd)
	check(e.x>start_x+30 and is_equal_approx(e.y,original_y),"rush is fast and follows the locked direction")
	Tactics.tick(e,0.5,e.spd)
	check(e.action_phase=="recover" and a.P.hp==hp,"dodging the charge leaves a recovery opening")
	Tactics.tick(e,0.6,e.spd)
	check(e.action_phase=="" and e.action_cd>=2.5 and e.action_cd<=3.5,"another charge waits for its cooldown")
	check(a.ebul.is_empty(),"baton shield unit never fires rifle projectiles")
	e.x=600;e.y=550;e.action_phase="rush";e.action_t=0.55;e.action_dir=Vector2.RIGHT
	a.walls=[{"rect":Rect2(650,450,8,200),"open":false}]
	Tactics.tick(e,0.4,e.spd)
	check(e.x<=635.01 and e.action_phase=="recover","swept collision prevents a charge through a thin wall")
	e.gfx.merge({"speed":0.0,"dt":0.0,"seed":0.0});e.action_phase="windup";e.sync()
	check(e.gfx.state=="windup","brace phase displays its shield pose")
	e.action_phase="rush";e.sync();check(e.gfx.state=="charge","rush displays its held braced shield pose")
	check(is_equal_approx(scene.level_music.volume_db,-10.0),"run music uses the louder mix")
	var sfx=root.get_node("Sfx");sfx.play("charge")
	var player=sfx._players[(sfx._next+sfx._players.size()-1)%sfx._players.size()]
	check(is_equal_approx(player.volume_db,-4.0),"synth effects use the quieter mix")
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.markers.clear()
	a.P.x=a.AW*0.5;a.P.y=a.AH*0.5;a.studio_waves=true
	a.roster_spawned={"k9":true}
	for batch in 3:
		var seed_value:=492+batch
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var expected:=mini(rng.randi_range(1,3)+floori(run.wave/4.0),int(run.ET.swat_shield.get("group_size",99)))
		a._wave_spawn_rng.seed = seed_value
		a.roster_spawned.erase("swat_shield")
		var before: int=a.markers.size();a.spawn_group()
		check(a.markers.size()-before==expected,"spreading keeps the original shield group count")
	for i in a.markers.size():
		var marker=a.markers[i];check(marker.type=="swat_shield","forced shield group retains its type")
		check(not a.in_wall(marker.x,marker.y,20) and Vector2(marker.x,marker.y).distance_to(Vector2(a.P.x,a.P.y))>230,"spread spawn is valid and away from the player")
		for j in i:
			var other=a.markers[j]
			check(Vector2(marker.x,marker.y).distance_to(Vector2(other.x,other.y))>=a.ENEMY_SPAWN_SPACING,"shield spawns are separated across groups")
	for enemy in a.enemies:enemy.gfx.skip_corpse=true
	scene.free();print("SHIELD CHARGER TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
