extends SceneTree
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var entrance=load("res://game/ironclad_arrival.gd")
	var run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);run.new_run();run.wave=5;scene._start_wave()
	var a=scene.arena;var e=a.make_enemy("boss",a.P.x+150,a.P.y)
	entrance.begin(e)
	check(e.hero=="ironclad" and e.arrival_t==entrance.DURATION,"Ironclad begins his own entrance clock")
	check(entrance.lift(e.arrival_t)>400.0,"entrance starts above the map")
	var hp: float=e.hp;a.hit(e,100.0)
	check(e.hp==hp,"he cannot be killed during the introductory drop")
	e.tick(0.4);check(not e.arrival_landed and a.ironclad_title_t==0.0,"title waits for the landing")
	e.tick(0.3)
	check(e.arrival_landed and a.shake>=14.0 and a.ironclad_title_t==1.6,"landing triggers camera shake and the name splat together")
	check(entrance.lift(e.arrival_t)==0.0,"the landing pose stays on the map")
	a.shake=0.0;a.ironclad_title_t=0.7;e.tick(0.2)
	check(a.shake==0.0 and a.ironclad_title_t==0.7,"holding the superhero pose does not retrigger impact")
	e.tick(0.5);check(e.arrival_t==0.0,"boss combat unlocks after the arrival hold")
	check(ResourceLoader.exists("res://fonts/bangers/Bangers-Regular.ttf"),"name splash uses the supplied Bangers font")
	check(scene.relay_s.SATELLITE.get_image().get_pixel(0,0).a==0.0,"replacement satellite has genuine transparency")
	for enemy in a.enemies:enemy.gfx.skip_corpse=true
	scene.free();print("IRONCLAD ARRIVAL TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
