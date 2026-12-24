shader_type spatial;
// [ochre-finish] Still water of the finish film: the spring's pool, the pond on the pit's floor and the pools
// on the benches. It mirrors the film's own sky (the same colours the set gives the sky), so it
// takes the sundown. kind 0: a round pool, radius_m wide, own space. 1: the pond (UV.x 0 middle .. 1
// shore). 2: a bench's pools (UV = metres along the bench, across it; UV2 = metres from the stream, bench).
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx, shadows_disabled;
#include "res://story/finish/ochre_finish_lib.gdshaderinc"

uniform int kind = 0;
uniform float radius_m = 11.0;
uniform float clean = 1.0;
uniform float pools = 0.0;
uniform float time_s = 0.0;
uniform float still = 1.0;        // 1 calm .. 0 as the water wells up
uniform vec3 deep = vec3(0.012, 0.16, 0.17);
uniform vec3 shallow = vec3(0.12, 0.42, 0.36);
uniform vec3 mud = vec3(0.2, 0.135, 0.08);
uniform vec3 sky_low = vec3(0.8, 0.7, 0.55);
uniform vec3 sky_high = vec3(0.2, 0.4, 0.75);
uniform vec3 wall_col = vec3(0.3, 0.17, 0.1);
uniform float wall_up = 0.2;      // how high (sine) the pit's walls stand in the mirror
uniform vec3 sun_a = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_b = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_a_col = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_b_col = vec3(1.0, 0.55, 0.3);
uniform float mirror = 0.8;
uniform float turn = 0.75;        // how steep (sine) the mirror turns from the low sky to the high
uniform float gloss = 0.12;       // how much sky it shows even seen from above (more at sundown)
varying vec3 wpos;
varying vec3 lpos;

float waves(vec2 p) {
	float t = time_s;
	float a = vn(p * 0.55 + vec2(t * 0.22, t * 0.13)) * 0.55;
	a += vn(p * 1.5 - vec2(t * 0.3, -t * 0.21)) * 0.28;
	a += vn(p * 3.7 + vec2(-t * 0.5, t * 0.42)) * 0.12;
	return a;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}

void fragment() {
	vec2 p = wpos.xz;
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float fit = COLOR.r;
	float shore = 1.0;  // 0 at the bank .. 1 well inside
	float alpha = 1.0;
	if (kind == 0) {
		shore = smoothstep(0.0, 0.32, 1.0 - length(lpos.xz) / radius_m);
	} else if (kind == 1) {
		shore = smoothstep(0.0, 0.4, 1.0 - UV.x);
	} else {
		float pin = pool_in(UV.x, UV.y, UV2.y);
		float has = min(pin, pool_fill(pools, UV2.x, UV.x, UV.y, UV2.y) * 0.45);
		alpha = smoothstep(0.0, 0.22, has) * smoothstep(0.3, 0.7, fit);
		shore = smoothstep(0.0, 2.4, has);
	}
	float calm = smoothstep(25.0, 160.0, dist);
	float amp = mix(0.2, 0.03, calm) * mix(2.2, 1.0, still);
	float e = mix(0.12, 0.6, calm);
	float w0 = waves(p);
	vec3 nrm = normalize(vec3((w0 - waves(p + vec2(e, 0.0))) / e * amp, 1.0, (w0 - waves(p + vec2(0.0, e))) / e * amp));
	vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 r = reflect(-v, nrm);
	float up = clamp(max(r.y, 0.0) + 0.02, 0.0, 1.0);
	vec3 sky = mix(sky_low, sky_high, smoothstep(0.0, turn, up));
	float sa = max(dot(r, normalize(sun_a)), 0.0);
	float sb = max(dot(r, normalize(sun_b)), 0.0);
	sky += sun_a_col * (pow(sa, 14.0) * 0.35 + pow(sa, 420.0) * 5.0) + sun_b_col * (pow(sb, 14.0) * 0.18 + pow(sb, 420.0) * 2.6);
	float wall = 1.0 - smoothstep(wall_up * 0.45, wall_up * 1.5, up);
	sky = mix(sky, wall_col, wall);
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(v, nrm), 0.0, 1.0), 4.0);
	vec3 body = mix(shallow, deep, shore);
	body = mix(mud, body, smoothstep(0.0, 1.0, clean));
	ALBEDO = body;
	EMISSION = sky * mix(fres, 0.9, gloss) * mirror * mix(0.35, 1.0, clean) * alpha;
	ROUGHNESS = 0.3;
	SPECULAR = 0.05;
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALPHA = alpha * (kind == 2 ? 0.94 : mix(0.55, 0.96, max(shore, 1.0 - clean)));
}
