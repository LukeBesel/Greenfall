shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// [verdance-finish] The game's own plants (art/models/flora, plants/flora_kit.gd) as the film grows
// them: out from Lumi as `green` (metres) passes each. `bare` 1: the tree stood there dead all
// along, and only its leaves come. Vertex colour as in plants/flora.gdshader: r sway, g occlusion,
// b leaf phase, a kind (0 wood, 0.5 leaf, 1 petal). INSTANCE_CUSTOM: rgb petal colour, a random.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float green = 0.0;
uniform float bare = 0.0;
uniform float clock = 0.0;
uniform float wind = 1.0;
uniform vec2 lumi = vec2(-20.0, 0.0);
uniform mat4 to_site = mat4(1.0);
uniform float gain = 1.0;
varying vec4 vc;
varying vec3 tint;
varying float rnd;
varying float k;

void vertex() {
	vc = COLOR;
	tint = INSTANCE_CUSTOM.rgb;
	rnd = INSTANCE_CUSTOM.a;
	vec2 at = (to_site * vec4(MODEL_MATRIX[3].xyz, 1.0)).xz;
	k = smoothstep(0.0, 10.0, green - distance(at, lumi) - rnd * 7.0);
	float grown = mix(k * (1.0 + 0.12 * sin(k * 3.14159)), 1.0, bare);
	VERTEX *= max(grown, 0.0001);
	float w = vc.r * wind;
	VERTEX.x += w * (0.09 * sin(clock * 1.1 + rnd * 6.3 + at.x * 0.05) + 0.05 * sin(clock * 2.3 + rnd * 17.0 + vc.b * 5.0));
	VERTEX.z += w * 0.06 * sin(clock * 1.4 + rnd * 11.0 + at.y * 0.07);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float leaf = step(0.25, vc.a);
	float petal = step(0.75, vc.a);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.16, smoothstep(8.0, 45.0, length(VERTEX)));
	if (k < 0.004 && bare < 0.5) {
		discard;
	}
	if (bare > 0.5 && leaf > 0.5 && fract(vc.b * 7.31 + rnd) >= k) {
		discard;
	}
	vec3 col = t.rgb;
	float mx = max(col.r, max(col.g, col.b));
	float mn = min(col.r, min(col.g, col.b));
	float white = petal * (1.0 - smoothstep(0.1, 0.32, (mx - mn) / max(mx, 0.001)));
	col = mix(col, col * tint, white);
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 olive = mix(vec3(0.075, 0.15, 0.04), vec3(0.24, 0.35, 0.085), smoothstep(0.04, 0.42, lum));
	olive *= mix(vec3(1.08, 1.03, 0.8), vec3(0.8, 0.98, 0.95), fract(rnd * 3.7));
	col = mix(col, olive, 0.7 * leaf * (1.0 - white));
	col *= mix(0.42, 1.0, vc.g);
	ALBEDO = col * gain;
	ROUGHNESS = 0.85;
	SPECULAR = 0.12;
}

void light() {
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
}
