extends Node3D
## Physical currency: collection, rather than the kill signal, pays the wallet.
var value:=1
var velocity:=Vector3.ZERO
var age:=0.0
var collected:=false
var mesh:MeshInstance3D

func _ready() -> void:
	mesh=MeshInstance3D.new()
	var shape:=TorusMesh.new();shape.inner_radius=.065;shape.outer_radius=.16;shape.rings=8;shape.ring_segments=6
	mesh.mesh=shape;mesh.position.y=.18;add_child(mesh)
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color("ffd76a");material.emission_enabled=true;material.emission=Color("ffd76a")
	mesh.material_override=material

func advance(dt:float,target:Vector3) -> bool:
	if collected:return false
	age+=dt
	position+=velocity*dt;velocity=velocity.move_toward(Vector3.ZERO,dt*8.0)
	var delta:=target-position;delta.y=0
	if age>.2 and delta.length()<2.2:position+=delta.normalized()*minf(delta.length(),dt*9.0)
	mesh.rotation.y+=dt*2.4;mesh.position.y=.18+sin(age*4.0)*.05
	delta=target-position;delta.y=0
	return age>.2 and delta.length()<.45
