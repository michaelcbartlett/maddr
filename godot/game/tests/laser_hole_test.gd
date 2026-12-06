extends SceneTree
## Laser burn-through: dedicated clip choice, impact-frame gating and tracked chest anchors.
const EditedArt = preload("res://enemies/edited_art.gd")
const Corpse = preload("res://enemies/enemy_corpse.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(label)
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var cell := Rect2(0, 0, 10, 10)
	EditedArt._clips["laser_test/death_laser"] = {"cell": Vector2i(10, 10), "metadata": {"fps": 10, "frame_count": 3, "impact_frame": 1, "chest_tracked": true}}
	var sheet := {"kind": "laser_test", "family": "human", "foot": 0.0,
		"frames": {"death": [cell], "death_laser": [cell, cell, cell]},
		"anchors": {"idle": [{}], "death_laser": [{"chest": Vector2(1, -20)}, {"chest": Vector2(2, -18)}, {"chest": Vector2(-6, -8)}]}}
	var corpse = Corpse.new()
	corpse.setup(sheet, -1, Vector2.ZERO, "", false)
	corpse.launch(Vector2(500, 0))
	corpse.burn_hole(5.0)
	check(corpse.state == "death_laser" and corpse.frames == 3 and is_equal_approx(corpse.fps, 10.0), "a lethal beam plays the dedicated laser clip")
	check(not corpse.launched and corpse.launch_velocity == Vector2.ZERO, "the laser clip burns through instead of knocking the body away")
	corpse.t = 0.05; corpse._position_hole("death_laser", 0, Vector2.ZERO)
	check(corpse.material.get_shader_parameter("opened") == 0.0 and not corpse.hole_open, "no hole before the impact frame")
	corpse.t = 0.2; corpse._position_hole("death_laser", 2, Vector2(0, 4))
	check(corpse.material.get_shader_parameter("opened") == 1.0 and is_equal_approx(corpse.opened_at, 0.2), "hole opens on the impact frame")
	check(corpse.hole_center == Vector2(6, -4), "hole follows the tracked chest anchor, mirrored for the facing")
	check(is_equal_approx(corpse.material.get_shader_parameter("glow"), 1.0), "hole starts white-hot when it opens")
	corpse.t = 2.0; corpse._position_hole("death_laser", 2, Vector2.ZERO)
	check(corpse.material.get_shader_parameter("glow") == 0.0, "the rim cools")
	corpse.free()
	EditedArt._clips.erase("laser_test/death_laser")
	print("LASER HOLE: %d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
