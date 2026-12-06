shader_type canvas_item;
render_mode unshaded;

uniform vec2 quad_size;
uniform vec2 contact_center;
uniform vec2 half_footprint;
uniform vec2 cast_offset;

float rounded_footprint(vec2 p, vec2 half_size, float radius) {
	vec2 edge = abs(p) - half_size + radius;
	return length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - radius;
}

void fragment() {
	vec2 p = UV * quad_size - contact_center;
	float contact_dist = rounded_footprint(p, half_footprint, min(half_footprint.y, 9.0));
	float contact = 0.24 * (1.0 - smoothstep(-3.0, 6.0, contact_dist));
	// Project the footprint away from the fixture and soften it toward the tip.
	vec2 stretch = vec2(max(half_footprint.x, 1.0), max(half_footprint.y, 1.0));
	vec2 axis = cast_offset / stretch;
	float t = clamp(dot(p / stretch, axis) / max(dot(axis, axis), 0.001), 0.0, 1.0);
	float cast_dist = rounded_footprint(p - t * cast_offset, half_footprint * 0.88, min(half_footprint.y * 0.88, 12.0));
	float shade = 0.17 * (1.0 - 0.7 * t) * (1.0 - smoothstep(-4.0, 7.0 + 9.0 * t, cast_dist));
	COLOR = vec4(0.065, 0.052, 0.045, max(contact, shade));
}
