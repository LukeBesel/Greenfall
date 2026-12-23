shader_type spatial;
// [tw-lost] The old net over the foredeck. Lifted at one point it follows as cloth does: near the
// hook it hangs in folds, further out it still lies on the ship until the pull reaches it.
render_mode cull_disabled, diffuse_burley, depth_draw_opaque;

uniform vec3 grab_rest = vec3(0.0);
uniform vec3 grab_now = vec3(0.0);
uniform float cell = 0.2;

#include "res://planet/planets/tidewell/lost_dive_water.gdshaderinc"
#include "res://planet/planets/tidewell/lost_dive_lit.gdshaderinc"

varying float solid;
varying vec3 own;

void vertex() {
	solid = COLOR.r;
	own = CUSTOM0.rgb;
	vec3 rest = VERTEX;
	float lift = grab_now.y - grab_rest.y;
	vec2 away = rest.xz - grab_rest.xz;
	float d = length(away);
	vec2 dir = away / max(d, 0.001);
	float steep = mix(0.8, 0.975, clamp(lift / 5.0, 0.0, 1.0));
	float hang = grab_now.y - d * steep;
	float air = smoothstep(-0.25, 0.7, hang - rest.y) * smoothstep(0.0, 0.5, lift);
	float ang = atan(dir.y, dir.x);
	float folds = 1.0 + 0.34 * sin(ang * 5.0 + 0.6) + 0.2 * sin(ang * 9.0 + d * 1.3);
	float swing = sin(TIME * 0.8 + d * 0.7) * 0.05 * d;
	vec2 narrow = grab_now.xz + dir * d * sqrt(1.0 - steep * steep) * folds + vec2(swing, swing * 0.6);
	// What still lies on deck is drawn in towards the hook.
	vec2 dragged = rest.xz - dir * min(lift * 0.16, d * 0.3) * smoothstep(0.0, 0.5, lift);
	VERTEX = vec3(mix(dragged, narrow, air), mix(rest.y, max(hang, rest.y), air)).xzy;
	wpos = VERTEX;
}

void fragment() {
	float dist = length(VERTEX);
	vec3 col;
	float cover = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (solid > 0.5) {
		col = own * mix(0.75, 1.1, fbm(wpos.xz * 8.0 + wpos.y * 5.0));
	} else {
		vec2 g = vec2(UV.x + UV.y, UV.x - UV.y) / cell;
		vec2 px = fwidth(g);
		vec2 near = abs(fract(g) - 0.5);
		vec2 strand = 1.0 - smoothstep(vec2(0.055), vec2(0.055) + px * 1.1, 0.5 - near);
		float knot = 1.0 - smoothstep(0.1, 0.1 + px.x * 1.4, length(0.5 - near));
		cover = max(max(strand.x, strand.y), knot);
		float torn = fbm(UV * 0.9 + 5.0);
		cover *= smoothstep(0.735, 0.7, torn);
		// Weed that grew into the meshes.
		float weed = smoothstep(0.56, 0.7, fbm(UV * 1.7 + 2.0) + fbm(UV * 9.0) * 0.12);
		cover = max(cover, weed * 0.62 * smoothstep(0.4, 0.6, fbm(UV * 12.0 + 3.0)));
		col = mix(vec3(0.46, 0.4, 0.27), vec3(0.19, 0.22, 0.09), max(weed, smoothstep(0.45, 0.7, fbm(UV * 0.7)) * 0.6));
		col = mix(col, col * 1.25, knot);
	}
	gloss = 0.03;
	wrap = 0.5;
	web = light_web(wpos);
	ALBEDO = under_hook(through_water(col, dist));
	ALPHA = cover * 0.97;
	ROUGHNESS = 1.0;
	FOG = water_fog(dist, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
}
