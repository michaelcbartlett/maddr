shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 effect_color : source_color = vec4(1.0,.08,.01,1.0);
uniform bool flame = true;
varying float age;
varying float seed;
void vertex() {
	age=INSTANCE_CUSTOM.y;seed=INSTANCE_CUSTOM.z;
	mat4 billboard=mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2]*length(MODEL_MATRIX[2].xyz),MODEL_MATRIX[3]);
	MODELVIEW_MATRIX=VIEW_MATRIX*billboard;
}
void fragment() {
	float wobble=sin(UV.y*15.0+TIME*9.0+seed*19.0)*.08;
	vec2 p=vec2((UV.x-.5+wobble)*2.0,(UV.y-.5)*2.0);
	float shape=flame ? length(vec2(p.x/(.25+UV.y*.7),p.y)) : length(p);
	float alpha=(1.0-smoothstep(.25,1.0,shape))*(1.0-age)*smoothstep(0.0,.1,age);
	if(alpha<.01){discard;}
	float core=(1.0-smoothstep(.0,.5,shape))*(flame ? .8 : .15);
	ALBEDO=mix(effect_color.rgb,vec3(1.0,.8,.35),core);
	ALPHA=alpha*.7;
}
