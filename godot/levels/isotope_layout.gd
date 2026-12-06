extends RefCounted
## Authored bays keep the generated furniture away from doorways and circulation.

const INSTRUMENT_BAYS := [Vector2(206, 359), Vector2(510, 342), Vector2(909, 378), Vector2(224, 800), Vector2(882, 832)]
const PREP_BAYS := [Vector2(1292, 378), Vector2(1648, 417), Vector2(1294, 822), Vector2(1642, 866)]
const POD_COLUMNS := [1936.0, 2162.0, 2690.0, 2920.0]
const LOADING_BAYS := [710.0, 1008.0, 1306.0, 1604.0, 1902.0, 2200.0, 2740.0]

static func furnish(rng: RandomNumberGenerator) -> Array:
	var fixtures: Array = []
	_staff_rooms(fixtures, rng)
	_containment(fixtures, rng)
	_service(fixtures, rng)
	return fixtures

static func _place(fixtures: Array, kind: String, at: Vector2, size: Vector2) -> void:
	fixtures.append([kind, Rect2(at - Vector2(size.x * 0.5, size.y), size)])

static func _workstations(fixtures: Array, rng: RandomNumberGenerator, bays: Array) -> void:
	var side_index := rng.randi_range(0, bays.size() - 1)
	var style := rng.randi_range(0, 1)
	for i in bays.size():
		var at: Vector2 = bays[i] + Vector2(rng.randi_range(-12, 12), rng.randi_range(-13, 13))
		var kind := "bench" if (i + style) % 2 == 0 else "analyzer"
		if i == side_index:
			_place(fixtures, kind + "_side", at, Vector2(99, 156))
		else:
			_place(fixtures, kind, at, Vector2(218 if kind == "bench" else 224, 69))

static func _staff_rooms(fixtures: Array, rng: RandomNumberGenerator) -> void:
	_workstations(fixtures, rng, INSTRUMENT_BAYS)
	_workstations(fixtures, rng, PREP_BAYS)
	for at in [Vector2(105, 567), Vector2(1008, 585), Vector2(1060, 212), Vector2(1218, 162), Vector2(1710, 184)]:
		_place(fixtures, "cabinet", at, Vector2(83, 43))
	for at in [Vector2(387, 545), Vector2(1524, 577), Vector2(1279, 617)]:
		_place(fixtures, "cart", at + Vector2(rng.randi_range(-18, 18), 0), Vector2(112, 42))
	_place(fixtures, "cabinet", Vector2(84, 949) if rng.randf() < 0.5 else Vector2(1081, 945), Vector2(83, 43))

static func _containment(fixtures: Array, rng: RandomNumberGenerator) -> void:
	var row_shift := rng.randi_range(-28, 28)
	for x in POD_COLUMNS:
		_place(fixtures, "pod", Vector2(x, 420 + row_shift), Vector2(90, 58))
		_place(fixtures, "pod", Vector2(x + rng.randi_range(-22, 22), 627 - row_shift), Vector2(90, 58))
	for at in [Vector2(2049, 234), Vector2(2815, 235)]:
		_place(fixtures, "manifold", at, Vector2(136, 56))
	for at in [Vector2(2108, 835), Vector2(2795, 861)]:
		_place(fixtures, "shielded", at + Vector2(rng.randi_range(-28, 28), 0), Vector2(224, 69))
	for at in [Vector2(1876, 998), Vector2(3032, 989), Vector2(3050, 320)]:
		_place(fixtures, "transfer", at, Vector2(123, 55))
	var cart := Vector2(2240, 987) if rng.randf() < 0.5 else Vector2(2675, 993)
	_place(fixtures, "cart", cart, Vector2(126, 47))

static func _service(fixtures: Array, rng: RandomNumberGenerator) -> void:
	for at in [Vector2(158, 1693), Vector2(442, 1710), Vector2(127, 2062)]:
		_place(fixtures, "cabinet", at, Vector2(93, 50))
	_place(fixtures, "cart", Vector2(350, 2090), Vector2(126, 49))
	for x in [754.0, 888.0, 1040.0]:
		_place(fixtures, "crate", Vector2(x + rng.randi_range(-13, 13), 1940), Vector2(89, 59))
	for x in LOADING_BAYS:
		var extra := rng.randf() < 0.60
		_place(fixtures, "crate", Vector2(x + 66, 2125), Vector2(88, 60))
		if extra: _place(fixtures, "crate", Vector2(x + 171, 2125), Vector2(75, 54))
	for at in [Vector2(2050, 1948), Vector2(3026, 1946)]:
		_place(fixtures, "cart", at + Vector2(rng.randi_range(-24, 24), 0), Vector2(126, 51))
	for at in [Vector2(367, 1433), Vector2(957, 1418), Vector2(2898, 1438)]:
		_place(fixtures, "cabinet", at, Vector2(85, 46))
