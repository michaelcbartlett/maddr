shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 source = textureLod(screen_texture, SCREEN_UV, 0.0);
	float hi = max(source.r, max(source.g, source.b));
	float lo = min(source.r, min(source.g, source.b));
	float saturation = (hi - lo) / max(hi, 0.001);
	float value = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	// Broad ink values, with a dark floor so the road remains quiet.
	float tone = mix(0.025, 0.15, smoothstep(0.07, 0.20, value));
	tone = mix(tone, 0.42, smoothstep(0.27, 0.43, value));
	tone = mix(tone, 0.94, smoothstep(0.59, 0.80, value));
	vec3 ink = vec3(tone);
	// Bright red shots and distinct elemental/status colors retain their meaning.
	float signal = smoothstep(0.45, 0.75, saturation) * smoothstep(0.30, 0.65, hi);
	vec3 graded = mix(ink, source.rgb, signal);
	COLOR = vec4(mix(source.rgb, graded, strength), 1.0);
}
