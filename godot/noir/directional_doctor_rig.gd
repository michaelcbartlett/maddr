extends "res://noir/component_rig.gd"
## Direction-count-independent illustrated layers: eight or sixteen authored views.
const ART := "res://art/noir-doctor-eight/"
var metadata: Dictionary
var view_assets: Array = []
var upper_pivot: Node3D
var arm_pivots: Dictionary = {}
var layers: Dictionary = {}
var lean = preload("res://noir/illustrated_lean.gd").new()
var waist_height := 0.0
var current_view := -1
var leg_view := -1
var gait_time := 0.0
var gait_reverse := false
var aim_name := ""
var gait_assets: Dictionary = {}

func setup(owner_scene: Node3D) -> void:
	super.setup(owner_scene);gun.scale=Vector3.ONE*.62
	primary_hand.hide();off_hand.hide()
	for mesh in forearms:mesh.hide()
	metadata=JSON.parse_string(FileAccess.get_file_as_string(ART+"directions.json"))
	assert(metadata.views.size() in [8,16],"Install eight or sixteen reviewed authored views")
	upper_pivot=Node3D.new();add_child(upper_pivot)
	waist_height=pixel_position(Vector2(384,430)).y;upper_pivot.position.y=waist_height
	for name in ["lower-body","upper-body","grip","offhand"]:
		var parent:Node3D=self if name=="lower-body" else upper_pivot
		if name in ["grip","offhand"]:
			var pivot:=Node3D.new();upper_pivot.add_child(pivot);arm_pivots[name]=pivot;parent=pivot
		var mesh:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(4.6,4.6);mesh.mesh=quad;parent.add_child(mesh)
		mesh.position.y=2.07 if parent==self else 2.07-waist_height
		layers[name]=mesh
	for view in metadata.views:
		var assets:Dictionary={}
		for name in ["lower-body","upper-body","grip","offhand"]:
			var material:ShaderMaterial=scene.ink_material(Color.WHITE,true)
			material.set_shader_parameter("albedo_map",load(ART+view.folder+"/"+name+".png"))
			material.set_shader_parameter("normal_map",load(ART+view.folder+"/"+name+"_n.png"))
			material.set_shader_parameter("mapped_normals",true)
			if name=="upper-body":
				material.set_shader_parameter("glass",true)
				material.set_shader_parameter("lens_mask",load(ART+view.folder+"/lenses.png"))
				material.set_shader_parameter("lens_normals",load(ART+view.folder+"/lens_normals.png"))
			assets[name]=material
		view_assets.append(assets)
		var path:String=ART+view.folder+"/walk.json"
		if FileAccess.file_exists(path):
			var clip:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path));var frames:Array=[]
			for frame in clip.frames:frames.append([load(ART+view.folder+"/"+frame.albedo),load(ART+view.folder+"/"+frame.normal)])
			gait_assets[view.folder]={"frames":frames,"fps":clip.fps}
	set_view(1 if metadata.views.size()==8 else 2)

static func pixel_position(point:Vector2) -> Vector3:
	return Vector3((point.x/768.0-.5)*4.6,2.07+(.5-point.y/768.0)*4.6,0)

static func view_for(direction:Vector3,count:int) -> int:
	return posmod(roundi(atan2(direction.z,direction.x)/TAU*count),count)

func set_view(index:int) -> void:
	if index==current_view:return
	current_view=index
	var view:Dictionary=metadata.views[index];aim_name=view.name
	for name in ["upper-body","grip","offhand"]:layers[name].material_override=view_assets[index][name]
	for name in ["grip","offhand"]:
		var socket:Array=view[name+"_shoulder"]
		var position:=pixel_position(Vector2(socket[0],socket[1]));position.y-=waist_height
		position.z=float(view[name+"_depth"])
		arm_pivots[name].position=position
		layers[name].position=Vector3(0,2.07-waist_height,0)-Vector3(position.x,position.y,0)
	if leg_view<0:set_leg_view(index)

func set_leg_view(index:int) -> void:
	leg_view=index;layers["lower-body"].material_override=view_assets[index]["lower-body"]

func update(dt:float,facing:Vector3,body_sector:Vector3) -> void:
	recoil=maxf(0,recoil-dt*5);push_t=maxf(0,push_t-dt)
	var count:int=metadata.views.size();var next:=view_for(facing,count)
	var angle:float=float(current_view)*TAU/count
	var current_axis:=Vector3(cos(angle),0,sin(angle))
	if next!=current_view and current_axis.dot(facing)<cos(PI/count+.025):set_view(next)
	var movement:Vector3=scene.player.velocity
	var moving:bool=movement.length()>.2 and scene.dash_t<=0
	var lower_index:=current_view;gait_reverse=false
	if moving:
		var travel:=movement.normalized()
		# Lower-body travel and upper-body aim are independent. Behind the aim
		# hemisphere, retain a forward-facing pelvis and reverse the gait.
		gait_reverse=travel.dot(facing)<-.05
		lower_index=view_for(-travel if gait_reverse else travel,count)
		gait_time+=dt*clampf(movement.length()/4.0,.3,1.5)
	if lower_index!=leg_view:set_leg_view(lower_index)
	var lower:Dictionary=metadata.views[leg_view]
	if moving and gait_assets.has(lower.folder):
		var clip:Dictionary=gait_assets[lower.folder]
		var cursor:int=posmod(int(gait_time*clip.fps)*(-1 if gait_reverse else 1),clip.frames.size())
		var pair:Array=clip.frames[cursor]
		var material:ShaderMaterial=layers["lower-body"].material_override
		material.set_shader_parameter("albedo_map",pair[0]);material.set_shader_parameter("normal_map",pair[1])
	else:
		var material:ShaderMaterial=layers["lower-body"].material_override
		material.set_shader_parameter("albedo_map",load(ART+lower.folder+"/lower-body.png"))
		material.set_shader_parameter("normal_map",load(ART+lower.folder+"/lower-body_n.png"))
	upper_pivot.position.y=waist_height
	lean.update(dt,scene.dash_vector if scene.dash_t>0 else movement/4,scene.dash_t>0);lean.apply(upper_pivot)
	var push:float=sin(clampf(push_t/.34,0,1)*PI)
	arm_pivots.offhand.rotation.z=-push*.12*signf(facing.x)
	arm_pivots.grip.rotation.z=recoil*.025*signf(facing.x)
	var view:Dictionary=metadata.views[current_view];var point:Array=view.grip_hand;var shoulder:Array=view.grip_shoulder
	var hand_in_arm:=Vector3((float(point[0])-float(shoulder[0]))/768*4.6,-(float(point[1])-float(shoulder[1]))/768*4.6,0)
	var hand_in_upper:Vector3=arm_pivots.grip.transform*hand_in_arm
	var hand:Vector3=upper_pivot.transform*hand_in_upper
	gun.rotation.y=atan2(-facing.x,-facing.z)
	var desired_hand_y:float=scene.SHOT_HEIGHT+(gun.basis*GRIP_POINT).y
	upper_pivot.position.y+=desired_hand_y-hand.y
	hand=upper_pivot.transform*hand_in_upper
	gun.position=hand-gun.basis*GRIP_POINT;wrist=hand
	body_additions.visible=false

func illustrated_arm_count() -> int:return 2
