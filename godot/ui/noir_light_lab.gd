extends Node2D
## Static art, real-time normals and switchable point lighting. No animation clips.
const DIR := "res://art/noir-light-lab/"
const PRESETS := [Color("ffdfad"), Color("ff2525"), Color("4cff75"), Color.WHITE]
const NAMES := ["STREETLIGHT", "RED", "GREEN", "WHITE"]
var lamp: PointLight2D
var ambient: CanvasModulate
var doctor: Sprite2D
var body_material: ShaderMaterial
var surface_material: ShaderMaterial
var marker: Node2D
var orbit := true
var mouse_light := false
var phase := -1.0
var selected := 0
var mode_label: Label
var orbit_button: Button
var mouse_button: Button
var capture_path := ""
var capture_frames := 0
var energy := 1.7

func _ready() -> void:
	get_window().title = "Negative Space — Static Lighting Study"
	RenderingServer.set_default_clear_color(Color("090a0d"))
	var background := Sprite2D.new()
	background.texture = _canvas("scenery")
	background.position = Vector2(480, 270)
	background.scale = Vector2(960.0/background.texture.get_width(), 540.0/background.texture.get_height())
	surface_material = ShaderMaterial.new(); surface_material.shader = preload("res://fx/noir_test_surface.gdshader")
	background.material = surface_material; add_child(background)
	# A quiet ground contact shadow; no character animation or bone movement.
	var shadow := Polygon2D.new(); var vertices := PackedVector2Array()
	for i in 48:
		var angle := i * TAU / 48.0
		vertices.append(Vector2(cos(angle)*44, sin(angle)*9))
	shadow.polygon = vertices; shadow.color = Color(0,0,0,0.8); shadow.position = Vector2(480, 425); add_child(shadow)
	doctor = Sprite2D.new(); doctor.texture = _canvas("doctor")
	doctor.position = Vector2(480, 310); doctor.scale = Vector2.ONE * 0.32
	body_material = ShaderMaterial.new(); body_material.shader = preload("res://character/noir_material.gdshader")
	body_material.set_shader_parameter("lens_mask", load(DIR+"doctor_lenses.png"))
	body_material.set_shader_parameter("lens_normal_map", load(DIR+"doctor_lens_normals.png"))
	body_material.set_shader_parameter("curved_lenses", true)
	body_material.set_shader_parameter("ink_strength", 1.0)
	surface_material.set_shader_parameter("ink_strength", 1.0)
	body_material.set_shader_parameter("lens_specularity", 4.0)
	body_material.set_shader_parameter("lens_shininess", 55.0)
	doctor.material = body_material; add_child(doctor)
	ambient = CanvasModulate.new(); ambient.color = Color(0.035,0.035,0.035); add_child(ambient)
	lamp = PointLight2D.new(); lamp.texture = preload("res://fx/light_pool.gd").light_tex()
	lamp.texture_scale = 3.3; lamp.height = 130; lamp.energy = energy
	add_child(lamp)
	marker = Node2D.new(); marker.z_index = 100
	marker.draw.connect(func():
		marker.draw_circle(Vector2.ZERO, 4.0, PRESETS[selected])
		marker.draw_arc(Vector2.ZERO, 8.0, 0, TAU, 32, Color(PRESETS[selected],0.5), 1.0, true))
	add_child(marker)
	_build_controls()
	var args := OS.get_cmdline_user_args()
	var i := args.find("--light")
	if i >= 0: _set_color(maxi(0, ["street","red","green","white"].find(args[i+1])))
	i = args.find("--angle")
	if i >= 0: phase = float(args[i+1]); orbit = false
	i = args.find("--capture")
	if i >= 0: capture_path = args[i+1]; orbit = false
	_set_color(selected)

func _canvas(name: String) -> CanvasTexture:
	var texture := CanvasTexture.new()
	texture.diffuse_texture = load(DIR+name+".png")
	texture.normal_texture = load(DIR+name+"_n.png")
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return texture

func _build_controls() -> void:
	var layer := CanvasLayer.new(); layer.layer = 10; add_child(layer)
	var panel := PanelContainer.new(); panel.position = Vector2(18,16); layer.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge, 10)
	panel.add_child(margin)
	var box := VBoxContainer.new(); margin.add_child(box)
	var title := Label.new(); title.text = "NEGATIVE SPACE / STATIC LIGHT STUDY"; box.add_child(title)
	var row := HBoxContainer.new(); box.add_child(row)
	for index in 4:
		var button := Button.new(); button.text = str(index+1)+" "+NAMES[index]
		button.pressed.connect(_set_color.bind(index)); row.add_child(button)
	var motion := HBoxContainer.new(); box.add_child(motion)
	orbit_button = Button.new(); orbit_button.text = "Pause orbit [Space]"
	orbit_button.pressed.connect(_toggle_orbit); motion.add_child(orbit_button)
	mouse_button = Button.new(); mouse_button.text = "Move light with mouse [M]"
	mouse_button.pressed.connect(_toggle_mouse); motion.add_child(mouse_button)
	var ink := CheckButton.new(); ink.text = "Hard ink shadows"; ink.button_pressed = true
	ink.toggled.connect(func(on: bool):
		body_material.set_shader_parameter("ink_strength",1.0 if on else 0.0)
		surface_material.set_shader_parameter("ink_strength",1.0 if on else 0.0)
		var fill := 0.035 if on else 0.22
		ambient.color = Color(fill,fill,fill))
	box.add_child(ink)
	var brightness := HBoxContainer.new(); box.add_child(brightness)
	var label := Label.new(); label.text = "Light strength"; brightness.add_child(label)
	var slider := HSlider.new(); slider.min_value = 0.2; slider.max_value = 3.5; slider.step = 0.05
	slider.value = energy; slider.custom_minimum_size.x = 180
	slider.value_changed.connect(func(value: float): energy = value); brightness.add_child(slider)
	mode_label = Label.new(); box.add_child(mode_label)
	var note := Label.new(); note.text = "Still character • Diffuse body • Reflective lenses • MoGe normals"
	note.add_theme_font_size_override("font_size", 13); box.add_child(note)

func _set_color(index: int) -> void:
	selected = index; lamp.color = PRESETS[index]
	mode_label.text = NAMES[index]+"  /  same pose, same materials"
	marker.queue_redraw()

func _toggle_orbit() -> void:
	orbit = not orbit; mouse_light = false
	orbit_button.text = "Pause orbit [Space]" if orbit else "Resume orbit [Space]"

func _toggle_mouse() -> void:
	mouse_light = not mouse_light; orbit = not mouse_light
	mouse_button.text = "Use orbit [M]" if mouse_light else "Move light with mouse [M]"

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo(): return
	if event is InputEventKey:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4: _set_color(event.keycode-KEY_1)
		elif event.keycode == KEY_SPACE: _toggle_orbit()
		elif event.keycode == KEY_M: _toggle_mouse()
		elif event.keycode == KEY_ESCAPE: get_tree().quit()

func _process(dt: float) -> void:
	if orbit: phase += dt * 0.55
	lamp.position = get_global_mouse_position() if mouse_light else Vector2(480+cos(phase)*180, 295+sin(phase)*135)
	lamp.energy = energy; marker.position = lamp.position
	if capture_path != "":
		capture_frames += 1
		if capture_frames == 10: _capture()

func _capture() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path)
	print("NOIR LIGHT LAB: captured ", NAMES[selected], " ", capture_path)
	get_tree().quit()
