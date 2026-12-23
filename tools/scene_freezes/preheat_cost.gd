extends Node
## What each entry of data/shader_preheat.json costs at a first launch: its shader and its pipelines. Rendered,
## with an empty save folder:
##   godot --path . --resolution 320x180 res://tools/scene_freezes/preheat_cost.tscn -- [--part=0/3]
## One entry at a time, so the sum is longer than the game's own wait; compare entries, not the total. A Mac keeps
## finished pipelines per app: only an app with a new bundle id shows its true first launch.
## --part=0/3 does every third entry, for three runs on three machines.


func _ready() -> void:
	for i: int in 5:
		await get_tree().process_frame
	var part: PackedStringArray = DevHooks.get_s("part", "0/1").split("/")
	var vp: SubViewport = await ShaderPreheat._hidden_view(get_tree().root)
	await ShaderPreheat._settled()
	var rows: Array[Array] = []
	var items: Array = ShaderPreheat._listed("")
	for i: int in range(int(part[0]), items.size(), int(part[1])):
		var item: Variant = items[i]
		var from: Array[int] = PerfBench._compiled()
		var t: int = Time.get_ticks_usec()
		await ShaderPreheat._compile(vp, [item])
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		var pipelines: int = 0
		var now: Array[int] = PerfBench._compiled()
		for k: int in now.size():
			pipelines += now[k] - from[k]
		var name_: String = "code %d" % hash(item["code"]) if item is Dictionary and item.has("code") else ShaderPreheat._key(item)
		rows.append([ms, pipelines, name_])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum: float = 0.0
	for r: Array in rows:
		sum += float(r[0])
		print("[cost] %6.0f ms %2d pipelines  %s" % r)
	print("[cost] %d entries, %.1f s one at a time" % [rows.size(), sum / 1000.0])
	get_tree().quit()
