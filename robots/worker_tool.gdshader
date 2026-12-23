shader_type spatial;
// Working edges of Scoopie and Haul Bug. The GLB folds teeth, cutting edge and tines into
// the painted tool surface. Pick them out in local metres to keep that single draw.
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool hauler = false;
uniform vec4 paint_color : source_color = vec4(0.86, 0.62, 0.15, 1.0);
uniform float wear : hint_range(0.0, 1.0) = 0.7;
uniform float seed = 0.0;
varying vec3 tool_pos;

void vertex() {
	tool_pos = VERTEX;
	if (!hauler) {
		// A flared shovel mouth. Leave the hinge ears at their original width.
		float u = clamp((-VERTEX.z - 0.07) / 0.19, 0.0, 1.0);
		float width = 1.0 + 0.3 * u * u * (3.0 - 2.0 * u);
		float slope = -1.8 * u * (1.0 - u) / 0.19;
		NORMAL = normalize(vec3(NORMAL.x / width, NORMAL.y, NORMAL.z - VERTEX.x * slope * NORMAL.x / width));
		VERTEX.x *= width;
	}
}

void fragment() {
	vec3 p = tool_pos;
	// Dragged abrasion along the travel direction. Mute the fine lines at the play camera.
	float detail = 1.0 - smoothstep(0.002, 0.016, fwidth(p.x));
	float grain = sin(p.x * 611.0 + seed) * sin(p.x * 359.0 + p.z * 11.0) * detail;
	float stain = 0.5 + 0.5 * sin(p.x * 41.0 + p.y * 21.0 + seed) * cos(p.z * 33.0 - p.x * 11.0);
	float scuff = wear * (stain + grain * 0.2);
	float edge = clamp(COLOR.g * 1.2 + (1.0 - COLOR.a) * 0.5, 0.0, 1.0);
	float polish;
	float marking;
	if (hauler) {
		// The two forktips wear bright. A bone-white band across each clamp stays visible
		// from above when the empty bed opens, and frames the load when it closes.
		polish = smoothstep(0.073, 0.115, -p.z + scuff * 0.019) * (1.0 - step(0.04, p.y));
		marking = smoothstep(0.248, 0.258, p.y) * (1.0 - smoothstep(0.085, 0.094, abs(p.z)));
	} else {
		polish = smoothstep(0.228, 0.248, -p.z + scuff * 0.048);
		// Two diagonal safety stripes behind the cutting edge.
		float d = abs(abs(p.x) + p.z * 0.38 - 0.093);
		float aa = max(fwidth(d), 0.002);
		marking = (1.0 - smoothstep(0.025 - aa, 0.025 + aa, d)) * smoothstep(0.084, 0.1, -p.z);
	}
	marking *= 1.0 - smoothstep(0.7, 1.0, wear);  // a junk tool has lost its markings
	vec3 enamel = mix(paint_color.rgb, hauler ? vec3(0.84, 0.78, 0.63) : vec3(0.07, 0.06, 0.045), marking);
	vec3 primer = mix(vec3(0.12, 0.09, 0.07), vec3(0.37, 0.14, 0.04), stain);
	vec3 metal = vec3(0.46, 0.48, 0.49) * (1.0 - 0.32 * scuff + 0.12 * grain);
	float chips = smoothstep(0.35, 0.82, edge * (0.35 + scuff));
	float dirt = wear * clamp(COLOR.b + 0.25 * stain, 0.0, 1.0);
	ALBEDO = mix(mix(enamel * (1.0 - dirt * 0.46), primer, chips), metal, polish);
	ROUGHNESS = mix(0.36 + dirt * 0.35, 0.27 + scuff * 0.18, polish);
	METALLIC = mix(0.14, 0.68, polish);
	AO = mix(0.45, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.65;
}
