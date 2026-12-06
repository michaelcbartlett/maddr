extends Node2D
## Reuses the shader quads. Arena owns the timed blasts and gameplay radius.
const Wave = preload("res://fx/blast_wave.gd")
const MAX_WAVES := 20
const PROFILES := {&"microwave": 0, &"fire": 1, &"chemical": 2, &"dust": 3, &"metal": 4}
var _waves: Array[Node2D] = []

func sync(blasts: Array, visible_area: Rect2) -> void:
	var count := 0
	for index in range(blasts.size() - 1, -1, -1):
		if count == MAX_WAVES: break
		var blast: Dictionary = blasts[index]
		if not visible_area.grow(blast.r * Wave.EXTENT).has_point(Vector2(blast.x, blast.y)): continue
		if count == _waves.size():
			var wave = Wave.new()
			add_child(wave)
			_waves.append(wave)
		_waves[count].configure(blast, int(PROFILES.get(blast.style, 1)))
		count += 1
	for i in range(count, _waves.size()): _waves[i].hide()
