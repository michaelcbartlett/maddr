shader_type canvas_item;

uniform float coverage : hint_range(0.0, 1.0);
uniform bool sleeve = false;
uniform float collar = 0.36;
uniform sampler2D coat_mask : filter_nearest, repeat_disable;
uniform int coat_mask_frame = -1;

float fleck(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 pigment = texture(TEXTURE, UV).rgb;
	float light = dot(pigment, vec3(0.2126, 0.7152, 0.0722));
	bool cloth = light > 0.21 && abs(pigment.r - pigment.g) < 0.13
		&& pigment.b >= pigment.g - 0.04 && pigment.b - pigment.g < 0.2;
	bool stainable = cloth && (sleeve || (UV.y >= collar && UV.y < 0.83));
	if (coat_mask_frame >= 0) {
		// The mask uses the reaction sheet's 128px cells, eight to a row.
		ivec2 tile = ivec2(coat_mask_frame % 8, coat_mask_frame / 8);
		ivec2 pixel = clamp(ivec2(UV * 128.0), ivec2(0), ivec2(127));
		stainable = texelFetch(coat_mask, tile * 128 + pixel, 0).r > 0.5;
	}
	if (stainable) {
		vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
		float pattern = fleck(floor(cell / vec2(6.0, 9.0))) * 0.82
			+ fleck(floor(cell / 2.0)) * 0.18;
		float stain = smoothstep(pattern - 0.10, pattern + 0.06, coverage * 1.12);
		vec3 blood = mix(vec3(0.22, 0.014, 0.022), vec3(0.72, 0.065, 0.085), light);
		COLOR.rgb *= mix(vec3(1.0), blood / max(pigment, vec3(0.04)), stain * 0.94);
	}
}
