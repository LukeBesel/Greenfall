shader_type spatial;
// What grows in "The green winter": beans on their strings, sunflowers, lettuces and seedlings. Every point is
// kept as its way off the stem and the moment the plant has climbed that far; so one number, how grown the plant
// is, makes it climb, open its leaves and flower. The keeper's lantern goes along the beds towards -z, and
// behind it the plants are the taller for it.
//   VERTEX off the stem   UV2 = (how far up the stem 0..1, how long it takes to open)   COLOR its paint, a: open to the light
//   INSTANCE_CUSTOM = height (m), how far it winds round its string (m), turns, seed
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float now = 0.0;
uniform float before = 0.1;     // how grown the plants are where the lantern has not been yet ...
uniform float after = 0.3;      // ... and where it has
uniform float lamp_z = 0.0;     // how far it has come, metres
uniform float shine = 0.55;     // how much light a leaf lets through

varying float fresh;

vec3 stem(float u, vec4 plant) {
	float a = u * plant.z * 6.2832 + plant.w * 6.2832;
	float wide = plant.y * smoothstep(0.0, 0.08, u);
	return vec3(cos(a) * wide, u * plant.x, sin(a) * wide);
}

void vertex() {
	vec4 plant = INSTANCE_CUSTOM;
	float z = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z;
	float grown = mix(before, after, smoothstep(-0.5, 1.9, z - lamp_z + (plant.w - 0.5) * 0.7));
	grown = clamp(grown * (0.9 + 0.2 * fract(plant.w * 7.3)), 0.0, 1.0);
	float open = smoothstep(UV2.x, UV2.x + UV2.y, grown);
	open *= 1.0 + 0.12 * sin(open * 3.1416);
	fresh = 1.0 - smoothstep(UV2.x + 0.1, UV2.x + 0.45, grown);
	vec3 p = stem(min(UV2.x, grown), plant) + VERTEX * open;
	float loose = length(VERTEX.xz);
	p.xz += vec2(sin(now * 0.9 + plant.w * 40.0 + p.y * 3.0), cos(now * 0.7 + plant.w * 23.0 + p.y * 2.0)) * loose * 0.05;
	VERTEX = p;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float rib = abs(fract(UV.y * 5.0 + abs(UV.x - 0.5) * 1.6) - 0.5) * 2.0;
	c *= 0.86 + 0.24 * smoothstep(0.15, 0.6, rib);
	float leaf = step(c.r, c.g);
	c = mix(c, c * vec3(1.5, 1.35, 0.8), fresh * 0.6 * leaf);
	c *= mix(0.45, 1.0, COLOR.a);
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = c * shine * vec3(1.05, 1.1, 0.6);
}
