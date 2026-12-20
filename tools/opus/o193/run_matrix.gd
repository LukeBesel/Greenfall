extends SceneTree
## O193 matrix: every interleaving of start/stop for each pair and triple of {W, R, E, P}, a seeded
## sample of the 2520 four-interrupter interleavings, and the anomalies (stop before start, double
## stop, pause during a WREN line, ending during the radio). Real time, real production calls.
##   godot --headless --audio-driver Dummy --path . -s tools/opus/o193/run_matrix.gd -- --shard=0/4 [--quad=96] [--out=/tmp/x.json]

const Bench := "res://systems/opus/o193/duck_bench.gd"


static func interleavings(ids: Array) -> Array:
	var evs: Array = []
	for k: String in ids:
		evs.append(k + "+")
		evs.append(k + "-")
	var out: Array = []
	_perm(evs, [], out)
	return out


static func _perm(rest: Array, cur: Array, out: Array) -> void:
	if rest.is_empty():
		out.append(cur.duplicate())
		return
	for i: int in rest.size():
		var e: String = rest[i]
		if e.ends_with("-") and not cur.has(e.substr(0, 1) + "+"):
			continue  # stop only after its own start (the anomalies cover the rest)
		if i > 0 and rest.find(e) < i:
			continue
		var r2: Array = rest.duplicate()
		r2.remove_at(i)
		cur.append(e)
		_perm(r2, cur, out)
		cur.pop_back()


static func combos(n: int) -> Array:
	var ids: Array = ["W", "R", "E", "P"]
	var out: Array = []
	for mask: int in 16:
		var c: Array = []
		for i: int in 4:
			if mask & (1 << i):
				c.append(ids[i])
		if c.size() == n:
			out.append(c)
	return out


static func anomalies() -> Array:
	return [
		["W-", "W+", "W-"], ["R-", "R+", "R-"], ["E-", "E+", "E-"], ["P-", "P+", "P-"],
		["W+", "W-", "W-"], ["R+", "R-", "R-"], ["E+", "E-", "E-"], ["P+", "P-", "P-"],
		["W+", "P+", "P-"], ["W+", "P+", "W-", "P-"], ["P+", "W+", "P-"], ["W+", "W+", "W-"],
		["R+", "E+", "E-"], ["R+", "E+", "R-", "E-"], ["E+", "R+", "E-"], ["R+", "E+", "W+", "P+", "P-", "W-", "E-"],
		["W+", "P+", "P-", "P+", "P-"], ["P+", "P+", "P-"], ["R+", "R+", "R-"], ["E+", "E+", "E-"],
		["W+", "E+", "W+", "E-"], ["R+", "W+", "P+", "R-", "P-"], ["E+", "P+", "R+", "P-", "E-", "R-"],
		["W+"], ["R+", "W+"],
	]


static func all_cases(quad: int) -> Array:
	var cases: Array = []
	for c: Array in combos(1):
		cases.append_array(interleavings(c))
	for c: Array in combos(2):
		cases.append_array(interleavings(c))
	for c: Array in combos(3):
		cases.append_array(interleavings(c))
	var q: Array = interleavings(["W", "R", "E", "P"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 193
	for i: int in mini(quad, q.size()):
		var j: int = rng.randi_range(i, q.size() - 1)
		var t: Variant = q[i]
		q[i] = q[j]
		q[j] = t
		cases.append(q[i])
	cases.append_array(anomalies())
	return cases


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var shard: int = 0
	var shards: int = 1
	var quad: int = 96
	var out_path: String = "/tmp/o193_matrix.json"
	var gap: float = 0.4
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shard="):
			var p: PackedStringArray = a.substr(8).split("/")
			shard = int(p[0])
			shards = int(p[1])
		elif a.begins_with("--quad="):
			quad = int(a.substr(7))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--gap="):
			gap = float(a.substr(6))
	var cases: Array = all_cases(quad)
	var scr: Script = load(Bench)
	if scr == null or not scr.can_instantiate():
		push_error("[o193] bench script failed to load")
		quit(2)
		return
	var bench: Node = scr.new()
	root.add_child(bench)
	await process_frame
	bench.setup()
	for i: int in 30:  # let the director and the bar settle
		await process_frame
	var rows: Array = []
	print("[o193] %d cases total, shard %d/%d, base %s" % [cases.size(), shard, shards, bench.base])
	for i: int in cases.size():
		if i % shards != shard:
			continue
		var r: Dictionary = await bench.run(cases[i], gap)
		r["case"] = i
		rows.append(r)
		print("[o193] #%d %-40s rec=%.2fs final=%.2fdB under=%.2fs orphan=%.2fs radio=%s %s" % [i, r["events"], r["recovery_s"], r["final_dev_db"], r["under_duck_s"], r["orphan_duck_s"], r["radio_on"], r["ok"]])
	bench.teardown()
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"base": bench.base, "rows": rows}, " "))
	f.close()
	print("[o193] wrote %s (%d rows)" % [out_path, rows.size()])
	quit(0)
