extends SceneTree
var Witch
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run():
	Witch=load("res://game/witch_boss.gd")
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.character_studio=true;scene.arena.character_studio=true;await scene._select_game(1)
	var a=scene.arena;a.set_process(false);a._studio_allow=true;run.wave=15;run.difficulty=2
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.P.x=900;a.P.y=550;a.P.hp=1000;a.P.inv=0
	var e=a.make_enemy("boss",600,550);e.arrival_t=0;e.action_cd=0;e.attack_cycle=0
	check(e.hero=="witch","witch replaces the later-difficulty wave-15 boss")
	Witch.tick(e,0.01,e.spd);check(e.action_phase=="witch_throw","bottle has a readable windup")
	Witch.tick(e,0.8,e.spd);check(a.witch_effects.size()==1 and a.witch_effects[0].kind=="bottle","throw creates an arcing bottle aimed at the committed location")
	Witch.update(a,0.9);check(a.witch_effects.size()==1 and a.witch_effects[0].kind=="cloud","landing creates a noxious cloud")
	Witch.update(a,0.1);check(a.P.poison_t>0.0,"cloud exposure poisons the player")
	a.P.poison_t=0;a.P.poison_dps=0;a.dash.t=0.2;Witch.update(a,0.1)
	check(a.P.poison_t==0.0,"phasing through a cloud avoids new poison exposure")
	a.dash.reset();Witch.update(a,4.1);check(a.witch_effects.is_empty(),"cloud expires")
	e.action_phase="witch_magic";e.action_t=0;e.action_target=Vector2(a.P.x,a.P.y);a.ebul.clear();Witch.tick(e,0.01,e.spd)
	check(a.ebul.size()==3 and a.ebul.all(func(b):return b.has("poison")),"magic volley consists of three poisonous purple blasts")
	e.action_phase="witch_beam";e.action_t=2.8;e.action_dir=Vector2.RIGHT;e.shoot_cd=1;a.P.x=600;a.P.y=950
	Witch.tick(e,0.1,e.spd)
	check(absf(e.action_dir.angle()-0.06)<0.001,"tracking beam turns slowly enough to orbit")
	e.face=1;var right: Array=Witch.beam_origins(e);e.face=-1;var left: Array=Witch.beam_origins(e)
	check(is_equal_approx(right[0].x-e.x,e.x-left[0].x) and right[0].y==left[0].y,"spell origins mirror with the authored hands")
	check(right[0].distance_to(right[1])>20.0 and right[0].y>e.y-56,"two hand beams replace the old face-height strip")
	EnemyView.update(e)
	check(e.gfx.witch_beams.size()==2 and e.gfx.witch_beams.all(func(b):return b.visible and b.material is ShaderMaterial),"channel uses two rounded shader beams")
	e.action_phase="witch_recover";EnemyView.update(e)
	check(e.gfx.witch_beams.all(func(b):return not b.visible),"spell beams disappear as soon as channeling ends")
	a.witch_effects=[{"kind":"cloud","at":Vector2(600,950),"t":2.0,"life":4.0,"dmg":3.0,"owner":e}];e.dead=true;Witch.update(a,0.1)
	check(a.witch_effects.is_empty(),"defeating the witch clears her remaining hazards")
	await process_frame;scene.free();await process_frame
	print("WITCH BOSS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
