shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec2 canvas_size = vec2(960.0, 540.0);
uniform vec2 beam_from = vec2(480.0, 360.0);
uniform vec2 beam_to = vec2(480.0, 0.0);
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float energy : hint_range(0.0, 1.0) = 1.0;
uniform float clock = 0.0;
uniform float beam_width = 22.0;
void fragment() {
	vec2 point = UV * canvas_size;
	vec2 delta = beam_to - beam_from;
	float beam_length = max(length(delta), 1.0);
	vec2 direction = delta / beam_length;
	vec2 relative = point - beam_from;
	float along = dot(relative, direction);
	float side = dot(relative, vec2(-direction.y, direction.x));
	float visible_length = beam_length * clamp(progress, 0.0, 1.0);
	// Distance to a segment gives both ends round caps, rather than flat cutoffs.
	float cap_distance = along - clamp(along, 0.0, visible_length);
	float distance_to_beam = length(vec2(side, cap_distance));
	float turbulence = sin(along * 0.12 - clock * 38.0) * 0.14 + sin(along * 0.37 + clock * 61.0) * 0.08;
	float width = beam_width * (1.0 + turbulence);
	float core = 1.0 - smoothstep(width * 0.18, width * 0.4, distance_to_beam);
	float sheath = 1.0 - smoothstep(width * 0.4, width, distance_to_beam);
	float bloom = exp(-distance_to_beam / max(width * 1.5, 1.0));
	float streak = pow(max(0.0, sin(along * 0.21 - clock * 65.0)), 12.0) * bloom;
	float radius = length(relative);
	float flare = exp(-radius / 15.0) * (1.0 + 0.25 * sin(clock * 55.0));
	vec2 tip_relative = point - (beam_from + direction * visible_length);
	float tip_flare = exp(-length(tip_relative) / 18.0);
	float cross_flare = (exp(-abs(relative.x) / 2.0 - abs(relative.y) / 30.0) + exp(-abs(relative.y) / 2.0 - abs(relative.x) / 30.0)) * exp(-radius / 50.0);
	vec3 color = vec3(0.22, 1.0, 0.6) * bloom * 0.35 + vec3(0.24, 1.0, 0.75) * sheath * 0.8 + vec3(1.0, 1.0, 0.95) * core * 1.6 + vec3(0.6, 1.0, 0.8) * streak * 0.28;
	color += vec3(0.4, 1.0, 0.7) * (flare + tip_flare * 0.8) + vec3(1.0) * cross_flare * 0.6;
	float falloff = 1.0 - smoothstep(beam_width * 4.5, beam_width * 7.0, distance_to_beam);
	float coverage = clamp(core + sheath + bloom * 0.4 + flare + tip_flare, 0.0, 1.0);
	COLOR = vec4(color, coverage * falloff * energy * smoothstep(0.0, 0.025, progress));
}
