shader_type spatial;
// The mirrors in Ochre's vision "Tea by sunlight": they show the vision's own sky, without a second
// camera. The suns' discs are left out of it, so nothing ever flashes while a mirror turns.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/vision_noise.gdshaderinc"
#include "res://art/shaders/vision_sky.gdshaderinc"

uniform vec2 seams = vec2(0.0);                             // panes across and up; 0 is one piece
uniform vec3 ground : source_color = vec3(0.55, 0.36, 0.25);
uniform float lit = 0.0;                                    // the sunbeam lies on it, 0 .. 1

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(wn);
	n = normalize(n + 0.012 * vec3(vn2(UV * 5.0) - 0.5, vn2(UV * 5.0 + 9.0) - 0.5, 0.0));
	vec3 r = reflect(normalize(wp - CAMERA_POSITION_WORLD), n);
	vec3 sky = vsky(normalize(vec3(r.x, max(r.y, 0.0), r.z)), TIME, 0.0);
	vec3 c = mix(ground, sky, smoothstep(-0.04, 0.04, r.y)) * 0.9;
	if (seams.x > 0.0) {
		vec2 g = abs(fract(UV * seams) - 0.5);
		c *= 1.0 - 0.45 * smoothstep(0.475, 0.49, max(g.x, g.y));
	}
	c += vec3(1.0, 0.82, 0.5) * lit * (0.35 + 0.65 * smoothstep(0.5, 0.0, length(UV - 0.5)));
	ALBEDO = min(c, vec3(1.7));
}
