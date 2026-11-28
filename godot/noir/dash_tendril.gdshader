shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float fade = 1.0;
uniform vec4 tendril_color : source_color = vec4(1.0,.025,.01,1.0);
uniform vec4 core_color : source_color = vec4(1.0,.82,.65,1.0);
void fragment() {
	float across=abs(UV.y-.5)*2.0;
	float halo=pow(max(0.0,1.0-across),1.8);
	float core=1.0-smoothstep(.03,.22,across);
	float tips=smoothstep(0.0,.07,UV.x)*smoothstep(0.0,.07,1.0-UV.x);
	float pulse=.65+.35*sin(UV.x*35.0-TIME*22.0);
	ALBEDO=mix(tendril_color.rgb,core_color.rgb,core);
	ALPHA=halo*tips*fade*pulse;
}
