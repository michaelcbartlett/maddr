extends SceneTree
const Fire=preload("res://game/surge_fire.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run");run.new_run();run.wave=10
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);a.start_wave();a.state="play"
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=800;a.P.y=550;a.P.inv=0;a.dash.reset()
	var boss=a.make_enemy("boss",1100,550);boss.hero="surge";boss.fire_cd=0
	boss.tick(0.016)
	check(boss.action_phase=="fire_brace" and boss.fire_points.size()==4,"Surge prepares three connected box sides")
	var locked: PackedVector2Array=boss.fire_points.duplicate();a.P.y+=100
	Fire.tick(boss,0.5)
	check(boss.action_phase=="fire_run" and boss.fire_points==locked,"run path locks before the player dodges")
	for frame in 300:
		Fire.tick(boss,0.016)
		if boss.action_phase=="fire_recover":break
	check(boss.action_phase=="fire_recover" and not a.fire_trails.is_empty(),"physical fast runs leave fire and end in recovery")
	check(boss.fire_cursor==4,"all three sides finish without sealing the fourth escape side")
	check(a.ebul.size()>=5,"finishing the box fires a lightning fan at the villain")
	var segment={"a":Vector2(900,500),"b":Vector2(900,600),"t":4.5,"dmg":5.0,"owner":boss}
	a.fire_trails=[segment.duplicate()];a.P.x=1000;a.P.y=550;a.P.inv=0
	var hp: float=a.P.hp
	Fire.update(a,0.016,Vector2(800,550),false)
	check(a.P.hp<hp,"walking fully across a line between frames still takes damage")
	a.fire_trails=[segment.duplicate()];a.P.hp=hp;a.P.inv=0
	Fire.update(a,0.016,Vector2(800,550),true)
	check(a.P.hp==hp,"dash crossing is safe even when both endpoints are beyond the line")
	a.P.x=900;a.P.inv=0;Fire.update(a,0.016,Vector2(900,550),false)
	check(a.P.hp<hp,"standing on the fire after dashing takes damage")
	a.fire_trails=[segment.duplicate()];a.fire_trails[0].t=0.001;a.P.hp=hp;a.P.inv=0
	Fire.update(a,0.016,Vector2(900,550),false)
	check(a.fire_trails.is_empty() and a.P.hp==hp,"expired fire cannot damage")
	a.fire_trails=[segment.duplicate()];boss.dead=true;Fire.update(a,0.016,Vector2(900,550),false)
	check(a.fire_trails.is_empty() and a.P.hp==hp,"defeating Surge clears his fire")
	check(not Fire.crossing(Vector2(800,450),Vector2(1000,450),Vector2(900,500),Vector2(900,600),15),"nearby movement outside the flame width stays safe")
	a.fire_trails=[segment.duplicate()];a.start_wave();check(a.fire_trails.is_empty(),"next wave clears all old fire")
	for enemy in a.enemies:enemy.gfx.skip_corpse=true
	scene.free();print("SURGE FIRE: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
