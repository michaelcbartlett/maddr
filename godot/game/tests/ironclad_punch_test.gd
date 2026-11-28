extends SceneTree
var failures:=0
var checks:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false)
	var run=root.get_node("Run");run.new_run();run.wave=5;scene._start_wave()
	var iron=a.make_enemy("boss",a.P.x-60,a.P.y);iron.charge_t=10;iron.slam_cd=10
	a.P.inv=0;a.P.hp=1000
	var hp: float=a.P.hp
	iron._boss_ai(0.01,60,0,60,iron.spd)
	check(iron.punch_t>0.0 and a.P.hp==hp,"proximity punch begins with a readable wind-up")
	iron._boss_ai(0.31,60,0,60,iron.spd)
	check(a.P.hp<hp,"punch damages a nearby player at its strike frame")
	hp=a.P.hp;a.P.inv=0;iron._boss_ai(0.1,60,0,60,iron.spd)
	check(a.P.hp==hp,"one punch cannot strike twice during its recovery")
	iron.punch_t=0;iron.punch_cd=0;iron._boss_ai(0.01,60,0,60,iron.spd)
	a.P.y+=140;hp=a.P.hp;a.P.inv=0;iron._boss_ai(0.31,60,140,152,iron.spd)
	check(a.P.hp==hp,"sidestepping the punch wind-up avoids damage")
	a.P.y-=140;iron.punch_t=0;iron.punch_cd=0;iron.x=a.P.x-250;iron.charge_t=-0.2
	iron._boss_ai(0.01,250,0,250,iron.spd)
	check(iron.punch_t==0.0,"punch does not interrupt a long-range charge wind-up")
	scene.queue_free();await process_frame;await process_frame
	print("IRONCLAD PUNCH: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
