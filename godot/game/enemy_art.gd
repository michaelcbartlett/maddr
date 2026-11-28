extends RefCounted
class_name EnemyArt
## Enemy / civilian / hero sprite sheets. The art is painted procedurally in res://enemies/enemy_painter.gd
## (1 px per world px, height-mapped, normal-mapped, multi-frame states) and baked/cached by
## res://enemies/enemy_sheets.gd. Drawing lives in res://enemies/enemy_view.gd. See res://enemies/README.md.
const Sheets = preload("res://enemies/enemy_sheets.gd")
const Painter = preload("res://enemies/enemy_painter.gd")

## Civilian kinds; Enemy.setup() picks one of these keys (sprite key "civ_<kind>").
const CIVPALS := {"suit": {}, "tourist": {}, "granny": {}, "jogger": {}}

## sprite key -> sheet (see EnemySheets.build for the layout)
static var SPR: Dictionary = {}

## Loads (or bakes and caches) every sheet up front so no sprite is generated mid-combat.
static func build() -> void:
	prepare(Painter.KINDS)

## Sheets already baked to the user cache decode in parallel (each is independent PNG decoding and
## per-pixel work); anything that must be painted from scratch still builds serially, since painting
## shares the edited-clip cache.
static func prepare(kinds: Array) -> void:
	var dir: String = Sheets.cache_dir()
	var cached: Array = []
	var fresh: Array = []
	for kind in kinds:
		var key := _resolve(kind)
		if SPR.has(key) or cached.has(key) or fresh.has(key): continue
		(cached if FileAccess.file_exists(dir + "/" + key + ".json") else fresh).append(key)
	if cached.size() > 1:
		var results: Array = []; results.resize(cached.size())
		var group := WorkerThreadPool.add_group_task(func(i: int): results[i] = Sheets.cached(cached[i]), cached.size())
		WorkerThreadPool.wait_for_group_task_completion(group)
		for i in cached.size(): SPR[cached[i]] = results[i]
	else: fresh.append_array(cached)
	for key in fresh: sheet(key)

static func _resolve(kind: String) -> String:
	if kind == "": kind = "drone"
	# Enemy definitions can arrive before their optional sheet. Keep combat rendering valid
	# until that kind is registered by the painter, without caching a failed sheet.
	if not Painter.KINDS.has(kind):
		kind = {"undercover":"det", "swat_shield":"riot", "guard":"swat", "robodog":"dog"}.get(kind, "cop")
	return kind

static func sheet(kind: String) -> Dictionary:
	kind = _resolve(kind)
	if not SPR.has(kind): SPR[kind] = Sheets.cached(kind)
	return SPR[kind]
