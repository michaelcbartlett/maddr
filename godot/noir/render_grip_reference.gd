extends SceneTree
## Offline calibration only: this geometry never replaces illustrated hands.
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var source:=args[0];var destination:=args[1]
	DirAccess.make_dir_recursive_absolute(destination)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i(768,768);root.size=Vector2i(768,768);root.transparent_bg=true
	RenderingServer.set_default_clear_color(Color(0,0,0,0))
	var stage:=Node3D.new();root.add_child(stage)
	var camera:=Camera3D.new();stage.add_child(camera);camera.position=Vector3(0,.7,3);camera.fov=24
	camera.look_at(Vector3(0,.33,0));camera.current=true
	var document:=GLTFDocument.new();var state:=GLTFState.new()
	if document.append_from_file(source,state)!=OK:quit(1);return
	var pivot:=Node3D.new();stage.add_child(pivot)
	var model:Node3D=document.generate_scene(state);pivot.add_child(model);pivot.position.y=-.05
	paint(model)
	var names:=["east","southeast","south","southwest","west","northwest","north","northeast"]
	for i in 8:
		pivot.rotation.y=-i*TAU/8
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(destination+"/"+names[i]+".png")
	print("Rendered eight rigid green calibration views")
	quit()
func paint(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var material:Material=node.get_active_material(i).duplicate()
			if material is StandardMaterial3D:material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			node.set_surface_override_material(i,material)
	for child in node.get_children():paint(child)
