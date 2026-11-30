shader_type canvas_item;
render_mode unshaded;
uniform sampler2D room_normal : filter_linear;
uniform float clock = 0.0;
uniform bool foreground_only = false;
uniform float normal_strength = 1.0;
uniform sampler2D empty_room : source_color, filter_linear;
uniform sampler2D empty_normal : filter_linear;
uniform bool vat_active = false;
uniform float drain = 0.0;
uniform float storm_clock = 0.0;
uniform float storm_flash = 0.0;
// Teleport tube: the painted rings are erased and replaced by rings that wait
// on the pad, then accelerate up the tube. tube_clock runs faster on launch.
uniform float tube_clock = 0.0;
uniform vec2 sky_shift = vec2(0.0);
uniform float tube_power = 1.0;
const vec2 TUBE_DESIGN = vec2(960.0, 540.0);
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
void fragment() {
	vec4 base=texture(TEXTURE,UV);
	if(!foreground_only) {
		// Rebuild the glass under each painted ring from the rows just above and below it.
		vec4 bands=vec4(0.452,0.471,0.498,0.527);
		for(int i=0;i<2;i++) {
			float top=i==0?bands.x:bands.z;float bottom=i==0?bands.y:bands.w;
			if(UV.x>0.667&&UV.x<0.756&&UV.y>=top&&UV.y<=bottom)
				base=mix(texture(TEXTURE,vec2(UV.x,top-0.002)),texture(TEXTURE,vec2(UV.x,bottom+0.002)),smoothstep(top,bottom,UV.y));
		}
	}
	vec2 vat=(UV-vec2(0.389,0.471))/vec2(0.055,0.145);
	float vat_region=(1.0-smoothstep(0.91,1.0,abs(vat.x)))*(1.0-smoothstep(0.91,1.0,abs(vat.y)));
	if(vat_active) {
		base=mix(base,texture(empty_room,UV),vat_region);
		vec2 glass=(UV-vec2(0.389,0.476))/vec2(0.031,0.091);
		float glass_mask=(1.0-smoothstep(0.90,1.0,abs(glass.x)))*(1.0-smoothstep(0.93,1.0,abs(glass.y)));
		float waterline=mix(0.385,0.569,drain);
		float water=step(waterline,UV.y)*(1.0-step(0.999,drain))*glass_mask;
		base.rgb=mix(base.rgb,vec3(0.04,0.49,0.59),water*0.48);
		base.rgb+=vec3(0.1,0.6,0.7)*(1.0-smoothstep(0.0,0.003,abs(UV.y-waterline)))*glass_mask*(1.0-step(0.999,drain))*0.4;
	}
	vec3 surface_normal=texture(room_normal,UV).rgb;
	if(vat_active)surface_normal=mix(surface_normal,texture(empty_normal,UV).rgb,vat_region);
	vec3 n=normalize(mix(vec3(0.0,0.0,1.0),surface_normal*2.0-1.0,normal_strength));
	float flash=storm_flash;
	float pulse=0.8+0.2*sin(clock*2.1);
	float cyan=pool(UV,vec2(0.70,0.51),vec2(0.20,0.40))*pulse;
	cyan+=pool(UV,vec2(0.27,0.47),vec2(0.12,0.31))*0.65;
	float warm=pool(UV,vec2(0.14,0.74),vec2(0.25,0.28));
	warm+=pool(UV,vec2(0.88,0.75),vec2(0.23,0.27));
	float surface=0.35+0.65*max(0.0,dot(n,normalize(vec3(-0.3,0.4,0.85))));
	vec3 color=base.rgb*(0.98+flash*0.18*surface);
	color+=vec3(0.03,0.21,0.27)*cyan*surface*0.16;
	color+=vec3(0.19,0.08,0.02)*warm*(0.85+0.15*sin(clock*7.3))*0.12;
	// Geometry confines weather to the arch; the source's blue sky mask preserves
	// the mullions, balcony rail and distant castle in front of the storm.
	vec2 arch=vec2((UV.x-0.582)/0.130,min(UV.y-0.163,0.0)/0.205);
	float window=(1.0-smoothstep(0.97,1.0,length(arch)))*(1.0-smoothstep(0.240,0.246,UV.y));
	float sky=smoothstep(0.005,0.05,base.b-max(base.r,base.g))*smoothstep(0.12,0.24,base.b);
	// Include the nearly white cores of the baked strike; a chroma-only mask misses them.
	float strike_region=step(0.492,UV.x)*step(UV.x,0.579)*step(UV.y,0.24);
	sky=max(sky,strike_region*smoothstep(0.14,0.26,base.b));
	float machine=1.0-smoothstep(0.94,1.02,length((UV-vec2(0.697,0.188))/vec2(0.037,0.064)));
	float coil=step(0.620,UV.x)*step(UV.x,0.651)*smoothstep(0.162,0.18,UV.y);
	float pane=window*sky*(1.0-max(machine,coil));
	vec2 sky_uv=UV+sky_shift;
	float cloud=cloud_noise(sky_uv*vec2(19.0,27.0)+vec2(storm_clock*0.035,0.0));
	cloud=cloud*0.7+cloud_noise(sky_uv*vec2(43.0,55.0)+vec2(storm_clock*0.06,1.3))*0.3;
	// The plate contains a painted bolt and rain. Replace the sky's pixels,
	// rather than adding another storm on top of that permanent lightning.
	float moon=1.0-smoothstep(0.95,1.12,length((UV-vec2(0.609,0.078))/vec2(0.031,0.055)));
	vec3 sky_color=mix(vec3(0.045,0.085,0.17),vec3(0.13,0.22,0.36),cloud);
	color=mix(color,sky_color,pane*(1.0-moon));
	float rain=rain_layer(sky_uv,230.0,4.6)*0.24+rain_layer(sky_uv+vec2(0.173,0.0),360.0,6.2)*0.15;
	// A jagged fork appears with each flash, behind the window structure.
	float bolt_x=0.552+sin(UV.y*145.0)*0.006+sin(UV.y*370.0)*0.002;
	float bolt=(1.0-smoothstep(0.0008,0.003,abs(UV.x-bolt_x)))*step(0.025,UV.y)*step(UV.y,0.205);
	float fork_x=bolt_x+(UV.y-0.105)*0.45;
	float fork=(1.0-smoothstep(0.0005,0.0018,abs(UV.x-fork_x)))*step(0.105,UV.y)*step(UV.y,0.19);
	color+=vec3(0.36,0.52,0.72)*pane*rain;
	color+=vec3(0.55,0.71,1.0)*pane*flash*(0.48+max(bolt,fork)*1.8);
	// The flash spills softly onto the stone and the wet floor below the window.
	color+=vec3(0.23,0.34,0.57)*flash*surface*pool(UV,vec2(0.58,0.29),vec2(0.36,0.45))*0.16;
	if(!foreground_only) {
		vec2 p=UV*TUBE_DESIGN;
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
	float mask=1.0;
	if(foreground_only) {
		float left=step(UV.x,0.435)*step(mix(0.68,0.89,smoothstep(0.0,0.44,UV.x)),UV.y);
		float right=step(0.695,UV.x)*step(0.79-0.12*(UV.x-0.695),UV.y);
		mask=max(left,right);
	}
	COLOR=vec4(color,base.a*mask);
}
