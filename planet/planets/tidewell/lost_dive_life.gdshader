shader_type spatial;
// [tw-lost] What lives around the wreck: kelp, sea grass and rail weed that sway from their root,
// and fish that swim along their own +Z. One look per material, many of each in a MultiMesh.
render_mode cull_disabled, diffuse_burley;

uniform bool fish = false;
uniform float sway = 0.3;
uniform float tall = 1.0;     // height the sway is measured against
uniform vec3 low_col : source_color = vec3(0.1, 0.13, 0.05);
uniform vec3 high_col : source_color = vec3(0.34, 0.36, 0.12);

#include "res://planet/planets/tidewell/lost_dive_water.gdshaderinc"
#include "res://planet/planets/tidewell/lost_dive_lit.gdshaderinc"

varying float along;
varying vec3 own;
varying vec3 body;

void vertex() {
	vec4 mine = INSTANCE_CUSTOM;  // r phase, g tone, b pace
	own = vec3(mine.g);
	body = VERTEX;
	if (fish) {
		float tail = clamp(0.5 - VERTEX.z, 0.0, 1.0);
		VERTEX.x += sin(TIME * mix(3.0, 5.0, mine.b) + mine.r * 6.283 + VERTEX.z * 5.0) * 0.11 * tail * tail;
		along = UV.y;
		wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		along = clamp(VERTEX.y / tall, 0.0, 1.0);
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = TIME * 0.62 + mine.r * 2.2 + (w.x + w.z) * 0.22;
		vec2 lean = vec2(sin(t) + 0.35 * sin(t * 2.3 + w.y), 0.6 * cos(t * 0.8 + 1.0)) * sway * along * along;
		w.xz += lean;
		w.y -= dot(lean, lean) * 0.18 / max(tall, 0.3);
		wpos = w;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}

void fragment() {
	vec3 col;
	float dist = length(VERTEX);
	if (fish) {
		// Dark back, pale belly, a soft stripe.
		float h = clamp(body.y * 3.6 + 0.5, 0.0, 1.0);
		col = mix(high_col, low_col, smoothstep(0.42, 0.72, h));
		col = mix(col, low_col * 0.55, (1.0 - smoothstep(0.02, 0.06, abs(body.y - 0.02))) * 0.6);
		gloss = 0.5;
		wrap = 0.35;
	} else {
		if (!FRONT_FACING) { NORMAL = -NORMAL; }
		col = mix(low_col, high_col, along) * mix(0.72, 1.25, own.r);
		col *= mix(0.86, 1.1, smoothstep(0.0, 0.5, abs(UV.x - 0.5)));
		col *= mix(0.45, 1.0, smoothstep(0.0, 0.3, along));
		gloss = 0.08;
		wrap = 0.8;
	}
	web = light_web(wpos) * 0.8;
	ALBEDO = through_water(col, dist);
	ROUGHNESS = 0.8;
	FOG = water_fog(dist, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
}
