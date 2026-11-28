extends Node3D
## Independent gun parts and two articulated forearms; no baked weapon combinations.
var scene: Node3D
var gun: Node3D
var primary_hand: Node3D
var off_hand: Node3D
var forearms: Array[MeshInstance3D] = []
var recoil := 0.0
var push_t := 0.0
var barrel_variant := 0
var capacitor_variant := 0
var addon_variant := 0
var body_additions: Node3D
var body_kit := false
var arm_meshes: Array[MeshInstance3D] = []
const GRIP_POINT := Vector3(0,-0.20,0.08)
var grip_offset := GRIP_POINT
var grip_length := 0.30
var illustrated_trigger := false
var primary_elbow := Vector3.ZERO
var off_elbow := Vector3.ZERO
var wrist := Vector3.ZERO
var weapon_materials: Dictionary = {}
var illustrated_limbs_only := false

func setup(owner_scene: Node3D) -> void:
	scene = owner_scene
	gun = Node3D.new(); add_child(gun)
	primary_hand = Node3D.new(); gun.add_child(primary_hand); primary_hand.position=GRIP_POINT
	off_hand = Node3D.new(); add_child(off_hand)
	body_additions=Node3D.new();add_child(body_additions)
	scene.make_box(Vector3(0,2.1,0.45),Vector3(0.7,0.9,0.35),Color(0.14,0.14,0.14),body_additions)
	scene.make_box(Vector3(0.62,2.0,0),Vector3(0.42,0.3,0.55),Color(0.72,0.72,0.72),body_additions)
	body_additions.visible=false
	if illustrated_limbs_only:
		rebuild();return
	# A wrapped grip: palm behind the handle, fingers around its front, thumb on side.
	var palm: MeshInstance3D=scene.make_sphere(Vector3(0,0,0.065),0.16,Color(0.72,0.72,0.72),primary_hand)
	palm.scale=Vector3(0.9,0.9,0.5)
	for finger in 3:
		scene.make_box(Vector3(0,0.065-finger*0.065,-0.065),Vector3(0.23,0.055,0.085),Color(0.76,0.76,0.76),primary_hand)
	scene.make_sphere(Vector3(0.14,0.04,-0.01),0.07,Color(0.76,0.76,0.76),primary_hand)
	var off_palm: MeshInstance3D=scene.make_sphere(Vector3.ZERO,0.17,Color(0.72,0.72,0.72),off_hand)
	off_palm.scale=Vector3(0.8,1.0,0.65)
	for i in 2:
		var mesh := MeshInstance3D.new(); var shape := CylinderMesh.new()
		shape.top_radius=0.11;shape.bottom_radius=0.13;shape.height=1.0;shape.radial_segments=6
		mesh.mesh=shape;mesh.material_override=scene.ink_material(Color(0.54,0.54,0.54))
		add_child(mesh); forearms.append(mesh)
	rebuild()

func rebuild() -> void:
	for child in gun.get_children():
		if child!=primary_hand:child.queue_free()
	# Gun-local -Z is the firing axis. Every part uses the same rigid assembly.
	_cylinder(Vector3(0,0,-0.18),0.22,0.62,Color(0.72,0.72,0.72))
	scene.make_box(Vector3(0,grip_offset.y+0.01,0.03),Vector3(0.12,grip_length,0.16),Color(0.10,0.10,0.10),gun)
	if illustrated_trigger:
		var guard:=MeshInstance3D.new();var ring:=TorusMesh.new()
		ring.inner_radius=.105;ring.outer_radius=.135;ring.rings=16;ring.ring_segments=8
		guard.mesh=ring;guard.position=Vector3(0,-.25,-.18);guard.rotation.z=PI/2
		guard.material_override=scene.ink_material(Color(.10,.10,.10));gun.add_child(guard)
		scene.make_box(Vector3(0,-.23,-.18),Vector3(.035,.11,.035),Color(.12,.12,.12),gun)
	var length := 0.45 + barrel_variant*0.15
	_cylinder(Vector3(0,0,-0.43-length*0.5),0.12+barrel_variant*0.025,length,Color(0.82,0.82,0.82))
	_cylinder(Vector3(0,0,-0.45-length),0.20+barrel_variant*0.02,0.13,Color(0.12,0.12,0.12))
	_cylinder(Vector3(0,0,-0.525-length),0.13+barrel_variant*0.02,0.025,Color(0.025,0.025,0.025))
	for z in [-0.38,-0.22,-0.06]:_cylinder(Vector3(0,0,z),0.235,0.035,Color(0.12,0.12,0.12))
	_cylinder(Vector3(0,0.24,-0.13),0.12+capacitor_variant*0.025,0.35,Color(0.72,0.025,0.018))
	_cylinder(Vector3(0,0.24,0.06),0.145+capacitor_variant*0.025,0.06,Color(0.72,0.72,0.72))
	_cylinder(Vector3(0,0.24,-0.32),0.145+capacitor_variant*0.025,0.06,Color(0.72,0.72,0.72))
	if addon_variant > 0:
		scene.make_box(Vector3(0.22,0,-0.15),Vector3(0.12,0.18,0.50),Color(0.8,0.8,0.8),gun)
	for child in gun.get_children():
		if child is MeshInstance3D and not child.is_queued_for_deletion():
			var old:ShaderMaterial=child.material_override
			var color:Color=old.get_shader_parameter("tint")
			if not weapon_materials.has(color):
				var material:=ShaderMaterial.new();material.shader=preload("res://noir/weapon_ink.gdshader")
				material.set_shader_parameter("tint",color);material.next_pass=old.next_pass
				weapon_materials[color]=material;scene.materials.append(material)
			child.material_override=weapon_materials[color]

func _cylinder(at: Vector3, radius: float, length: float, color: Color) -> void:
	var mesh:=MeshInstance3D.new();var shape:=CylinderMesh.new()
	shape.top_radius=radius;shape.bottom_radius=radius;shape.height=length;shape.radial_segments=12
	mesh.mesh=shape;mesh.position=at;mesh.rotation.x=PI/2.0;mesh.material_override=scene.ink_material(color)
	gun.add_child(mesh)

func update(dt: float, facing: Vector3, body_sector: Vector3) -> void:
	recoil=maxf(0.0,recoil-dt*5.0);push_t=maxf(0.0,push_t-dt)
	var side := Vector3(-body_sector.z,0.0,body_sector.x)
	body_additions.visible=body_kit
	body_additions.rotation.y=atan2(-body_sector.x,-body_sector.z)
	primary_elbow=scene.elbow_anchor(true)
	off_elbow=scene.elbow_anchor(false)
	var hand := primary_elbow+facing*(0.72-recoil*0.15)
	hand.y=scene.SHOT_HEIGHT+GRIP_POINT.y
	gun.rotation.y=atan2(-facing.x,-facing.z)
	gun.position=hand-gun.basis*GRIP_POINT
	# Small wrist rotation stays within the current body sector; no sweeping sprite arm.
	wrist=gun.transform*GRIP_POINT
	var extension := sin(clampf(push_t/0.34,0.0,1.0)*PI)
	off_hand.position=off_elbow+Vector3(0,-0.30+extension*0.35,0)+facing*(0.12+extension*0.80)
	_link(forearms[0],primary_elbow,wrist)
	_link(forearms[1],off_elbow,off_hand.position)

func _link(mesh: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	mesh.position=(a+b)*0.5
	var difference := b-a
	mesh.scale=Vector3(1.0,difference.length(),1.0)
	mesh.quaternion=Quaternion(Vector3.UP,difference.normalized())

func muzzle() -> Vector3:
	return gun.to_global(Vector3(0,0,-0.96-barrel_variant*0.15))
