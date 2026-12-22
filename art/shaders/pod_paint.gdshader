shader_type spatial;
// Escape pod paint: an old rescue capsule that has fallen through an atmosphere. Aged enamel over
// aluminium, with thin panel joints and rivets, chips down to primer and bare metal, rain and rust
// runs (photographed, Poly Haven rusty_painted_metal), re-entry soot climbing from the heat shield
// and dust on whatever faces up.
// heat 0 = mended and cleaned (still used), 1 = just landed. On the lathed shell UV.x runs round
// the pod and UV.y is the height in metres; other parts project from object space and read their
// height from UV.y unless height_override >= 0. Works in Forward+, Mobile and Compatibility.

uniform bool rescue_panels = false;  // the shell itself: panel joints, rivets, rounded chines
uniform bool kit_vertex = false;     // a YardArt.Kit mesh: CUSTOM0 paint (a: hazard), COLOR edge / occlusion
uniform float bare = 0.0;            // 1 = unpainted metal in paint_color
uniform vec4 paint_color : source_color = vec4(0.62, 0.61, 0.57, 1.0);
uniform vec4 upper_color : source_color = vec4(0.62, 0.61, 0.57, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.45;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float height_override = -1.0;
uniform float streaks : hint_range(0.0, 1.0) = 1.0;  // rain and rust runs; indoors has few
uniform sampler2D wear_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

const float ROUND_M = 6.6;     // metres round the shell for UV.x 0..4.6
const vec2 PANEL = vec2(1.1, 0.46);  // one panel: two facets wide, half a course high

varying vec3 opos;
varying vec3 onrm;
varying vec3 wup;
varying vec4 kit;
varying vec4 vcol;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 k = floor(p);
	vec2 v = fract(p);
	v = v * v * (3.0 - 2.0 * v);
	return mix(mix(hash(k), hash(k + vec2(1, 0)), v.x), mix(hash(k + vec2(0, 1)), hash(k + vec2(1, 1)), v.x), v.y);
}

float cloud(vec2 p) {
	return grain(p) * 0.55 + grain(p * 2.3 + 7.1) * 0.29 + grain(p * 5.1 + 3.7) * 0.16;
}

// Distance (m) to the nearest panel joint (x: any joint, y: along it).
vec2 joint(vec2 p) {
	float row = floor((p.y - 0.42) / PANEL.y);
	vec2 c = fract(vec2(p.x / PANEL.x + 0.5 * row, (p.y - 0.42) / PANEL.y));
	vec2 d = (0.5 - abs(c - 0.5)) * PANEL;
	return d.x < d.y ? vec2(d.x, p.y) : vec2(d.y, p.x);
}

// Rivet heads 32 mm in from every joint, 82 mm apart: 1 on the head.
float rivet(vec2 j) {
	vec2 r = vec2(j.x - 0.032, (fract(j.y / 0.082) - 0.5) * 0.082);
	return 1.0 - smoothstep(0.0045, 0.0075, length(r));
}

// Surface relief in metres: shallow dents everywhere, the joints and the rivets on the shell.
float relief(vec2 p, float detail) {
	float h = cloud(p * 2.6) * 0.012 + grain(p * 21.0) * 0.0007 * detail;
	if (rescue_panels) {
		vec2 j = joint(p);
		h -= (1.0 - smoothstep(0.0015, 0.006, j.x)) * 0.003 * detail;
		h += rivet(j) * 0.0016 * detail;
	}
	return h;
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	wup = MODEL_NORMAL_MATRIX * NORMAL;
	kit = CUSTOM0;
	vcol = COLOR;
}

void fragment() {
	vec3 on = normalize(onrm);
	vec2 p;
	if (rescue_panels) {
		p = vec2(UV.x * ROUND_M / 4.6, UV.y);
	} else {
		vec3 a = abs(on);
		p = a.y > 0.7 ? opos.xz : (a.x > a.z ? opos.zy : opos.xy);
	}
	float y = height_override >= 0.0 ? height_override : (kit_vertex ? opos.y : UV.y);
	float px = max(length(fwidth(p)), 0.0002);
	float near = 1.0 - smoothstep(0.002, 0.009, px);  // small detail fades before it can crawl

	// ---- wear masks ----
	float photo = texture(wear_alb, vec2(p.x, -p.y) * vec2(0.8, 0.42)).r / 0.23;
	float runs = 1.0 - smoothstep(0.2, 0.85, photo);
	float big = cloud(p * 1.7 + 4.0);
	// Runs come in patches, below the places that hold water, not as even stripes.
	runs *= streaks * smoothstep(0.38, 0.68, cloud(p * vec2(1.9, 0.8) + 19.0)) * 0.85;
	float flecks = grain(p * 34.0) * 0.6 + grain(p * 83.0) * 0.4;
	float edge = 0.0;
	float line = 0.0;
	float head = 0.0;
	vec3 col = paint_color.rgb;
	if (rescue_panels) {
		vec2 j = joint(p);
		float hw = 0.0028;
		line = (1.0 - smoothstep(hw, hw + max(px, 0.0015), j.x)) * min(1.0, 2.0 * hw / px + 0.1);
		head = rivet(j) * near;
		edge = 1.0 - smoothstep(0.0, 0.05, j.x);
		if (y > 1.355) { col = upper_color.rgb; }
		// No two panels faded quite alike.
		float row = floor((p.y - 0.42) / PANEL.y);
		float id = hash(vec2(floor(p.x / PANEL.x + 0.5 * row), row));
		col *= 0.88 + 0.2 * id;
	}
	float ao = 1.0;
	if (kit_vertex) {
		col = pow(kit.rgb, vec3(2.2));
		if (kit.a > 0.5) {
			float s = fract((opos.x + opos.y + opos.z * 0.7) * 5.0);
			col = mix(col, vec3(0.02), smoothstep(0.47, 0.53, s) * (1.0 - smoothstep(0.97, 1.0, s)));
		}
		col *= 0.9 + 0.2 * vcol.b;
		edge = smoothstep(0.35, 1.0, vcol.r) * 0.8;
		ao = vcol.g;
	}
	// ---- paint: sun fade, stains, runs ----
	float used = 0.45 + 0.55 * heat;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.25 * big);
	col *= 0.86 + 0.24 * cloud(p * 5.3 + 11.0);
	col = mix(col, col * vec3(0.33, 0.27, 0.22), runs * 0.8 * used);
	float rough = roughness + 0.22 * big + 0.12 * flecks;
	float metal = 0.0;
	// ---- chips: primer first, then metal; joints and rivets wear soonest ----
	float chip = flecks * 0.62 + big * 0.5 + edge * 0.17 + head * 0.12 + 0.16 * used;
	float primer = smoothstep(0.93, 0.95, chip) * mix(0.35, 1.0, near) * (1.0 - bare);
	float open = smoothstep(0.985, 1.005, chip) * mix(0.35, 1.0, near) * (1.0 - bare);
	vec3 steel = texture(metal_alb, p * 1.3).rgb;
	col = mix(col, vec3(0.2, 0.185, 0.15), primer);
	col = mix(col, mix(vec3(0.42), steel, 0.55), open);
	rough = mix(rough, 0.5, open);
	metal = mix(metal, 0.75, open);
	if (bare > 0.5) {
		float rust = smoothstep(0.5, 0.78, big + 0.25 * (flecks - 0.5) + 0.12 * heat);
		col = mix(col, steel * vec3(0.55, 0.5, 0.46), rust * 0.75);
		metal = 0.7 * (1.0 - rust);
		rough = mix(rough, 0.85, rust);
	}
	// ---- re-entry: licks of soot dragged up the hull, the metal under it cooked brown ----
	float lick = cloud(vec2(p.x * 3.4, p.y * 0.55)) * 0.7 + grain(vec2(p.x * 13.0, p.y * 1.1)) * 0.3;
	float burn = heat * smoothstep(0.0, 0.85, 1.0 + 1.45 * lick - 0.88 * y);
	col = mix(col, col * vec3(0.5, 0.36, 0.26), smoothstep(0.05, 0.5, burn) * 0.75);
	col = mix(col, vec3(0.022, 0.02, 0.019), smoothstep(0.35, 1.0, burn) * 0.94);
	rough = mix(rough, 0.95, burn);
	metal *= 1.0 - burn;
	// ---- mud splashed off the ground, dust settled on top ----
	float mud = (1.0 - smoothstep(0.28, 0.85, y + 0.5 * (cloud(p * 4.0) - 0.5))) * 0.55 * used;
	vec3 dirt = vec3(0.17, 0.135, 0.1) * (0.75 + 0.5 * flecks);
	col = mix(col, dirt, mud * (1.0 - 0.6 * burn));
	float dust = smoothstep(0.2, 0.95, normalize(wup).y) * smoothstep(0.25, 0.75, cloud(p * 3.1 + 2.0)) * (0.35 + 0.4 * heat);
	col = mix(col, vec3(0.31, 0.265, 0.21), dust);
	rough = mix(rough, 0.95, max(mud, dust));
	metal *= 1.0 - max(mud, dust);
	col = mix(col, vec3(0.018), line * 0.85);

	// ---- shape: rounded chines, then relief from screen derivatives ----
	vec3 n = NORMAL;
	if (rescue_panels) {
		float fac = UV.x * 12.0 / 4.6;
		float d = min(fract(fac), 1.0 - fract(fac));
		float ang = (fac - 0.5) / 12.0 * TAU - PI;
		vec3 radial = normalize(vec3(sin(ang) * length(on.xz), on.y, -cos(ang) * length(on.xz)));
		radial *= sign(dot(radial, on));
		on = normalize(mix(on, radial, 1.0 - smoothstep(0.02, 0.16, d)));
		n = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(on, 0.0))).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	}
	float e = max(px, 0.0015);
	float h0 = relief(p, near);
	vec2 g = vec2(relief(p + vec2(e, 0.0), near) - h0, relief(p + vec2(0.0, e), near) - h0) / e;
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec2 ux = dFdx(p);
	vec2 uy = dFdy(p);
	vec3 r1 = cross(vy, n);
	vec3 r2 = cross(n, vx);
	vec3 T = r1 * ux.x + r2 * uy.x;
	vec3 B = r1 * ux.y + r2 * uy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	NORMAL = normalize(n - (T * g.x + B * g.y) * inv * 1.4);

	ALBEDO = col * mix(0.6, 1.0, ao);
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	METALLIC = metal;
	SPECULAR = 0.45;
	AO = (1.0 - line * 0.6) * ao;
	AO_LIGHT_AFFECT = 0.4;
}
