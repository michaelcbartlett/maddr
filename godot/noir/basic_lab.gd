extends "res://noir/ready_street.gd"
signal depart
var arrival:=0.0
var sent:=false

func _build_street() -> void:
	_solid_box(Vector3(0,-.16,-2),Vector3(24,.3,24),Color(.12,.12,.12))
	_solid_box(Vector3(0,3,-8),Vector3(24,6,.5),Color(.16,.16,.16))
	for x in [-9.0,9.0]:_solid_box(Vector3(x,2,-1),Vector3(.4,4,14),Color(.1,.1,.1))
	for x in range(-8,10,2):
		for z in range(-8,10,2):
			make_box(Vector3(x,-.005,z),Vector3(1.96,.005,1.96),Color(.2,.2,.2) if (x+z)%4==0 else Color(.09,.09,.09))
	# Tall divided window, deliberately simple for the first respawn room.
	make_box(Vector3(0,3.5,-7.7),Vector3(5,4,.08),Color(.025,.025,.025))
	for x in [-2.5,0.0,2.5]:make_box(Vector3(x,3.5,-7.6),Vector3(.12,4.2,.12),Color(.6,.6,.6))
	make_box(Vector3(0,3.5,-7.5),Vector3(5,.12,.12),Color(.5,.5,.5))
	for x in [-5.0,5.0]:
		make_box(Vector3(x,1.8,-5),Vector3(2.2,3.6,1.8),Color(.045,.045,.045))
		for y in [.2,3.4]:make_box(Vector3(x,y,-4.7),Vector3(2.5,.3,2.1),Color(.45,.45,.45))
		for side in [-1.0,1.0]:make_box(Vector3(x+side,1.8,-3.8),Vector3(.1,3.0,.1),Color(.7,.7,.7))
		make_box(Vector3(x,3.1,-3.7),Vector3(1.6,.08,.08),Color(.8,.8,.8))
		make_box(Vector3(x,.5,-3.7),Vector3(1.6,.08,.08),Color(.8,.8,.8))
	# Return console and exit arch.
	make_box(Vector3(-5,.8,1),Vector3(3,1.6,1.3),Color(.18,.18,.18))
	make_box(Vector3(-5,1.7,1),Vector3(3.2,.18,1.5),Color(.6,.6,.6))
	for x in [-1.8,1.8]:make_box(Vector3(x,2,-6),Vector3(.3,4,.4),Color(.5,.5,.5))
	make_box(Vector3(0,4,-6),Vector3(3.8,.3,.4),Color(.6,.6,.6))
	make_box(Vector3(0,.01,-5.7),Vector3(3.2,.03,1.5),Color(.45,.45,.45))
	lamp_position=Vector3(-2,5,6);lamp_color=Color("dce8ff")

func _ready() -> void:
	super._ready();status.get_parent().hide();player.position=Vector3(0,0,1)
	get_window().title="The Diabolical Doctor — Laboratory"
	for x in [-5.0,5.0]:
		var clone:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(2.8,2.8)
		clone.mesh=quad;add_child(clone);clone.position=Vector3(x,1.8,-4)
		var material:=ink_material(Color(.65,.7,.75),true)
		material.set_shader_parameter("albedo_map",load("res://art/noir-ready-doctor/south/body.png"))
		material.set_shader_parameter("normal_map",load("res://art/noir-ready-doctor/south/body_n.png"))
		material.set_shader_parameter("mapped_normals",true);material.set_shader_parameter("shadow_floor",.06)
		clone.material_override=material
	var sign:=Label3D.new();sign.text="CITY";sign.font=preload("res://fonts/bangers/Bangers-Regular.ttf")
	sign.font_size=72;sign.pixel_size=.008;sign.position=Vector3(0,4.5,-6);add_child(sign)
	step(0.0,Vector3.ZERO,false,false,false)

func _update_camera(dt:float) -> void:
	camera.position=Vector3(0,11.8,20.8);camera.look_at(Vector3(0,1.6,0))

func step(dt:float,move:Vector3,_firing:bool,dash_pressed:bool,_push_pressed:bool) -> void:
	super.step(dt,move,false,dash_pressed,false)

func _physics_process(dt:float) -> void:
	arrival+=dt
	if arrival<1.2:step(dt,Vector3.ZERO,false,false,false);return
	super._physics_process(dt)
	player.position.x=clampf(player.position.x,-8,8);player.position.z=clampf(player.position.z,-6,7)
	if player.position.z< -5.3 and absf(player.position.x)<1.5 and not sent:
		sent=true;depart.emit()

func _unhandled_key_input(event:InputEvent) -> void:
	if event is InputEventKey and event.keycode==KEY_ESCAPE:return
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START:return
	super._unhandled_key_input(event)
