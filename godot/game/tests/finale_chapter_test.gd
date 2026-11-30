extends SceneTree
## Arena run chapters: street 1–5, bank 6–10, street 11–15, then the difficulty's heist for waves 16–20.
const Bank=preload("res://levels/bank_hall.gd")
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
	var themes: Array=run.RULES.finale.themes
	check(themes.size()==5 and run.RULES.finale.names.size()==5,"one finale heist per difficulty")
	var unique:={}
	for t in themes:unique[t]=true
	check(unique.size()==5,"every difficulty has a different final heist")
	for stars in range(1,6):
		run.difficulty=stars
		for wave in [11,15,16,18,20]:
			run.wave=wave;scene._start_wave();await process_frame
			if wave<=15:
				check(a.level=="rainy_street","waves 11–15 return to the street (difficulty %d, wave %d)"%[stars,wave])
				continue
			check(a.level=="finale" and a.arena_level.theme_id==themes[stars-1],"waves 16–20 use difficulty %d's heist"%stars)
			check(a.AW==3200 and a.AH==2200,"the finale keeps the street footprint")
			check(a.arena_level.theme.name==run.RULES.finale.names[stars-1],"the wave banner names the heist")
			check(not a.in_wall(a.P.x,a.P.y,28),"player spawns on clear floor in the finale")
			check(not a.ambient_fx.street_weather.outdoors,"no rain at the heist")
			check(a.arena_level.props.size()==6,"heist props are placed")
			for prop in a.arena_level.props:
				check(a.walls.any(func(w):return w.get("prop_index",-1)==a.arena_level.props.find(prop) and w.rect==prop.rect),"heist props and navigation share a footprint")
			for i in 6:a.spawn_group()
			for marker in a.markers:check(not a.in_wall(marker.x,marker.y,20),"reinforcements spawn clear of heist props")
			a.markers.clear()
			if wave==20:check(a.boss_spec()!=null and a.boss_spec().id=="ironclad","wave twenty keeps Overdrive Ironclad")
	await process_frame;await process_frame;scene.free();await process_frame
	print("FINALE CHAPTER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
