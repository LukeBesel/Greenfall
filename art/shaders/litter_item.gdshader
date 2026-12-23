shader_type spatial;
// Just the 24-triangle bottles and dented cans in SphereLitter. Their
// pattern follows the original mesh even when it rolls onto its side.
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform bool bottle = false;
uniform vec3 bounds = vec3(0.0, 0.12, 0.03); // bottom, top and lying radius
uniform float fade_to = 50.0;
// Low draws a hex's bottles and cans in one batch: both shapes are in the mesh (UV2.x: 0 bottle,
// 1 can), the instance's custom data says which it is, and the other folds away to nothing.
uniform bool pair = false;
uniform sampler2D can_atlas : source_color, filter_linear_mipmap;
uniform vec3 can_bounds = vec3(0.0, 0.12, 0.03);

varying vec3 local;
varying vec3 paint;
varying float contact;
varying float haze;
varying flat float is_bottle;
varying flat vec4 make;  // one of several kinds: 0 PET, 1 glass, 2 detergent, 3 jar / 0 drink, 1 flat, 2 rusted; its seed; its grime
varying flat vec3 body;

void vertex() {
	is_bottle = pair ? 1.0 - step(0.5, INSTANCE_CUSTOM.x) : (bottle ? 1.0 : 0.0);
	vec3 box = pair && is_bottle < 0.5 ? can_bounds : bounds;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	axis *= inversesqrt(max(dot(axis, axis), 0.0001));
	// Rotation is stable through both partial cleanups and streaming.
	float key = fract(dot(axis, vec3(4.63, 8.21, 3.31)));
	paint = is_bottle > 0.5 ? vec3(0.055, 0.26, 0.41) : vec3(0.54, 0.105, 0.056);
	if (key < 0.28) {
		paint = vec3(0.065, 0.275, 0.23);
	} else if (key > 0.83) {
		paint = vec3(0.49, 0.31, 0.10);
	}
	// The same mesh as other things people throw away. All of it by scale about the ground it
	// lies on: no more draws, no more triangles.
	bool stands = abs(dot(MODEL_MATRIX[1].xyz, origin)) > abs(dot(MODEL_MATRIX[2].xyz, origin));
	float kind = fract(key * 23.7);
	make = vec4(0.0, key, 0.55 + 0.45 * fract(key * 61.3), 0.0);
	vec3 form = vec3(1.0);  // across, along, off the ground
	body = vec3(0.20, 0.235, 0.215);
	if (is_bottle > 0.5) {
		if (kind < 0.34) {
			form = vec3(1.22, 0.92, 0.55);  // a trodden water bottle
		} else if (kind < 0.62) {
			make.x = 1.0;
			body = fract(key * 97.0) < 0.6 ? vec3(0.10, 0.048, 0.018) : vec3(0.04, 0.088, 0.045);
			paint = mix(paint, vec3(0.42, 0.37, 0.27), 0.7);
			form = vec3(0.94, 1.08, 0.94);
		} else if (kind < 0.82) {
			make.x = 2.0;
			body = mix(paint, vec3(0.40, 0.37, 0.30), 0.45);
			form = vec3(1.38, 1.0, 0.86);
		} else {
			make.x = 3.0;
			body = vec3(0.17, 0.165, 0.13);
			paint = vec3(0.21, 0.11, 0.05);
			form = vec3(1.28, 0.56, 1.28);
		}
	} else if (kind < 0.3) {
		make.x = 1.0;
		form = vec3(1.2, 0.95, 0.42);
	} else if (kind < 0.55) {
		make.x = 2.0;
		paint = vec3(0.20, 0.095, 0.045);
		form = vec3(1.16, 0.8, 1.16);
	}
	local = VERTEX;
	if (stands) {
		VERTEX = vec3(VERTEX.x * form.x, box.x + (VERTEX.y - box.x) * form.y, VERTEX.z * form.x);
		NORMAL = normalize(NORMAL / form.xyx);
	} else {
		VERTEX = vec3(VERTEX.x * form.x, VERTEX.y * form.y, box.z - (box.z - VERTEX.z) * form.z);
		NORMAL = normalize(NORMAL / form);
	}
	local.y = (local.y - box.x) / max(0.01, box.y - box.x);
	float metres = distance(origin, CAMERA_POSITION_WORLD);
	float d = metres / fade_to;
	// At a few pixels across, a bottle's rim or a tin's label can fill
	// a whole pixel. Settle into matte paint before the existing LOD.
	float radius = box.z * length(MODEL_MATRIX[0].xyz);
	float pixels = radius * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1].y) / max(metres, 0.01);
	float tiny = (1.0 - smoothstep(1.8, 5.4, pixels)) * smoothstep(7.0, 14.0, metres);
	haze = max(smoothstep(0.25, 0.82, d), 0.86 * tiny);
	// Compare both axes, so a rolled can stays rolled on a sloping bank.
	bool upright = stands;
	float floor_z = upright ? box.x : box.z;
	contact = upright ? VERTEX.y - box.x : box.z - VERTEX.z;
	// Keep the bottom planted as a subpixel item disappears.
	vec3 pivot = upright ? vec3(0.0, floor_z, 0.0) : vec3(0.0, 0.0, floor_z);
	VERTEX = mix(VERTEX, pivot, smoothstep(0.53 + 0.24 * key, 0.91, d));
	if (pair && abs(UV2.x + is_bottle - 1.0) > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	bool glass = is_bottle > 0.5;
	vec3 baked = pair && !glass ? texture(can_atlas, UV).rgb : texture(atlas, UV).rgb;
	float aa = clamp(fwidth(local.y) * 0.5, 0.01, 0.4);
	float seam = 1.0 - smoothstep(0.064 - aa, 0.064 + aa, abs(local.y + local.x * 2.8 - 0.43));
	float panel = 1.0 - smoothstep(0.16 - aa, 0.16 + aa, abs(local.y - 0.44));
	float rim = smoothstep(0.38 - aa, 0.38 + aa, abs(local.y - 0.5));
	vec3 label = mix(paint, vec3(0.73, 0.675, 0.53), seam);
	vec3 col = mix(label, vec3(0.46, 0.45, 0.405), rim);
	if (glass) {
		col = mix(body, label, panel * (make.x > 2.5 ? 0.0 : (make.x > 1.5 ? 0.8 : 1.0)));
		col = mix(col, paint, smoothstep(0.91 - aa, 0.91 + aa, local.y));
	} else if (make.x > 1.5) {
		col = mix(paint, vec3(0.27, 0.225, 0.18), 0.5 * rim);
	}
	float seat = smoothstep(0.0, 0.062, contact);
	col = mix(col, baked, 0.34) * (0.38 + 0.62 * seat);
	// Street mud: caked on in patches, thickest where it lies on the ground.
	float cake = sin(local.x * 88.0 + make.y * 40.0) * sin(local.y * 8.0 + make.y * 71.0) + 0.6 * sin(local.z * 131.0 + local.y * 17.0 + make.y * 23.0);
	float mud = make.z * (0.34 + 0.5 * smoothstep(-0.15, 0.75, cake)) + 0.3 * (1.0 - smoothstep(0.0, 0.045, contact));
	mud = clamp(mud, 0.0, 0.9);
	col = mix(col, vec3(0.135, 0.112, 0.085) * (0.5 + 0.5 * seat), mud);
	ALBEDO = mix(col, vec3(0.16, 0.14, 0.115), haze * 0.85);
	ROUGHNESS = mix(glass ? 0.36 : 0.43, 0.94, max(haze, mud));
	SPECULAR = mix(0.37, 0.08, max(haze, mud * 0.8)) * (0.3 + 0.7 * seat);
	METALLIC = glass ? 0.0 : (0.15 + 0.45 * rim) * (1.0 - haze) * (1.0 - mud) * (make.x > 1.5 ? 0.3 : 1.0) * seat;
	AO = 0.46 + seat * 0.54;
}
