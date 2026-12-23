shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// The luminous filament is much thinner than one output pixel in play.
// Form its projected ellipse in view space and integrate across a pixel.
// A stable minimum thickness keeps the core lit at a grazing camera angle.
uniform vec4 tint : source_color = vec4(0.19, 0.9, 1.0, 1.0);
varying float axis;

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	// With no size (or the eye exactly on it) there is no up and no way to face: keep the numbers finite.
	vec3 up = mat3(VIEW_MATRIX) * MODEL_MATRIX[1].xyz;
	up *= inversesqrt(max(dot(up, up), 1e-12));
	float scale = length(MODEL_MATRIX[0].xyz);
	vec3 toward = PROJECTION_MATRIX[3][3] == 1.0 ? vec3(0.0,0.0,1.0) : -center * inversesqrt(max(dot(center, center), 1e-12));
	vec3 across = cross(up, toward);
	if (dot(across,across)<0.0001) {
		across = vec3(1.0,0.0,0.0);
	}
	across = normalize(across);
	axis = clamp(abs(dot(up,toward)),0.146,1.0);
	vec3 delta = scale * (across * VERTEX.x + cross(toward,across) * VERTEX.y);
	POSITION = PROJECTION_MATRIX * vec4(center+delta,1.0);
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 1.44;
	// Find the closest point on the projected ring in the first quadrant.
	// The radius approximation at the tips flattens into a square on a
	// near-horizontal ring. Refine with the ellipse's centres of curvature.
	vec2 radii = 0.392 * vec2(1.0, axis);
	float focal = radii.x * radii.x - radii.y * radii.y;
	vec2 evolute = vec2(focal, -focal) / radii;
	vec2 t = vec2(0.70710678);
	for (int i = 0; i < 4; i++) {
		vec2 e = evolute*t*t*t;
		vec2 q = p-e;
		vec2 nearest = e + q * length(radii*t-e) / max(0.00001, length(q));
		t = normalize(max(nearest / radii, vec2(0.00001)));
	}
	float dist = length(radii*t-p);
	float pixel = 1.44 * max(fwidth(UV.x), fwidth(UV.y));
	float aa = max(0.001,pixel*0.55);
	float width = max(0.014, pixel * 0.42);
	float core = 1.0 - smoothstep(width-aa,width+aa,dist);
	float line = 1.0 - smoothstep(0.0,max(0.040,pixel),dist);
	float bloom = 0.73 * exp(-dist*24.0) + 0.18 * exp(-dist*8.0);
	vec3 light = pow(tint.rgb, vec3(1.28));
	ALBEDO = mix(light * (1.01 + line * 0.5), vec3(1.0), core);
	ALPHA = clamp(core*0.95+line*0.83+bloom,0.0,1.0) * (1.0-smoothstep(0.56,0.72,length(p)));
}
