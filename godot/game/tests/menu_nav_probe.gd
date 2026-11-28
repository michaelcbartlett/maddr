extends SceneTree
## Controller navigation probe (report, not pass/fail): opens each menu, walks the D-pad from the default focus
## and reports controls the D-pad cannot reach, disabled controls that take focus, and directions that go nowhere.
##   Godot --path . --script res://game/tests/menu_nav_probe.gd -- --character-studio
var scene
const DIRS:=["ui_up","ui_down","ui_left","ui_right"]

func _initialize() -> void:call_deferred("_run")

func press(action: String) -> void:
	var e:=InputEventAction.new();e.action=action;e.pressed=true;Input.parse_input_event(e)
	var r:=InputEventAction.new();r.action=action;r.pressed=false;Input.parse_input_event(r)

func label(c: Control) -> String:
	var t: String=c.get("text") if c.get("text")!=null else ""
	return "%s '%s'"%[c.get_class(),t.strip_edges().left(28)] if t!="" else str(c.get_path()).get_file()

func focusables(root_c: Control) -> Array:
	return root_c.find_children("*","Control",true,false).filter(func(c): return c.is_visible_in_tree() and c.focus_mode==Control.FOCUS_ALL)

func probe(name: String, screen: Control) -> void:
	await process_frame;await process_frame
	var start: Control=root.gui_get_focus_owner()
	print("\n== %s  (default focus: %s)"%[name,label(start) if start else "NONE"])
	if start==null:return
	var seen:={start:true};var queue:=[start];var edges:={}
	while not queue.is_empty():
		var c: Control=queue.pop_front();edges[c]={}
		for d in DIRS:
			c.grab_focus();await process_frame;press(d);await process_frame
			var to: Control=root.gui_get_focus_owner();edges[c][d]=to
			if to!=null and not seen.has(to):seen[to]=true;queue.append(to)
	var all:=focusables(screen)
	var unreachable:=all.filter(func(c):return not seen.has(c))
	var disabled:=seen.keys().filter(func(c):return c is BaseButton and c.disabled)
	var stuck:=seen.keys().filter(func(c):return DIRS.all(func(d):return edges[c][d]==c))
	print("  reachable %d of %d focusable"%[seen.size(),all.size()])
	for c in unreachable:print("  UNREACHABLE  ",label(c))
	for c in disabled:print("  DISABLED BUT FOCUSABLE  ",label(c))
	for c in stuck:print("  NO WAY OUT  ",label(c))
	for c in seen.keys():
		var dead:=DIRS.filter(func(d):return edges[c][d]==c)
		if dead.size()>0 and dead.size()<4:print("    %s: no move %s"%[label(c),",".join(dead.map(func(d):return d.substr(3)))])

func _run() -> void:
	root.size=Vector2i(1920,1080)
	var run=root.get_node("Run");run.save_slots=load("res://game/save_slots.gd").new(true);run.new_run()
	scene=load("res://game/main.tscn").instantiate();root.add_child(scene);current_scene=scene
	scene.set_process(false);scene.arena.set_process(false)
	scene._show("title");await probe("title",scene.title_s)
	scene._open_game_select();await process_frame;await process_frame;await process_frame
	await probe("game select",scene.game_select_s)
	# Shop with a realistic mid-run state: some scrap, two abilities, a few modules.
	run.wave=6;run.scrap=60;run.consumables_owned={"disguise":true,"grenade":true,"tesla_coil":true}
	for id in ["shock_buffer","overclocked_nerves","telescope"]:if run.ITEM.has(id):run.build.items.append(id)
	run.recompute();run.gen_offers();scene.shop_s.refresh();scene._show("shop")
	await probe("shop",scene.shop_s)
	# Buy the first affordable offer with A and see where focus lands.
	scene.shop_s.focus_default();await process_frame
	var owner: Control=root.gui_get_focus_owner();print("  pressing A on: ",label(owner))
	if owner is Button and not owner.disabled:
		owner.pressed.emit();await process_frame;await process_frame;await process_frame
		var after:=root.gui_get_focus_owner()
		print("  after buying with A, focus is on: ",label(after) if after else "NONE")
	scene._show("design");await probe("loadout design",scene.design_s)
	scene._show("difficulty");await probe("difficulty",scene.difficulty_s)
	scene._show("play");scene._show("paused");await probe("pause",scene.pause_s)
	scene._show("over");await probe("game over",scene.over_s)
	scene.free();quit()
