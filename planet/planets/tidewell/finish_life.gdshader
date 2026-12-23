shader_type spatial;
// [tw-finish] Everything that grows in the finish set (meshes: finish_meshes.gd): corals, sponges, grass and
// kelp under the water, the mangroves over it. COLOR = tip (1 at the ends), shade, pattern (0 plain, 0.5
// polyps, 1 brain folds), sway. CUSTOM0 = a leaf's stalk end and 1 for a leaf. Each one's own colour and a
// random number come in INSTANCE_CUSTOM. Reef life is bare and grey with silt until the wave of colour
// reaches it (wake_r); what is soft grows up out of the bed then.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

uniform float soft = 0.0;       // 1: grows up when it wakes (grass, kelp, anemones)
uniform float leaf_k = 1.0;     // how far the leaves are out
uniform float tree = 0.0;       // 1: a mangrove (lives over the water, wakes with the tide, not the reef)
uniform float alive = 1.0;      // a tree's own colour, 0 dead wood
uniform float sway_m = 0.3;
uniform float warm = 0.0;       // lamplight on the trees at dusk

varying vec3 wpos;
varying vec3 lpos;
varying vec3 body;
varying float leaf;
varying float wake;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	leaf = CUSTOM0.w;
	body = INSTANCE_CUSTOM.rgb;
	wake = tree > 0.5 ? alive : smoothstep(-1.0, 3.5, wake_r - distance(o.xz, wake_at) + INSTANCE_CUSTOM.a * 2.0);
	p = mix(p, mix(CUSTOM0.xyz, p, smoothstep(0.0, 1.0, leaf_k * 1.5 - 0.5 * INSTANCE_CUSTOM.a)), leaf);
	if (soft > 0.5) {
		p *= vec3(mix(0.25, 1.0, wake), mix(0.02, 1.0, wake), mix(0.25, 1.0, wake));
	}
	lpos = p;
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	float t = clock * 0.8 + o.x * 0.35 + o.z * 0.22;
	w.xz += vec2(sin(t + p.y * 0.55) + 0.35 * sin(t * 2.3 + p.y * 1.4), 0.7 * cos(t * 0.83 + p.y * 0.5)) * COLOR.a * sway_m;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD - wpos;
	float dist = length(cam);
	vec3 nrm = NORMAL;
	float near = 1.0 - smoothstep(5.0, 16.0, dist);
	float grain = vnoise3(lpos * 9.0);
	vec3 alb = mix(body * (0.55 + 0.6 * COLOR.g), mix(body, vec3(1.0, 0.96, 0.88), 0.62), COLOR.r * COLOR.r);
	if (COLOR.b > 0.75) {  // folds, like a brain's
		float f = abs(sin((vnoise3(lpos * 5.0) * 2.0 + vnoise3(lpos * 11.0) * 0.5) * 9.0));
		alb *= mix(1.0, mix(0.66, 1.16, smoothstep(0.05, 0.75, f)), 0.35 + 0.65 * near);
	} else if (COLOR.b > 0.25) {
		float dots = smoothstep(0.35, 0.8, vnoise3(lpos * 42.0));
		alb *= mix(1.0, 0.74 + 0.6 * dots, near) * (0.85 + 0.3 * grain);
	} else {
		alb *= 0.82 + 0.36 * grain;
	}
	float d_wake = smoothstep(-2.0, 1.5, wake_r - distance(wpos.xz, wake_at));
	float k = tree > 0.5 ? alive : d_wake;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	vec3 dead = mix(vec3(0.085, 0.078, 0.06), vec3(0.19, 0.175, 0.14), clamp(wn.y * 0.6 + 0.4, 0.0, 1.0)) * (0.6 + 0.8 * grain);
	if (tree > 0.5) {
		dead = vec3(0.21, 0.19, 0.165) * (0.6 + 0.8 * grain);
		alb = mix(vec3(0.30, 0.225, 0.165) * (0.6 + 0.8 * vnoise3(lpos * vec3(14.0, 3.0, 14.0))), alb, leaf);
		alb = mix(alb, vec3(0.06, 0.07, 0.04), (1.0 - leaf) * smoothstep(0.45, 0.05, wpos.y));  // weed up to the tide mark
	}
	alb = mix(dead, alb, k);
	vec3 tint = sunk(wpos.y);
	alb *= mix(tint, tint * tint, 1.0 - under);
	float net = 0.0;
	if (wpos.y < -0.05) {
		vec2 at = wpos.xz + sun_dir.xz / max(sun_dir.y, 0.3) * wpos.y;
		net = caustic(at) * exp(wpos.y * 0.10) * clamp(wn.y * 0.8 + 0.25, 0.0, 1.0) * (mood.y + 0.06 * mood.z) * mix(1.0, under_clean, under);
	}
	// Living colour holds its own a little against the blue of the deep.
	vec3 glow = alb * net * 0.9 + alb * k * (1.0 - tree) * 0.22 * mood.y;
	glow += alb * leaf * tree * max(0.0, dot(-cam / dist, sun_dir)) * mood.y * 0.5;  // sun through the leaves
	glow += alb * vec3(1.0, 0.62, 0.30) * warm * exp(-max(wpos.y - 0.6, 0.0) * 0.28) * (0.35 + 0.65 * clamp(0.5 - 0.5 * wn.x, 0.0, 1.0));
	float f;
	vec3 air;
	if (under > 0.5) {
		f = water_haze(dist);
		air = water_col(-cam / dist);
	} else {
		f = 1.0 - exp(-dist * mix(0.0016, 0.0065, mood.x));
		air = sky_col(normalize(vec3(-cam.x, 0.02, -cam.z)), 0.0);
	}
	ALBEDO = alb * (1.0 - f);
	EMISSION = glow * (1.0 - f) + air * f;
	ROUGHNESS = mix(0.85, 0.5, leaf);
	SPECULAR = mix(0.2, 0.4, leaf) * (1.0 - f);
	NORMAL = nrm;
	if (tree < 0.5 && soft < 0.5) {
		vec3 b = vec3(vnoise3(lpos * 26.0) - 0.5, vnoise3(lpos * 26.0 + 9.0) - 0.5, vnoise3(lpos * 26.0 + 21.0) - 0.5);
		NORMAL = normalize(NORMAL + b * 0.55 * near);
	}
}
