shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D source_texture : source_color;
uniform vec4 diagram_color : source_color = vec4(0.16,0.61,0.85,1.0);
void fragment() {
	vec3 source=texture(source_texture,UV).rgb;
	bool proxy=source.g>source.r*1.4 && source.g>source.b*1.3 && source.g>.03;
	ALBEDO=proxy?vec3(0.0,1.0,0.0):diagram_color.rgb;
}
