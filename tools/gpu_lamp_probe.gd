extends SceneTree
## Counts wrong answers from the graphics chip in the steps Godot's Forward+ lamp code takes (Godot
## issue 122671): the loop ends (scene_forward_clustered.glsl) and the lamp map's loop
## (cluster_render.glsl), copied from 4.7.2. In the engine a wrong answer can hang the chip; here
## every loop has an end, so it is only counted. Needs no game. In a folder of its own:
##
##   mkdir probe && touch probe/project.godot && cp gpu_lamp_probe.gd probe/
##   Godot --path probe --rendering-driver vulkan -s res://gpu_lamp_probe.gd -- --seconds=120
##
## Last line: PROBE RESULT ... WRONG (the chip gives wrong answers), CLEAN (none seen in this time) or
## INVALID (nothing was measured). The verdict comes from the drawn picture: a pixel with a wrong
## answer turns white in one of four pictures. The counters are only extra: on a Radeon Pro 5300M
## the first version counted nothing at all (perhaps its gl_HelperInvocation check; not proven).
## --selftest puts one wrong value in on purpose and has to end WRONG.

const SIZE: int = 1024
const CELLS: int = 32  # screen cells a side, 32 pixels each, as in the engine
const WORDS: int = 48  # a cell: 16 mask words, then 32 depth slices
const MAX_WORDS: int = 16  # max_cluster_element_count_div_32

const VERTEX: String = """#version 450
layout(push_constant, std430) uniform P { uint frame; uint grid; uint selftest; uint pad; } p;
layout(location = 0) out float depth;
layout(location = 1) flat out uint element;
void main() { // small slanted triangles all over the target: many half-filled pixel groups
	uint tri = uint(gl_VertexIndex) / 3u;
	uint corner = uint(gl_VertexIndex) % 3u;
	uvec2 cell = uvec2(tri % p.grid, tri / p.grid);
	vec2 c = vec2(corner == 1u ? 1.7 : 0.0, corner == 2u ? 1.7 : 0.0);
	float turn = float((tri * 7u + p.frame * 3u + uint(gl_InstanceIndex) * 5u) % 64u) * 0.0981748;
	c = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * c;
	gl_Position = vec4((vec2(cell) + c) / float(p.grid) * 2.0 - 1.0, 0.5, 1.0);
	depth = float((tri + uint(gl_InstanceIndex) * 11u) % 97u) / 97.0 + c.x * 0.02;
	element = (tri + uint(gl_InstanceIndex)) % 512u;
}
"""

const FRAGMENT: String = """#version 450
#extension GL_KHR_shader_subgroup_ballot : enable
#extension GL_KHR_shader_subgroup_arithmetic : enable
layout(location = 0) in float depth;
layout(location = 1) flat in uint element;
layout(location = 0) out float too_high;
layout(location = 1) out float too_low;
layout(location = 2) out float range_wrong;
layout(location = 3) out float no_end;
layout(location = 4) out float drawn;
layout(push_constant, std430) uniform P { uint frame; uint grid; uint selftest; uint pad; } p;
layout(set = 0, binding = 0, std430) buffer restrict readonly Cluster { uint data[]; } cluster_buffer;
layout(set = 0, binding = 1, std430) buffer restrict Count {
	uint plain; uint all; uint no_helper; uint worst;
} count;
void get_range(uint ofs, out uint item_min, out uint item_max, out uint item_from, out uint item_to) {
	uint item_min_max = cluster_buffer.data[ofs];
	item_min = item_min_max & 0xFFFFu;
	item_max = item_min_max >> 16;
	item_from = item_min >> 5;
	item_to = (item_max == 0) ? 0 : ((item_max - 1) >> 5) + 1;
}
void main() {
	uvec2 pos = uvec2(gl_FragCoord.xy) >> 5;
	uint z = uint(clamp(depth * 32.0, 0.0, 31.0));
	uint sum = 0;
	bool high = false;
	bool low = false;
	bool wrong = false;
	for (uint kind = 0; kind < 5; kind++) { // lamps, spots, area lights, stains, probes
		uint ofs = (kind * 1024u + pos.y * 32u + pos.x) * 48u;
		uint item_min; uint item_max; uint own_from; uint own_to;
		get_range(ofs + 16u + z, item_min, item_max, own_from, own_to);
		uint item_from = subgroupBroadcastFirst(subgroupMin(own_from));
		uint item_to = subgroupBroadcastFirst(subgroupMax(own_to));
		if (p.selftest == 1u && uvec2(gl_FragCoord.xy) == uvec2(500u)) { item_to = 134217728u; }
		if (item_to > 16u) { high = true; atomicMax(count.worst, item_to); }
		low = low || item_to < own_to;
		wrong = wrong || item_from > own_from;
		item_to = min(item_to, 16u);
		for (uint i = item_from; i < item_to; i++) {
			uint mask = cluster_buffer.data[ofs + i];
			uint merged = subgroupBroadcastFirst(subgroupOr(mask));
			wrong = wrong || (merged & mask) != mask;
			sum += bitCount(merged);
		}
	}
	// The lamp map's loop: the engine's has no end. A group has at most 128 members.
	uint key = pos.x + pos.y * 32u + element;
	uint turns = 0;
	uvec4 ballot = uvec4(0);
	bool found = false;
	while (turns < 200u) {
		uint first = subgroupBroadcastFirst(key);
		ballot = subgroupBallot(first == key);
		turns++;
		if (first == key) { found = true; break; }
	}
	if ((uint(gl_FragCoord.x) & 15u) == 0u && (uint(gl_FragCoord.y) & 15u) == 0u) {
		count.plain = 1u;
		atomicAdd(count.all, 1u);
		if (!gl_HelperInvocation) { atomicAdd(count.no_helper, 1u); }
	}
	too_high = high ? 1.0 : 0.0;
	too_low = low ? 1.0 : 0.0;
	range_wrong = wrong ? 1.0 : 0.0;
	no_end = found ? 0.0 : 1.0;
	// Never 0 once drawn; the sums stay in it so that no step can be left out.
	drawn = 0.5 + float((sum + subgroupBallotExclusiveBitCount(ballot)) & 63u) / 255.0;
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
		print("PROBE RESULT: no Vulkan here, nothing tested")
		return 2
	print("[probe] %s, %s, Godot %s" % [rd.get_device_name(), RenderingServer.get_current_rendering_driver_name(), Engine.get_version_info()["string"]])
	var source := RDShaderSource.new()
	source.source_vertex = VERTEX
	source.source_fragment = FRAGMENT
	var spirv: RDShaderSPIRV = rd.shader_compile_spirv_from_source(source)
	if spirv.compile_error_vertex + spirv.compile_error_fragment != "":
		print("PROBE RESULT: shader error, nothing tested\n", spirv.compile_error_vertex, spirv.compile_error_fragment)
		return 2
	var shader: RID = rd.shader_create_from_spirv(spirv)
	var format := RDTextureFormat.new()
	format.width = SIZE
	format.height = SIZE
	format.format = RenderingDevice.DATA_FORMAT_R8_UNORM
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var pictures: Array[RID] = []
	for i: int in 5:
		pictures.append(rd.texture_create(format, RDTextureView.new()))
	var target: RID = rd.framebuffer_create(pictures)
	var cluster: RID = _cluster(rd)
	var zero := PackedByteArray()
	zero.resize(16)
	var counts: RID = rd.storage_buffer_create(16, zero)
	var uniforms: Array[RDUniform] = []
	for i: int in 2:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = i
		u.add_id([cluster, counts][i])
		uniforms.append(u)
	var bound: RID = rd.uniform_set_create(uniforms, shader, 0)
	var blend := RDPipelineColorBlendState.new()
	for i: int in 5:  # the brightest of all layers stays: one wrong answer is never painted over
		var most := RDPipelineColorBlendStateAttachment.new()
		most.enable_blend = true
		most.color_blend_op = RenderingDevice.BLEND_OP_MAXIMUM
		most.alpha_blend_op = RenderingDevice.BLEND_OP_MAXIMUM
		most.src_color_blend_factor = RenderingDevice.BLEND_FACTOR_ONE
		most.dst_color_blend_factor = RenderingDevice.BLEND_FACTOR_ONE
		blend.attachments.append(most)
	var pipeline: RID = rd.render_pipeline_create(shader, rd.framebuffer_get_format(target), RenderingDevice.INVALID_FORMAT_ID,
		RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(),
		RDPipelineDepthStencilState.new(), blend)
	if not pipeline.is_valid():
		print("PROBE RESULT: no pipeline, nothing tested")
		return 2
	var total := PackedInt64Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var layers: int = 1
	var frame: int = 0
	var start: int = Time.get_ticks_msec()
	var said: int = start
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		var grid: int = [24, 60, 140, 300][frame % 4]
		var push := PackedInt32Array([frame, grid, int(selftest), 0]).to_byte_array()
		var t: int = Time.get_ticks_usec()
		var list: int = rd.draw_list_begin(target, RenderingDevice.DRAW_CLEAR_COLOR_ALL, PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK]))
		rd.draw_list_bind_render_pipeline(list, pipeline)
		rd.draw_list_bind_uniform_set(list, bound, 0)
		rd.draw_list_set_push_constant(list, push, push.size())
		rd.draw_list_draw(list, false, layers, grid * grid * 3)
		rd.draw_list_end()
		rd.submit()
		rd.sync()
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		var got: PackedInt32Array = rd.buffer_get_data(counts).to_int32_array()
		for i: int in 5:
			total[i] += SIZE * SIZE - rd.texture_get_data(pictures[i], 0).count(0)
		for i: int in 4:
			var n: int = got[i] & 0xFFFFFFFF
			total[5 + i] = maxi(total[5 + i], n) if i == 3 else total[5 + i] + n
		rd.buffer_update(counts, 0, 16, zero)
		frame += 1
		# Busy, but far from the time after which the system resets the chip.
		if ms < 15.0:
			layers = mini(layers + 1, 64)
		elif ms > 40.0:
			layers = maxi(layers / 2, 1)
		if Time.get_ticks_msec() - said > 10000:
			said = Time.get_ticks_msec()
			print("[probe] %d s, %d frames, %d layers, %.0f ms, %s" % [(said - start) / 1000, frame, layers, ms, _words(total)])
			DisplayServer.process_events()
	var wrong: int = total[0] + total[1] + total[2] + total[3]
	var verdict: String = "INVALID, nothing was drawn," if total[4] == 0 else "WRONG" if wrong > 0 else "CLEAN"
	print("PROBE RESULT: %s after %d frames: %s" % [verdict, frame, _words(total)])
	return 2 if total[4] == 0 else 1 if wrong > 0 else 0


func _words(t: PackedInt64Array) -> String:
	return "%.1f million pixels drawn; wrong pixels: loop end too high %d, too low %d, start or mask %d, map loop without end %d; counters: plain %d, all %d, no helper %d, worst end %d" % [
		t[4] / 1e6, t[0], t[1], t[2], t[3], t[5], t[6], t[7], t[8]]


## Lamps in some cells and slices, most of them empty, and no probes at all: as in the game.
func _cluster(rd: RenderingDevice) -> RID:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var data := PackedInt32Array()
	data.resize(5 * CELLS * CELLS * WORDS)
	for kind: int in 4:
		for cell: int in CELLS * CELLS:
			if rng.randf() > 0.3:
				continue
			var base: int = (kind * CELLS * CELLS + cell) * WORDS
			for i: int in rng.randi_range(1, 4):
				var item: int = rng.randi_range(0, 511)
				data[base + (item >> 5)] |= 1 << (item & 31)
				for z: int in range(rng.randi_range(0, 15), rng.randi_range(16, 32)):
					var old: int = data[base + MAX_WORDS + z]
					var low: int = item if old == 0 else mini(item, old & 0xFFFF)
					data[base + MAX_WORDS + z] = low | (maxi(item + 1, (old >> 16) & 0xFFFF) << 16)
	var bytes: PackedByteArray = data.to_byte_array()
	return rd.storage_buffer_create(bytes.size(), bytes)
