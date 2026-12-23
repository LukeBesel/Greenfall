extends SceneTree
## Runs the pass that fills Godot's Forward+ lamp map (cluster_render.glsl, copied from 4.7.2) the
## way the engine does on a Mac: 4 samples, an empty framebuffer, one draw per lamp and no helper
## check. The engine's loop there has no end of its own; here it stops after 200 turns and is counted.
## A plain copy of the map is written next to it, to see whether the engine's way loses lamps.
## Needs no game. In a folder of its own:
##
##   mkdir probe && touch probe/project.godot && cp gpu_lampmap_probe.gd probe/
##   Godot --path probe --rendering-driver vulkan -s res://gpu_lampmap_probe.gd -- --seconds=120
##
## Last line: MAP RESULT ... WRONG (the loop would not have ended: a hang), MISSING (it ends, but lamps
## get lost: ugly, not a hang), CLEAN (neither seen in this time) or INVALID (nothing was measured).
## --selftest plants both faults and has to end WRONG, with missing entries too.

const WIDTH: int = 512  # a quarter of a 2048 pixel wide picture, as in the engine
const SIDE: int = 64  # cells a side, 8 pixels each
const LAMPS: int = 64
const WORDS: int = 66  # a cell: 2 words of lamp bits, then a word of depth bits for each lamp

const VERTEX: String = """#version 450
layout(push_constant, std430) uniform P { uint lamp; uint frame; uint selftest; uint pad; } p;
layout(location = 0) out float depth;
layout(location = 1) flat out uint element_index;
uint rand(uint n) { n = (n ^ 61u) ^ (n >> 16); n *= 9u; n ^= n >> 4; n *= 0x27d4eb2du; return n ^ (n >> 15); }
void main() { // a ball of 80 triangles for each lamp, some of them larger than the picture
	uint seed = rand(p.lamp * 977u + p.frame * 131u + uint(gl_InstanceIndex) * 7919u);
	vec2 middle = vec2(seed & 1023u, (seed >> 10) & 1023u) / 512.0 - 1.0;
	float size = 0.03 + float((seed >> 20) & 255u) / 255.0 * float((seed >> 28) & 15u) / 8.0;
	uint tri = uint(gl_VertexIndex) / 3u;
	uint corner = uint(gl_VertexIndex) % 3u;
	float ring = float(tri / 16u + (corner == 2u ? 1u : 0u)) / 5.0 * 3.1416;
	float turn = (float(tri % 16u) + (corner == 1u ? 1.0 : 0.0)) * 0.3927;
	vec3 ball = vec3(sin(ring) * cos(turn), sin(ring) * sin(turn), cos(ring));
	gl_Position = vec4(middle + ball.xy * size, 0.5, 1.0);
	depth = clamp(0.5 + ball.z * size * 0.4, 0.0, 1.0);
	element_index = p.lamp;
}
"""

const FRAGMENT: String = """#version 450
#extension GL_KHR_shader_subgroup_ballot : enable
#extension GL_KHR_shader_subgroup_arithmetic : enable
layout(location = 0) in float depth;
layout(location = 1) flat in uint element_index;
layout(push_constant, std430) uniform P { uint lamp; uint frame; uint selftest; uint pad; } p;
layout(set = 0, binding = 0, std430) buffer restrict Map { uint data[]; } cluster_render;
layout(set = 0, binding = 1, std430) buffer restrict Plain { uint data[]; } plain;
layout(set = 0, binding = 2, std430) buffer restrict Count { uint drawn; uint no_end; uint turns; uint samples; uint lost_lamps; uint lost_depths; uint used; uint pad; } count;
void main() {
	uvec2 cluster = uvec2(gl_FragCoord.xy) >> 3;
	uint cluster_offset = (cluster.x + 64u * cluster.y) * 66u;
	uint usage_write_offset = cluster_offset + (element_index >> 5);
	uint usage_write_bit = 1u << (element_index & 0x1Fu);
	uint aux = 0;
	uint cluster_thread_group_index;
	uvec4 mask;
	uint turns = 0;
	while (true) {
		uint first = subgroupBroadcastFirst(cluster_offset);
		mask = subgroupBallot(first == cluster_offset);
		if (first == cluster_offset) { break; }
		turns++;
		if (turns > 200u) { break; } // not in the engine
	}
	if (p.selftest == 1u && cluster == uvec2(30u)) { turns = 201u; }
	cluster_thread_group_index = subgroupBallotExclusiveBitCount(mask);
	bool planted = p.selftest == 1u && element_index == 5u;
	if (cluster_thread_group_index == 0u && !planted) {
		aux = atomicOr(cluster_render.data[usage_write_offset], usage_write_bit);
	}
	uint z_bit = clamp(uint(floor(depth * 32.0)), 0u, 31u);
	uint z_write_offset = cluster_offset + 2u + element_index;
	uint z_write_bit = 1u << z_bit;
	atomicOr(plain.data[usage_write_offset], usage_write_bit);
	atomicOr(plain.data[z_write_offset], z_write_bit);
	z_write_bit = subgroupOr(z_write_bit);
	if (cluster_thread_group_index == 0u && !planted) {
		aux = atomicOr(cluster_render.data[z_write_offset], z_write_bit);
	}
	if (turns > 200u) { atomicAdd(count.no_end, 1u); }
	if (turns > 8u) { atomicMax(count.turns, turns); }
	atomicAdd(count.drawn, 1u);
	//SAMPLES
}
"""

## Every lamp and depth in the plain map has to be in the engine's map too.
const COMPARE: String = """#version 450
layout(local_size_x = 64) in;
layout(set = 0, binding = 0, std430) buffer restrict Map { uint data[]; } cluster_render;
layout(set = 0, binding = 1, std430) buffer restrict Plain { uint data[]; } plain;
layout(set = 0, binding = 2, std430) buffer restrict Count { uint drawn; uint no_end; uint turns; uint samples; uint lost_lamps; uint lost_depths; uint used; uint pad; } count;
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (plain.data[i] != 0u) { atomicAdd(count.used, 1u); }
	if ((plain.data[i] & ~cluster_render.data[i]) == 0u) { return; }
	if (i % 66u < 2u) { atomicAdd(count.lost_lamps, 1u); } else { atomicAdd(count.lost_depths, 1u); }
}
"""


func _initialize() -> void:
	var seconds: float = 120.0
	var selftest: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
		selftest = selftest or a == "--selftest"
	quit(_run(seconds, selftest))


func _run(seconds: float, selftest: bool) -> int:
	var rd: RenderingDevice = RenderingServer.create_local_rendering_device()
	if rd == null:
		print("MAP RESULT: INVALID, no Vulkan here")
		return 2
	print("[map] %s, %s, Godot %s" % [rd.get_device_name(), RenderingServer.get_current_rendering_driver_name(), Engine.get_version_info()["string"]])
	# Reading the sample mask changes the shader, so only the self-test does it.
	var fragment: String = FRAGMENT
	if selftest:
		fragment = fragment.replace("//SAMPLES", "atomicOr(count.samples, uint(gl_SampleMaskIn[0]));")
	var shader: RID = _shader(rd, {RenderingDevice.SHADER_STAGE_VERTEX: VERTEX, RenderingDevice.SHADER_STAGE_FRAGMENT: fragment})
	var compare: RID = _shader(rd, {RenderingDevice.SHADER_STAGE_COMPUTE: COMPARE})
	if not shader.is_valid() or not compare.is_valid():
		print("MAP RESULT: INVALID, shader error")
		return 2
	var bytes: int = SIDE * SIDE * WORDS * 4
	var buffers: Array[RID] = [rd.storage_buffer_create(bytes), rd.storage_buffer_create(bytes), rd.storage_buffer_create(32)]
	var uniforms: Array[RDUniform] = []
	for i: int in 3:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = i
		u.add_id(buffers[i])
		uniforms.append(u)
	var bound: RID = rd.uniform_set_create(uniforms, shader, 0)
	var compare_bound: RID = rd.uniform_set_create(uniforms, compare, 0)
	# As in cluster_builder_rd.cpp: 4 samples in the pipeline and in a framebuffer without pictures,
	# but the pipeline is made from the plain empty format. MoltenVK reports that as a mismatch.
	var target: RID = rd.framebuffer_create_empty(Vector2i(WIDTH, WIDTH), RenderingDevice.TEXTURE_SAMPLES_4)
	var samples := RDPipelineMultisampleState.new()
	samples.sample_count = RenderingDevice.TEXTURE_SAMPLES_4
	var raster := RDPipelineRasterizationState.new()
	raster.enable_depth_clamp = true
	var pipeline: RID = rd.render_pipeline_create(shader, rd.framebuffer_format_create_empty(), RenderingDevice.INVALID_FORMAT_ID,
		RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, raster, samples, RDPipelineDepthStencilState.new(), RDPipelineColorBlendState.new())
	var compare_pipeline: RID = rd.compute_pipeline_create(compare)
	if not pipeline.is_valid() or not compare_pipeline.is_valid():
		print("MAP RESULT: INVALID, no pipeline")
		return 2
	var total := PackedInt64Array([0, 0, 0, 0, 0, 0, 0, 0])
	var layers: int = 1
	var frame: int = 0
	var start: int = Time.get_ticks_msec()
	var said: int = start
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		var t: int = Time.get_ticks_usec()
		for buffer: int in 3:
			rd.buffer_clear(buffers[buffer], 0, [bytes, bytes, 32][buffer])
		var list: int = rd.draw_list_begin(target)
		rd.draw_list_bind_render_pipeline(list, pipeline)
		rd.draw_list_bind_uniform_set(list, bound, 0)
		for lamp: int in LAMPS:
			var push: PackedByteArray = PackedInt32Array([lamp, frame, int(selftest), 0]).to_byte_array()
			rd.draw_list_set_push_constant(list, push, push.size())
			rd.draw_list_draw(list, false, layers, 240)
		rd.draw_list_end()
		var work: int = rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(work, compare_pipeline)
		rd.compute_list_bind_uniform_set(work, compare_bound, 0)
		rd.compute_list_dispatch(work, SIDE * SIDE * WORDS / 64, 1, 1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		var got: PackedInt32Array = rd.buffer_get_data(buffers[2]).to_int32_array()
		for i: int in 8:
			var n: int = got[i] & 0xFFFFFFFF
			total[i] = maxi(total[i], n) if i == 2 else total[i] | n if i == 3 else total[i] + n
		frame += 1
		# Busy, but far from the time after which the system resets the chip.
		if ms < 15.0:
			layers = mini(layers + 1, 32)
		elif ms > 40.0:
			layers = maxi(layers / 2, 1)
		if Time.get_ticks_msec() - said > 10000:
			said = Time.get_ticks_msec()
			print("[map] %d s, %d frames, %d layers, %.0f ms, %s" % [(said - start) / 1000, frame, layers, ms, _words(total)])
			DisplayServer.process_events()
	var empty: bool = total[0] == 0 or total[6] == 0
	var verdict: String = "INVALID, nothing was drawn," if empty else "WRONG" if total[1] > 0 else "MISSING" if total[4] + total[5] > 0 else "CLEAN"
	print("MAP RESULT: %s after %d frames: %s%s" % [verdict, frame, _words(total), "; sample mask %d" % total[3] if selftest else ""])
	return 2 if empty else 0 if verdict == "CLEAN" else 1


func _shader(rd: RenderingDevice, stages: Dictionary) -> RID:
	var source := RDShaderSource.new()
	for stage: int in stages:
		source.set_stage_source(stage, stages[stage])
	var spirv: RDShaderSPIRV = rd.shader_compile_spirv_from_source(source)
	for stage: int in stages:
		if spirv.get_stage_compile_error(stage) != "":
			print("[map] shader error: ", spirv.get_stage_compile_error(stage))
			return RID()
	return rd.shader_create_from_spirv(spirv)


func _words(t: PackedInt64Array) -> String:
	return "%.1f million pixels drawn; loops without end %d, longest loop over 8 turns %d; map entries filled %d, lamps missing %d, depths missing %d" % [
		t[0] / 1e6, t[1], t[2], t[6], t[4], t[5]]
