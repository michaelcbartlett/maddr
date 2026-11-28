uniform int laser_count = 0;
uniform vec3 laser_positions[8];
uniform float laser_energies[8];
uniform vec4 laser_color : source_color = vec4(1.0,0.035,0.015,1.0);

vec3 laser_illumination(vec3 surface,vec3 n,vec3 base,vec3 view,float lens,float sheen,vec3 facing) {
	vec3 result=vec3(0.0);
	for (int i=0;i<8;i++) {
		if (i>=laser_count) { break; }
		vec3 delta=laser_positions[i]-surface;
		float distance_squared=dot(delta,delta);
		float reach=1.0-smoothstep(9.0,25.0,distance_squared);
		vec3 direction=normalize(delta+vec3(0.00001));
		float energy=laser_energies[i]*reach/(1.0+distance_squared*0.60);
		float diffuse=smoothstep(0.34,0.40,dot(n,direction));
		float gate=smoothstep(-0.05,0.35,dot(normalize(vec3(delta.x,0.00001,delta.z)),normalize(facing)));
		float specular=pow(max(dot(n,normalize(direction+view)),0.0),mix(24.0,65.0,lens));
		result+=laser_color.rgb*energy*(base*diffuse+specular*mix(sheen*diffuse,4.0*gate,lens));
	}
	return result;
}
