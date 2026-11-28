extends RefCounted
## Render-frame lean for an illustrated upper-body pivot, never the foot/leg root.
const MOVE_ROLL := 5.0
const MOVE_PITCH := 3.0
const DASH_ROLL := 10.0
const DASH_PITCH := 6.0
var angles := Vector2.ZERO

func update(dt: float, movement: Vector3, dashing := false) -> Vector2:
	var direction := Vector2(movement.x,movement.z).limit_length()
	var target := Vector2(direction.y*deg_to_rad(DASH_PITCH if dashing else MOVE_PITCH),
		-direction.x*deg_to_rad(DASH_ROLL if dashing else MOVE_ROLL))
	angles=angles.lerp(target,1.0-exp(-maxf(dt,0.0)*14.0))
	return angles

func apply(upper_body_pivot: Node3D) -> void:
	upper_body_pivot.rotation=Vector3(angles.x,0,angles.y)

func reset() -> void:angles=Vector2.ZERO
