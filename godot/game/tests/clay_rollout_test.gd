extends SceneTree
## Clay rollout: the switch spawns finished clay sets in place of the pixel ones (same type, stats and AI),
## leaves everything else alone, and clay sprites draw with their grounding shadow.
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);var a=scene.arena;a.set_process(false);a.character_studio=true;a.studio_outdoors=true;a.studio_waves=true;a.arena_run=true
	run.wave=4;scene._start_wave();a.spawn_t=9999
	a.arena_clay_ready=false
	var plain=a.make_enemy("det",900,900)
	check(plain.spr=="det","with the switch off, detectives keep their pixel art")
	a.arena_clay_ready=true;a.arena_female_cop_ready=false
	var cop=a.make_enemy("cop",1000,900);var det=a.make_enemy("det",1100,900);var dog=a.make_enemy("k9",1200,900)
	check(cop.spr=="cop_clay" and det.spr=="det_clay","with the switch on, cops and detectives spawn in clay")
	check(dog.spr!="dog_clay","enemies without a clay set are unchanged")
	check(cop.type=="cop" and det.type=="det" and cop.max_hp==a.make_enemy("cop",1300,900).max_hp,"clay is appearance only: same type and stats")
	seed(5);a.arena_clay_ready=false;var px=a.make_enemy("det",900,950)
	seed(5);a.arena_clay_ready=true;var cx=a.make_enemy("det",900,950)
	check(cx.spr=="det_clay" and is_equal_approx(cx.spd,px.spd),"clay detectives move at the pixel detective's speed (same roll)")
	for e in [cop,det]:
		e.arrival_t=0;e.sync();e.queue_redraw()
	await process_frame;await process_frame
	check(cop.gfx.has("clay_shadow") and det.gfx.has("clay_shadow"),"clay sprites draw a soft cast shadow")
	var b: Dictionary=load("res://enemies/clay_ground.gd").boots(EnemyArt.sheet("cop_clay"),"idle",0)
	check(absf(b.boots[0].x-b.boots[1].x)>4.0 and absf(b.boots[0].y)<12.0 and absf(b.boots[1].y)<20.0,"both boots are found near the foot point")
	var meta: Dictionary=EnemyArt.Sheets.EditedArt.clip("det_clay","walk").metadata
	check(is_equal_approx(float(meta.fps),18.0),"the clay detective's walk keeps the pixel stride timing")
	for state in ["death","death_poison","death_burnt","death_melt"]:
		check(EnemyArt.Sheets.EditedArt.has("cop_clay",state),"clay cop has "+state)
	scene.free();await process_frame
	print("CLAY ROLLOUT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
