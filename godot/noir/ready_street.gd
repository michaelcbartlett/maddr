extends "res://noir/street_playtest.gd"
var walk_proof := false
var run_proof := false
var shove_pending:=false
var shove_delay:=0.0
var shove_direction:=Vector3.ZERO
func create_rig() -> Node3D:return preload("res://noir/ready_doctor_rig.gd").new()
func _ready() -> void:
	super._ready();get_window().title="The Doctor — Eight Direction Test"
	walk_proof=OS.get_cmdline_user_args().has("--walk-proof")
	run_proof=OS.get_cmdline_user_args().has("--run-proof")
	var args:=OS.get_cmdline_user_args();var index:=args.find("--light")
	if index>=0:
		var preset:int=["street","red","green","white"].find(args[index+1])
		if preset>=0:lamp_color=[Color("ffdfad"),Color("ff2525"),Color("4cff75"),Color.WHITE][preset]
func _physics_process(dt:float) -> void:
	if run_proof:step(dt,Vector3.RIGHT,false,false,false)
	elif walk_proof:step(dt,Vector3.RIGHT*.6,false,false,false)
	else:super._physics_process(dt)
func _set_sector(index:int) -> void:
	sector=index
	if is_instance_valid(rig) and rig.has_method("set_view"):rig.set_view(index)
	else:super._set_sector(index)
func step(dt:float,move:Vector3,firing:bool,dash_pressed:bool,push_pressed:bool) -> void:
	if shove_pending:
		shove_direction=facing
		shove_delay-=dt
		if shove_delay<=0.0001:
			shove_pending=false;_emit_push(shove_direction)
	# Switch to full-speed running only after every view has a reviewed run.
	# This avoids changing gait quality when aiming between finished views.
	var run_ready:bool=rig.runs.size()==rig.metadata.views.size() or run_proof
	var movement:Vector3=move*(.5 if Input.is_key_pressed(KEY_ALT) else 1.0)
	super.step(dt,movement*(.9 if run_ready else .45),firing,dash_pressed,push_pressed)
	for material in materials:material.set_shader_parameter("head_facing",rig.visual_facing)
	status.text="Facing: "+rig.aim_name+" / "+str(rig.metadata.views.size())+" views / "+str(rig.clips.size())+" walks / "+str(rig.runs.size())+" runs installed"

func _push() -> void:
	var delay:float=rig.begin_shove(facing)
	if delay<0:
		super._push();return
	push_cd=1.0;shove_direction=facing;shove_delay=delay
	shove_pending=delay>0
	if not shove_pending:_emit_push(shove_direction)
func _build_hud() -> void:
	super._build_hud();status.get_parent().get_child(0).text="THE DOCTOR / EIGHT DIRECTION TEST"
	status.get_parent().get_child(1).text="Left stick moves / right stick faces and aims / RT fire / B dash / LT push"
	status.get_parent().get_child(2).text="WASD + mouse / Alt slow walk / LMB fire / Shift dash / RMB push / 1-4 light / F1-F3 blaster parts"
func _spawn_ghost() -> void:
	var ghost:=MeshInstance3D.new();ghost.mesh=body.mesh
	var material:=ShaderMaterial.new();material.shader=preload("res://noir/dash_ghost.gdshader")
	for parameter in ["albedo_map","lower_body_albedo","animated_lower_body","waist_lean"]:
		material.set_shader_parameter(parameter,body.material_override.get_shader_parameter(parameter))
	ghost.material_override=material
	add_child(ghost);ghost.global_transform=body.global_transform
	ghosts.append({"node":ghost,"life":.24,"phase":true})
