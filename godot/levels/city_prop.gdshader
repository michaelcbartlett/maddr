shader_type canvas_item;
// Neutral, slightly damp albedo. Actual shape lighting comes from MoGe normals.
void fragment() {
	float luminance = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 color = mix(COLOR.rgb, vec3(luminance), 0.12);
	float outline = 1.0 - smoothstep(0.025, 0.075, luminance);
	color = mix(color, vec3(0.075, 0.075, 0.10), outline * 0.55);
	COLOR.rgb = color * vec3(0.91, 0.93, 0.96);
}
