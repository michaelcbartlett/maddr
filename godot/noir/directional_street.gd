extends "res://noir/street_playtest.gd"
## Full independent right-stick aiming, backed by reviewed directional art.
func _ready() -> void:
	super._ready();get_window().title="The Doctor — Directional Illustrated Test"
	body.hide();rig.queue_free()
	rig=preload("res://noir/directional_doctor_rig.gd").new();player.add_child(rig);rig.setup(self)

func _set_sector(index:int) -> void:
	super._set_sector(index)
	if body!=null:body.hide()

func step(dt:float,move:Vector3,firing:bool,dash_pressed:bool,push_pressed:bool) -> void:
	super.step(dt,move,firing,dash_pressed,push_pressed)
	for material in materials:material.set_shader_parameter("head_facing",facing)
	status.text="Aim: "+rig.aim_name+" / "+str(rig.metadata.views.size())+" authored facings / "+str(rig.gait_assets.size())+" leg cycles"

func _build_hud() -> void:
	super._build_hud()
	status.get_parent().get_child(0).text="THE DOCTOR / DIRECTIONAL ILLUSTRATED TEST"
	status.get_parent().get_child(1).text="Left stick moves / right stick faces and aims / RT fire / B dash / LT push"
	status.get_parent().get_child(2).text="WASD + mouse / LMB fire / Shift dash / RMB push / 1-4 lighting / F1-F3 blaster parts"

func _spawn_ghost() -> void:
	if rig==null:return
	for source in rig.layers.values():
		var ghost:=MeshInstance3D.new();ghost.mesh=source.mesh;ghost.material_override=source.material_override.duplicate()
		add_child(ghost);ghost.global_transform=source.global_transform;ghosts.append({"node":ghost,"life":.13})
