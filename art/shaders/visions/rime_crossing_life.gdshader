shader_type spatial;
// The big swimmer and the small ones of "The slow crossing" (story/visions/rime_crossing.gd): fur,
// moss, snow. Everything stands a second time on its head under the water, which shows it as a mirror.
//   COLOR.rgb paint (sRGB)   COLOR.a 0 deep in the coat .. 1 at its tips   UV.x how far wind moves it
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float side = 1.0;                       // -1 the copy under the water
uniform float water_y = 4000.0;                 // the water, in the world
uniform bool cut = true;                        // swims: nothing of it is drawn below the water
uniform float turn = 0.0;                       // the neck, to its left
uniform float bow = 0.0;                        // the neck, down
uniform vec3 neck = vec3(0.0, 0.5, 3.6);        // where the neck turns, and
uniform vec2 neck_z = vec2(2.6, 6.0);           // from where to where along the body it bends
uniform float grain = 9.0;                      // strands to a metre
uniform float wet = 0.0;                        // the coat is wet this far above the water, in metres
uniform float rim = 0.35;
uniform float now = 0.0;
varying vec3 op;
varying vec3 wp;

vec3 bend(vec3 v, float k) {
	float b = bow * k;
	float a = turn * k;
	v = vec3(v.x, cos(b) * v.y - sin(b) * v.z, sin(b) * v.y + cos(b) * v.z);
	return vec3(cos(a) * v.x + sin(a) * v.z, v.y, -sin(a) * v.x + cos(a) * v.z);
}

void vertex() {
	op = VERTEX;
	float k = smoothstep(neck_z.x, neck_z.y, VERTEX.z);
	VERTEX.x += UV.x * (0.7 * sin(now * 1.1 + VERTEX.z * 1.3) + 0.3 * sin(now * 2.3 + VERTEX.x * 5.0));
	if (k > 0.0) {
		VERTEX = neck + bend(VERTEX - neck, k);
		NORMAL = bend(NORMAL, k);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float over = (wp.y - water_y) * side;
	if (cut && over < 0.0) {
		discard;
	}
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	if (side < 0.0) {  // lit as if it stood upright: a mirror shows the same light
		vec3 w = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		n = (VIEW_MATRIX * vec4(w.x, -w.y, w.z, 0.0)).xyz;
	}
	NORMAL = n;
	float f = vn3(op * grain * vec3(1.0, 0.45, 0.8)) * 0.6 + vn3(op * grain * vec3(2.3, 1.1, 1.9)) * 0.4;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.62 + 0.76 * f) * mix(0.42, 1.0, COLOR.a);
	float w = wet > 0.0 ? 1.0 - smoothstep(wet * 0.45, wet, over + (f - 0.5) * 0.12) : 0.0;
	ALBEDO = c * mix(1.0, 0.4, w);
	ROUGHNESS = mix(0.95, 0.38, w);
	SPECULAR = mix(0.1, 0.5, w);
	BACKLIGHT = c * 0.5 * COLOR.a;
	EMISSION = c * pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0) * rim * COLOR.a;
}
