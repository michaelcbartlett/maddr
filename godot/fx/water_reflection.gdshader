shader_type canvas_item;
render_mode unshaded;
#include "res://levels/water_surface.gdshaderinc"
uniform float clock = 0.0;
uniform float ground_y = 0.0;
uniform float arrival_reveal_height = -1.0;
uniform bool polished = false;
uniform vec2 polish_size = vec2(3200.0,2200.0);
uniform float wet_sheen = 1.0;
varying vec2 world_position;
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy; }
void fragment() {
	if(polished&&(world_position.x<82.0||world_position.x>polish_size.x-82.0||world_position.y<150.0||world_position.y>polish_size.y-82.0)){discard;}
	float wet=polished?1.0:water_mask(world_position);
	if(wet<0.01) { discard; }
	vec2 uv=UV;
	if(!polished)uv.x+=sin(floor(world_position.y/2.0)*0.7+clock*3.0)*TEXTURE_PIXEL_SIZE.x*0.7;
	vec4 source=texture(TEXTURE,uv)*COLOR;
	float depth=max(0.0,world_position.y-ground_y);
	if(arrival_reveal_height>=0.0 && (arrival_reveal_height<=0.001 || depth>arrival_reveal_height*0.65)){ discard; }
	float fade=exp(-depth/90.0);
	float ripple=polished?1.0:0.7+0.3*water_noise(vec2(floor(world_position.y/2.0),clock*1.5));
	COLOR=vec4(source.rgb*(polished?vec3(0.80,0.78,0.69):vec3(0.57,0.68,0.82)),source.a*wet*fade*ripple*(polished?0.17:0.33*wet_sheen));
}
