shader_type spatial;
render_mode unshaded, cull_front;
void vertex() { VERTEX += NORMAL*0.018; }
void fragment() { ALBEDO = vec3(0.003); }
