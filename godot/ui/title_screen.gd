extends Control
signal continued
signal select_game
signal settings
signal wishlist
signal quit_requested
var continue_button: Button
var new_game_button: Button
var settings_button: Button
var wishlist_button: Button
var message: Label
var edition: Label
var steam_note: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(preload("res://ui/menu_backdrop.gd").new())
	var margin := MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",52); margin.add_theme_constant_override("margin_right",52)
	margin.add_theme_constant_override("margin_top",40); margin.add_theme_constant_override("margin_bottom",38); add_child(margin)
	var layout := VBoxContainer.new(); layout.add_theme_constant_override("separation",12); margin.add_child(layout)
	var top := HBoxContainer.new(); layout.add_child(top)
	var studio := UiKit.label("Carakal Games",11,UiKit.DIM); studio.autowrap_mode=TextServer.AUTOWRAP_OFF;studio.size_flags_horizontal=Control.SIZE_EXPAND_FILL; top.add_child(studio)
	edition=UiKit.label("",11,UiKit.NEON);edition.autowrap_mode=TextServer.AUTOWRAP_OFF;top.add_child(edition)
	var row := HBoxContainer.new();row.size_flags_vertical=Control.SIZE_EXPAND_FILL;row.add_theme_constant_override("separation",44);layout.add_child(row)
	var left := VBoxContainer.new();left.custom_minimum_size.x=430;left.size_flags_vertical=Control.SIZE_SHRINK_CENTER;left.add_theme_constant_override("separation",10);row.add_child(left)
	var title:=UiKit.title("THE DIABOLICAL\nDOCTOR",66,UiKit.TEXT);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;title.autowrap_mode=TextServer.AUTOWRAP_OFF;left.add_child(title)
	var gap:=Control.new();gap.custom_minimum_size.y=5;left.add_child(gap)
	continue_button=UiKit.button("Continue",func():continued.emit());continue_button.custom_minimum_size.y=42;left.add_child(continue_button)
	new_game_button=UiKit.button("Select Game",func():select_game.emit(),true);new_game_button.custom_minimum_size.y=40;left.add_child(new_game_button)
	var actions:=HBoxContainer.new();actions.add_theme_constant_override("separation",10);left.add_child(actions)
	settings_button=UiKit.button("Settings",func():settings.emit(),true);settings_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(settings_button)
	var exit_button:=UiKit.button("Quit",func():quit_requested.emit(),true);exit_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(exit_button)
	message=UiKit.label("",11,UiKit.BAD);message.max_lines_visible=2;left.add_child(message)
	var right:=VBoxContainer.new();right.size_flags_horizontal=Control.SIZE_EXPAND_FILL;right.size_flags_vertical=Control.SIZE_SHRINK_CENTER;right.add_theme_constant_override("separation",10);row.add_child(right)
	right.add_child(UiKit.label("The Doctor",11,UiKit.DIM,HORIZONTAL_ALIGNMENT_CENTER))
	var specimen:=VillainPreview.new(4.0,Vector2(330,254));specimen.aim_base=-.22;right.add_child(specimen)
	wishlist_button=UiKit.button("Wishlist on Steam",func():wishlist.emit(),true);wishlist_button.custom_minimum_size.y=38;right.add_child(wishlist_button)
	steam_note=UiKit.label("",10,UiKit.DIM,HORIZONTAL_ALIGNMENT_CENTER);right.add_child(steam_note)
	set_meta("focus",new_game_button)

func refresh_edition(demo: bool, last_wave: int, steam_ready: bool) -> void:
	edition.text="%d-WAVE DEMO"%last_wave if demo else ""
	wishlist_button.disabled=not steam_ready
	wishlist_button.focus_mode=Control.FOCUS_ALL if steam_ready else Control.FOCUS_NONE
	wishlist_button.tooltip_text="Open the game's Steam store page." if steam_ready else "The Steam page is coming soon."
	steam_note.text="" if steam_ready else "Steam page coming soon"
