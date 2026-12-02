shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.85;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal_view = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	clip.xy += normalize(normal_view.xy + vec2(0.00001)) * width * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}
void fragment() { ALBEDO = vec3(0.035, 0.018, 0.018); }
