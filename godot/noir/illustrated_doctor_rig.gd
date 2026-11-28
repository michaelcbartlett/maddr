extends "res://noir/component_rig.gd"
## Illustrated arms share the waist pivot; geometry is used only for the blaster.
const ART := "res://art/noir-layered-doctor/"
var upper_pivot: Node3D
var layers: Dictionary = {}
var clips: Dictionary = {}
var clip_materials: Dictionary = {}
var elapsed := 0.0
var lean = preload("res://noir/illustrated_lean.gd").new()
var grip_pixel := Vector2(384,402)
var waist_height := 0.0
var gait_time := 0.0

func setup(owner_scene: Node3D) -> void:
	super.setup(owner_scene)
	gun.scale=Vector3.ONE*.62
	primary_hand.hide();off_hand.hide()
	for mesh in forearms:mesh.hide()
	upper_pivot=Node3D.new();add_child(upper_pivot);upper_pivot.position.y=pixel_position(Vector2(384,430)).y
	waist_height=upper_pivot.position.y
	for entry in [["lower-body",0.0],["offhand",0.008],["upper-body",0.016],["grip",0.06]]:
		var name: String=entry[0]
		var parent: Node3D=self if name=="lower-body" else upper_pivot
		var mesh:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(4.6,4.6);mesh.mesh=quad
		parent.add_child(mesh);mesh.position=Vector3(0,2.07,entry[1])
		if parent==upper_pivot:mesh.position.y-=upper_pivot.position.y
		var material:ShaderMaterial=scene.ink_material(Color.WHITE,true)
		material.set_shader_parameter("albedo_map",load(ART+name+".png"))
		material.set_shader_parameter("normal_map",load(ART+name+"_n.png"))
		material.set_shader_parameter("mapped_normals",true)
		if name=="upper-body":
			material.set_shader_parameter("glass",true)
			material.set_shader_parameter("lens_mask",load(ART+"lenses.png"))
			material.set_shader_parameter("lens_normals",load(ART+"lens_normals.png"))
		mesh.material_override=material;layers[name]=mesh
	if FileAccess.file_exists(ART+"clips.json"):
		clips=JSON.parse_string(FileAccess.get_file_as_string(ART+"clips.json"))
		for name in clips:
			var frames:Array=[]
			for frame in clips[name].frames:
				frames.append([load(ART+frame.albedo),load(ART+frame.normal)])
			clip_materials[name]=frames

static func pixel_position(point: Vector2) -> Vector3:
	return Vector3((point.x/768.0-.5)*4.6,2.07+(.5-point.y/768.0)*4.6,0)

func update(dt: float, facing: Vector3, body_sector: Vector3) -> void:
	elapsed+=dt;recoil=maxf(0,recoil-dt*5);push_t=maxf(0,push_t-dt)
	upper_pivot.position.y=waist_height
	lean.update(dt,scene.dash_vector if scene.dash_t>0 else scene.player.velocity/4.0,scene.dash_t>0);lean.apply(upper_pivot)
	var walking:bool=scene.player.velocity.length()>.2 and scene.dash_t<=0
	if walking:gait_time+=dt
	for name in clips:
		var clip:Dictionary=clips[name]
		var cursor:int=int(elapsed*float(clip.fps))%clip.timeline.size()
		# The empty palm motion is only used during a push; idle holds its first pose.
		if name=="offhand":
			cursor=clampi(int((1.0-push_t/.34)*clip.timeline.size()),0,clip.timeline.size()-1) if push_t>0 else 0
		if name=="lower-body":cursor=int(gait_time*float(clip.fps))%clip.timeline.size() if walking else 0
		var index:int=clip.timeline[cursor]
		var pair:Array=clip_materials[name][index]
		var material:ShaderMaterial=layers[name].material_override
		material.set_shader_parameter("albedo_map",pair[0]);material.set_shader_parameter("normal_map",pair[1])
		if name=="grip":grip_pixel=Vector2(clip.frames[index].grip[0],clip.frames[index].grip[1])
	# Match the actual illustrated fingers rather than a generated 3D hand.
	# The calibration anchor marks the barrel; fingers are 23 canvas pixels lower.
	var local_hand:=pixel_position(grip_pixel+Vector2(0,23))
	local_hand.y-=waist_height
	var hand:Vector3=upper_pivot.transform*local_hand
	gun.rotation.y=atan2(-facing.x,-facing.z)
	# Keep the grip joined during torso roll while the muzzle stays on its plane.
	var desired_hand_y:float=scene.SHOT_HEIGHT+(gun.basis*GRIP_POINT).y
	upper_pivot.position.y+=desired_hand_y-hand.y
	hand=upper_pivot.transform*local_hand
	gun.position=hand-gun.basis*GRIP_POINT
	gun.position-=facing*recoil*.07
	layers.grip.position.x=-recoil*.04
	wrist=gun.transform*GRIP_POINT
	body_additions.visible=false

func illustrated_arm_count() -> int:return 2
