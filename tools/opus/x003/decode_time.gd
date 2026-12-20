extends Node
## [X003] Load-side timing on a real bench save: the garden of orbit.hub_worlds["0"] (packed), and the
## same cells re-encoded in the dict format (what a base save holds), each decoded by
## Garden.decode_cells; also checks the two decode to the same cells.
## godot --headless --path <patched copy> res://tools/opus/x003/decode_time.tscn -- --x003-file=<abs path>

func _ready() -> void:
	var path: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--x003-file="):
			path = a.get_slice("=", 1)
	var t: int = Time.get_ticks_usec()
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	print("[x003-dec] read_dict %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var g: Dictionary = d["orbit"]["hub_worlds"]["0"]["garden"]
	var times: Array = []
	var dec: Dictionary = {}
	for i: int in 5:
		t = Time.get_ticks_usec()
		dec = Garden.decode_cells(g)
		times.append(Time.get_ticks_usec() - t)
	print("[x003-dec] packed decode_cells: %d cells, ms %s" % [dec.size(), str(times.map(func(x: int) -> float: return x / 1000.0))])
	var cells: Dictionary = {}
	for h: int in dec:
		var e: Array = dec[h]
		cells[str(h)] = [Marshalls.raw_to_base64(Garden._species_bytes(e[0])), Marshalls.raw_to_base64(e[1]),
			Marshalls.raw_to_base64((e[2] as PackedFloat32Array).to_byte_array()), Marshalls.raw_to_base64((e[3] as PackedFloat32Array).to_byte_array())]
	var legacy: Dictionary = JSON.parse_string(JSON.stringify({"cells": cells}))
	cells = {}
	times = []
	var dec2: Dictionary = {}
	for i: int in 5:
		t = Time.get_ticks_usec()
		dec2 = Garden.decode_cells(legacy)
		times.append(Time.get_ticks_usec() - t)
	print("[x003-dec] dict-format decode_cells: %d cells, ms %s" % [dec2.size(), str(times.map(func(x: int) -> float: return x / 1000.0))])
	var bad: int = 0
	for h: int in dec:
		var x: Array = dec[h]
		var y: Array = dec2.get(h, [])
		if y.is_empty() or Garden._species_ints(y[0]) != x[0] or x[1] != y[1] or (x[2] as PackedFloat32Array).to_byte_array() != (y[2] as PackedFloat32Array).to_byte_array() or (x[3] as PackedFloat32Array).to_byte_array() != (y[3] as PackedFloat32Array).to_byte_array():
			bad += 1
	print("[x003-dec] same cells: %s (mismatches %d, %d vs %d cells)" % ["SAME" if bad == 0 and dec.size() == dec2.size() else "DIFFERENT", bad, dec.size(), dec2.size()])
	get_tree().quit(0)
