shader_type canvas_item;

// White only on the two lenses, registered to the same atlas as albedo/normals.
// Missing mask is black: never infer glossy materials from dark albedo pixels.
uniform sampler2D lens_mask : hint_default_black, repeat_disable, filter_linear;
uniform float body_specularity : hint_range(0.0, 1.0) = 0.015;
uniform float lens_specularity : hint_range(0.0, 8.0) = 3.0;
uniform float lens_shininess : hint_range(8.0, 256.0) = 80.0;
uniform sampler2D lens_normal_map : hint_normal, repeat_disable, filter_linear;
uniform bool curved_lenses = false;
// Projected facing of the head, in screen coordinates. Reverse X for a mirrored pose.
uniform vec2 lens_facing = vec2(1.0, 0.15);
uniform bool lens_head_occlusion = true;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.0;
uniform float ink_threshold : hint_range(0.05, 0.95) = 0.4;

void fragment() {
	NORMAL_MAP = texture(NORMAL_TEXTURE, UV).rgb;
	if (curved_lenses) {
		NORMAL_MAP = mix(NORMAL_MAP, texture(lens_normal_map, UV).rgb, texture(lens_mask, UV).r);
	}
}

void light() {
	vec3 normal = normalize(NORMAL);
	vec3 direction = normalize(LIGHT_DIRECTION);
	float diffuse = max(dot(normal, direction), 0.0);
	diffuse = mix(diffuse, smoothstep(ink_threshold - 0.055, ink_threshold + 0.055, diffuse), ink_strength);
	vec3 halfway = normalize(direction + vec3(0.0, 0.0, 1.0));
	float lens = texture(lens_mask, UV).r;
	float exponent = mix(12.0, lens_shininess, lens);
	float gloss = pow(max(dot(normal, halfway), 0.0), exponent);
	float specularity = mix(body_specularity, lens_specularity, lens);
	if (lens_head_occlusion) {
		vec2 to_light = LIGHT_POSITION.xy - LIGHT_VERTEX.xy;
		if (LIGHT_IS_DIRECTIONAL) {
			to_light = vec2(direction.x, -direction.y);
		}
		float incidence = dot(to_light / max(length(to_light), 0.001), normalize(lens_facing));
		// The head blocks rear illumination. Grazing side lights get only a small
		// edge response; front lights retain the full curved-glass highlight.
		float visibility = smoothstep(-0.05, 0.35, incidence);
		if (length(to_light) < 0.5) { visibility = 1.0; }
		specularity = mix(body_specularity, lens_specularity * visibility, lens);
	}
	vec3 reflection = vec3(gloss * specularity) * step(0.001, diffuse);
	LIGHT = vec4((COLOR.rgb * diffuse + reflection) * LIGHT_COLOR.rgb * LIGHT_ENERGY,
		LIGHT_COLOR.a * COLOR.a);
}
