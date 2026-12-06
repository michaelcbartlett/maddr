shader_type canvas_item;

uniform vec4 analysis_bounds;
uniform vec4 prep_bounds;
uniform vec4 containment_bounds;
uniform vec4 corridor_bounds;
uniform vec4 service_bounds;
uniform vec4 stores_bounds;
uniform vec4 decon_bounds;
uniform vec2 sample_at;
uniform vec2 cargo_exit;
uniform vec2 pod_sites[8];
uniform float clock = 0.0;
uniform float scanner_y = 1410.0;
uniform float scanner_intensity = 1.0;
uniform bool sample_online = false;
uniform bool containment_open = false;

varying vec2 world;
varying float polish;

void vertex() {
	world = VERTEX;
}

float grain(vec2 p) {
	vec3 n = fract(vec3(p.xyx) * vec3(0.1031, 0.1137, 0.1379));
	n += dot(n, n.yzx + 19.19);
	return fract((n.x + n.y) * n.z);
}

bool inside(vec2 p, vec4 bounds) {
	return p.x >= bounds.x && p.y >= bounds.y && p.x < bounds.z && p.y < bounds.w;
}

float falloff(vec2 delta, vec2 extent) {
	vec2 d = delta / extent;
	return exp(-dot(d, d));
}

// Rectangular luminaires leave a tight image in the resin and a much wider wash beside it.
float strip_reflection(vec2 delta, float width, float footprint) {
	float span = 1.0 - smoothstep(width * 0.82, width, abs(delta.x));
	float core = exp(-abs(delta.y) * 0.21) * span;
	return core * 0.30 + falloff(delta, vec2(width * 1.6, footprint)) * 0.19;
}

vec3 cryo_reflections(vec2 p) {
	vec3 light = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		vec2 pod = pod_sites[i];
		vec2 d = p - pod - vec2(0.0, 39.0);
		if (abs(d.x) > 124.0 || abs(d.y) > 141.0) { continue; }
		float ripple = sin(d.x * 0.059 + d.y * 0.038 + clock * 1.35 + float(i));
		float filament = sin(d.x * 0.131 - d.y * 0.038 + ripple * 1.9 + clock * 0.58);
		float split = pow(max(filament, 0.0), 8.0);
		float pool = falloff(d, vec2(67.0, 82.0));
		float gloss = falloff(vec2(d.x + ripple * 6.0, d.y), vec2(27.0, 75.0));
		light += vec3(0.011, 0.13, 0.18) * pool;
		light += vec3(0.010, 0.16, 0.20) * gloss * (0.35 + 0.65 * split);
	}
	return light;
}

vec3 sample_lens(vec2 p) {
	vec2 d = p - sample_at + vec2(0.0, 10.0);
	float reach = falloff(d, vec2(235.0, 172.0));
	if (!sample_online) { return vec3(0.012, 0.043, 0.058) * reach; }
	float pulse = 0.87 + sin(clock * 1.42) * 0.13;
	vec2 drift = d + vec2(sin(clock * 0.7) * d.y * 0.19, 0.0);
	float caustic = pow(max(0.0, sin(drift.x * 0.084 + sin(d.y * 0.047 - clock) * 2.0)), 10.0);
	float halo = falloff(d, vec2(72.0, 49.0));
	return vec3(0.021, 0.15, 0.21) * reach * pulse
		+ vec3(0.04, 0.20, 0.25) * halo * pulse * (0.51 + 0.49 * caustic);
}

void fragment() {
	vec2 p = world;
	bool sterile = inside(p, analysis_bounds) || inside(p, prep_bounds);
	bool cold = inside(p, containment_bounds);
	bool corridor = inside(p, corridor_bounds);
	bool service = inside(p, service_bounds) && !inside(p, stores_bounds);
	bool scanning = inside(p, decon_bounds);
	vec3 floor_color = vec3(0.125, 0.17, 0.195);
	vec3 bounced = vec3(0.0);
	polish = 0.30;
	vec2 joint = vec2(96.0, 96.0);
	if (cold) {
		floor_color = vec3(0.083, 0.152, 0.188);
		polish = 0.82;
		bounced = cryo_reflections(p) + sample_lens(p);
		vec2 d = vec2(p.x - 2448.0, mod(p.y - 165.0, 436.0) - 218.0);
		bounced += vec3(0.11, 0.40, 0.55) * strip_reflection(d, 120.0, 45.0);
	} else if (service) {
		floor_color = vec3(0.143, 0.124, 0.109);
		joint = vec2(198.0, 104.0);
		polish = 0.08;
		vec2 d = vec2(mod(p.x - 17.0, 380.0) - 190.0, p.y - 1912.0);
		bounced = vec3(0.31, 0.16, 0.049) * falloff(d, vec2(149.0, 173.0));
		bounced += vec3(0.31, 0.18, 0.066) * falloff(p - cargo_exit, vec2(233.0, 112.0));
	} else if (sterile) {
		floor_color = vec3(0.15, 0.195, 0.225);
		polish = 0.48;
		vec2 d = mod(p - vec2(73.0, 12.0), vec2(416.0, 312.0)) - vec2(208.0, 156.0);
		d.x += d.y * 0.18;
		bounced = vec3(0.25, 0.38, 0.46) * strip_reflection(d, 99.0, 56.0);
	} else if (corridor) {
		floor_color = vec3(0.091, 0.143, 0.178);
		polish = 0.62;
		vec2 d = vec2(mod(p.x - 94.0, 386.0) - 193.0, p.y - 1229.0);
		bounced = vec3(0.14, 0.38, 0.53) * strip_reflection(d, 99.0, 58.0);
	}
	vec2 tile = floor(p / joint);
	vec2 edge = mod(p, joint);
	vec2 dist_edge = min(edge, joint - edge);
	float grout = 1.0 - smoothstep(0.7, 2.5, min(dist_edge.x, dist_edge.y));
	float bevel = (1.0 - smoothstep(1.8, 4.0, min(edge.x, edge.y))) * (1.0 - grout);
	float matte = (grain(tile) - 0.5) * 0.037 + (grain(floor(p * 0.5)) - 0.5) * (0.030 - polish * 0.019);
	vec3 color = (floor_color + vec3(matte + bevel * 0.048)) * (1.0 - 0.39 * grout);
	color += bounced * (1.0 - 0.6 * grout);
	if (scanning) {
		vec2 center = 0.5 * (decon_bounds.xy + decon_bounds.zw);
		float scanner = p.y - scanner_y;
		float band = exp(-abs(scanner) * 0.06) * (1.0 - smoothstep(67.0, 124.0, abs(p.x - center.x)));
		float beam = 1.0 - smoothstep(1.0, 3.0, abs(scanner));
		vec3 tint = containment_open ? vec3(0.040, 0.36, 0.34) : vec3(0.084, 0.31, 0.48);
		color += tint * (band * 0.56 + beam * 0.39) * scanner_intensity;
	}
	COLOR = vec4(color, 1.0);
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
}

void light() {
	vec3 lamp = LIGHT_COLOR.rgb * LIGHT_COLOR.a * LIGHT_ENERGY;
	float diffuse = max(0.0, dot(NORMAL, LIGHT_DIRECTION));
	vec3 half_vector = normalize(LIGHT_DIRECTION + vec3(0.0, 0.0, 1.0));
	float specular = pow(max(0.0, dot(NORMAL, half_vector)), mix(20.0, 80.0, polish)) * polish;
	LIGHT = vec4(lamp * (COLOR.rgb * diffuse + specular * 0.28), LIGHT_COLOR.a);
}
