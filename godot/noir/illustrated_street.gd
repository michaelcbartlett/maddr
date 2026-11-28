extends "res://noir/street_playtest.gd"
## First complete illustrated assembly; one facing is deliberate until reviewed.
var walk_proof := false

func _ready() -> void:
	super._ready()
	walk_proof=OS.get_cmdline_user_args().has("--walk-proof")
	get_window().title="The Doctor — Illustrated Assembly Test"
	body.hide()
	rig.queue_free()
	rig=preload("res://noir/illustrated_doctor_rig.gd").new();player.add_child(rig);rig.setup(self)
	status.text="Illustrated assembly: southeast pilot"
	# Aim remains on the XZ plane; art is deliberately one reviewed facing.
	for material in materials:
		material.set_shader_parameter("head_facing",Vector3(1,0,1).normalized())

func _physics_process(dt: float) -> void:
	if walk_proof:step(dt,Vector3(.6,0,0),false,false,false)
	else:
		var move:=Controls.move_vec();var stick:=Controls.aim_stick()
		var desired:Vector3=facing
		if stick.length()>.3:desired=Vector3(stick.x,0,stick.y).normalized()
		elif Controls.aim_src=="mouse":desired=aim_from_screen(get_viewport().get_mouse_position())
		# Keep the gun within this one view's authored micro-aim range.
		var delta:=wrapf(atan2(desired.z,desired.x)-PI/4.0,-PI,PI)
		var angle:=PI/4.0+clampf(delta,-deg_to_rad(6),deg_to_rad(6))
		facing=Vector3(cos(angle),0,sin(angle));_set_sector(1)
		step(dt,Vector3(move.x,0,move.y),Controls.firing(),Input.is_action_just_pressed("dash"),Input.is_action_just_pressed("shove"))

func _set_sector(index: int) -> void:
	super._set_sector(index)
	if body!=null:body.hide()

func step(dt: float, move: Vector3, firing: bool, dash_pressed: bool, push_pressed: bool) -> void:
	super.step(dt,move,firing,dash_pressed,push_pressed)
	for material in materials:
		material.set_shader_parameter("head_facing",Vector3(1,0,1).normalized())
	status.text="SOUTHEAST ART PILOT / Aim: "+DIRECTIONS[sector]+" / "+("Paired-leg walk installed" if rig.clips.has("lower-body") else "Walk rendering")

func _build_hud() -> void:
	super._build_hud()
	status.get_parent().get_child(0).text="THE DOCTOR / ILLUSTRATED ASSEMBLY"
	status.get_parent().get_child(1).text="First facing: move freely; aim micro-rotation within southeast view"
	status.get_parent().get_child(2).text="WASD / left stick - LMB / RT fire - Shift / B dash - RMB / LT push - 1-4 light - F1-F3 gun parts"

func _spawn_ghost() -> void:
	if rig==null:return
	for name in rig.layers:
		var source:MeshInstance3D=rig.layers[name]
		var ghost:=MeshInstance3D.new();ghost.mesh=source.mesh;ghost.material_override=source.material_override.duplicate()
		add_child(ghost);ghost.global_transform=source.global_transform
		ghosts.append({"node":ghost,"life":0.13})
