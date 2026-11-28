shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform sampler2D albedo_map : source_color, filter_linear;
uniform sampler2D lower_body_albedo : source_color, filter_linear;
uniform bool animated_lower_body = false;
uniform float fade = 1.0;
uniform float waist_lean = 0.0;
void vertex() {
	VERTEX.x+=waist_lean*max(VERTEX.y+.275,0.0);
}
void fragment() {
	vec4 source=animated_lower_body && UV.y>=.8 ? texture(lower_body_albedo,UV) : texture(albedo_map,UV);
	if (source.a<.3) { discard; }
	vec2 pixel=1.0/vec2(textureSize(albedo_map,0));
	float inner=min(min(texture(albedo_map,UV+vec2(pixel.x*2.0,0)).a,texture(albedo_map,UV-vec2(pixel.x*2.0,0)).a),min(texture(albedo_map,UV+vec2(0,pixel.y*2.0)).a,texture(albedo_map,UV-vec2(0,pixel.y*2.0)).a));
	float edge=1.0-inner;
	ALBEDO=mix(vec3(1.0,.025,.01),vec3(1.0,.8,.6),edge);
	ALPHA=source.a*fade*(.12+edge*.65);
}
