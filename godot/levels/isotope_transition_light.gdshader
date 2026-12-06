shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 world_size = vec2(3200.0, 2200.0);
uniform bool freight = false;
uniform float clock = 0.0;

float soft_plate(vec2 p, vec2 center, vec2 half_size, float feather) {
	vec2 edge = half_size - abs(p - center);
	return smoothstep(0.0, feather, min(edge.x, edge.y));
}

// Distance to the nearest repeated beam, in world pixels.
float spacing(float at, float gap) {
	return abs(mod(at + gap * 0.5, gap) - gap * 0.5);
}

float skylight(vec2 p, vec2 center, vec2 half_size) {
	vec2 local = p - center;
	vec2 panes = vec2(local.x + 0.52 * local.y, local.y - 0.10 * local.x);
	float aperture = soft_plate(panes, vec2(0.0), half_size, 46.0);
	float mullions = smoothstep(5.0, 17.0, spacing(panes.x, 151.0));
	float trusses = smoothstep(8.0, 24.0, spacing(panes.y + 60.0, 181.0));
	float glass = 0.74 + 0.26 * (0.5 + 0.5 * sin(floor((panes.x + 76.0) / 151.0) * 1.39));
	return aperture * (0.12 + 0.88 * mullions * trusses) * glass;
}

vec3 lobby_light(vec2 p) {
	float main_roof = skylight(p, vec2(1600.0, 1380.0), vec2(535.0, 345.0));
	float south_roof = skylight(p, vec2(1600.0, 1965.0), vec2(470.0, 198.0));
	float north_roof = skylight(p, vec2(1600.0, 760.0), vec2(390.0, 200.0));
	float drift = 0.89 + 0.11 * sin(p.x * 0.003 + p.y * 0.002 - clock * 0.24);
	vec3 sky = vec3(0.28, 0.45, 0.54) * (main_roof * 0.75 + south_roof * 0.55 + north_roof * 0.51) * drift;
	float alcove_x = min(abs(p.x - 552.0), abs(p.x - 2648.0));
	float sconce = exp(-alcove_x * 0.005 - spacing(p.y - 1080.0, 612.0) * 0.009);
	sconce *= smoothstep(650.0, 860.0, p.y) * (1.0 - smoothstep(2020.0, 2165.0, p.y));
	float counter = soft_plate(p, vec2(1600.0, 1232.0), vec2(269.0, 85.0), 66.0);
	return sky + vec3(0.27, 0.15, 0.055) * sconce + vec3(0.08, 0.24, 0.24) * counter;
}

vec3 lift_light(vec2 p) {
	float deck = soft_plate(p, world_size * 0.5, world_size * 0.5 - vec2(104.0), 98.0);
	float side = clamp(p.x / world_size.x, 0.0, 1.0);
	float amber_dist = spacing(p.y + p.x * 0.30 - clock * 228.0, 438.0);
	float blue_dist = spacing(p.y - p.x * 0.44 - clock * 174.0 + 152.0, 596.0);
	float amber_wash = (1.0 - smoothstep(7.0, 89.0, amber_dist)) * mix(1.0, 0.42, side);
	float blue_wash = (1.0 - smoothstep(12.0, 118.0, blue_dist)) * mix(0.46, 1.0, side);
	float track_distance = min(abs(p.x - 766.0), abs(p.x - 1698.0));
	float track = exp(-track_distance * 0.031) * smoothstep(100.0, 208.0, p.y) * (1.0 - smoothstep(1540.0, 1670.0, p.y));
	float rail_glint = track * (0.25 + (1.0 - smoothstep(1.0, 28.0, amber_dist)) * 0.69);
	vec3 deck_light = deck * (vec3(0.27, 0.15, 0.055) * amber_wash + vec3(0.05, 0.20, 0.31) * blue_wash + vec3(0.31, 0.16, 0.035) * rail_glint);

	float edge = min(p.x, world_size.x - p.x);
	float shaft_bulb = (1.0 - smoothstep(5.0, 59.0, spacing(p.y - clock * 228.0, 438.0))) * (1.0 - smoothstep(19.0, 110.0, edge));
	float girder = (1.0 - smoothstep(1.0, 27.0, spacing(p.y - clock * 128.0 + 164.0, 216.0))) * (1.0 - smoothstep(42.0, 92.0, edge));
	return deck_light + vec3(0.34, 0.17, 0.043) * shaft_bulb + vec3(0.035, 0.11, 0.16) * girder;
}

void fragment() {
	vec2 p = UV * world_size;
	vec3 emission = freight ? lift_light(p) : lobby_light(p);
	COLOR = vec4(emission, 1.0);
}
