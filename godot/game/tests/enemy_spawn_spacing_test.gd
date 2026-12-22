extends SceneTree
var failures:=0
var checks:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.character_studio=true;scene.arena.character_studio=true;await scene._select_game(1)
	var a=scene.arena;var run=root.get_node("Run")
	a.walls=[];a.nav.configure([],Vector2(a.AW,a.AH));a.studio_waves=true;a.arena_run=true
	a.P.x=a.AW*0.5;a.P.y=a.AH*0.5;a.markers.clear()
	# Fixed positions: an unlucky layout can fill the ring, and the game then accepts a tighter gap by design.
	a._wave_position_rng.seed=4242
	var timer: float=a.spawn_t
	for kind in ["cop","k9","swat_shield","det"]:
		run.wave={"cop":1,"k9":2,"swat_shield":3,"det":4}[kind]
		for batch in 2:
			a.roster_spawned.clear()
			for row in a.Roster.ENTRIES:a.roster_spawned[row[0]]=true
			a.roster_spawned.erase(kind)
			var seed_value: int=174+run.wave*17+batch
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var expected:=mini(rng.randi_range(1,3)+floori(run.wave/4.0),int(run.ET[kind].get("group_size",99)))
			a._wave_spawn_rng.seed = seed_value
			var before: int=a.markers.size();a.spawn_group()
			check(a.markers.size()-before==expected,kind+" keeps its group count")
			for marker in a.markers.slice(before):check(marker.type==kind,kind+" keeps its introduction type")
	check(is_equal_approx(a.spawn_t,timer),"placement never changes the spawn timer")
	for i in a.markers.size():
		var marker=a.markers[i];var point:=Vector2(marker.x,marker.y)
		check(point.distance_to(Vector2(a.P.x,a.P.y))>230 and not a.in_wall(point.x,point.y,float(run.ET[marker.type].r)+3),"every type spawns safely away from player and walls")
		for j in i:
			var other=a.markers[j]
			check(point.distance_to(Vector2(other.x,other.y))>=a.ENEMY_SPAWN_SPACING,"spacing applies between different enemy types and batches")
	var occupied=a.make_enemy("cop",a.P.x+450,a.P.y)
	check(a._enemy_spawn_clearance(Vector2(occupied.x,occupied.y))==0,"living enemies also reserve spawn space")
	for enemy in a.enemies:enemy.gfx.skip_corpse=true
	scene.free();print("ENEMY SPAWN SPACING: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
