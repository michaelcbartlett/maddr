shader_type canvas_item;
render_mode unshaded;

uniform bool radial = false;
uniform bool charging = true;
uniform float phase = 0.0;
uniform float span = 490.0;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float radius = length(centered);
	float distance_along = radial ? radius : UV.x;
	float edge = radial ? radius : abs(centered.y);
	float inside = 1.0 - smoothstep(0.975, 1.0, edge);
	float axis = radial ? 0.0 : abs(centered.y);
	float chevron = (distance_along * span - axis * 21.0) * 0.12;
	float sweep = 0.5 + 0.5 * cos(chevron - phase * 23.0);
	vec3 tint = vec3(1.0, 0.39, 0.30);
	float alpha;
	if (charging) {
		float lead = exp(-abs(distance_along - phase) * 28.0);
		alpha = 0.062 + phase * 0.07 + sweep * 0.048 + lead * 0.11;
		tint = mix(tint, vec3(1.0, 0.76, 0.63), lead * 0.52);
	} else {
		float age = smoothstep(0.0, 0.76, phase);
		float fade = pow(max(0.0, 1.0 - phase), 1.45);
		float leading = exp(-abs(distance_along - age) * 13.0);
		float trailing = exp(-abs(distance_along - max(0.0, age - 0.17)) * 27.0);
		float core = radial ? 0.0 : exp(-axis * 4.0);
		alpha = fade * (0.095 + 0.39 * leading + 0.12 * trailing + 0.19 * core);
		tint = mix(tint, vec3(1.0, 0.92, 0.79), leading * 0.72 + core * 0.16);
	}
	COLOR = vec4(tint, alpha * inside);
}
