shader_type canvas_item;
render_mode unshaded;
uniform sampler2D part_art : source_color, filter_linear, repeat_disable;
uniform sampler2D part_normal : filter_linear, repeat_disable;
uniform sampler2D empty_glass : source_color, filter_linear, repeat_disable;
uniform sampler2D empty_normal : filter_linear, repeat_disable;
uniform sampler2D clone_art : source_color, filter_linear, repeat_disable;
uniform vec4 part_rect;
uniform float part_depth = 410.0;
uniform float focus_y = 410.0;
uniform int role = 0;
uniform float drain = 0.0;
uniform float vat_reveal = 0.0;
uniform bool has_floating_clone = false;
uniform float clone_bob = 0.0;
uniform float storm_clock = 0.0;
uniform float storm_flash = 0.0;
// Rings charge on the pad and accelerate up the tube. tube_clock speeds up on launch.
uniform float tube_clock = 0.0;
uniform vec2 sky_shift = vec2(0.0);
uniform float tube_power = 1.0;
const vec2 DESIGN = vec2(960.0, 540.0);
const int WINDOW = 1;
const int TUBE = 2;
const int VAT = 3;
const int FLOOR = 4;
const float TUBE_X = 682.5;
const float TUBE_BOTTOM = 297.0;
const float TUBE_TOP = 196.0;

float tube_ring(vec2 p, float y, float rx) {
	// Perspective: rings lower in the tube are seen more from above.
	float ry = 3.8 + (y - 249.0) * 0.093;
	vec2 r = vec2(rx, max(ry, 1.2));
	vec2 q = (p - vec2(TUBE_X, y)) / r;
	float f = dot(q, q) - 1.0;
	float d = abs(f) / max(length(2.0 * q / r), 0.001);
	float back = q.y < 0.0 ? 0.55 : 1.0; // far arc sits behind the glass
	return (exp(-pow(d / 0.9, 2.0)) + exp(-pow(d / 3.2, 2.0)) * 0.35) * back;
}

float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }

float cloud_noise(vec2 p) {
	vec2 cell=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(cell),hash21(cell+vec2(1.0,0.0)),f.x),
		mix(hash21(cell+vec2(0.0,1.0)),hash21(cell+vec2(1.0,1.0)),f.x),f.y);
}

float rain_layer(vec2 uv, float scale, float speed) {
	// Stable column seeds and derivative antialiasing prevent sparkling pixels.
	float x=(uv.x+uv.y*0.065)*scale;
	float seed=hash21(vec2(floor(x),scale));
	float fall=uv.y*17.0-storm_clock*speed*(0.8+seed*0.4)+seed*13.0;
	vec2 f=vec2(fract(x),fract(fall));
	float aa=max(fwidth(x),0.03);
	float line=1.0-smoothstep(0.035,0.035+aa,abs(f.x-mix(0.20,0.80,seed)));
	float tail=smoothstep(0.0,0.12,f.y)*(1.0-smoothstep(0.20,0.48,f.y));
	return line*tail*step(0.42,seed);
}

float pool(vec2 uv, vec2 center, vec2 radius) {
	vec2 d=(uv-center)/radius;
	return exp(-dot(d,d)*2.0);
}
vec4 premultiply(vec4 pixel) {
	return vec4(pixel.rgb * pixel.a, pixel.a);
}

vec4 focused_sample(sampler2D art, vec2 uv, vec2 radius) {
	vec4 center = texture(art, uv);
	if (radius.x <= 0.0) {
		return center;
	}
	vec4 sum = premultiply(center) * 4.0;
	sum += premultiply(texture(art, uv + vec2(radius.x, 0.0))) * 2.0;
	sum += premultiply(texture(art, uv - vec2(radius.x, 0.0))) * 2.0;
	sum += premultiply(texture(art, uv + vec2(0.0, radius.y))) * 2.0;
	sum += premultiply(texture(art, uv - vec2(0.0, radius.y))) * 2.0;
	sum += premultiply(texture(art, uv + radius));
	sum += premultiply(texture(art, uv - radius));
	sum += premultiply(texture(art, uv + radius * vec2(-1.0, 1.0)));
	sum += premultiply(texture(art, uv + radius * vec2(1.0, -1.0)));
	// Keep the solid edges of interlocking cutouts covered as their color softens.
	return vec4(sum.rgb / max(sum.a, 0.001), max(center.a, sum.a / 16.0 * 0.6));
}

float light_response(vec3 normal, vec2 uv, vec2 source) {
	vec2 delta = (source - uv) * vec2(1.78, -1.0);
	return 0.24 + 0.76 * max(dot(normal, normalize(vec3(delta, 0.19))), 0.0);
}

vec3 window_weather(vec3 color, vec3 base, vec2 uv) {
	// Keep the window frame, moon and machinery visible through the weather.
	vec2 arch=vec2((uv.x-0.582)/0.130,min(uv.y-0.163,0.0)/0.205);
	float window=(1.0-smoothstep(0.97,1.0,length(arch)))*(1.0-smoothstep(0.240,0.246,uv.y));
	float sky=smoothstep(0.005,0.05,base.b-max(base.r,base.g))*smoothstep(0.12,0.24,base.b);
	float strike_region=step(0.492,uv.x)*step(uv.x,0.579)*step(uv.y,0.24);
	sky=max(sky,strike_region*smoothstep(0.14,0.26,base.b));
	float machine=1.0-smoothstep(0.94,1.02,length((uv-vec2(0.697,0.188))/vec2(0.037,0.064)));
	float coil=step(0.620,uv.x)*step(uv.x,0.651)*smoothstep(0.162,0.18,uv.y);
	float pane=window*sky*(1.0-max(machine,coil));
	vec2 sky_uv=uv+sky_shift;
	float cloud=cloud_noise(sky_uv*vec2(19.0,27.0)+vec2(storm_clock*0.035,0.0));
	cloud=cloud*0.7+cloud_noise(sky_uv*vec2(43.0,55.0)+vec2(storm_clock*0.06,1.3))*0.3;
	vec3 sky_color=mix(vec3(0.045,0.085,0.17),vec3(0.13,0.22,0.36),cloud);
	float moon=1.0-smoothstep(0.95,1.12,length((uv-vec2(0.609,0.078))/vec2(0.031,0.055)));
	color=mix(color,sky_color,pane*(1.0-moon));
	float rain=rain_layer(sky_uv,230.0,4.6)*0.24+rain_layer(sky_uv+vec2(0.173,0.0),360.0,6.2)*0.15;
	// A jagged fork appears with each flash, behind the window structure.
	float bolt_x=0.552+sin(uv.y*145.0)*0.006+sin(uv.y*370.0)*0.002;
	float bolt=(1.0-smoothstep(0.0008,0.003,abs(uv.x-bolt_x)))*step(0.025,uv.y)*step(uv.y,0.205);
	float fork_x=bolt_x+(uv.y-0.105)*0.45;
	float fork=(1.0-smoothstep(0.0005,0.0018,abs(uv.x-fork_x)))*step(0.105,uv.y)*step(uv.y,0.19);
	color+=vec3(0.36,0.52,0.72)*pane*rain;
	return color+vec3(0.55,0.71,1.0)*pane*storm_flash*(0.48+max(bolt,fork)*1.8);
}

void fragment() {
	vec2 uv = part_rect.xy + UV * part_rect.zw;
	float depth = role == FLOOR ? uv.y * DESIGN.y : part_depth;
	float error = depth - focus_y;
	float blur = smoothstep(23.0, 150.0, abs(error)) * (error > 0.0 ? 3.3 : 2.2);
	vec2 part_size = part_rect.zw * DESIGN;
	vec2 radius = blur / part_size;
	vec4 base = focused_sample(part_art, UV, radius);
	vec3 packed_normal = texture(part_normal, UV).rgb;
	if (has_floating_clone) {
		vec2 clone_uv = UV - vec2(0.0, clone_bob / part_size.y);
		vec4 figure = focused_sample(clone_art, clone_uv, radius);
		base.rgb = mix(base.rgb, figure.rgb, figure.a);
		// Replace the baked figure normals with flat fluid before adding the moved figure.
		packed_normal = mix(packed_normal, vec3(0.5, 0.5, 1.0), texture(clone_art, UV).a);
		packed_normal = mix(packed_normal, texture(part_normal, clone_uv).rgb, figure.a);
	}
	if (role == TUBE && uv.x > 0.667 && uv.x < 0.756) {
		// Fill the painted rings from the adjacent glass before adding the live rings.
		vec4 bands = vec4(0.452, 0.471, 0.498, 0.527);
		for (int i = 0; i < 2; i++) {
			float top = i == 0 ? bands.x : bands.z;
			float bottom = i == 0 ? bands.y : bands.w;
			if (uv.y >= top && uv.y <= bottom) {
				vec2 above = vec2(UV.x, (top - 0.002 - part_rect.y) / part_rect.w);
				vec2 below = vec2(UV.x, (bottom + 0.002 - part_rect.y) / part_rect.w);
				base = mix(focused_sample(part_art, above, radius),
						focused_sample(part_art, below, radius), smoothstep(top, bottom, uv.y));
			}
		}
	}
	if (role == VAT) {
		base = mix(base, focused_sample(empty_glass, UV, radius), vat_reveal);
		packed_normal = mix(packed_normal, texture(empty_normal, UV).rgb, vat_reveal);
		vec2 glass = (uv - vec2(0.396, 0.464)) / vec2(0.031, 0.087);
		float glass_mask = (1.0 - smoothstep(0.90, 1.0, abs(glass.x))) *
				(1.0 - smoothstep(0.93, 1.0, abs(glass.y)));
		float waterline = mix(0.377, 0.552, drain) + sin(uv.x * 360.0 + TIME * 8.0) * 0.002;
		float water_mask = glass_mask * vat_reveal * (1.0 - step(0.999, drain));
		float water = smoothstep(waterline - 0.001, waterline + 0.001, uv.y) * water_mask;
		base.rgb = mix(base.rgb, vec3(0.04, 0.64, 0.78), water * 0.65);
		base.rgb += vec3(0.24, 0.85, 1.0) * (1.0 - smoothstep(0.0005, 0.004, abs(uv.y - waterline))) * water_mask * 0.72;
	}
	vec3 normal = normalize(mix(vec3(0.0, 0.0, 1.0), packed_normal * 2.0 - 1.0, 0.72));
	vec2 tube_light = vec2(0.70, 0.54);
	vec2 vat_light = vec2(0.28, 0.47);
	vec2 lamp = vec2(0.10, 0.61);
	vec2 candle = vec2(0.93, 0.76);
	float cyan = pool(uv, tube_light, vec2(0.22, 0.35)) * light_response(normal, uv, tube_light)
			* (0.83 + 0.17 * sin(TIME * 2.1));
	cyan += pool(uv, vat_light, vec2(0.15, 0.28)) * light_response(normal, uv, vat_light) * 0.65;
	float warm = pool(uv, lamp, vec2(0.25, 0.31)) * light_response(normal, uv, lamp);
	warm += pool(uv, candle, vec2(0.24, 0.25)) * light_response(normal, uv, candle)
			* (0.82 + 0.18 * sin(TIME * 7.3));
	vec2 sconce_left = vec2(0.384, 0.087);
	vec2 sconce_right = vec2(0.794, 0.106);
	vec2 sconce_corner = vec2(0.974, 0.060);
	float sconces = pool(uv, sconce_left, vec2(0.13, 0.21)) * light_response(normal, uv, sconce_left);
	sconces += pool(uv, sconce_right, vec2(0.12, 0.19)) * light_response(normal, uv, sconce_right);
	sconces += pool(uv, sconce_corner, vec2(0.09, 0.17)) * light_response(normal, uv, sconce_corner);
	float flash = storm_flash * light_response(normal, uv, vec2(0.58, 0.15));
	vec3 color = base.rgb * (0.98 + flash * 0.20);
	color += vec3(0.04, 0.23, 0.27) * cyan * 0.28;
	color += vec3(0.24, 0.12, 0.06) * (warm * 0.24 + sconces * 0.45);
	if (role == WINDOW) {
		color = window_weather(color, texture(part_art, UV).rgb, uv);
	}
	// The flash spills softly onto the stone and the wet floor below the window.
	color+=vec3(0.23,0.34,0.57)*flash*pool(uv,vec2(0.58,0.29),vec2(0.36,0.45))*0.16;
	if (role == TUBE) {
		vec2 p=uv*DESIGN;
		float rings=0.0;
		for(int i=0;i<3;i++) {
			float t=fract(tube_clock/2.7+float(i)/3.0);
			float hold=0.38;
			float u=max(t-hold,0.0)/(1.0-hold);
			float y=TUBE_BOTTOM-(TUBE_BOTTOM-TUBE_TOP)*pow(u,2.3);
			// Sit on the pad charging, then ramp up and fade near the cap.
			float alpha=smoothstep(0.0,0.2,t)*(1.0-smoothstep(0.7,1.0,u));
			alpha*=t<hold?0.55+0.2*sin(tube_clock*18.0+float(i)*2.0):1.0;
			rings+=tube_ring(p,y,38.5-u*2.0)*alpha;
		}
		color+=vec3(0.25,0.9,1.0)*rings*tube_power*0.85;
	}
	COLOR=vec4(color,base.a);
}
