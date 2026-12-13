shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The face is the surface of the smoked glass sphere. There are no floating
// eye cards to intersect the shell, even when viewed from above or in profile.
uniform vec4 glow : source_color = vec4(0.30, 0.88, 1.0, 1.0);
uniform float open_eye = 1.0;
uniform int expression = 0;
uniform float cheer = 0.0;
uniform float energy = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform bool carbon = true;
varying vec3 dome;

void vertex() {
	dome = normalize(VERTEX);
}

// Soft, broken skyline reflected in the resin. A coloured key comes from the
// actual environment and lights, including those in the Locker and receiver.
float glitter(vec2 block) {
	vec3 p = fract(block.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

vec3 horizon(vec3 v) {
	vec2 uv = vec2(atan(v.z,v.x) * 5.89, v.y - 0.065);
	float tower = glitter(vec2(floor(uv.x), 0.1));
	float roof = tower * 0.18 + 0.06;
	vec2 grid = vec2(uv.x * 4.0, uv.y * 27.0);
	float panes = length(fract(grid) - 0.5);
	float windows = 1.0 - smoothstep(0.055,0.53,panes);
	windows *= step(0.77, glitter(floor(grid))) * smoothstep(0.0,0.044,roof - uv.y);
	windows *= (1.0 - smoothstep(0.15,0.5,max(fwidth(grid.x),fwidth(grid.y))));
	float dist = abs(uv.y - 0.022);
	float shore = 1.0 - smoothstep(0.062,0.32,dist);
	vec3 sunset = mix(vec3(0.17,0.31,0.43),vec3(0.92,0.48,0.26),smoothstep(-0.3,0.85,v.x));
	vec3 skyline = sunset * (0.064 + 0.195 * smoothstep(roof, roof + 0.03,uv.y));
	skyline += windows * mix(vec3(0.16,0.37,0.49), vec3(1.0,0.58,0.27), tower) * 0.56;
	return skyline * shore;
}

void fragment() {
	vec3 n = normalize(dome);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.5);
	vec3 ink = mix(vec3(0.009,0.018,0.031), vec3(0.052,0.091,0.14), smoothstep(-0.20,0.9,n.y));
	// Long cool reflections move across the convex glass as the observer walks.
	vec3 reflection = reflect(-VIEW, normalize(NORMAL));
	vec3 world = (INV_VIEW_MATRIX * vec4(reflection, 0.0)).xyz;
	vec2 pane = reflection.xy - vec2(-0.52,0.77);
	pane.y -= pane.x * 0.35;
	float softbox = 1.0 - smoothstep(0.44,1.0,length(pane * vec2(2.5,7.5)));
	float pin = 1.0 - smoothstep(0.016,0.062,length(reflection.xy - vec2(0.66,0.69)));
	float haze = smoothstep(0.32,0.99,reflection.y) * smoothstep(0.24,0.86,n.y);
	float front = smoothstep(-0.05,0.19,reflection.z);
	float bounce = 1.0 - smoothstep(0.0,0.27,abs(reflection.y+0.86));
	vec3 glass = ink + rim * vec3(0.14,0.23,0.31) + haze * vec3(0.07,0.10,0.13);
	glass += bounce * vec3(0.018,0.033,0.046);
	glass += horizon(vec3(world.x,reflection.y,world.z)) * smoothstep(0.30,0.76,abs(n.x));
	// A dark woven laminate below the clear resin, filtered at distance.
	vec2 braid = vec2(n.x+n.y, n.x-n.y) * 196.0;
	float micro = 1.0 - smoothstep(1.0,3.2,max(fwidth(braid.x),fwidth(braid.y)));
	glass += 0.014 * micro * (0.5 + 0.5 * cos(braid.x) * cos(braid.y));
	glass += smoothstep(0.34,0.52,n.y) * front * (softbox * vec3(0.52,0.64,0.68) + pin * vec3(0.36,0.48,0.61));
	// Individual expressions across the same smoked visor. The industrial
	// one smiles with its eyes, and the violet one gives a sideways wink.
	vec2 p = n.xy - gaze;
	vec2 q = vec2(abs(p.x) - 0.350, p.y - 0.076 - 0.026 * cheer);
	q.x -= q.y * (0.035 + cheer * 0.12);
	float h = clamp(open_eye,0.0,1.0);
	float d = length(vec2(q.x, q.y*0.54)) - 0.080;
	float smile_eye = float(expression == 1 || expression == 4 || (expression == 2 && p.x < 0.0));
	vec2 lid = vec2(abs(q.x), q.y + 0.069);
	float upturn = length(lid - normalize(vec2(max(lid.x,0.0001),max(lid.y,0.14*lid.x))) * 0.108) - 0.033;
	d = mix(d,upturn,smile_eye);
	float blink = length(vec2(max(0.0,abs(q.x)-0.065),q.y)) - 0.020;
	d = mix(blink,d,h);
	vec2 mouth = vec2(abs(p.x),p.y + 0.047);
	float r = 0.077 + 0.012 * cheer;
	float smile = (mouth.y < 0.0 ? abs(length(mouth) - r) : length(mouth - vec2(r,0.0))) - 0.018;
	d = min(d,smile + (1.0-smoothstep(0.18,0.60,energy))*0.3);
	float aa = clamp(fwidth(d)*0.69,0.002,0.054);
	float diode = 1.0 - smoothstep(-aa,aa,d);
	float halo = 0.29 * exp(-max(0.0,d)*24.0);
	vec3 colour = pow(glow.rgb, vec3(1.26));
	vec3 led = mix(colour,vec3(1.0),0.05+0.11*smoothstep(-0.074,0.14,q.y))*diode + colour * halo;
	vec3 luminous = led * (energy * smoothstep(0.12,0.4,-n.z));
	if (expression == 4) {
		// Pixel's warm red cheeks sit behind the same glass as the smile.
		float cheek = length(vec2(abs(p.x)-0.495,(p.y+0.080)*2.4));
		luminous += vec3(0.92,0.11,0.14) * (1.0-smoothstep(0.025,0.11+aa,cheek)) * energy * smoothstep(0.34,0.6,-n.z);
	}
	if (carbon) {
		float belly = abs(n.y + 0.571);
		float edge = clamp(fwidth(n.y)*0.65,0.003,0.049);
		float seam = 1.0 - smoothstep(0.017-edge,0.017+edge,belly);
		glass *= 0.32 + 0.68 * smoothstep(0.021,0.048,belly);
		luminous += glow.rgb * (seam * 1.28 + 0.31 * exp(-belly * 22.0)) * energy;
		luminous += glow.rgb * 0.27 * smoothstep(0.78,0.999,-n.y) * energy;
	}
	ALBEDO = vec3(0.024,0.041,0.058);
	float face = smoothstep(0.40,0.80,-n.z) * (1.0 - smoothstep(0.34,0.72,abs(n.y)));
	ROUGHNESS = 0.21 + face * 0.224;
	METALLIC = 0.67;
	SPECULAR = 0.5;
	CLEARCOAT = 0.41 - face * 0.36;
	CLEARCOAT_ROUGHNESS = 0.22;
	EMISSION = glass + luminous;
}
