extends Node3D
## World-space filaments sampled at physics frequency, joining phase afterimages.
var path:Array[Vector3]=[]
var elapsed:=0.0
var ended:=false
var fade_time:=0.0
var camera:Camera3D
var ribbon:MeshInstance3D
var geometry:ImmediateMesh
var material:ShaderMaterial
var sparks:GPUParticles3D

func setup(view_camera:Camera3D,at:Vector3,direction:Vector3) -> void:
	camera=view_camera;path.append(at)
	geometry=ImmediateMesh.new();ribbon=MeshInstance3D.new();ribbon.mesh=geometry
	material=ShaderMaterial.new();material.shader=preload("res://noir/dash_tendril.gdshader")
	ribbon.material_override=material;add_child(ribbon)
	sparks=GPUParticles3D.new();sparks.amount=32;sparks.lifetime=.32;sparks.fixed_fps=60
	sparks.local_coords=false;sparks.visibility_aabb=AABB(Vector3(-24,-4,-14),Vector3(48,14,28))
	var process:=ParticleProcessMaterial.new();process.direction=-direction;process.spread=40
	process.initial_velocity_min=.4;process.initial_velocity_max=1.5;process.gravity=Vector3(0,.4,0)
	process.scale_min=.5;process.scale_max=1.2
	var gradient:=Gradient.new();gradient.offsets=PackedFloat32Array([0,.2,1])
	gradient.colors=PackedColorArray([Color(1,.8,.6,1),Color(1,.04,.01,.8),Color(1,.01,0,0)])
	var ramp:=GradientTexture1D.new();ramp.gradient=gradient;process.color_ramp=ramp;sparks.process_material=process
	var quad:=QuadMesh.new();quad.size=Vector2(.035,.10)
	var spark_material:=StandardMaterial3D.new();spark_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;spark_material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	spark_material.vertex_color_use_as_albedo=true;spark_material.no_depth_test=false;quad.material=spark_material
	sparks.draw_pass_1=quad;add_child(sparks);sparks.global_position=at+Vector3.UP*1.5
	sparks.emitting=true

func advance(dt:float,at:Vector3,active:bool) -> bool:
	elapsed+=dt
	if not ended:
		if path[-1].distance_to(at)>.005:path.append(at)
		sparks.global_position=at+Vector3.UP*1.5
		if not active:ended=true;sparks.emitting=false
	else:fade_time+=dt
	material.set_shader_parameter("fade",maxf(0.0,1.0-fade_time/.35))
	_redraw()
	if fade_time>=.4:queue_free();return false
	return true

func _redraw() -> void:
	geometry.clear_surfaces()
	if path.size()<2:return
	geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for strand in 3:
		for i in path.size()-1:
			var corners:Array[Vector3]=[]
			for j in [i,i+1]:
				var phase:=float(j)/maxi(path.size()-1,1)
				var center:Vector3=path[j]+Vector3(0,1.0+strand*.46,0)
				center+=Vector3(sin(phase*14+strand*2+elapsed*11)*.10,cos(phase*17+strand*2+elapsed*9)*.14,0)
				var tangent:Vector3=path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]
				var side:=tangent.normalized().cross((camera.global_position-center).normalized()).normalized()*.09
				corners.append(center-side);corners.append(center+side)
			var u0:=float(i)/float(path.size()-1);var u1:=float(i+1)/float(path.size()-1)
			var uvs:=[Vector2(u0,0),Vector2(u0,1),Vector2(u1,0),Vector2(u1,1)]
			for index in [0,2,1,1,2,3]:
				geometry.surface_set_uv(uvs[index]);geometry.surface_add_vertex(corners[index])
	geometry.surface_end()
