shader_type spatial;
// Lumi's curved faceplate. Coordinates are local to the visor in aurora.glb.
// Fold the display at the bridge to sample one eye per pixel, including in the Locker.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 eye_color : source_color = vec4(0.25, 0.886, 0.94, 1.0);
uniform float energy = 4.0;
uniform vec2 look = vec2(0.0);
uniform float happy : hint_range(0.0, 1.0) = 0.0;
uniform float smile : hint_range(0.0, 1.0) = 0.0;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float wink : hint_range(0.0, 1.0) = 0.0;
// Pressing a bale (player/lumi_squeeze.gd): one eye shut, then the dreamy face and its breath out.
uniform float strain : hint_range(0.0, 1.0) = 0.0;
uniform float relief : hint_range(0.0, 1.0) = 0.0;
uniform float sigh : hint_range(0.0, 1.0) = 0.0;
uniform float half_width = 0.30;
uniform float half_height = 0.19;
uniform float eye_spacing = 0.71;
uniform float eye_radius = 0.55;
uniform float ring_inner = 0.7;
uniform vec2 gap_dir = vec2(-0.78, 0.62);
uniform int eye_shape = 0;

varying vec2 screen_at;
varying float front;

void vertex() {
	screen_at = VERTEX.xy / half_height;
	front = smoothstep(0.54, 0.8, -NORMAL.z);
}

// A round-ended stroke. Used for both the shut lid and the short smile.
float stroke(vec2 p, float width, float bow, float radius) {
	float x = clamp(p.x, -width, width);
	// Refine the nearest point along the tangent so the smile stays
	// the same width as the ends turn upwards.
	vec2 tangent = vec2(1.0, 2.0 * bow * x);
	vec2 offset = p - vec2(x, bow * x * x);
	x = clamp(x + dot(offset, tangent) / dot(tangent, tangent), -width, width);
	return length(p - vec2(x, bow * x * x)) - radius;
}

// A single tapered crescent, cut out towards the upper right. A rounded
// opening leaves room for one small catchlight floating in the glass.
float crescent(vec2 q, vec2 gap) {
	float outer = length(q) - 1.0;
	float inner = length(q - gap * 0.145) - ring_inner;
	float notch = length(q - gap * 0.92) - 0.31;
	float ease = max(0.16 - abs(inner - notch), 0.0);
	return max(outer, -min(inner, notch) + 1.56 * ease * ease);
}

void fragment() {
	vec2 p = screen_at - look * vec2(0.102, 0.068);
	float side = p.x < 0.0 ? -1.0 : 1.0;
	float lid = side < 0.0 ? max(blink, wink) : blink;
	float mood = eye_shape == 2 ? 1.0 : happy;
	// At a change of expression the first eye closes fully before the other shape opens.
	float opening = smoothstep(0.0, 1.0, abs(2.0 * mood - 1.0)) * (1.0 - lid);
	float act = max(strain, relief);
	opening = mix(opening, 1.0, step(0.5, act)) * smoothstep(0.0, 1.0, abs(2.0 * act - 1.0));
	vec2 local = (p - vec2(side * eye_spacing, 0.025)) / max(0.01, eye_radius);
	// A softened silhouette at play distance and enough resolution for the close-up.
	vec2 px = clamp(fwidth(screen_at) / max(eye_radius, 0.01), vec2(0.016), vec2(0.48));
	float aa = 0.53 * max(px.x, px.y);
	vec2 q = local;
	q.y /= max(0.11, opening);
	vec2 dot_at = vec2(-0.37, 0.43);
	float sd;
	float glint = 1.0 - step(0.5, max(mood, act));
	if (act > 0.5 && strain >= relief) {
		if (side < 0.0) {
			// Bearing down: this eye pressed shut ...
			sd = stroke(vec2(local.x, -local.y - 0.1), 0.72, 0.42 * opening, 0.15);
		} else {
			// ... and the other one narrowed.
			q = vec2(local.x, local.y / max(0.11, 0.8 * opening));
			sd = crescent(q, normalize(gap_dir));
			dot_at = normalize(gap_dir) * 0.66;
			glint = 1.0;
		}
	} else if (act > 0.5) {
		// Dreamy: the upper lids halfway down.
		sd = max(crescent(q, normalize(gap_dir)), q.y - 0.12);
	} else if (mood > 0.5) {
		// Rounded, upward arches like the smile on the concept sheet.
		sd = stroke(local - vec2(0.0, 0.46 * opening), 0.78, -1.23 * opening, 0.197);
	} else if (eye_shape == 1) {
		sd = length(q) - 0.91;
	} else if (eye_shape == 3) {
		sd = stroke(q, 0.58, 0.0, 0.39);
	} else if (eye_shape == 4) {
		vec2 h = vec2(abs(q.x), q.y);
		vec2 d = h - vec2(0.405, 0.375);
		sd = h.x + h.y > 0.78 ? length(d) - 0.575 : (h.x - h.y - 0.85) * 0.7071;
	} else {
		vec2 gap = normalize(gap_dir);
		sd = crescent(q, gap);
		dot_at = gap * 0.66;
	}
	// The closed lid is a single line, even for heart and ring eyes.
	float shut = 1.0 - smoothstep(0.12, 0.35, opening);
	float eye = mix(sd, stroke(local, 0.75, 0.08, 0.075), shut);
	float base = 1.0 - smoothstep(-aa, aa, eye);
	float light = eye_shape == 3 ? 0.0 : 1.0 - smoothstep(0.115 - aa, 0.115 + aa, length(q - dot_at));
	light *= smoothstep(0.36, 0.7, opening) * glint;
	float halo = exp(-5.8 * max(eye, 0.0)) * (1.0 - base);
	float grin = stroke(p + vec2(0.0, 0.455), 0.18, 1.89, mix(0.027, 0.036, relief));
	float mouth = (1.0 - smoothstep(-aa * 0.6, aa * 0.6, grin)) * max(smile * (1.0 - strain), 1.5 * relief) * (1.0 - sigh);
	// A crooked line while he strains, a small round "phew" as the air goes out.
	vec2 lips = p + vec2(0.0, 0.43);
	float crooked = stroke(lips - vec2(0.0, 0.32 * lips.x), 0.15, 0.0, 0.036);
	float phew = abs(length(lips * vec2(1.0, 0.85)) - 0.085) - 0.032;
	mouth += (1.0 - smoothstep(-aa * 0.6, aa * 0.6, crooked)) * strain * (1.0 - sigh) * 1.5;
	mouth += (1.0 - smoothstep(-aa * 0.6, aa * 0.6, phew)) * sigh * 1.6;
	vec3 tint = eye_color.rgb;
	vec3 centre = mix(tint, vec3(1.0), 0.17 * smoothstep(0.0, 0.18, -eye));
	vec3 display = centre * base * 0.257 + tint * (halo * 0.066 + mouth * 0.136);
	display += mix(tint, vec3(1.0), 0.76) * light * 0.44;
	display *= front * energy * step(0.0, eye_radius);

	// Soft window reflections follow the curve of the glass and slide as he nods.
	// Keep their brightest points outside the lit strokes.
	vec2 glass = vec2(screen_at.x * half_height / half_width, screen_at.y);
	vec3 ray = reflect(-VIEW, NORMAL);
	float band = glass.y - 0.68 + 0.19 * glass.x + 0.19 * ray.y;
	float sky = exp(-band * band * 51.0) * smoothstep(-0.8, 0.8, glass.x);
	float lip = glass.y + 0.76 - 0.1 * ray.y;
	float bounce = exp(-lip * lip * 138.0) * (1.0 - smoothstep(-0.8, 0.65, glass.x));
	float edge = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	vec3 sheen = vec3(0.088, 0.126, 0.152) * sky + vec3(0.104, 0.053, 0.026) * bounce;
	ALBEDO = vec3(0.005, 0.008, 0.011) + tint * base * 0.06;
	ROUGHNESS = 0.105;
	SPECULAR = 0.45;
	CLEARCOAT = 0.32;
	CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = display + sheen * front * (1.0 - base) + vec3(0.072, 0.087, 0.103) * edge;
}
