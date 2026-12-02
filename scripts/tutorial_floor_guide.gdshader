shader_type canvas_item;

uniform sampler2D guide : source_color, filter_linear, repeat_disable;

void fragment() {
	// Reveal the two original painted guides while keeping the landing area clear.
	float left = smoothstep(0.13, 0.16, UV.x) * (1.0 - smoothstep(0.34, 0.37, UV.x));
	float right = smoothstep(0.62, 0.645, UV.x) * (1.0 - smoothstep(0.925, 0.95, UV.x));
	float band = smoothstep(0.41, 0.44, UV.y) * (1.0 - smoothstep(0.724, 0.75, UV.y));
	COLOR = mix(texture(TEXTURE, UV), texture(guide, UV), (left + right) * band);
}
