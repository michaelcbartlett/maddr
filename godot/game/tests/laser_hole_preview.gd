extends SceneTree
## GPU render check for the laser burn-through: one corpse at several moments of its death clip.
## Optional: pass a chest-tracked clip JSON (tools/pixelstudio/track_chest.py output) to preview the
## tracked hole before installing it:  ... --script res://game/tests/laser_hole_preview.gd -- <kind> <state> [tracked.json]
## Saves .local/laser-hole-preview.png.
const EditedArt = preload("res://enemies/edited_art.gd")
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	var kind:String=args[0] if args.size()>0 else "cop"
	var state:String=args[1] if args.size()>1 else "death"
	if args.size()>2:
		var tracked=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		var source:=EditedArt.clip(kind,state)
		if tracked is Dictionary and not source.is_empty(): source.metadata=tracked
	DisplayServer.window_set_size(Vector2i(1280,420))
	root.content_scale_size=Vector2i(1280,420)
	var stage:=Node2D.new();root.add_child(stage)
	var floor_rect:=ColorRect.new();floor_rect.size=Vector2(1280,420);floor_rect.color=Color("#3a4a3c");stage.add_child(floor_rect)
	for x in 32:
		var stripe:=ColorRect.new();stripe.position=Vector2(x*40,0);stripe.size=Vector2(20,420);stripe.color=Color("#c9b98f");stage.add_child(stripe)
	var sheet=load("res://enemies/enemy_sheets.gd").build(kind)
	var meta:Dictionary=EditedArt.clip(kind,state).get("metadata",{})
	var fps:=float(meta.get("fps",11.0))
	var impact:=int(meta.get("impact_frame",0))
	var times:=[0.15,0.4,0.7,1.1,1.8]
	for i in times.size():
		var corpse=load("res://enemies/enemy_corpse.gd").new()
		corpse.setup(sheet,1,Vector2(130+250*i,300),"",false)
		if state!="death":corpse.state=state
		corpse.burn_hole(5.0)
		corpse.scale=Vector2(3,3);corpse.t=times[i];corpse.opened_at=impact/fps
		stage.add_child(corpse);corpse.set_process(false)
		var label:=Label.new();label.text="%.2fs"%times[i];label.position=Vector2(105+250*i,330);stage.add_child(label)
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/laser-hole-preview.png")
	print("LASER HOLE PREVIEW SAVED")
	quit()
