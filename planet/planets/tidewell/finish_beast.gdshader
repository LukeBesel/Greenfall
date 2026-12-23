shader_type spatial;
// [tw-finish] What swims in the finish set: the schools, the turtle, the longback. The rig is the fauna's own
// (art/shaders/fauna.gdshader: CUSTOM0 = pivot and part), lit by the set's water. INSTANCE_CUSTOM = stroke
// phase, stroke size, colour index, and how much of it is there (fish come in out of the blue).
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

uniform vec3 coats[4];
uniform float shine = 0.5;
uniform float hide = 0.0;  // 1: the longback's skin: pale below, freckled, light running over its back

varying vec3 wpos;
varying vec3 tint;
varying vec3 lpos;

vec3 rot_x(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z); }
vec3 rot_y(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z); }
vec3 rot_z(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z); }

void vertex() {
	lpos = VERTEX;
	vec3 piv = CUSTOM0.xyz;
	int part = int(CUSTOM0.w + 0.5);
	float ph = INSTANCE_CUSTOM.x;
	float gait = INSTANCE_CUSTOM.y;
	vec3 p = VERTEX - piv;
	vec3 n = NORMAL;
	if (part == 7 || part == 8) {         // a flipper: down and back, up and forward, its tip late
		float side = part == 7 ? -1.0 : 1.0;
		float reach = abs(p.x);
		float a = (sin(ph - reach * 0.9) * 0.85 - 0.08) * gait * side;
		p = rot_x(p, -cos(ph - 0.3) * gait * 0.35);
		n = rot_x(n, -cos(ph - 0.3) * gait * 0.35);
		p = rot_z(p, a);
		n = rot_z(n, a);
		p.z += (cos(ph) * 0.18 + 0.05) * reach * gait;
	} else if (part >= 1 && part <= 4) {
		float a = sin(ph * 0.5 + (part == 3 ? 1.2 : 0.0)) * gait * 0.35;
		p = rot_y(p, a);
	} else if (part == 12) {              // the longback's tail
		float a = sin(ph) * gait;
		p = rot_x(p, a);
		n = rot_x(n, a);
	} else if (part == 9) {               // a fish: the wave runs back along it
		float z = p.z + 0.5;
		p.x += sin(ph - z * 5.0) * gait * z * z * 0.16;
	}
	VERTEX = (p + piv) * INSTANCE_CUSTOM.w;
	NORMAL = normalize(n);
	tint = coats[clamp(int(INSTANCE_CUSTOM.z + 0.5), 0, 3)];
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD - wpos;
	float dist = length(cam);
	vec3 alb = pow(COLOR.rgb * mix(vec3(1.0), tint, UV.x), vec3(2.2));
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (hide > 0.5) {
		float pale = smoothstep(0.10, -0.45, wn.y + (vnoise(lpos.xz * 3.0) - 0.5) * 0.4);
		alb = mix(alb, vec3(0.62, 0.68, 0.66) * (0.84 + 0.16 * sin(lpos.x * 34.0)), pale * 0.8);
		alb *= 0.80 + 0.36 * vnoise3(lpos * 2.2);
		alb += vec3(0.16, 0.20, 0.21) * smoothstep(0.80, 0.90, vnoise3(lpos * 7.0)) * (1.0 - pale);
	}
	vec3 deep = sunk(wpos.y);
	alb *= deep;
	float net = caustic(wpos.xz + sun_dir.xz / max(sun_dir.y, 0.3) * wpos.y) * clamp(wn.y, 0.0, 1.0) * mood.y * under_clean;
	float f = under > 0.5 ? water_haze(dist) : 0.0;
	ALBEDO = alb * (1.0 - f);
	EMISSION = (alb * net * (0.9 + 1.6 * hide) + alb * 0.14 * (1.0 - 0.4 * wn.y)) * (1.0 - f) + water_col(-cam / dist) * f;
	ROUGHNESS = mix(0.7, 0.28, shine * UV.y);
	SPECULAR = 0.5 * (1.0 - f);
	METALLIC = 0.0;
}
