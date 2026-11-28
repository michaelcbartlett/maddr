extends Node3D
## Isolated weapon style comparison. No procedural character limbs are displayed.
var materials: Array[ShaderMaterial]=[]
var rig: Node3D
var spin := true
var t := 0.0
var capture := ""
var frames := 0

func _ready() -> void:
	get_window().title="Blaster Ink Material Study"
	RenderingServer.set_default_clear_color(Color("15161a"))
	var camera:=Camera3D.new();camera.position=Vector3(0,1.1,6);camera.fov=40;add_child(camera);camera.look_at(Vector3.ZERO);camera.current=true
	rig=preload("res://noir/component_rig.gd").new();add_child(rig);rig.setup(self)
	rig.primary_hand.hide();rig.off_hand.hide();rig.body_additions.hide()
	for arm in rig.forearms:arm.hide()
	rig.position.x=1.25;rig.scale=Vector3.ONE*2.4;rig.gun.rotation.y=-1.1
	var ui:=CanvasLayer.new();add_child(ui)
	var image:=TextureRect.new();image.texture=load("res://art/noir-light-lab/doctor.png")
	image.position=Vector2(15,130);image.size=Vector2(300,350);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;ui.add_child(image)
	image.size=Vector2(300,350)
	var label:=Label.new();label.position=Vector2(20,20)
	label.text="BLASTER / INK MATERIAL STUDY\nIllustrated character reference + 3D weapon only\nF1 barrel • F2 capacitor • F3 attachment • Space rotate • Esc close"
	label.add_theme_font_size_override("font_size",16);ui.add_child(label)
	var args:=OS.get_cmdline_user_args();var i:=args.find("--capture")
	if i>=0:capture=args[i+1];spin=false

func ink_material(color: Color) -> ShaderMaterial:
	var material:=ShaderMaterial.new();material.shader=preload("res://noir/ink_3d.gdshader")
	material.set_shader_parameter("tint",color)
	var outline:=ShaderMaterial.new();outline.shader=preload("res://noir/outline_3d.gdshader")
	material.next_pass=outline;materials.append(material);return material

func make_box(at:Vector3,size:Vector3,color:Color,parent:Node3D) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new();var shape:=BoxMesh.new();shape.size=size;mesh.mesh=shape
	mesh.material_override=ink_material(color);parent.add_child(mesh);mesh.position=at;return mesh

func make_sphere(at:Vector3,radius:float,color:Color,parent:Node3D) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new();var shape:=SphereMesh.new();shape.radius=radius;shape.height=radius*2
	shape.radial_segments=12;shape.rings=6;mesh.mesh=shape;mesh.material_override=ink_material(color)
	parent.add_child(mesh);mesh.position=at;return mesh

func _process(dt:float) -> void:
	t+=dt
	if spin:rig.gun.rotation.y=-1.1+sin(t*.5)*.8
	for material in materials:
		material.set_shader_parameter("lamp_position",Vector3(1,4,5))
		material.set_shader_parameter("lamp_color",Color.WHITE)
	if capture!="":
		frames+=1
		if frames==10:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(capture);get_tree().quit()

func _unhandled_key_input(event:InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():return
	if event is InputEventKey:
		if event.keycode==KEY_SPACE:spin=not spin
		elif event.keycode==KEY_F1:rig.barrel_variant=(rig.barrel_variant+1)%3;rig.rebuild()
		elif event.keycode==KEY_F2:rig.capacitor_variant=(rig.capacitor_variant+1)%3;rig.rebuild()
		elif event.keycode==KEY_F3:rig.addon_variant=1-rig.addon_variant;rig.rebuild()
		elif event.keycode==KEY_ESCAPE:get_tree().quit()
