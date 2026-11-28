shader_type canvas_item;
render_mode unshaded;
uniform float ground_y=400.0;
uniform float clock=0.0;
varying vec2 world_position;
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;}
void fragment(){
	float depth=world_position.y-ground_y;
	vec2 uv=UV;uv.x+=sin(world_position.y*0.23+clock*1.7)*0.0025;
	vec4 reflected=texture(TEXTURE,uv);
	float tile=0.55+0.45*sin(world_position.y*0.61+sin(world_position.x*0.17));
	float fade=exp(-max(0.0,depth)*0.045)*smoothstep(-1.0,2.0,depth);
	reflected.rgb=mix(reflected.rgb,vec3(0.18,0.45,0.53),0.32);
	COLOR=vec4(reflected.rgb,reflected.a*COLOR.a*fade*tile*0.34);
}
