extends SceneTree
## GPU check: identical dark albedo, different semantic material masks.
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(256, 256)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var albedo := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(0.04, 0.04, 0.04, 1.0))
	var normals := Image.create(128, 128, false, Image.FORMAT_RGB8)
	normals.fill(Color(0.5, 0.5, 1.0))
	var mask := Image.create(128, 128, false, Image.FORMAT_RGB8)
	mask.fill(Color.BLACK)
	mask.fill_rect(Rect2i(0, 0, 64, 128), Color.WHITE)
	var texture := CanvasTexture.new()
	texture.diffuse_texture = ImageTexture.create_from_image(albedo)
	texture.normal_texture = ImageTexture.create_from_image(normals)
	var sprite := Sprite2D.new()
	sprite.texture = texture; sprite.position = Vector2(128, 128)
	var material := ShaderMaterial.new()
	material.shader = load("res://character/noir_material.gdshader")
	material.set_shader_parameter("lens_mask", ImageTexture.create_from_image(mask))
	sprite.material = material; root.add_child(sprite)
	var light_image := Image.create(256, 256, false, Image.FORMAT_RGB8)
	light_image.fill(Color.WHITE)
	var light := PointLight2D.new()
	light.texture = ImageTexture.create_from_image(light_image)
	light.position = Vector2(128, 128); light.height = 1000; light.energy = 1.0
	root.add_child(light)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var lens := image.get_pixel(100, 128).r
	var body := image.get_pixel(156, 128).r
	if lens < body + 0.20:
		failures += 1; push_error("Lens must reflect much more strongly than identical black body albedo")
	if body > 0.30:
		failures += 1; push_error("Body must stay diffuse")
	# Rear light: same normal map and energy, but now behind the right-facing head.
	light.position = Vector2(65,128)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var rear_image := root.get_texture().get_image()
	var rear_lens := rear_image.get_pixel(100,128).r
	var rear_body := rear_image.get_pixel(156,128).r
	if rear_lens > 0.15:
		failures += 1; push_error("Head must block rear-light lens highlights")
	if rear_body < 0.04:
		failures += 1; push_error("Rear light must still illuminate the body")
	# Side incidence should be limited, while the front remains highly reflective.
	light.position = Vector2(100,65)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var side_lens := root.get_texture().get_image().get_pixel(100,128).r
	if side_lens >= lens * 0.5:
		failures += 1; push_error("Side light must be weaker than the front highlight")
	print("NOIR OCCLUSION: rear_lens=",rear_lens," rear_body=",rear_body," side_lens=",side_lens)
	print("NOIR MATERIAL: lens=", lens, " body=", body, " failures=", failures)
	quit(failures)
