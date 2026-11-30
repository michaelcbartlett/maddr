extends Control
signal replay
signal title_requested
signal wishlist
var wishlist_button: Button
var replay_button: Button
var stats: Array[Label]=[]
var headline: Label
var steam_note: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(preload("res://ui/menu_backdrop.gd").new())
	var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center)
	var panel:=PanelContainer.new();panel.custom_minimum_size.x=740;panel.add_theme_stylebox_override("panel",UiKit.box(Color("#101d20"),UiKit.LINE,1,28));center.add_child(panel)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",16);panel.add_child(column)
	headline=UiKit.title("DEMO COMPLETE",46,UiKit.TEXT);column.add_child(headline)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12);column.add_child(row)
	for caption in ["WAVES CLEARED","ENEMIES DEFEATED","SCRAP COLLECTED"]:
		var card:=PanelContainer.new();card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.add_theme_stylebox_override("panel",UiKit.box(UiKit.BG,UiKit.LINE,1,12));row.add_child(card)
		var box:=VBoxContainer.new();card.add_child(box)
		var value:=UiKit.title("0",34);box.add_child(value);stats.append(value)
		box.add_child(UiKit.label(caption,10,UiKit.DIM,HORIZONTAL_ALIGNMENT_CENTER))
	wishlist_button=UiKit.button("Wishlist on Steam",func():wishlist.emit());wishlist_button.custom_minimum_size.y=46;column.add_child(wishlist_button)
	steam_note=UiKit.label("",12,UiKit.DIM,HORIZONTAL_ALIGNMENT_CENTER);column.add_child(steam_note)
	var actions:=HBoxContainer.new();actions.add_theme_constant_override("separation",12);column.add_child(actions)
	replay_button=UiKit.button("Back to the Lab",func():replay.emit(),true);replay_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(replay_button)
	var title_button:=UiKit.button("Title Screen",func():title_requested.emit(),true);title_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.add_child(title_button)

func refresh(last_wave: int, steam_ready: bool) -> void:
	for i in 3:stats[i].text=str([last_wave,Run.kills,Run.total_scrap][i])
	wishlist_button.disabled=not steam_ready
	wishlist_button.focus_mode=Control.FOCUS_ALL if steam_ready else Control.FOCUS_NONE
	wishlist_button.tooltip_text="Open the game's Steam store page." if steam_ready else "The Steam page is coming soon."
	steam_note.text="" if steam_ready else "Steam page coming soon"
	steam_note.visible=not steam_ready

func focus_default() -> void:
	(replay_button if wishlist_button.disabled else wishlist_button).grab_focus()
