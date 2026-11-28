shader_type canvas_item;
// Soft cast shadow from a sprite silhouette. Contact-hardening blur: crisp where the figure meets the floor,
// increasingly blurred toward the tip, as real shadows from a lamp are. Draws black at the sprite's modulate alpha.
uniform vec2 texel = vec2(0.001);      // 1 / atlas size
uniform float pivot_v = 0.9;           // atlas UV.y of the stance (where the shadow meets the feet)
uniform float span_v = 0.2;            // UV height from the pivot to the top of the figure
uniform float max_blur = 14.0;         // blur radius in texels at the tip
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);   // frame rect in UV (x, y, w, h): no bleed from neighbours

float sample_alpha(sampler2D tex, vec2 uv) {
	vec2 lo = region.xy, hi = region.xy + region.zw;
	if (uv.x < lo.x || uv.y < lo.y || uv.x > hi.x || uv.y > hi.y) return 0.0;
	return texture(tex, uv).a;
}

void fragment() {
	float t = clamp((pivot_v - UV.y) / max(span_v, 1e-5), 0.0, 1.0);   // 0 at the feet, 1 at the head
	float r = mix(1.0, max_blur, t * t);
	float sum = 0.0, weight = 0.0;
	// 2 rings x 12 taps plus the centre: a cheap, smooth disc blur.
	for (int ring = 0; ring <= 2; ring++) {
		float rr = r * float(ring) / 2.0;
		int taps = ring == 0 ? 1 : 12;
		for (int i = 0; i < taps; i++) {
			float ang = 6.2831853 * float(i) / float(taps) + float(ring) * 0.26;
			float w = ring == 0 ? 2.0 : (ring == 1 ? 1.4 : 1.0);
			sum += sample_alpha(TEXTURE, UV + vec2(cos(ang), sin(ang)) * rr * texel) * w;
			weight += w;
		}
	}
	float a = sum / weight;
	a *= mix(1.0, 0.55, t);                // also fades toward the tip
	COLOR = vec4(0.0, 0.0, 0.0, a * COLOR.a);
}
