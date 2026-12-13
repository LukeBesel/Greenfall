shader_type spatial;
#include "res://art/shaders/street_sky.gdshaderinc"
// Shared by the town, the fields and the driveways. Repairs restore the
// colour and shine of the enamel without changing the finish on the tyres.
varying vec4 tint;
varying vec3 finish;
varying float height;
varying vec3 up_view;

void vertex() {
	height = VERTEX.y;
	up_view = normalize(MODELVIEW_MATRIX[1].xyz);
	// Keep the horizon upright on vehicles lying on their roofs.
	if (dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[3].xyz) < 0.0) {
		up_view = -up_view;
	}
	bool paint = distance(CUSTOM0.rgb, vec3(1.0)) < 0.01;
	bool glass = distance(CUSTOM0.rgb, vec3(0.0, 0.0, 1.0)) < 0.01;
	bool steel = distance(CUSTOM0.rgb, vec3(0.616, 0.647, 0.643)) < 0.01;
	finish = vec3(float(paint), float(glass), float(steel));
	tint = vec4(paint ? INSTANCE_CUSTOM.rgb : CUSTOM0.rgb, INSTANCE_CUSTOM.a);
}

void fragment() {
	float restored = tint.a;
	vec3 n = normalize(NORMAL);
	float grazing = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 base = tint.rgb;
	float rough = 0.65;
	float metal = 0.0;
	float reflection = 0.0;
	vec2 pixel = max(fwidth(UV), vec2(0.0001));
	if (finish.y > 0.5) {
		// UV.y spans each pane, including the taller van. The reflected
		// horizon follows the view as Lumi passes a parked car.
		float elevation = dot(reflect(-VIEW, n), up_view);
		float sky = smoothstep(-0.46, 0.65, elevation + (UV.y - 0.5) * 0.68);
		float shade = smoothstep(0.0, 0.94, UV.y);
		base = mix(vec3(0.08, 0.13, 0.16), vec3(0.54, 0.65, 0.70),
			clamp(0.37 * shade + 0.35 * sky + grazing * grazing, 0.0, 0.95));
		// A narrow rubber seal outlines each pane. Fade it at distance
		// so it never turns into a crawling line on the far kerb.
		vec2 edge = min(UV, 1.0 - UV);
		vec2 inset = vec2(0.016, 0.035);
		vec2 pane = smoothstep(inset - pixel, inset + pixel, edge);
		float clear = mix(1.0, pane.x * pane.y, 1.0 - smoothstep(0.04, 0.13, pixel.y));
		base = mix(vec3(0.065, 0.084, 0.092), base, clear);
		reflection = clear * sky * mix(0.74, 1.16, restored);
		rough = mix(0.24, 0.13, restored);
	} else if (finish.x > 0.5) {
		float lightness = dot(base, vec3(0.21, 0.72, 0.07));
		vec3 faded = mix(base, vec3(lightness), 0.19) * 0.91;
		base = mix(faded, base, restored);
		// Soft falloff towards the rocker panel. No texture projected
		// over the paint, windows or rubber at any viewing distance.
		base *= mix(0.76, 1.0, smoothstep(0.25, 0.99, height));
		float shoulder = COLOR.r * smoothstep(0.05, 0.48, dot(n, up_view));
		base = mix(base, vec3(0.87, 0.92, 0.95), shoulder * mix(0.11, 0.21, restored));
		rough = mix(0.44, 0.23, restored);
		// The curve into the roof picks up the same soft light as the quay.
		reflection = smoothstep(-0.08, 0.45, dot(n, up_view)) * mix(0.22, 0.41, restored);
		metal = 0.06;
	} else if (finish.z > 0.5) {
		rough = 0.34;
		metal = 0.65;
	}
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	EMISSION = street_reflection(VIEW, n, INV_VIEW_MATRIX, reflection * pavement_zenith.a);
	ROUGHNESS = rough;
	METALLIC = metal;
}
