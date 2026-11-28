extends "res://noir/component_rig.gd"
## Coherent illustrated actor with a projectively attached modular 3D weapon.
const ART := "res://art/noir-ready-doctor/"
const WAIST_LOCAL_Y := -0.275
var sprite:MeshInstance3D
var hand_overlay:MeshInstance3D
var offhand_overlay:MeshInstance3D
var offhand_material:ShaderMaterial
var metadata:Dictionary
var view_lookup:Dictionary={}
var assets:Array=[]
var current_view := -1
var current_material:ShaderMaterial
var hand_material:ShaderMaterial
var lean = preload("res://noir/illustrated_lean.gd").new()
var elapsed := 0.0
var gait_time := 0.0
var aim_name := ""
var clips:Dictionary={}
var runs:Dictionary={}
var pushes:Dictionary={}
var push_elapsed:=0.0
var turns:Dictionary={}
var turn=preload("res://noir/micro_turn_player.gd").new()
var visual_facing:=Vector3(1,0,1).normalized()
var grip_pixel := Vector2.ZERO
var hand_card_point := Vector3.ZERO
var hand_world := Vector3.ZERO
var normal_images:Dictionary={}
var resting_grip_normals:Array[Vector3]=[]
var laugh_time:=0.0
var laugh_cooldown:=0.0
var hurt_time:=0.0

func on_hit() -> void:
	hurt_time=.20;laugh_time=0.0

func _normal_at(texture:Texture2D,point:Vector2) -> Vector3:
	var key:int=texture.get_instance_id()
	if not normal_images.has(key):
		var image:Image=texture.get_image()
		if image.is_compressed():image.decompress()
		normal_images[key]=image
	var image:Image=normal_images[key]
	var pixel:Color=image.get_pixel(clampi(int(point.x/768.0*image.get_width()),0,image.get_width()-1),clampi(int(point.y/768.0*image.get_height()),0,image.get_height()-1))
	return Vector3(pixel.r*2-1,pixel.g*2-1,pixel.b*2-1).normalized()

func _texture(path:String) -> Texture2D:
	if ResourceLoader.exists(path):return load(path)
	# A completed art batch can arrive while this development scene is open,
	# before the editor imports its PNGs. Read those complete source images
	# directly; exported builds use the normal imported-resource path above.
	assert(FileAccess.file_exists(path),"Missing reviewed animation asset: "+path)
	var image:=Image.load_from_file(path)
	assert(not image.is_empty(),"Invalid animation image: "+path)
	return ImageTexture.create_from_image(image)

func _frame(prefix:String,row:Dictionary) -> Dictionary:
	var result:Dictionary={"grip":Vector2(row.grip[0],row.grip[1])}
	for key in ["body","normal","hand","lenses","lens_normals"]:result[key]=_texture(prefix+row[key])
	if row.has("offhand"):result["offhand"]=_texture(prefix+row.offhand)
	if row.has("angle_radians"):result["angle_radians"]=float(row.angle_radians)
	if row.has("socket_offset"):result["socket_offset"]=Vector2(row.socket_offset[0],row.socket_offset[1])
	return result

func _apply_frame(frame:Dictionary) -> void:
	current_material.set_shader_parameter("albedo_map",frame.body);current_material.set_shader_parameter("normal_map",frame.normal)
	current_material.set_shader_parameter("lens_mask",frame.lenses);current_material.set_shader_parameter("lens_normals",frame.lens_normals)
	hand_material.set_shader_parameter("albedo_map",frame.hand);hand_material.set_shader_parameter("normal_map",frame.normal)
	if frame.has("offhand"):
		offhand_overlay.show()
		offhand_material.set_shader_parameter("albedo_map",frame.offhand)
		offhand_material.set_shader_parameter("normal_map",frame.normal)
	grip_pixel=frame.grip

func setup(owner_scene:Node3D) -> void:
	illustrated_limbs_only=true;grip_offset=Vector3(0,-.34,.08);grip_length=.50;illustrated_trigger=true
	super.setup(owner_scene)
	metadata=JSON.parse_string(FileAccess.get_file_as_string(ART+"directions.json"))
	assert(metadata.views.size() in [8,16])
	sprite=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(4.6,4.6);quad.subdivide_depth=32
	sprite.mesh=quad;sprite.position.y=2.07;add_child(sprite)
	hand_overlay=MeshInstance3D.new();hand_overlay.mesh=quad;scene.add_child(hand_overlay)
	offhand_overlay=MeshInstance3D.new();offhand_overlay.mesh=quad;scene.add_child(offhand_overlay)
	offhand_material=scene.ink_material(Color.WHITE,true)
	offhand_material.set_shader_parameter("mapped_normals",true)
	offhand_material.set_shader_parameter("shadow_floor",0.0)
	offhand_material.set_shader_parameter("ink_edge_width",0.015)
	offhand_overlay.material_override=offhand_material;offhand_overlay.hide()
	scene.body.hide();scene.body=sprite
	for view in metadata.views:
		view_lookup[view.name]=view
		resting_grip_normals.append(_normal_at(_texture(ART+view.folder+"/body_n.png"),Vector2(view.grip_hand[0],view.grip_hand[1])))
		var material:ShaderMaterial=scene.ink_material(Color.WHITE,true)
		material.set_shader_parameter("shadow_floor",0.0)
		material.set_shader_parameter("ink_edge_width",0.015)
		material.set_shader_parameter("albedo_map",_texture(ART+view.folder+"/body.png"))
		material.set_shader_parameter("normal_map",_texture(ART+view.folder+"/body_n.png"));material.set_shader_parameter("mapped_normals",true)
		material.set_shader_parameter("lens_mask",_texture(ART+view.folder+"/lenses.png"))
		material.set_shader_parameter("lens_normals",_texture(ART+view.folder+"/lens_normals.png"));material.set_shader_parameter("glass",true)
		var hand:ShaderMaterial=scene.ink_material(Color.WHITE,true)
		hand.set_shader_parameter("shadow_floor",0.0)
		hand.set_shader_parameter("ink_edge_width",0.015)
		hand.set_shader_parameter("albedo_map",_texture(ART+view.folder+"/hand.png"));hand.set_shader_parameter("normal_map",_texture(ART+view.folder+"/body_n.png"));hand.set_shader_parameter("mapped_normals",true)
		assets.append({"body":material,"hand":hand})
		for gait in ["walk","run","push"]:
			var path:String=ART+view.folder+"/"+gait+".json"
			if not FileAccess.file_exists(path):continue
			var clip:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path));var frames:Array=[]
			if view.get("require_current_pose",false) and clip.get("pose_sha256","")!=view.source_sha256:continue
			for frame in clip.frames:
				frames.append(_frame(ART+view.folder+"/",frame))
			var target:Dictionary=pushes if gait=="push" else runs if gait=="run" else clips
			var impact:int=int(clip.get("impact_frame",0))
			# Keep the ready drawing, full extension and recovery; remove the
			# prolonged generated anticipation so contact takes one 15fps frame.
			if gait=="push" and impact>1:
				frames=[frames[0]]+frames.slice(impact);impact=1
			target[view.name]={"fps":clip.fps,"frames":frames,"impact_frame":impact}
	if FileAccess.file_exists(ART+"turns.json"):
		var index:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ART+"turns.json"))
		for clip in index.clips:
			var from_pose:Dictionary=view_lookup[clip.from_view];var to_pose:Dictionary=view_lookup[clip.to_view]
			if from_pose.get("require_current_pose",false) and clip.get("from_pose_sha256","")!=from_pose.source_sha256:continue
			if to_pose.get("require_current_pose",false) and clip.get("to_pose_sha256","")!=to_pose.source_sha256:continue
			var frames:Array=[]
			var start_angle:float=metadata.views.find(from_pose)*TAU/metadata.views.size()
			var from_offset:Array=from_pose.get("weapon_socket_offset",[0,0]);var to_offset:Array=to_pose.get("weapon_socket_offset",[0,0])
			for frame in clip.frames:
				var drawing:Dictionary=_frame(ART+clip.folder+"/",frame)
				var fraction:float=clampf(fposmod(drawing.angle_radians-start_angle,TAU)/(TAU/metadata.views.size()),0,1)
				drawing["socket_offset"]=Vector2(from_offset[0],from_offset[1]).lerp(Vector2(to_offset[0],to_offset[1]),fraction)
				frames.append(drawing)
			turns[clip.from_view+">"+clip.to_view]={"fps":clip.fps,"frames":frames}
	set_view(scene.sector)

static func pixel_position(point:Vector2) -> Vector3:
	return Vector3((point.x/768-.5)*4.6,2.07+(.5-point.y/768)*4.6,0)

func begin_shove(facing:Vector3) -> float:
	var view:Dictionary=metadata.views[current_view]
	if not pushes.has(view.name):return -1.0
	var clip:Dictionary=pushes[view.name]
	push_elapsed=0.0;push_t=clip.frames.size()/float(clip.fps);turn.frames=[]
	return float(clip.impact_frame)/float(clip.fps)

func on_enemy_downed(force:=false) -> bool:
	if not force and (laugh_cooldown>0 or randf()>.18):return false
	if push_t>0 or scene.dash_t>0 or recoil>.1:return false
	laugh_time=.65;laugh_cooldown=8.0
	return true

func _gait_frame(view:Dictionary,facing:Vector3,dt:float) -> Dictionary:
	var running:bool=scene.player.velocity.length()>2.4 and runs.has(view.name)
	var clip:Dictionary=runs[view.name] if running else clips[view.name]
	var backwards:bool=scene.player.velocity.dot(facing)<-.2
	gait_time+=dt*(-1.0 if backwards else 1.0)
	return clip.frames[posmod(int(floor(gait_time*clip.fps)),clip.frames.size())]

func safe_upper_depth_scale() -> float:
	var desired:float=1.065 if current_view<=4 else 1.0
	var camera_z:float=scene.camera.global_position.z
	var distance:float=camera_z-sprite.global_position.z
	if distance<=.01:return 1.0
	# The impostor depth allowance must stay in front of the actual backdrop.
	# At the rear boundary the old fixed scale pushed the head through it.
	var available:float=(camera_z-(scene.BACK_FACADE_Z+.12))/distance
	return scene.limit_illustrated_depth(sprite.global_position,minf(desired,maxf(1.0,available)))

func set_view(index:int) -> void:
	if index==current_view:return
	if current_view>=0:turn.begin(metadata.views[current_view].name,metadata.views[index].name,turns)
	current_view=index;var view:Dictionary=metadata.views[index];aim_name=view.name
	current_material=assets[index].body;hand_material=assets[index].hand
	sprite.material_override=current_material;hand_overlay.material_override=hand_material
	gun.scale=Vector3.ONE*float(view.gun_scale)
	grip_pixel=Vector2(view.grip_hand[0],view.grip_hand[1])

func update(dt:float,facing:Vector3,body_sector:Vector3) -> void:
	elapsed+=dt;recoil=maxf(0,recoil-dt*5);push_t=maxf(0,push_t-dt)
	laugh_cooldown=maxf(0.0,laugh_cooldown-dt)
	laugh_time=maxf(0.0,laugh_time-dt)
	hurt_time=maxf(0.0,hurt_time-dt)
	if push_t>0 or scene.dash_t>0 or recoil>.1:laugh_time=0.0
	if push_t>0:push_elapsed+=dt
	var count:int=metadata.views.size()
	var view_direction:Vector3=body_sector if count==8 else facing
	var next:=posmod(roundi(atan2(view_direction.z,view_direction.x)/TAU*count),count)
	if next!=current_view:set_view(next)
	var view:Dictionary=metadata.views[current_view]
	var laugh_progress:=1.0-laugh_time/.65
	var chuckle:float=maxf(0.0,sin(laugh_progress*TAU*3.0))*sin(laugh_progress*PI) if laugh_time>0 else 0.0
	current_material.set_shader_parameter("chuckle",chuckle)
	visual_facing=Vector3(cos(current_view*TAU/count),0,sin(current_view*TAU/count))
	var turn_frame:Dictionary=turn.advance(dt)
	var moving:bool=scene.player.velocity.length()>.2 and scene.dash_t<=0
	offhand_overlay.hide()
	current_material.set_shader_parameter("animated_lower_body",false)
	current_material.set_shader_parameter("stable_turn_lighting",false)
	if push_t>0 and pushes.has(view.name):
		var clip:Dictionary=pushes[view.name]
		_apply_frame(clip.frames[mini(int(push_elapsed*clip.fps),clip.frames.size()-1)])
		if moving and clips.has(view.name):
			var gait_frame:Dictionary=_gait_frame(view,facing,dt)
			current_material.set_shader_parameter("lower_body_albedo",gait_frame.body)
			current_material.set_shader_parameter("lower_body_normals",gait_frame.normal)
			current_material.set_shader_parameter("animated_lower_body",true)
	elif not turn_frame.is_empty():
		_apply_frame(turn_frame)
		var angle:float=turn_frame.angle_radians;visual_facing=Vector3(cos(angle),0,sin(angle))
		var lighting_angle:float=fposmod(angle,TAU)/(TAU/count)
		var first:int=int(floor(lighting_angle))%count;var second:int=(first+1)%count
		current_material.set_shader_parameter("resting_normal_a",_texture(ART+metadata.views[first].folder+"/body_n.png"))
		current_material.set_shader_parameter("resting_normal_b",_texture(ART+metadata.views[second].folder+"/body_n.png"))
		current_material.set_shader_parameter("resting_normal_blend",fposmod(lighting_angle,1.0))
		current_material.set_shader_parameter("stable_turn_lighting",true)
		if moving:
			var leg_sector:int=posmod(roundi(angle/TAU*count),count)
			var leg_view:Dictionary=metadata.views[leg_sector]
			if clips.has(leg_view.name):
				var gait_frame:Dictionary=_gait_frame(leg_view,facing,dt)
				current_material.set_shader_parameter("lower_body_albedo",gait_frame.body)
				current_material.set_shader_parameter("lower_body_normals",gait_frame.normal)
				current_material.set_shader_parameter("animated_lower_body",true)
	elif moving and clips.has(view.name):
		_apply_frame(_gait_frame(view,facing,dt))
	else:
		current_material.set_shader_parameter("albedo_map",_texture(ART+view.folder+"/body.png"));current_material.set_shader_parameter("normal_map",_texture(ART+view.folder+"/body_n.png"))
		current_material.set_shader_parameter("lens_mask",_texture(ART+view.folder+"/lenses.png"));current_material.set_shader_parameter("lens_normals",_texture(ART+view.folder+"/lens_normals.png"))
		hand_material.set_shader_parameter("albedo_map",_texture(ART+view.folder+"/hand.png"));hand_material.set_shader_parameter("normal_map",_texture(ART+view.folder+"/body_n.png"))
		grip_pixel=Vector2(view.grip_hand[0],view.grip_hand[1])
	lean.update(dt,scene.dash_vector if scene.dash_t>0 else scene.player.velocity/1.8,scene.dash_t>0)
	var hurt_amount:float=sin((1.0-hurt_time/.20)*PI) if hurt_time>0 else 0.0
	var shear:float=-tan(lean.angles.y)-recoil*facing.x*.018-hurt_amount*.075*(1.0 if facing.x>=0 else -1.0)
	for material in [current_material,hand_material,offhand_material]:
		material.set_shader_parameter("hit_flash",minf(hurt_time/.12,1.0))
	current_material.set_shader_parameter("waist_lean",shear);hand_material.set_shader_parameter("waist_lean",shear)
	offhand_material.set_shader_parameter("waist_lean",shear)
	var offset:Array=view.get("weapon_socket_offset",[0,0])
	if turn_frame.has("socket_offset"):offset=[turn_frame.socket_offset.x,turn_frame.socket_offset.y]
	# The gray-palm centroid tracks motion; the authored offset locates the
	# actual grip socket at the curled fingers, rather than burying the receiver.
	var point:=pixel_position(grip_pixel+Vector2(offset[0],offset[1]));point.x+=shear*maxf(point.y-2.07-WAIST_LOCAL_Y,0)
	hand_card_point=to_global(point)
	gun.rotation.y=atan2(-facing.x,-facing.z)
	var height:float=scene.player.global_position.y+scene.SHOT_HEIGHT+(gun.basis*grip_offset).y
	# The sprite is an impostor. Intersect the hand's viewing ray with the
	# firing-height plane: fixed muzzle height and exact screen-space grip.
	var screen:Vector2=scene.camera.unproject_position(hand_card_point)
	var origin:Vector3=scene.camera.project_ray_origin(screen);var direction:Vector3=scene.camera.project_ray_normal(screen)
	var hit:Variant=Plane(Vector3.UP,height).intersects_ray(origin,direction)
	hand_world=hit if hit!=null else hand_card_point
	# The moving drawing's grip can cross a normal-map cutout during a turn.
	# Use the authored resting palms and continuous aim instead of sampling
	# those unrelated pixels, which made the complete gun flash dark/bright.
	var light_angle:float=fposmod(atan2(facing.z,facing.x),TAU)/(TAU/count)
	var light_first:int=int(floor(light_angle))%count;var light_second:int=(light_first+1)%count
	var light_anchor:Vector3=global_position+Vector3(0,scene.SHOT_HEIGHT+grip_offset.y,0)
	var light_direction:Vector3=(scene.lamp_position-light_anchor).normalized()
	var first_normal:Vector3=(sprite.global_basis*resting_grip_normals[light_first]).normalized()
	var second_normal:Vector3=(sprite.global_basis*resting_grip_normals[light_second]).normalized()
	var incidence:float=lerpf(first_normal.dot(light_direction),second_normal.dot(light_direction),fposmod(light_angle,1.0))
	var bearer_visibility:float=smoothstep(.34,.43,incidence)
	for material:ShaderMaterial in weapon_materials.values():
		material.set_shader_parameter("match_bearer_shadow",true)
		material.set_shader_parameter("bearer_visibility",bearer_visibility)
	# Rotate only the isolated illustrated gripping fingers by a few degrees.
	# The socket stays fixed while the 3D weapon aims within a drawn sector.
	var aim_screen:Vector2=scene.camera.unproject_position(hand_world+facing)-screen
	var pose_screen:Vector2=scene.camera.unproject_position(hand_world+visual_facing)-screen
	var hand_tilt:float=clampf(wrapf(aim_screen.angle()-pose_screen.angle(),-PI,PI),-deg_to_rad(8.0),deg_to_rad(8.0))
	hand_material.set_shader_parameter("hand_tilt_angle",hand_tilt)
	hand_material.set_shader_parameter("hand_tilt_pivot",grip_pixel/768.0)
	gun.position=to_local(hand_world)-gun.basis*grip_offset;wrist=to_local(hand_world)
	gun.visible=view.get("weapon_held",view.proxy_box!=null)
	# A perspective-correct illustrated finger layer sits at the actual grip,
	# slightly in front of its handle; world occlusion still applies.
	var camera_position:Vector3=scene.camera.global_position
	var card_center:Vector3=to_global(Vector3(0,2.07,0))
	# Preserve the projected illustration while giving the front-facing weapon
	# real space in front of the torso card. Otherwise raising the grip socket
	# can bury the rear of the gun in this flat impostor's depth plane.
	current_material.set_shader_parameter("upper_card_depth_scale",safe_upper_depth_scale())
	var hand_distance:float=camera_position.distance_to(hand_world)
	var ratio:float=(hand_distance-.12)/maxf(.01,camera_position.distance_to(hand_card_point))
	hand_overlay.global_position=camera_position+(card_center-camera_position)*ratio
	hand_overlay.scale=Vector3.ONE*ratio;hand_overlay.global_rotation=sprite.global_rotation
	var offhand_ratio:float=(hand_distance-.18)/maxf(.01,camera_position.distance_to(hand_card_point))
	offhand_overlay.global_position=camera_position+(card_center-camera_position)*offhand_ratio
	offhand_overlay.scale=Vector3.ONE*offhand_ratio;offhand_overlay.global_rotation=sprite.global_rotation
	body_additions.visible=false

func illustrated_arm_count() -> int:return 2

func _exit_tree() -> void:
	if is_instance_valid(hand_overlay):hand_overlay.queue_free()
	if is_instance_valid(offhand_overlay):offhand_overlay.queue_free()
