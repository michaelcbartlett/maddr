shader_type canvas_item;
uniform vec2 world_size=vec2(3200.0,2200.0);
uniform vec2 rose_center=vec2(1600.0,1260.0);
uniform vec2 ceiling_lamps[8];
uniform int ceiling_lamp_count=0;
uniform vec4 fixture_tint : source_color = vec4(1.0,0.90,0.73,1.0);
uniform float fixture_power=0.8;
uniform vec4 stone_tint : source_color = vec4(0.87,0.85,0.80,1.0);
uniform vec4 inlay_tint : source_color = vec4(0.26,0.33,0.30,1.0);
uniform vec2 inlay_layout = vec2(410.0, 920.0);
uniform float preview_clock=0.0;
uniform vec4 wet_rays[16];
uniform vec4 wet_ray_colors[16];
uniform int wet_ray_count=0;
uniform vec4 wet_glow_points[8];
uniform vec4 wet_glow_colors[8];
uniform int wet_glow_count=0;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
float line(float d,float width){return 1.0-smoothstep(width,width+1.0,abs(d));}
void fragment(){
	vec2 w=UV*world_size;
	vec2 slab=floor(w/96.0), f=fract(w/96.0);
	float stone=noise(w*0.011)+noise(w*0.032)*0.35;
	float vein=pow(1.0-abs(sin(w.x*0.014+w.y*0.009+stone*5.0)),36.0);
	float hairline=pow(1.0-abs(sin(w.x*0.026-w.y*0.016+stone*3.0)),28.0);
	vec3 color=stone_tint.rgb * (0.87+0.13*hash(slab));
	color-=vec3(0.05,0.047,0.037)*vein+vec3(0.022)*hairline;
	float grout=1.0-smoothstep(0.003,0.012,min(min(f.x,1.0-f.x),min(f.y,1.0-f.y)));
	color=mix(color,vec3(0.41,0.40,0.36),grout*0.32);
	float border=min(min(w.x,world_size.x-w.x),min(w.y,world_size.y-w.y));
	float oak=1.0-smoothstep(70.0,74.0,border);
	float grain=sin(w.y*0.29+noise(vec2(w.x*0.05,w.y*0.006))*9.0)*0.5+0.5;
	vec3 wood=mix(vec3(0.20,0.105,0.05),vec3(0.40,0.24,0.115),grain*0.5+0.25);
	wood*=0.86+0.14*sin(w.x*0.09);
	color=mix(color,wood,oak);
	float brass=line(border-81.0,1.6)+line(border-91.0,0.7);
	color=mix(color,vec3(0.62,0.46,0.20),clamp(brass,0.0,1.0));
	// Brass-inlaid marble panels frame the open floor and lead toward the vault.
	vec2 aisle=abs(w-vec2(world_size.x*0.5,rose_center.y));
	float offset=abs(aisle.x-inlay_layout.x);
	float band=(1.0-smoothstep(78.0,82.0,offset))*(1.0-smoothstep(inlay_layout.y,inlay_layout.y+6.0,aisle.y));
	color=mix(color,inlay_tint.rgb*(0.76+stone*0.14),band*0.44);
	float trim=(line(offset-69.0,1.0)+line(aisle.y-inlay_layout.y+11.0,1.0)*band)*step(aisle.y,inlay_layout.y);
	color=mix(color,vec3(0.64,0.50,0.28),min(trim,1.0)*0.65);
	vec2 center=w-rose_center;
	float radius=length(center);
	color=mix(color,inlay_tint.rgb,line(radius-155.0,6.0)*0.85);
	color=mix(color,vec3(0.63,0.49,0.25),line(radius-167.0,1.2));
	float angle=atan(center.y,center.x);
	// Alternating brass and green stone facets of the Northstar compass rose.
	float sector=0.78539816;
	float local_angle=mod(angle+sector*0.5,sector)-sector*0.5;
	float tip=mod(floor(angle/sector+0.5),2.0)<1.0?116.0:78.0;
	float edge=tip*31.0*sin(sector*0.5)/(31.0*sin(sector*0.5-abs(local_angle))+tip*sin(abs(local_angle)));
	vec3 facet=mix(vec3(0.26,0.34,0.31),vec3(0.70,0.55,0.32),step(0.0,local_angle));
	color=mix(color,facet,0.76*(1.0-smoothstep(edge-0.8,edge+0.8,radius)));
	color=mix(color,vec3(0.68,0.54,0.32),line(radius-134.0,0.8));
	// Soft rectangular ceiling reflections sit on the polished stone, rather than a moving shine sweep.
	for(int i=0;i<8;i++){
		if(i>=ceiling_lamp_count)break;
		vec2 at=ceiling_lamps[i]+vec2(0.0,30.0);
		vec2 d=(w-at)/vec2(105.0,32.0);
		float reflection=exp(-dot(d,d)*0.9);
		float bars=line(w.x-at.x-48.0,1.0)+line(w.x-at.x+48.0,1.0);
		color+=fixture_tint.rgb*0.18*fixture_power*reflection*(1.0-oak)*(1.0-bars*0.3);
	}
	for(int i=0;i<8;i++){
		if(i>=wet_glow_count)break;
		vec2 d=(w-wet_glow_points[i].xy)/wet_glow_points[i].zw;
		color+=wet_glow_colors[i].rgb*wet_glow_colors[i].a*exp(-dot(d,d))*0.38*(1.0-oak);
	}
	for(int i=0;i<16;i++){
		if(i>=wet_ray_count)break;
		vec2 a=wet_rays[i].xy+vec2(0,26), b=wet_rays[i].zw+vec2(0,26), ab=b-a;
		float t=clamp(dot(w-a,ab)/max(dot(ab,ab),0.01),0.0,1.0);
		float d=length(w-a-ab*t);
		color+=wet_ray_colors[i].rgb*wet_ray_colors[i].a*exp(-d*d/28.0)*0.32*(1.0-oak);
	}
	COLOR=vec4(color,1.0);
	NORMAL_MAP=vec3(0.5,0.5,1.0);
}
void light(){
	float diffuse=max(0.0,dot(NORMAL,LIGHT_DIRECTION));
	vec3 half_vector=normalize(LIGHT_DIRECTION+vec3(0.0,0.0,1.0));
	float specular=pow(max(0.0,dot(NORMAL,half_vector)),80.0)*0.24;
	vec3 lamp=LIGHT_COLOR.rgb*LIGHT_COLOR.a*LIGHT_ENERGY;
	LIGHT=vec4(COLOR.rgb*lamp*diffuse+lamp*specular,LIGHT_COLOR.a);
}
