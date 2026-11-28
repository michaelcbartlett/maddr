extends Node3D
## Procedural effects stay separate from the reviewed body-animation pixels.
var actor:CharacterBody3D
var emitters:Dictionary={}
var arcs:MeshInstance3D
var arc_mesh:ImmediateMesh
var arc_clock:=0.0
var rng:=RandomNumberGenerator.new()

func setup(owner_actor:CharacterBody3D) -> void:
	actor=owner_actor;rng.seed=get_instance_id()

func _active(kind:String) -> bool:
	return actor.statuses.has(kind) or (actor.dead and actor.death_cause==kind and actor.death_time<.55)

func _process(dt:float) -> void:
	for kind in ["fire","poison","radiation"]:
		var active:=_active(kind)
		if active and not emitters.has(kind):_make_emitter(kind)
		if emitters.has(kind):emitters[kind].emitting=active
	var electrical:=_active("electric") or _active("lightning")
	if electrical and not is_instance_valid(arcs):_make_arcs()
	if is_instance_valid(arcs):
		arcs.visible=electrical;arc_clock-=dt
		if electrical and arc_clock<=0:arc_clock=.04;_redraw_arcs()

func _make_emitter(kind:String) -> void:
	var emitter:=GPUParticles3D.new();emitter.amount=32 if kind=="fire" else 16
	emitter.lifetime=.4;emitter.fixed_fps=60;emitter.local_coords=false
	emitter.visibility_aabb=AABB(Vector3(-3,-2,-3),Vector3(6,8,6))
	var process:=ParticleProcessMaterial.new()
	process.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;process.emission_box_extents=Vector3(.4,1.15,.1)
	process.direction=Vector3.UP;process.spread=25;process.gravity=Vector3(0,.8,0)
	process.initial_velocity_min=.2;process.initial_velocity_max=.8;process.scale_min=.5;process.scale_max=1.0
	emitter.process_material=process
	var quad:=QuadMesh.new();quad.size=Vector2(.32,.65) if kind=="fire" else Vector2(.16,.16)
	var material:=ShaderMaterial.new();material.shader=preload("res://noir/status_particle.gdshader")
	material.set_shader_parameter("flame",kind=="fire")
	material.set_shader_parameter("effect_color",Color(1,.07,.005) if kind=="fire" else Color(.25,1,.04))
	quad.material=material;emitter.draw_pass_1=quad;add_child(emitter);emitter.position.y=1.55
	emitters[kind]=emitter

func _make_arcs() -> void:
	arc_mesh=ImmediateMesh.new();arcs=MeshInstance3D.new();arcs.mesh=arc_mesh
	var material:=ShaderMaterial.new();material.shader=preload("res://noir/dash_tendril.gdshader")
	material.set_shader_parameter("tendril_color",Color(.02,.55,1.0));material.set_shader_parameter("core_color",Color(.8,1,1))
	arcs.material_override=material;add_child(arcs)

func _redraw_arcs() -> void:
	arc_mesh.clear_surfaces();arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 3:
		var start:=Vector3(rng.randf_range(-.6,.6),rng.randf_range(.6,3.4),.08)
		var end:=Vector3(rng.randf_range(-.6,.6),rng.randf_range(.6,3.4),.08)
		var points:Array[Vector3]=[]
		for point in 6:
			var position:=start.lerp(end,float(point)/5.0)
			if point>0 and point<5:position+=Vector3(rng.randf_range(-.15,.15),rng.randf_range(-.1,.1),0)
			points.append(position)
		for segment in 5:
			var tangent:Vector3=points[segment+1]-points[segment]
			var side:=Vector3(-tangent.y,tangent.x,0).normalized()*.035
			var corners:=[points[segment]-side,points[segment]+side,points[segment+1]-side,points[segment+1]+side]
			var uvs:=[Vector2(float(segment)/5,0),Vector2(float(segment)/5,1),Vector2(float(segment+1)/5,0),Vector2(float(segment+1)/5,1)]
			for index in [0,2,1,1,2,3]:arc_mesh.surface_set_uv(uvs[index]);arc_mesh.surface_add_vertex(corners[index])
	arc_mesh.surface_end()
