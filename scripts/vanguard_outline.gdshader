shader_type canvas_item;

uniform vec4 ink : source_color = vec4(.105,.063,.092,1.);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 body = texture(TEXTURE,UV);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 1.55;
	float edge = body.a;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * .78539816;
		edge = max(edge,texture(TEXTURE,UV + vec2(cos(angle),sin(angle))*step_uv).a);
	}
	COLOR = vec4(mix(ink.rgb,body.rgb,body.a/max(edge,.001)),edge) * tint;
}
