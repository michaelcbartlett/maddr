shader_type canvas_item;
uniform vec2 hole_center = vec2(0.0);
uniform float hole_radius = 4.0;
uniform float glow = 1.0;
varying vec2 sprite_position;
void vertex() { sprite_position = VERTEX; }
void fragment() {
	float distance_to_hole = length(floor(sprite_position) + vec2(0.5) - hole_center);
	float rim = 1.0 - smoothstep(hole_radius, hole_radius + 1.8, distance_to_hole);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.08, 0.025, 0.015), rim);
	COLOR.rgb += vec3(1.0, 0.24, 0.025) * rim * glow;
	COLOR.a *= step(hole_radius, distance_to_hole);
}
