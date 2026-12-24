shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Wide, very thin sheets that lie low and travel with the wind: blown sand, sea fog, ground mist,
// steam (planet/weather/weather_layer.gd). One MultiMesh of upright cards that turn to the camera.
// They open round Lumi (`clear_m`) and are never thick, so the way ahead always shows.

uniform vec3 box = vec3(45.0, 1.0, 45.0);
uniform vec3 travel = vec3(0.0);
uniform vec3 anchor = vec3(0.0);
uniform float ground = -3.0;        // the ground under Lumi, measured from the camera
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 card = vec2(22.0, 3.2);  // metres
uniform float clear_m = 7.0;        // no sheet nearer the camera than this
uniform float alpha : hint_range(0.0, 1.0) = 0.16;
uniform vec3 tint = vec3(1.0);
uniform float ribbon : hint_range(0.0, 1.0) = 0.0;  // 0 soft banks, 1 long low streamers
uniform float rise = 0.0;           // metres a sheet climbs in its life (steam)
uniform float glint = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_tint = vec3(1.0, 0.8, 0.5);
uniform float clock = 0.0;

varying flat vec3 col;
varying flat float opacity;
varying flat float offset;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec2 full = box.xz * 2.0;
	vec2 at = mod(seed.xz * full + travel.xz * (0.8 + 0.4 * seed.w) - anchor.xz, full) - box.xz;
	float r = length(at);
	float life = fract(clock * 0.045 + seed.y);
	float h = ground + seed.y * box.y + rise * life;
	vec3 side = normalize(vec3(-at.y, 0.0, at.x) + vec3(0.0001, 0.0, 0.0));  // upright, facing the camera
	vec2 c = card * mix(0.7, 1.3, seed.w);
	vec3 p = vec3(at.x, h, at.y) + side * VERTEX.x * c.x + vec3(0.0, (VERTEX.y + 0.42) * c.y, 0.0);
	vec3 eye = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX = eye;
	float rim = 1.0 - smoothstep(0.7, 1.0, r / min(box.x, box.z));
	float open = smoothstep(clear_m, clear_m * 2.2, r);
	float puff = rise > 0.0 ? sin(life * 3.14159) : 1.0;
	opacity = alpha * strength * rim * open * puff;
	offset = seed.w * 37.0;
	vec3 mid = normalize((MODELVIEW_MATRIX * vec4(at.x, h, at.y, 1.0)).xyz);
	float back = pow(clamp(dot(mid, (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz), 0.0, 1.0), 4.0) * glint;
	col = tint + sun_tint * back;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float edge = (1.0 - smoothstep(0.35, 1.0, abs(q.x))) * (1.0 - smoothstep(0.1, 1.0, abs(q.y)));
	vec2 scale = mix(vec2(3.0, 1.6), vec2(2.2, 7.0), ribbon);
	vec2 n = UV * scale + vec2(offset - clock * mix(0.05, 0.22, ribbon), offset);
	float body = soft_noise(n) * 0.65 + soft_noise(n * 2.3 + 7.1) * 0.35;
	ALBEDO = col;
	ALPHA = opacity * edge * smoothstep(0.22, 0.8, body);
}
