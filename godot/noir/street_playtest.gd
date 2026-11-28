extends Node3D
## Isolated 2.5D control prototype: real ground-plane movement and perspective.
const Rig = preload("res://noir/component_rig.gd")
const INK = preload("res://noir/ink_3d.gdshader")
const DIRECTIONS := ["east","southeast","south","southwest","west","northwest","north","northeast"]
const DIR := "res://art/noir-directions/"
const SHOT_HEIGHT := 1.96
const BACK_FACADE_Z := -20.0
const ARENA_Z_MIN := -19.5
const ARENA_Z_MAX := 11.5
const ARENA_HALF_WIDTH := 18.0
const ROAD_HALF_WIDTH := 14.0
const CAR_POSITION := Vector3(12.25,-.01,-2.5)
const CAR_SCALE := 10.5
var camera_track_z:=0.0
var camera: Camera3D
var player: CharacterBody3D
var body: MeshInstance3D
var rig: Node3D
var materials: Array[ShaderMaterial] = []
var flat_materials: Dictionary = {}
var views: Dictionary = {}
var sector := 1
var facing := Vector3(1,0,1).normalized()
var fire_cd := 0.0
var dash_cd := 0.0
var dash_t := 0.0
var dash_vector := Vector3.ZERO
var push_cd := 0.0
var projectiles: Array = []
var waves: Array = []
var ghosts: Array = []
var dash_trails:Array=[]
var dash_ghost_time:=0.0
var props: Array = []
var flash_t := 0.0
var lamp_position := Vector3(3,6,3)
var lamp_color := Color("ffdfad")
var time := 0.0
var status: Label
var capture_path := ""
var capture_tick := 0
var force_sector := -1
var captured := false
var reticle: Node2D
var direction_metadata: Dictionary = {}

func _ready() -> void:
	get_window().title="The Doctor — Perspective Street Test"
	var environment := WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("08090b")
	add_child(environment)
	camera=Camera3D.new(); camera.position=Vector3(0,11.8,20.8);camera.fov=24.0
	add_child(camera);camera.look_at(Vector3(0,1.6,0));camera.current=true
	_build_street()
	player=CharacterBody3D.new();add_child(player);player.position=Vector3(0,0,1)
	var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
	capsule.radius=0.45;capsule.height=2.8;shape.shape=capsule;shape.position.y=1.4;player.add_child(shape)
	body=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(4.6,4.6)
	body.mesh=quad;body.position.y=2.07;player.add_child(body)
	_load_views();_set_sector(1)
	rig=create_rig();player.add_child(rig);rig.setup(self)
	_build_hud()
	var args:=OS.get_cmdline_user_args();var i:=args.find("--capture")
	if i>=0:capture_path=args[i+1]
	i=args.find("--facing")
	if i>=0:force_sector=DIRECTIONS.find(args[i+1])
	i=args.find("--depth")
	if i>=0:player.position.z=float(args[i+1])
	if force_sector>=0:
		facing=sector_vector(force_sector);_set_sector(force_sector)

func is_playing() -> bool:return true

func create_rig() -> Node3D:return Rig.new()

func ink_material(color: Color, textured := false) -> ShaderMaterial:
	if not textured and flat_materials.has(color):return flat_materials[color]
	var material:=ShaderMaterial.new();material.shader=INK
	var outline:=ShaderMaterial.new();outline.shader=preload("res://noir/outline_3d.gdshader")
	if not textured:material.next_pass=outline
	material.set_shader_parameter("tint",color);material.set_shader_parameter("textured",textured)
	materials.append(material)
	if not textured:flat_materials[color]=material
	return material

func make_box(at: Vector3, size: Vector3, color: Color, parent: Node3D=null) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=size;mesh.mesh=box
	mesh.material_override=ink_material(color);(parent if parent else self).add_child(mesh);mesh.position=at
	return mesh

func limit_illustrated_depth(_point:Vector3,desired:float) -> float:
	return desired

func player_movement_mask(_phasing:bool) -> int:
	return 1

func make_sphere(at: Vector3, radius: float, color: Color, parent: Node3D=null) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=radius;sphere.height=radius*2
	sphere.radial_segments=12;sphere.rings=6;mesh.mesh=sphere;mesh.material_override=ink_material(color)
	(parent if parent else self).add_child(mesh);mesh.position=at;return mesh

func _solid_box(at: Vector3,size: Vector3,color: Color) -> void:
	var solid:=StaticBody3D.new();add_child(solid);solid.position=at
	make_box(Vector3.ZERO,size,color,solid)
	var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;collision.shape=shape;solid.add_child(collision)

func _build_street() -> void:
	_solid_box(Vector3(0,-0.16,-4),Vector3(44,0.3,40),Color(0.045,0.045,0.045))
	_solid_box(Vector3(0,3,BACK_FACADE_Z-.5),Vector3(44,6,0.6),Color(0.13,0.13,0.13))
	for x in [-16.25,16.25]:
		# Flat visual paving over the shared collision floor keeps both sidewalks
		# walkable without requiring the character controller to climb a step.
		make_box(Vector3(x,-.008,-4),Vector3(4.5,.004,40),Color(0.18,0.18,0.18))
		make_box(Vector3(signf(x)*ROAD_HALF_WIDTH,-.004,-4),Vector3(.12,.006,40),Color(.32,.32,.32))
		for z in range(-19,13,2):
			make_box(Vector3(x,-.004,z),Vector3(4.5,.002,.025),Color(.07,.07,.07))
		for z in [-16.0,-8.0,0.0,8.0]:
			make_box(Vector3(signf(x)*17.5,2.4,z),Vector3(0.14,4.8,0.14),Color(0.3,0.3,0.3))
			make_box(Vector3(signf(x)*17.5,4.8,z),Vector3(0.6,0.8,0.6),Color(0.7,0.7,0.7))
			make_box(Vector3(signf(x)*17.5,5.3,z),Vector3(0.85,0.15,0.85),Color(0.06,0.06,0.06))
	for x in [-20.0,-16.0,-12.0,-8.0,-4.0,0.0,4.0,8.0,12.0,16.0,20.0]:
		make_box(Vector3(x,3.4,BACK_FACADE_Z-.14),Vector3(1.6,2.8,0.05),Color(0.025,0.025,0.025))
		make_box(Vector3(x,3.4,BACK_FACADE_Z-.08),Vector3(0.08,2.8,0.06),Color(0.42,0.42,0.42))
		make_box(Vector3(x,3.4,BACK_FACADE_Z-.06),Vector3(1.6,0.08,0.06),Color(0.42,0.42,0.42))
	for row in range(6):
		for col in range(22):
			make_box(Vector3(-21+col*2+(row%2)*0.7,0.5+row*0.9,BACK_FACADE_Z-.16),Vector3(1.88,0.025,0.02),Color(0.25,0.25,0.25))
	var facade_material:=ink_material(Color.WHITE,true)
	facade_material.set_shader_parameter("albedo_map",load("res://art/noir-light-lab/scenery.png"))
	facade_material.set_shader_parameter("normal_map",load("res://art/noir-light-lab/scenery_n.png"))
	facade_material.set_shader_parameter("mapped_normals",true)
	facade_material.set_shader_parameter("uv_scale",Vector2(1.0,0.31))
	for x in [0.0]:
		var facade:=MeshInstance3D.new();var facade_quad:=QuadMesh.new();facade_quad.size=Vector2(24,4.6)
		facade.mesh=facade_quad;facade.position=Vector3(x,3.25,BACK_FACADE_Z)
		facade.material_override=facade_material;add_child(facade)
	# Sparse puddles, smooth specular material distinct from rough road.
	for at in [Vector3(-4,0.01,1),Vector3(4,0.01,-3),Vector3(1,0.01,4)]:
		var puddle:=make_sphere(at,1.0,Color(0.025,0.025,0.025));puddle.scale=Vector3(2.0,0.01,0.65)
		puddle.material_override.set_shader_parameter("sheen",0.7)
	_build_police_car()
	for at in [Vector3(4,0.4,0),Vector3(-5,0.4,-2)]:
		var crate:=make_box(at,Vector3(0.8,0.8,0.8),Color(0.35,0.35,0.35))
		props.append({"node":crate,"velocity":Vector3.ZERO})

func _build_police_car() -> void:
	var car:Node3D=load("res://art/noir-city/police-sedan.glb").instantiate()
	add_child(car);car.position=CAR_POSITION;car.scale=Vector3.ONE*CAR_SCALE
	_apply_car_ink(car)
	# Separate low hull and cabin: beams can pass above the hood while the
	# passenger compartment still blocks a shot at the doctor's muzzle height.
	var ratio:=CAR_SCALE/6.6
	for box in [{"at":Vector3(0,.83,0),"size":Vector3(2.5,1.35,6.2)},
		{"at":Vector3(0,1.89,-.26),"size":Vector3(2.0,.75,2.25)}]:
		var solid:=StaticBody3D.new();add_child(solid);solid.position=CAR_POSITION+box.at*ratio
		var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new()
		shape.size=box.size*ratio;collision.shape=shape;solid.add_child(collision)

func _apply_car_ink(node:Node) -> void:
	if node is MeshInstance3D:
		for surface in node.mesh.get_surface_count():
			var source:Material=node.get_active_material(surface)
			var material:=ink_material(Color.WHITE,true)
			if source is StandardMaterial3D:
				material.set_shader_parameter("albedo_map",source.albedo_texture)
			material.set_shader_parameter("shadow_floor",0.0)
			material.set_shader_parameter("ink_edge_width",.015)
			material.set_shader_parameter("sheen",.08)
			node.set_surface_override_material(surface,material)
	for child in node.get_children():_apply_car_ink(child)

func _load_views() -> void:
	direction_metadata=JSON.parse_string(FileAccess.get_file_as_string(DIR+"directions.json"))
	for name in DIRECTIONS:
		var path: String=DIR+str(name)+".png"
		var exists:=ResourceLoader.exists(path)
		var material:=ink_material(Color.WHITE,true)
		material.set_shader_parameter("albedo_map",load(path if exists else "res://art/noir-light-lab/doctor.png"))
		material.set_shader_parameter("normal_map",load(DIR+name+"_n.png" if exists else "res://art/noir-light-lab/doctor_n.png"))
		material.set_shader_parameter("mapped_normals",true)
		if ResourceLoader.exists(DIR+str(name)+"_arms.png"):
			material.set_shader_parameter("forearm_cutout",load(DIR+str(name)+"_arms.png"))
		if ResourceLoader.exists(DIR+name+"_lenses.png"):
			material.set_shader_parameter("lens_mask",load(DIR+name+"_lenses.png"))
			material.set_shader_parameter("lens_normals",load(DIR+name+"_lens_normals.png"))
			material.set_shader_parameter("glass",true)
		views[name]=material

static func sector_vector(index: int) -> Vector3:
	var angle:=float(index)*TAU/8.0
	return Vector3(cos(angle),0.0,sin(angle))

static func sector_for(vector: Vector3) -> int:
	return posmod(roundi(atan2(vector.z,vector.x)/(TAU/8.0)),8)

func _set_sector(index: int) -> void:
	sector=index;body.material_override=views[DIRECTIONS[sector]]

func elbow_anchor(primary: bool) -> Vector3:
	var pose:Dictionary=direction_metadata.views[DIRECTIONS[sector]]
	var point:Array=pose["primary_elbow" if primary else "off_elbow"]
	return Vector3((float(point[0])-0.5)*4.6,2.07+(0.5-float(point[1]))*4.6,float(point[2]))

func aim_from_screen(point: Vector2) -> Vector3:
	var origin:=camera.project_ray_origin(point);var ray:=camera.project_ray_normal(point)
	var hit: Variant=Plane(Vector3.UP,SHOT_HEIGHT).intersects_ray(origin,ray)
	if hit==null:return facing
	var direction:Vector3=hit-(player.position+Vector3(0,SHOT_HEIGHT,0));direction.y=0
	return direction.normalized() if direction.length()>0.1 else facing

func _physics_process(dt: float) -> void:
	_update_camera(dt)
	var move:=Controls.move_vec();var aim:=Controls.aim_stick()
	if force_sector<0:
		if aim.length()>0.3:facing=Vector3(aim.x,0,aim.y).normalized()
		elif Controls.aim_src=="mouse":facing=aim_from_screen(get_viewport().get_mouse_position())
		var next:=sector_for(facing)
		var dot_value:=facing.dot(sector_vector(sector))
		if next!=sector and dot_value<cos(PI/8.0+0.04):_set_sector(next)
	step(dt,Vector3(move.x,0,move.y),Controls.firing(),Input.is_action_just_pressed("dash"),Input.is_action_just_pressed("shove"))

func _update_camera(dt:float) -> void:
	camera.position.x=lerpf(camera.position.x,clampf(player.position.x,-12.0,12.0),1.0-exp(-6.0*dt))
	camera_track_z=lerpf(camera_track_z,clampf(player.position.z-1.0,-13.0,6.0),1.0-exp(-6.0*dt))
	camera.position.z=20.8+camera_track_z
	# Track horizontally without yawing away from the authored sprite views.
	camera.look_at(Vector3(camera.position.x,1.6,camera_track_z))

func step(dt: float, move: Vector3, firing: bool, dash_pressed: bool, push_pressed: bool) -> void:
	time+=dt;fire_cd=maxf(0,fire_cd-dt);dash_cd=maxf(0,dash_cd-dt);push_cd=maxf(0,push_cd-dt);flash_t=maxf(0,flash_t-dt)
	if dash_pressed and dash_cd<=0:
		dash_vector=move.normalized() if move.length()>0.1 else facing;dash_t=0.18;dash_cd=0.8
		_spawn_ghost()
		dash_ghost_time=.045
		var trail:=preload("res://noir/dash_tendrils.gd").new();add_child(trail)
		trail.setup(camera,player.position,dash_vector);dash_trails.append(trail)
	var was_dashing:=dash_t>0
	player.collision_mask=player_movement_mask(was_dashing)
	if dash_t>0:
		var travel:=minf(dt,dash_t);dash_t-=dt
		player.move_and_collide(dash_vector*travel*(3.8/0.18))
	else:
		player.velocity=move.limit_length()*4.0;player.move_and_slide()
	player.position.x=clampf(player.position.x,-ARENA_HALF_WIDTH,ARENA_HALF_WIDTH);player.position.z=clampf(player.position.z,ARENA_Z_MIN,ARENA_Z_MAX)
	if was_dashing:
		dash_ghost_time-=dt
		if dash_ghost_time<=0 and dash_t>0:_spawn_ghost();dash_ghost_time+=.045
	var living_trails:Array=[]
	for trail in dash_trails:
		if trail.advance(dt,player.position,not trail.ended and dash_t>0):living_trails.append(trail)
	dash_trails=living_trails
	rig.update(dt,facing,sector_vector(sector))
	if firing and fire_cd<=0 and dash_t<=0:_fire()
	if push_pressed and push_cd<=0:_push()
	rig.update(0.0,facing,sector_vector(sector))
	_update_projectiles(dt);_update_waves(dt)
	for prop in props:
		prop.node.position+=prop.velocity*dt;prop.velocity=prop.velocity.move_toward(Vector3.ZERO,dt*12)
		prop.node.position.x=clampf(prop.node.position.x,-ARENA_HALF_WIDTH+.3,ARENA_HALF_WIDTH-.3);prop.node.position.z=clampf(prop.node.position.z,ARENA_Z_MIN+.5,ARENA_Z_MAX-.5)
	for ghost in ghosts:
		ghost.life-=dt
		if ghost.get("phase",false):ghost.node.material_override.set_shader_parameter("fade",maxf(0.0,ghost.life/.24))
		if ghost.life<=0:ghost.node.queue_free()
	ghosts=ghosts.filter(func(g):return g.life>0)
	# Art remains still until reviewed directional locomotion clips are installed.
	var laser_positions:=PackedVector3Array();var laser_energies:=PackedFloat32Array()
	laser_positions.resize(8);laser_energies.resize(8)
	var laser_count:int=mini(projectiles.size(),8)
	for i in laser_count:
		laser_positions[i]=projectiles[projectiles.size()-1-i].node.global_position
		laser_energies[i]=5.0
	for glow in additional_glows():
		if laser_count>=8:break
		laser_positions[laser_count]=glow.position;laser_energies[laser_count]=glow.energy;laser_count+=1
	for material in materials:
		if not is_instance_valid(material):continue
		material.set_shader_parameter("lamp_position",lamp_position)
		material.set_shader_parameter("lamp_color",lamp_color)
		material.set_shader_parameter("head_facing",sector_vector(sector))
		material.set_shader_parameter("flash_position",rig.muzzle())
		material.set_shader_parameter("flash_energy",flash_t*22.0)
		material.set_shader_parameter("laser_count",laser_count)
		material.set_shader_parameter("laser_positions",laser_positions)
		material.set_shader_parameter("laser_energies",laser_energies)
	if status!=null:status.text="Facing: "+DIRECTIONS[sector].to_upper()+"   Dash: "+("READY" if dash_cd<=0 else "%.1f"%dash_cd)+"   Push: "+("READY" if push_cd<=0 else "%.1f"%push_cd)
	if reticle!=null:
		reticle.position=get_viewport().get_mouse_position() if Controls.aim_src=="mouse" else camera.unproject_position(player.position+Vector3(0,SHOT_HEIGHT,0)+facing*4.0)
	if capture_path!="" and not captured:
		capture_tick+=1
		if capture_tick>=20:captured=true;_capture()

func shot_interval() -> float:return .18

func _fire() -> void:
	fire_cd=shot_interval();flash_t=0.10;rig.recoil=1.0
	var shot:=make_sphere(rig.muzzle(),0.065,Color.RED)
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color(1,0.025,0.015);material.emission_enabled=true;material.emission=Color(1,0.03,0.01);material.emission_energy_multiplier=2.0
	shot.material_override=material;shot.scale=Vector3(1,1,2)
	shot.scale.z=5.0;shot.rotation.y=atan2(-facing.x,-facing.z)
	var stats:=projectile_stats()
	projectiles.append({"node":shot,"direction":facing,"life":1.5,"damage":stats.get("damage",1.0),"strength":stats.get("strength",1.0),"status":stats.get("status","")})

func projectile_stats() -> Dictionary:return {}

func additional_glows() -> Array:return []

func _update_projectiles(dt: float) -> void:
	for shot in projectiles:
		var from:Vector3=shot.node.position;var to:Vector3=from+shot.direction*dt*22.0
		var query:=PhysicsRayQueryParameters3D.create(from,to);query.exclude=[player.get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			shot.life=0;to=hit.position
			if hit.collider.has_method("take_damage"):
				hit.collider.take_damage(shot.get("damage",1.0),shot.direction,"blaster",shot.get("strength",1.0))
				if not shot.get("status","").is_empty() and hit.collider.has_method("apply_status"):
					hit.collider.apply_status(shot.status,1.5,3.0)
		for prop in props:
			if Geometry3D.get_closest_point_to_segment(prop.node.position,from,to).distance_to(prop.node.position)<0.5:
				prop.velocity+=shot.direction*1.2;shot.life=0
		shot.node.position=to;shot.life-=dt
		if shot.life<=0:shot.node.queue_free()
	projectiles=projectiles.filter(func(s):return s.life>0)

func _push() -> void:
	push_cd=1.0;rig.push_t=0.34
	_emit_push(facing)

func _emit_push(direction:Vector3) -> void:
	var ring:=MeshInstance3D.new();var builder:=SurfaceTool.new();builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var a:=lerpf(-0.87,0.87,float(i)/32.0);var b:=lerpf(-0.87,0.87,float(i+1)/32.0)
		var outer_a:=Vector3(sin(a),0,-cos(a));var outer_b:=Vector3(sin(b),0,-cos(b))
		for point in [outer_a,outer_b,outer_a*0.93,outer_a*0.93,outer_b,outer_b*0.93]:
			builder.set_normal(Vector3.UP);builder.add_vertex(point)
	ring.mesh=builder.commit();ring.position=player.position+Vector3(0,0.12,0)
	ring.rotation.y=atan2(-direction.x,-direction.z);add_child(ring)
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color(0.9,0.95,1)
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	ring.material_override=material;waves.append({"node":ring,"life":0.32})
	for prop in props:
		var delta:Vector3=prop.node.position-player.position;delta.y=0
		if delta.length()<4.8 and delta.normalized().dot(direction)>0.45:prop.velocity+=delta.normalized()*10.0

func _update_waves(dt: float) -> void:
	for wave in waves:
		wave.life-=dt;wave.node.scale=Vector3.ONE*(0.5+(0.32-wave.life)*13.4)
		if wave.life<=0:wave.node.queue_free()
	waves=waves.filter(func(w):return w.life>0)

func _spawn_ghost() -> void:
	var ghost:=MeshInstance3D.new();ghost.mesh=body.mesh;ghost.material_override=body.material_override
	add_child(ghost);ghost.global_transform=body.global_transform
	ghosts.append({"node":ghost,"life":0.18})

func _build_hud() -> void:
	var layer:=CanvasLayer.new();layer.layer=10;add_child(layer)
	var box:=VBoxContainer.new();box.position=Vector2(18,16);layer.add_child(box)
	var title:=Label.new();title.text="THE DOCTOR / PERSPECTIVE STREET";box.add_child(title)
	var help:=Label.new();help.text="Left stick: move  •  Right stick: face / aim  •  RT: blaster  •  B: dash  •  LT: push";help.add_theme_font_size_override("font_size",13);box.add_child(help)
	var keyboard:=Label.new();keyboard.text="WASD / mouse • LMB fire • Shift dash • RMB push • 1–4 light • F1–F3 gun parts • F4 body kit";keyboard.add_theme_font_size_override("font_size",12);box.add_child(keyboard)
	status=Label.new();status.add_theme_font_size_override("font_size",13);box.add_child(status)
	reticle=Node2D.new();layer.add_child(reticle)
	reticle.draw.connect(func():
		reticle.draw_arc(Vector2.ZERO,4.0,0,TAU,24,Color.BLACK,3.0,true)
		reticle.draw_arc(Vector2.ZERO,4.0,0,TAU,24,Color.WHITE,1.0,true))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():return
	if event is InputEventKey:
		if event.keycode>=KEY_1 and event.keycode<=KEY_4:lamp_color=[Color("ffdfad"),Color("ff2525"),Color("4cff75"),Color.WHITE][event.keycode-KEY_1]
		elif event.keycode==KEY_F1:rig.barrel_variant=(rig.barrel_variant+1)%3;rig.rebuild()
		elif event.keycode==KEY_F2:rig.capacitor_variant=(rig.capacitor_variant+1)%3;rig.rebuild()
		elif event.keycode==KEY_F3:rig.addon_variant=1-rig.addon_variant;rig.rebuild()
		elif event.keycode==KEY_F4:rig.body_kit=not rig.body_kit
		elif event.keycode==KEY_ESCAPE:get_tree().quit()

func _capture() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path)
	print("PERSPECTIVE STREET captured ",capture_path)
	get_tree().quit()
