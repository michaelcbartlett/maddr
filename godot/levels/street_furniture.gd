extends RefCounted
## Native city scenery sprites. Optional MoGe maps share the albedo silhouette.
const DIR := "res://art/street/furniture/"
const SPECS := {
	"dumpster":{"width":96,"footprint":Vector2(88,36),"hp":140.0,"material":"metal","flammable":false},
	"bus_shelter":{"width":164,"footprint":Vector2(148,30),"hp":180.0,"material":"glass","flammable":false},
	"bench":{"width":98,"footprint":Vector2(86,24),"hp":80.0,"material":"wood","flammable":true},
	"payphone":{"width":46,"footprint":Vector2(30,18),"hp":100.0,"material":"metal","flammable":false},
	"newspaper":{"width":46,"footprint":Vector2(34,22),"hp":70.0,"material":"metal","flammable":true},
	"planter":{"width":112,"footprint":Vector2(100,36),"hp":220.0,"material":"stone","flammable":false},
}
static var _textures := {}
static func _image(path: String) -> Image:
	if ResourceLoader.exists(path):return (load(path) as Texture2D).get_image()
	return Image.load_from_file(ProjectSettings.globalize_path(path))
static func texture(id: String) -> Texture2D:
	var normal_path := DIR+id+"_n.png"
	var stamp := maxi(1,FileAccess.get_modified_time(normal_path)) if FileAccess.file_exists(normal_path) or ResourceLoader.exists(normal_path) else 0
	var key := id+str(stamp)+str(FileAccess.get_modified_time(DIR+id+".png"))
	if not _textures.has(key):
		var image := _image(DIR+id+".png")
		var canvas := CanvasTexture.new();canvas.diffuse_texture=ImageTexture.create_from_image(image)
		if stamp>0:
			var normal := _image(normal_path)
			if normal.get_size()==image.get_size():canvas.normal_texture=ImageTexture.create_from_image(normal)
		_textures[key]=canvas
	return _textures[key]

static func record(id: String, feet: Vector2, along_street := false) -> Dictionary:
	var spec: Dictionary=SPECS[id];var footprint: Vector2=spec.footprint
	if id=="planter" and along_street:footprint=Vector2(36,100)
	return {"kind":"city_"+id,"city_asset":id+"_side" if id=="planter" and along_street else id,"curb_axis":"vertical" if along_street else "horizontal","rect":Rect2(feet-Vector2(footprint.x/2,footprint.y),footprint),"color":Color.WHITE,
		"h":float(spec.width)*0.6,"hp":spec.hp,"max_hp":spec.hp,"material":spec.material,"flammable":spec.flammable,
		"broken":false,"marks":[],"burn_t":0.0,"burn_dps":0.0,"fuse":-1.0,"char":0.0,"flash":0.0,"wreck_t":0.0}
