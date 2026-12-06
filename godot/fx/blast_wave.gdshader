shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 blast_color : source_color = vec4(1.0, 0.35, 0.12, 1.0);
uniform float age = 0.0;
uniform float seed_offset = 0.0;
uniform int profile = 0;

float hash(float id) {
	return fract(sin(id * 127.1) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 t = fract(point);
	t = t * t * (3.0 - 2.0 * t);
	float id = dot(cell, vec2(1.0, 113.0));
	return mix(mix(hash(id), hash(id + 1.0), t.x), mix(hash(id + 113.0), hash(id + 114.0), t.x), t.y);
}

void fragment() {
	vec2 point = (UV * 2.0 - 1.0) * 1.27;
	float radius = length(point);
	float angle = atan(point.y, point.x + 0.00001);
	float spread = pow(age, 0.64);
	float front = 0.20 + 0.88 * spread;
	float wobble = sin(angle * 5.0 + seed_offset) * 0.04 + sin(angle * 11.0 - age * 7.0) * 0.021;
	if (profile == 1) {
		front = 0.14 + 1.02 * spread;
		wobble *= 1.42;
	} else if (profile == 2) {
		wobble *= 1.8;
	} else if (profile == 3) {
		front = 0.27 + 0.84 * spread;
		wobble *= 1.65;
	} else if (profile == 4) {
		wobble *= 0.52;
	}
	float rim = radius - front - wobble;
	// The rest of the quad is clear. Only shade the front and the small center flash.
	if (radius > 0.24 && (rim > 0.12 || rim < -0.42)) { discard; }
	float grain = noise(point * 15.0 / (0.52 + spread) + vec2(seed_offset, age * 4.0));

	float clear_space = 1.0;
	for (int i = 0; i < 8; i++) {
		float id = float(i) * 7.0 + seed_offset;
		float heading = (float(i) + hash(id) * 0.75) * 0.785398;
		vec2 direction = vec2(cos(heading), sin(heading));
		vec2 drift = vec2(-direction.y, direction.x) * (hash(id + 2.0) - 0.5) * 0.35 * age;
		vec2 pocket = direction * front * mix(0.49, 1.05, hash(id + 4.0)) + drift;
		float size = mix(0.038, 0.17, hash(id + 6.0)) * (0.68 + 0.80 * spread);
		clear_space = min(clear_space, smoothstep(size - 0.011, size + 0.014, distance(point, pocket)));
	}

	float breaks = smoothstep(0.28, 0.64, grain);
	float shock = 1.0 - smoothstep(0.008, 0.033, abs(rim));
	float billows = smoothstep(-0.30, -0.12, rim) * (1.0 - smoothstep(-0.055, 0.095, rim));
	float trailing_rim = 1.0 - smoothstep(0.006, 0.032, abs(rim + 0.13 + 0.17 * grain));
	float flash = (1.0 - smoothstep(0.02, 0.23, age)) * (1.0 - smoothstep(0.025, 0.135 + age * 0.10, radius));
	float fade = 1.0 - smoothstep(0.21, 1.0, age);
	vec3 hot = mix(blast_color.rgb, vec3(1.0, 0.96, 0.88), 0.62);
	vec3 light = clear_space * fade * (blast_color.rgb * (billows * breaks * 0.28 + trailing_rim * breaks * 0.21)
		+ hot * shock * mix(0.14, 0.68, breaks));
	if (profile == 1) {
		float tongues = pow(max(0.0, sin(angle * 9.0 + seed_offset + grain * 3.0)), 3.0);
		light += clear_space * fade * blast_color.rgb * tongues * billows * (0.20 + 0.37 * breaks);
		flash *= 1.24;
	} else if (profile == 2) {
		float clouds = smoothstep(0.46, 0.70, grain) * billows;
		light += clear_space * fade * blast_color.rgb * clouds * 0.22;
		flash *= 0.7;
	} else if (profile == 3) {
		light *= 0.45;
		light += clear_space * fade * blast_color.rgb * billows * breaks * 0.20;
		flash *= 0.27;
	} else if (profile == 4) {
		float spokes = pow(max(0.0, sin(angle * 8.0 + seed_offset)), 8.0);
		float streak = smoothstep(-0.41, -0.16, rim) * (1.0 - smoothstep(0.035, 0.12, rim));
		light += clear_space * fade * hot * spokes * streak * 0.48;
	}
	COLOR = vec4(light + hot * flash * 0.85, 1.0);
}
