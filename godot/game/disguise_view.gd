extends Node2D
## Approved stills stand in until each single walk loop is generated and imported.
const OUTFITS=[preload("res://art/disguises/police.png"),preload("res://art/disguises/bowler.png"),preload("res://art/disguises/plant.png"),preload("res://art/disguises/crossing-guard.png")]
var sprite: Sprite2D
var selected:=-1
var foot_y:=0.0
func _ready() -> void:
	sprite=Sprite2D.new();sprite.centered=false;sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;add_child(sprite);visible=false
func sync(a) -> void:
	visible=a.P.disguise_t>0.0
	if not visible:return
	var variant: int=clampi(a.consumables.disguise_variant,0,OUTFITS.size()-1)
	if selected!=variant:
		selected=variant;sprite.texture=OUTFITS[variant]
		var used: Rect2i=sprite.texture.get_image().get_used_rect()
		var factor:=90.0/maxf(1.0,used.size.y)
		sprite.scale=Vector2.ONE*factor
		sprite.position=-Vector2(used.position.x+used.size.x*0.5,used.end.y)*factor
		foot_y=sprite.position.y
	position=Vector2(roundf(a.P.x),roundf(a.P.y));scale=Vector2.ONE*a.P.size_scale
	# Still-art preview: hold the pose at rest, lightly bob while walking. No fake attack poses.
	sprite.position.y=foot_y
	if a.P.moving:sprite.position.y-=absf(sin(a.P.walk*2.0))*1.5
	scale.x*= -1.0 if cos(a.P.aim)<0.0 else 1.0
