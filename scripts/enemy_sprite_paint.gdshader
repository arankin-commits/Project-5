shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 art = texture(TEXTURE,UV);
	float luma = dot(art.rgb,vec3(.299,.587,.114));
	vec3 dark = art.rgb*.68+vec3(.048,.018,.045);
	vec3 light = art.rgb*vec3(1.08,.94,.83)+vec3(.036,.012,.0);
	vec3 paint = mix(dark,light,smoothstep(.18,.65,luma));
	// Trace existing boundaries inside the sprite, including internal plate edges.
	vec4 above = texture(TEXTURE,UV-TEXTURE_PIXEL_SIZE*vec2(.8,1.));
	float edge = max(1.-above.a,smoothstep(.16,.38,dot(above.rgb-art.rgb,vec3(.299,.587,.114))));
	COLOR = vec4(mix(paint,vec3(.105,.064,.088),edge*.52),art.a)*tint;
}
