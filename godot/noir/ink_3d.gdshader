shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://noir/laser_ink.gdshaderinc"
uniform sampler2D albedo_map : source_color, filter_linear;
uniform sampler2D normal_map : hint_normal, filter_linear;
uniform sampler2D lens_mask : hint_default_black, filter_linear;
uniform sampler2D lens_normals : hint_normal, filter_linear;
uniform sampler2D forearm_cutout : hint_default_black, filter_nearest;
uniform vec2 uv_scale = vec2(1.0);
uniform bool textured = false;
uniform bool mapped_normals = false;
uniform vec4 status_tint : source_color = vec4(1.0);
uniform float status_amount : hint_range(0.0,1.0) = 0.0;
uniform float hit_flash : hint_range(0.0,1.0) = 0.0;
uniform bool glass = false;
uniform bool flipped = false;
uniform vec4 tint : source_color = vec4(0.5,0.5,0.5,1.0);
uniform vec3 lamp_position = vec3(3.0,5.0,3.0);
uniform vec4 lamp_color : source_color = vec4(1.0,0.85,0.65,1.0);
uniform vec3 head_facing = vec3(1.0,0.0,1.0);
uniform float lamp_energy = 1.4;
uniform float sheen = 0.02;
uniform float shadow_floor : hint_range(0.0,0.1) = 0.025;
uniform float ink_edge_width : hint_range(0.001,0.15) = 0.09;
uniform vec3 flash_position = vec3(0.0);
uniform float flash_energy = 0.0;
uniform float waist_lean = 0.0;
uniform float chuckle = 0.0;
uniform float waist_local_y = -0.275;
uniform float upper_card_depth_scale = 1.0;
uniform float hand_tilt_angle = 0.0;
uniform vec2 hand_tilt_pivot = vec2(0.5);
uniform bool animated_lower_body = false;
uniform sampler2D lower_body_albedo : source_color, filter_linear;
uniform sampler2D lower_body_normals : hint_normal, filter_linear;
uniform bool stable_turn_lighting = false;
uniform sampler2D resting_normal_a : hint_normal, filter_linear;
uniform sampler2D resting_normal_b : hint_normal, filter_linear;
uniform float resting_normal_blend = 0.0;
uniform float resting_normal_y_limit = 1.0;
varying vec3 world_position;
varying vec3 world_normal;
varying mat3 mapped_basis;
varying float waist_bend;
varying vec2 impostor_uv;
varying float impostor_depth;

void vertex() {
	// A small additive head/shoulder chuckle leaves the gripping hand and
	// locomotion untouched; the existing illustration and lens masks move together.
	VERTEX.y+=chuckle*.10*smoothstep(.40,1.15,VERTEX.y);
	waist_bend=smoothstep(waist_local_y-0.1,waist_local_y+0.1,VERTEX.y)*atan(waist_lean);
	VERTEX.x+=waist_lean*max(VERTEX.y-waist_local_y,0.0);
	float depth=1.0;
	// Impostor layering must leave the boots on the actual ground plane.
	// Move only upper-body vertices along their camera rays; projection stays
	// fixed while the modular gun gets room in front of the illustrated torso.
	if (upper_card_depth_scale>1.0) {
		depth=mix(1.0,upper_card_depth_scale,smoothstep(-1.3,-0.5,VERTEX.y));
		vec3 original=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
		vec3 shifted=CAMERA_POSITION_WORLD+(original-CAMERA_POSITION_WORLD)*depth;
		VERTEX=(inverse(MODEL_MATRIX)*vec4(shifted,1.0)).xyz;
	}
	// Cancel the extra perspective interpolation introduced by depth layering.
	impostor_uv=UV*depth;impostor_depth=depth;
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	mapped_basis=mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec2 uv = (impostor_uv/impostor_depth)*uv_scale;
	float tilt_c=cos(hand_tilt_angle);float tilt_s=sin(hand_tilt_angle);
	uv=mat2(vec2(tilt_c,-tilt_s),vec2(tilt_s,tilt_c))*(uv-hand_tilt_pivot)+hand_tilt_pivot;
	if (flipped) { uv.x = 1.0-uv.x; }
	// Keep the resting off-hand from the locomotion sheet out of the shove.
	// Only the visible shins/boots below the coat join the moving gait.
	bool use_lower = animated_lower_body && uv.y>=0.80;
	vec4 base = textured ? (use_lower ? texture(lower_body_albedo,uv) : texture(albedo_map,uv)) : tint;
	if (base.a < 0.3) { discard; }
	base.rgb=mix(base.rgb,base.rgb*status_tint.rgb,status_amount);
	if (texture(forearm_cutout,uv).r>0.5) { discard; }
	vec3 n = normalize(world_normal);
	vec3 reference_a=vec3(0.0,0.0,1.0);vec3 reference_b=reference_a;
	float reference_coverage=0.0;
	float lens = glass ? texture(lens_mask,uv).r : 0.0;
	if (mapped_normals) {
		n = (use_lower ? texture(lower_body_normals,uv).rgb : texture(normal_map,uv).rgb)*2.0-1.0;
		if (stable_turn_lighting && !use_lower && uv.y<resting_normal_y_limit) {
			vec4 a=texture(resting_normal_a,uv);vec4 b=texture(resting_normal_b,uv);
			// Independent MoGe estimates can otherwise brighten the entire actor
			// mid-pivot. Anchor shared body coverage to the resting pose normals.
			vec3 resting=normalize(mix(a.rgb*2.0-1.0,b.rgb*2.0-1.0,resting_normal_blend));
			reference_a=a.rgb*2.0-1.0;reference_b=b.rgb*2.0-1.0;reference_coverage=min(a.a,b.a);
			n=mix(n,resting,reference_coverage);
		}
		if (lens > 0.01) { n = mix(n,texture(lens_normals,uv).rgb*2.0-1.0,lens); }
		if (flipped) { n.x = -n.x; }
		if (flipped) { reference_a.x=-reference_a.x;reference_b.x=-reference_b.x; }
		n = normalize(mapped_basis*n);
		reference_a=normalize(mapped_basis*reference_a);reference_b=normalize(mapped_basis*reference_b);
	}
	float bend_c=cos(waist_bend);float bend_s=sin(waist_bend);
	n.xy=mat2(vec2(bend_c,-bend_s),vec2(bend_s,bend_c))*n.xy;
	reference_a.xy=mat2(vec2(bend_c,-bend_s),vec2(bend_s,bend_c))*reference_a.xy;
	reference_b.xy=mat2(vec2(bend_c,-bend_s),vec2(bend_s,bend_c))*reference_b.xy;
	vec3 delta = lamp_position-world_position;
	vec3 l = normalize(delta);
	float incidence = dot(n,l);
	// Interpolate incidence, not normalized normals: normalization can create
	// an intermediate light peak brighter than either resting direction.
	float resting_incidence=mix(dot(reference_a,l),dot(reference_b,l),resting_normal_blend);
	incidence=mix(incidence,resting_incidence,reference_coverage*(1.0-lens));
	float lit = smoothstep(0.385-ink_edge_width*0.5,0.385+ink_edge_width*0.5,incidence);
	float attenuation = 1.0/(1.0+dot(delta,delta)*0.015);
	vec3 view = normalize(CAMERA_POSITION_WORLD-world_position);
	vec3 half_vector = normalize(l+view);
	float head_gate = smoothstep(-0.05,0.35,dot(normalize(vec3(delta.x,0.0,delta.z)),normalize(head_facing)));
	float spec = pow(max(dot(n,half_vector),0.0),mix(24.0,65.0,lens));
	float spec_strength = mix(sheen,4.0*head_gate,lens);
	vec3 light = lamp_color.rgb*lamp_energy*attenuation;
	// Glass retains a reflected highlight while unlit cloth can disappear
	// completely into the ink silhouette.
	float reflected_light = mix(lit,1.0,lens);
	vec3 result = base.rgb*(vec3(shadow_floor)+light*lit)+light*spec*spec_strength*reflected_light;
	vec3 fl = flash_position-world_position;
	float flash_atten = flash_energy/(1.0+dot(fl,fl)*0.65);
	float flash_diffuse = smoothstep(0.30,0.42,dot(n,normalize(fl)));
	float flash_gate = smoothstep(-0.05,0.35,dot(normalize(vec3(fl.x,0.0,fl.z)),normalize(head_facing)));
	float flash_spec = pow(max(dot(n,normalize(normalize(fl)+view)),0.0),45.0)*lens*flash_gate*3.0;
	result += vec3(1.0,0.035,0.02)*flash_atten*(base.rgb*flash_diffuse+flash_spec);
	result += laser_illumination(world_position,n,base.rgb,view,lens,sheen,head_facing);
	ALBEDO = mix(result,vec3(1.0),hit_flash*.8);
}
