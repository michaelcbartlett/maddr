shader_type canvas_item;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.75;
uniform float ink_threshold : hint_range(0.05, 0.95) = 0.4;

void fragment() {
	NORMAL_MAP = texture(NORMAL_TEXTURE, UV).rgb;
}

void light() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT_DIRECTION);
	float diffuse = max(dot(n, l), 0.0);
	float graphic = smoothstep(ink_threshold - 0.06, ink_threshold + 0.06, diffuse);
	diffuse = mix(diffuse, graphic, ink_strength);
	// Sparse wet patches on the floor; quiet dry architecture above.
	vec2 a = (UV - vec2(0.46, 0.77)) / vec2(0.23, 0.045);
	vec2 b = (UV - vec2(0.72, 0.62)) / vec2(0.16, 0.035);
	float wet = max(1.0-smoothstep(0.65, 1.0, dot(a,a)), 1.0-smoothstep(0.65, 1.0, dot(b,b)));
	vec3 half_vector = normalize(l + vec3(0.0, 0.0, 1.0));
	float sheen = pow(max(dot(n, half_vector), 0.0), 35.0) * wet * 0.6;
	LIGHT = vec4((COLOR.rgb * diffuse + vec3(sheen)) * LIGHT_COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
}
