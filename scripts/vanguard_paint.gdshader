shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 ink : source_color = vec4(.10,.065,.085,1.);
uniform vec4 shade : source_color;
uniform vec4 half_tone : source_color;
uniform vec4 pigment : source_color;
uniform vec4 glint : source_color;
uniform float key_x = .49;
uniform bool enamel = false;
uniform bool luminous = false;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// Screen X is reflected when the live viewport is composited.
	vec3 key = normalize(vec3(key_x,.78,.42));
	float light = dot(n,key);
	vec2 brush = UV * vec2(76.,42.);
	float dab = hash(floor(brush + vec2(floor(brush.y)*.39,0.)));
	float detail = 1. - smoothstep(.35,1.35,max(fwidth(brush.x), fwidth(brush.y)));
	float tone = light + (dab-.5)*.085*detail;
	vec3 paint = mix(shade.rgb,half_tone.rgb,smoothstep(-.19,-.09,tone));
	paint = mix(paint,pigment.rgb,smoothstep(.22,.30,tone));
	float shine = dot(n, normalize(key + normalize(VIEW)));
	paint = mix(paint,glint.rgb,smoothstep(.89,.925,shine));
	if (enamel && UV.y > .001) {
		// Inset shoulder and limb panels have clipped corners and recessed rivets.
		vec2 panel = vec2(fract(UV.x * 2.),UV.y);
		float edge = abs(panel.x-.5) + .20*max(0.,panel.y-.57);
		float seam = abs(edge-.32);
		float width = max(.011,fwidth(edge)*.7);
		float groove = (1.-smoothstep(width*.35,width*1.35,seam)) * smoothstep(.33,.40,panel.y)*(1.-smoothstep(.84,.90,panel.y));
		float stud = length(vec2((abs(panel.x-.5)-.255)*1.2,panel.y-.71));
		paint = mix(paint,ink.rgb,max(groove*.76,1.-smoothstep(.016,.034,stud)));
		float chip = step(.86,dab) * (1.-smoothstep(.012,.048,seam));
		paint = mix(paint,half_tone.rgb,chip*detail);
	}
	paint = mix(ink.rgb,paint,smoothstep(.035,.19,abs(dot(n,normalize(VIEW)))));
	if (luminous) {
		paint = mix(pigment.rgb,glint.rgb,smoothstep(.35,.86,dot(n,normalize(VIEW))));
	}
	ALBEDO = paint;
}
