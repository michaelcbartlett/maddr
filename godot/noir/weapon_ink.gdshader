shader_type spatial;
render_mode unshaded, cull_back;
#include "res://noir/laser_ink.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.8,0.8,0.8,1.0);
uniform vec3 lamp_position = vec3(3.0,6.0,3.0);
uniform vec4 lamp_color : source_color = vec4(1.0,0.85,0.65,1.0);
uniform float lamp_energy = 1.4;
uniform vec3 flash_position = vec3(0.0);
uniform float flash_energy = 0.0;
uniform bool match_bearer_shadow = false;
uniform float bearer_visibility : hint_range(0.0,1.0) = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 normal=normalize(world_normal);
	vec3 delta=lamp_position-world_position;
	float n_dot_l=dot(normal,normalize(delta));
	float band=0.0;
	band=mix(band,0.42,smoothstep(0.18,0.21,n_dot_l));
	band=mix(band,0.95,smoothstep(0.58,0.61,n_dot_l));
	vec3 view=normalize(CAMERA_POSITION_WORLD-world_position);
	// Ink at grazing surfaces complements the geometric silhouette outline.
	float contour=smoothstep(0.08,0.18,max(dot(normal,view),0.0));
	float bearer_gate=match_bearer_shadow ? bearer_visibility : 1.0;
	float attenuation=1.0/(1.0+dot(delta,delta)*0.015);
	vec3 color=tint.rgb*band*lamp_color.rgb*lamp_energy*attenuation*bearer_gate;
	color*=contour;
	vec3 flash_delta=flash_position-world_position;
	float flash=flash_energy/(1.0+dot(flash_delta,flash_delta)*0.65);
	color+=tint.rgb*vec3(1.0,0.025,0.01)*flash*step(0.2,dot(normal,normalize(flash_delta)))*contour;
	color+=laser_illumination(world_position,normal,tint.rgb,view,0.0,0.02,vec3(0,0,1))*contour;
	ALBEDO=color;
}
