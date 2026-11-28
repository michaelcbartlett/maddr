extends Control
## Read-only art isolation: never changes the active roster, sheets, or gameplay hit shapes.
const Sheets=preload("res://enemies/enemy_sheets.gd")
const REVIEW="res://art/topdown_style_review.json"
var review: Dictionary
var group:="isolated"
var page:=0
var clock:=0.0
var walking:=false
var doctor: VillainView
var sheet_cache: Dictionary={}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	review=JSON.parse_string(FileAccess.get_file_as_string(REVIEW))
	Run.new_run()
	doctor=VillainView.new();add_child(doctor);doctor.position=Vector2(94,280)
	doctor.set_items();doctor.prepare_for_play()
	get_viewport().size_changed.connect(_fit);_fit()
	show_group("isolated")

func _fit() -> void:
	scale=Vector2.ONE*minf(get_viewport_rect().size.x/960.0,get_viewport_rect().size.y/540.0)
	size=Vector2(960,540)

func show_group(key: String) -> void:
	group=key;page=0
	for kind in review[group].characters:
		if not sheet_cache.has(kind):sheet_cache[kind]=EnemyArt.sheet(kind)
	queue_redraw()

func _process(dt: float) -> void:
	clock+=dt
	doctor.set_state({"time":clock,"moving":walking,"walk_phase":clock*7.0,"aim":0.0})
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	match event.keycode:
		KEY_1:show_group("reference")
		KEY_2:show_group("isolated")
		KEY_3:show_group("legacy")
		KEY_SPACE:walking=not walking
		KEY_RIGHT,KEY_LEFT:page=1-page if review[group].characters.size()>10 else 0
		KEY_ESCAPE:get_tree().quit()

func _text(at: Vector2,value: String,color:=Color("#c9dbe9"),font_size:=12) -> void:
	draw_string(UiKit.mono(),at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	if review.is_empty():return
	draw_rect(Rect2(0,0,960,540),Color("#152333"))
	_text(Vector2(24,31),"TOP DOWN / "+review[group].title,Color("#91e3d0"),19)
	_text(Vector2(24,54),review[group].subtitle)
	draw_rect(Rect2(20,80,148,405),Color("#1c3042"))
	draw_line(Vector2(30,280),Vector2(158,280),Color("#536879"))
	_text(Vector2(40,316),"THE DOCTOR",Color("#f1c46b"),15)
	_text(Vector2(39,338),"Style anchor")
	_text(Vector2(32,362),"Actual game size",Color("#93aabc"),11)
	var characters: Dictionary=review[group].characters
	var keys:=characters.keys()
	for i in mini(10,keys.size()-page*10):
		var kind: String=keys[i+page*10]
		var sheet: Dictionary=sheet_cache[kind]
		var state: String="walk" if walking else "idle"
		var frames: Array=sheet.frames.get(state,sheet.frames.idle)
		var index:=int(clock*Sheets.EditedArt.fps(kind,state,8.0))%frames.size()
		var frame: Rect2=frames[index]
		var origin:=Sheets.frame_origin(sheet,state)
		var at:=Vector2(185+(i%5)*151,82+(i/5)*200)
		draw_rect(Rect2(at,Vector2(142,192)),Color("#203447"))
		var foot:=at+Vector2(71,123)
		draw_line(at+Vector2(8,123),at+Vector2(134,123),Color("#536879"))
		draw_texture_rect_region(sheet.tex,Rect2(foot-origin,frame.size),frame)
		_text(at+Vector2(7,146),kind,Color("#f1c46b"),12)
		var words: PackedStringArray=String(characters[kind]).split(" ")
		var line:="";var y:=163.0
		for word in words:
			if (line+word).length()>21:_text(at+Vector2(7,y),line,Color("#adc4d4"),10);y+=12;line=""
			line+=word+" "
		_text(at+Vector2(7,y),line,Color("#adc4d4"),10)
	_text(Vector2(24,512),"1 Reference   2 Isolated   3 Legacy   Space Idle / Walk   Arrows Page   Esc Close",Color("#91e3d0"),12)
	_text(Vector2(24,532),"Review only: original assets and enemy roles are preserved.  Page %d"%(page+1),Color("#93aabc"),11)
