shader_type canvas_item;
render_mode blend_premul_alpha;
// Walkable-floor guide: dims floor the Doctor cannot reach and rims the
// walkable area with a soft cyan safety glow that brightens near him.
uniform vec2 canvas_size = vec2(960.0, 540.0);
uniform vec2 poly[16];
uniform int count = 0;
uniform vec2 feet = vec2(480.0, 420.0);
uniform float clock = 0.0;
uniform float strength = 1.0;
uniform vec2 keep_lit_center = vec2(676.0, 330.0);
uniform vec2 keep_lit_radius = vec2(110.0, 120.0);

float polygon_distance(vec2 p) {
	float d = dot(p - poly[0], p - poly[0]);
	float s = 1.0;
	for (int i = 0, j = count - 1; i < count; j = i, i++) {
		vec2 e = poly[j] - poly[i];
		vec2 w = p - poly[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bvec3 c = bvec3(p.y >= poly[i].y, p.y < poly[j].y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) s *= -1.0;
	}
	return s * sqrt(d);
}

void fragment() {
	vec2 p = UV * canvas_size;
	float d = polygon_distance(p); // negative inside
	// Only the floor plane is dimmed; walls, vats and the chamber stay as painted.
	float floor_band = smoothstep(285.0, 335.0, p.y);
	vec2 k = (p - keep_lit_center) / keep_lit_radius;
	float chamber = 1.0 - smoothstep(0.7, 1.0, length(k));
	float outside = smoothstep(0.0, 34.0, d) * floor_band * (1.0 - chamber);
	float near = 1.0 - smoothstep(40.0, 170.0, distance(p, feet));
	float pulse = 0.85 + 0.15 * sin(clock * 1.6);
	// The front edges are bounded by the worktables themselves; a line there
	// would cut across the props, so the guide only marks the open floor.
	float open_floor = 1.0 - smoothstep(405.0, 435.0, p.y);
	float rim = exp(-pow(d / 4.0, 2.0)) * (0.45 + 0.55 * near) * pulse * open_floor;
	float halo = exp(-pow(abs(d) / 22.0, 2.0)) * (1.0 - smoothstep(-2.0, 6.0, d)) * open_floor * 0.16;
	vec3 glow = vec3(0.3, 0.92, 1.0) * (rim + halo);
	float dark = outside * 0.42;
	// Premultiplied: darken behind, add glow on top.
	COLOR = vec4(glow * strength, dark * strength);
}
