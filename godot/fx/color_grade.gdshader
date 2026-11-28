shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec3 source=textureLod(screen_texture,SCREEN_UV,0.0).rgb;
	float luma=dot(source,vec3(0.2126,0.7152,0.0722));
	// Lift the middle values so dark uniforms stay readable away from lamps.
	vec3 lifted=source+source*(1.0-source)*0.12;
	float chroma=max(source.r,max(source.g,source.b))-min(source.r,min(source.g,source.b));
	float saturation=1.0+0.15*(1.0-smoothstep(0.15,0.65,chroma));
	vec3 color=mix(vec3(dot(lifted,vec3(0.2126,0.7152,0.0722))),lifted,saturation);
	// A quiet cool shadow / warm light split ties the street palette together.
	color+=vec3(-0.002,0.003,0.009)*(1.0-smoothstep(0.04,0.32,luma));
	color*=mix(vec3(1.0),vec3(1.025,1.008,0.99),smoothstep(0.35,0.85,luma));
	COLOR=vec4(clamp(color,vec3(0.0),vec3(1.0)),1.0);
}
