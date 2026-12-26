shader_type spatial;
// What comes up on the snails' roads (Ochre's vision "The first roads"): each one grows out of the
// sand, holds a bud, and opens in its own second.
//   INSTANCE_CUSTOM = the second it opens, its own dice (0 .. 1), -, -
//   COLOR = the colour of its petals (sRGB)
//   UV.x = 0 stem and leaves, 1 petal, 2 heart; UV.y = how far up the stem, or out along the petal
//   UV2 = which way a petal points (x, z)
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float now = 0.0;
uniform vec3 green : source_color = vec3(0.34, 0.46, 0.2);
uniform vec3 heart : source_color = vec3(0.98, 0.76, 0.3);
uniform float through = 0.6;   // the low sun behind the petals

varying float kind;
varying float along;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float grow = smoothstep(-2.6, 0.1, age);
	float open = smoothstep(0.0, 1.5, age);
	kind = UV.x;
	along = UV.y;
	vec3 p = VERTEX;
	if (kind > 0.5 && kind < 1.5) {
		float a = mix(0.08, 1.12, open);
		vec3 d = vec3(UV2.x, 0.0, UV2.y);
		p += (d * sin(a) + vec3(0.0, cos(a), 0.0)) * along * mix(0.17, 0.31, open);
		NORMAL = normalize(vec3(0.0, sin(a), 0.0) - d * cos(a));
	}
	p.x += 0.05 * sin(now * 1.3 + INSTANCE_CUSTOM.y * 6.283) * p.y * p.y;
	VERTEX = p * max(grow, 0.001);
}

void fragment() {
	vec3 c = green * (0.55 + 0.6 * along);
	if (kind > 1.5) {
		c = heart;
	} else if (kind > 0.5) {
		c = pow(COLOR.rgb, vec3(2.2)) * mix(0.72, 1.1, along);
	}
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.15;
	BACKLIGHT = c * through;
}
