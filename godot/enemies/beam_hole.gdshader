shader_type canvas_item;
// Laser burn-through on a corpse sprite: a see-through hole with a ragged pixel edge, a molten rim that
// cools from white-hot to dull red, and a charred ring. Works in the corpse's local (world-pixel) space.
uniform vec2 hole_center = vec2(0.0);
uniform float hole_radius = 4.0;
uniform float glow = 1.0;    // 1 = just burned, 0 = cold
uniform float opened = 1.0;  // 0 before the impact frame, so the clip can play the hit first
uniform float seed = 0.0;
varying vec2 sprite_position;

float hash(float n) { return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453); }

void vertex() { sprite_position = VERTEX; }

void fragment() {
	if (opened > 0.5) {
		vec2 offset = floor(sprite_position) + vec2(0.5) - hole_center;
		float distance_to_hole = length(offset);
		// Ragged edge: the radius wobbles by up to a pixel around the circle, smoothly between 9 lobes.
		float angle = (atan(offset.y, offset.x) / 6.2831853 + 0.5) * 9.0;
		float lobe = floor(angle);
		float wobble = mix(hash(lobe), hash(mod(lobe + 1.0, 9.0)), smoothstep(0.0, 1.0, fract(angle)));
		float edge = hole_radius + (wobble - 0.5) * 1.6;
		float ember = 1.0 - step(edge + 1.2, distance_to_hole);              // 1px molten lip
		float char_ring = 1.0 - smoothstep(edge + 0.6, edge + 3.2, distance_to_hole);
		vec3 hot = mix(vec3(0.55, 0.06, 0.02), vec3(1.0, 0.45, 0.08), smoothstep(0.0, 0.6, glow));
		hot = mix(hot, vec3(1.0, 0.95, 0.7), smoothstep(0.75, 1.0, glow));
		COLOR.rgb = mix(COLOR.rgb, vec3(0.07, 0.03, 0.025), char_ring * 0.85);
		COLOR.rgb = mix(COLOR.rgb, hot, ember * max(glow, 0.35));
		COLOR.rgb += vec3(1.0, 0.3, 0.04) * char_ring * glow * 0.35;
		COLOR.a *= step(edge, distance_to_hole);
	}
}
