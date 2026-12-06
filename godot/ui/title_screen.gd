extends Control

signal continued
signal select_game
signal settings
signal wishlist
signal quit_requested

const INK := Color("#0e161b")
const ACCENT := Color("#c4f96a")

var continue_button: Button
var new_game_button: Button
var settings_button: Button
var wishlist_button: Button
var message: Label
var edition: Label
var steam_note: Label
var quit_button: Button

## Uses the live loadout preview, composited directly onto the panorama.
class TitleDoctor extends VillainPreview:
	func _draw() -> void:
		if holder == null: return
		var feet := get_global_transform().affine_inverse() * view.feet_global()
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
		for ring in 6:
			draw_circle(Vector2.ZERO, holder.scale.x * (13.0 + float(ring) * 1.9), Color(0.006, 0.01, 0.02, 0.14), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)

	func _process(dt: float) -> void:
		if not is_visible_in_tree() or view == null: return
		t += dt
		view.set_state({"aim": aim_base + sin(t * 0.85) * 0.035})
		_place()
		queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := preload("res://ui/menu_backdrop.gd").new()
	backdrop.showcase = true
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var stage := Control.new()
	stage.custom_minimum_size = UiKit.DESIGN
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(stage)

	var doctor := TitleDoctor.new(6.0, Vector2(492, 420))
	doctor.position = Vector2(389, 48)
	doctor.size = doctor.custom_minimum_size
	doctor.aim_base = -0.17
	doctor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(doctor)

	var left := VBoxContainer.new()
	left.position = Vector2(64, 68)
	left.size.x = 401
	left.add_theme_constant_override("separation", 0)
	stage.add_child(left)

	edition = UiKit.label("", 12, ACCENT)
	edition.custom_minimum_size.y = 16
	left.add_child(edition)
	_space(left, 10)
	left.add_child(_wordmark("THE DIABOLICAL", 58, Color("#f2f4eb")))
	left.add_child(_wordmark("DOCTOR", 112, ACCENT))
	_space(left, 14)

	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = 342
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.add_theme_constant_override("separation", 9)
	left.add_child(menu)
	continue_button = UiKit.button("Continue", func(): continued.emit())
	_style_action(continue_button, 43)
	menu.add_child(continue_button)
	new_game_button = UiKit.button("Select Game", func(): select_game.emit())
	_style_action(new_game_button, 43)
	menu.add_child(new_game_button)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 9)
	menu.add_child(actions)
	settings_button = UiKit.button("Settings", func(): settings.emit())
	_style_action(settings_button, 35, true)
	actions.add_child(settings_button)
	quit_button = UiKit.button("Quit", func(): quit_requested.emit())
	_style_action(quit_button, 35, true)
	actions.add_child(quit_button)
	continue_button.focus_neighbor_bottom = continue_button.get_path_to(new_game_button)
	new_game_button.focus_neighbor_bottom = new_game_button.get_path_to(settings_button)
	settings_button.focus_neighbor_top = settings_button.get_path_to(new_game_button)
	settings_button.focus_neighbor_right = settings_button.get_path_to(quit_button)
	quit_button.focus_neighbor_top = quit_button.get_path_to(new_game_button)
	quit_button.focus_neighbor_left = quit_button.get_path_to(settings_button)
	message = UiKit.label("", 11, UiKit.BAD)
	message.max_lines_visible = 2
	menu.add_child(message)

	var studio := UiKit.label("Carakal Games", 11, Color("#bcc9cb"))
	studio.autowrap_mode = TextServer.AUTOWRAP_OFF
	studio.position = Vector2(64, 495)
	stage.add_child(studio)
	wishlist_button = UiKit.button("Wishlist on Steam", func(): wishlist.emit())
	_style_action(wishlist_button, 35, true)
	wishlist_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	wishlist_button.position = Vector2(712, 479)
	wishlist_button.size.x = 184
	stage.add_child(wishlist_button)
	wishlist_button.focus_neighbor_left = wishlist_button.get_path_to(quit_button)
	steam_note = UiKit.label("", 11, Color("#bcc9cb"), HORIZONTAL_ALIGNMENT_RIGHT)
	steam_note.position = Vector2(656, 495)
	steam_note.size.x = 240
	stage.add_child(steam_note)
	set_meta("focus", new_game_button)

func _wordmark(copy: String, point_size: int, color: Color) -> Label:
	var mark := UiKit.title(copy, point_size, color)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	mark.add_theme_constant_override("outline_size", 2)
	mark.add_theme_color_override("font_outline_color", Color("#070b0f"))
	return mark

func _space(parent: VBoxContainer, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)

func _style_action(button: Button, height: float, secondary := false) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13 if secondary else 15)
	var normal := UiKit.box(Color(INK, 0.88), Color("#456060"), 1, 8)
	var hover := UiKit.box(Color("#9fcda7"), Color("#c8e8c4"), 1, 8)
	var selected := UiKit.box(ACCENT, Color("#eaffc8"), 1, 8)
	var disabled := UiKit.box(Color(INK, 0.62), Color("#34434a"), 1, 8)
	for style in [normal, hover, selected, disabled]:
		style.content_margin_left = 13.0
		style.content_margin_right = 13.0
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", selected)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", UiKit.TEXT)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_color_override("font_hover_pressed_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#879898"))

func refresh_edition(demo: bool, last_wave: int, steam_ready: bool) -> void:
	edition.text = "%d-WAVE DEMO" % last_wave if demo else ""
	wishlist_button.disabled = not steam_ready
	wishlist_button.visible = steam_ready
	wishlist_button.focus_mode = Control.FOCUS_ALL if steam_ready else Control.FOCUS_NONE
	wishlist_button.tooltip_text = "Open the game's Steam store page."
	quit_button.focus_neighbor_right = quit_button.get_path_to(wishlist_button) if steam_ready else NodePath()
	steam_note.text = "Steam page coming soon"
	steam_note.visible = not steam_ready
