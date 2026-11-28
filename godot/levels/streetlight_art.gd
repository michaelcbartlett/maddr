extends RefCounted
## Shared anchors for the replacement sprite, its MoGe normal map and solid foot.
const ALBEDO=preload("res://art/street/streetlight.png")
const NORMAL=preload("res://art/street/streetlight_n.png")
const LOCAL_SCALE:=84.0/144.0
const BASE_ANCHOR:=Vector2(23.654485,152.0)
const BULB_ANCHOR:=Vector2(55.847176,41.742247)
const BULB_OFFSET:=(BULB_ANCHOR-BASE_ANCHOR)*LOCAL_SCALE
const BULB_REGION:=Rect2(47,35,19,13)
const HOOD_HALF_WIDTH:=BULB_REGION.size.x*LOCAL_SCALE*0.5
const FOOTPRINT:=Rect2(-7.2,-6,14.4,6)
static var _texture: CanvasTexture

static func texture() -> CanvasTexture:
	if _texture==null:
		_texture=CanvasTexture.new();_texture.diffuse_texture=ALBEDO;_texture.normal_texture=NORMAL
	return _texture
