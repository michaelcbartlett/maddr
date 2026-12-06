shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 beam_color : source_color = vec4(1.0,0.18,0.18,1.0);
uniform float beam_length = 300.0;
uniform float beam_radius = 5.0;
uniform float padding = 22.0;
uniform float opacity = 1.0;
uniform float clock = 0.0;
uniform float chain = 0.0;
uniform float burning = 0.0;
uniform float frost = 0.0;
uniform float toxic = 0.0;
uniform float mind = 0.0;

float hash(float n) { return fract(sin(n*127.1)*43758.5453); }

void fragment() {
	float extent = beam_radius + padding;
	vec2 p = UV * vec2(beam_length + extent * 2.0, extent * 2.0) - vec2(extent);
	float along = clamp(p.x, 0.0, beam_length);
	float distance_to_ray = length(p - vec2(along, 0.0));
	float edge = distance_to_ray - beam_radius;
	float body = 1.0 - smoothstep(-0.65, 0.85, edge);
	float core = 1.0 - smoothstep(beam_radius * 0.12, max(0.8, beam_radius * 0.43), distance_to_ray);
	float glow = exp(-max(edge, 0.0) * 0.27);
	float travel = 0.5 + 0.5 * sin(along * 0.14 - clock * 28.0);
	vec3 core_color = mix(vec3(1.0, 0.97, 0.91), beam_color.rgb, 0.16);
	vec3 color = beam_color.rgb * (body * (0.62 + 0.12 * travel) + glow * 0.23);
	color += core_color * core * (1.08 + 0.18 * travel);

	// Status effects tint the shoulders while the bright axis stays clear.
	float fringe = (1.0 - core) * glow;
	color += burning * vec3(1.0, 0.13, 0.025) * fringe * (0.16 + 0.10 * travel);
	color += frost * vec3(0.18, 0.7, 1.0) * fringe * 0.23;
	color += toxic * vec3(0.25, 1.0, 0.06) * fringe * 0.20;
	color += mind * vec3(0.65, 0.1, 1.0) * fringe * 0.20;

	if (chain > 0.0) {
		float electricity = 0.0;
		for (int i = 0; i < 2; i++) {
			float phase = along / 13.0 - clock * 12.0 + float(i) * 21.0;
			float cell = floor(phase);
			float noise = mix(hash(cell), hash(cell + 1.0), fract(phase)) * 2.0 - 1.0;
			float side = i == 0 ? -1.0 : 1.0;
			float electric_y = side * (beam_radius + 4.0) + noise * 4.0;
			electricity += 1.0 - smoothstep(0.35, 1.2, abs(p.y - electric_y));
		}
		float cap = 1.0 - smoothstep(0.0, beam_radius + 2.0, abs(p.x - along));
		color += chain * vec3(1.0, 0.87, 0.28) * electricity * cap * 0.8;
	}
	float far_fade = 1.0 - smoothstep(extent - 5.0, extent, distance_to_ray);
	COLOR = vec4(color, opacity * far_fade);
}
