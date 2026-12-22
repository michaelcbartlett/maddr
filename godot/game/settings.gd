extends Node
## Device preferences belong to the player, independently of the four saved games.
signal changed

const FILE := "user://settings.cfg"
const BUSES := ["Master", "Music", "SFX", "Ambience"]
var volumes := {"Master": 0.8, "Music": 0.7, "SFX": 0.85, "Ambience": 0.7}
var muted := false
var bindings: Dictionary = {}
var memory_only := false
var last_error := OK

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	memory_only = Run.is_test_process()
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus(); var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus); AudioServer.set_bus_send(index, "Master")
	_add_dynamics()
	if not memory_only: load_preferences()
	apply_audio()

## Crowded fights stack a dozen effects at once. Gentle glue on the effects and a ceiling on the
## whole mix keep that from turning into digital clipping.
func _add_dynamics() -> void:
	var effects := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(effects) == 0:
		var glue := AudioEffectCompressor.new()
		glue.threshold = -14.0; glue.ratio = 3.0; glue.attack_us = 3000.0; glue.release_ms = 120.0
		AudioServer.add_bus_effect(effects, glue)
	if AudioServer.get_bus_effect_count(0) == 0:
		var ceiling := AudioEffectHardLimiter.new(); ceiling.ceiling_db = -1.0; ceiling.release = 0.1
		AudioServer.add_bus_effect(0, ceiling)

func volume(bus: String) -> float:
	return float(volumes.get(bus, 1.0))

func set_volume(bus: String, value: float) -> void:
	if not volumes.has(bus): return
	volumes[bus] = clampf(value, 0.0, 1.0); apply_audio(); save(); changed.emit()

func set_muted(value: bool) -> void:
	muted = value; apply_audio(); save(); changed.emit()

func apply_audio() -> void:
	for bus in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index < 0: continue
		var value := volume(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(index, value <= 0.0 or (bus == "Master" and muted))

func reset_audio() -> void:
	volumes = {"Master": 0.8, "Music": 0.7, "SFX": 0.85, "Ambience": 0.7}
	muted = false; apply_audio(); save(); changed.emit()

func save(path := FILE) -> Error:
	if memory_only and path == FILE: return OK
	var config := ConfigFile.new()
	for bus in BUSES: config.set_value("audio", bus, volume(bus))
	config.set_value("audio", "muted", muted)
	for action in bindings: config.set_value("bindings", action, bindings[action])
	last_error = config.save(path)
	return last_error

func load_preferences(path := FILE) -> Error:
	var config := ConfigFile.new(); var error := config.load(path)
	if error != OK: return error
	for bus in BUSES:
		var value: Variant = config.get_value("audio", bus, volume(bus))
		if value is float or value is int: volumes[bus] = clampf(float(value), 0.0, 1.0)
	var mute_value: Variant = config.get_value("audio", "muted", false)
	muted = mute_value if mute_value is bool else false
	bindings.clear()
	if config.has_section("bindings"):
		for action in config.get_section_keys("bindings"):
			var value: Variant = config.get_value("bindings", action)
			if value is Array: bindings[action] = value
	apply_audio(); changed.emit()
	return OK

func apply_bindings() -> void:
	var controls := get_node_or_null("/root/Controls")
	if controls != null: controls.restore_bindings(bindings)
