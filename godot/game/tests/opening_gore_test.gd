extends SceneTree
## Campaign entry, world-space blood across blocks/rooms, and floor compositing.
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error("FAIL: "+label)

func _run() -> void:
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene._auto=9999
	await scene._open_game_select();await scene._select_game(1)
	var a=scene.arena;a.set_process(false)
	_check(a.opening_mission!=null,"Start Game and a save slot enter the scrolling opening")
	if a.opening_mission==null: quit(1);return
	a.teleport_arrival.reset(a)
	var g=a.gore
	_check(a.mission_ground.get_index()<g.get_index() and g.get_index()<a.ground.get_index() and a.ground.get_index()<a.actors.get_index(),"mission floors, gore, pickups and actors compose in order")
	_check(g.air.get_index()>a.actors.get_index(),"airborne drops and gibs draw over actors")
	var street_pools: Array=[]
	for block in 5:
		var at:=Vector2(block*640+290,1160)
		a.P.x=at.x-80;a.P.y=at.y;a._sync(0.)
		var e=a.make_enemy("cop",at.x,at.y);e.hp=20;e.max_hp=20
		a.hit(e,5.,{"kx":1.});_check(not g.drops.is_empty(),"wounds spray in street block %d"%block)
		a.hit(e,16.);street_pools.append(g.pools.back().p)
	_check(g.pools.size()==5,"every street block retains its blood pool")
	for i in 120:g.update(1./60.)
	_check(not g.batches.is_empty(),"street sprays settle onto the floor")
	var at: Vector2=g.pools[0].p
	a.P.x=at.x;a.P.y=at.y;a._sync_villain();g._footprints()
	a.P.x+=30;a._sync_villain();g._footprints()
	_check(g._steps>0 and g._steps<14,"walking through street blood leaves footprints")
	if OS.get_cmdline_user_args().has("--render-check"):
		a.P.x=1510;a.P.y=1160;a.banner_t=0.;a._sync(0.);a.cam.reset_smoothing();scene.hud.visible=false
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../.local/opening-street-gore.png")
	var mission=a.opening_mission
	mission.bank.begin(a)
	_check(g.pools.size()==5 and g.pools[0].p==street_pools[0],"entering the bank preserves street gore in world space")
	for room in ["Lobby","Teller hall","Security","Vault"]:
		mission.bank.enter(a,room,Vector2.RIGHT)
		var point: Vector2=mission.bank.ROOMS[room]+Vector2(480,300)
		var e=a.make_enemy("cop",point.x,point.y);e.hp=20;e.max_hp=20
		a.hit(e,100.,{"gib":true,"kx":1.})
		_check(not g.gibs.is_empty() and g.pools.back().p.x>=mission.bank.ROOMS[room].x,"bank room %s supports pools and gibs"%room)
	_check(g.pools.size()==9,"room transitions retain earlier blood")
	if OS.get_cmdline_user_args().has("--render-check"):
		mission.bank.enter(a,"Lobby",Vector2.RIGHT);a._sync(0.)
		for e in a.enemies:e.visible=false
		g.drops.clear();g.gibs.clear()
		var point: Vector2=mission.bank.ROOMS.Lobby+Vector2(480,300)
		g.pool(point,45.);g.pools.back().g=1.;g._pool_layer.queue_redraw();g.stain(point,8,g.FLESH)
		scene.hud.visible=false;a.banner_t=0.;a.cam.zoom=Vector2.ONE
		await process_frame;await RenderingServer.frame_post_draw
		var blood: Image=root.get_texture().get_image()
		blood.save_png("res://../.local/opening-bank-gore.png")
		g.visible=false
		await process_frame;await RenderingServer.frame_post_draw
		var clean: Image=root.get_texture().get_image();var changed:=0
		for y in blood.get_height():
			for x in blood.get_width():
				var pixel:=blood.get_pixel(x,y);var other:=clean.get_pixel(x,y)
				if pixel.r>pixel.g*1.8 and pixel.r>pixel.b*1.4 and absf(pixel.r-other.r)+absf(pixel.g-other.g)+absf(pixel.b-other.b)>.08:changed+=1
		_check(changed>50,"blood remains visible above the bank floor (%d pixels)"%changed)
		g.visible=true
	a.opening_mission=null
	scene._start_wave()
	_check(g.pools.is_empty() and g.gibs.is_empty() and g.batches.is_empty(),"a fresh mission clears previous gore")
	for e in a.enemies: e.gfx.skip_corpse=true
	await process_frame;scene.free();await process_frame   # let deferred corpses attach so they are freed too
	print("OPENING GORE: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
