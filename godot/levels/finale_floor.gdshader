shader_type canvas_item;
// Pixel floors for the rooftop, police and spy heists. Room tints come from finale_site.gd.
uniform int style = 0;          // 0 gravel roof, 1 station tile, 2 spy panels
uniform vec4 rooms[8];
uniform vec3 tints[8] : source_color;
varying vec2 world;
void vertex() { world = VERTEX; }
float grain(vec2 p) { vec3 n = fract(vec3(p.xyx) * vec3(0.1031, 0.1137, 0.1379)); n += dot(n, n.yzx + 19.19); return fract((n.x + n.y) * n.z); }
void fragment() {
	vec2 p = floor(world / 2.0) * 2.0;
	vec3 base = vec3(0.0); vec4 room = vec4(0.0); bool found = false;
	for (int i = 0; i < 8; i++) {
		vec4 b = rooms[i];
		if (p.x >= b.x - 30.0 && p.y >= b.y - 30.0 && p.x < b.z + 30.0 && p.y < b.w + 30.0 && (!found || (p.x >= b.x && p.y >= b.y && p.x < b.z && p.y < b.w))) { base = tints[i]; room = b; found = true; }
	}
	if (!found) { base = tints[0]; }
	float tone = 1.0;
	if (style == 0) {
		float speck = grain(floor(p / 4.0));
		tone += speck > 0.93 ? 0.16 : (speck < 0.10 ? -0.13 : (speck - 0.5) * 0.05);
		vec2 sheet = mod(p, vec2(320.0, 256.0));
		if (sheet.x < 4.0 || sheet.y < 4.0) { tone -= 0.17; } else if (sheet.x < 6.0 || sheet.y < 6.0) { tone += 0.08; }
		float stain = grain(floor(p / 160.0)); tone -= stain > 0.8 ? 0.05 : 0.0;
	} else if (style == 1) {
		vec2 cell = floor(p / 64.0); vec2 inside = mod(p, 64.0);
		tone += mod(cell.x + cell.y, 2.0) < 0.5 ? 0.055 : -0.045;
		tone += (grain(cell) - 0.5) * 0.05;
		if (inside.x < 2.0 || inside.y < 2.0) { tone -= 0.16; } else if (inside.x < 4.0 || inside.y < 4.0) { tone += 0.05; }
		tone += grain(floor(p / 4.0)) > 0.97 ? -0.06 : 0.0;
	} else {
		vec2 cell = floor(p / vec2(128.0, 96.0)); vec2 inside = mod(p, vec2(128.0, 96.0));
		tone += (grain(cell) - 0.5) * 0.12;
		if (inside.x < 2.0 || inside.y < 2.0) { tone -= 0.35; } else if (inside.x < 4.0 || inside.y < 4.0) { tone += 0.18; }
		vec2 rivet = min(inside, vec2(128.0, 96.0) - inside); if (rivet.x > 8.0 && rivet.x < 13.0 && rivet.y > 8.0 && rivet.y < 13.0) { tone += 0.25; }
	}
	vec3 color = base * tone;
	// A trim line follows the walls of each room.
	vec2 gap = min(p - room.xy, room.zw - p); float d = min(gap.x, gap.y);
	if (d < 14.0 && d >= 0.0) { color *= 0.72; } else if (d > 26.0 && d < 32.0 && style != 0) { color = mix(color, color * 1.5 + 0.03, 0.6); }
	COLOR = vec4(color, 1.0);
}
