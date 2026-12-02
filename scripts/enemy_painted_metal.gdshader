shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 paint : source_color = vec4(0.8,0.7,0.5,1.0);
uniform float metal = 0.3;
uniform float surface_roughness = 0.55;
uniform float wear = 0.12;
uniform float furnace = 0.0;
varying vec3 detail_position;
float noise(vec3 p) { return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453); }
void vertex() { detail_position = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz)); }
void fragment() {
	float grain = noise(floor(detail_position*145.0));
	float scratches = step(0.975,noise(floor(detail_position*vec3(42.0,330.0,42.0))));
	vec3 pigment = paint.rgb * (1.0-wear*grain);
	pigment = mix(pigment,vec3(0.17,0.09,0.04),scratches*wear*1.4);
	ALBEDO = pigment;
	METALLIC = metal;
	ROUGHNESS = surface_roughness;
	EMISSION = paint.rgb * furnace;
}
