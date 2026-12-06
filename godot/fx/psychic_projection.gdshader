shader_type canvas_item;
render_mode unshaded;

uniform float lifetime = 0.0;
uniform float phase = 0.0;
uniform float strength = 0.0;

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	vec2 uv = UV;
	float sweep = fract(lifetime * 0.9 + phase * 0.18);
	float band = exp(-43.0 * abs(uv.y - sweep));
	float row = floor(uv.y / pixel.y);
	float split = sin(row * 0.38 + lifetime * 8.0 + phase);
	uv.x += pixel.x * split * (0.30 + band * 1.65);
	vec4 figure = texture(TEXTURE, uv);
	float left_edge = texture(TEXTURE, uv - vec2(pixel.x * 1.4, 0.0)).a;
	float right_edge = texture(TEXTURE, uv + vec2(pixel.x * 1.4, 0.0)).a;
	float vertical_edge = max(texture(TEXTURE, uv - vec2(0.0, pixel.y)).a, texture(TEXTURE, uv + vec2(0.0, pixel.y)).a);
	float contour = max(0.0, max(max(left_edge, right_edge), vertical_edge) - figure.a);
	float scan = sin(row * 1.72 - lifetime * 4.0);
	float value = dot(figure.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 spectral = mix(vec3(0.25, 0.17, 0.45), vec3(0.79, 0.68, 1.0), value);
	spectral = mix(spectral, figure.rgb, 0.26);
	spectral += vec3(0.43, 0.34, 0.63) * band * 0.32;
	vec3 color = mix(spectral, vec3(0.80, 0.70, 1.0), contour);
	float body = figure.a * (0.72 + 0.08 * scan + 0.11 * band);
	COLOR = vec4(color, strength * max(body, contour * 0.77));
}
