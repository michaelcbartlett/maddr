extends RefCounted
const DIR="res://art/bank/"
static var textures: Dictionary={}
static func texture(id: String) -> Texture2D:
	if not textures.has(id):
		var canvas:=CanvasTexture.new()
		canvas.diffuse_texture=load(DIR+id+".png")
		canvas.normal_texture=load(DIR+id+"_n.png")
		textures[id]=canvas
	return textures[id]
