extends SceneTree
var failures := 0
var checks := 0

func check(value:bool,label:String) -> void:
	checks+=1
	if not value:failures+=1;push_error(label)

func _initialize() -> void:
	var lean=load("res://noir/illustrated_lean.gd").new()
	var legs:=Node3D.new();root.add_child(legs);legs.position=Vector3(1,0,2)
	var upper:=Node3D.new();root.add_child(upper);upper.position=Vector3(1,2,2)
	for i in 60:lean.update(1.0/60,Vector3.RIGHT)
	lean.apply(upper)
	check(absf(rad_to_deg(upper.rotation.z)+5.0)<0.01,"torso leans toward rightward movement")
	check(legs.position==Vector3(1,0,2) and legs.rotation==Vector3.ZERO,"feet and lower-body root stay planted")
	check(upper.position==Vector3(1,2,2),"waist pivot does not drift")
	for i in 60:lean.update(1.0/60,Vector3.RIGHT,true)
	lean.apply(upper)
	check(absf(rad_to_deg(upper.rotation.z)+10.0)<0.01,"dash uses stronger capped lean")
	for i in 120:lean.update(1.0/60,Vector3.ZERO)
	check(lean.angles.length()<0.0001,"lean smoothly returns to neutral")
	lean.reset();lean.update(0.5,Vector3(10,0,10),true)
	check(absf(rad_to_deg(lean.angles.y))<=10.0 and absf(rad_to_deg(lean.angles.x))<=6.0,"diagonal magnitude cannot exceed lean caps")
	print("ILLUSTRATED LEAN: ",checks," checks; failures=",failures);quit(failures)
