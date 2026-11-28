extends SceneTree
const Edited=preload("res://enemies/edited_art.gd")
const View=preload("res://enemies/enemy_view.gd")
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func _run() -> void:
	var run=root.get_node("Run");run.save_slots=preload("res://game/save_slots.gd").new(true)
	var scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false);scene.character_studio=true;scene.arena.character_studio=true;await scene._select_game(1)
	var a=scene.arena
	check(a.arena_dog_ready and a.arena_female_cop_ready,"both imported replacements are enabled")
	for kind in ["cop_female","dog"]:
		for state in ["idle","walk","run","attack","hurt","frozen","stunned","sick","hypnotized","burning","death","death_poison","death_burnt"]:
			var clip: Dictionary=Edited.clip(kind,state)
			check(not clip.is_empty(),kind+" has replacement "+state)
			if clip.is_empty():continue
			check(clip.metadata.native and clip.metadata.normal_mode=="moge-2",kind+"/"+state+" uses native art and real MoGe normals")
			var art: PackedByteArray=clip.art.get_data();var normal: PackedByteArray=clip.normal.get_data();var same:=art.size()==normal.size()
			for i in range(3,art.size(),4):
				if art[i]!=normal[i]:same=false;break
			check(same,kind+"/"+state+" art and normals share identical alpha")
			if kind=="cop_female" and not state.begins_with("death"):
				var complete:=true
				for frame in int(clip.metadata.frame_count):
					var tile: Image=clip.art.get_region(Rect2i(frame*clip.cell.x,0,clip.cell.x,clip.cell.y))
					var lower_pixels:=0
					for y in range(maxi(0,int(clip.metadata.origin[1])-40),tile.get_height()):
						for x in tile.get_width():
							if tile.get_pixel(x,y).a>0.5:lower_pixels+=1
					if tile.get_used_rect().size.y<52 or lower_pixels<120:complete=false
				check(complete,"every female "+state+" frame keeps her torso and legs, not just the head")
	var variants:={};var female
	a._cop_variant_rng.seed=20261124
	for i in 20:
		var e=a.make_enemy("cop",600+i*3,450);variants[e.spr]=true
		check(e.type=="cop" and e.dmg==float(run.ET.cop.dmg)*run.damage_mult(),"both cop appearances retain base-class damage")
		if e.spr=="cop_female":female=e
	check(variants.has("cop") and variants.has("cop_female"),"male and female appearances both spawn")
	if female!=null:
		var profile: Dictionary=female.strike_profile()
		check(profile.hit_frames.size()==2 and int(profile.hit_frames[0])==9 and int(profile.hit_frames[1])==24 and int(profile.frame_count)==36,"female baton contacts use her authored combo clock")
		female.gfx.merge({"speed":0.0,"dt":0.0,"seed":0.0})
		female.action_phase="swing";female.action_t=0.8;View._pick(female,female.gfx,0.0)
		check(female.gfx.state=="attack","female cops display their replacement strike")
	var dog=a.make_enemy("k9",700,450);dog.gfx.speed=0.0;dog.atk_cd=0.9;View._pick(dog,dog.gfx,0.0)
	check(dog.spr=="dog" and View.native(dog) and dog.gfx.state=="attack","dog contact plays the approved native bite")
	check(Edited.clip("dog","hurt").metadata.source_clip.begins_with("210-"),"dog hurt uses clean stagger footage, excluding rejected projectile footage")
	check(Edited.clip("cop_female","walk").metadata.source_video.contains("_audio.mp4"),"female walk retains its source video provenance")
	dog.dead=true;dog.hp=0;View.leave_corpse(dog)
	await process_frame
	var corpses=get_nodes_in_group("enemy_corpses")
	check(not corpses.is_empty() and corpses[-1].sheet.kind=="dog","dog corpses keep the imported replacement art")
	dog.gfx.skip_corpse=true  # The manually tested corpse must not be created twice during cleanup.
	scene.free();print("READY ROSTER TESTS: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
