extends SceneTree
## Optional GPU render check for corpse cutouts and neural upload energy.
func _initialize() -> void:call_deferred("_run")
func _run() -> void:
	DisplayServer.window_set_size(Vector2i(960,540))
	root.content_scale_size=Vector2i(960,540)
	var stage := Node2D.new();root.add_child(stage)
	for y in 9:
		for x in 16:
			var tile:=ColorRect.new();tile.position=Vector2(x*60,y*60);tile.size=Vector2(60,60)
			tile.color=Color("#233344") if (x+y)%2==0 else Color("#182738");stage.add_child(tile)
	var sheet=load("res://enemies/enemy_sheets.gd").build("riot")
	for i in 2:
		var corpse=load("res://enemies/enemy_corpse.gd").new()
		corpse.setup(sheet,1,Vector2(140+220*i,400),"",false)
		corpse.scale=Vector2(4,4);corpse.t=0.05;stage.add_child(corpse);corpse.set_process(false)
		if i==1:corpse.burn_hole(4.0)
	var beam:=ColorRect.new();beam.position=Vector2.ZERO;beam.size=Vector2(960,540)
	var effect:=ShaderMaterial.new();effect.shader=load("res://ui/neural_beam.gdshader")
	effect.set_shader_parameter("beam_from",Vector2(740,420));effect.set_shader_parameter("beam_to",Vector2(740,0))
	effect.set_shader_parameter("clock",0.95);effect.set_shader_parameter("progress",1.0);effect.set_shader_parameter("energy",1.0)
	beam.material=effect;stage.add_child(beam)
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../.local/death-fx-preview.png")
	print("DEATH FX GPU PREVIEW SAVED")
	quit()
