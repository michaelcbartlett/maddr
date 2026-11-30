extends Node
## Window weather owns its own sound and clock, independent of combat and clone timing.
const RAIN_PATH="res://audio/weather/rain_loop.ogg"
const THUNDER_PATH="res://audio/weather/thunder.ogg"
var room: Control
var plates: Array[TextureRect]=[]
var rain: AudioStreamPlayer
var thunder: AudioStreamPlayer
var clock:=0.0
var next_flash:=4.0
var flash_age:=99.0
var thunder_delay:=-1.0
var thunder_events:=0
var rng:=RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	rain=AudioStreamPlayer.new();rain.bus="Ambience";rain.volume_db=-23.0;add_child(rain)
	thunder=AudioStreamPlayer.new();thunder.bus="Ambience";thunder.volume_db=-17.0;add_child(thunder)
	rain.stream=Sfx.recording(RAIN_PATH)
	if rain.stream!=null:rain.stream.loop=true
	thunder.stream=Sfx.recording(THUNDER_PATH)
	room.visibility_changed.connect(_visibility_changed)
	_visibility_changed()

func _visibility_changed() -> void:
	if room.is_visible_in_tree():return
	rain.stop();thunder.stop();thunder_delay=-1.0;flash_age=99.0
	_sync()

func _process(dt: float) -> void:
	if room.is_visible_in_tree():tick(dt)

func flash() -> void:
	flash_age=0.0;thunder_delay=rng.randf_range(0.85,1.65)
	next_flash=rng.randf_range(9.0,18.0)

func flash_power() -> float:
	var first:=maxf(0.0,1.0-flash_age/0.13)
	var second:=maxf(0.0,1.0-absf(flash_age-0.23)/0.09)*0.55
	return maxf(first,second)

func tick(dt: float) -> void:
	clock+=dt;next_flash-=dt;flash_age+=dt
	if next_flash<=0.0:flash()
	if thunder_delay>=0.0:
		thunder_delay-=dt
		if thunder_delay<0.0:
			thunder_events+=1
			thunder.pitch_scale=rng.randf_range(0.85,1.05)
			if DisplayServer.get_name()!="headless":thunder.play()
	if rain.stream!=null and not rain.playing and DisplayServer.get_name()!="headless":rain.play()
	_sync()

func _sync() -> void:
	for plate in plates:
		var material:=plate.material as ShaderMaterial
		material.set_shader_parameter("storm_clock",clock)
		material.set_shader_parameter("storm_flash",flash_power())
