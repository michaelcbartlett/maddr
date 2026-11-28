extends Node
## Standalone illustrated game loop; does not overwrite the older campaign saves.
var world:Node3D
var hud:Control
var overlay:Control
var menu:PanelContainer
var menu_back:ColorRect
var state:="menu"
var transition_busy:=false
var deaths:=0
var layer:CanvasLayer
var shade:ColorRect
var depot:Control
var font:Font=preload("res://fonts/bangers/Bangers-Regular.ttf")

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	layer=CanvasLayer.new();layer.layer=30;add_child(layer)
	overlay=Control.new();overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.add_child(overlay)
	shade=ColorRect.new();shade.color=Color.BLACK;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.modulate.a=0;shade.z_index=10;overlay.add_child(shade)
	_show_lab(false);state="menu";world.set_physics_process(false);_menu(false)

func _clear_world() -> void:
	get_tree().paused=false
	if is_instance_valid(depot):depot.queue_free();depot=null
	if is_instance_valid(hud):hud.queue_free();hud=null
	if is_instance_valid(world):remove_child(world);world.queue_free();world=null

func _show_lab(respawn:bool) -> void:
	_clear_world();state="lab"
	world=load("res://noir/basic_lab.gd").new();world.process_mode=Node.PROCESS_MODE_PAUSABLE;add_child(world)
	world.depart.connect(func():transition("street"))
	_attach_hud(true)
	if respawn:deaths+=1

func _show_street() -> void:
	_clear_world();state="street"
	world=load("res://noir/mission_street.gd").new();world.process_mode=Node.PROCESS_MODE_PAUSABLE;add_child(world)
	world.defeated.connect(func():transition("lab"))
	world.wave_cleared.connect(_open_depot)
	_attach_hud(false)

func _open_depot() -> void:
	if state!="street" or transition_busy:return
	state="shop";get_tree().paused=true;hud.hide()
	depot=load("res://noir/depot_screen.gd").new();depot.scene=world;overlay.add_child(depot)
	depot.next_wave.connect(_next_wave)

func _next_wave() -> void:
	if state!="shop":return
	depot.hide();depot.queue_free();depot=null
	world.start_next_wave();state="street";hud.show();get_tree().paused=false

func _attach_hud(lab:bool) -> void:
	hud=load("res://noir/game_hud.gd").new();hud.scene=world;hud.lab=lab;layer.add_child(hud)
	layer.move_child(overlay,layer.get_child_count()-1)

func transition(destination:String) -> void:
	if transition_busy:return
	transition_busy=true
	if is_instance_valid(world):world.set_physics_process(false)
	var tween:=create_tween();tween.tween_property(shade,"modulate:a",1.0,.35)
	await tween.finished
	if destination=="lab":_show_lab(true)
	else:_show_street()
	tween=create_tween();tween.tween_property(shade,"modulate:a",0.0,.4)
	await tween.finished;transition_busy=false

func _button(box:VBoxContainer,text:String,callback:Callable) -> Button:
	var button:=Button.new();button.text=text;button.custom_minimum_size=Vector2(330,52)
	button.add_theme_font_override("font",font);button.add_theme_font_size_override("font_size",29)
	for name in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new();style.bg_color=Color(.08,.08,.08) if name=="hover" else Color(.015,.015,.015)
		style.border_color=Color("ee262e") if name in ["focus","pressed"] else Color("eeeadd")
		style.set_border_width_all(2);button.add_theme_stylebox_override(name,style)
	button.add_theme_color_override("font_color",Color("eeeadd"));button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.pressed.connect(callback);box.add_child(button);return button

func _menu(paused:bool) -> void:
	if is_instance_valid(menu):menu.queue_free()
	if is_instance_valid(menu_back):menu_back.queue_free()
	menu_back=ColorRect.new();menu_back.color=Color(0,0,0,.65);overlay.add_child(menu_back)
	menu_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not paused and is_instance_valid(hud):hud.hide()
	menu=PanelContainer.new();overlay.add_child(menu)
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.offset_left=-230;menu.offset_top=-235;menu.offset_right=230;menu.offset_bottom=235
	var panel:=StyleBoxFlat.new();panel.bg_color=Color(.015,.015,.018,.96);panel.border_color=Color("eeeadd")
	panel.set_border_width_all(2);panel.content_margin_left=48;panel.content_margin_right=48;panel.content_margin_top=32;panel.content_margin_bottom=32
	menu.add_theme_stylebox_override("panel",panel)
	var box:=VBoxContainer.new();box.add_theme_constant_override("separation",14);menu.add_child(box)
	var title:=Label.new();title.text="PAUSED" if paused else "THE DIABOLICAL\nDOCTOR"
	title.add_theme_font_override("font",font);title.add_theme_font_size_override("font_size",48);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;box.add_child(title)
	var subtitle:=Label.new();subtitle.text="THE CITY AWAITS";subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;box.add_child(subtitle)
	var first:Button
	if paused:
		first=_button(box,"RESUME",_resume)
		_button(box,"RETURN TO LAB",func():_resume();transition("lab"))
		_button(box,"MAIN MENU",func():_resume();_show_lab(false);state="menu";world.set_physics_process(false);_menu(false))
	else:
		first=_button(box,"PLAY",func():_resume();world.set_physics_process(true);state="lab")
		_button(box,"QUIT",func():get_tree().quit())
	var help:=Label.new();help.text="WASD / LEFT STICK   MOVE\nMOUSE / RIGHT STICK   AIM\nLMB / RT   FIRE     SHIFT / B   DASH\nRMB / LT   FORCE PUSH"
	help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;help.add_theme_font_size_override("font_size",13);box.add_child(help)
	first.grab_focus()

func _resume() -> void:
	get_tree().paused=false
	if is_instance_valid(menu):menu.queue_free();menu=null
	if is_instance_valid(menu_back):menu_back.queue_free();menu_back=null
	if is_instance_valid(hud):hud.show()

func _input(event:InputEvent) -> void:
	var pause_pressed:bool=(event is InputEventKey and event.keycode==KEY_ESCAPE and event.is_pressed() and not event.is_echo()) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START and event.is_pressed())
	if not pause_pressed or transition_busy:return
	get_viewport().set_input_as_handled()
	if state in ["menu","shop"]:return
	if get_tree().paused:_resume()
	else:get_tree().paused=true;_menu(true)
