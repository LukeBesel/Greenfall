shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Verdance's low mist and dust: eight flat sheets, one above the other, over the ground round Lumi.
// Upright cards (weather_veil.gdshader) were tried first: between Bellford's houses they were cut
// off by the walls with a hard edge. A flat sheet meets a wall the way real mist does. Each sheet is
// thicker the flatter it is looked along, so the road at Lumi's feet stays clear and the mist
// gathers down the street. The pattern repeats over the box, so it stays in place while Lumi walks.

const float SHEETS = 8.0;           // the layer's "count" in data/weather/verdance.json

uniform vec3 box = vec3(48.0, 0.9, 48.0);  // y: height of the top sheet
uniform vec3 travel = vec3(0.0);
uniform vec3 anchor = vec3(0.0);
uniform float ground = -3.0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float clear_m = 5.0;
uniform float alpha : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint = vec3(1.0);
uniform float ribbon : hint_range(0.0, 1.0) = 0.0;  // 0 soft banks, 1 drawn out along the wind (x)
uniform float rise = 0.0;           // above 0: the sheets climb and thin out, metres in a life
uniform float glint = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_tint = vec3(1.0, 0.8, 0.5);
uniform float clock = 0.0;

varying vec3 at;
varying flat float level;
varying flat float fade;
varying flat float shift;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Smooth noise that repeats after `span` cells.
float noise(vec2 p, vec2 span) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, span);
	vec2 b = mod(i + 1.0, span);
	return mix(mix(hash(a), hash(vec2(b.x, a.y)), f.x), mix(hash(vec2(a.x, b.y)), hash(b), f.x), f.y);
}

void vertex() {
	float n = (float(INSTANCE_ID) + 0.5) / SHEETS;
	level = rise > 0.0 ? fract(n + clock * 0.03) : n;
	fade = rise > 0.0 ? smoothstep(0.0, 0.2, level) * (1.0 - smoothstep(0.5, 1.0, level)) : 1.0;
	shift = float(INSTANCE_ID) * 1.7;
	at = vec3(VERTEX.x * box.x * 2.0, ground + 0.06 + level * (box.y + rise), VERTEX.y * box.z * 2.0);
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec2 full = box.xz * 2.0;
	float r = length(at.xz);
	vec2 span = mix(vec2(12.0, 12.0), vec2(6.0, 32.0), ribbon);
	vec2 p = (at.xz + anchor.xz - travel.xz) / full;
	float body = noise(p * span + shift, span) * 0.6 + noise(p * span * 2.0 + shift * 2.3 + clock * 0.02, span * 2.0) * 0.27
		+ noise(p * span * 5.0 - shift, span * 5.0) * 0.13;
	float cover = smoothstep(0.3 + 0.22 * level, 0.78, body);
	float flat_look = max(abs(at.y) / max(length(at), 0.01), 0.05);
	float thick = 1.0 - exp(-cover * 0.09 * mix(1.15, 0.2, level) / flat_look);
	float rim = 1.0 - smoothstep(0.45, 0.95, r / min(box.x, box.z));
	float open = smoothstep(clear_m * 0.4, clear_m * 1.8, r);
	vec3 to_sun = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
	float back = pow(clamp(dot(normalize(VERTEX), to_sun), 0.0, 1.0), 4.0) * glint;
	ALBEDO = tint + sun_tint * back;
	ALPHA = clamp(alpha * strength * thick * rim * open * fade, 0.0, 1.0);
}
