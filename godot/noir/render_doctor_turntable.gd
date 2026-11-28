extends SceneTree
## Offline 3D motion reference for MiniMax, never the final visible character.
var flat_guide := false
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args();var source:=args[0];var destination:=args[1]
	flat_guide=args.has("--flat-guide")
	DirAccess.make_dir_recursive_absolute(destination)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i(768,768);root.size=Vector2i(768,768)
	RenderingServer.set_default_clear_color(Color("161d28"))
	var stage:=Node3D.new();root.add_child(stage)
	var document:=GLTFDocument.new();var state:=GLTFState.new()
	if document.append_from_file(source,state)!=OK:quit(1);return
	var pivot:=Node3D.new();stage.add_child(pivot)
	var model:Node3D=document.generate_scene(state);pivot.add_child(model)
	var bounds:=combined_bounds(model)
	var extent:=maxf(bounds.size.y,maxf(bounds.size.x,bounds.size.z))
	model.scale=Vector3.ONE*(5.8/extent)
	model.position=-(bounds.position+bounds.size/2)*model.scale.x;pivot.position.y=2.9
	if args.has("--assembled"):
		push_error("The rough multipart assembly was rejected for coat/pelvis fit and offhand anatomy. Use the approved 2D appearance turntable.")
		quit(1);return
	paint(model)
	var camera:=Camera3D.new();stage.add_child(camera);camera.position=Vector3(0,5,15);camera.fov=27
	camera.look_at(Vector3(0,2.9,0));camera.current=true
	# Each exact 45-degree orientation is reached on a known source frame.
	for i in 121:
		pivot.rotation.y=TAU*float(i)/120.0
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(destination+"/%03d.png"%i)
	print("Rendered complete doctor turntable: 121 frames, 24fps, five seconds")
	quit()
func combined_bounds(node: Node3D) -> AABB:
	var result:=AABB();var first:=true
	for child in node.find_children("*","MeshInstance3D",true,false):
		var box:AABB=child.transform*child.get_aabb()
		if first:result=box;first=false
		else:result=result.merge(box)
	return result
func paint(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var material:Material=node.get_active_material(i).duplicate()
			if material is StandardMaterial3D:
				if flat_guide:
					var diagram:=ShaderMaterial.new();diagram.shader=load("res://noir/motion_reference.gdshader")
					diagram.set_shader_parameter("source_texture",material.albedo_texture);material=diagram
				else:material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			node.set_surface_override_material(i,material)
	for child in node.get_children():paint(child)
