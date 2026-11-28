extends Control
## Input-blocking screen with an animated energy relay.
class Activity extends Control:
	var clock:=0.0
	func _draw() -> void:
		var center:=size*Vector2(0.5,0.5)
		for ring in 2:
			var radius:=44.0+ring*16.0
			for segment in 12:
				var angle:=segment*TAU/12.0+clock*(1.1 if ring==0 else -0.65)
				draw_arc(center,radius,angle,angle+0.28,6,Color(UiKit.NEON,0.25+0.6*float(segment)/12.0),3.0,true)
		var wave:=PackedVector2Array()
		for i in 31:
			var x: float=i-15
			wave.append(center+Vector2(x*2.4,sin(x*0.65-clock*8.0)*14.0*(1.0-absf(x)/17.0)))
		draw_polyline(wave,Color(UiKit.NEON,0.15),8.0,true)
		draw_polyline(wave,UiKit.NEON,2.0,true)
		for i in 3:
			var phase:=clock*3.5-i*0.8
			draw_circle(center+Vector2((i-1)*16,82),3.0+maxf(0.0,sin(phase))*1.5,Color(UiKit.NEON,0.3+0.7*maxf(0.0,sin(phase))))
var message: Label
var elapsed:=0.0
var activity: Activity
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var background:=ColorRect.new();background.color=UiKit.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
	var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center)
	var column:=VBoxContainer.new();column.custom_minimum_size=Vector2(480,0);column.add_theme_constant_override("separation",20);center.add_child(column)
	activity=Activity.new();activity.custom_minimum_size=Vector2(480,190);column.add_child(activity)
	column.add_child(UiKit.title("LOADING",40))
	message=UiKit.label("Preparing your arrival…",16,UiKit.TEXT,HORIZONTAL_ALIGNMENT_CENTER);column.add_child(message)
func _process(dt: float) -> void:
	if not is_visible_in_tree():return
	elapsed+=dt;activity.clock=elapsed;activity.queue_redraw()
