extends Control
signal next_wave
var scene:Node3D
var balance:Label
var cards:GridContainer
var next_button:Button
var purchase_buttons:Dictionary={}
const WHITE:=Color("eeeadd")
const GOLD:=Color("ffd76a")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop:=ColorRect.new();backdrop.color=Color(0,0,0,.88);backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(backdrop)
	var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,24)
	add_child(margin)
	var box:=VBoxContainer.new();box.add_theme_constant_override("separation",12);margin.add_child(box)
	var title:=Label.new();title.text="EVIL SUPPLY DEPOT";title.add_theme_font_override("font",load("res://fonts/bangers/Bangers-Regular.ttf"));title.add_theme_font_size_override("font_size",38);box.add_child(title)
	balance=Label.new();balance.add_theme_color_override("font_color",GOLD);box.add_child(balance)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(scroll)
	cards=GridContainer.new();cards.columns=2;cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation",12);cards.add_theme_constant_override("v_separation",12);scroll.add_child(cards)
	var hint:=Label.new();hint.text="Parts stay fitted for this run. Unspent scrap carries forward.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(hint)
	next_button=Button.new();next_button.custom_minimum_size.y=48;next_button.pressed.connect(func():next_wave.emit());box.add_child(next_button)
	refresh();next_button.grab_focus()

func refresh(focus_id:="") -> void:
	for child in cards.get_children():cards.remove_child(child);child.queue_free()
	purchase_buttons.clear()
	balance.text="WAVE %d COMPLETE    /    SCRAP %d    /    HP %d / 30"%[scene.wave,scene.scrap,scene.player_health]
	for module in scene.catalog.modules:
		var level:int=scene.module_levels.get(module.id,0)
		var text:String="%s  [%d / %d]\n%s\n%s"%[module.name,level,module.max_level,module.description,"MAX LEVEL" if level>=int(module.max_level) else "BUY  /  %d SCRAP"%scene.module_price(module.id)]
		_card(module.id,text,level>=int(module.max_level) or scene.scrap<scene.module_price(module.id),func():_buy(module.id))
	var repair:Dictionary=scene.catalog.repair
	_card("repair","%s\n%s\nBUY  /  %d SCRAP"%[repair.name,repair.description,int(repair.price)],scene.player_health>=30 or scene.scrap<int(repair.price),func():_buy("repair"))
	next_button.text="NEXT WAVE  /  %d"%(scene.wave+1)
	if purchase_buttons.has(focus_id) and not purchase_buttons[focus_id].disabled:purchase_buttons[focus_id].grab_focus()
	elif not focus_id.is_empty():next_button.grab_focus()

func _card(id:String,text:String,disabled:bool,callback:Callable) -> void:
	var button:=Button.new();button.text=text;button.custom_minimum_size=Vector2(0,104)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size",17);button.add_theme_color_override("font_color",WHITE)
	button.disabled=disabled;button.pressed.connect(callback);cards.add_child(button);purchase_buttons[id]=button

func _buy(id:String) -> void:
	if scene.buy_module(id):refresh(id)
