extends SceneTree
## Arena run chapters: street 1–5, bank 6–10, street 11–15, then the difficulty's heist for waves 16–20.
const Transition = preload("res://levels/isotope_transition.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	ProjectSettings.set_setting("game/demo_enabled", false)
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
			var theme: String = themes[stars - 1]
			if stars == 1 and wave == 16: theme = "isotope_lobby"   # wave 20 (Sandra Sinclair) is back in the lab
			var objective_site := theme in ["isotope_lab", "isotope_lobby", "isotope_elevator", "prison", "rooftop", "police", "spyhq"]
			check(a.level == (theme if objective_site else "finale") and a.arena_level.theme_id == theme, "waves 16–20 use difficulty %d's heist" % stars)
			var extent := Transition.LIFT_SIZE if theme == "isotope_elevator" else Vector2(3200, 2200)
			check(Vector2(a.AW, a.AH) == extent, "the finale uses its arena bounds")
			check(not a.arena_level.theme.name.is_empty(),"the wave banner names the current arena")
			check(not a.in_wall(a.P.x,a.P.y,28),"player spawns on clear floor in the finale")
			check(not a.ambient_fx.street_weather.outdoors,"no rain at the heist")
			if objective_site:
				check(not a.arena_level.prop_nodes.is_empty() and a.site_heist.in_progress() == (stars > 1 and wave == 20), "the furnished site starts its objective on the correct wave")
			else:
				check(a.arena_level.props.size() == 6, "heist props are placed")
			for prop in a.arena_level.props:
				check(a.walls.any(func(w):return w.get("prop_index",-1)==a.arena_level.props.find(prop) and w.rect==prop.rect),"heist props and navigation share a footprint")
			if a.site_heist.site != null:
				var site = a.site_heist.site
				check(site.gate_open() == (wave != 20), "the locked room only shuts for the objective wave")
			for i in 6:a.spawn_group()
			for marker in a.markers:check(not a.in_wall(marker.x,marker.y,20),"reinforcements spawn clear of heist props")
			for marker in a.markers: check(not a.in_locked_room(marker.x, marker.y), "nobody spawns behind the locked gate")
			a.markers.clear()
			if wave==20:check(a.boss_spec()!=null and a.boss_spec().id==("psychic" if stars == 1 else "ironclad"),"wave twenty uses the route's boss")
	await process_frame;await process_frame;scene.free();await process_frame
	print("FINALE CHAPTER: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
