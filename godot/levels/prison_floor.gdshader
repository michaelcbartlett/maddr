shader_type canvas_item;

uniform vec2 world_size = vec2(3200.0, 2200.0);
uniform float yard_start = 1260.0;
varying float damp;

float hash_pixel(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float stone_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 phase = fract(p);
	phase = phase * phase * (3.0 - 2.0 * phase);
	return mix(mix(hash_pixel(cell), hash_pixel(cell + vec2(1.0, 0.0)), phase.x),
		mix(hash_pixel(cell + vec2(0.0, 1.0)), hash_pixel(cell + 1.0), phase.x), phase.y);
}

void fragment() {
	vec2 p = floor(UV * world_size * 0.5) * 2.0;
	float grain = hash_pixel(p * 0.5) - 0.5;
	float concrete = hash_pixel(floor(p / 18.0)) - 0.5;
	vec2 indoor_tile = mod(p, vec2(64.0, 64.0));
	float mortar = 1.0 - step(2.0, min(indoor_tile.x, indoor_tile.y));
	float tile_tone = hash_pixel(floor(p / 64.0)) - 0.5;
	vec3 indoor = vec3(0.23, 0.28, 0.27) + (grain * 0.045 + concrete * 0.021 + tile_tone * 0.028);
	indoor -= mortar * 0.036;
	float walkway = 1.0 - smoothstep(200.0, 330.0, abs(p.x - 1600.0));
	indoor += vec3(0.024, 0.040, 0.035) * walkway;
	vec2 yard_seam = mod(p - vec2(0.0, yard_start), vec2(256.0, 208.0));
	float slab = 1.0 - step(2.0, min(yard_seam.x, yard_seam.y));
	vec3 yard = vec3(0.27, 0.29, 0.34) + (grain * 0.072 + concrete * 0.035 - slab * 0.05);
	float moonlight = 1.0 - length((p - vec2(1660.0, 1820.0)) / vec2(1750.0, 950.0));
	yard += vec3(0.015, 0.021, 0.052) * max(moonlight, 0.0);
	float outdoors = step(yard_start, p.y);
	float water_shape = stone_noise(p / vec2(126.0, 74.0)) * 0.76 + stone_noise(p / 18.0 + 7.0) * 0.24;
	float water = smoothstep(0.60, 0.75, water_shape);
	float edge = smoothstep(0.57, 0.60, water_shape) * (1.0 - smoothstep(0.61, 0.65, water_shape));
	yard = mix(yard, vec3(0.19, 0.23, 0.32), water * 0.66);
	yard += vec3(0.020, 0.035, 0.049) * edge;
	float clouds = stone_noise((p + vec2(TIME * 8.0, TIME * 3.0)) / vec2(470.0, 280.0));
	yard *= 0.91 + clouds * 0.14;
	vec2 relief = vec2(stone_noise(p * 0.28 + 13.0), stone_noise(p * 0.28 - 19.0)) - 0.5;
	relief *= mix(0.24, 0.38, outdoors);
	vec2 ripples = sin(p * 0.22 + vec2(TIME * 2.8, -TIME * 1.9)) * 0.062;
	relief = mix(relief, ripples, water * outdoors);
	COLOR = vec4(mix(indoor, yard, outdoors), 1.0);
	NORMAL_MAP = normalize(vec3(relief, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	damp = water * outdoors;
}

void light() {
	vec3 reflected = normalize(LIGHT_DIRECTION + vec3(0.0, 0.0, 1.0));
	float diffuse = max(dot(NORMAL, LIGHT_DIRECTION), 0.0);
	float shine = pow(max(dot(NORMAL, reflected), 0.0), 28.0) * damp * 0.20;
	vec3 tint = LIGHT_COLOR.rgb * LIGHT_ENERGY * LIGHT_COLOR.a;
	LIGHT = vec4(tint * (COLOR.rgb * diffuse + shine), LIGHT_COLOR.a);
}
